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
    static let notSentWords = "No signal. Not sent. Tap again."
    static let sentWords = "Flag dropped. Everyone in the district sees it on their map."
    static let cardName = "Flag"
    static let cardNote = "A marker for the techs. Not a source, not a treatment."
    static let removeWords = "Remove this flag"
    static let removingWords = "Removing..."
    static let notRemovedWords = "No signal. Not removed. Tap again."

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

/// What dropping a flag came to.
enum FlagDrop: Equatable {
    case dropped
    case refused          // the Hub answered and would not take it
    case noSignal
}
