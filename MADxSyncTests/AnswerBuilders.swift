//
//  AnswerBuilders.swift
//  MADxSyncTests
//
//  TEST HELPERS ONLY. The list review's question screens were taken out of the app with App 31c: a truck's sprays
//  are checked on its day page, and its answers are written by TruckDay.answers. The tests of what becomes of an
//  answer (Answers.sort, the Hub's view, what is sent) still need answers to work on, and these build them the way
//  the list review did. They were moved here from the app as they stood, so that those tests did not change.
//  Nothing in the app calls them.
//

import Foundation
@testable import MADxSync

/// The one-source sprays of one source on one day, asked about together.
struct CleanGroup: Identifiable, Equatable {
    let source: TallySource
    let day: String          // "Today", "Yesterday" or "Dec 14"
    let sprays: [TallySpray]
    let id: String
    var gallons: Double { sprays.reduce(0) { $0 + $1.gallons } }
}

extension Answers {
    private static func groupKey(_ type: String, _ id: String) -> String { type + ":" + id.lowercased() }


    /// The one-source sprays, by source and by day, in the order each was first sprayed. By day, so that one tap
    /// never answers for last week together with today.
    static func groups(_ clean: [TallySpray], now: Date = Date(), zone: TimeZone = .current) -> [CleanGroup] {
        var order: [String] = [], by: [String: [TallySpray]] = [:], source: [String: TallySource] = [:], day: [String: String] = [:]
        for spray in clean {
            guard let s = spray.sources.first else { continue }
            let words = dayWords(spray.start, now: now, zone: zone)
            let k = groupKey(s.type, s.id) + "|" + words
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
}
