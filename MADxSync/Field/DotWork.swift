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

// ---- THE DAY PAGE (App 26): one day of his work on one map, as a picture and not a quiz ----

struct DotDayTab: Decodable, Equatable, Identifiable {
    let key: String           // 2026-12-26
    let label: String         // Saturday Dec 26
    let count: Int            // pieces of work that day
    var id: String { key }
}

struct DotDayItem: Decodable, Equatable, Identifiable {
    let id: String
    let n: Int                // the work's number, as everywhere
    let what: String          // spot, observed, breadcrumb
    let at: [Double]          // where he pressed (the middle of a path he walked): lat, lon
    let path: [[Double]]      // a breadcrumb: the path he walked
    let state: String         // on, pick, none, route (DotWork.DayState)
    let line: String          // "Spot treatment · 4:23 PM · Practice Oil · 0.25 gal · hand can"
    let says: String          // "On River ditch." / "It touched no source. 2 are close by." / "Not on a source."
    let ties: [[[Double]]]    // from where he pressed to each source it touched
    let onId: String          // the ONE source it touched ("": it touched none, or several)
    let cands: [DotDayCand]   // the sources he may put it on: the ones it touched, then the ones close by
    let tapped: [String]?     // (App 29d) of those, the ones he TAPPED on the map that day with this work's word: the page opens with it on them
    // What the card may change, as it stands now (App 29).
    let usesProduct: Bool?    // false for an observed press: it has no product, amount or method
    let product: String?      // the product's id ("": its slot has no name yet)
    let amount: String?       // "2", or "" when it has none
    let unit: String?
    let method: String?
    let missing: Bool?        // it should have an amount and has none
    // A breadcrumb (App 29b).
    let crumb: Bool?
    let kindNow: String?      // source, route, or "" (not said on the DOT, and not said here yet)
    let needs: Bool?          // a source whose sources the Hub has not handed over yet: they are fetched
    let drains: Int?          // storm drains its path passed
    let drainsSaid: Bool?     // his ONE answer for all of them (nil: not said)
    // The products he added to it, the ones he may still add, and whether it has as many as it may.
    let added: [DotFixAdded]?
    let left: [String]?
    let full: Bool?
}

/// Something to pick from on the day page's card: a product, or a slot that has no product yet.
struct DotDayPick: Decodable, Equatable, Identifiable {
    let id: String
    let name: String
}
struct DotDaySlot: Decodable, Equatable, Identifiable {
    let key: String           // 2026-12-26|2
    let label: String         // Slot 2
    var id: String { key }
}

/// WHAT HE CHANGED ON THE DAY PAGE'S CARDS (App 29): by piece of work, and the slots he named.
struct DayFixes: Codable, Equatable {
    var fix: [String: DotFix] = [:]
    var slots: [String: String] = [:]          // '<day>|<slot>': product id
    var kind: [String: String] = [:]           // a breadcrumb: source or route (App 29b)
    var drains: [String: Bool] = [:]           // a breadcrumb: his one answer for the drains on its path
    var added: [String: [DotAdded]] = [:]      // the products he added to a piece of work
    var isEmpty: Bool { fix.isEmpty && slots.isEmpty && kind.isEmpty && drains.isEmpty && added.isEmpty }
    /// As the bridge takes it.
    var wire: String {
        let all: [String: Any] = [
            "fix": fix.mapValues { ["typed": $0.typed, "unit": $0.unit, "mistake": $0.mistake, "product": $0.product, "method": $0.method] as [String: Any] },
            "product": slots, "kind": kind, "drains": drains,
            "added": added.mapValues { $0.map { ["product": $0.product, "typed": $0.typed, "unit": $0.unit, "method": $0.method] } },
        ]
        return (try? JSONSerialization.data(withJSONObject: all)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}

/// A source a piece of work may be put on.
struct DotDayCand: Decodable, Equatable {
    let id: String
    let name: String
    let type: String
    let at: [Double]          // the corner of it nearest to where he was: the line from the number ends here
    let touched: Bool?        // the work touched it (not only close by): lit bright and filled when he picks that work
}

/// WHAT HE DID WITH A PIECE OF WORK ON THE DAY PAGE (App 27). Nothing kept for it: as the Hub worked it out.
struct DayPlaced: Codable, Equatable {
    var source = ""           // he put it on this source
    var more: [String] = []   // ... and on these as well: one piece of work may be on more than one source (App 29b)
    var none = false          // he looked, and it is not on a source
    // (source "" and none false: he took it off its source, and has not said more)
}

/// THE SAVE SCREEN (App 29f): what he is about to sign for one day, said before it is saved. It never blocks a save.
struct DaySaveLine: Decodable, Equatable, Identifiable {
    let name: String          // the product ("P2" for a slot with no product yet, as the review says it)
    let amount: String        // "14 oz"
    var id: String { name + "|" + amount }
}
/// A treatment with no amount: its number, and "Spot treatment 2:14 PM".
struct DaySaveGap: Decodable, Equatable, Identifiable {
    let id: String
    let n: Int
    let words: String
}
struct DaySave: Decodable, Equatable {
    let key: String
    let label: String         // Saturday Dec 26
    let work: Int             // pieces of work that day
    let on: Int
    let off: Int
    let products: [DaySaveLine]
    let also: [String]        // dips, new sources, routes, mistakes: the review's own lines
    let missing: [DaySaveGap]
    let unnamed: [String]     // "Slot 3": used that day, and no product yet
    /// Is there anything he is warned of?
    var warns: Bool { !missing.isEmpty || !unnamed.isEmpty }
}

/// THE DAY PAGE AS HE LEFT IT (App 29d), kept so that closing the app before Save loses nothing.
/// It is kept BY PIECE OF WORK, for each DOT (App 29g). A piece of work is the same piece of work whichever send
/// brought it: sending the DOT's log again, with two more presses in it, must not throw away what he had done.
struct DayKept: Codable, Equatable {
    var placed: [String: DayPlaced]
    var fixes: DayFixes
    var tapsUsed: [String]             // the pieces of work his taps have already been used for (sorted)
    var isEmpty: Bool { placed.isEmpty && fixes.isEmpty && tapsUsed.isEmpty }
}

struct DotDaySource: Decodable, Equatable {
    let id: String
    let name: String
    let type: String
    let state: String         // on: a piece of work is on it. pick: one could be
    let points: [[Double]]
    let closed: Bool
}

struct DotDayCounts: Decodable, Equatable {
    let on: Int
    let pick: Int
    let none: Int
    let route: Int
    var mistake: Int? = nil   // marked a mistake: on the page, and left out of the save's counts
}

struct DotDayPage: Decodable, Equatable {
    let days: [DotDayTab]
    let key: String
    let label: String
    let items: [DotDayItem]
    let sources: [DotDaySource]
    let counts: DotDayCounts
    let products: [DotDayPick]?     // the district's products, for the card
    let methods: [DotMethod]?       // the DOT's own methods
    let unnamed: [DotDaySlot]?      // slots used that day that have no product yet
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
    // ---- the day page (App 26) ----

    /// What the Hub could work out for a piece of work, and the one colour that says so on the day page.
    /// (On that page a colour means ONLY this: the district's own colours are dimmed under it.)
    enum DayState: String, CaseIterable {
        case on, pick, none, route, mistake
        var color: String {
            switch self {
            case .mistake: return "#3f4656"   // marked a mistake: dark, out of the way
            case .on: return "#16a34a"        // green: on a source
            case .pick: return "#f59e0b"      // amber: his to sort
            case .none: return "#8a93a6"      // grey: not on a source
            case .route: return "#5b6bd6"     // a fog / WALS route
            }
        }
        func words(_ n: Int) -> String {
            switch self {
            case .on: return "\(n) on a source"
            case .pick: return "\(n) to sort"
            case .none: return "\(n) not on a source"
            case .route: return n == 1 ? "1 route" : "\(n) routes"
            case .mistake: return n == 1 ? "1 mistake" : "\(n) mistakes"
            }
        }
    }
    static func dayColor(_ state: String) -> String { (DayState(rawValue: state) ?? .none).color }

    /// A PIECE OF WORK AS IT STANDS: what the Hub worked out, changed by what he did on the page.
    /// Gives its state and the source it is on ("" none).
    static func dayNow(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> (state: DayState, source: String) {
        let hub = DayState(rawValue: item.state) ?? .none
        if hub == .route { return (.route, "") }
        if hub == .mistake { return (.mistake, "") }
        guard let did = placed[item.id] else { return (hub, hub == .on ? item.onId : "") }
        if !did.source.isEmpty, item.cands.contains(where: { $0.id == did.source }) { return (.on, did.source) }
        if did.none { return (.none, "") }
        return (item.cands.isEmpty ? .none : .pick, "")       // taken off its source: his to sort again
    }
    /// EVERY source a piece of work is on, as it stands: the one the Hub worked out, or the ones he put it on.
    static func daySources(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> [String] {
        let now = dayNow(item, placed)
        guard now.state == .on else { return [] }
        var all = [now.source]
        for extra in placed[item.id]?.more ?? [] where !all.contains(extra) && item.cands.contains(where: { $0.id == extra }) { all.append(extra) }
        return all
    }
    /// HIS TAPS ON THE MAP THAT DAY PUT THE WORK ON ITS SOURCE (App 29d). The bridge says which sources he tapped for
    /// each piece of work (item.tapped). Each piece of work is offered its taps ONCE (used): after that what the page
    /// holds for it is his, so a number he took off, moved or undid is never put back by the same tap.
    /// A piece of work he has already placed, or one that cannot be placed yet, is left as it is.
    static func dayTapPlaces(_ page: DotDayPage, placed: [String: DayPlaced], used: Set<String>) -> (placed: [String: DayPlaced], used: Set<String>) {
        var placed = placed, used = used
        for item in page.items {
            let taps = (item.tapped ?? []).filter { id in item.cands.contains { $0.id == id } }
            guard let first = taps.first, !used.contains(item.id), dayCanPlace(item) else { continue }
            used.insert(item.id)
            if placed[item.id] == nil { placed[item.id] = DayPlaced(source: first, more: Array(taps.dropFirst())) }
        }
        return (placed, used)
    }
    /// What is kept, for the work the Hub hands over NOW: a piece of work that is no longer there (saved, or removed
    /// by the office) and a slot of a day that is no longer there are dropped. Everything else is as he left it.
    static func dayStill(_ kept: DayKept, work: Set<String>, days: Set<String>) -> DayKept {
        var still = kept
        still.placed = kept.placed.filter { work.contains($0.key) }
        still.fixes.fix = kept.fixes.fix.filter { work.contains($0.key) }
        still.fixes.kind = kept.fixes.kind.filter { work.contains($0.key) }
        still.fixes.drains = kept.fixes.drains.filter { work.contains($0.key) }
        still.fixes.added = kept.fixes.added.filter { work.contains($0.key) }
        still.fixes.slots = kept.fixes.slots.filter { days.contains(String($0.key.split(separator: "|").first ?? "")) }
        still.tapsUsed = kept.tapsUsed.filter { work.contains($0) }
        return still
    }
    /// "START THIS DAY OVER" (App 29g). His work on the page is kept by itself, so he needs a way back: "I forgot where
    /// I was, start over". Is there anything of HIS on this day: a number he placed, moved or took off, or a card he
    /// changed? (A number his own tap put there, untouched, is how the day came in: it is not counted.)
    static func dayHasMine(_ page: DotDayPage, placed: [String: DayPlaced], fixes: DayFixes) -> Bool {
        if fixes.slots.keys.contains(where: { $0.hasPrefix(page.key + "|") }) { return true }
        return page.items.contains { item in
            (placed[item.id] != nil && !dayByTap(item, placed)) || fixes.fix[item.id] != nil || fixes.kind[item.id] != nil
                || fixes.drains[item.id] != nil || fixes.added[item.id] != nil
        }
    }
    static let dayOverWords = "Start this day over"
    static func dayOverTitle(_ page: DotDayPage) -> String { "Start " + page.label + " over?" }
    static let dayOverText = "Everything you placed and changed on this day goes back to how it came in from the DOT. Nothing you have already saved is touched."
    static let dayOverYes = "Start over"
    static let dayOverNo = "Keep my work"
    /// More than one day waits: the page opens on the oldest, and says the others are there.
    static func dayManyWords(_ page: DotDayPage) -> String { page.days.count > 1 ? "\(page.days.count) days to check. Tap a day to see it." : "" }
    /// He saved one day. What he had done on the OTHER days' pages stays kept: this day's work, and the slots he
    /// named for it, are finished with.
    static func dayLeft(_ kept: DayKept, without page: DotDayPage) -> DayKept {
        let gone = Set(page.items.map(\.id))
        var left = kept
        left.placed = kept.placed.filter { !gone.contains($0.key) }
        left.fixes.fix = kept.fixes.fix.filter { !gone.contains($0.key) }
        left.fixes.kind = kept.fixes.kind.filter { !gone.contains($0.key) }
        left.fixes.drains = kept.fixes.drains.filter { !gone.contains($0.key) }
        left.fixes.added = kept.fixes.added.filter { !gone.contains($0.key) }
        left.fixes.slots = kept.fixes.slots.filter { !$0.key.hasPrefix(page.key + "|") }
        left.tapsUsed = kept.tapsUsed.filter { !gone.contains($0) }
        return left
    }
    /// Is it where his tap put it (and nowhere else)? Then its card says so.
    static func dayByTap(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> Bool {
        guard let taps = item.tapped, let first = taps.first, let did = placed[item.id] else { return false }
        return !did.none && did.source == first && did.more == Array(taps.dropFirst())
    }
    static let dayTapWords = "Your tap put it there."
    static let dayYouWords = "You put it there."
    /// The sources it touched: "All 3 it touched" puts it on each of them.
    static func dayTouched(_ item: DotDayItem) -> [String] { item.cands.filter { $0.touched == true }.map { $0.id } }
    static func dayAllWords(_ n: Int) -> String { "All \(n) it touched" }
    static let dayAnotherWords = "Add another source"
    static let dayAnotherHint = "Tap the other source on the map."
    static let daySourceWords = "It is a source"
    static let dayRouteWords = "It is a route"
    static func dayDrainWords(_ n: Int) -> String { n == 1 ? "It passed 1 storm drain." : "It passed \(n) storm drains." }
    static let dayDrainsYes = "Treated them"
    static let dayDrainsNo = "Did not"
    static let dayAddProductWords = "Add a product"

    /// The counts as they stand.
    static func dayCounts(_ page: DotDayPage, _ placed: [String: DayPlaced]) -> DotDayCounts {
        var n: [DayState: Int] = [:]
        for item in page.items { n[dayNow(item, placed).state, default: 0] += 1 }
        return DotDayCounts(on: n[.on] ?? 0, pick: n[.pick] ?? 0, none: n[.none] ?? 0, route: n[.route] ?? 0, mistake: n[.mistake])
    }
    /// What the card says of it, as it stands.
    static func daySays(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> String {
        let hub = DayState(rawValue: item.state) ?? .none
        guard let did = placed[item.id], hub != .route, hub != .mistake else { return item.says }
        let now = dayNow(item, placed)
        if now.state == .on {
            let all = daySources(item, placed)
            let who = dayByTap(item, placed) ? dayTapWords : dayYouWords
            if all.count > 1 { return "On \(all.count) sources. " + who }
            let name = item.cands.first { $0.id == now.source }?.name ?? ""
            return "On " + (name.isEmpty ? "a source" : name) + ". " + who
        }
        if did.none { return "Not on a source. You said so." }
        return "Taken off its source."
    }
    /// How strongly a number is drawn on the day page: the one he picked at full strength and the rest faded back;
    /// with none picked, all of them at full strength.
    static func dayPinStrength(picked: Bool, anyPicked: Bool) -> CGFloat { picked || !anyPicked ? 1 : 0.3 }
    static let dayTapSourceWords = "Tap one of the lit sources on the map."
    /// A breadcrumb the DOT was not told the kind of: nothing is worked out for it until he says (no guessing).
    static func dayUnsaid(_ item: DotDayItem) -> Bool { item.crumb == true && (item.kindNow ?? "").isEmpty }
    static let dayWhichWords = "Tap which it was:"
    /// Is there a source on the map he can tap for it, as it stands?
    static func dayCanPlace(_ item: DotDayItem) -> Bool { !dayUnsaid(item) && item.needs != true && !item.cands.isEmpty }
    static let dayNotOnWords = "Not on a source"
    static let dayTakeOffWords = "Take it off this source"
    static let dayUndoWords = "Undo"
    /// What the map sends for a tap on a source he may pick: this, then the source's id.
    static let daySourcePrefix = "src:"
    /// One line of the counts under the map: a colour and "24 on a source".
    struct DayCount: Identifiable, Equatable {
        let state: DayState
        let words: String
        var id: String { state.rawValue }
    }
    /// The counts under the map, the ones that are not nothing.
    static func dayCounts(_ c: DotDayCounts) -> [DayCount] {
        [(DayState.on, c.on), (.pick, c.pick), (.none, c.none), (.route, c.route), (.mistake, c.mistake ?? 0)].filter { $0.1 > 0 }.map { DayCount(state: $0.0, words: $0.0.words($0.1)) }
    }
    static func dayTitle(_ page: DotDayPage) -> String {
        page.label + " \u{00B7} " + (page.items.count == 1 ? "1 piece of work" : "\(page.items.count) pieces of work")
    }
    static let dayHint = "Tap a number to see what it was."
    // ---- save the day (App 28) ----

    /// THE SAVE BUTTON SAYS WHAT HE IS SIGNING: his tap on it is his word for the whole day.
    /// "Save: 20 on a source, 9 not on a source". (A route is neither: it is saved as the route it is.)
    static func daySaveWords(_ c: DotDayCounts) -> String {
        let off = c.pick + c.none
        var parts: [String] = []
        if c.on > 0 { parts.append("\(c.on) on a source") }
        if off > 0 { parts.append("\(off) not on a source") }
        return parts.isEmpty ? "Save" : "Save: " + parts.joined(separator: ", ")
    }
    /// What the result says under "Saved.", in the same words.
    static func daySaidWords(_ c: DotDayCounts) -> String {
        let off = c.pick + c.none
        return [c.on > 0 ? "\(c.on) on a source." : "", off > 0 ? "\(off) not on a source." : ""].filter { !$0.isEmpty }.joined(separator: " ")
    }
    // ---- the card's changes (App 29) ----
    static let dayChangeWords = "Change"
    static let dayNotMistakeWords = "Not a mistake"
    static func daySlotWords(_ slot: DotDaySlot) -> String { slot.label + " has no product. Tap to pick it." }
    /// The numbers that should have an amount and have none: "No amount on #8, #12." ("" none).
    static func dayMissing(_ page: DotDayPage) -> String {
        let all = page.items.filter { $0.missing == true }.map { "#\($0.n)" }
        return all.isEmpty ? "" : "No amount on " + all.joined(separator: ", ") + ". Tap it, then Change."
    }
    // THE SAVE SCREEN'S WORDS (App 29f). A missing amount is warned of loudly and never blocks: the big button goes
    // to the fix, and "Save anyway" is the plain one beside it.
    static func daySheetTitle(_ s: DaySave) -> String { "Save " + s.label }
    static func daySheetSmall(_ s: DaySave, name: String) -> String {
        (name.isEmpty ? "" : name + " \u{00B7} ") + (s.work == 1 ? "1 piece of work" : "\(s.work) pieces of work")
    }
    static let dayOnWords = "On a source"
    static let dayOffWords = "Not on a source"
    static let dayOutWords = "What went out"
    static let dayNothingOutWords = "No product with an amount."
    /// The warning's first line: "2 treatments have no amount", "Slot 3 has no product", or both.
    static func dayWarnTitle(_ s: DaySave) -> String {
        var parts: [String] = []
        if !s.missing.isEmpty { parts.append(s.missing.count == 1 ? "1 treatment has no amount" : "\(s.missing.count) treatments have no amount") }
        if !s.unnamed.isEmpty { parts.append(s.unnamed.joined(separator: ", ") + (s.unnamed.count == 1 ? " has no product" : " have no product")) }
        return parts.joined(separator: ". ")
    }
    /// What he can do about it, and what happens if he does not.
    static func dayWarnHint(_ s: DaySave) -> String {
        var parts: [String] = []
        if !s.missing.isEmpty { parts.append("Tap one to type its amount, or mark it a mistake. Saved as it is, its source still turns green and the record says \"amount not said\".") }
        if !s.unnamed.isEmpty { parts.append("Go back and tap the red bar to pick the product.") }
        return parts.joined(separator: " ")
    }
    static func dayGapWords(_ gap: DaySaveGap) -> String { "\(gap.n) \u{00B7} " + gap.words }
    /// The big button when something is missing: it goes to the fix, never to the save.
    static func dayFixWords(_ s: DaySave) -> String {
        s.missing.isEmpty ? dayGoBackWords : s.missing.count == 1 ? "Fix 1 amount" : "Fix \(s.missing.count) amounts"
    }
    static let dayGoBackWords = "Go back"
    static let dayAnywayWords = "Save anyway"
    static let daySaveNowWords = "Save to the Hub"        // (App 29g) the tablet PULLS his work in; saving is what SENDS his answers to the Hub
    /// The strip says so while a day page he worked on has not been saved (rule 5: work waiting is shown).
    static let dayUnsavedWords = "Your day page is not saved yet."
    static func line(_ line: String, unsaved: Bool) -> String { !unsaved ? line : line.isEmpty ? dayUnsavedWords : line + " " + dayUnsavedWords }
    static let dayQuestionsWords = "Answer the questions instead"
    static let dayDoneWords = "Done"
    static let dayAnswerWords = "Answer the questions"
    static let dayCloseWords = "Close"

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
    /// How far a point on the screen is from an outline drawn there (its edges; one point: that point).
    static func farFrom(_ p: CGPoint, _ ring: [CGPoint], closed: Bool) -> CGFloat {
        guard let first = ring.first else { return .greatestFiniteMagnitude }
        if ring.count == 1 { return hypot(first.x - p.x, first.y - p.y) }
        var least = CGFloat.greatestFiniteMagnitude
        let last = closed ? ring.count : ring.count - 1
        for i in 0..<last {
            let a = ring[i], b = ring[(i + 1) % ring.count]
            let dx = b.x - a.x, dy = b.y - a.y, long = dx * dx + dy * dy
            let t = long > 0 ? max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / long)) : 0
            least = min(least, hypot(a.x + t * dx - p.x, a.y + t * dy - p.y))
        }
        return least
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
