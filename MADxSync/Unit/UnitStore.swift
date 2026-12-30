//
//  UnitStore.swift
//  MADxSync
//
//  THE UNIT IN REACH, ITS LOG, AND THE LOGS WAITING TO GO.
//
//  What a tech does by hand today (join the unit's Wi-Fi, Download logs in
//  Safari, open the upload page, pick the file), done by the app:
//     - it notices a MADx unit on the Wi-Fi this iPad is joined to
//     - "Pull your work" copies the unit's whole log onto this iPad, checks it
//       arrived whole, and keeps it (Outbox.swift)
//     - whenever there is signal, the logs waiting are handed to the Hub's
//       upload door, oldest first
//
//  A person taps to send; the app does not take a log by itself. Taking a full
//  log keeps the unit busy while it hands it over.
//
//  WHAT THE TECH IS TOLD (UnitStrip.swift) is only what needs a person: a valve to
//  close, a unit that stopped answering, a file the Hub held for the office or
//  would not take. A plain green receipt ("17 new rows, 971 already in") is the
//  office's business and is not put in front of him.
//
//  A truck's green receipt carries the pass that opens its spray review. It is
//  kept here for that unit; what is done with it is Field/HubReview.swift.
//  Nothing turns a source green without a person's Yes.
//
//  A DOT (App 19, Dec 24 2026). A tech joins his DOT's Wi-Fi and the app sees it
//  the same way. The same button takes its log and the same door takes it. What
//  is different: the app counts nothing of a DOT (no sprays, no flow estimate),
//  and when the Hub has a DOT's log he IS told, so he knows he can put it away.
//
//  Added Dec 23 2026 with App 4.
//

import Foundation
import Combine

final class UnitStore: ObservableObject {

    static let seekEvery: TimeInterval = 5          // look for a unit this often while the map is on the screen
    static let sendEvery: TimeInterval = 30         // try the waiting logs this often
    static let saidFor: TimeInterval = 60           // a receipt stays on the strip this long

    @Published private(set) var unit: UnitIdentity?
    @Published private(set) var lastTaken: Double?          // when this unit's log was last taken, as the unit says
    @Published private(set) var taking = false
    @Published private(set) var waiting: [WaitingLog] = []
    @Published private(set) var sending = false
    @Published private(set) var said = ""                    // the last thing to tell the tech
    @Published private(set) var saidColor = ""               // green, amber or red
    /// The unit whose sprays are being counted: the one in reach, or the last one that was (kept across closing the app).
    @Published private(set) var watched: UnitIdentity?
    @Published private(set) var watchedRows = 0              // goes up whenever more of that unit's rows were read
    @Published private(set) var valveOpen = false            // the unit in reach says a valve is open (a DOT: a breadcrumb is running): it will not hand its log over
    @Published private(set) var battery: Int?                // a DOT in reach: its battery, in percent
    @Published private(set) var totals: UnitTotals?          // the unit's flow estimate, for the strip
    @Published private(set) var beforeReset: UnitTotals?     // what it read when he last reset it from the app: kept in view, in case he reset a moment too soon
    @Published private(set) var resetting = false
    /// The unit's own page is on the screen (Unit/UnitPage.swift). While it is, the app asks the unit nothing:
    /// the unit answers one thing at a time, and its page asks plenty.
    @Published var pageOpen = false
    @Published private(set) var delivered = 0                // goes up whenever the Hub took a log and handed back a review pass
    @Published private(set) var dotDelivered = 0             // ... a DOT's log, with the pass to the DOT's own review
    /// The DOT whose log this iPad last got to the Hub (kept across closing the app).
    @Published private(set) var lastDot: LastDot? = DotWork.last(shelf: HubChoice.shelf)

    private let link: UnitLink
    private let outbox: Outbox
    private let hub: HubUpload
    private let watch: UnitWatch
    private let passes = HubShelves.passes(HubChoice.shelf)
    private let dotPasses = HubShelves.dotPasses(HubChoice.shelf)
    private var watching = false
    private var seeker: Timer?
    private var seeking = false
    private var lastSend: Date?
    private var saidAt: Date?

    init(link: UnitLink = UnitLink(), outbox: Outbox = Outbox(shelf: HubChoice.shelf), hub: HubUpload = HubUpload(), watch: UnitWatch = UnitWatch(shelf: HubChoice.shelf)) {
        self.link = link
        self.outbox = outbox
        self.hub = hub
        self.watch = watch
        waiting = outbox.list()
        // The unit that was being counted when the app was last open.
        let kept = UserDefaults.standard.string(forKey: watchedKey) ?? ""
        if kept.count == 12, let mark = watch.mark(kept) { watched = UnitIdentity(serial: kept, name: mark.name, version: "") }
    }

    private var watchedKey: String { "madx.unit.watched." + HubChoice.shelf }

    /// That unit's days as the iPad read them, oldest first. Empty when no unit has been counted.
    func watchedTexts() -> [String] {
        guard let unit = watched else { return [] }
        return watch.texts(unit.serial)
    }

    // MARK: - While the map is on the screen

    func start() {
        waiting = outbox.list()
        seeker?.invalidate()
        seeker = Timer.scheduledTimer(withTimeInterval: UnitStore.seekEvery, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                await self.tick()
            }
        }
        Task { await tick() }
    }

    func stop() {
        seeker?.invalidate()
        seeker = nil
    }

    private func tick() async {
        if let at = saidAt, Date().timeIntervalSince(at) >= UnitStore.saidFor, !taking { said = ""; saidColor = ""; saidAt = nil }
        if !pageOpen {
            await seek()
            await readNewRows()
        }
        if !waiting.isEmpty, !taking, !sending {
            if let last = lastSend, Date().timeIntervalSince(last) < UnitStore.sendEvery { return }
            await sendWaiting()
        }
    }

    /// Is a unit in reach? (Not asked while a log is being taken: the unit answers one thing at a time.)
    private func seek() async {
        guard !taking, !seeking else { return }
        seeking = true
        defer { seeking = false }
        var found: UnitIdentity?
        var dot: DotState?
        switch await link.reach() {
        case .truck(let truck): found = truck
        case .other: dot = await link.dot(); found = dot?.identity
        case .none: break
        }
        if taking { return }
        if found?.serial != unit?.serial { beforeReset = nil }       // another unit's numbers are not this one's
        if found != unit { unit = found; lastTaken = nil; valveOpen = false; totals = nil; battery = nil }
        if let dot = dot {
            // A DOT: everything it is asked came in that one answer. It has no flow estimate and no rows to count.
            lastTaken = dot.lastTaken ?? lastTaken
            if dot.busy != valveOpen { valveOpen = dot.busy }
            if dot.battery != battery { battery = dot.battery }
            return
        }
        if found != nil, let info = await link.info() {
            lastTaken = info.lastTaken ?? lastTaken
            if info.valveOpen != valveOpen { valveOpen = info.valveOpen }
        }
        if found != nil, !taking, !pageOpen, let now = await link.totals(), now != totals { totals = now }
    }

    // MARK: - The flow estimate

    /// He reset the flow estimate from the strip (two taps). The unit is told what its own "Reset Totals" button
    /// tells it. The numbers from before stay in view until the next reset.
    func resetTotals() async {
        guard unit != nil, !taking, !resetting, let before = totals else { return }
        resetting = true
        defer { resetting = false }
        guard await link.resetTotals() else { say("The unit did not reset. Try again.", "red"); return }
        beforeReset = before
        if let now = await link.totals() { totals = now }
    }

    // MARK: - Reading the unit's new rows as the truck works

    /// Read whatever the unit has logged since the last read. A few hundred characters after a spray; nothing
    /// at all when nothing happened. Not done while a whole log is being taken: the unit answers one thing at a time.
    private func readNewRows() async {
        guard let unit = unit, !unit.dot, !taking, !watching else { return }
        watching = true
        defer { watching = false }
        var got = false
        // (At most this many pieces in one go: a unit that has logged for hours with no reader is caught up over a few ticks.)
        for _ in 0..<12 {
            let mark = watch.mark(unit.serial)
            let asked = mark?.offset ?? 0
            guard let piece = await link.track(from: asked), !taking, self.unit == unit else { break }
            // (A unit asked from somewhere other than the top on a new day answers from the top by itself only when
            // the reader was past the end. So on a new day the iPad asks again from the top.)
            if let was = mark, was.day != piece.day, asked != 0 {
                guard watch.keep(unit.serial, name: unit.name, day: piece.day, lines: Data(), fresh: true, next: 0) else { break }
                got = true
                continue
            }
            let step = UnitWatch.step(mark: mark, piece: piece, asked: asked)
            if step.keep.isEmpty && !step.fresh { break }
            guard watch.keep(unit.serial, name: unit.name, day: piece.day, lines: step.keep, fresh: step.fresh, next: step.next) else { break }
            got = got || !step.keep.isEmpty || (step.fresh && mark != nil)
            if step.next >= piece.size || step.keep.isEmpty { break }
        }
        if watched != unit {
            watched = unit
            UserDefaults.standard.set(unit.serial, forKey: watchedKey)
            got = true
        }
        if got { watchedRows += 1 }
    }

    // MARK: - Taking a unit's log

    func takeLog() async {
        guard let from = unit, !taking else { return }
        // (App 31b) The button's own words, and what did not happen: a DOT's work is PULLED onto the iPad; a truck's
        // sprays are on the screen already, so its log is SENT to the Hub.
        let tap = UnitStrip.sendWords(dot: from.dot), not = from.dot ? "Nothing was pulled." : "Nothing was sent."
        taking = true
        say("", "")
        let got = await link.takeLog(dot: from.dot)
        taking = false
        switch got {
        case .valveOpen:
            say(from.dot ? UnitStore.dotBusyWords : "Close the valve first. Then tap " + tap + ".", "red")
        case .noAnswer:
            say((from.dot ? "The DOT" : "The unit") + " stopped answering. " + not + " Stay near it and tap " + tap + " again.", "red")
        case .file(let file):
            let verdict = LogFile.check(file)
            guard verdict.whole, let head = verdict.head else {
                say("That did not come across whole. " + not + " Tap " + tap + " again.", "red")
                return
            }
            guard outbox.add(file: file, head: head, rows: verdict.rows, now: Date()) != nil else {
                say("\(Phone.hereCap) is out of room. Free some space and tap " + tap + " again.", "red")
                return
            }
            waiting = outbox.list()
            lastTaken = Date().timeIntervalSince1970
            lastSend = nil
            await sendWaiting()
        }
    }

    // MARK: - Sending

    /// Hand every waiting log to the Hub, oldest first. Stops at the first one the Hub cannot be reached for.
    func sendWaiting() async {
        guard !sending, !taking else { return }
        sending = true; lastSend = Date()
        defer { sending = false }
        for var log in outbox.list() {
            guard let file = outbox.file(log.id) else { outbox.remove(log.id); continue }
            let result = await hub.send(file)
            switch result {
            case .delivered(let color, let words, let pass, let dotPass):
                outbox.remove(log.id)
                waiting = outbox.list()
                // Green: nothing for the tech to do or know. Amber (held for the office): he is told why.
                // A DOT's green he IS told: it is how he knows he can put the DOT away.
                if color != "green" { say(words, color) }
                else if log.dot == true { say(UnitStore.dotDoneWords(log.name), "green") }
                if let dotPass = dotPass, dotPasses.save(log.serial, KeptPass(upload: dotPass.upload, key: dotPass.key, at: Date().timeIntervalSince1970)) {
                    let dot = LastDot(serial: log.serial, name: log.name)
                    DotWork.remember(dot, shelf: HubChoice.shelf)
                    lastDot = dot
                    dotDelivered += 1
                }
                if let pass = pass, passes.save(log.serial, KeptPass(upload: pass.upload, key: pass.key, at: Date().timeIntervalSince1970)) { delivered += 1 }
            case .refused(let words):
                outbox.remove(log.id)
                waiting = outbox.list()
                say((words.isEmpty ? "The Hub would not take that." : words) + " Join " + log.name + "'s Wi-Fi and tap " + UnitStrip.sendWords(dot: log.dot == true) + " again.", "red")
            case .later(let words):
                log.tries += 1; log.said = words
                _ = outbox.save(log)
                waiting = outbox.list()
                return
            }
        }
    }

    // MARK: - Words

    static let dotBusyWords = "Stop the breadcrumb on the DOT first. Then tap Pull your work."
    static func dotDoneWords(_ name: String) -> String { name + " is at the Hub." }

    private func say(_ words: String, _ color: String) {
        said = words; saidColor = color
        saidAt = words.isEmpty ? nil : Date()
    }

    /// Is the unit in reach one of the units he picked for today?
    static func isMine(_ unit: UnitIdentity, mine: [String]) -> Bool {
        mine.contains { $0.trimmingCharacters(in: .whitespaces).uppercased() == unit.serial }
    }
}
