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
//  App 3 only READS. Nothing here writes to the Hub.
//
//  Kept on this iPad, one shelf for each Hub (practice and real never mix):
//    - the Hub's last answers, as it sent them (two files)
//    - the tech's name and the units he picked (they stay when he signs out, as on the field page)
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
    @Published var picked: Int? { didSet { if picked != oldValue { writeCard() } } }
    @Published private(set) var card: [CardLine] = []
    @Published private(set) var trouble = ""             // a failure of the app's own, in words
    /// The running count of the watched unit's sprays (App 5). Empty until a unit has been read.
    @Published private(set) var tally = SprayTally()
    /// The count of what he has NOT answered yet: what the strip shows (App 6).
    @Published private(set) var toAnswer = SprayTally()
    /// What he has said about that unit's sprays, kept on this iPad. Not sent anywhere yet.
    @Published private(set) var answers: [SprayAnswer] = []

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
        picture = nil; picked = nil; card = []; units = []; unitsAnswered = false; tally = SprayTally(); toAnswer = SprayTally(); answers = []; counted = nil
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
        if let last = tried, Date().timeIntervalSince(last) < FieldStore.againAfter { return }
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
    }

    /// Unwraps an answer from a door. Nothing came of it: says why, and gives nothing back.
    private func answer(_ asked: DoorAnswer) -> Data? {
        switch asked {
        case .ok(let data): return data
        case .signInAgain: signOut(saying: "Sign in again."); return nil
        case .notSetUp: signOut(saying: "This login is not set up for the field map. Tell the office."); return nil
        case .noSignal: failed(.noSignal); return nil
        case .hubRefused: failed(.noHub); return nil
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
                picture = try book.put(statusText: statusText, kindsText: kindsText)
                recount()
            } else if var now = picture {
                let top = (try? JSONSerialization.jsonObject(with: statusData)) as? [String: Any] ?? [:]
                let lastData = try JSONSerialization.data(withJSONObject: (top["last"] as? [Any]) ?? [])
                let colors = try book.setLast(lastText: String(data: lastData, encoding: .utf8) ?? "[]")
                FieldStore.paint(&now, colors)
                picture = now
                writeCard()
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
        guard let what = counted, picture != nil, let book = book else { tally = SprayTally(); toAnswer = SprayTally(); answers = []; return }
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
    private func settle(_ kept: [SprayAnswer]) {
        let sorted = Answers.sort(tally, kept)
        if sorted.open != toAnswer { toAnswer = sorted.open }
        if sorted.stand != answers { answers = sorted.stand }
        if sorted.stand != kept, let serial = counted?.serial { _ = answerBook.save(serial, sorted.stand) }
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

    /// A new day began while the app was open: the colours are worked out again.
    private func newDay() {
        if picture != nil && day != FieldStore.dayWord(Date()) { recolor() }
    }

    private func recolor() {
        guard let book = book, var now = picture, let colors = try? book.colors() else { return }
        let before = now.sources.map { $0.color }
        FieldStore.paint(&now, colors)
        day = FieldStore.dayWord(Date())
        if before == now.sources.map({ $0.color }) { return }
        picture = now
        drawn += 1
        writeCard()
    }

    private func writeCard() {
        guard let n = picked, let book = book else { card = []; return }
        card = (try? book.card(n)) ?? []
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
