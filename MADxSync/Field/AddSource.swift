//
//  AddSource.swift
//  MADxSync
//
//  ADD A SOURCE.
//
//  He stands at a place that is not on the map, says what kind it is, and sends it to
//  the office. It becomes an ORDINARY pending source (the same list and the same
//  buttons in the office as a DOT-built one) and is NOT a source until the office adds
//  it. (The Hub's BUILD_RULES.md, the field map build, part E; js/fieldPage.js,
//  "add a source". The same kinds, the same corners, the same words, the same doors:
//  field_add_source and field_pending.)
//
//    * A point (the first two kinds) is one pin. A ditch or a field is built corner by
//      corner: he moves the map so the pin stands on a corner, taps Add corner, moves on.
//    * IT IS KEPT ON THIS IPAD FIRST, so it works with no signal, and is sent by itself
//      when signal returns (his words, Dec 24 2026: it pushes when it has signal). He is
//      never told to tap again. One id for one source: sent twice is one line in the office.
//    * Until the office adds it, it is drawn grey: a "+" on a stem, and a shape's outline.
//      His own, still on this iPad, are dashed.
//    * What is waiting for the office is asked for when the map opens, when he comes back
//      to the app and after one is sent. Never on the clock (build rule 9).
//
//  Added Dec 24 2026 with App 18.
//

import Foundation

/// One source he built, kept on this iPad until the Hub has it.
struct NewSource: Codable, Equatable, Identifiable {
    let id: String
    let who: String           // the login that built it
    let by: String            // his name
    let kind: String          // what the office's list calls it: pointsite, stormdrain, polyline, polygon
    var lat: Double?          // a point: where
    var lon: Double?
    var points: [[Double]] = []     // a shape: its corners in his order, each lat then lon
    var name = ""
    var note = ""
    let at: String
    var refused = false       // the Hub will not take it
}

/// One source waiting for the office, as the Hub hands it over (field_pending).
struct HubPending: Equatable, Identifiable {
    let id: String
    let kind: String
    let name: String
    var lat: Double?
    var lon: Double?
    var points: [[Double]] = []
}

/// One kind of source a tech can add: what the office's list calls it, and the Hub's short word for that kind.
struct AddKind: Equatable, Identifiable {
    let kind: String
    let word: String
    var id: String { kind }
}

/// What sending a new source came to.
enum AddOutcome: Equatable {
    case sent             // the office has it
    case kept             // no signal: kept on this iPad, and sent by itself
    case refused          // the Hub answered and would not take it
    case notKept          // this iPad could not keep it
}

enum Adds {

    // ---- the kinds (the field page's ADD_KINDS): what the office's list calls it, and the district's word for it ----
    static let kinds = [AddKind(kind: "pointsite", word: "ps"), AddKind(kind: "stormdrain", word: "sd"),
                        AddKind(kind: "polyline", word: "polyline"), AddKind(kind: "polygon", word: "polygon")]
    /// The fewest corners a shape needs. A point needs none.
    static func need(_ kind: String?) -> Int { kind == "polyline" ? 2 : kind == "polygon" ? 3 : 0 }
    static func isShape(_ kind: String?) -> Bool { need(kind) > 0 }
    static let most = 200                                // corners in one shape (the Hub takes no more)
    static let nameMost = 80
    static let noteMost = 300

    // ---- the words (the field page's) ----
    static let buttonWords = "Add a source"
    static let cornerWords = "Add corner"
    static let undoWords = "Undo last corner"
    static let nextWords = "Next: name it"
    static let nameHint = "Name (the office can name it)"
    static let noteHint = "Anything the office should know"
    static let sendWords = "Send to the office"
    static let sendingWords = "Sending..."
    static let backWords = "Back: move it"
    static let sentWords = "Sent to the office. It shows grey on your map until they add it."
    static let keptWords = "No signal. It is kept on \(Phone.here). It goes to the office by itself when signal returns."
    static let refusedWords = "The Hub would not take it. Tell the office."
    static let notKeptWords = "\(Phone.hereCap) would not keep it. Not sent."
    static let noNameWords = "No name yet"
    static let officeWords = "Waiting for the office. Not a source yet."
    static let signalWords = "Waiting for signal. The office does not have it yet."
    static let removeWords = "Remove it"

    /// How a waiting source is drawn: this letter, in this grey, on a stem (and a shape's outline in the same grey).
    static let letter = "+"
    static let color = "#55607a"
    static let draftColor = "#14181f"
    /// The map is told which of its letters are waiting sources by this in front of their id.
    static let mapPrefix = "new:"

    /// The line over the map while he is placing it.
    static func howWords(_ kind: String?) -> String {
        guard kind != nil else { return "What is it? Then move the map until the pin stands on it." }
        return isShape(kind) ? "Put the pin on a corner, tap Add corner. Go round in order." : "Move the map until the pin stands on it."
    }

    /// "1 corner. It needs 2 or more."
    static func countWords(_ kind: String?, corners: Int) -> String {
        (corners == 1 ? "1 corner" : "\(corners) corners") + (corners < need(kind) ? ". It needs \(need(kind)) or more." : ".")
    }

    /// "New ditch": the district's own word for one of that kind, in small letters.
    static func titleWords(_ word: String) -> String { "New " + word.lowercased() }

    /// Is there enough on the map to go on to its name? A kind, and for a shape its corners.
    static func placed(_ kind: String?, corners: Int) -> Bool { kind != nil && corners >= need(kind) }

    static func onEarth(_ lat: Double, _ lon: Double) -> Bool {
        lat.isFinite && lon.isFinite && abs(lat) <= 90 && abs(lon) <= 180 && !(lat == 0 && lon == 0)
    }

    // ---- kept on this iPad ----

    static func mine(_ all: [NewSource], who: String) -> [NewSource] { who.isEmpty ? [] : all.filter { $0.who == who } }

    /// The source he built. Nothing comes back if it cannot be one: nobody signed in, no name of his, a word that is
    /// not a kind, a place not on the earth, or a shape with too few corners or too many.
    static func make(id: String, who: String, by: String, kind: String, at: [Double]?, corners: [[Double]], name: String, note: String, now: Date) -> NewSource? {
        guard !who.isEmpty, !by.isEmpty, kinds.contains(where: { $0.kind == kind }) else { return nil }
        var made = NewSource(id: id.lowercased(), who: who, by: by, kind: kind, at: Taps.stamp(now))
        made.name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(nameMost))
        made.note = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(noteMost))
        if isShape(kind) {
            guard corners.count >= need(kind), corners.count <= most, corners.allSatisfy({ $0.count == 2 && onEarth($0[0], $0[1]) }) else { return nil }
            made.points = corners
        } else {
            guard let at = at, at.count == 2, onEarth(at[0], at[1]) else { return nil }
            made.lat = at[0]
            made.lon = at[1]
        }
        return made
    }

    /// The book with this source in it, once (sent again after the Hub refused it: the new one stands).
    static func keep(_ all: [NewSource], _ made: NewSource) -> [NewSource] { all.filter { $0.id != made.id } + [made] }
    static func gone(_ all: [NewSource], _ id: String) -> [NewSource] { all.filter { $0.id != id } }
    static func refused(_ all: [NewSource], _ id: String) -> [NewSource] {
        all.map { one in
            var changed = one
            if one.id == id { changed.refused = true }
            return changed
        }
    }
    static func toSend(_ mine: [NewSource]) -> [NewSource] { mine.filter { !$0.refused } }

    /// One source, as the Hub's door takes it (field_add_source).
    static func wire(_ s: NewSource) -> [String: Any] {
        var out: [String: Any] = ["id": s.id, "kind": s.kind, "name": s.name, "note": s.note, "by": s.by]
        if isShape(s.kind) { out["points"] = s.points } else { out["lat"] = s.lat ?? 0; out["lon"] = s.lon ?? 0 }
        return out
    }

    static func asHub(_ s: NewSource) -> HubPending {
        HubPending(id: s.id, kind: s.kind, name: s.name, lat: s.lat, lon: s.lon, points: s.points)
    }

    // ---- what the Hub hands over ----

    /// What field_pending answered: the sources waiting for the office. Nothing at all if it is not an answer.
    /// One with no place that can be drawn is left off.
    static func pending(_ data: Data) -> [HubPending]? {
        guard let rows = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else { return nil }
        return rows.compactMap { raw -> HubPending? in
            guard let one = raw as? [String: Any], let id = one["id"] as? String, let kind = one["kind"] as? String else { return nil }
            let name = (one["name"] as? String) ?? ""
            if let corners = one["points"] as? [Any] {
                let points: [[Double]] = corners.compactMap { c -> [Double]? in
                    guard let pair = c as? [Any], pair.count == 2, let lat = (pair[0] as? NSNumber)?.doubleValue, let lon = (pair[1] as? NSNumber)?.doubleValue,
                          lat.isFinite, lon.isFinite else { return nil }
                    return [lat, lon]
                }
                return points.count >= 2 ? HubPending(id: id.lowercased(), kind: kind, name: name, points: points) : nil
            }
            guard let lat = (one["lat"] as? NSNumber)?.doubleValue, let lon = (one["lon"] as? NSNumber)?.doubleValue, lat.isFinite, lon.isFinite else { return nil }
            return HubPending(id: id.lowercased(), kind: kind, name: name, lat: lat, lon: lon)
        }
    }

    /// The Hub's list as he sees it: one of his own still on this iPad is drawn once (as his), not twice.
    static func shown(_ hub: [HubPending], _ mine: [NewSource]) -> [HubPending] {
        let own = Set(mine.map { $0.id })
        return hub.filter { !own.contains($0.id) }
    }

    /// Where its "+" stands: the point, or a shape's first corner.
    static func foot(_ p: HubPending) -> (lat: Double, lon: Double)? {
        if let first = p.points.first, first.count == 2 { return (first[0], first[1]) }
        if let lat = p.lat, let lon = p.lon { return (lat, lon) }
        return nil
    }

    /// The district's word for one of this kind, out of the words the map rules gave.
    static func word(_ kind: String, _ words: [String: String]) -> String { words[kind] ?? "" }

    /// "1 new source waiting to send." Empty when there is nothing to say.
    static func leftWords(_ mine: [NewSource]) -> String {
        let going = toSend(mine).count, no = mine.count - going
        var parts: [String] = []
        if going > 0 { parts.append((going == 1 ? "1 new source" : "\(going) new sources") + " waiting to send.") }
        if no > 0 { parts.append("The Hub would not take " + (no == 1 ? "1 new source" : "\(no) new sources") + ". Tell the office.") }
        return parts.joined(separator: " ")
    }
}

/// The sources he built that the Hub does not have yet, kept on this iPad (one file for each Hub).
struct AddBook {
    let shelf: String

    private func dir() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("NewSources-" + shelf, isDirectory: true)
    }

    func load() -> [NewSource] {
        guard let at = dir()?.appendingPathComponent("sources.json"), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([NewSource].self, from: data)) ?? []
    }

    func save(_ sources: [NewSource]) -> Bool {
        guard let dir = dir(), let data = try? JSONEncoder().encode(sources) else { return false }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return (try? data.write(to: dir.appendingPathComponent("sources.json"), options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        if let dir = dir() { try? FileManager.default.removeItem(at: dir) }
    }
}
