//
//  Chat.swift
//  MADxSync
//
//  CHAT ON A SOURCE.
//
//  Lines the techs and the office write to one another about a source: "gate code
//  changed". On the source's card, newest on top. (The Hub's BUILD_RULES.md, "Chat on
//  a source"; js/fieldPage.js, "chat on a source". The same rules, words and doors.)
//
//    * Words for people and nothing else. Not a tap, not a treatment: it colours
//      nothing, no review is handed it, no report reads it, it is never in the feed.
//    * WRITING works with no signal: a line is kept on THIS iPad first ("waiting to
//      send") and sent when there is signal (source_chat_say). Once the Hub holds it
//      the iPad lets it go: the Hub's copy is the one shown.
//    * READING needs signal. The app knows WHICH sources have chat and how many
//      lines; the words are asked for only when he opens a source that has some
//      (source_chat_lines), and not again until something in the district's chat
//      changes.
//    * By the clock the app asks only "anything said or cleared since <stamp>?" and
//      is handed NOTHING when there was not (source_chat_counts; build rule 9). So
//      chat is not live: a new line is seen at the next look, or when the source is
//      next opened.
//    * ANYONE clears any line. It asks once. Clearing needs signal. Cleared is
//      hidden for everyone; the Hub keeps the line.
//    * THE BUBBLE MEANS "NEW": a number by a source on the map, counting the lines
//      said in the last 24 hours. It fades by itself, by the iPad's clock. The
//      lines stay on the card until someone clears them. It takes no tap.
//
//  Everything that decides something, and every word, is a plain function here.
//
//  Added Dec 24 2026 with App 16.
//

import Foundation

/// A line he wrote that is still on this iPad. The same fields the field page keeps.
struct ChatLine: Codable, Equatable, Identifiable {
    let id: String
    let who: String           // the login that wrote it
    let kind: String
    let source: String        // the source's id, in small letters (as the Hub keeps it)
    let words: String
    let by: String
    let at: String
    var refused = false       // the Hub will not take it
}

/// A line the Hub holds, as it hands it over.
struct HubChatLine: Equatable, Identifiable {
    let id: String
    let words: String
    let by: String
    let at: String
}

/// How many lines the Hub holds on one source, and when the newest of them were said.
struct ChatCount: Equatable {
    let kind: String
    let id: String            // in small letters
    let n: Int
    let fresh: [String]       // when each line of the last day was said
}

/// A line as the card shows it: the Hub's, or one still on this iPad.
struct ShownChat: Equatable, Identifiable {
    let id: String
    let words: String
    let by: String
    let at: String
    let waiting: Bool         // still on this iPad
    let refused: Bool
}

/// The bubble by a source on the map.
struct ChatBubble: Equatable {
    let kind: String
    let id: String
    let n: Int
    let wait: Bool            // every line of it is still on this iPad
}

enum Chat {

    // ---- the words (the field page's) ----
    static let headWords = "Chat"
    static let writeWords = "Write to the other techs"
    static let sendWords = "Send"
    static let readingWords = "Reading..."
    static let emptyWords = "Nothing written yet."
    static let noSignalWords = "No signal. The chat cannot be read now."
    static let notKeptWords = "\(Phone.hereCap) would not keep it. Not sent."
    static let clearWords = "Clear"
    static let askWords = "Clear this line?"
    static let keepWords = "Keep"
    static let clearingWords = "Clearing..."
    static let notClearedWords = "No signal. Not cleared."

    static let most = 200                                // letters in one line (the Hub takes no more)
    static let shown = 3                                 // lines on the card before "Show older"
    static let newHours = 24.0                           // a line is "new", for the bubble, this long
    static let sendMost = 50                             // lines in one send (the Hub takes no more at a time)
    static let lateAfter: TimeInterval = 24 * 3600

    // ---- writing ----

    /// He tapped Send. Nothing comes back if it cannot be a line: nobody signed in, no name, no words, no source.
    static func make(id: String, who: String, name: String, kind: String, source: String, words: String, now: Date) -> ChatLine? {
        let said = String(words.trimmingCharacters(in: .whitespacesAndNewlines).prefix(most))
        guard !who.isEmpty, !name.isEmpty, !said.isEmpty, !source.isEmpty else { return nil }
        return ChatLine(id: id.lowercased(), who: who, kind: kind, source: Taps.key(source), words: said, by: name, at: Taps.stamp(now))
    }

    static func mine(_ all: [ChatLine], who: String) -> [ChatLine] { who.isEmpty ? [] : all.filter { $0.who == who } }

    /// His lines still on this iPad for one source, newest first.
    static func waiting(_ mine: [ChatLine], kind: String, source: String) -> [ChatLine] {
        mine.filter { $0.kind == kind && $0.source == Taps.key(source) }.sorted { $0.at > $1.at }
    }

    static func toSend(_ mine: [ChatLine]) -> [ChatLine] { Array(mine.filter { !$0.refused }.prefix(sendMost)) }

    /// One line, as the Hub's door takes it (source_chat_say).
    static func wire(_ c: ChatLine) -> [String: Any] {
        ["id": c.id, "kind": c.kind, "source": c.source, "words": c.words, "by": c.by, "at": c.at]
    }

    /// The Hub holds these: the iPad lets them go (the Hub's copy is the one shown).
    static func held(_ all: [ChatLine], _ ids: [String]) -> [ChatLine] { let out = Set(ids); return all.filter { !out.contains($0.id) } }
    /// The Hub will not take this one.
    static func refused(_ all: [ChatLine], _ id: String) -> [ChatLine] {
        all.map { one in
            var changed = one
            if one.id == id { changed.refused = true }
            return changed
        }
    }

    // ---- reading the Hub ----

    /// What source_chat_counts answered: the counts and the stamp; or `unchanged` (it sent nothing: nothing was said
    /// or cleared since); or nothing at all if what came is not an answer.
    enum CountsAnswer: Equatable {
        case fresh(counts: [ChatCount], stamp: String)
        case unchanged
    }
    static func counts(_ data: Data) -> CountsAnswer? {
        guard let top = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return nil }
        if top is NSNull { return .unchanged }
        guard let all = top as? [String: Any], let rows = all["counts"] as? [Any] else { return nil }
        let counts: [ChatCount] = rows.compactMap { raw in
            guard let one = raw as? [String: Any], let kind = one["kind"] as? String, let id = one["id"] as? String else { return nil }
            return ChatCount(kind: kind, id: Taps.key(id), n: (one["n"] as? NSNumber)?.intValue ?? 0, fresh: (one["new"] as? [String]) ?? [])
        }
        return .fresh(counts: counts, stamp: (all["stamp"] as? String) ?? "")
    }

    /// The lines of one source (source_chat_lines), newest first as the Hub sent them. Nothing if it is not a list.
    static func lines(_ data: Data) -> [HubChatLine]? {
        guard let rows = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else { return nil }
        return rows.compactMap { raw in
            guard let one = raw as? [String: Any], let id = one["id"] as? String, let words = one["words"] as? String else { return nil }
            return HubChatLine(id: id.lowercased(), words: words, by: (one["by"] as? String) ?? "", at: (one["at"] as? String) ?? "")
        }
    }

    /// How many lines the Hub holds on a source. nil: the app has not been told yet.
    static func count(_ counts: [ChatCount]?, kind: String, source: String) -> Int? {
        guard let counts = counts else { return nil }
        return counts.first { $0.kind == kind && $0.id == Taps.key(source) }?.n ?? 0
    }

    // ---- the card ----

    /// The lines the card shows: his own still on this iPad first, then the Hub's. And what stands in their place
    /// when there are none to show yet.
    static func card(waiting: [ChatLine], hub: [HubChatLine]?, count: Int?, failed: Bool) -> (lines: [ShownChat], note: String) {
        let mine = waiting.map { ShownChat(id: $0.id, words: $0.words, by: $0.by, at: $0.at, waiting: true, refused: $0.refused) }
        let theirs = (hub ?? []).map { ShownChat(id: $0.id, words: $0.words, by: $0.by, at: $0.at, waiting: false, refused: false) }
        let lines = mine + theirs
        var note = ""
        if hub == nil && count != 0 && !failed { note = readingWords }
        else if hub == nil && count != 0 {
            if let n = count { note = (n == 1 ? "1 line" : "\(n) lines") + " in the Hub. No signal: cannot be read now." } else { note = noSignalWords }
        } else if lines.isEmpty { note = emptyWords }
        return (lines, note)
    }

    /// Under a line: "Sam Field · today 9:42 AM · waiting to send".
    static func footWords(_ line: ShownChat, now: Date, calendar: Calendar = .current) -> String {
        var time = ""
        if let at = Answers.ms(line.at) {
            let said = Date(timeIntervalSince1970: at / 1000)
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US")
            f.calendar = calendar
            f.timeZone = calendar.timeZone
            f.dateFormat = calendar.isDate(said, inSameDayAs: now) ? "'today' h:mm a" : "MMM d h:mm a"
            time = f.string(from: said)
        }
        return line.by + " \u{00B7} " + time + (line.refused ? " \u{00B7} the Hub would not take it" : line.waiting ? " \u{00B7} waiting to send" : "")
    }

    static func olderWords(_ hidden: Int) -> String { "Show older (\(hidden))" }

    // ---- what he is told ----

    static func left(_ mine: [ChatLine], now: Date) -> (waiting: Int, refused: Int, late: Bool) {
        let going = mine.filter { !$0.refused }
        let late = going.contains { c in Answers.ms(c.at).map { now.timeIntervalSince1970 * 1000 - $0 > lateAfter * 1000 } ?? false }
        return (going.count, mine.count - going.count, late)
    }

    /// "1 chat line waiting to send." Empty when there is nothing to say.
    static func leftWords(_ left: (waiting: Int, refused: Int, late: Bool)) -> String {
        func n(_ count: Int) -> String { count == 1 ? "1 chat line" : "\(count) chat lines" }
        var parts: [String] = []
        if left.waiting > 0 { parts.append(n(left.waiting) + " waiting to send" + (left.late ? ", for more than a day. Get signal." : ".")) }
        if left.refused > 0 { parts.append("The Hub would not take " + n(left.refused) + ". Open the source to see which.") }
        return parts.joined(separator: " ")
    }

    // ---- the bubbles ----

    /// For each source, how many lines were said in the last 24 hours: the Hub's, and on top of them the lines still
    /// on this iPad. A source whose lines are all older has no bubble; its chat is still on its card.
    static func bubbles(_ counts: [ChatCount]?, _ mine: [ChatLine], now: Date) -> [ChatBubble] {
        let from = now.timeIntervalSince1970 * 1000 - newHours * 3600 * 1000
        func isNew(_ at: String) -> Bool { (Answers.ms(at) ?? 0) > from }
        var all: [String: ChatBubble] = [:]
        var order: [String] = []
        for c in counts ?? [] {
            let n = c.fresh.filter(isNew).count
            if n > 0 { let k = c.kind + ":" + c.id; all[k] = ChatBubble(kind: c.kind, id: c.id, n: n, wait: false); order.append(k) }
        }
        for c in mine where isNew(c.at) {
            let k = c.kind + ":" + c.source
            if let had = all[k] { all[k] = ChatBubble(kind: had.kind, id: had.id, n: had.n + 1, wait: had.wait) }
            else { all[k] = ChatBubble(kind: c.kind, id: c.source, n: 1, wait: true); order.append(k) }
        }
        return order.compactMap { all[$0] }
    }

    /// What the bubble says: its number, "99+" above that.
    static func bubbleWords(_ n: Int) -> String { n > 99 ? "99+" : "\(n)" }

    /// From how close in a source's bubble is drawn (the field page's CHAT_FROM).
    static let from: [String: Double] = ["polygon": 12, "polyline": 12, "ps": 12, "sd": 14]
}

/// His chat lines still to go, kept on this iPad (one file for each Hub).
struct ChatBook {
    let shelf: String

    private func file() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("Chat-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("chat.json")
    }

    func load() -> [ChatLine] {
        guard let at = file(), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([ChatLine].self, from: data)) ?? []
    }

    func save(_ lines: [ChatLine]) -> Bool {
        guard let at = file(), let data = try? JSONEncoder().encode(lines) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: base.appendingPathComponent("Chat-" + shelf, isDirectory: true))
    }
}
