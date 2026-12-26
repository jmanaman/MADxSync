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

/// What the DOT review would offer him: how many things wait for an answer, and its own words for the work.
struct DotOffer: Equatable {
    let asked: Int
    let words: String         // "2 breadcrumbs, 3 spot treatments and 1 observed"
    let unit: String          // the DOT's name, as the Hub says it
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

/// One "What was it at?" he has answered: the piece of work, and the sources he put it on (none: not at a source).
struct DotAtSaid: Equatable {
    let id: String
    let picks: [String]
}

/// The review's next screen, by the review's own ladder, with every screen's words.
struct DotStep: Decodable, Equatable {
    let screen: String        // slots, crumbs, sources, drains, mixed, at, bunch, one, several or end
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
    let later: Int            // what the review still has to ask that the app does not yet
}

/// What he has answered so far in the DOT review (the review's own "choices", his Yes and No, and how far he is).
struct DotSaid: Equatable {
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

    /// As the review file takes it.
    var wire: [String: Any] {
        ["product": product, "kind": kind, "drains": drains, "spotFor": spotFor, "yes": yes,
         "at": at.map { ["id": $0.id, "picks": $0.picks] as [String: Any] }, "bunch": bunch, "bunchEach": bunchEach,
         "slotsDone": slotsDone, "kindsDone": kindsDone, "oneDone": oneDone, "severalAt": severalAt]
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
    static let endTitle = "That is as far as this build goes."
    static let endWords = "Every question is answered. Nothing has been sent to the Hub: Save is being built next."
    /// "3 more questions are still to come." What the review asks that the app does not yet.
    static func laterWords(_ n: Int) -> String { n <= 0 ? "" : (n == 1 ? "1 more question is" : "\(n) more questions are") + " still to be built into the app." }

    /// "Check DOT-4A08 work"
    static func checkWords(_ name: String) -> String { name.isEmpty ? checkWords : "Check " + name + " work" }

    /// Is this piece of work ticked? His own change, else how the review starts it.
    static func ticked(_ row: DotOneRow, _ said: DotSaid) -> Bool { said.ticks[row.id] ?? row.ticked }

    /// The button under a path's ticked rows: "Put it on this 1 source" / "Put it on these 3 sources".
    static func putWords(_ n: Int) -> String { n == 1 ? "Put it on this 1 source" : "Put it on these \(n) sources" }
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
