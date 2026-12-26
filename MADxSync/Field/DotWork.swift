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
//  WHAT HE HAS ANSWERED IS KEPT IN THE APP WHILE IT IS OPEN, AND NOTHING IS SENT YET.
//  The questions about several sources, drains and "What was it at?", and Save, are
//  the next builds. Until Save is built nothing here reaches the Hub.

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

struct DotModel: Decodable, Equatable {
    let unit: String
    let products: [DotProduct]
    let slots: DotSlots
    let crumbs: DotCrumbs
    let one: DotOne
    let later: Int            // what the review still has to ask that these screens do not
}

/// What he has answered so far in the DOT review.
struct DotSaid: Equatable {
    var product: [String: String] = [:]       // slot key: product id
    var kind: [String: String] = [:]          // breadcrumb id: source or route
    var ticks: [String: Bool] = [:]           // piece of work: ticked or not, where he changed it

    /// As the review file takes it.
    var wire: [String: Any] { ["product": product, "kind": kind] }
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
    static let endWords = "Nothing has been sent to the Hub. The rest of the questions and Save are being built next."

    /// "Check DOT-4A08 work"
    static func checkWords(_ name: String) -> String { name.isEmpty ? checkWords : "Check " + name + " work" }

    /// Is this piece of work ticked? His own change, else how the review starts it.
    static func ticked(_ row: DotOneRow, _ said: DotSaid) -> Bool { said.ticks[row.id] ?? row.ticked }

    /// Which screens there are to show, in the review's order: slots (if a slot was used), breadcrumbs (if any),
    /// the ticked list (if anything touched one source).
    static func steps(_ model: DotModel) -> [String] {
        var out: [String] = []
        if model.slots.days.contains(where: { !$0.slots.isEmpty }) { out.append("slots") }
        if !model.crumbs.rows.isEmpty { out.append("crumbs") }
        if !model.one.rows.isEmpty { out.append("one") }
        return out
    }
}
