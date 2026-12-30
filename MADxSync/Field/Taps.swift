//
//  Taps.swift
//  MADxSync
//
//  MARKING A SOURCE: "Treated" or "Observed".
//
//  What the field page calls a tap (the Hub's BUILD_RULES.md, "The field map build").
//  He picks a source on the map and says Treated or Observed. No product and no
//  amount: the hardware says what and how much, a mark only says WHICH source.
//
//  The rules, kept from the field page (js/fieldPage.js, part 6), so the two agree:
//    * A mark is kept on this iPad the moment he makes it, and is sent until the
//      Hub says it holds it. A mark sent twice is one line at the Hub (one id).
//    * It carries his name, his units (or none: "No unit today"), the time, and
//      where the iPad was.
//    * It can be taken back. One the Hub never got is just forgotten; one the Hub
//      holds is marked taken back there (nothing is deleted at the Hub).
//    * A marked source is drawn in ONE colour of its own: dashed (a hollow dot)
//      while the mark is still on this iPad, solid once the Hub has it. Only on
//      the day it was made: after that it has done its job on this map.
//    * The iPad shows only its own marks, by the login that made them.
//    * A mark alone never turns a source green.
//
//  A mark that no unit's work answered is finished in "Finish my taps"
//  (Finish.swift, App 13). On his screen a mark is called a tap, as on the field page.
//
//  IN THE APP, A SPRAY IS STILL ANSWERED FROM THE COUNT. On the Hub's own review a
//  mark answers a spray that touched the marked source, with no question. The app
//  asks about that spray like any other (reviewBridge.js.txt, hubPlan): asking
//  once more is safe, and dropping an answer is not.
//
//  Everything that decides something is a plain function with no screen, so the
//  tests can hold it. FieldStore keeps the list and talks to the Hub.
//
//  Added Dec 24 2026 with App 12.
//

import Foundation

/// One mark, as kept on this iPad. The same fields the field page keeps.
struct FieldTap: Codable, Equatable, Identifiable {
    let id: String            // made here, once: the Hub holds one line for one id
    let who: String           // the login that made it
    let by: String            // his name
    let kind: String          // polygon, polyline, ps or sd
    let source: String        // the source's own id at the Hub
    let tap: String           // treated or observed
    let units: [String]       // his units' serials. Empty: no unit today
    let at: String            // when, as text the Hub reads
    var lat: Double?
    var lon: Double?
    var acc: Double?
    var sent = false          // the Hub holds it
    var back = false          // he took it back (and the Hub is still to be told)
    var refused = false       // the Hub will not take it
}

/// Where the iPad was, as the map last knew it.
struct TapPlace: Equatable {
    let lat: Double
    let lon: Double
    let acc: Double?
}

/// How a marked source is drawn. A "colour" the map's drawing reads: the tapped colour, with a mark on the end
/// while the Hub does not hold the mark yet.
enum TapLook {
    // (Read by the map's drawing, which does not run on the main thread: nothing here touches anything shared.)
    nonisolated static func color(_ hex: String, sent: Bool) -> String { sent ? hex : hex + "~" }
    /// Is this colour a marked source still waiting to go?
    nonisolated static func waits(_ color: String) -> Bool { color.hasSuffix("~") }
    /// The colour itself, with any mark taken off.
    nonisolated static func hex(_ color: String) -> String { waits(color) ? String(color.dropLast()) : color }
    /// Is this the colour of a marked source (waiting or not)?
    nonisolated static func marked(_ color: String, tapped: String) -> Bool { !tapped.isEmpty && hex(color).lowercased() == tapped.lowercased() }
}

enum Taps {

    // ---- the words (the field page's) ----
    static let words: [String: String] = ["treated": "Treated", "observed": "Observed"]
    static let markWords = "Mark it"
    static let backWords = "Take back"
    static let noteWords = "Marks the source only: no product, no amount. Sprays your unit recorded are still answered from the count below."
    static let notKeptWords = "\(Phone.hereCap) would not keep the tap. Free some space and try again."

    static let sendMost = 200                            // marks in one send (the Hub takes no more at a time)
    static let lateAfter: TimeInterval = 24 * 3600       // still on the iPad after this long: said in red

    /// Two ids are one source whatever the letter case (FieldMap.key).
    static func key(_ id: String) -> String { id.lowercased() }

    /// "Now", as text the Hub reads.
    static func stamp(_ when: Date) -> String { clock.string(from: when) }
    private static let clock: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    static func when(_ t: FieldTap) -> Date? { Answers.ms(t.at).map { Date(timeIntervalSince1970: $0 / 1000) } }

    /// Was it made today, by the iPad's own calendar?
    static func sameDay(_ t: FieldTap, now: Date, calendar: Calendar = .current) -> Bool {
        guard let made = when(t) else { return false }
        return calendar.isDate(made, inSameDayAs: now)
    }

    /// Does this mark still stand on the map? Not once taken back; and one the Hub holds, only on its own day.
    static func stands(_ t: FieldTap, now: Date, calendar: Calendar = .current) -> Bool {
        !t.back && (!t.sent || sameDay(t, now: now, calendar: calendar))
    }

    /// The marks of one login.
    static func mine(_ all: [FieldTap], who: String) -> [FieldTap] { who.isEmpty ? [] : all.filter { $0.who == who } }

    /// The mark that stands on one source, or nothing.
    static func live(_ mine: [FieldTap], kind: String, source: String, now: Date, calendar: Calendar = .current) -> FieldTap? {
        mine.first { $0.kind == kind && key($0.source) == key(source) && stands($0, now: now, calendar: calendar) }
    }

    /// He said Treated or Observed. Nothing comes back if it is not a mark that can be made: no login, no name,
    /// never said which units are his, a word that is not one of the two, or a mark already standing on that source.
    static func make(id: String, who: String, name: String, units: [String]?, kind: String, source: String, what: String,
                     place: TapPlace?, mine: [FieldTap], now: Date, calendar: Calendar = .current) -> FieldTap? {
        guard !who.isEmpty, !name.isEmpty, let units = units, words[what] != nil, !source.isEmpty else { return nil }
        if live(mine, kind: kind, source: source, now: now, calendar: calendar) != nil { return nil }
        return FieldTap(id: id.lowercased(), who: who, by: name, kind: kind, source: source, tap: what, units: units, at: stamp(now),
                        lat: place?.lat, lon: place?.lon, acc: place?.acc)
    }

    /// He took a mark back. Never reached the Hub: there is nothing to take back there, so it is forgotten.
    /// Reached it: marked here, and the Hub is told.
    static func takeBack(_ all: [FieldTap], _ t: FieldTap) -> [FieldTap] {
        if !t.sent { return all.filter { $0.id != t.id } }
        return change(all, [t.id]) { $0.back = true }
    }

    /// A mark the Hub holds, from a day gone by, has done its job here: the iPad lets it go.
    static func tidy(_ all: [FieldTap], who: String, now: Date, calendar: Calendar = .current) -> [FieldTap] {
        all.filter { !($0.who == who && $0.sent && !$0.back && !sameDay($0, now: now, calendar: calendar)) }
    }

    // ---- sending ----

    /// What goes to the Hub next: marks it does not hold yet, and marks he took back that it still holds.
    static func toSend(_ mine: [FieldTap]) -> [FieldTap] { Array(mine.filter { !$0.sent && !$0.refused }.prefix(sendMost)) }
    static func toTakeBack(_ mine: [FieldTap]) -> [FieldTap] { Array(mine.filter { $0.sent && $0.back }.prefix(sendMost)) }

    /// One mark, as the Hub's door takes it (field_tap).
    static func wire(_ t: FieldTap) -> [String: Any] {
        let none = NSNull()
        let out: [String: Any] = ["id": t.id, "kind": t.kind, "source": t.source, "tap": t.tap, "units": t.units, "at": t.at,
                                  "lat": t.lat.map { $0 as Any } ?? none, "lon": t.lon.map { $0 as Any } ?? none,
                                  "acc": t.acc.map { $0 as Any } ?? none, "by": t.by.isEmpty ? (none as Any) : (t.by as Any)]
        return out
    }

    /// The ids in a door's answer (field_tap and field_tap_back both answer with the list of ids). Nothing if it is not one.
    static func ids(_ data: Data) -> [String] {
        ((try? JSONSerialization.jsonObject(with: data)) as? [Any] ?? []).compactMap { ($0 as? String)?.lowercased() }
    }

    /// The Hub says it holds these.
    static func held(_ all: [FieldTap], _ ids: [String]) -> [FieldTap] { change(all, Set(ids)) { $0.sent = true } }
    /// The Hub will not take these.
    static func refused(_ all: [FieldTap], _ ids: [String]) -> [FieldTap] { change(all, Set(ids)) { $0.refused = true } }
    /// The Hub has marked these taken back: the iPad lets them go.
    static func gone(_ all: [FieldTap], _ ids: [String]) -> [FieldTap] { let out = Set(ids); return all.filter { !out.contains($0.id) } }

    private static func change(_ all: [FieldTap], _ ids: Set<String>, _ how: (inout FieldTap) -> Void) -> [FieldTap] {
        all.map { one in
            var changed = one
            if ids.contains(one.id) { how(&changed) }
            return changed
        }
    }

    // ---- what he is told ----

    /// What is still to go to the Hub, and what the Hub would not take.
    static func left(_ mine: [FieldTap], now: Date) -> (waiting: Int, refused: Int, late: Bool) {
        let going = mine.filter { !$0.refused && (!$0.sent || $0.back) }
        let late = going.contains { t in when(t).map { now.timeIntervalSince($0) > lateAfter } ?? false }
        return (going.count, mine.filter { $0.refused }.count, late)
    }

    /// "2 taps waiting to send." Empty when there is nothing to say. (The field page's line, word for word.)
    static func leftWords(_ left: (waiting: Int, refused: Int, late: Bool)) -> String {
        func n(_ count: Int) -> String { count == 1 ? "1 tap" : "\(count) taps" }
        var parts: [String] = []
        if left.waiting > 0 { parts.append(n(left.waiting) + " waiting to send" + (left.late ? ", for more than a day. Get signal." : ".")) }
        if left.refused > 0 { parts.append("The Hub would not take " + n(left.refused) + ". Tell the office.") }
        return parts.joined(separator: " ")
    }

    /// The card's line for a marked source: "Treated, 9:42 AM · the Hub has it".
    static func line(_ t: FieldTap, now: Date, calendar: Calendar = .current) -> String {
        let time = when(t).map { FieldStore.timeText($0, now: now, calendar: calendar) } ?? ""
        let state = t.refused ? "the Hub would not take it" : t.sent ? "the Hub has it" : "waiting to send"
        return (words[t.tap] ?? t.tap) + ", " + time + " \u{00B7} " + state
    }

    /// Who is marking: "Sam Field · HEN made up", or "... · no unit today".
    static func whoWords(name: String, unitNames: [String]) -> String {
        name + " \u{00B7} " + (unitNames.isEmpty ? FieldStore.noUnit.lowercased() : unitNames.joined(separator: " \u{00B7} "))
    }

    // ---- the map ----

    /// The picture with every marked source in the marked colour, over whatever colour the Hub's rules gave it.
    static func dress(_ picture: MapPicture, _ mine: [FieldTap], now: Date, calendar: Calendar = .current) -> MapPicture {
        var marked: [String: Bool] = [:]                 // "kind/id" → does the Hub hold it
        for t in mine where stands(t, now: now, calendar: calendar) { marked[t.kind + "/" + key(t.source)] = t.sent }
        if marked.isEmpty { return picture }
        var out = picture
        for i in out.sources.indices {
            if let sent = marked[out.sources[i].kind + "/" + key(out.sources[i].id)] {
                out.sources[i].color = TapLook.color(picture.tappedColor, sent: sent)
            }
        }
        return out
    }
}

/// The marks, kept on this iPad (one file for each Hub: a practice mark never reaches a real district).
struct TapBook {
    let shelf: String

    private func file() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("Taps-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("taps.json")
    }

    func load() -> [FieldTap] {
        guard let at = file(), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([FieldTap].self, from: data)) ?? []
    }

    func save(_ taps: [FieldTap]) -> Bool {
        guard let at = file(), let data = try? JSONEncoder().encode(taps) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: base.appendingPathComponent("Taps-" + shelf, isDirectory: true))
    }
}
