//
//  DotWork.swift
//  MADxSync
//
//  A DOT'S WORK WAITING FOR HIS ANSWERS.
//
//  A DOT records where he stood and which slot he used. What each piece of work was
//  at is asked afterwards, in the DOT review. This is the first part of that review in
//  the app (App 20): after a DOT's log has reached the Hub, the app asks the Hub for
//  that DOT's work exactly as the upload page does (the upload function's
//  "dot_review_data"), and the Hub's own review file, run inside the iPad
//  (Field/dotReview.js.txt through Field/dotBridge.js.txt), says what there is to ask.
//
//    * The app counts nothing of a DOT by itself: the work comes from the Hub, so this
//      needs signal. It is asked for when a DOT's log is delivered and when the map
//      opens. Never on the clock (build rule 9).
//    * The pass that opens it is the one the upload door handed back for that DOT
//      (HubShelves.dotPasses). A pass the Hub no longer honours is let go of.
//
//  Added Dec 24 2026 with App 20.
//

import Foundation
import CoreGraphics

/// What the DOT review would offer him: how many things wait for an answer, and its own words for the work.
struct DotOffer: Equatable {
    let asked: Int
    let words: String         // "2 breadcrumbs, 3 spot treatments and 1 observed"
    let unit: String          // the DOT's name, as the Hub says it
}

/// How a save went, counted in pieces of work (the review's own tally).
struct DotTally: Equatable {
    var saved = 0             // reached the Hub
    var refused = 0           // answers in them the Hub would not keep
    var waiting = 0           // still on this iPad
    var tooLate = 0           // the Hub will no longer take them (a review open 14 days)
    var busy = false          // the Hub's brake
}

/// What he is told after Save.
struct DotResult: Equatable {
    let words: String
    let small: String
    let good: Bool
    let refused: String
    let more: Bool
}

/// One send of answers still on this iPad: whose, with which pass, and the answers as the upload function takes them.
struct DotSend: Codable, Equatable, Identifiable {
    let id: String
    let serial: String
    let upload: String
    let key: String
    let body: Data            // { slots, work, sources, added } as JSON
    let work: Int             // pieces of work in it
}

/// The answers he was in the middle of, kept so that closing the app loses nothing.
struct DotKept: Codable, Equatable {
    let upload: String        // the upload whose review this is: answers are never carried to another
    let said: DotSaid
}

/// DOT answers that have not reached the Hub yet, kept on this iPad in the order they were saved (one file for each Hub).
struct DotQueue {
    let shelf: String

    private func file() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("DotAnswers-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("waiting.json")
    }

    func load() -> [DotSend] {
        guard let at = file(), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([DotSend].self, from: data)) ?? []
    }

    func save(_ sends: [DotSend]) -> Bool {
        guard let at = file(), let data = try? JSONEncoder().encode(sends) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        if let at = file() { try? FileManager.default.removeItem(at: at.deletingLastPathComponent()) }
    }
}

/// The DOT whose log this iPad last got to the Hub.
struct LastDot: Codable, Equatable {
    let serial: String
    let name: String
}

enum DotWork {

    /// The strip's line: "DOT-E4F5 work to check: 2 breadcrumbs, 3 spot treatments and 1 observed." Empty when
    /// nothing waits for an answer.
    static func line(_ offer: DotOffer?, name: String) -> String {
        guard let offer = offer, offer.asked > 0, !offer.words.isEmpty else { return "" }
        let who = !offer.unit.isEmpty ? offer.unit : name
        return (who.isEmpty ? "DOT" : who) + " work to check: " + offer.words + "."
    }

    private static func key(_ shelf: String) -> String { "madx.dot.last." + shelf }

    static func last(shelf: String, in keep: UserDefaults = .standard) -> LastDot? {
        guard let data = keep.data(forKey: key(shelf)) else { return nil }
        return try? JSONDecoder().decode(LastDot.self, from: data)
    }

    static func remember(_ dot: LastDot, shelf: String, in keep: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(dot) { keep.set(data, forKey: key(shelf)) }
    }
}

// MARK: - The review's first screens (App 21)
//
//  Slots, breadcrumbs, and the ticked list of work that touched one source. Every word
//  on them is made by the Hub's own review file (through Field/dotBridge.js.txt): the
//  app draws what it is handed and keeps what he answers.
//
//  App 22 adds the next ones, in the review's own order (its _ladder): the sources for
//  a breadcrumb he changed from route to source, the one question for the drains a
//  breadcrumb passed, "what was this for?", and Yes or No for work that touched
//  several sources.
//
//  WHAT HE HAS ANSWERED IS KEPT IN THE APP WHILE IT IS OPEN, AND NOTHING IS SENT YET.
//  App 22c adds "What was it at?" and bunches of drains. Missing amounts, "fix
//  something" and Save are the next build. Until Save is built nothing here reaches
//  the Hub.

struct DotProduct: Decodable, Equatable, Identifiable {
    let id: String
    let name: String
}

struct DotSlot: Decodable, Equatable, Identifiable {
    let key: String           // "<day>|<slot>": what the review names a slot by
    let name: String          // "P1"
    let line: String          // "1 breadcrumb, 2 spot treatments · 8:05 AM · backpack"
    let product: String       // the product picked for it; "": none yet
    var id: String { key }
}

struct DotSlotDay: Decodable, Equatable {
    let label: String         // "Saturday Nov 21", or "" when the work is all one day
    let slots: [DotSlot]
}

struct DotSlots: Decodable, Equatable {
    let title: String
    let intro: String
    let who: String
    let noProducts: Bool
    let days: [DotSlotDay]
    let ready: Bool
    let next: String
    let filled: Int
}

struct DotCrumb: Decodable, Equatable, Identifiable {
    let id: String
    let head: String          // "8:05 AM · BVA 2"
    let line: String
    let kind: String          // source, route, or "" (not said on the DOT and not picked yet)
    var n: Int? = nil         // the work's number, the same on every screen and on the map (App 25)
}

struct DotCrumbs: Decodable, Equatable {
    let title: String
    let intro: String
    let rows: [DotCrumb]
    let ready: Bool
    let next: String
}

struct DotOneRow: Decodable, Equatable, Identifiable {
    let id: String
    let what: String          // spot, observed or breadcrumb
    let source: String        // the one source it touched
    let sourceId: String
    let line: String          // "9:10 AM · breadcrumb · BVA 2 · 0.5 gal"
    let note: String          // why it starts unticked (his tap and his DOT do not agree); else ""
    let ticked: Bool          // how the review starts it
    var n: Int? = nil         // the work's number, the same on every screen and on the map (App 25)
}

struct DotOne: Decodable, Equatable {
    let band: String
    let title: String
    let intro: String
    let rows: [DotOneRow]
}

/// One breadcrumb that passed the district's second kind of point: he is asked ONCE whether he treated them.
struct DotDrains: Decodable, Equatable {
    let id: String
    let band: String          // "storm drains on this path"
    let count: Int
    let small: String         // "Breadcrumb 1 of 3"
    let title: String
    let line: String
    let ask: String
    let note: String
}

struct DotOption: Decodable, Equatable, Identifiable {
    let value: String         // drains, others or both
    let head: String
    let small: String
    var id: String { value }
}

/// Presses that reached that second kind of point AND other sources: what were they for?
struct DotMixed: Decodable, Equatable {
    let ids: [String]
    let count: Int
    let band: String
    let small: String
    let title: String
    let line: String
    let ask: String
    let options: [DotOption]
}

struct DotYesNo: Decodable, Equatable, Identifiable {
    let id: String
    let name: String
    let kind: String          // the district's word for what it is
    let letter: String
    let color: String
    let note: String
    let said: String          // yes, no, or "" (not answered yet)
}

/// One piece of work that touched several sources: Yes or No for every one.
struct DotSeveral: Decodable, Equatable {
    let id: String
    let count: Int
    let band: String          // "1 of 2. Answer Yes or No for each one."
    let title: String
    let line: String
    let ask: String
    let hint: String
    let rows: [DotYesNo]
    let ready: Bool
    let next: String
    var n: Int? = nil         // the work's number (App 25)
}

struct DotAtRow: Decodable, Equatable, Identifiable {
    let id: String
    let letter: String
    let color: String
    let head: String          // "A · Field"
    let small: String         // "North lot · 42 ft from where you pressed"
    let tapped: String        // "You tapped it on the map", or ""
}

/// "What was it at?": work that touched no source, or that he said No to everything for, with sources close by.
/// A press is at ONE source (a tap on a row is his answer). A path can be at several (he ticks, then one button).
struct DotAt: Decodable, Equatable {
    let id: String
    let several: Bool
    let fresh: String         // "New spot treatment"
    let title: String
    let line: String
    let why: String
    let ask: String
    let hint: String
    let rows: [DotAtRow]
    let noneHead: String
    let noneSmall: String
    var n: Int? = nil         // the work's number (App 25)
}

/// Presses beside drains that sit close together: asked about ONCE.
struct DotBunch: Decodable, Equatable {
    let id: String
    let count: Int
    let each: Bool            // the drains one at a time (he said "Not all", or there are more drains than presses)
    let band: String
    let small: String
    let title: String
    let line: String
    let askAll: String
    let notWords: String
    let allWords: String
    let note: String
    let few: String
    let askEach: String
    let hint: String
    let drains: [String]
    let rows: [DotYesNo]
    let ready: Bool
    let next: String
}

/// A piece of work the DOT was never given an amount for: he types it, or marks the work a mistake.
struct DotAmountRow: Decodable, Equatable, Identifiable {
    let id: String
    let head: String          // "9:58 AM · BVA 2"
    let small: String
    let typed: String         // what he has typed so far
    let unit: String          // the unit picked, else the product's own, else ""
    let mistake: Bool
    let missing: Bool         // still without an amount (and not a mistake)
    let bad: Bool             // what he typed is not an amount
    var n: Int? = nil         // the work's number (App 25)
}

struct DotAmounts: Decodable, Equatable {
    let title: String
    let rows: [DotAmountRow]
    let ready: Bool
    let next: String
}

struct DotDayProduct: Decodable, Equatable {
    let name: String
    let amount: String        // "15.5 oz"
}

struct DotDay: Decodable, Equatable {
    let label: String         // "Sunday Nov 8, by product"
    let products: [DotDayProduct]
}

/// The last screen: "Check, then save".
struct DotDone: Decodable, Equatable {
    let title: String
    let green: String         // "Yes for 5 sources."
    let counts: String
    let days: [DotDay]
    let also: [String]        // what else was in the file, a line each
    let said: String          // for after the save: "You said Yes for 5 sources: 5 treated, 0 observed."
    let more: Bool            // the Hub holds more of this DOT's work than one review takes
    let canFix: Bool          // there is a spot treatment or a breadcrumb: "Fix something" is offered
    let taps: Int             // pieces of work his taps on the map answered: "See or change" is offered
}

/// "Fix something" (App 23b): every spot treatment and breadcrumb as it stands, and what he may change.
struct DotMethod: Decodable, Equatable, Identifiable {
    let id: String            // as the DOT writes it: hand_can
    let name: String          // as a person reads it: hand can
}

struct DotFixAdded: Decodable, Equatable {
    let product: String
    let name: String
    let amount: String        // "4 oz"
}

struct DotFixRow: Decodable, Equatable, Identifiable {
    let id: String
    let mistake: Bool
    let head: String          // "9:00 AM · BVA 2"
    let small: String         // "Spot · 2 oz · hand can", or the mistake note
    let title: String         // "9:00 AM · spot treatment"
    let product: String       // the work's own product now ("": not named)
    let amount: String        // "2", or "" when it has none
    let unit: String
    let method: String
    let added: [DotFixAdded]  // the products he added to it
    let left: [String]        // the products he may still add
    let full: Bool            // it has as many products as one piece of work may
    var n: Int? = nil         // the work's number (App 25)
}

struct DotFixes: Decodable, Equatable {
    let title: String
    let intro: String
    let methods: [DotMethod]
    let rows: [DotFixRow]
}

/// What his taps on the map answered for one piece of work.
struct DotTapRow: Decodable, Equatable, Identifiable {
    let id: String
    let name: String
    let kind: String
    let tapped: Bool          // he tapped this source on the map
    let said: Bool            // Yes or No, as it stands
}

struct DotTapItem: Decodable, Equatable, Identifiable {
    let id: String
    let line: String
    let rows: [DotTapRow]
    var n: Int? = nil         // the work's number (App 25)
}

/// A product he added to a piece of work, beside the DOT's own.
struct DotAdded: Codable, Equatable {
    var product = ""
    var typed = ""
    var unit = ""
    var method = ""
}

/// What he typed for a piece of work with no amount (or that he marked it a mistake).
struct DotFix: Codable, Equatable {
    var typed = ""
    var unit = ""
    var mistake = false
    var product = ""          // "Fix something": the product for this one piece of work ("": as its slot)
    var method = ""           // ... and its method ("": as the DOT logged it)
}

/// One "What was it at?" he has answered: the piece of work, and the sources he put it on (none: not at a source).
struct DotAtSaid: Codable, Equatable {
    let id: String
    let picks: [String]
}

/// The review's next screen, by the review's own ladder, with every screen's words.
struct DotStep: Decodable, Equatable {
    let screen: String        // slots, crumbs, sources, drains, mixed, at, bunch, one, several, amounts or done
    let unit: String
    let products: [DotProduct]
    let slots: DotSlots
    let crumbs: DotCrumbs
    let one: DotOne
    var need: [String]? = nil // screen "sources": the breadcrumbs whose sources have to be fetched
    var drains: DotDrains? = nil
    var mixed: DotMixed? = nil
    var several: DotSeveral? = nil
    var at: DotAt? = nil
    var bunch: DotBunch? = nil
    var amounts: DotAmounts? = nil
    var done: DotDone? = nil
    let later: Int            // what the review still has to ask that the app does not yet
}

/// What he has answered so far in the DOT review (the review's own "choices", his Yes and No, and how far he is).
struct DotSaid: Codable, Equatable {
    var product: [String: String] = [:]       // slot key: product id
    var kind: [String: String] = [:]          // breadcrumb id: source or route
    var drains: [String: Bool] = [:]          // breadcrumb id: did he treat the drains on it
    var spotFor: [String: String] = [:]       // press id: drains, others or both
    var at: [DotAtSaid] = []                  // "What was it at?", in the order he answered
    var bunch: [String: [String: Bool]] = [:] // a bunch being answered drain by drain: drain: Yes or No (until he taps Next)
    var bunchEach: [String: Bool] = [:]       // a bunch he said "Not all" for: its drains are asked one at a time
    var yes: [String: [String: Bool]] = [:]   // piece of work: source: Yes or No
    var ticks: [String: Bool] = [:]           // the ticked list, where he changed a tick (before he taps its button)
    var slotsDone = false
    var kindsDone = false
    var oneDone = false
    var severalAt = 0
    var fix: [String: DotFix] = [:]           // piece of work: the amount he typed, or a mistake
    var added: [String: [DotAdded]] = [:]     // piece of work: the products he added to it
    var tapYes: [String: [String: Bool]] = [:] // what he changed of what his taps answered: piece of work: source: Yes or No
    var amountsAsked = false                  // the amounts screen has been shown (it stays until he taps its button)
    var amountsDone = false

    /// As the review file takes it.
    var wire: [String: Any] {
        ["product": product, "kind": kind, "drains": drains, "spotFor": spotFor, "yes": yes,
         "at": at.map { ["id": $0.id, "picks": $0.picks] as [String: Any] }, "bunch": bunch, "bunchEach": bunchEach,
         "fix": fix.mapValues { ["typed": $0.typed, "unit": $0.unit, "mistake": $0.mistake, "product": $0.product, "method": $0.method] as [String: Any] },
         "added": added.mapValues { $0.map { ["product": $0.product, "typed": $0.typed, "unit": $0.unit, "method": $0.method] } },
         "tapYes": tapYes,
         "slotsDone": slotsDone, "kindsDone": kindsDone, "oneDone": oneDone, "severalAt": severalAt,
         "amountsAsked": amountsAsked, "amountsDone": amountsDone]
    }
}

extension DotWork {
    static let checkWords = "Check DOT work"
    static let slotHint = "Pick a product"
    static let sourceWords = "Source"
    static let routeWords = "Fog/WALS"
    static let noProductsWords = "No products are listed for your district. Tell the office. You can go on without them."
    static let lastTimeWords = "Last time\u{2019}s answers are filled in. Check each one."
    static let pickWords = "Pick the product for each one."
    // ---- saving (the review's _saveAll, with the app's own rule: it never says "tap again") ----
    static let saveWords = "Save"
    static let savingWords = "Saving\u{2026}"
    static let savedWords = "Saved."
    static let keptWords = "No signal. Your answers are kept on this iPad. They send by themselves when there is signal."
    static let busyKeptWords = "The Hub is busy. Your answers are kept on this iPad. They send by themselves within the hour."
    static let tooLateWords = "Too late to save these answers. You will be asked again after your next upload."
    static let notKeptWords = "This iPad would not keep your answers. Nothing was saved. Free some space and tap Save again."
    static let moreWords = "More of this DOT\u{2019}s work is waiting for your answers."
    static let finishWords = "Finish"
    /// After a send: is the map to be asked for again? Only when the Hub took something (it holds new work now).
    static func mapAgain(_ tally: DotTally) -> Bool { tally.saved > 0 }

    static let fixWords = "Fix something"
    static let changeWords = "Change"
    static let tapsWords = "See or change what your taps answered"
    static let tapsTitle = "What your taps answered"
    static let tapsIntro = "Tap Yes or No to change one."
    static let tappedNote = "You tapped it on the map"
    static let addWords = "+ Add a product"
    static let addTitle = "Add a product"
    static let addItWords = "Add it"
    static let takeOffWords = "Take off"
    static let addedNote = "added here"
    static let fullWords = "4 products is the most for one piece of work."
    static let pickProductWords = "Pick the product"
    static let pickUnitWords = "Pick the unit."
    static let productHint = "Product"
    static let methodHint = "Method"
    static let totalHint = "Total you used"
    static let addMost = 3          // products added to one piece of work, beside its own (the review's ADD_MOST)
    static let mistakeWords = "This was a mistake"
    static let undoWords = "Undo"
    static let mistakeNote = "Marked a mistake. It will not be counted."
    static let amountHint = "How much?"
    static let unitHint = "Unit"
    static let badAmountWords = "Enter the amount as a number, like 0.5"
    /// "The Hub did not keep 2 answers. Tell the office. The rest is saved."
    static func refusedWords(_ n: Int) -> String { n <= 0 ? "" : "The Hub did not keep " + (n == 1 ? "1 answer" : "\(n) answers") + ". Tell the office. The rest is saved." }
    /// The strip's line while answers wait on this iPad (the review is not opened again until they have gone:
    /// until the Hub has them it would hand the same work over a second time).
    static func waitingLine(_ work: Int, name: String) -> String {
        work <= 0 ? "" : (name.isEmpty ? "DOT" : name) + ": your answers for " + (work == 1 ? "1 piece of work" : "\(work) pieces of work") + " are kept on this iPad. They send by themselves when there is signal."
    }

    /// What became of a save, in his words.
    static func result(_ t: DotTally, said: String, more: Bool) -> DotResult {
        if t.waiting > 0 { return DotResult(words: t.busy ? busyKeptWords : keptWords, small: said, good: false, refused: "", more: false) }
        if t.tooLate > 0 && t.saved == 0 { return DotResult(words: tooLateWords, small: "", good: false, refused: "", more: false) }
        return DotResult(words: savedWords, small: said, good: true, refused: refusedWords(t.refused), more: more)
    }


    /// "Check DOT-4A08 work"
    static func checkWords(_ name: String) -> String { name.isEmpty ? checkWords : "Check " + name + " work" }

    /// Is this piece of work ticked? His own change, else how the review starts it.
    static func ticked(_ row: DotOneRow, _ said: DotSaid) -> Bool { said.ticks[row.id] ?? row.ticked }

    /// The button under a path's ticked rows: "Put it on this 1 source" / "Put it on these 3 sources".
    static func putWords(_ n: Int) -> String { n == 1 ? "Put it on this 1 source" : "Put it on these \(n) sources" }
    // ---- numbers, and "Show all on the map" (App 25) ----

    /// The work's number before its line, where there is no room for the circle: "#4 · 9:00 AM · BVA 2".
    static func numbered(_ n: Int?, _ line: String) -> String {
        guard let n = n, n > 0 else { return line }
        return "#\(n) \u{00B7} " + line
    }
    static let allWords = "Show all on the map"
    static let allNote = "Tap a number to untick it. Tap again to tick it."
    static let allBackWords = "Back to the list"
    static let allCloseWords = "Those numbers are too close together. Zoom in, or use the list."
    static func allCount(_ on: Int, of all: Int) -> String { "\(on) of \(all) ticked" }
    /// What the map sends for a tap that landed on more than one number: nothing is changed.
    static let allTooClose = "!close"
    static let pinColor = "#55607a"
    static let tieColor = "#ffffff"

    /// A tap on the map of all the work. spots: where each number is on the screen, and its number.
    enum NumberTap: Equatable { case none, one(String), tooClose }
    static func numberTap(at point: CGPoint, spots: [(CGPoint, String)], reach: CGFloat = 30) -> NumberTap {
        let hits = spots.filter { hypot($0.0.x - point.x, $0.0.y - point.y) <= reach }
        if hits.isEmpty { return .none }
        // A WRONG TICK IS A WRONG RECORD: on two numbers at once, nothing is changed and he is told why.
        return hits.count == 1 ? .one(hits[0].1) : .tooClose
    }
    /// The numbers ringed green on that map: the rows ticked as they stand.
    static func tickedNumbers(_ rows: [DotOneRow], _ said: DotSaid) -> Set<String> {
        Set(rows.filter { ticked($0, said) }.compactMap { $0.n.map(String.init) })
    }
    /// The row a number on the map is for.
    static func row(numbered text: String, in rows: [DotOneRow]) -> DotOneRow? {
        rows.first { $0.n.map(String.init) == text }
    }

    static let mapWords = "Show me the map"
    static let backToWords = "Back to the question"
    static let mapNote = "Your DOT work and the sources it asks about. Look only: answer on the question."
    static let gettingWords = "Getting the sources\u{2026}"
    static let noSignalWords = "No signal. The sources could not be fetched. Try again when you have signal."
    static let busyWords = "The Hub is busy. The sources could not be fetched. Try again in an hour."
    static let againWords = "Try again"
    static let perAsk = 20          // breadcrumbs one ask may name (the upload function's own limit)

    /// The breadcrumb ids, in the groups they are asked for.
    static func groups(_ ids: [String]) -> [[String]] {
        stride(from: 0, to: ids.count, by: perAsk).map { Array(ids[$0..<min($0 + perAsk, ids.count)]) }
    }

    /// He tapped the ticked list's button: Yes or No for each piece of work's one source, as ticked.
    static func ticksSaid(_ rows: [DotOneRow], _ said: DotSaid) -> [String: [String: Bool]] {
        var out = said.yes
        for row in rows { out[row.id] = [row.sourceId: ticked(row, said)] }
        return out
    }
}
