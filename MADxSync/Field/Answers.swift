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
//  NOTHING IN THIS FILE REACHES THE HUB. Sending what he said, and the Hub checking
//  each answer against its own view of the spray, is HubReview.swift (App 7).
//
//  ONCE THE HUB HOLDS A SPRAY, THE HUB'S VIEW OF IT IS THE ONE COUNTED. After a
//  log is delivered the app keeps what the Hub is still asking about (HubView).
//  Every spray that began at or before the moment that view reaches is counted
//  from the Hub's view; only later sprays are counted from the iPad's own rows.
//
//  A SPRAY IS NAMED BY WHEN ITS VALVE OPENED (as on the Hub: spray_start). An
//  answer is what he said for every source that spray touched: Yes or No each.
//
//  "WHAT WAS IT AT?" (App 8). A spray that touched no source, or where he said No
//  to everything it touched, with sources close by: he says which source it was
//  at, or "Not at a source". That is the answer's `picks`. How far "close by"
//  reaches is the district's own number. Since App 11 (Hub 429) the Hub hands
//  it to the field map, so this is asked from the iPad's own rows, BEFORE the
//  log is sent (SprayTally.asks). With an older Hub it is asked once the log is
//  at the Hub, as before. A spray he said No to everything for is NOT sent
//  until he has answered this too, as on the Hub's own review. What he picked
//  only goes where the Hub's own view shows that source close by too.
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
    /// "What was it at?": the sources close by he put the spray on. Empty: "Not at a source". nil: not asked (yet).
    var picks: [SaidSource]? = nil
    var id: String { start }
}

/// The one-source sprays of one source on one day, asked about together.
struct CleanGroup: Identifiable, Equatable {
    let source: TallySource
    let day: String          // "Today", "Yesterday" or "Dec 14"
    let sprays: [TallySpray]
    let id: String
    var gallons: Double { sprays.reduce(0) { $0 + $1.gallons } }
}

enum Answers {

    private static func key(_ type: String, _ id: String) -> String { type + ":" + id.lowercased() }

    /// Does what he said still fit the spray as it is counted now? Only if it touches the very same sources,
    /// and every source he put it on himself is still one of those close by.
    static func fits(_ answer: SprayAnswer, _ spray: TallySpray) -> Bool {
        guard Set(answer.said.map { key($0.type, $0.id) }) == Set(spray.sources.map { key($0.type, $0.id) }) else { return false }
        let near = Set((spray.near ?? []).map { key($0.type, $0.id) })
        return (answer.picks ?? []).allSatisfy { near.contains(key($0.type, $0.id)) }
    }

    /// He said No to everything this spray touched, there are sources close by, and he has not yet said
    /// which of those it was at: "What was it at?" is still to be answered. The answer is not sent until it is.
    static func waitsOnAt(_ answer: SprayAnswer, _ spray: TallySpray) -> Bool {
        answer.picks == nil && !spray.sources.isEmpty && !(spray.near ?? []).isEmpty && answer.said.allSatisfy { !$0.treated }
    }

    /// The sprays (named by the moment each began) whose answers wait on "What was it at?".
    static func held(_ answers: [SprayAnswer], sprays: [TallySpray]) -> Set<String> {
        var by: [String: TallySpray] = [:]
        for spray in sprays { by[moment(spray.start)] = spray }
        var out = Set<String>()
        for answer in answers { if let spray = by[moment(answer.start)], fits(answer, spray), waitsOnAt(answer, spray) { out.insert(moment(answer.start)) } }
        return out
    }

    /// A moment written by the unit ("2026-12-23T18:01:00Z") or by the Hub ("2026-12-23T18:01:00+00:00",
    /// "2026-12-23T18:01:00.000Z"), in thousandths of a second since 1970. The two write the same moment
    /// differently, so sprays are matched by the moment, never by the text.
    static func ms(_ iso: String) -> Double? {
        if let when = plainTime.date(from: iso) { return (when.timeIntervalSince1970 * 1000).rounded() }
        return fineTime.date(from: iso).map { ($0.timeIntervalSince1970 * 1000).rounded() }
    }
    private static let plainTime: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    private static let fineTime: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    /// What names a spray when two lists are matched: the moment it began.
    static func moment(_ start: String) -> String { ms(start).map { String(Int64($0)) } ?? start }

    /// Sort the count against what he has said.
    ///   open:   the count of what he has NOT answered (this is what the strip shows). Its `none` is every
    ///           spray still waiting on "What was it at?".
    ///   stand:  every answer that still stands
    ///   stale:  the sprays whose answers no longer fit: they are in `open` again, and their answers are dropped
    ///   held:   the sprays whose answers stand but wait on "What was it at?": not sent until he has said
    /// hub: what the Hub is still asking about, if a log of this unit has been delivered. Every spray that began
    /// at or before the moment it reaches is counted from the Hub's view, not from the iPad's rows.
    /// An answer for a spray the iPad no longer holds the rows of still stands: it waits to be sent.
    static func sort(_ tally: SprayTally, _ answers: [SprayAnswer], hub: HubView? = nil) -> (open: SprayTally, stand: [SprayAnswer], stale: [String], held: Set<String>) {
        func hubs(_ start: String) -> Bool {
            guard let hub = hub, let at = ms(start) else { return false }
            return at <= hub.toMs
        }
        let clean = (hub?.clean ?? []) + tally.clean.filter { !hubs($0.start) }
        let mixed = (hub?.mixed ?? []) + tally.mixed.filter { !hubs($0.start) }
        // (Touched nothing, with sources close by: the Hub's for a spray it holds, the iPad's own for a later one.)
        let none = (hub?.none ?? []) + tally.none.filter { !hubs($0.start) }
        var counted: [String: TallySpray] = [:]
        for spray in clean + mixed + none { counted[moment(spray.start)] = spray }
        let drawn = Set(tally.swaths.map { moment($0.start) })
        var stand: [SprayAnswer] = [], stale: [String] = [], answered = Set<String>(), held = Set<String>()
        for answer in answers {
            let its = moment(answer.start)
            if let spray = counted[its] {
                // (A spray that touched nothing is answered only by "What was it at?".)
                if !fits(answer, spray) || (spray.sources.isEmpty && answer.picks == nil) { stale.append(answer.start); continue }
                if waitsOnAt(answer, spray) { held.insert(its) }
            } else if hubs(answer.start) || drawn.contains(its) {
                // The Hub holds this spray and is not asking about it; or the iPad holds its rows and it is in
                // neither list now (it touched a source when he answered, and touches none any more).
                stale.append(answer.start); continue
            }
            if answered.insert(its).inserted { stand.append(answer) }
        }
        var open = tally
        open.clean = clean.filter { !answered.contains(moment($0.start)) }
        open.mixed = mixed.filter { !answered.contains(moment($0.start)) }
        open.none = (none.filter { !answered.contains(moment($0.start)) } + (clean + mixed).filter { held.contains(moment($0.start)) })
            .sorted { (ms($0.start) ?? 0) < (ms($1.start) ?? 0) }
        // (A spray that touched nothing and is not asked about, among those the Hub does not hold yet. Its swath
        // says which: "none". One that IS asked about here is "at", and is counted in `none` above.)
        if hub != nil { open.noSource = tally.swaths.filter { $0.kind == "none" && !hubs($0.start) }.count }
        return (open, stand, stale, held)
    }

    /// The one-source sprays, by source and by day, in the order each was first sprayed. By day, so that one tap
    /// never answers for last week together with today.
    static func groups(_ clean: [TallySpray], now: Date = Date(), zone: TimeZone = .current) -> [CleanGroup] {
        var order: [String] = [], by: [String: [TallySpray]] = [:], source: [String: TallySource] = [:], day: [String: String] = [:]
        for spray in clean {
            guard let s = spray.sources.first else { continue }
            let words = dayWords(spray.start, now: now, zone: zone)
            let k = key(s.type, s.id) + "|" + words
            if by[k] == nil { order.append(k); source[k] = s; day[k] = words }
            by[k, default: []].append(spray)
        }
        return order.compactMap { k in source[k].map { CleanGroup(source: $0, day: day[k] ?? "", sprays: by[k] ?? [], id: k) } }
    }

    /// He saved the list of one-source sprays. `no`: the groups he unticked. Every spray of every group is answered:
    /// Yes for a ticked source, No for an unticked one (a No is an answer too: the spray is not asked about again,
    /// unless there are sources close by: then "What was it at?" follows).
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

    /// He answered "What was it at?" for a spray. `put`: the ids of the sources close by he put it on (none: "Not at
    /// a source"). His No for everything it touched, if it touched anything, stands as it was.
    static func said(at spray: TallySpray, put: Set<String>, now: Date) -> SprayAnswer {
        let picks = (spray.near ?? []).filter { put.contains($0.id) }.map { SaidSource(id: $0.id, type: $0.type, name: $0.name, treated: true) }
        return SprayAnswer(start: spray.start, end: spray.end, gallons: spray.gallons,
                           said: spray.sources.map { SaidSource(id: $0.id, type: $0.type, name: $0.name, treated: false) }, at: now.timeIntervalSince1970, picks: picks)
    }

    // MARK: - Words (the Hub's review's own, where it has them)

    /// The save button under the list of one-source sprays. It counts SPRAYS: one tap can answer for many.
    static func saveWords(sprays ticked: Int, of all: Int) -> String {
        if ticked == 0 { return "None of these" }
        if ticked == 1 { return all == 1 ? "Yes, I treated it" : "Yes, I treated 1 spray" }
        return ticked == all ? "Yes, I treated all \(ticked) sprays" : "Yes, I treated \(ticked) sprays"
    }

    /// The button under a spray across several sources: "Next", or which letters still need an answer.
    static func nextWords(missing: [TallySource]) -> String {
        let letters = missing.map { $0.letter }
        if letters.isEmpty { return "Next" }
        if letters.count == 1 { return "Answer \(letters[0]) first" }
        return "Answer " + letters.dropLast().joined(separator: ", ") + " and " + (letters.last ?? "") + " first"
    }

    /// Under "What was it at?": why he is asked, and how many sources are close by.
    static func atWhyWords(_ spray: TallySpray) -> String {
        let n = (spray.near ?? []).count
        return (spray.sources.isEmpty ? "It touched no source." : "You said No for what it touched.") + (n == 1 ? " 1 source is close by." : " \(n) sources are close by.")
    }

    /// The button that puts a spray on the sources he ticked.
    static func putWords(_ count: Int) -> String { count == 1 ? "Put it on this 1 source" : "Put it on these \(count) sources" }

    /// Under "Not at a source".
    static func notAtWords(_ spray: TallySpray) -> String { spray.sources.isEmpty ? "Kept as work not on a source." : "Your No answers stand." }

    /// "120 ft": how far a source close by is from the spray.
    static func feetWords(_ feet: Double?) -> String { feet.map { "\(Int($0.rounded())) ft" } ?? "" }

    /// Under "What was it at?": how to answer, and that there are more than the list shows at once.
    static func atHowWords(_ count: Int) -> String {
        "Tap a letter on the map, or its row. The yellow dot is your spray." + (count > 4 ? " \(count) close by: scroll for the rest." : "")
    }

    /// He tapped a letter (on the map) for a spray: its source is ticked, or unticked if it was. A letter that is
    /// not one of this spray's changes nothing.
    static func ticking(_ put: Set<String>, letter: String, of spray: TallySpray) -> Set<String> {
        guard let source = (spray.near ?? []).first(where: { $0.letter == letter }) else { return put }
        var next = put
        if next.contains(source.id) { next.remove(source.id) } else { next.insert(source.id) }
        return next
    }

    /// "1.1 gal", "12 gal", or nothing when none was measured.
    static func gallonsWords(_ gallons: Double) -> String {
        if gallons <= 0 { return "" }
        return String(format: gallons >= 10 ? "%.0f gal" : "%.1f gal", gallons)
    }

    /// "Dec 23, 10:42 AM"
    static func timeWords(_ iso: String, zone: TimeZone = .current) -> String {
        guard let at = ms(iso) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.timeZone = zone
        f.dateFormat = "MMM d, h:mm a"
        return f.string(from: Date(timeIntervalSince1970: at / 1000))
    }

    /// The day a spray was made, as he would say it: "Today", "Yesterday", or "Dec 14".
    static func dayWords(_ iso: String, now: Date, zone: TimeZone = .current) -> String {
        guard let at = ms(iso) else { return "" }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let when = Date(timeIntervalSince1970: at / 1000)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: when), to: calendar.startOfDay(for: now)).day ?? 0
        if days == 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.timeZone = zone
        f.dateFormat = "MMM d"
        return f.string(from: when)
    }

    static func answeredWords(_ count: Int) -> String {
        count == 1 ? "1 spray answered, not sent yet" : "\(count) sprays answered, not sent yet"
    }

    /// One line for a group in the list: "Today · 7 sprays · 4.2 gal".
    static func groupWords(_ group: CleanGroup) -> String {
        let n = group.sprays.count
        return [group.day, n == 1 ? "1 spray" : "\(n) sprays", gallonsWords(group.gallons)].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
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
