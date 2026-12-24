//
//  Answers.swift
//  MADxSync
//
//  WHAT THE TECH SAID ABOUT HIS SPRAYS, KEPT ON THE iPAD (App 6).
//
//  The app counts a truck's sprays as it works (FieldBook.tally). When the tech
//  taps a line of the count he says, in the Hub's own words, which sources he
//  treated. What he said is kept here, on this iPad, beside the work.
//
//  NOTHING HERE REACHES THE HUB. Sending what he said, and the Hub checking each
//  answer against its own view of the spray, is the next piece of work (App 7).
//  Until then a source turns green nowhere because of anything in this file.
//
//  A SPRAY IS NAMED BY WHEN ITS VALVE OPENED (as on the Hub: spray_start). An
//  answer is what he said for every source that spray touched: Yes or No each.
//
//  AN ANSWER ONLY STANDS WHILE THE SPRAY STILL TOUCHES THE SAME SOURCES. If the
//  office changes the sources so that the spray touches something else, what he
//  said was about a different question: it is dropped and the spray is counted
//  again, to be asked about as it now stands. (I'd rather there be holes than doubles.)
//
//  Kept on this iPad, one shelf for each Hub, one file for each unit.
//
//  Added Dec 23 2026 with App 6.
//

import Foundation

/// What he said about one source of one spray.
struct SaidSource: Codable, Equatable {
    let id: String
    let type: String
    let name: String
    let treated: Bool
}

/// What he said about one spray: every source it touched, Yes or No.
struct SprayAnswer: Codable, Equatable, Identifiable {
    let start: String        // when the valve opened: the spray's name
    let end: String
    let gallons: Double
    let said: [SaidSource]
    let at: Double           // when he said it, seconds since 1970
    var id: String { start }
}

/// The one-source sprays of one source, asked about together.
struct CleanGroup: Identifiable, Equatable {
    let source: TallySource
    let sprays: [TallySpray]
    var id: String { source.type + ":" + source.id }
    var gallons: Double { sprays.reduce(0) { $0 + $1.gallons } }
}

enum Answers {

    private static func key(_ type: String, _ id: String) -> String { type + ":" + id.lowercased() }

    /// Does what he said still fit the spray as it is counted now? Only if it touches the very same sources.
    static func fits(_ answer: SprayAnswer, _ spray: TallySpray) -> Bool {
        Set(answer.said.map { key($0.type, $0.id) }) == Set(spray.sources.map { key($0.type, $0.id) })
    }

    /// Sort the count against what he has said.
    ///   open:   the count of what he has NOT answered (this is what the strip shows)
    ///   stand:  every answer that still stands
    ///   stale:  the sprays whose answers no longer fit: they are in `open` again, and their answers are dropped
    /// An answer for a spray the iPad no longer holds the rows of still stands: it waits to be sent.
    static func sort(_ tally: SprayTally, _ answers: [SprayAnswer]) -> (open: SprayTally, stand: [SprayAnswer], stale: [String]) {
        var counted: [String: TallySpray] = [:]
        for spray in tally.clean + tally.mixed { counted[spray.start] = spray }
        var stand: [SprayAnswer] = [], stale: [String] = [], answered = Set<String>()
        for answer in answers {
            if let spray = counted[answer.start], !fits(answer, spray) { stale.append(answer.start); continue }
            // (A spray that was counted with sources and now touches none is not in the count's two lists at all.)
            if counted[answer.start] == nil && tally.swaths.contains(where: { $0.start == answer.start }) { stale.append(answer.start); continue }
            if answered.insert(answer.start).inserted { stand.append(answer) }
        }
        var open = tally
        open.clean = tally.clean.filter { !answered.contains($0.start) }
        open.mixed = tally.mixed.filter { !answered.contains($0.start) }
        return (open, stand, stale)
    }

    /// The one-source sprays, by source, in the order each source was first sprayed.
    static func groups(_ clean: [TallySpray]) -> [CleanGroup] {
        var order: [String] = [], by: [String: [TallySpray]] = [:], source: [String: TallySource] = [:]
        for spray in clean {
            guard let s = spray.sources.first else { continue }
            let k = key(s.type, s.id)
            if by[k] == nil { order.append(k); source[k] = s }
            by[k, default: []].append(spray)
        }
        return order.compactMap { k in source[k].map { CleanGroup(source: $0, sprays: by[k] ?? []) } }
    }

    /// He saved the list of one-source sprays. `no`: the groups he unticked. Every spray of every group is answered:
    /// Yes for a ticked source, No for an unticked one (a No is an answer too: the spray is not asked about again).
    static func said(groups: [CleanGroup], no: Set<String>, now: Date) -> [SprayAnswer] {
        var out: [SprayAnswer] = []
        for group in groups {
            let treated = !no.contains(group.id)
            for spray in group.sprays {
                out.append(SprayAnswer(start: spray.start, end: spray.end, gallons: spray.gallons,
                                       said: [SaidSource(id: group.source.id, type: group.source.type, name: group.source.name, treated: treated)], at: now.timeIntervalSince1970))
            }
        }
        return out
    }

    /// What a spray across several sources starts out answered as, before he taps: a source it barely touched
    /// starts at No, as on the Hub. The others start with no answer.
    static func startingSaid(_ spray: TallySpray) -> [String: Bool] {
        var out: [String: Bool] = [:]
        for s in spray.sources where s.barely { out[s.id] = false }
        return out
    }

    /// The sources of a spray he has not yet said Yes or No for.
    static func missing(_ spray: TallySpray, _ said: [String: Bool]) -> [TallySource] {
        spray.sources.filter { said[$0.id] == nil }
    }

    /// He answered a spray that touched more than one source. Nothing unless every source has its Yes or No.
    static func said(spray: TallySpray, said: [String: Bool], now: Date) -> SprayAnswer? {
        guard missing(spray, said).isEmpty, !spray.sources.isEmpty else { return nil }
        return SprayAnswer(start: spray.start, end: spray.end, gallons: spray.gallons,
                           said: spray.sources.map { SaidSource(id: $0.id, type: $0.type, name: $0.name, treated: said[$0.id] == true) }, at: now.timeIntervalSince1970)
    }

    // MARK: - Words (the Hub's review's own, where it has them)

    /// The save button under the list of one-source sprays.
    static func saveWords(ticked: Int, of all: Int) -> String {
        if ticked == 0 { return "None of these" }
        return "Yes, I treated " + (ticked == all && ticked > 1 ? "all \(ticked)" : "\(ticked)")
    }

    /// The button under a spray across several sources: "Next", or which letters still need an answer.
    static func nextWords(missing: [TallySource]) -> String {
        let letters = missing.map { $0.letter }
        if letters.isEmpty { return "Next" }
        if letters.count == 1 { return "Answer \(letters[0]) first" }
        return "Answer " + letters.dropLast().joined(separator: ", ") + " and " + (letters.last ?? "") + " first"
    }

    /// "1.1 gal", "12 gal", or nothing when none was measured.
    static func gallonsWords(_ gallons: Double) -> String {
        if gallons <= 0 { return "" }
        return String(format: gallons >= 10 ? "%.0f gal" : "%.1f gal", gallons)
    }

    /// "Dec 23, 10:42 AM"
    static func timeWords(_ iso: String, zone: TimeZone = .current) -> String {
        let read = ISO8601DateFormatter()
        guard let when = read.date(from: iso) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.timeZone = zone
        f.dateFormat = "MMM d, h:mm a"
        return f.string(from: when)
    }

    static func answeredWords(_ count: Int) -> String {
        count == 1 ? "1 spray answered, not sent yet" : "\(count) sprays answered, not sent yet"
    }

    /// One line for a group in the list: "7 sprays · 4.2 gal".
    static func groupWords(_ group: CleanGroup) -> String {
        let n = group.sprays.count
        return [n == 1 ? "1 spray" : "\(n) sprays", gallonsWords(group.gallons)].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
    }
}

/// The file of answers for each unit.
struct AnswerBook {
    let shelf: String

    private func file(_ serial: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("Answers-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(serial + ".json")
    }

    func load(_ serial: String) -> [SprayAnswer] {
        guard let at = file(serial), let data = try? Data(contentsOf: at) else { return [] }
        return (try? JSONDecoder().decode([SprayAnswer].self, from: data)) ?? []
    }

    func save(_ serial: String, _ answers: [SprayAnswer]) -> Bool {
        guard let at = file(serial), let data = try? JSONEncoder().encode(answers) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }

    /// Remove everything (for tests).
    func empty() {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: base.appendingPathComponent("Answers-" + shelf, isDirectory: true))
    }
}
