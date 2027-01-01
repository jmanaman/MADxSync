//
//  FieldStore.swift
//  MADxSync
//
//  WHAT THE APP KNOWS, AND WHEN IT ASKS THE HUB AGAIN.
//
//  It follows the field page (the Hub's js/fieldPage.js), step for step:
//    - ask the Hub how things stand (field_status), then for the units (field_units)
//    - fetch the sources again ONLY when the Hub says they changed (its "stamp")
//    - keep the Hub's answers on this iPad, so the map opens with no signal
//    - say plainly how old the map is when the Hub cannot be reached
//
//  WHAT IT WRITES TO THE HUB, and nothing else: his answers about a unit's sprays
//  (HubReview.swift), and the sources he marks Treated or Observed (Taps.swift,
//  App 12: the field page's doors field_tap and field_tap_back).
//
//  Kept on this iPad, one shelf for each Hub (practice and real never mix):
//    - the Hub's last answers, as it sent them (two files)
//    - the tech's name and the units he picked (they stay when he signs out, as on the field page)
//    - his marks, until the Hub holds them (they stay when he signs out too: each is kept under the login that made it)
//  Signing out removes the district's sources from this iPad.
//
//  Added Dec 23 2026 with App 3.
//

import Foundation
import Combine
import CoreLocation

/// One unit of the district, as field_units hands it over.
struct HubUnit: Identifiable, Equatable {
    let serial: String
    let name: String
    let type: String
    var id: String { serial }
    /// The small word beside its name, as the field page shows it.
    var kindWord: String { type == "DOT" ? "DOT" : (type.isEmpty ? "" : "truck") }
}

/// The files and settings kept on this iPad for one Hub.
struct FieldKeep {
    let shelf: String

    private var folder: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let at = base.appendingPathComponent("Field-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: at, withIntermediateDirectories: true)
        return at
    }
    private func file(_ name: String) -> URL? { folder?.appendingPathComponent(name + ".json") }

    func write(_ name: String, _ data: Data) -> Bool {
        guard let at = file(name) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }
    func read(_ name: String) -> Data? {
        guard let at = file(name) else { return nil }
        return try? Data(contentsOf: at)
    }
    /// Take the district's sources off this iPad.
    func forgetDistrict() {
        for name in ["status", "sources", "units"] {
            if let at = file(name) { try? FileManager.default.removeItem(at: at) }
        }
    }

    // The tech's name and units, by the login that set them.
    private func key(_ what: String, _ who: String) -> String { "madx.field." + shelf + "." + what + "." + who }
    func name(who: String) -> String { UserDefaults.standard.string(forKey: key("name", who)) ?? "" }
    func setName(_ name: String, who: String) { UserDefaults.standard.set(name, forKey: key("name", who)) }
    /// nil: he has never answered. An empty list: "No unit today".
    func units(who: String) -> [String]? { UserDefaults.standard.stringArray(forKey: key("units", who)) }
    func setUnits(_ serials: [String], who: String) { UserDefaults.standard.set(serials, forKey: key("units", who)) }
}

final class FieldStore: ObservableObject {

    enum Stage { case signIn, map }
    enum Reach { case ok, loading, noSignal, noHub }

    static let refreshEvery: TimeInterval = 5 * 60      // ask again this often while the app is on the screen
    static let retryEvery: TimeInterval = 60            // ...and this often after an ask that got no answer
    static let againAfter: TimeInterval = 30            // coming back to the app asks again, but not more often than this
    static let nameMost = 60
    static let noUnit = "No unit today"

    @Published private(set) var stage: Stage = .signIn
    @Published var signInError = ""
    @Published private(set) var signingIn = false
    @Published private(set) var reach: Reach = .loading
    @Published private(set) var statusWords = ""
    @Published private(set) var picture: MapPicture?
    @Published private(set) var drawn = 0                // goes up each time the picture or a colour changes
    @Published private(set) var units: [HubUnit] = []
    @Published private(set) var unitsAnswered = false    // did the Hub answer for the units this time?
    @Published private(set) var myName = ""
    @Published private(set) var myUnits: [String]?       // serials. nil: never answered
    @Published var showUnits = false
    @Published var picked: Int? {
        didSet {
            guard picked != oldValue else { return }
            // Another source (or none): its treatments are not read yet (Field/History.swift).
            history = HistoryCard()
            historyRead = nil
            writeCard()
            // Another source (or none): its chat is not read yet (Field/Chat.swift).
            chatHub = nil
            chatFailed = false
            if picked != nil { Task { await readChat() } }
        }
    }
    @Published private(set) var card: [CardLine] = []
    @Published private(set) var trouble = ""             // a failure of the app's own, in words
    /// The running count of the watched unit's sprays (App 5). Empty until a unit has been read.
    @Published private(set) var tally = SprayTally()
    /// The count of what he has NOT answered yet: what the strip shows (App 6).
    @Published private(set) var toAnswer = SprayTally()
    /// What he has said about that unit's sprays, kept on this iPad until the Hub has taken it (HubReview.swift).
    @Published private(set) var answers: [SprayAnswer] = []
    /// How many of those are for sprays not in any log the Hub holds yet: they go after the next log.
    @Published private(set) var answersNeedLog = 0
    /// How many of his answers wait on "What was it at?" (they are in the count's `none`, and are not sent yet).
    @Published private(set) var answersHeld = 0
    /// What the last round with the Hub came to, for the strip. Empty when there is nothing to tell.
    @Published private(set) var hubSaid = ""
    @Published private(set) var sendWait = SendWait.none   // why his answers kept here have not gone yet (HubRound.wait)
    /// The sources he has marked Treated or Observed, kept on this iPad until the Hub holds them (Field/Taps.swift).
    @Published private(set) var taps: [FieldTap] = []
    /// "2 taps waiting to send." Empty when there is nothing to say. `tapsLate`: say it in red.
    @Published private(set) var tapsWords = ""
    @Published private(set) var tapsLate = false
    /// Where the iPad is, as the map last knew it. A mark carries it.
    var here: TapPlace?
    /// The flags standing in the district (Field/Flags.swift). nil: not told yet.
    @Published private(set) var flags: [HubFlag]?
    /// A DOT's work waiting for his answers (Field/DotWork.swift). nil: none, or not told yet.
    @Published private(set) var dotOffer: DotOffer?
    @Published private(set) var dotName = ""
    @Published private(set) var dotSaving = false
    /// Pieces of DOT work whose answers are still on this iPad.
    @Published private(set) var dotWaiting = 0
    /// What the day page has the main map draw (nil: the page is not open).
    @Published private(set) var dotLook: MapLook?
    @Published private(set) var dotDay: DotDayPage?        // the day page that is open
    @Published private(set) var dotDayPicked = ""         // the number he tapped on it
    @Published private(set) var dayPlaced: [String: DayPlaced] = [:] { didSet { dayKeep() } }   // what he did on the day page, by piece of work
    @Published private(set) var dayFixes = DayFixes() { didSet { dayKeep() } }     // what he changed on its cards (App 29)
    private var dayFor: Data?                             // the work those are for
    @Published private(set) var dayResult: DotResult?     // how saving a day went, until he taps Done
    @Published private(set) var dotAllSaid = ""           // on the day page: why a tap changed nothing (two numbers at once, no signal)
    /// The sources waiting for the office (Field/AddSource.swift), less his own still on this iPad. nil: not told yet.
    @Published private(set) var pending: [HubPending]?
    /// The sources he built that the Hub does not have yet: waiting for signal, or refused. Drawn dashed.
    @Published private(set) var addsWaiting: [NewSource] = []
    /// The district's word for one of each kind of source he can add.
    @Published private(set) var kindWords: [String: String] = [:]
    /// His own flags still on this iPad: waiting for signal, or refused by the Hub. Drawn dashed.
    @Published private(set) var flagsWaiting: [KeptFlag] = []
    /// Chat on a source (Field/Chat.swift). How many lines the Hub holds on each source. nil: not told yet.
    @Published private(set) var chatCounts: [ChatCount]?
    /// His own lines still on this iPad.
    @Published private(set) var chatMine: [ChatLine] = []
    /// The Hub's lines for the source he has picked. nil: not read (yet). `chatFailed`: it was asked and did not answer.
    @Published private(set) var chatHub: [HubChatLine]?
    @Published private(set) var chatFailed = false
    /// The treatments of the source he has picked, a day at a time: the Hub's own card (Field/History.swift).
    @Published private(set) var history = HistoryCard()
    /// The bubbles on the map: where, and how many new lines.
    @Published private(set) var bubbles: [MapBubble] = []
    /// The larvae and pupae marks made on this iPad that still stand (Field/Spots.swift).
    @Published private(set) var spots: [FieldSpot] = []
    /// The place under the pin: the middle of the map, as the map last said. A larvae or pupae mark is put there.
    var middle: CLLocationCoordinate2D?
    /// "Finish my taps" (Field/Finish.swift): his taps nothing has answered, as the Hub last listed them. nil: not known yet.
    @Published private(set) var left: [LeftTap]?
    /// The name of each of those sources and the word for its kind, by the tap's id.
    @Published private(set) var leftNames: [String: (name: String, one: String)] = [:]
    /// The district's products, for the storm drain tool. nil: not known yet.
    @Published private(set) var products: [HubProduct]?

    private let door: FieldDoor
    private let keep: FieldKeep
    private var book: FieldBook?
    private var stamp = ""
    private var got: Date?
    private var tried: Date?
    private var answered = false
    private var busy = false
    private var day = ""
    private var ticker: Timer?
    private var counted: (texts: [String], serial: String, name: String)?
    private let answerBook = AnswerBook(shelf: HubChoice.shelf)
    private let passes = HubShelves.passes(HubChoice.shelf)
    private let views = HubShelves.views(HubChoice.shelf)
    private let review = HubReview()
    private let dotPasses = HubShelves.dotPasses(HubChoice.shelf)
    private var askingDot = false
    private var dotData: Data?                   // the DOT's work as the Hub handed it over
    private var dotPass: (serial: String, pass: KeptPass)?
    private let dotQueue = DotQueue(shelf: HubChoice.shelf)
    private let dayShelf = HubShelves.daySaid(HubChoice.shelf)     // the day page as he left it (App 29d)
    private var dayTapsUsed: Set<String> = []                      // the pieces of work his taps have been used for
    private var dayLastKey = ""                                    // the day he was last looking at on the day page
    @Published private(set) var daySave: DaySave?                  // the save screen is open: what he is about to sign (App 29f)
    @Published private(set) var dayUnsaved = false                 // a day page he worked on has not been saved: the strip says so
    // A TRUCK'S DAY PAGE (App 31a, Field/TruckDay.swift): the same page, laid out from the count of the truck's sprays.
    private var dayGoTo = ""                                       // the piece of work the map was last asked to go to
    private var dayGoCount = 0
    /// (App 40) THE PILE he is in: the numbers (as the map names them) that sit on top of each other with the one he
    /// tapped or was taken to, in the order of their numbers. None: that number stands alone. The map says it
    /// (SourceMap.onPile), because only the map knows where the numbers are on the screen.
    @Published private(set) var dayPile: [String] = []
    func dayPileIs(_ letters: [String]) { let now = DotWork.dayPile(letters); if now != dayPile { dayPile = now } }
    /// The pile is put away (he moved the map, or tapped away from it).
    func dayPileClose() { if !dayPile.isEmpty { dayPile = [] } }
    /// Is the piece of work he is on one of a pile?
    var dayInPile: Bool { dayPile.count > 1 && dayPile.contains(dotDayPicked) }
    /// The pile's pieces of work, in the order of their numbers.
    var dayPileItems: [DotDayItem] {
        guard let page = dotDay else { return [] }
        return dayPile.compactMap { n in page.items.first { String($0.n) == n } }
    }
    /// The card's X in a pile: back to the pile's list, with nothing picked.
    func dayBackToPile() { dayAdding = false; dotAllSaid = ""; dotDayPicked = ""; dayDraw() }
    private var dayShowTo = ""                                     // ... and the one it was last asked to bring into sight, without zooming (App 39)
    private var dayShowCount = 0
    private var dayTruck = ""                                      // the truck whose day is open ("": a DOT's, or none)
    private var truckSprays: [String: TallySpray] = [:]            // that page's sprays, by id: what Save writes answers from
    @Published private(set) var dayName = ""                       // whose day is open, for the save screen ("": the DOT's)
    /// The day page that is not saved yet is a truck's (the strip says so beside the truck's button, not the DOT's).
    var dayUnsavedTruck: Bool { dayUnsaved && !dayTruck.isEmpty }
    /// The truck whose day is open ("": a DOT's, or none): Save hands its log over if it is the unit in reach.
    var dayTruckSerial: String { dotDay?.truck == true ? dayTruck : "" }
    /// The swaths of the sprays on the open truck page, drawn over the page: the iPad's own, and the Hub's for a spray
    /// this iPad never read off the truck (TruckDay.swaths). nil: no truck's page is open.
    var dayTruckSwaths: [MapSwath]? { dayTruck.isEmpty || dotDay?.truck != true ? nil : TruckDay.swaths(truckSprays, own: tally.swaths) }
    private var dotSending = false
    private var dotTried: Date?
    private var rounding = false
    private var roundTried: Date?
    private var roundTimes: [Date] = []          // when the Hub was asked for the upload in hand (HubRound.due)
    private var roundUpload = ""
    private var roundHold: Date?
    private var hubSaidAt: Date?
    private let tapBook = TapBook(shelf: HubChoice.shelf)
    private var plain: MapPicture?               // the picture in the Hub's own colours: his marks are painted over it
    private var sendingTaps = false
    private var flagsDue = true                  // ask for the whole list of flags at the next look
    private var flagsStamp: String?
    private var flagDays = Flags.defaultDays
    private var hubFlags: [HubFlag] = []         // the Hub's list as it gave it (`flags` is this, less the ones he removed)
    private let flagBook = FlagBook(shelf: HubChoice.shelf)
    private var sendingFlags = false
    private var hubPending: [HubPending] = []    // the Hub's list as it gave it
    private var pendingDue = true                // ask for the sources waiting for the office at the next chance (never on the clock)
    private let addBook = AddBook(shelf: HubChoice.shelf)
    private var sendingAdds = false
    private let chatBook = ChatBook(shelf: HubChoice.shelf)
    private let historyBook = HistoryBook(shelf: HubChoice.shelf)
    /// The card whose treatments were read from the Hub: the source, and its "Last" line as it stood then.
    private var historyRead: (key: String, last: String)?
    private var sendingChat = false
    private var chatDue = true                   // ask for every count at the next look (not only "anything since?")
    private var chatStamp: String?
    private var chatRead: (key: String, stamp: String?, lines: [HubChatLine])?      // the last source read, until the district's chat changes
    private let spotBook = SpotBook(shelf: HubChoice.shelf)
    private var sendingSpots = false
    private var leftDue = true                   // ask the Hub for the list of taps not finished at the next chance
    private var over: [String: Bool]?            // a day's drains he is looking over on the map: drain id to "taken out"

    init(door: FieldDoor = FieldDoor(), keep: FieldKeep = FieldKeep(shelf: HubChoice.shelf)) {
        self.door = door
        self.keep = keep
        if door.session != nil { open() }
    }

    private var who: String { door.session?.userId ?? "" }

    // MARK: - Signing in and out

    func signIn(email: String, password: String) async {
        signInError = ""
        signingIn = true
        let words = await door.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
        signingIn = false
        if let words = words { signInError = words; return }
        // Nothing of a district is kept on a signed-out iPad, so there is nothing old to show.
        keep.forgetDistrict()
        open()
        await refresh()
    }

    func signOut(saying words: String = "") {
        door.signOut()
        keep.forgetDistrict()
        ticker?.invalidate(); ticker = nil
        picture = nil; plain = nil; taps = []; spots = []; flags = nil; flagsWaiting = []; hubFlags = []; flagsDue = true; pending = nil; addsWaiting = []; hubPending = []; pendingDue = true; dotOffer = nil; dotName = ""; dotData = nil; dotPass = nil; dotLook = nil; dotWaiting = 0; flagsStamp = nil; chatCounts = nil; chatMine = []; chatHub = nil; chatFailed = false; history = HistoryCard(); historyRead = nil; bubbles = []; chatDue = true; chatStamp = nil; chatRead = nil; tapsWords = ""; tapsLate = false; left = nil; leftNames = [:]; products = nil; leftDue = true; over = nil; picked = nil; card = []; units = []; unitsAnswered = false; tally = SprayTally(); toAnswer = SprayTally(); answers = []; answersNeedLog = 0; answersHeld = 0; hubSaid = ""; counted = nil
        stamp = ""; got = nil; tried = nil; answered = false
        myName = ""; myUnits = nil; showUnits = false
        signInError = words
        stage = .signIn
    }

    /// Show the map screen with whatever this iPad kept, and start asking the Hub.
    private func open() {
        stage = .map
        myName = keep.name(who: who)
        myUnits = keep.units(who: who)
        showTaps()
        showKept()
        setStatus(.loading)
        showUnits = myUnits == nil || myName.isEmpty
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.newDay()
                if self.due() { await self.refresh() }
            }
        }
    }

    // MARK: - The name and the units

    /// What is wrong with what he answered, in the field page's words. Nothing when it can be saved.
    static func unitsProblem(name: String, serials: Set<String>, none: Bool) -> String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Type your name first." }
        if serials.isEmpty && !none { return "Pick your units, or \"" + FieldStore.noUnit + "\"." }
        return nil
    }

    /// Save what he answered. Returns the words to show if it cannot be saved yet; nothing when saved.
    func saveUnits(name: String, serials: Set<String>, none: Bool) -> String? {
        if let problem = FieldStore.unitsProblem(name: name, serials: serials, none: none) { return problem }
        let typed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(FieldStore.nameMost))
        let list = none ? [] : units.filter { serials.contains($0.serial) }.map { $0.serial }
        keep.setName(typed, who: who)
        keep.setUnits(list, who: who)
        myName = typed
        myUnits = list
        showUnits = false
        // Whose taps are his has changed: the list of taps not finished is asked for again.
        leftDue = true
        Task { await askLeft() }
        return nil
    }

    /// The names of his units, for the top of the map. "No unit today" when he picked none.
    var myUnitsWords: String {
        guard let mine = myUnits else { return "" }
        if mine.isEmpty { return FieldStore.noUnit }
        let names = mine.map { serial in units.first(where: { $0.serial == serial })?.name ?? "" }.filter { !$0.isEmpty }
        return names.isEmpty ? "" : names.joined(separator: ", ")
    }

    // MARK: - Asking the Hub

    /// Is it time to ask again?
    func due(now: Date = Date()) -> Bool {
        guard stage == .map, !busy else { return false }
        guard let last = tried else { return true }
        return now.timeIntervalSince(last) >= (answered ? FieldStore.refreshEvery : FieldStore.retryEvery)
    }

    /// The app came back to the screen.
    func cameBack() async {
        guard stage == .map else { return }
        newDay()
        leftDue = true            // he came back to the app: his taps not finished are asked for again (never on the clock)
        flagsDue = true           // ... and the whole list of flags
        pendingDue = true         // ... and the sources waiting for the office
        if let last = tried, Date().timeIntervalSince(last) < FieldStore.againAfter {
            // Too soon to ask for the map again. A mark still on this iPad is tried all the same (and only then).
            if !Taps.toSend(taps).isEmpty || !Taps.toTakeBack(taps).isEmpty { await sendTaps() }
            await sendSpots()
            await sendChat()
            if leftDue { await askLeft() }
            await sendFlags()
            await askFlags()
            await sendAdds()
            if pendingDue { await askPending() }
            return
        }
        await refresh()
    }

    func refresh() async {
        guard stage == .map, !busy else { return }
        busy = true; tried = Date(); answered = false
        defer { busy = false }
        let asker = who
        if got == nil { setStatus(.loading) }

        guard let statusData = answer(await door.ask("field_status")) else { return }
        guard let unitsData = answer(await door.ask("field_units")) else { return }
        guard let status = (try? JSONSerialization.jsonObject(with: statusData)) as? [String: Any] else { failed(.noHub); return }
        let newStamp = FieldStore.text(status["stamp"])

        var kindsData: Data?
        let all = newStamp != stamp || picture == nil
        if all {
            var kinds: [String: Any] = [:]
            for kind in ["polygon", "polyline", "ps", "sd", "boundary"] {
                guard let data = answer(await door.ask("field_sources", with: ["p_kind": kind])) else { return }
                kinds[kind] = (try? JSONSerialization.jsonObject(with: data)) as? [Any] ?? []
            }
            kindsData = try? JSONSerialization.data(withJSONObject: kinds)
            guard kindsData != nil else { failed(.noHub); return }
        }
        // He signed out while it was asking (or signed in again as someone else): keep nothing, show nothing.
        guard stage == .map, who == asker else { return }

        // (The sources are written before the Hub's stamp for them: if the app is closed between the two,
        // the old stamp stays and the sources are simply fetched again next time.)
        let now = Date()
        if let fresh = kindsData { _ = keep.write("sources", fresh) }
        _ = keep.write("status", FieldStore.stamped(statusData, got: now))
        _ = keep.write("units", unitsData)
        got = now
        readUnits(unitsData)
        unitsAnswered = true
        show(statusData: statusData, kindsData: kindsData)
        stamp = newStamp
        answered = true
        setStatus(.ok)
        // There is signal: anything he marked that is still on this iPad goes now.
        await sendTaps()
        await sendSpots()
        await sendChat()
        // By the clock: "anything said or cleared in the district's chat since?" (Nothing comes back when there was not.)
        await askChat()
        // A flag he dropped or removed with no signal goes now. Then: "any flag dropped or removed since?"
        await sendFlags()
        await askFlags()
        // A source he built with no signal goes now. What is waiting for the office is asked for only when it is due.
        await sendAdds()
        if pendingDue { await askPending() }
        if leftDue { await askLeft() }
    }

    /// Unwraps an answer from a door. Nothing came of it: says why, and gives nothing back.
    private func answer(_ asked: DoorAnswer) -> Data? {
        switch asked {
        case .ok(let data): return data
        case .signInAgain: signOut(saying: "Sign in again."); return nil
        case .notSetUp: signOut(saying: "This login is not set up for the field map. Tell the office."); return nil
        case .noSignal: failed(.noSignal); return nil
        case .hubRefused, .hubSaidNo: failed(.noHub); return nil
        }
    }

    private func failed(_ why: Reach) {
        recolor()                 // the days keep counting with no signal
        setStatus(why)
    }

    // MARK: - Showing it

    /// Put what this iPad kept on the screen (the app was opened with no signal, or before the Hub answered).
    private func showKept() {
        guard let statusData = keep.read("status"), let kindsData = keep.read("sources") else { return }
        if let top = (try? JSONSerialization.jsonObject(with: statusData)) as? [String: Any] {
            stamp = FieldStore.text(top["stamp"])
            if let seconds = (top["madx_got"] as? NSNumber)?.doubleValue { got = Date(timeIntervalSince1970: seconds) }
        }
        if let unitsData = keep.read("units") { readUnits(unitsData) }
        show(statusData: statusData, kindsData: kindsData)
        if picture == nil { stamp = "" }
    }

    /// Hand the Hub's answers to the Hub's own map rules. kindsData nil: the sources did not change, only the times.
    private func show(statusData: Data, kindsData: Data?) {
        do {
            if book == nil { book = try FieldBook() }
            guard let book = book, let statusText = String(data: statusData, encoding: .utf8) else { return }
            if let kindsData = kindsData, let kindsText = String(data: kindsData, encoding: .utf8) {
                picked = nil
                setPicture(try book.put(statusText: statusText, kindsText: kindsText))
                if let words = try? book.kinds(), words != kindWords { kindWords = words }
                recount()
            } else if var now = plain {
                let top = (try? JSONSerialization.jsonObject(with: statusData)) as? [String: Any] ?? [:]
                let lastData = try JSONSerialization.data(withJSONObject: (top["last"] as? [Any]) ?? [])
                let colors = try book.setLast(lastText: String(data: lastData, encoding: .utf8) ?? "[]")
                FieldStore.paint(&now, colors)
                setPicture(now)
                writeCard()
                // The district's "close by" distance comes with every answer (Hub 429). If the office changed it, or
                // this is the first answer that carries it, the sprays are counted again with it.
                if let district = top["district"] as? [String: Any], let districtData = try? JSONSerialization.data(withJSONObject: district),
                   try book.setClose(districtText: String(data: districtData, encoding: .utf8) ?? "{}") {
                    recount()
                }
            }
            day = FieldStore.dayWord(Date())
            drawn += 1
            trouble = ""
        } catch let failure as RuleBook.Failure {
            trouble = failure.words
        } catch {
            trouble = "The map could not be drawn."
        }
    }

    // MARK: - Counting the sprays (App 5)

    /// Count the unit's sprays from the rows the iPad read off it. Asked again whenever more rows were read, and
    /// whenever the district's sources change (the same sprays can touch something else then).
    func count(texts: [String], serial: String, name: String) {
        counted = (texts, serial, name)
        recount()
    }

    private func recount() {
        guard let what = counted, picture != nil, let book = book else { tally = SprayTally(); toAnswer = SprayTally(); answers = []; answersNeedLog = 0; answersHeld = 0; return }
        do {
            let now = try book.tally(texts: what.texts, serial: what.serial, name: what.name)
            if now != tally { tally = now }
            settle(answerBook.load(what.serial))
        } catch let failure as RuleBook.Failure {
            trouble = failure.words
        } catch {
            trouble = "The sprays could not be counted."
        }
    }

    // MARK: - What he said about his sprays (App 6)

    /// Sort the count against the answers: what is still open, and which answers still stand. An answer that
    /// no longer fits its spray (the sources changed under it) is dropped, and the file is written again.
    /// For every spray the Hub holds, the Hub's own view is what is counted (HubReview.swift).
    private func settle(_ kept: [SprayAnswer]) {
        let view = counted.flatMap { views.load($0.serial) }
        let sorted = Answers.sort(tally, kept, hub: view)
        if sorted.open != toAnswer { toAnswer = sorted.open }
        if sorted.stand != answers { answers = sorted.stand }
        if sorted.stand != kept, let serial = counted?.serial { _ = answerBook.save(serial, sorted.stand) }
        let needLog = sorted.stand.count - HubRound.within(sorted.stand, toMs: view?.toMs).count
        if needLog != answersNeedLog { answersNeedLog = needLog }
        if sorted.held.count != answersHeld { answersHeld = sorted.held.count }
    }

    /// He answered some sprays. Kept on this iPad at once. Returns false if this iPad would not keep them
    /// (then nothing changes on the screen: he is not shown an answer that was not kept).
    func say(_ new: [SprayAnswer]) -> Bool {
        guard let serial = counted?.serial, !new.isEmpty else { return false }
        let starts = Set(new.map { $0.start })
        let all = answers.filter { !starts.contains($0.start) } + new
        guard answerBook.save(serial, all) else { return false }
        settle(all)
        return true
    }

    /// He took back what he said about one spray. It goes back into the count.
    func takeBack(_ start: String) -> Bool {
        guard let serial = counted?.serial else { return false }
        let all = answers.filter { $0.start != start }
        guard answerBook.save(serial, all) else { return false }
        settle(all)
        return true
    }

    // MARK: - The Hub takes what he said (App 7, HubReview.swift)

    /// Asked every ten seconds while the map is on the screen, and straight after a log is delivered. Does
    /// nothing unless there is a reason to ask the Hub (HubRound.due). It needs no one: the tech never sees it
    /// but for the count changing and one line of words.
    func roundIfDue(now: Date = Date()) async {
        if let at = hubSaidAt, now.timeIntervalSince(at) >= 120 { hubSaid = ""; hubSaidAt = nil }
        guard !rounding, picture != nil, let serial = counted?.serial else { return }
        let view = views.load(serial)
        let kept = passes.load(serial)
        if let kept = kept, kept.upload != roundUpload { roundUpload = kept.upload; roundTimes = [] }       // a new log: a new upload, with a brake of its own
        roundTimes = roundTimes.filter { now.timeIntervalSince($0) < 3600 }
        let going = ready(answerBook.load(serial), (view?.clean ?? []) + (view?.mixed ?? []))
        // (App 35) Why what is kept here has not gone yet, for the strip to say: never a wheel that turns for ever.
        let wait = HubRound.wait(pass: kept, view: view, answers: going, recent: roundTimes, lastTry: roundTried, holdUntil: roundHold, now: now)
        if wait != sendWait { sendWait = wait }
        guard let pass = kept else { return }
        guard HubRound.due(pass: pass, view: view, answers: going, recent: roundTimes,
                           lastTry: roundTried, holdUntil: roundHold, now: now) else { return }
        rounding = true; roundTried = now; roundTimes.append(now)
        defer { rounding = false }
        let took = await hubRound(serial: serial, pass: pass)
        // (The unit being counted is still that one: show what the round came to. If he has moved to another
        // unit meanwhile, what was kept for the first is on its own files and is shown when he is back at it.)
        if counted?.serial == serial { settle(answerBook.load(serial)) }
        // The Hub took answers: ask it for the map again now, so the source he treated turns green and its card
        // shows the total, without waiting for the next look.
        // (And an answer may have used one of his taps: the list of taps not finished is asked for again with it.)
        if took { leftDue = true; await refresh() }
    }

    /// One round with the Hub for one unit. Nothing on the iPad changes unless the Hub answered every step.
    /// True if the Hub took any answers (the map is then asked for again).
    private func hubRound(serial: String, pass: KeptPass) async -> Bool {
        var gave = false          // the Hub took at least one request of answers in this round
        // 1. The Hub's own view of that unit's sprays.
        guard let first = await hubView(pass, serial: serial) else { return gave }
        // 2. What he said, for the sprays that view reaches: built by the Hub's review file, only where the
        //    Hub's view shows the very same sources. (Straight after reading the view: the two go together.)
        //    (Not one he said No to everything for and has not yet said what it was at: that goes when he has.)
        let asked = HubRound.within(ready(answerBook.load(serial), first.clean + first.mixed), toMs: first.toMs)
        var built = HubBuilt()
        if !asked.isEmpty {
            guard let book = book, let made = try? book.hubAnswers(asked) else { return gave }
            built = made
        }
        for request in HubRound.requests(built.groups) {
            guard case .yes = await hubAsk("review_answers", pass, serial: serial, ["answers": request]) else { return gave }
            gave = true
        }
        // 3. Ask again: what the Hub is STILL asking about is what the count shows from now on.
        var last = first
        if !built.groups.isEmpty {
            guard let again = await hubView(pass, serial: serial) else { return gave }
            last = again
        }
        // 4. Tell the Hub how far back everything is settled, as the upload page does (a failure only means
        //    the next view starts further back than it needed to).
        if !last.settled.isEmpty, !last.map.isEmpty {
            _ = await hubAsk("review_settled", pass, serial: serial, ["settled_to": last.settled, "map": last.map])
        }
        // 5. Keep the view, and let go of every answer the Hub was asked about: it holds it now, or it is
        //    asking about that spray in its own way and the spray is back in the count.
        //    (A Hub that holds no spray of this unit reaches back to nothing: every spray stays the iPad's to count.)
        let view = HubView(upload: pass.upload, toMs: last.toMs ?? 0, clean: last.clean, mixed: last.mixed, none: last.none, more: last.more, at: Date().timeIntervalSince1970, mistakes: last.mistakes)
        guard views.save(serial, view) else { return gave }
        let gone = Set(asked.map { $0.start })
        if !gone.isEmpty { _ = answerBook.save(serial, answerBook.load(serial).filter { !gone.contains($0.start) }) }
        let came = HubRound.outcome(asked: asked, sent: built.sent, stillAsked: view.clean + view.mixed + (view.none ?? []))
        let words = HubRound.words(took: came.took, again: came.again, notAsked: came.notAsked)
        if !words.isEmpty { hubSaid = words; hubSaidAt = Date() }
        return gave
    }

    /// The answers that can go: every one but those waiting on "What was it at?" for a spray in `sprays`.
    private func ready(_ answers: [SprayAnswer], _ sprays: [TallySpray]) -> [SprayAnswer] {
        let held = Answers.held(answers, sprays: sprays)
        return held.isEmpty ? answers : answers.filter { !held.contains(Answers.moment($0.start)) }
    }

    /// Ask the Hub for its view and sort it with the Hub's review file.
    private func hubView(_ pass: KeptPass, serial: String) async -> HubPlan? {
        guard case .yes(let raw, _) = await hubAsk("review_data", pass, serial: serial), let book = book else { return nil }
        return try? book.hubPlan(raw)
    }

    /// One request at the review's door. A pass that no longer opens a review is thrown away; the Hub's brake
    /// is obeyed for an hour.
    private func hubAsk(_ action: String, _ pass: KeptPass, serial: String, _ more: [String: Any] = [:]) async -> HubSaid {
        let said = await review.ask(action, pass, more)
        switch said {
        case .closed: if passes.load(serial) == pass { passes.remove(serial) }
        case .tooMany: roundHold = Date().addingTimeInterval(HubRound.afterTooMany)
        case .yes, .noSignal: break
        }
        return said
    }

    // MARK: - A DOT's work waiting for his answers (Field/DotWork.swift)

    /// Ask the Hub for this DOT's work, as the upload page does, and let the Hub's own review file say what there
    /// is to ask. When a DOT's log is delivered and when the map opens: never on the clock. With no answer,
    /// what was shown stays as it was.
    func askDot(_ dot: LastDot?) async {
        guard stage == .map, !askingDot, let dot = dot, let pass = dotPasses.load(dot.serial) else { return }
        askingDot = true
        defer { askingDot = false }
        // Answers from an earlier review that never got out go first: until the Hub has them it would hand the
        // same work over again. While any still wait, the review is not offered.
        dotName = dot.name
        _ = await sendDotWaiting()
        if dotWaiting > 0 { dotOffer = nil; dotData = nil; return }
        switch await review.ask("dot_review_data", pass) {
        case .yes(let data, _):
            do {
                if book == nil { book = try FieldBook() }
                let offer = try book?.dotOffer(data)
                dotName = dot.name
                dotOffer = (offer?.asked ?? 0) > 0 ? offer : nil
                dotData = dotOffer == nil ? nil : data
                dotPass = (dot.serial, pass)
                // A day page he left before Save (the app was closed, or the DOT's log was sent again): the strip says so.
                if dayFor == nil { dayUnsaved = dotData != nil && (dayShelf.load(dot.serial).map { !$0.placed.isEmpty || !$0.fixes.isEmpty } ?? false) }
            } catch {
                dotOffer = nil
            }
        case .closed:
            // The Hub no longer opens a review with this pass: it is let go of, and nothing is shown.
            if dotPasses.load(dot.serial) == pass { dotPasses.remove(dot.serial) }
            dotOffer = nil
            dotData = nil
        case .tooMany, .noSignal:
            break
        }
    }

    /// The review file takes the DOT's work in, as the Hub handed it over (it fills in last time's products for the
    /// slots itself). False: there is no work, or it could not be read.
    /// (Sources fetched for a breadcrumb he changed to "source" go with each opening: the day page asks for them again.)
    private func openDot() -> Bool {
        guard let data = dotData, let book = book, (try? book.dotOpen(data)) != nil else { return false }
        return true
    }


    func dotHideMap() { dotLook = nil; dotAllSaid = ""; dotDay = nil; dotDayPicked = ""; daySave = nil; dayAdding = false; dayGoTo = ""; dayShowTo = ""; dayPile = [] }
    /// Whose work the open page's changes are kept under on this iPad: the truck's serial, or the DOT's.
    private var daySerial: String? { dayTruck.isEmpty ? dotPass?.serial : dayTruck }

    // A TRUCK'S DAY PAGE (App 31a): one day of the counted truck's sprays, on the DOT's day page.
    /// Lays the truck's day out as it stands now. nil: no spray of it waits.
    private func truckPage(_ key: String) -> (page: DotDayPage, sprays: [String: TallySpray])? {
        guard let book = book else { return nil }
        return TruckDay.page(open: toAnswer, starts: tally.swaths.map { $0.start }, key: key) { spray, sources in
            // Where each source is on the map, from the iPad's own sources (the letter carries the source's id back).
            guard let mid = spray.mid, mid.count == 2 else { return [:] }
            let asked = sources.map { TallySource(id: $0.id, type: $0.type, name: $0.name, barely: false, letter: $0.id, color: "") }
            var out: [String: TruckDay.Shape] = [:]
            for mark in (try? book.marks(mid: mid, sources: asked)) ?? [] {
                out[mark.letter] = TruckDay.Shape(at: [mark.at.latitude, mark.at.longitude], points: mark.outline.map { [$0.latitude, $0.longitude] }, closed: mark.closed)
            }
            return out
        }
    }
    /// Opens the truck's day page ("": the day he was last on, else the oldest still to check). False: nothing waits.
    func openTruckDay(_ key: String = "") -> Bool {
        guard let unit = counted else { return false }
        let mark = Data(("truck:" + unit.serial).utf8)
        if dayFor != mark {
            dayFor = nil                                   // (nothing is written to the iPad while the page is being set up)
            dayPlaced = [:]; dayFixes = DayFixes(); dayTapsUsed = []
            dayTruck = unit.serial
            // As he left it, by spray: only what no longer waits is dropped.
            if let kept = dayShelf.load(unit.serial) {
                dayPlaced = DotWork.dayStill(kept, work: TruckDay.workIds(open: toAnswer), days: []).placed
            }
            dayFor = mark
            dayUnsaved = !dayPlaced.isEmpty
        }
        guard let made = truckPage(key.isEmpty ? dayLastKey : key), let look = FieldBook.dayLook(made.page, placed: dayPlaced) else { return false }
        dayLastKey = made.page.key
        truckSprays = made.sprays
        dayName = unit.name
        dotAllSaid = ""; dotDayPicked = ""; dayAdding = false
        dotDay = made.page
        dotLook = look
        return true
    }
    /// A day tab was tapped: the truck's page or the DOT's, whichever is open.
    func openDayTab(_ key: String) { dayGoTo = ""; dayShowTo = ""; dayPile = []; _ = dotDay?.truck == true ? openTruckDay(key) : openDay(key) }

    // THE DAY PAGE (App 26; the only way to check a DOT's work since App 30): one day of the DOT's work on one map.
    /// Opens the day page ("": the day he was last on, else the oldest still to check). False: there is no work to lay out.
    func openDay(_ key: String = "") -> Bool {
        guard openDot(), let book = book else { return false }
        // What he did on the page is for the work the Hub handed over: other work, a clean page...
        if dayFor != dotData {
            dayFor = nil                                   // (nothing is written to the iPad while the page is being set up)
            dayPlaced = [:]; dayFixes = DayFixes(); dayTapsUsed = []
            dayTruck = ""; truckSprays = [:]; dayName = ""
            // ... unless he left this DOT's page before Save (the app was closed, the iPad died, or he sent the DOT's
            // log again with more work in it): then it is as he left it (App 29d, 29g). Kept for each DOT and each
            // sign-in, BY PIECE OF WORK: only what the Hub no longer hands over is dropped (DotWork.dayStill).
            if let with = dotPass, let kept = dayShelf.load(with.serial), let work = try? book.dotWorkIds(),
               let days = try? book.dotDay(key, fixes: kept.fixes)?.days {
                let still = DotWork.dayStill(kept, work: work, days: Set(days.map(\.key)))
                dayPlaced = still.placed; dayFixes = still.fixes; dayTapsUsed = Set(still.tapsUsed)
            }
            dayFor = dotData
            dayUnsaved = !dayPlaced.isEmpty || !dayFixes.isEmpty
        }
        // No day asked for: the one he was last on, if it is still there; otherwise the oldest still to check.
        guard let page = try? book.dotDay(key.isEmpty ? dayLastKey : key, fixes: dayFixes) else { return false }
        dayLastKey = page.key
        dayTakeTaps(page)
        guard let look = FieldBook.dayLook(page, placed: dayPlaced) else { return false }
        dotAllSaid = ""; dotDayPicked = ""
        dotDay = page
        dotLook = look
        // A breadcrumb he had called a source before the app closed: its sources are asked for again.
        for item in page.items where item.needs == true { Task { await dayFetch(item.id) } }
        return true
    }
    /// His taps on the map that day put work on its source, once for each piece of work (DotWork.dayTapPlaces).
    private func dayTakeTaps(_ page: DotDayPage) {
        let now = DotWork.dayTapPlaces(page, placed: dayPlaced, used: dayTapsUsed)
        guard now.used != dayTapsUsed else { return }
        dayTapsUsed = now.used
        dayPlaced = now.placed                              // (kept on the iPad by its own didSet, with the taps used)
    }
    /// The page as it stands is kept on this iPad (or, with nothing on it, its file is taken away). Not while the
    /// page is being set up or cleared (dayFor is nil then).
    private func dayKeep() {
        guard dayFor != nil, let serial = daySerial else { return }
        let kept = DayKept(placed: dayPlaced, fixes: dayFixes, tapsUsed: dayTapsUsed.sorted())
        if kept.isEmpty { dayShelf.remove(serial) } else { _ = dayShelf.save(serial, kept) }
        dayUnsaved = !dayPlaced.isEmpty || !dayFixes.isEmpty
    }
    /// "START THIS DAY OVER" (App 29g): everything he placed and changed on the day he is looking at is dropped, and the
    /// day is laid out again as it came in (his taps on the map put their work back on its sources). Other days, and
    /// anything already saved, are untouched.
    var dayHasMine: Bool { dotDay.map { DotWork.dayHasMine($0, placed: dayPlaced, fixes: dayFixes) } ?? false }
    func dayStartOver() {
        guard let page = dotDay else { return }
        let left = DotWork.dayLeft(DayKept(placed: dayPlaced, fixes: dayFixes, tapsUsed: dayTapsUsed.sorted()), without: page)
        dayTapsUsed = Set(left.tapsUsed)
        dayFixes = left.fixes
        dayPlaced = left.placed
        dotDayPicked = ""; dotAllSaid = ""; dayAdding = false; dayPile = []
        dayAgain()
    }
    /// The save screen: what the day adds up to, and anything he is warned of. He saves from there, or goes back.
    func daySaveOpen() {
        guard !dotSaving, let book = book, let page = dotDay else { return }
        if page.truck == true { daySave = TruckDay.save(page, placed: dayPlaced, sprays: truckSprays); return }
        daySave = (try? book.dotDaySave(page.key, placed: dayPlaced, fixes: dayFixes)) ?? nil
    }
    func daySaveClose() { daySave = nil }
    /// The page is drawn again as it stands (the map does not move: MapLook.fitKey).
    private func dayDraw() {
        guard let page = dotDay, let look = FieldBook.dayLook(page, placed: dayPlaced, picked: dotDayPicked, go: dayGoTo, goCount: dayGoCount, show: dayShowTo, showCount: dayShowCount) else { return }
        dotLook = look
    }
    /// GO TO ONE NUMBER (App 31g). He tapped a piece of work in the save screen's amber box: it is the one he is
    /// working on, and the map moves to it and its sources. (The only time the day page moves the map by itself after
    /// it has opened: he asked to be taken there. The count makes a second tap on the same one move it again.)
    func dayGo(_ id: String) {
        guard let item = dotDay?.items.first(where: { $0.id == id }) else { return }
        dayGoTo = id
        dayGoCount += 1
        dayTap(String(item.n))
        if dotDayPicked != String(item.n) { dayDraw() }       // (the tap did not pick it: still take him there)
    }
    /// "NEXT" AND "GO TO" (App 39). That piece of work is the one he is on. Its number is brought into sight if it is
    /// out of sight; the map is never zoomed for it (he keeps the view he chose).
    func dayShow(_ id: String) {
        guard let item = dotDay?.items.first(where: { $0.id == id }) else { return }
        dayShowTo = id
        dayShowCount += 1
        dayTap(String(item.n))
    }
    /// AN ANSWER LETS THE PIECE OF WORK GO (App 39): nothing is picked, and every number is bright again, asking for
    /// the next tap. One that still needs something (no amount) stays the one he is on (DotWork.dayLetGo).
    private func dayLetGo() {
        // (App 40) NOT in a pile: there the next one cannot be tapped on the map, so its card stays and "Next" walks the pile.
        if dayInPile { return }
        if let item = dayItem, !DotWork.dayLetGo(item, dayPlaced) { return }
        dotDayPicked = ""
    }
    /// He tapped the day page: a number (it is the one he is working on), two numbers at once (nothing, and he is
    /// told why), or a lit source (the piece of work he is working on goes on it).
    func dayTap(_ what: String) {
        guard dotDay != nil else { return }
        // On more than one number: none is picked. He is shown them as a list (the pile the map has just named) and
        // picks one by its own line. He is never told to zoom in (App 40).
        if what == DotWork.allTooClose { dotAllSaid = ""; dayAdding = false; dotDayPicked = ""; dayDraw(); return }
        dotAllSaid = ""
        if what.isEmpty { dayPileClose() }          // (a tap on nothing, or a lone card's X: he is done with it, and with any pile)
        if what.hasPrefix(DotWork.daySourcePrefix) {
            let source = String(what.dropFirst(DotWork.daySourcePrefix.count))
            guard let item = dayItem, item.cands.contains(where: { $0.id == source }) else { return }
            let onNow = DotWork.daySources(item, dayPlaced)
            // (A tap on a lit source means "THIS one": the work is on it and on no other, also when it was on several.
            // For a while, App 31a to 31f, a tap on one of several took it OFF that one. That read backwards.)
            if dayAdding {
                // A truck's spray: on sources it touched, or on ones close by, never both (the Hub's own limit).
                if item.truck == true && !TruckDay.mayAdd(item, source: source, to: onNow) { dotAllSaid = DotWork.dayNotBothWords; dayAdding = false; return }
                // "Add another source": it stays on what it is on, and is on this one as well.
                var did = dayPlaced[item.id] ?? DayPlaced(source: DotWork.dayNow(item, dayPlaced).source, more: item.onMore ?? [])
                if did.source.isEmpty { did.source = source } else if did.source != source && !did.more.contains(source) { did.more.append(source) }
                did.none = false
                did.mistake = nil           // (put on a source: it is no mistake)
                dayPlaced[item.id] = did
            } else {
                dayPlaced[item.id] = DayPlaced(source: source)
            }
            dayAdding = false
            dayLetGo()                  // it is placed: every number is bright again, asking for the next tap (App 27b), unless it still needs something
        } else {
            dayAdding = false
            dotDayPicked = what
            // A breadcrumb that is a source, whose sources the Hub has not handed over: they are fetched now.
            if let item = dayItem, item.needs == true { Task { await dayFetch(item.id) } }
        }
        dayDraw()
    }
    /// The card's three buttons, for the piece of work he is working on.
    func dayNotOnSource() { guard let item = dayItem else { return }; dayPlaced[item.id] = DayPlaced(none: true); dayLetGo(); dayDraw() }
    func dayTakeOff() { guard let item = dayItem else { return }; dayPlaced[item.id] = DayPlaced(); dayDraw() }
    func dayUndo() { guard let item = dayItem else { return }; dayPlaced[item.id] = nil; dayDraw() }
    /// The counts as they stand.
    var dayCounts: DotDayCounts? { dotDay.map { DotWork.dayCounts($0, dayPlaced) } }

    // THE CARD'S CHANGES (App 29): a product, an amount, a method, a mistake, and a slot with no product yet. The page
    // is laid out again with them (a line reads as it stands now), and the map is drawn again without moving.
    private func dayAgain() {
        if dotDay?.truck == true {
            // A truck's page: laid out again from the count as it stands.
            guard let page = dotDay, let made = truckPage(page.key) else { return }
            truckSprays = made.sprays
            dotDay = made.page
            dayDraw()
            return
        }
        guard let book = book, let page = dotDay, let now = try? book.dotDay(page.key, fixes: dayFixes) else { return }
        dayTakeTaps(now)                                    // (a breadcrumb just called a source, its sources just arrived: his taps on them)
        dotDay = now
        dayDraw()
    }
    func dayChange(_ work: String, to fix: DotFix) { dayFixes.fix[work] = fix; dayAgain() }
    func dayMistake(_ work: String, _ wrong: Bool) { dayMistakeAll([work], wrong) }
    /// (App 44) A WHOLE PILE AT ONCE: every one of these is a mistake, or none of them is. One pass over the day, and
    /// nothing is left picked: he is back at the pile's list, which shows what he did.
    func dayMistakeAll(_ works: [String], _ wrong: Bool) {
        guard !works.isEmpty, let page = dotDay else { return }
        if page.truck == true {
            // (App 45) A TRUCK'S SPRAY is marked in what he did on the page: on no source, and a mistake. Taken back:
            // nothing is kept for it, and it stands as the Hub worked it out.
            var placed = dayPlaced
            for work in works where page.items.contains(where: { $0.id == work }) { placed[work] = wrong ? DayPlaced(mistake: true) : nil }
            dayPlaced = placed
        } else {
            var fixes = dayFixes
            for work in works {
                var fix = fixes.fix[work] ?? DotFix()
                fix.mistake = wrong
                // (Taken back, with nothing else changed on its card: nothing is kept for it.)
                fixes.fix[work] = fix == DotFix() ? nil : fix
            }
            dayFixes = fixes
        }
        dayAdding = false
        if wrong { dotDayPicked = "" }
        dayAgain()
    }
    func dayName(slot key: String, product: String) { dayFixes.slots[key] = product; dayAgain() }

    // MORE THAN ONE SOURCE, A BREADCRUMB'S KIND AND DRAINS, AND AN ADDED PRODUCT (App 29b).
    @Published private(set) var dayAdding = false         // "Add another source": the next source he taps is added, not swapped
    /// "All 3 it touched": the piece of work he is on goes on every source it touched.
    func dayAllTouched() {
        guard let item = dayItem else { return }
        let all = DotWork.dayTouched(item)
        guard let first = all.first else { return }
        dayPlaced[item.id] = DayPlaced(source: first, more: Array(all.dropFirst()))
        dayAdding = false
        dayLetGo()
        dayDraw()
    }
    func dayAddAnother() { guard dayItem != nil else { return }; dayAdding = true }
    /// A breadcrumb is a source or a route. A source the Hub has not handed the sources of: they are fetched.
    func dayKind(_ work: String, _ kind: String) {
        dayFixes.kind[work] = kind
        dayPlaced[work] = nil
        dayAgain()
        if dotDay?.items.first(where: { $0.id == work })?.needs == true { Task { await dayFetch(work) } }
    }
    private var dayGetting: Set<String> = []
    private func dayFetch(_ work: String) async {
        guard !dayGetting.contains(work), let book = book, let with = dotPass else { return }
        dayGetting.insert(work)
        defer { dayGetting.remove(work) }
        switch await review.ask("dot_review_data", with.pass, ["also_source": [work]]) {
        case .yes(let data, _):
            guard (try? book.dotAddSources(data, asked: [work], last: true)) == true else { dotAllSaid = DotWork.noSignalWords; return }
            dayAgain()
        case .tooMany: dotAllSaid = DotWork.busyWords
        case .closed, .noSignal: dotAllSaid = DotWork.noSignalWords
        }
    }
    /// His one answer for all the storm drains on a breadcrumb's path (nil: not said, after all).
    func dayDrains(_ work: String, _ treated: Bool?) { dayFixes.drains[work] = treated; dayAgain() }
    /// A product added to a piece of work, beside its own (the same product again: its amount is the new one).
    func dayAdd(_ work: String, _ product: DotAdded) {
        var list = (dayFixes.added[work] ?? []).filter { $0.product != product.product }
        guard list.count < DotWork.addMost else { return }
        list.append(product)
        dayFixes.added[work] = list
        dayAgain()
    }
    func dayTakeOffProduct(_ work: String, _ product: String) {
        let list = (dayFixes.added[work] ?? []).filter { $0.product != product }
        dayFixes.added[work] = list.isEmpty ? nil : list
        dayAgain()
    }
    /// What he has typed for a piece of work so far, to open its card with.
    func dayFix(_ item: DotDayItem) -> DotFix {
        DotFix(typed: item.amount ?? "", unit: item.unit ?? "", mistake: false, product: item.product ?? "", method: item.method ?? "")
    }

    /// SAVE THE DAY (App 28). His tap on the button, which says what he is signing, is his word for the whole day.
    /// Kept on this iPad first and sent after, as every DOT answer is: no signal loses nothing, and never asks again.
    /// truck: for a truck's day, whether that truck can hand its log over now (the caller knows what is in reach).
    /// True: a truck's day was saved and its log is to be taken and sent NOW (Save sends: App 31b).
    @discardableResult func saveDay(truck reach: TruckDay.Reach = .away) async -> Bool {
        daySave = nil
        if dotDay?.truck == true { return saveTruckDay(reach) && reach == .sending }
        guard !dotSaving, let book = book, let with = dotPass, let page = dotDay,
              let made = try? book.dotDaySends(page.key, placed: dayPlaced, fixes: dayFixes), !made.sends.isEmpty else { return false }
        dotSaving = true
        defer { dotSaving = false }
        let counts = DotWork.dayCounts(page, dayPlaced)
        let fresh = made.sends.map { DotSend(id: UUID().uuidString, serial: with.serial, upload: with.pass.upload, key: with.pass.key, body: $0.body, work: $0.work) }
        guard dotQueue.save(dotQueue.load() + fresh) else {
            dayResult = DotResult(words: DotWork.notKeptWords, small: "", good: false, refused: "", more: false)
            return false
        }
        // The day's answers are in the queue now.
        let tally = await sendDotWaiting()
        dayResult = DotWork.result(tally, said: DotWork.daySaidWords(counts), more: page.days.count > 1)
        dotSaved(tally)
        dotHideMap()
        // Saved: this day's page is finished with. What he had done on another day's page stays kept on the iPad,
        // and is there again when that day is opened (DotWork.dayLeft).
        let left = DotWork.dayLeft(DayKept(placed: dayPlaced, fixes: dayFixes, tapsUsed: dayTapsUsed.sorted()), without: page)
        dayFor = nil
        if left.isEmpty { dayShelf.remove(with.serial) } else { _ = dayShelf.save(with.serial, left) }
        dayPlaced = [:]; dayFixes = DayFixes(); dayTapsUsed = []
        dayUnsaved = !left.placed.isEmpty || !left.fixes.isEmpty
        dotOffer = nil
        dotData = nil
        return false
    }
    /// SAVE A TRUCK'S DAY (App 31a). His tap on the button, which says what he is signing, is his word for every spray
    /// on the page. Written as the answers the list review writes, kept on this iPad at once; they go to the Hub by
    /// themselves, and the Hub checks each one against its own view of the spray (roundIfDue), as before.
    private func saveTruckDay(_ reach: TruckDay.Reach) -> Bool {
        guard !dotSaving, let page = dotDay, !dayTruck.isEmpty else { return false }
        let counts = DotWork.dayCounts(page, dayPlaced)
        let made = TruckDay.answers(page, placed: dayPlaced, sprays: truckSprays, now: Date())
        guard !made.isEmpty, say(made) else {
            dayResult = DotResult(words: DotWork.notKeptWords, small: "", good: false, refused: "", more: false)
            return false
        }
        let serial = dayTruck
        let name = dayName
        let more = page.days.count > 1
        dotHideMap()
        // Saved: this day's page is finished with. What he had done on another day's page stays kept.
        let left = DotWork.dayLeft(DayKept(placed: dayPlaced, fixes: dayFixes, tapsUsed: []), without: page)
        dayFor = nil
        if left.isEmpty { dayShelf.remove(serial) } else { _ = dayShelf.save(serial, left) }
        dayPlaced = [:]; dayFixes = DayFixes(); dayTapsUsed = []
        dayUnsaved = !left.placed.isEmpty
        dayTruck = ""; truckSprays = [:]
        dayResult = DotResult(words: DotWork.savedWords, small: [DotWork.daySaidWords(counts), TruckDay.savedSmall(reach, name: name)].filter { !$0.isEmpty }.joined(separator: " "), good: true, refused: "", more: more)
        return true
    }
    /// He tapped Done on the day's result: the DOT's work is asked for again (another day may be waiting).
    func dayFinish(_ dot: LastDot?) async {
        dayResult = nil
        await askDot(dot)
    }
    /// The piece of work he tapped there.
    var dayItem: DotDayItem? { dotDay?.items.first { String($0.n) == dotDayPicked } }


    // MARK: Saving the DOT review


    /// Send the DOT answers waiting on this iPad, oldest first, each with the pass it was answered under. Once one
    /// has failed, the ones after it wait too: they go in order, or not at all (the review's own sendWaiting).
    @discardableResult
    func sendDotWaiting() async -> DotTally {
        var tally = DotTally()
        let all = dotQueue.load()
        guard !dotSending, !all.isEmpty else { dotWaiting = all.reduce(0) { $0 + $1.work }; return tally }
        dotSending = true
        dotTried = Date()
        defer { dotSending = false }
        var keep: [DotSend] = []
        for entry in all {
            if !keep.isEmpty { keep.append(entry); tally.waiting += entry.work; continue }
            let body = ((try? JSONSerialization.jsonObject(with: entry.body)) as? [String: Any]) ?? [:]
            switch await review.ask("dot_review_answers", KeptPass(upload: entry.upload, key: entry.key, at: 0), body) {
            case .yes(_, let top):
                tally.saved += entry.work
                tally.refused += (top["refused"] as? NSNumber)?.intValue ?? 0
            case .closed:
                tally.tooLate += entry.work                 // the Hub will never take these: they are not kept asking
            case .tooMany:
                keep.append(entry); tally.waiting += entry.work; tally.busy = true
            case .noSignal:
                keep.append(entry); tally.waiting += entry.work
            }
        }
        _ = dotQueue.save(keep)
        dotWaiting = tally.waiting
        return tally
    }

    /// Asked every ten seconds while the map is up: answers still waiting are tried again, at most every half
    /// minute. With nothing waiting the Hub is asked nothing. When the last have gone, the DOT's work is asked for.
    func dotSendDue(_ dot: LastDot?) async {
        guard stage == .map, dotWaiting > 0 || !dotQueue.load().isEmpty else { return }
        if let tried = dotTried, Date().timeIntervalSince(tried) < 30 { return }
        let tally = await sendDotWaiting()
        dotSaved(tally)
        if tally.waiting == 0 { await askDot(dot) }
    }

    /// The Hub took DOT answers: the map is asked for again NOW, so what he treated turns green and its card shows
    /// the total, without waiting for the next look (as after a truck's answers: roundIfDue). On its own, so the
    /// save's result is on the screen at once and the map follows it. (And an answer may have used one of his taps.)
    private func dotSaved(_ tally: DotTally) {
        guard DotWork.mapAgain(tally) else { return }
        leftDue = true
        Task { await refresh() }
    }


    func dotAmount(_ typed: String) -> String { book?.dotAmount(typed) ?? "" }


    /// A log was delivered: ask the Hub now, not at the next half minute.
    func logDelivered() async {
        roundTried = nil
        await roundIfDue()
    }

    // MARK: - Showing the spray he is asked about (App 8)



    /// A new day began while the app was open: the colours are worked out again.
    private func newDay() {
        // (A mark the Hub holds stands on the map for its own day only: yesterday's come off.)
        if picture != nil && day != FieldStore.dayWord(Date()) { recolor(); showTaps() }
    }

    private func recolor() {
        guard let book = book, var now = plain, let colors = try? book.colors() else { return }
        let before = now.sources.map { $0.color }
        FieldStore.paint(&now, colors)
        day = FieldStore.dayWord(Date())
        if before == now.sources.map({ $0.color }) { return }
        setPicture(now)
        drawn += 1
        writeCard()
    }

    // MARK: - Marking a source (Field/Taps.swift)

    /// Put a picture on the map: the Hub's colours, with his marks over them.
    private func setPicture(_ now: MapPicture) {
        plain = now
        picture = dressed(now, taps)
        drawChat()
    }

    /// The Hub's colours, with his marks over them, and over those a day's drains if he is looking them over.
    private func dressed(_ base: MapPicture, _ mine: [FieldTap]) -> MapPicture {
        Finish.dressOver(Taps.dress(base, mine, now: Date()), over)
    }

    /// "See them on the map" (Field/Finish.swift): show these drains by themselves, each taken out or not.
    /// nil: back to the map as it was. Gives the places of the ones that are on this iPad's map.
    @discardableResult
    func lookOver(_ drains: [String: Bool]?) -> [CLLocationCoordinate2D] {
        over = drains
        guard let base = plain else { return [] }
        picture = dressed(base, taps)
        drawn += 1
        guard let drains = drains else { return [] }
        return base.sources.filter { $0.kind == "sd" && drains[Taps.key($0.id)] != nil }.compactMap { $0.point }
    }

    /// The source with this number on the map, as a tap names it.
    func source(_ n: Int) -> (kind: String, id: String)? {
        guard let found = plain?.sources.first(where: { $0.n == n }) else { return nil }
        return (found.kind, found.id)
    }

    /// Read his marks off this iPad, let go of the ones that have done their job, and show them:
    /// on the map, and the count still waiting to go.
    private func showTaps() {
        let now = Date()
        let all = tapBook.load()
        let kept = Taps.tidy(all, who: who, now: now)
        if kept != all { _ = tapBook.save(kept) }
        let mine = Taps.mine(kept, who: who)
        if mine != taps { taps = mine }
        // His larvae and pupae marks, the same way: let go of the ones that have stood their day, show today's.
        let everySpot = spotBook.load()
        let keptSpots = Spots.tidy(everySpot, who: who, now: now)
        if keptSpots != everySpot { _ = spotBook.save(keptSpots) }
        let mySpots = Spots.mine(keptSpots, who: who)
        let standing = mySpots.filter { Spots.stands($0, now: now) }
        if standing != spots { spots = standing }
        // His chat lines still on this iPad, and the bubbles.
        let myChat = Chat.mine(chatBook.load(), who: who)
        if myChat != chatMine { chatMine = myChat }
        drawChat()
        // What is still on this iPad, in one line: taps, then larvae and pupae marks, then chat lines, then flags, then new sources.
        let left = Taps.left(mine, now: now), spotsLeft = Spots.left(mySpots, now: now), chatLeft = Chat.left(myChat, now: now)
        // His flags still on this iPad, and the Hub's less the ones he has removed.
        let myFlags = Flags.mine(flagBook.load(), who: who)
        let waiting = Flags.waiting(myFlags)
        if waiting != flagsWaiting { flagsWaiting = waiting }
        if flags != nil {
            let seen = Flags.shown(hubFlags, myFlags)
            if seen != flags { flags = seen }
        }
        // The sources he built that are still on this iPad, and the Hub's waiting ones less those.
        let myAdds = Adds.mine(addBook.load(), who: who)
        if myAdds != addsWaiting { addsWaiting = myAdds }
        if pending != nil {
            let seen = Adds.shown(hubPending, myAdds)
            if seen != pending { pending = seen }
        }
        let words = [Taps.leftWords(left), Spots.leftWords(spotsLeft), Chat.leftWords(chatLeft), Flags.leftWords(myFlags), Adds.leftWords(myAdds)].filter { !$0.isEmpty }.joined(separator: " ")
        if words != tapsWords { tapsWords = words }
        let late = left.late || left.refused > 0 || spotsLeft.late || spotsLeft.refused > 0 || chatLeft.late || chatLeft.refused > 0
        if late != tapsLate { tapsLate = late }
        guard let base = plain else { return }
        let made = dressed(base, mine)
        if made.sources.map({ $0.color }) != (picture?.sources.map { $0.color } ?? []) {
            picture = made
            drawn += 1
        }
    }

    /// The source he has picked on the map, as a mark names it.
    private var pickedSource: MapSource? {
        guard let n = picked else { return nil }
        return plain?.sources.first { $0.n == n }
    }

    /// The mark standing on the source he has picked, if he made one.
    var pickedTap: FieldTap? {
        guard let source = pickedSource else { return nil }
        return Taps.live(taps, kind: source.kind, source: source.id, now: Date())
    }

    /// Who is marking, for the card: his name and his units.
    var tapWho: String {
        let names = (myUnits ?? []).map { serial in units.first(where: { $0.serial == serial })?.name ?? "" }.filter { !$0.isEmpty }
        return Taps.whoWords(name: myName, unitNames: names)
    }

    /// He said Treated or Observed for the source he has picked. Kept on this iPad at once, then sent.
    /// False: it could not be made or kept (the card says so). True: the card closes; the source's new colour is his proof.
    func mark(_ what: String) -> Bool {
        guard let source = pickedSource,
              let made = Taps.make(id: UUID().uuidString, who: who, name: myName, units: myUnits, kind: source.kind, source: source.id,
                                   what: what, place: here, mine: taps, now: Date()),
              tapBook.save(tapBook.load() + [made]) else { return false }
        showTaps()
        picked = nil
        Task { await sendTaps() }
        return true
    }

    /// He took a mark back.
    func takeBack(_ tap: FieldTap) {
        _ = tapBook.save(Taps.takeBack(tapBook.load(), tap))
        showTaps()
        picked = nil
        Task { await sendTaps() }
    }

    /// Send what is waiting. Safe to call at any time: one send at a time, and a send that fails changes nothing.
    func sendTaps() async {
        guard stage == .map, !sendingTaps, !who.isEmpty else { return }
        sendingTaps = true
        defer { sendingTaps = false; showTaps() }
        let asker = who
        let out = Taps.toSend(Taps.mine(tapBook.load(), who: asker))
        if !out.isEmpty {
            switch await door.ask("field_tap", with: ["p_taps": out.map { Taps.wire($0) }]) {
            case .ok(let data):
                changeTaps { Taps.held($0, Taps.ids(data)) }
                leftDue = true
            case .hubSaidNo:
                // One mark in the bunch is one the Hub will not take. Send them one at a time, so the rest get through.
                oneByOne: for tap in out {
                    switch await door.ask("field_tap", with: ["p_taps": [Taps.wire(tap)]]) {
                    case .ok(let data): changeTaps { Taps.held($0, Taps.ids(data)) }; leftDue = true
                    case .hubSaidNo: changeTaps { Taps.refused($0, [tap.id]) }
                    default: break oneByOne
                    }
                }
            default:
                return
            }
        }
        let back = Taps.toTakeBack(Taps.mine(tapBook.load(), who: asker))
        if !back.isEmpty, case .ok(let data) = await door.ask("field_tap_back", with: ["p_ids": back.map { $0.id }]) {
            let gone = Taps.ids(data)
            if !gone.isEmpty { changeTaps { Taps.gone($0, gone) }; leftDue = true }
        }
        // A tap of his just reached the Hub, or left it: his count of taps not finished is asked for now.
        if leftDue { await askLeft() }
    }

    // MARK: - Flags (Field/Flags.swift)

    /// Ask the Hub for the flags. The first time, on coming back, and after he drops or removes one: the whole list.
    /// By the clock only "any dropped or removed since?", and nothing comes back when there was none. False: no answer.
    @discardableResult
    func askFlags() async -> Bool {
        guard stage == .map, !who.isEmpty else { return false }
        let asker = who
        var since: Any = NSNull()
        if !flagsDue, let stamp = flagsStamp { since = stamp }
        guard case .ok(let data) = await door.ask("field_flags_live", with: ["p_since": since]), who == asker,
              let answer = Flags.answer(data) else { return false }
        switch answer {
        case .fresh(let list, let stamp, let days):
            flagsStamp = stamp.isEmpty ? nil : stamp
            flagDays = days
            setFlags(list)
        case .unchanged:
            if flags == nil { return false }
            setFlags(hubFlags)             // (one that has stood its days comes off, with nothing asked)
        }
        flagsDue = false
        return true
    }

    private func setFlags(_ list: [HubFlag]) {
        hubFlags = Flags.standing(list, days: flagDays, now: Date())
        let seen = Flags.shown(hubFlags, Flags.mine(flagBook.load(), who: who))
        if seen != flags { flags = seen }
    }

    /// He dropped a flag. It is KEPT on this iPad first, so it works with no signal, and sent at once if there is
    /// signal. Not sent: it goes by itself when signal returns. He is never told to tap again.
    func dropFlag(id: String, lat: Double, lon: Double, note: String) async -> FlagDrop {
        guard let made = Flags.make(id: id, who: who, name: myName, lat: lat, lon: lon, note: note, now: Date()),
              flagBook.save(Flags.keep(flagBook.load(), made)) else { return .notKept }
        showTaps()
        await sendFlags()
        guard let still = flagBook.load().first(where: { $0.id == made.id }) else { return .dropped }
        if still.refused {
            // The Hub will not have it, and he is being told so now: nothing of it stays here.
            _ = flagBook.save(Flags.gone(flagBook.load(), made.id))
            showTaps()
            return .refused
        }
        return .kept
    }

    /// He removed a flag (anyone of the district can). Off this map at once; the Hub is told now, or when signal returns.
    func removeFlag(_ id: String) {
        _ = flagBook.save(Flags.removed(flagBook.load(), id: id, who: who, name: myName, now: Date()))
        showTaps()
        Task { await sendFlags() }
    }

    /// The flag with this id, for its card: one of the Hub's, or one of his own still on this iPad.
    func flag(_ id: String?) -> (flag: HubFlag, waiting: Bool, refused: Bool)? {
        guard let id = id else { return nil }
        if let mine = flagsWaiting.first(where: { $0.id == id }) { return (Flags.asHub(mine), true, mine.refused) }
        if let hub = flags?.first(where: { $0.id == id }) { return (hub, false, false) }
        return nil
    }

    /// Send what is waiting. Safe to call at any time: one send at a time, a send that fails changes nothing,
    /// and with nothing waiting the Hub is not asked anything.
    func sendFlags() async {
        guard stage == .map, !sendingFlags, !who.isEmpty else { return }
        let asker = who
        let mine = Flags.mine(flagBook.load(), who: asker)
        let drops = Flags.toDrop(mine), removes = Flags.toRemove(mine)
        guard !drops.isEmpty || !removes.isEmpty else { return }
        sendingFlags = true
        var told = false
        defer { sendingFlags = false }
        sending: do {
            for one in drops {
                switch await door.ask("field_flag_add", with: ["p_flag": Flags.wire(id: one.id, lat: one.lat, lon: one.lon, note: one.note, by: one.by)]) {
                case .ok:
                    // The Hub has it: it is one of the Hub's flags now, drawn at once from what he sent.
                    hubFlags = Flags.dropped(hubFlags, id: one.id, lat: one.lat, lon: one.lon, note: one.note, by: one.by, now: Date())
                    _ = flagBook.save(Flags.gone(flagBook.load(), one.id))
                    told = true
                case .hubSaidNo:
                    _ = flagBook.save(Flags.refused(flagBook.load(), one.id))
                default:
                    break sending
                }
            }
            for one in removes {
                switch await door.ask("field_flag_remove", with: ["p_id": one.id, "p_by": one.by]) {
                case .ok, .hubSaidNo:
                    // Removed (or the Hub says there is nothing to remove): nothing more to tell.
                    hubFlags = hubFlags.filter { $0.id != one.id }
                    _ = flagBook.save(Flags.gone(flagBook.load(), one.id))
                    told = true
                default:
                    break sending
                }
            }
        }
        guard who == asker else { return }
        setFlags(hubFlags)
        showTaps()
        if told {
            flagsDue = true
            await askFlags()
        }
    }

    // MARK: - Chat on a source (Field/Chat.swift)

    /// The source he has picked, as its chat is kept: "kind:id" with the id in small letters.
    private var chatKey: String? { pickedSource.map { $0.kind + ":" + Taps.key($0.id) } }

    /// The bubbles, from what the Hub last said and what is still on this iPad, each where its source is.
    private func drawChat() {
        guard let base = plain else { if !bubbles.isEmpty { bubbles = [] }; return }
        var places: [String: MapSource] = [:]
        for s in base.sources { places[s.kind + ":" + Taps.key(s.id)] = s }
        let made: [MapBubble] = Chat.bubbles(chatCounts, chatMine, now: Date()).compactMap { b in
            guard let source = places[b.kind + ":" + b.id], let at = FieldStore.centre(of: source) else { return nil }
            return MapBubble(key: b.kind + ":" + b.id, lat: at.latitude, lon: at.longitude, words: Chat.bubbleWords(b.n), wait: b.wait, from: Chat.from[b.kind] ?? 12)
        }
        if made != bubbles { bubbles = made }
    }

    /// Where a source's bubble stands: on a point, or in the middle of a field's or a line's own box.
    static func centre(of source: MapSource) -> CLLocationCoordinate2D? {
        if let at = source.point { return at }
        var every: [CLLocationCoordinate2D] = []
        for rings in source.areas { for ring in rings { every.append(contentsOf: ring) } }
        for line in source.lines { every.append(contentsOf: line) }
        guard let first = every.first else { return nil }
        var south = first.latitude, north = first.latitude, west = first.longitude, east = first.longitude
        for p in every {
            south = min(south, p.latitude); north = max(north, p.latitude)
            west = min(west, p.longitude); east = max(east, p.longitude)
        }
        return CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2)
    }

    /// Ask the Hub which sources have chat. The first time, and after anything of his own changed it: every count.
    /// After that only "anything said or cleared since?", and nothing comes back when there was not. False: no answer.
    @discardableResult
    func askChat() async -> Bool {
        guard stage == .map, !who.isEmpty else { return false }
        let asker = who
        var since: Any = NSNull()
        if !chatDue, let stamp = chatStamp { since = stamp }
        guard case .ok(let data) = await door.ask("source_chat_counts", with: ["p_since": since]), who == asker,
              let answer = Chat.counts(data) else { return false }
        switch answer {
        case .fresh(let counts, let stamp):
            chatCounts = counts
            chatStamp = stamp.isEmpty ? nil : stamp
            chatDue = false
            drawChat()
            // Something was said or cleared: a card left open reads its lines again.
            await readChat()
        case .unchanged:
            if chatCounts == nil { return false }
            chatDue = false
        }
        return true
    }

    /// Read the Hub's lines for the source he has picked. Asked only when it is known to have some (or when the app
    /// was never told), and not again until something in the district's chat changes.
    func readChat() async {
        guard let source = pickedSource, let key = chatKey else { return }
        if Chat.count(chatCounts, kind: source.kind, source: source.id) == 0 { chatHub = []; chatFailed = false; return }
        if let had = chatRead, had.key == key, had.stamp == chatStamp { chatHub = had.lines; chatFailed = false; return }
        let stamp = chatStamp
        let answer = await door.ask("source_chat_lines", with: ["p_kind": source.kind, "p_source": source.id])
        guard chatKey == key else { return }          // he has picked another source since
        if case .ok(let data) = answer, let lines = Chat.lines(data) {
            chatHub = lines
            chatFailed = false
            chatRead = (key, stamp, lines)
        } else {
            chatFailed = true
        }
    }

    /// Read the picked source's confirmed work from the Hub (field_source_history) and have the Hub's own file make its
    /// card of it (Field/History.swift). A source never treated has no "Last" line: nothing is shown and nothing asked.
    /// No answer: the copy this iPad last saw of that source, and words that say so and how old it is.
    func readHistory() async {
        guard let source = pickedSource, let key = chatKey, let book = book else { return }
        guard let last = card.first(where: { $0.cls == "last" })?.text else { history = HistoryCard(); return }
        if let had = historyRead, had.key == key, had.last == last { return }
        let asker = who
        let kept = History.find(historyBook.load(), who: asker, key: key)
        if history.days.isEmpty {
            history = HistoryCard(days: kept.flatMap { try? book.history(lines: $0.lines, products: products) } ?? [], note: History.readingWords)
        }
        if products == nil { _ = await askProducts() }          // (the list the amounts are read through; without it they show as typed)
        let answer = await door.ask("field_source_history", with: ["p_kind": source.kind, "p_id": source.id])
        guard chatKey == key, who == asker else { return }      // he has picked another source since, or signed out
        if case .ok(let data) = answer, let lines = History.lines(data), let days = try? book.history(lines: lines, products: products) {
            history = HistoryCard(days: days, note: "")
            historyRead = (key, last)
            _ = historyBook.save(History.keep(historyBook.load(), who: asker, key: key, lines: lines, now: Date()))
        } else {
            let days = kept.flatMap { try? book.history(lines: $0.lines, products: products) } ?? []
            if let kept = kept, !days.isEmpty {
                history = HistoryCard(days: days, note: History.staleWords(read: kept.read, now: Date()))
            } else {
                history = HistoryCard(days: [], note: History.nothingWords)
            }
        }
    }

    /// What the card of the picked source shows of its chat.
    var chatCard: (lines: [ShownChat], note: String) {
        guard let source = pickedSource else { return ([], "") }
        return Chat.card(waiting: Chat.waiting(chatMine, kind: source.kind, source: source.id), hub: chatHub,
                         count: Chat.count(chatCounts, kind: source.kind, source: source.id), failed: chatFailed)
    }

    /// He tapped Send on the picked source's card. Kept on this iPad at once, then sent. False: not kept.
    func say(chat words: String) -> Bool {
        guard let source = pickedSource,
              let made = Chat.make(id: UUID().uuidString, who: who, name: myName, kind: source.kind, source: source.id, words: words, now: Date()),
              chatBook.save(chatBook.load() + [made]) else { return false }
        showTaps()
        Task { await sendChat() }
        return true
    }

    /// Send what is waiting. Safe to call at any time: one send at a time, and a send that fails changes nothing.
    func sendChat() async {
        guard stage == .map, !sendingChat, !who.isEmpty else { return }
        let asker = who
        let out = Chat.toSend(Chat.mine(chatBook.load(), who: asker))
        guard !out.isEmpty else { return }
        sendingChat = true
        var went = false
        switch await door.ask("source_chat_say", with: ["p_lines": out.map { Chat.wire($0) }]) {
        case .ok(let data):
            let held = Taps.ids(data)
            if !held.isEmpty { went = true; _ = chatBook.save(Chat.held(chatBook.load(), held)) }
        case .hubSaidNo:
            // One line in the bunch is one the Hub will not take. Send them one at a time, so the rest get through.
            oneByOne: for line in out {
                switch await door.ask("source_chat_say", with: ["p_lines": [Chat.wire(line)]]) {
                case .ok(let data):
                    let held = Taps.ids(data)
                    if !held.isEmpty { went = true; _ = chatBook.save(Chat.held(chatBook.load(), held)) }
                case .hubSaidNo:
                    _ = chatBook.save(Chat.refused(chatBook.load(), line.id))
                default:
                    break oneByOne
                }
            }
        default:
            break
        }
        sendingChat = false
        // A line of his reached the Hub: every count is asked for again, and the open card reads its lines again.
        if went { chatDue = true; chatRead = nil; await askChat() }
        showTaps()
    }

    /// He cleared a line. One still on this iPad is simply forgotten (the Hub never had it). One the Hub holds needs
    /// signal. False: not cleared.
    func clear(chat line: ShownChat) async -> Bool {
        if line.waiting {
            _ = chatBook.save(chatBook.load().filter { $0.id != line.id })
            showTaps()
            return true
        }
        guard case .ok = await door.ask("source_chat_clear", with: ["p_id": line.id, "p_by": myName]) else { return false }
        // Gone from this card at once (whether he cleared it or someone had already); the count follows.
        chatHub = (chatHub ?? []).filter { $0.id != line.id }
        chatRead = nil
        chatDue = true
        await askChat()
        return true
    }

    // MARK: - Larvae and pupae marks (Field/Spots.swift)

    /// He tapped Larvae or Pupae with the pin on a spot. Kept on this iPad at once, then sent. False: not kept.
    func addSpot(_ kind: String) -> Bool {
        guard let at = middle,
              let made = Spots.make(id: UUID().uuidString, who: who, name: myName, kind: kind, lat: at.latitude, lon: at.longitude, place: here, now: Date()),
              spotBook.save(spotBook.load() + [made]) else { return false }
        showTaps()
        Task { await sendSpots() }
        return true
    }

    /// He took one of his larvae or pupae marks back.
    func takeBack(spot: FieldSpot) {
        _ = spotBook.save(Spots.takeBack(spotBook.load(), spot))
        showTaps()
        Task { await sendSpots() }
    }

    /// Send what is waiting. Safe to call at any time: one send at a time, a send that fails changes nothing,
    /// and with nothing waiting the Hub is not asked anything.
    func sendSpots() async {
        guard stage == .map, !sendingSpots, !who.isEmpty else { return }
        let asker = who
        let out = Spots.toSend(Spots.mine(spotBook.load(), who: asker))
        let back = Spots.toTakeBack(Spots.mine(spotBook.load(), who: asker))
        guard !out.isEmpty || !back.isEmpty else { return }
        sendingSpots = true
        defer { sendingSpots = false; showTaps() }
        if !out.isEmpty {
            switch await door.ask("field_mark", with: ["p_marks": out.map { Spots.wire($0) }]) {
            case .ok(let data):
                changeSpots { Spots.held($0, Taps.ids(data)) }
            case .hubSaidNo:
                // One mark in the bunch is one the Hub will not take. Send them one at a time, so the rest get through.
                oneByOne: for spot in out {
                    switch await door.ask("field_mark", with: ["p_marks": [Spots.wire(spot)]]) {
                    case .ok(let data): changeSpots { Spots.held($0, Taps.ids(data)) }
                    case .hubSaidNo: changeSpots { Spots.refused($0, [spot.id]) }
                    default: break oneByOne
                    }
                }
            default:
                return
            }
        }
        if !back.isEmpty, case .ok(let data) = await door.ask("field_mark_back", with: ["p_ids": back.map { $0.id }]) {
            let gone = Taps.ids(data)
            if !gone.isEmpty { changeSpots { Spots.gone($0, gone) } }
        }
    }

    private func changeSpots(_ how: ([FieldSpot]) -> [FieldSpot]) {
        _ = spotBook.save(how(spotBook.load()))
    }

    // MARK: - Add a source (Field/AddSource.swift)

    /// Ask the Hub what is waiting for the office. When the map opens, when he comes back and after one is sent:
    /// never on the clock. False: no answer came (the list is as it was).
    @discardableResult
    func askPending() async -> Bool {
        guard stage == .map, !who.isEmpty else { return false }
        let asker = who
        guard case .ok(let data) = await door.ask("field_pending"), who == asker, let list = Adds.pending(data) else { return false }
        hubPending = list
        pendingDue = false
        let seen = Adds.shown(hubPending, Adds.mine(addBook.load(), who: who))
        if seen != pending { pending = seen }
        return true
    }

    /// He built a source. It is KEPT on this iPad first, so it works with no signal, and sent at once if there is
    /// signal. Not sent: it goes by itself when signal returns. He is never told to tap again.
    func addSource(id: String, kind: String, at: [Double]?, corners: [[Double]], name: String, note: String) async -> AddOutcome {
        guard let made = Adds.make(id: id, who: who, by: myName, kind: kind, at: at, corners: corners, name: name, note: note, now: Date()),
              addBook.save(Adds.keep(addBook.load(), made)) else { return .notKept }
        showTaps()
        await sendAdds()
        guard let still = addBook.load().first(where: { $0.id == made.id }) else { return .sent }
        if still.refused {
            // The Hub will not have it, and he is being told so now: nothing of it stays here.
            _ = addBook.save(Adds.gone(addBook.load(), made.id))
            showTaps()
            return .refused
        }
        return .kept
    }

    /// He removed one of his own that is still on this iPad. (Once the office has it, it is the office's.)
    func removeAdd(_ id: String) {
        _ = addBook.save(Adds.gone(addBook.load(), id))
        showTaps()
    }

    /// The waiting source with this id, for its card: one of the Hub's, or one of his own still on this iPad.
    func pendingSource(_ id: String?) -> (source: HubPending, mine: Bool, refused: Bool)? {
        guard let id = id else { return nil }
        if let own = addsWaiting.first(where: { $0.id == id }) { return (Adds.asHub(own), true, own.refused) }
        if let hub = pending?.first(where: { $0.id == id }) { return (hub, false, false) }
        return nil
    }

    /// Send what is waiting. Safe to call at any time: one send at a time, a send that fails changes nothing,
    /// and with nothing waiting the Hub is not asked anything.
    func sendAdds() async {
        guard stage == .map, !sendingAdds, !who.isEmpty else { return }
        let asker = who
        let out = Adds.toSend(Adds.mine(addBook.load(), who: asker))
        guard !out.isEmpty else { return }
        sendingAdds = true
        defer { sendingAdds = false }
        var told = false
        sending: for one in out {
            switch await door.ask("field_add_source", with: ["p_source": Adds.wire(one)]) {
            case .ok:
                // The office has it: drawn at once from what he sent; the Hub's own list follows.
                hubPending = [Adds.asHub(one)] + hubPending.filter { $0.id != one.id }
                _ = addBook.save(Adds.gone(addBook.load(), one.id))
                told = true
            case .hubSaidNo:
                _ = addBook.save(Adds.refused(addBook.load(), one.id))
            default:
                break sending
            }
        }
        guard who == asker else { return }
        if told && pending == nil { pending = [] }
        showTaps()
        if told {
            pendingDue = true
            await askPending()
        }
    }

    // MARK: - Finish my taps (Field/Finish.swift)

    /// Ask the Hub which of his taps nothing has answered. False: no answer came (the list is as it was).
    @discardableResult
    func askLeft() async -> Bool {
        guard stage == .map, !who.isEmpty else { return false }
        // He has not said who he is yet: there are no taps of his to list.
        guard let mine = myUnits, !myName.isEmpty else { setLeft([]); leftDue = false; return true }
        let asker = who
        guard case .ok(let data) = await door.ask("field_taps_left", with: ["p_units": mine, "p_by": myName]),
              who == asker, stage == .map, let list = Finish.list(data) else { return false }
        setLeft(list)
        leftDue = false
        return true
    }

    private func setLeft(_ list: [LeftTap]) {
        if list != left { left = list }
        let found = (try? book?.names(list.map { (kind: $0.kind, id: $0.source) })) ?? []
        var names: [String: (name: String, one: String)] = [:]
        for (i, t) in list.enumerated() where i < found.count { names[t.id] = found[i] }
        leftNames = names
    }

    /// He opened the list: what is waiting on this iPad goes first, then the Hub is asked. False: no answer came.
    func openFinish() async -> Bool {
        await sendTaps()
        return await askLeft()
    }

    /// The district's products, for the storm drain tool. False: no answer came.
    func askProducts() async -> Bool {
        guard case .ok(let data) = await door.ask("field_products"), let list = Finish.products(data) else { return false }
        products = list
        return true
    }

    /// Send ids to one of the doors that answer with the ids they dealt with, in bunches the Hub takes.
    /// Stops at the first bunch that gets no answer.
    private func sendIds(_ doorName: String, _ ids: [String]) async -> [String] {
        var done: [String] = []
        for some in Finish.bunches(ids) {
            guard case .ok(let data) = await door.ask(doorName, with: ["p_ids": some]) else { break }
            done.append(contentsOf: Taps.ids(data))
        }
        return done
    }

    /// He saved plain rows: `yes` are finished ("I treated it"), `no` are taken back ("Mistake").
    func finish(yes: [String], no: [String]) async -> FinishOutcome {
        let did = await sendIds("field_tap_done", yes)
        let undid = await sendIds("field_tap_back", no)
        return await finished(FinishOutcome(gone: did + undid, did: did.count))
    }

    /// He saved a day's storm drains: `keep` carry what went in each, `out` are taken back.
    /// `progress`: told how many are saved so far, bunch by bunch.
    func finishDrains(keep: [String], out: [String], doses: [DrainDose], progress: (Int) -> Void) async -> FinishOutcome {
        var result = FinishOutcome()
        var did: [String] = []
        // In bunches the Hub takes. A bunch that reached the Hub is done for good: sending it again changes nothing.
        saving: for some in Finish.bunches(keep) {
            switch await door.ask("field_drains_done", with: ["p_ids": some, "p_what": doses.map { $0.wire }]) {
            case .ok(let data):
                did.append(contentsOf: Taps.ids(data))
                progress(did.count)
            case .hubSaidNo(let words):
                result.refused = words
                break saving
            default:
                break saving
            }
        }
        // (A mistake is a mistake whatever the Hub said of the rest.)
        let undid = await sendIds("field_tap_back", out)
        result.gone = did + undid
        result.did = did.count
        return await finished(result)
    }

    /// After any Save: what the Hub answered for is off this iPad's own list of taps (its tapped colour goes), the
    /// Hub is asked for the list again, and if a source was finished the map is asked for again (it changes colour).
    private func finished(_ result: FinishOutcome) async -> FinishOutcome {
        if !result.gone.isEmpty { changeTaps { Taps.gone($0, result.gone) } }
        let answered = await askLeft()
        if !answered, let list = left { setLeft(list.filter { !result.gone.contains($0.id) }) }
        showTaps()
        if result.did > 0 { await refresh() }
        return result
    }

    /// Change the kept list in one go (read, change, write), so a send that comes back late cannot undo a new mark.
    private func changeTaps(_ how: ([FieldTap]) -> [FieldTap]) {
        _ = tapBook.save(how(tapBook.load()))
    }

    private func writeCard() {
        guard let n = picked, let book = book else { card = []; return }
        card = (try? book.card(n)) ?? []
        // Its treatments: asked for when the card opens, and again only when its "Last" line is not the one asked about.
        Task { await readHistory() }
    }

    private func readUnits(_ data: Data) {
        let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] ?? []
        units = list.compactMap { raw in
            guard let serial = raw["serial"] as? String, !serial.isEmpty else { return nil }
            return HubUnit(serial: serial, name: (raw["name"] as? String) ?? serial, type: (raw["type"] as? String) ?? "")
        }
    }

    // MARK: - The words at the top (the field page's own words)

    private func setStatus(_ state: Reach) {
        reach = state
        statusWords = FieldStore.statusWords(state, from: got.map { FieldStore.timeText($0, now: Date()) } ?? "")
    }

    static func statusWords(_ state: Reach, from: String) -> String {
        let why = state == .noHub ? "The Hub is not answering." : "No signal."
        switch state {
        case .ok: return "Up to date \u{00B7} " + from
        case .loading: return from.isEmpty ? "Loading the map\u{2026}" : "Checking\u{2026} this map is from " + from
        case .noSignal, .noHub: return from.isEmpty ? why + " The map will load when the Hub can be reached." : why + " This map is from " + from + "."
        }
    }

    /// "9:42 AM", or "Nov 28, 9:42 AM" when it was not today.
    static func timeText(_ when: Date, now: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = calendar.isDate(when, inSameDayAs: now) ? "h:mm a" : "MMM d, h:mm a"
        return f.string(from: when)
    }

    // MARK: - Small tools

    private static func paint(_ picture: inout MapPicture, _ colors: [String]) {
        for i in picture.sources.indices {
            let n = picture.sources[i].n
            if n >= 0 && n < colors.count { picture.sources[i].color = colors[n] }
        }
    }

    private static func dayWord(_ when: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: when)
    }

    private static func text(_ raw: Any?) -> String {
        if let s = raw as? String { return s }
        if let n = raw as? NSNumber { return n.stringValue }
        return ""
    }

    /// The Hub's answer with the time it came written into it, so the kept copy knows how old it is.
    private static func stamped(_ statusData: Data, got: Date) -> Data {
        guard var top = (try? JSONSerialization.jsonObject(with: statusData)) as? [String: Any] else { return statusData }
        top["madx_got"] = got.timeIntervalSince1970
        return (try? JSONSerialization.data(withJSONObject: top)) ?? statusData
    }
}
