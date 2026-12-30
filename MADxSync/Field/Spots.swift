//
//  Spots.swift
//  MADxSync
//
//  LARVAE AND PUPAE MARKS.
//
//  He found larvae or pupae and has no DOT in his hand. He moves the map until the
//  pin stands on the spot and taps Larvae or Pupae. ANYWHERE on the map, on a source
//  or not. (The Hub's BUILD_RULES.md, "Larvae and pupae marks"; js/fieldPage.js,
//  "larvae and pupae marks". The same rules, the same words, the same doors.)
//
//    * It is what a DOT's dip is, and nothing more: no product, no amount, no count.
//      It is not a treatment and not a tap: it colours no source, no review is
//      handed it, and it names no source.
//    * It is kept on THIS iPad first, so it works with no signal, and is sent when
//      there is signal (field_mark). One id for one mark: sent twice is one line.
//    * With it goes where the IPAD was, when it knew. The pin can stand anywhere, so
//      the office sees how far he was. Not known: left empty, never guessed.
//    * He sees the marks made on this iPad, on the day he made them (a new day is a clean
//      map: Field/Day.swift; it was 7 days until Dec 26 2026). Nobody else's: the Hub's map
//      shows everyone's. So the app asks the Hub NOTHING about these, ever (rule 9).
//    * "Take back" takes one off the map; the Hub is told and hides it (field_mark_back).
//    * On the map it is a round letter held ABOVE the spot on a short stem: a mark
//      never sits on what it marks, or it would take every tap meant for the source.
//
//  In the code a mark of this kind is a "spot", to tell it from a source he marked
//  Treated or Observed (Taps.swift). On his screen it is "Larvae" or "Pupae".
//
//  Added Dec 24 2026 with App 15.
//

import Foundation

/// One larvae or pupae mark, as kept on this iPad. The same fields the field page keeps.
struct FieldSpot: Codable, Equatable, Identifiable {
    let id: String
    let who: String           // the login that made it
    let by: String            // his name
    let kind: String          // larvae or pupae
    let lat: Double           // where the pin stood
    let lon: Double
    let at: String            // when
    var plat: Double?         // where the iPad was, when it knew
    var plon: Double?
    var acc: Double?
    var sent = false          // the Hub holds it
    var back = false          // he took it back (and the Hub is still to be told)
    var refused = false       // the Hub will not take it
}

enum Spots {

    // ---- the words (the field page's) ----
    static let words: [String: String] = ["larvae": "Larvae", "pupae": "Pupae"]
    static let letters: [String: String] = ["larvae": "L", "pupae": "P"]
    static let colors: [String: String] = ["larvae": "#22d3ee", "pupae": "#fb923c"]
    static let buttonWords = "Larvae / pupae"
    static let howWords = "Move the map until the pin is on the spot."
    static let notKeptWords = "\(Phone.hereCap) would not keep it. Not marked."
    static let noteWords = "A mark, like a DOT\u{2019}s. Not a treatment: it colours no source."
    static let backWords = "Take back"

    static let sendMost = 200
    static let lateAfter: TimeInterval = 24 * 3600

    static func when(_ m: FieldSpot) -> Date? { Answers.ms(m.at).map { Date(timeIntervalSince1970: $0 / 1000) } }

    /// Does it still stand on the map? Not once taken back, and only on the iPad's own day it was made.
    static func stands(_ m: FieldSpot, now: Date, calendar: Calendar = .current) -> Bool {
        !m.back && Day.isToday(m.at, now: now, calendar: calendar)
    }

    static func mine(_ all: [FieldSpot], who: String) -> [FieldSpot] { who.isEmpty ? [] : all.filter { $0.who == who } }

    /// He tapped Larvae or Pupae with the pin at this place. Nothing comes back if it is not a mark that can be made:
    /// nobody signed in, no name, a word that is not one of the two, or a place that is not on the earth.
    static func make(id: String, who: String, name: String, kind: String, lat: Double, lon: Double, place: TapPlace?, now: Date) -> FieldSpot? {
        guard !who.isEmpty, !name.isEmpty, words[kind] != nil, lat.isFinite, lon.isFinite, abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        return FieldSpot(id: id.lowercased(), who: who, by: name, kind: kind, lat: lat, lon: lon, at: Taps.stamp(now),
                         plat: place?.lat, plon: place?.lon, acc: place?.acc)
    }

    /// He took one back. Never reached the Hub: it is forgotten. Reached it: marked here, and the Hub is told.
    static func takeBack(_ all: [FieldSpot], _ m: FieldSpot) -> [FieldSpot] {
        if !m.sent { return all.filter { $0.id != m.id } }
        return change(all, [m.id]) { $0.back = true }
    }

    /// A mark the Hub holds that has stood its day has done its job here: the iPad lets it go.
    /// (One not yet at the Hub is never let go: it is no longer drawn, and it is still sent.)
    static func tidy(_ all: [FieldSpot], who: String, now: Date, calendar: Calendar = .current) -> [FieldSpot] {
        all.filter { !($0.who == who && $0.sent && !$0.back && !stands($0, now: now, calendar: calendar)) }
    }

    // ---- sending ----

    static func toSend(_ mine: [FieldSpot]) -> [FieldSpot] { Array(mine.filter { !$0.sent && !$0.refused }.prefix(sendMost)) }
    static func toTakeBack(_ mine: [FieldSpot]) -> [FieldSpot] { Array(mine.filter { $0.sent && $0.back }.prefix(sendMost)) }

    /// One mark, as the Hub's door takes it (field_mark).
    static func wire(_ m: FieldSpot) -> [String: Any] {
        let none = NSNull()
        let out: [String: Any] = ["id": m.id, "kind": m.kind, "lat": m.lat, "lon": m.lon, "at": m.at, "by": m.by,
                                  "plat": m.plat.map { $0 as Any } ?? none, "plon": m.plon.map { $0 as Any } ?? none,
                                  "acc": m.acc.map { $0 as Any } ?? none]
        return out
    }

    static func held(_ all: [FieldSpot], _ ids: [String]) -> [FieldSpot] { change(all, Set(ids)) { $0.sent = true } }
    static func refused(_ all: [FieldSpot], _ ids: [String]) -> [FieldSpot] { change(all, Set(ids)) { $0.refused = true } }
    static func gone(_ all: [FieldSpot], _ ids: [String]) -> [FieldSpot] { let out = Set(ids); return all.filter { !out.contains($0.id) } }

    private static func change(_ all: [FieldSpot], _ ids: Set<String>, _ how: (inout FieldSpot) -> Void) -> [FieldSpot] {
        all.map { one in
            var changed = one
            if ids.contains(one.id) { how(&changed) }
            return changed
        }
    }

    // ---- what he is told ----

    static func left(_ mine: [FieldSpot], now: Date) -> (waiting: Int, refused: Int, late: Bool) {
        let going = mine.filter { !$0.refused && (!$0.sent || $0.back) }
        let late = going.contains { m in when(m).map { now.timeIntervalSince($0) > lateAfter } ?? false }
        return (going.count, mine.filter { $0.refused }.count, late)
    }

    /// "1 larvae or pupae mark waiting to send." Empty when there is nothing to say.
    static func leftWords(_ left: (waiting: Int, refused: Int, late: Bool)) -> String {
        func n(_ count: Int) -> String { count == 1 ? "1 larvae or pupae mark" : "\(count) larvae or pupae marks" }
        var parts: [String] = []
        if left.waiting > 0 { parts.append(n(left.waiting) + " waiting to send" + (left.late ? ", for more than a day. Get signal." : ".")) }
        if left.refused > 0 { parts.append("The Hub would not take " + n(left.refused) + ". Tell the office.") }
        return parts.joined(separator: " ")
    }

    /// The card's second line: "You marked it today 9:42 AM · in the Hub".
    static func cardWords(_ m: FieldSpot, now: Date, calendar: Calendar = .current) -> String {
        var time = ""
        if let made = when(m) {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US")
            f.calendar = calendar
            f.timeZone = calendar.timeZone
            f.dateFormat = calendar.isDate(made, inSameDayAs: now) ? "'today' h:mm a" : "MMM d h:mm a"
            time = f.string(from: made)
        }
        let state = m.refused ? "the Hub would not take it. Tell the office." : m.sent ? "in the Hub" : "waiting to send"
        return "You marked it " + time + " \u{00B7} " + state
    }
}

/// The larvae and pupae marks, kept on this iPad (one file for each Hub).
struct SpotBook {
    let shelf: String

    private func file() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("Spots-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("spots.json")
    }

    func load() -> [FieldSpot] {
        guard let at = file(), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([FieldSpot].self, from: data)) ?? []
    }

    func save(_ spots: [FieldSpot]) -> Bool {
        guard let at = file(), let data = try? JSONEncoder().encode(spots) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: base.appendingPathComponent("Spots-" + shelf, isDirectory: true))
    }
}
