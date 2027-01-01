//
//  DotWork.swift
//  MADxSync
//
//  A DOT'S WORK, AND THE DAY PAGE IT IS CHECKED ON.
//
//  A DOT records where he stood and which slot he used. What each piece of work was
//  at is his to say afterwards, on the day page: one day of his work on one map. After
//  a DOT's log has reached the Hub, the app asks the Hub for that DOT's work exactly as
//  the upload page does (the upload function's "dot_review_data"), and the Hub's own
//  review file, run inside the iPad (Field/dotReview.js.txt through
//  Field/dotBridge.js.txt), lays the day out and puts his answers together.
//
//    * The app counts nothing of a DOT by itself: the work comes from the Hub, so this
//      needs signal. It is asked for when a DOT's log is delivered and when the map
//      opens. Never on the clock (build rule 9).
//    * The pass that opens it is the one the upload door handed back for that DOT
//      (HubShelves.dotPasses). A pass the Hub no longer honours is let go of.
//    * The questions the app first asked one screen at a time (Apps 21 to 25) were the
//      prototype. The day page does all they did; they were taken out in App 30b.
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
    // A TRUCK'S SPRAY (App 31a, Field/TruckDay.swift). The same page, the same card: a swath is the piece of work.
    let truck: Bool?          // true: a truck's spray. It has no amount to type, no product to add and no "mistake"
    let onMore: [String]?     // the OTHER sources the Hub put it on by itself: a truck sprays squarely over several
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
    let barely: Bool?         // a truck's spray only just clipped it: never put on it by itself (App 31a)
}

/// WHAT HE DID WITH A PIECE OF WORK ON THE DAY PAGE (App 27). Nothing kept for it: as the Hub worked it out.
struct DayPlaced: Codable, Equatable {
    var source = ""           // he put it on this source
    var more: [String] = []   // ... and on these as well: one piece of work may be on more than one source (App 29b)
    var none = false          // he looked, and it is not on a source
    // (source "" and none false: he took it off its source, and has not said more)
    /// (App 45) A TRUCK'S SPRAY he marked a mistake: on no source, and kept as a mistake. (A DOT's work is marked in
    /// its fixes, and comes back from the review's own rules in the state "mistake".) Left out of a page kept by an
    /// older app: not a mistake.
    var mistake: Bool? = nil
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
    // A truck's day (App 31a): the same screen, and its own words where the DOT's speak of amounts.
    var workWords: String? = nil     // "4 sprays"
    var warnTitle: String? = nil     // "2 sprays to look at"
    var warnHint: String? = nil
    var fixWords: String? = nil      // "Look at 2 sprays"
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
    let truck: Bool?                // (App 31a) a truck's day: its pieces of work are sprays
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


extension DotWork {
    static let checkWords = "Check DOT work"
    static let savingWords = "Saving\u{2026}"
    static let savedWords = "Saved."
    static let keptWords = "No signal. Your answers are kept on \(Phone.here). They send by themselves when there is signal."
    static let busyKeptWords = "The Hub is busy. Your answers are kept on \(Phone.here). They send by themselves within the hour."
    static let tooLateWords = "Too late to save these answers. You will be asked again after your next upload."
    static let notKeptWords = "\(Phone.hereCap) would not keep your answers. Nothing was saved. Free some space and tap Save again."
    /// After a send: is the map to be asked for again? Only when the Hub took something (it holds new work now).
    static func mapAgain(_ tally: DotTally) -> Bool { tally.saved > 0 }

    static let addTitle = "Add a product"
    static let addItWords = "Add it"
    static let takeOffWords = "Take off"
    static let pickProductWords = "Pick the product"
    static let pickUnitWords = "Pick the unit."
    static let productHint = "Product"
    static let methodHint = "Method"
    static let totalHint = "Total you used"
    static let addMost = 3          // products added to one piece of work, beside its own (the review's ADD_MOST)
    static let mistakeWords = "This was a mistake"
    static let amountHint = "How much?"
    static let unitHint = "Unit"
    static let badAmountWords = "Enter the amount as a number, like 0.5"
    /// "The Hub did not keep 2 answers. Tell the office. The rest is saved."
    static func refusedWords(_ n: Int) -> String { n <= 0 ? "" : "The Hub did not keep " + (n == 1 ? "1 answer" : "\(n) answers") + ". Tell the office. The rest is saved." }
    /// The strip's line while answers wait on this iPad (the review is not opened again until they have gone:
    /// until the Hub has them it would hand the same work over a second time).
    static func waitingLine(_ work: Int, name: String) -> String {
        work <= 0 ? "" : (name.isEmpty ? "DOT" : name) + ": your answers for " + (work == 1 ? "1 piece of work" : "\(work) pieces of work") + " are kept on \(Phone.here). They send by themselves when there is signal."
    }

    /// What became of a save, in his words.
    static func result(_ t: DotTally, said: String, more: Bool) -> DotResult {
        if t.waiting > 0 { return DotResult(words: t.busy ? busyKeptWords : keptWords, small: said, good: false, refused: "", more: false) }
        if t.tooLate > 0 && t.saved == 0 { return DotResult(words: tooLateWords, small: "", good: false, refused: "", more: false) }
        return DotResult(words: savedWords, small: said, good: true, refused: refusedWords(t.refused), more: more)
    }


    /// "Check DOT-4A08 work"
    static func checkWords(_ name: String) -> String { name.isEmpty ? checkWords : "Check " + name + " work" }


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

    /// A PIECE OF WORK AS IT STANDS: what the Hub worked out, changed by what he did on the page.
    /// Gives its state and the source it is on ("" none).
    static func dayNow(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> (state: DayState, source: String) {
        let hub = DayState(rawValue: item.state) ?? .none
        if hub == .route { return (.route, "") }
        if hub == .mistake { return (.mistake, "") }
        guard let did = placed[item.id] else { return (hub, hub == .on ? item.onId : "") }
        if did.mistake == true { return (.mistake, "") }
        if !did.source.isEmpty, item.cands.contains(where: { $0.id == did.source }) { return (.on, did.source) }
        if did.none { return (.none, "") }
        return (item.cands.isEmpty ? .none : .pick, "")       // taken off its source: his to sort again
    }
    /// EVERY source a piece of work is on, as it stands: the one the Hub worked out, or the ones he put it on.
    static func daySources(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> [String] {
        let now = dayNow(item, placed)
        guard now.state == .on else { return [] }
        var all = [now.source]
        // As the Hub worked it out, untouched by him: a truck's spray is on every source it squarely covered.
        if placed[item.id] == nil { for extra in item.onMore ?? [] where !all.contains(extra) { all.append(extra) } }
        for extra in placed[item.id]?.more ?? [] where !all.contains(extra) && item.cands.contains(where: { $0.id == extra }) { all.append(extra) }
        return all
    }
    /// THE SOURCES LIT FOR THE PIECE OF WORK HE PICKED: the ones he can tap. Every source it may be put on; but for a
    /// truck's spray that is on a source it touched, only the ones it touched (App 31a4): the Hub does not take a
    /// close-by source for it then, and a dozen lit neighbours round a green number is noise.
    static func dayOffered(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> [DotDayCand] {
        guard item.truck == true else { return item.cands }
        let on = daySources(item, placed)
        let touched = item.cands.filter { $0.touched == true }
        return touched.contains { on.contains($0.id) } ? touched : item.cands
    }
    /// A truck's spray: the Hub takes it on sources it touched, or on sources close by, never both at once.
    static let dayNotBothWords = "Not both. A spray goes on sources it touched, or on ones close by. Take it off the others first."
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
    static let dayOverText = "Everything you placed and changed on this day goes back to how it came in. Nothing you have already saved is touched."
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
        if now.state == .mistake { return dayMistakeSays }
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
        page.label + " \u{00B7} " + (page.truck == true ? TruckDay.countWords(page.items.count) : page.items.count == 1 ? "1 piece of work" : "\(page.items.count) pieces of work")
    }
    // ---- save the day (App 28) ----

    /// What the result says under "Saved.", in the same words.
    static func daySaidWords(_ c: DotDayCounts) -> String {
        let off = c.pick + c.none
        return [c.on > 0 ? "\(c.on) on a source." : "", off > 0 ? "\(off) not on a source." : ""].filter { !$0.isEmpty }.joined(separator: " ")
    }
    // ---- the card's changes (App 29) ----
    static let dayChangeWords = "Change"
    static let dayNotMistakeWords = "Not a mistake"
    static func daySlotWords(_ slot: DotDaySlot) -> String { slot.label + " has no product. Tap to pick it." }
    // THE SAVE SCREEN'S WORDS (App 29f). A missing amount is warned of loudly and never blocks: the big button goes
    // to the fix, and "Save anyway" is the plain one beside it.
    static func daySheetTitle(_ s: DaySave) -> String { "Save " + s.label }
    static func daySheetSmall(_ s: DaySave, name: String) -> String {
        (name.isEmpty ? "" : name + " \u{00B7} ") + (s.workWords ?? (s.work == 1 ? "1 piece of work" : "\(s.work) pieces of work"))
    }
    static let dayOnWords = "On a source"
    static let dayOffWords = "Not on a source"
    static let dayOutWords = "What went out"
    static let dayNothingOutWords = "No product with an amount."
    /// The warning's first line: "2 treatments have no amount", "Slot 3 has no product", or both.
    static func dayWarnTitle(_ s: DaySave) -> String {
        if let truck = s.warnTitle { return truck }
        var parts: [String] = []
        if !s.missing.isEmpty { parts.append(s.missing.count == 1 ? "1 treatment has no amount" : "\(s.missing.count) treatments have no amount") }
        if !s.unnamed.isEmpty { parts.append(s.unnamed.joined(separator: ", ") + (s.unnamed.count == 1 ? " has no product" : " have no product")) }
        return parts.joined(separator: ". ")
    }
    /// What he can do about it, and what happens if he does not.
    static func dayWarnHint(_ s: DaySave) -> String {
        if let truck = s.warnHint { return truck }
        var parts: [String] = []
        if !s.missing.isEmpty { parts.append("Tap one to type its amount, or mark it a mistake. Saved as it is, its source still turns green and the record says \"amount not said\".") }
        if !s.unnamed.isEmpty { parts.append("Go back and tap the red bar to pick the product.") }
        return parts.joined(separator: " ")
    }
    static func dayGapWords(_ gap: DaySaveGap) -> String { "\(gap.n) \u{00B7} " + gap.words }
    /// The big button when something is missing: it goes to the fix, never to the save.
    static func dayFixWords(_ s: DaySave) -> String {
        if let truck = s.fixWords { return truck }
        return s.missing.isEmpty ? dayGoBackWords : s.missing.count == 1 ? "Fix 1 amount" : "Fix \(s.missing.count) amounts"
    }
    static let dayGoBackWords = "Go back"
    static let dayAnywayWords = "Save anyway"
    static let daySaveNowWords = "Save to the Hub"        // (App 29g) the tablet PULLS his work in; saving is what SENDS his answers to the Hub
    /// The strip says so while a day page he worked on has not been saved (rule 5: work waiting is shown).
    static let dayUnsavedWords = "Your day page is not saved yet."
    static func line(_ line: String, unsaved: Bool) -> String { !unsaved ? line : line.isEmpty ? dayUnsavedWords : line + " " + dayUnsavedWords }
    static let dayDoneWords = "Done"
    static let dayCloseDayWords = "Close the day"

    // ---- a tap on a number ----

    /// The work's number before its line, where there is no room for the circle: "#4 · 9:00 AM · BVA 2".
    static func numbered(_ n: Int?, _ line: String) -> String {
        guard let n = n, n > 0 else { return line }
        return "#\(n) \u{00B7} " + line
    }
    /// What the map sends for a tap that landed on more than one number: nothing is changed.
    static let allTooClose = "!close"
    static let tieColor = "#ffffff"

    /// A tap on the day page's map. spots: where each number is on the screen, and its number.
    enum NumberTap: Equatable { case none, one(String), tooClose }
    static func numberTap(at point: CGPoint, spots: [(CGPoint, String)], reach: CGFloat = 30) -> NumberTap {
        let hits = spots.filter { hypot($0.0.x - point.x, $0.0.y - point.y) <= reach }
        if hits.isEmpty { return .none }
        // THE WRONG PIECE OF WORK MUST NEVER BE PICKED: on two numbers at once, none is, and he is told why.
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


    static let noSignalWords = "No signal. The sources could not be fetched. Try again when you have signal."
    static let busyWords = "The Hub is busy. The sources could not be fetched. Try again in an hour."


}

// MARK: - The day page: the map is the tool (App 39)
//
// The web Day Page's rules for a phone and a tablet (the Hub's js/dayPage.js, Hub 451 to 458), in the app.
// Justin, Dec 31 2026: "The UX of this page is the ability to tap the number and tap the source. That needs to be
// opened up ... When we tap a number the card can come up. But as soon as we are scrolling to the next number the card
// collapses ... lose everything else under a menu." These are the words and the small rules; the screen is in
// FieldScreens.swift (dayPanel).

extension DotWork {
    /// WHAT A PIECE OF WORK STILL NEEDS, as it stands. None of these blocks a save: they are what is worth a look.
    enum DayNeed: String, Equatable {
        case kind       // a breadcrumb he has not said is a source or a route
        case sort       // not on a source yet, and there is one it could be on
        case amount     // a treatment with no amount
        var words: String {
            switch self {
            case .kind: return "SOURCE OR ROUTE?"
            case .sort: return "TO SORT"
            case .amount: return "NO AMOUNT"
            }
        }
        /// What to do about it, said in the top bar.
        var help: String {
            switch self {
            case .kind: return "Say if it is a source or a route."
            case .sort: return "Tap a lit source on the map."
            case .amount: return "Tap \u{201C}Type the amount\u{201D}."
            }
        }
    }
    static func dayNeeds(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> [DayNeed] {
        let state = dayNow(item, placed).state
        if state == .mistake || state == .route { return [] }
        var out: [DayNeed] = []
        if dayUnsaid(item) { out.append(.kind) } else if state == .pick { out.append(.sort) }
        if item.missing == true { out.append(.amount) }
        return out
    }
    /// The pieces of work that still need something, in the order of their numbers.
    static func dayNeeding(_ page: DotDayPage, _ placed: [String: DayPlaced]) -> [DotDayItem] {
        page.items.filter { !dayNeeds($0, placed).isEmpty }.sorted { $0.n < $1.n }
    }
    /// The next one after this number that needs something (round to the first again). nil: none but this one.
    static func dayNextNeeding(_ page: DotDayPage, _ placed: [String: DayPlaced], after id: String) -> DotDayItem? {
        let all = dayNeeding(page, placed).filter { $0.id != id }
        let me = page.items.first { $0.id == id }?.n ?? 0
        return all.first { $0.n > me } ?? all.first
    }
    static func dayNeedWords(_ n: Int) -> String { n == 0 ? "Nothing left to fix. Save the day." : n == 1 ? "1 still needs something" : "\(n) still need something" }

    // ---- the colours of a need ----
    static let amountColor = "#ff6b6b"        // no amount: red
    static let askColor = "#c084fc"           // "source or route?": a question to answer, in a colour of its own (not the amber of "to sort")

    /// THE TOP BAR'S MESSAGE for the piece of work he is on: what it needs, in that need's colour.
    /// state: "amount" red, "sort" and "add" amber, "kind" violet, "ok" green.
    struct DayBar: Equatable {
        let state: String
        let title: String
        let help: String
    }
    static let dayDoneMark = "\u{2713} DONE"
    static let dayDoneHelp = "Nothing more is needed on this one."
    static func dayBar(_ item: DotDayItem, _ placed: [String: DayPlaced], adding: Bool) -> DayBar {
        let n = "#\(item.n) \u{00B7} "
        if adding { return DayBar(state: "add", title: n + "ADD A SOURCE", help: dayAnotherHint) }
        let needs = dayNeeds(item, placed)
        if dayNow(item, placed).state == .mistake { return DayBar(state: "mistake", title: n + dayMistakeMark, help: dayMistakeHelp) }
        if needs.isEmpty {
            let says = daySays(item, placed)
            return DayBar(state: "ok", title: n + dayDoneMark, help: says.isEmpty ? dayDoneHelp : says)
        }
        return DayBar(state: needs.contains(.amount) ? "amount" : needs[0].rawValue,
                      title: n + needs.map { $0.words }.joined(separator: " \u{00B7} "), help: needs.map { $0.help }.joined(separator: " "))
    }
    static func dayBarColor(_ state: String) -> String {
        switch state {
        case "amount": return amountColor
        case "kind": return askColor
        case "ok": return DayState.on.color
        case "mistake": return DayState.mistake.color
        default: return DayState.pick.color
        }
    }
    /// The edge of its card, in the same colour.
    static func dayEdgeColor(_ needs: [DayNeed]) -> String {
        needs.contains(.amount) ? amountColor : needs.contains(.kind) ? askColor : needs.isEmpty ? DayState.on.color : DayState.pick.color
    }
    /// The ring of its number on the map ("": white, as every number's). No amount is red, on a source or not, so a
    /// green number with no amount does not look finished; a breadcrumb not yet said is violet.
    static func dayRing(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> String {
        if dayNow(item, placed).state == .mistake { return mistakeRing }       // (App 44) grey, ringed and crossed red
        let needs = dayNeeds(item, placed)
        return needs.contains(.amount) ? amountColor : needs.contains(.kind) ? askColor : ""
    }

    /// THE ONE BUTTON THE SMALL CARD SHOWS for the state the work is in (the ids of the card's buttons; the rest are
    /// behind "More"). No amount: type it. To sort: the map is the tool, and "Not on a source" is the other answer.
    /// Put there by him: Undo. Unsaid: the two answers.
    static func dayLead(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> [String] {
        let state = dayNow(item, placed).state, needs = dayNeeds(item, placed)
        if needs.contains(.kind) { return ["day-kind-source", "day-kind-route"] }
        if needs.contains(.amount) { return ["day-change"] }
        if state == .mistake { return ["day-not-mistake"] }
        if state == .pick { return ["day-not-on"] }
        if placed[item.id] != nil { return ["day-undo"] }
        if state == .on { return ["day-take-off"] }
        return ["day-change"]
    }
    /// A PIECE OF WORK THAT NEEDS NOTHING MORE IS LET GO after his answer (a tap on a source, "Not on a source", "All
    /// it touched"): nothing is picked, ready for the next number. One that still needs something (no amount) stays
    /// the one he is on, and the top bar says what.
    static func dayLetGo(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> Bool { dayNeeds(item, placed).isEmpty }

    static let dayTypeAmountWords = "Type the amount"

    // ---- App 44: A MISTAKE IS ONE TAP, AND A WHOLE PILE OF THEM IS ONE TAP ----
    // His words: "It's going to be common to have several false inputs during regular work. A tech may have a plug
    // or an issue. And pull over and work the system a few times. And every single one of those is going to show up
    // in these reviews." "It needs to be fast, easy to access, and wipe out full stacks and swaths." And: "I don't
    // want a big intrusive pill to clutter what we spent half the day fixing."
    // So: a small "Mistake" on the card's own row, and one line under a pile's list for all of them. A mistake is
    // KEPT, never deleted: grey, ringed and crossed red on the map, and "Not a mistake" brings it back.
    static let mistakeRing = "#e24b4a"
    static let dayMistakeShort = "Mistake"
    static let dayMistakeMark = "\u{2715} MISTAKE"
    static let dayMistakeHelp = "Marked a mistake. It is kept, and not counted as work. \"Not a mistake\" brings it back."
    /// Is the number drawn crossed out? (Its colour says so: only a mistake is that grey.)
    static func dayCrossed(color: String) -> Bool { color == DayState.mistake.color }
    /// MAY THIS PIECE OF WORK BE MARKED A MISTAKE FROM THE CARD? Any that is not one already, and not a route.
    /// (App 45: a truck's spray too. The Hub takes one since Hub 459.)
    static func dayMayMistake(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> Bool {
        let state = dayNow(item, placed).state
        return state != .mistake && state != .route
    }
    static let dayMistakeSays = "Marked a mistake. It will not be counted."
    /// THE PILE'S ONE LINE FOR ALL OF IT. Which way it goes, and what it says: while any of the pile may still be
    /// marked, "All 12 here were a mistake" (those already marked are counted in: it is the pile he is speaking of);
    /// when every one of them is a mistake, "None of these 12 were a mistake" takes it back. nil: a number alone
    /// (its card has its own).
    struct PileMistake: Equatable { let wrong: Bool; let ids: [String]; let words: String }
    static func dayPileMistake(_ pile: [DotDayItem], _ placed: [String: DayPlaced]) -> PileMistake? {
        let mine = pile.filter { DayState(rawValue: $0.state) != .route }
        guard mine.count > 1 else { return nil }
        let may = mine.filter { dayMayMistake($0, placed) }
        if may.isEmpty { return PileMistake(wrong: false, ids: mine.map { $0.id }, words: "None of these \(mine.count) were a mistake") }
        return PileMistake(wrong: true, ids: may.map { $0.id }, words: "All \(mine.count) here were a mistake")
    }
    static let dayMenuWords = "The rest of the day"
    static let dayCardCloseWords = "Close this card"
    static func dayMoreWords(_ open: Bool) -> String { open ? "More \u{25B4}" : "More \u{25BE}" }
    static func dayNextShort(_ item: DotDayItem) -> String { "Next #\(item.n) \u{203A}" }
    static func dayGoWords(_ item: DotDayItem) -> String { "Go to #\(item.n) \u{203A}" }
    static func dayAmountCountWords(_ n: Int) -> String { "\(n) no amount" }

    // ---- NUMBERS ON TOP OF EACH OTHER: a pile (App 40; the web Day Page's Hub 444, 454, 456 and 457) ----
    //
    // A truck parked and spraying, or a DOT pressed many times in one yard, puts many numbers on one spot, and no zoom
    // pulls them apart. He is never told to zoom in: he is shown the numbers as a list and picks one by its own line.
    // IN A PILE THE CARD STAYS OPEN after his answer (the next one cannot be tapped on the map), and "Next" walks the
    // whole pile, done or not, round and round. Justin: "it moves along from one to the next even if the HUB thinks
    // it's done. I need a way to navigate lists like this."
    // A NUMBER IS IN A PILE BECAUSE OF WHERE IT IS, not because of how its card was opened: a tap that lands on the
    // rim of one number of a pile, and "Next" or "Go to" arriving at one, are in the pile too.

    /// (App 41) HOW CLOSE TWO NUMBERS ARE TO BE ONE PILE: a fingertip (44 points). Wider than a tap's own reach (30):
    /// numbers that touch or overlap on the screen look like one stack to him, so they ARE one, and he is never shown
    /// a part of a stack as if it were all of it.
    static let pileReach: CGFloat = 44
    /// The numbers within a tap's reach of the point, nearest first.
    static func numberHits(at point: CGPoint, spots: [(CGPoint, String)], reach: CGFloat = 30) -> [String] {
        spots.filter { hypot($0.0.x - point.x, $0.0.y - point.y) <= reach }
            .sorted { hypot($0.0.x - point.x, $0.0.y - point.y) < hypot($1.0.x - point.x, $1.0.y - point.y) }.map { $0.1 }
    }
    /// THE PILE THESE NUMBERS SIT IN, on the screen as it is: every number that cannot be tapped apart from them. Two
    /// numbers are together when they are within a tap's reach of each other, and a pile is every number linked that
    /// way, one to the next. In the order of `spots`. A number alone gives just itself.
    static func crowd(of ids: [String], spots: [(CGPoint, String)], reach: CGFloat = pileReach) -> [String] {
        var inIt = Set(ids.filter { id in spots.contains { $0.1 == id } })
        var edge = spots.filter { inIt.contains($0.1) }
        while !edge.isEmpty {
            let from = edge
            edge = []
            for spot in spots where !inIt.contains(spot.1) {
                if from.contains(where: { hypot($0.0.x - spot.0.x, $0.0.y - spot.0.y) <= reach }) { inIt.insert(spot.1); edge.append(spot) }
            }
        }
        return spots.filter { inIt.contains($0.1) }.map { $0.1 }
    }
    /// A pile as the day page keeps it: the numbers in the order of their numbers, and none at all for a number alone.
    static func dayPile(_ letters: [String]) -> [String] {
        let all = Array(Set(letters)).sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }
        return all.count > 1 ? all : []
    }
    /// "Next" in a pile: the next number of the pile, done or not; after the last, the first again.
    static func dayPileNext(_ pile: [DotDayItem], after id: String) -> DotDayItem? {
        guard pile.count > 1, let at = pile.firstIndex(where: { $0.id == id }) else { return nil }
        return pile[(at + 1) % pile.count]
    }
    static func dayPileTitle(_ n: Int) -> String { "\(n) numbers are on top of each other here. Pick one." }
    /// Where he is in the pile, said in the top bar: "3 of 6".
    static func dayPileWords(_ i: Int, _ n: Int) -> String { "\(i) of \(n)" }
    static func dayPileBackWords(_ others: Int) -> String { "The other \(others) here" }
}
