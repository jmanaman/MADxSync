//
//  Flags.swift
//  MADxSync
//
//  FLAGS: "come and look at this spot".
//
//  A tech finds something another tech should come and look at. He drops a FLAG
//  where it is, with a few words. Everyone in the district sees it on their map,
//  and the office on the Hub's. Whoever has dealt with it removes it. (The Hub's
//  BUILD_RULES.md, "Flags"; js/fieldPage.js, "flags". The same rules, words, doors.)
//
//    * A marker for people and nothing else. Not a source, not a treatment, not a
//      tap: it colours nothing, no review is handed it, no report reads it.
//    * ANYONE of the district removes it. Removed is hidden; the Hub keeps the line.
//    * It clears itself after 7 days (the Hub says how many), with nothing asked.
//    * IT NEEDS SIGNAL, to drop and to remove. Nothing of a flag is kept on the iPad.
//      One id for one flag, so a send tried again makes one flag, not two.
//    * The whole list is asked for when the map opens, when he comes back to the app
//      and after he drops or removes one. By the clock the app asks only "any flag
//      dropped or removed since <stamp>?" and is handed NOTHING when there was none
//      (field_flags_live; build rule 9).
//
//  Added Dec 24 2026 with App 17.
//

import Foundation

/// One flag standing, as the Hub hands it over.
struct HubFlag: Equatable, Identifiable {
    let id: String
    let lat: Double
    let lon: Double
    let note: String
    let by: String
    let at: String
}

enum Flags {

    // ---- the words (the field page's) ----
    static let buttonWords = "Drop a flag"
    static let whereWords = "Move the map until the pin stands on it."
    static let nextWords = "Next: say what it is"
    static let titleWords = "New flag"
    static let noteHint = "What is it? A few words"
    static let everyoneWords = "Everyone in the district sees it on their map until someone removes it."
    static let dropWords = "Drop the flag"
    static let sendingWords = "Sending..."
    static let backWords = "Back: move it"
    static let refusedWords = "The Hub would not take it. Tell the office."
    static let keptWords = "No signal. The flag is kept on \(Phone.here). It drops by itself when signal returns."
    static let notKeptWords = "\(Phone.hereCap) would not keep it. Not dropped."
    static let waitingWords = "Waiting for signal. Nobody else sees it yet."
    static let sentWords = "Flag dropped. Everyone in the district sees it on their map."
    static let cardName = "Flag"
    static let cardNote = "A marker for the techs. Not a source, not a treatment."
    static let removeWords = "Remove this flag"

    static let noteMost = 140                            // letters in a flag's words (the Hub keeps no more)
    static let defaultDays = 7.0
    /// How a flag is drawn on the map: this letter, in this colour, on a stem.
    static let letter = "\u{2691}"
    static let color = "#ef4444"
    /// The map is told which of its letters are flags by this in front of their id.
    static let mapPrefix = "flag:"

    /// What field_flags_live answered: the list, its stamp and the Hub's number of days; or `unchanged` (it sent
    /// nothing: no flag was dropped or removed since); or nothing at all if what came is not an answer.
    enum Answer: Equatable {
        case fresh(flags: [HubFlag], stamp: String, days: Double)
        case unchanged
    }
    static func answer(_ data: Data) -> Answer? {
        guard let top = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return nil }
        if top is NSNull { return .unchanged }
        guard let all = top as? [String: Any], let rows = all["flags"] as? [Any] else { return nil }
        let flags: [HubFlag] = rows.compactMap { raw in
            guard let one = raw as? [String: Any], let id = one["id"] as? String,
                  let lat = (one["lat"] as? NSNumber)?.doubleValue, let lon = (one["lon"] as? NSNumber)?.doubleValue, lat.isFinite, lon.isFinite else { return nil }
            return HubFlag(id: id.lowercased(), lat: lat, lon: lon, note: (one["note"] as? String) ?? "", by: (one["by"] as? String) ?? "", at: (one["at"] as? String) ?? "")
        }
        let days = (all["days"] as? NSNumber)?.doubleValue ?? 0
        return .fresh(flags: flags, stamp: (all["stamp"] as? String) ?? "", days: days > 0 ? days : defaultDays)
    }

    /// The flags still standing: one that has stood its days is dropped here too, with nothing asked.
    static func standing(_ flags: [HubFlag], days: Double, now: Date) -> [HubFlag] {
        let oldest = now.timeIntervalSince1970 * 1000 - days * 24 * 3600 * 1000
        return flags.filter { (Answers.ms($0.at) ?? 0) >= oldest }
    }

    /// One flag, as the Hub's door takes it (field_flag_add).
    static func wire(id: String, lat: Double, lon: Double, note: String, by: String) -> [String: Any] {
        ["id": id.lowercased(), "lat": lat, "lon": lon, "note": String(note.prefix(noteMost)), "by": by]
    }

    /// The flag he just dropped, drawn at once from what he sent. The Hub's own list follows.
    static func dropped(_ flags: [HubFlag], id: String, lat: Double, lon: Double, note: String, by: String, now: Date) -> [HubFlag] {
        let made = HubFlag(id: id.lowercased(), lat: lat, lon: lon, note: note.trimmingCharacters(in: .whitespacesAndNewlines), by: by, at: Taps.stamp(now))
        return [made] + flags.filter { $0.id != made.id }
    }

    /// The card's line: "Dropped by Sam Field · today 9:42 AM".
    static func whoWords(_ flag: HubFlag, now: Date, calendar: Calendar = .current) -> String {
        var time = ""
        if let at = Answers.ms(flag.at) {
            let when = Date(timeIntervalSince1970: at / 1000)
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US")
            f.calendar = calendar
            f.timeZone = calendar.timeZone
            f.dateFormat = calendar.isDate(when, inSameDayAs: now) ? "'today' h:mm a" : "MMM d h:mm a"
            time = f.string(from: when)
        }
        return "Dropped by " + flag.by + " \u{00B7} " + time
    }
}

// MARK: - Kept on this iPad until there is signal
//
//  THE APP NEVER SAYS "TAP AGAIN" (his words, Dec 24 2026: "a dog chasing its tail").
//  A flag dropped with no signal is KEPT here, drawn dashed, and sent by itself when
//  signal returns. Removing one with no signal is kept the same way: it comes off this
//  map at once and the Hub is told later. One id for one flag: sent twice is one flag.
//  (The field page needs signal for both. The app does not.)

/// One thing about a flag still to tell the Hub: a flag to drop, or (`remove`) a flag to remove.
struct KeptFlag: Codable, Equatable, Identifiable {
    let id: String
    let who: String           // the login that did it
    let by: String            // his name
    var lat = 0.0
    var lon = 0.0
    var note = ""
    let at: String
    var remove = false        // not a flag to drop: a flag of the Hub's to remove
    var refused = false       // the Hub will not take it
}

extension Flags {

    static func mine(_ all: [KeptFlag], who: String) -> [KeptFlag] { who.isEmpty ? [] : all.filter { $0.who == who } }

    /// He dropped a flag. Nothing comes back if it cannot be one: nobody signed in, no name, or a place not on the earth.
    static func make(id: String, who: String, name: String, lat: Double, lon: Double, note: String, now: Date) -> KeptFlag? {
        guard !who.isEmpty, !name.isEmpty, lat.isFinite, lon.isFinite, abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        let words = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(noteMost))
        return KeptFlag(id: id.lowercased(), who: who, by: name, lat: lat, lon: lon, note: words, at: Taps.stamp(now))
    }

    /// The book with this flag in it, once (dropped again after the Hub refused it: the new one stands).
    static func keep(_ all: [KeptFlag], _ made: KeptFlag) -> [KeptFlag] { all.filter { $0.id != made.id } + [made] }

    /// He removed a flag. One still waiting here was never at the Hub: it is forgotten. One of the Hub's: kept, to tell the Hub.
    static func removed(_ all: [KeptFlag], id: String, who: String, name: String, now: Date) -> [KeptFlag] {
        let key = id.lowercased()
        if all.contains(where: { $0.id == key && !$0.remove }) { return all.filter { $0.id != key } }
        if all.contains(where: { $0.id == key }) || who.isEmpty { return all }
        return all + [KeptFlag(id: key, who: who, by: name, at: Taps.stamp(now), remove: true)]
    }

    static func gone(_ all: [KeptFlag], _ id: String) -> [KeptFlag] { all.filter { $0.id != id } }
    static func refused(_ all: [KeptFlag], _ id: String) -> [KeptFlag] {
        all.map { one in
            var changed = one
            if one.id == id { changed.refused = true }
            return changed
        }
    }

    static func toDrop(_ mine: [KeptFlag]) -> [KeptFlag] { mine.filter { !$0.remove && !$0.refused } }
    static func toRemove(_ mine: [KeptFlag]) -> [KeptFlag] { mine.filter { $0.remove } }
    /// His flags still on this iPad, as the map and the card take them.
    static func waiting(_ mine: [KeptFlag]) -> [KeptFlag] { mine.filter { !$0.remove } }
    static func asHub(_ k: KeptFlag) -> HubFlag { HubFlag(id: k.id, lat: k.lat, lon: k.lon, note: k.note, by: k.by, at: k.at) }

    /// The Hub's flags as he sees them: one he removed is off this map at once, and one of his own still listed
    /// as waiting is drawn once (as waiting), not twice.
    static func shown(_ hub: [HubFlag], _ mine: [KeptFlag]) -> [HubFlag] {
        let hidden = Set(mine.map { $0.id })
        return hub.filter { !hidden.contains($0.id) }
    }

    /// "1 flag waiting to send." Empty when there is nothing to say.
    static func leftWords(_ mine: [KeptFlag]) -> String {
        let drops = toDrop(mine).count, removes = toRemove(mine).count, no = mine.filter { !$0.remove && $0.refused }.count
        var parts: [String] = []
        if drops > 0 { parts.append((drops == 1 ? "1 flag" : "\(drops) flags") + " waiting to send.") }
        if removes > 0 { parts.append((removes == 1 ? "1 removed flag" : "\(removes) removed flags") + " waiting to send.") }
        if no > 0 { parts.append("The Hub would not take " + (no == 1 ? "1 flag" : "\(no) flags") + ". Tell the office.") }
        return parts.joined(separator: " ")
    }
}

/// The flags still to tell the Hub about, kept on this iPad (one file for each Hub).
struct FlagBook {
    let shelf: String

    private func dir() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("Flags-" + shelf, isDirectory: true)
    }

    func load() -> [KeptFlag] {
        guard let at = dir()?.appendingPathComponent("flags.json"), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([KeptFlag].self, from: data)) ?? []
    }

    func save(_ flags: [KeptFlag]) -> Bool {
        guard let dir = dir(), let data = try? JSONEncoder().encode(flags) else { return false }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return (try? data.write(to: dir.appendingPathComponent("flags.json"), options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        if let dir = dir() { try? FileManager.default.removeItem(at: dir) }
    }
}

/// What dropping a flag came to.
enum FlagDrop: Equatable {
    case dropped          // the Hub has it
    case kept             // no signal: kept on this iPad, and sent by itself
    case refused          // the Hub answered and would not take it
    case notKept          // this iPad could not keep it
}
