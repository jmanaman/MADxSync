//
//  History.swift
//  MADxSync
//
//  THE SOURCE'S TREATMENTS, A DAY AT A TIME, ON ITS CARD (App 32).
//
//  The same card the office reads on the Hub and a tech reads on the field page: one treatment for each day,
//  every unit, DOT and truck alike, each day's amounts in bright green, each problem in amber. Justin, Dec 29
//  2026: "I need you to lock in that we want cohesion. We want everything to look like one cohesive tool...
//  we want the DOT work to show up as well as the truck work in the cards."
//
//  HOW IT IS THE SAME CARD
//  The Hub's own file makes it (sourceHistory.js, carried in the app as Field/sourceHistory.js.txt and held to
//  the Hub's by a fingerprint). It is handed the source's LINES, one for each piece of confirmed work, which
//  the Hub's door hands over (field_source_history), and it gives back the card as a MODEL: what is said, in
//  what order, and how each part is to read. This file only holds that model and what is kept of it. The
//  drawing is HistoryPanel (Field/FieldScreens.swift). No amount is worked out in the app.
//
//  WHEN IT IS ASKED FOR (the least data): when a source's card is opened, and again only when the source's
//  last treatment is not the one that was asked about. The map asks nothing new. A source never treated asks
//  nothing at all.
//
//  NO SIGNAL: the card shows the copy this iPad last saw of that source, and says how old it is. The last
//  History.kept sources he opened are kept, one file for each Hub, each marked with who read it.
//

import Foundation

/// One part of a row: the words, and how they read ("strong", "kind", "quiet", "amount", "warn", "name").
struct HistorySpan: Codable, Equatable {
    let t: String
    let r: String
}

/// One row of amounts. inset: it is said OF the row above it.
struct HistoryRow: Codable, Equatable {
    let spans: [HistorySpan]
    let inset: Bool
}

/// One unit of a day: its heading, its own amounts (when the day has more than one unit), each piece of work
/// (when it did more than one), one piece's own detail, and plain notes.
struct HistoryUnit: Codable, Equatable {
    let head: [HistorySpan]
    let rows: [HistoryRow]
    let each: [String]
    let more: [String]
    let notes: [String]
}

/// One day of a source: a treatment, or a day with nothing but Observed.
struct HistoryDay: Codable, Equatable, Identifiable {
    let day: String                 // "2026-12-29"
    let kind: String                // "treatment" or "observed"
    let head: [HistorySpan]
    let total: [HistoryRow]         // the day's amounts: read with the day shut
    let units: [HistoryUnit]
    var id: String { day }
}

/// What the card shows of the source's treatments: the days, and one plain line over them when there is one to say.
struct HistoryCard: Equatable {
    var days: [HistoryDay] = []
    var note = ""
    var isEmpty: Bool { days.isEmpty && note.isEmpty }
}

/// The copy of one source's lines this iPad last read from the Hub.
struct KeptHistory: Codable, Equatable {
    let who: String                 // who was signed in
    let key: String                 // the source: "polygon:<id>"
    let read: Date
    let lines: String               // the door's lines, as text
}

enum History {
    /// How many sources' copies are kept (the last ones opened).
    static let kept = 40

    static let readingWords = "Reading..."
    static let nothingWords = "No signal. The treatments on this source cannot be read now."

    /// "No signal. This is what this iPad last saw, 3 hours ago."
    static func staleWords(read: Date, now: Date) -> String {
        "No signal. This is what \(Phone.here) last saw, " + ago(read, now: now) + "."
    }

    /// The same words the field page says for how long ago.
    static func ago(_ then: Date, now: Date) -> String {
        let min = max(0, Int((now.timeIntervalSince(then) / 60).rounded()))
        if min < 2 { return "just now" }
        if min < 90 { return "\(min) minutes ago" }
        if min < 36 * 60 { return "\(Int((Double(min) / 60).rounded())) hours ago" }
        return "\(Int((Double(min) / 1440).rounded())) days ago"
    }

    /// The door's answer, { lines: [...] }: its lines as text. Nothing if it is not that.
    static func lines(_ data: Data) -> String? {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let list = top["lines"] as? [Any],
              let out = try? JSONSerialization.data(withJSONObject: list) else { return nil }
        return String(data: out, encoding: .utf8)
    }

    /// The kept copy of one source, as this person read it.
    static func find(_ all: [KeptHistory], who: String, key: String) -> KeptHistory? {
        all.first { $0.who == who && $0.key == key }
    }

    /// The kept list with this source's newest copy first, and no more than `kept` of them.
    static func keep(_ all: [KeptHistory], who: String, key: String, lines: String, now: Date) -> [KeptHistory] {
        let rest = all.filter { !($0.who == who && $0.key == key) }
        return Array(([KeptHistory(who: who, key: key, read: now, lines: lines)] + rest).prefix(kept))
    }
}

/// The copies of source cards this iPad last read, kept on it (one file for each Hub).
struct HistoryBook {
    let shelf: String

    private func file() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("History-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("history.json")
    }

    func load() -> [KeptHistory] {
        guard let at = file(), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([KeptHistory].self, from: data)) ?? []
    }

    func save(_ all: [KeptHistory]) -> Bool {
        guard let at = file(), let data = try? JSONEncoder().encode(all) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: base.appendingPathComponent("History-" + shelf, isDirectory: true))
    }
}
