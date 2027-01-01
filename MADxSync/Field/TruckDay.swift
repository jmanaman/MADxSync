//
//  TruckDay.swift
//  MADxSync
//
//  A TRUCK'S DAY PAGE (App 31a).
//
//  The DOT's day page (Field/DotWork.swift, "the day page") shows one day of a DOT's work on one map. This file
//  lays a truck's day out as the SAME page, so that the same map, the same card and the same save screen show it:
//  a tech who has learned one has learned both. A swath is the piece of work.
//
//  WHAT THE HUB WORKS OUT, before he touches anything (agreed Dec 28 2026):
//    squarely over one source              green, on that source
//    squarely over several                 green, on every one of them
//    squarely over some, barely on others  green on the square ones. A barely touched one is on its card, not ticked
//    touched none, a source close by       amber: he chooses
//    touched none, nothing close by        grey: not on a source. Nothing is asked and nothing is sent
//  "Barely" is the Hub's own measure (js/sprayReview.js BARELY_SHARE): under a tenth of what the SAME spray put on
//  its main source. A small spot spray on one source alone is never "barely": it has nothing to be compared with.
//
//  IT DECIDES NOTHING NEW. Which sprays there are, what each touched, what is close by and what is "barely" all
//  come from the count the app already keeps (the Hub's own files, run on the iPad). Saving a day writes the SAME
//  answers the list review writes (SprayAnswer, Field/Answers.swift): kept on the iPad, sent by themselves, and
//  the Hub checks every one against its own view (HubReview.swift).
//
//  ONE LIMIT, the Hub's own: a spray goes on sources it touched, OR on sources close by, never both in one answer
//  (the Hub's review only asks "What was it at?" after No to everything it touched). The page keeps to it.
//
//  Added Dec 28 2026 with App 31a.
//

import Foundation
import CoreLocation

enum TruckDay {

    /// Where a source is drawn, and where the line from a number ends on it.
    struct Shape: Equatable {
        let at: [Double]           // lat, lon
        let points: [[Double]]     // its outline (a point: none)
        let closed: Bool
    }

    static func countWords(_ n: Int) -> String { n == 1 ? "1 spray" : "\(n) sprays" }
    /// SAVE SENDS (App 31b). He saved a truck's day: is that truck in reach to hand its log over now?
    /// The Hub cannot take an answer until it holds the log the spray is in, so Save takes the log and sends it too.
    enum Reach: Equatable { case sending, valveOpen, away }
    static func savedSmall(_ reach: Reach, name: String) -> String {
        switch reach {
        case .sending: return "Sending to the Hub now."
        case .valveOpen: return "Kept on \(Phone.here). Close the valve, then tap " + UnitStrip.truckSendWords + "."
        case .away: return "Kept on \(Phone.here). Join " + (name.isEmpty ? "your unit" : name) + "'s Wi-Fi, then tap " + UnitStrip.truckSendWords + "."
        }
    }
    static let sprayedWords = "Sprayed"

    /// The day a spray began, where the tech is: "2026-12-28".
    static func dayKey(_ iso: String, zone: TimeZone = .current) -> String {
        guard let at = Answers.ms(iso) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = zone; f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date(timeIntervalSince1970: at / 1000))
    }
    private static func words(_ iso: String, _ format: String, _ zone: TimeZone) -> String {
        guard let at = Answers.ms(iso) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US"); f.timeZone = zone; f.dateFormat = format
        return f.string(from: Date(timeIntervalSince1970: at / 1000))
    }

    /// What the card says of a spray as the Hub worked it out.
    static func says(_ spray: TallySpray) -> String {
        let square = spray.sources.filter { !$0.barely }, barely = spray.sources.filter { $0.barely }
        let near = spray.near ?? []
        if square.isEmpty {
            if near.isEmpty { return "It touched no source. Not on a source." }
            return "It touched no source. " + (near.count == 1 ? "1 is close by." : "\(near.count) are close by.")
        }
        var out = square.count == 1 ? "On " + square[0].name + "." : "It touched \(square.count) sources. On all \(square.count)."
        if barely.count == 1 { out += " " + barely[0].name + " was barely touched: not on it." }
        if barely.count > 1 { out += " \(barely.count) more were barely touched: not on them." }
        return out
    }

    /// ONE DAY OF A TRUCK'S SPRAYS AS THE DAY PAGE.
    ///   open:   the sprays he has not answered for (FieldStore.toAnswer), and the ones never asked about (plain)
    ///   starts: when every spray the iPad holds began (the swaths): a spray keeps its number through the day
    ///   key:    the day wanted ("": the oldest day still to check)
    ///   shapes: where each of a spray's sources is on the map, by source id (the iPad's own sources)
    /// A day is on the page only while a spray of it still waits for him. nil: nothing waits.
    /// Also gives each spray by its id, for the save.
    static func page(open: SprayTally, starts: [String], key: String, zone: TimeZone = .current,
                     shapes: (TallySpray, [TallySource]) -> [String: Shape]) -> (page: DotDayPage, sprays: [String: TallySpray])? {
        let asked = open.clean + open.mixed + open.none
        var by: [String: TallySpray] = [:]
        for spray in open.plain { by[Answers.moment(spray.start)] = spray }
        for spray in asked { by[Answers.moment(spray.start)] = spray }               // (asked about wins)
        // The days that still wait, oldest first.
        var waits: [String: Int] = [:]
        for spray in asked { let day = dayKey(spray.start, zone: zone); if !day.isEmpty { waits[day, default: 0] += 0 } }
        for (_, spray) in by { let day = dayKey(spray.start, zone: zone); if waits[day] != nil { waits[day, default: 0] += 1 } }
        let days = waits.keys.sorted()
        guard let first = days.first else { return nil }
        let day = days.contains(key) ? key : first
        // A spray's number: its place among every spray of that day, in time order.
        var moments = Set(by.values.filter { dayKey($0.start, zone: zone) == day }.map { Answers.moment($0.start) })
        var when: [String: Double] = [:]
        for start in starts + by.values.map({ $0.start }) where dayKey(start, zone: zone) == day {
            moments.insert(Answers.moment(start)); when[Answers.moment(start)] = Answers.ms(start) ?? 0
        }
        let order = moments.sorted { (when[$0] ?? 0, $0) < (when[$1] ?? 0, $1) }
        var number: [String: Int] = [:]
        for (i, m) in order.enumerated() { number[m] = i + 1 }

        var items: [[String: Any]] = [], sources: [String: [String: Any]] = [:], sourceOrder: [String] = []
        var kept: [String: TallySpray] = [:], counts: [String: Int] = [:], label = ""
        let mine = by.values.filter { dayKey($0.start, zone: zone) == day }.sorted { (Answers.ms($0.start) ?? 0) < (Answers.ms($1.start) ?? 0) }
        for spray in mine {
            let id = Answers.moment(spray.start)
            let near = spray.near ?? []
            let square = spray.sources.filter { !$0.barely }
            let where_ = shapes(spray, spray.sources + near)
            if label.isEmpty { label = words(spray.start, "EEEE MMM d", zone) }
            var cands: [[String: Any]] = []
            for (source, touched) in spray.sources.map({ ($0, true) }) + near.map({ ($0, false) }) {
                let shape = where_[source.id]
                cands.append(["id": source.id, "name": source.name, "type": source.type, "at": shape?.at ?? [], "touched": touched, "barely": source.barely])
                if let shape = shape, sources[source.id] == nil {
                    sourceOrder.append(source.id)
                    sources[source.id] = ["id": source.id, "name": source.name, "type": source.type, "state": "pick",
                                          "points": shape.points.isEmpty ? [shape.at] : shape.points, "closed": shape.closed]
                }
            }
            let state = !square.isEmpty ? "on" : near.isEmpty ? "none" : "pick"
            counts[state, default: 0] += 1
            let line = ["Spray", words(spray.start, "h:mm a", zone), Answers.gallonsWords(spray.gallons)].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
            items.append(["id": id, "n": number[id] ?? 0, "what": "spray", "at": spray.mid ?? [], "path": [[Double]](), "state": state,
                          "line": line, "says": says(spray), "ties": [[[Double]]](), "onId": square.first?.id ?? "", "cands": cands,
                          "usesProduct": false, "truck": true, "onMore": Array(square.dropFirst().map { $0.id })])
            kept[id] = spray
        }
        let tabs: [[String: Any]] = days.map { d in
            let one = by.values.first { dayKey($0.start, zone: zone) == d }
            return ["key": d, "label": one.map { words($0.start, "EEEE MMM d", zone) } ?? d, "count": waits[d] ?? 0]
        }
        let top: [String: Any] = ["days": tabs, "key": day, "label": label, "items": items, "sources": sourceOrder.compactMap { sources[$0] },
                                  "counts": ["on": counts["on"] ?? 0, "pick": counts["pick"] ?? 0, "none": counts["none"] ?? 0, "route": 0], "truck": true]
        guard let data = try? JSONSerialization.data(withJSONObject: top), let page = try? JSONDecoder().decode(DotDayPage.self, from: data) else { return nil }
        return (page, kept)
    }

    /// THE SWATHS OF THE SPRAYS ON THE PAGE (App 31e). The iPad's own, where it read that spray off the truck. Where it
    /// did not (a new iPad, or the app put on again: the sprays came back from the Hub), the Hub's own swath for it, so
    /// a number never stands on the map with nothing under it.
    static func swaths(_ sprays: [String: TallySpray], own: [MapSwath]) -> [MapSwath] {
        var mine: [String: MapSwath] = [:]
        for swath in own { mine[Answers.moment(swath.start)] = swath }
        var out: [MapSwath] = []
        for (id, spray) in sprays.sorted(by: { $0.key < $1.key }) {
            if let swath = mine[id] { out.append(swath); continue }
            let pieces = (spray.band ?? []).map { piece in
                SwathPiece(type: piece.type, color: piece.color, points: piece.points.filter { $0.count == 2 }.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) })
            }.filter { $0.points.count >= 3 }
            if !pieces.isEmpty { out.append(MapSwath(start: spray.start, kind: "", pieces: pieces)) }
        }
        return out
    }

    /// Every spray the pages can show (of every day that still waits): what is kept for any other is dropped.
    static func workIds(open: SprayTally) -> Set<String> {
        Set((open.clean + open.mixed + open.none + open.plain).map { Answers.moment($0.start) })
    }

    /// MAY HE PUT THIS SPRAY ON THIS SOURCE AS WELL? Only with sources of the same kind as it is on already: ones it
    /// touched, or ones close by (the Hub's own limit, at the top of this file).
    static func mayAdd(_ item: DotDayItem, source: String, to on: [String]) -> Bool {
        func touched(_ id: String) -> Bool { item.cands.first { $0.id == id }?.touched == true }
        return on.allSatisfy { touched($0) == touched(source) }
    }

    /// The barely touched sources of a spray that it is not on.
    static func barelyOff(_ item: DotDayItem, _ placed: [String: DayPlaced]) -> [DotDayCand] {
        let on = DotWork.daySources(item, placed)
        return item.cands.filter { $0.barely == true && !on.contains($0.id) }
    }

    /// THE SAVE SCREEN for a truck's day. It never blocks a save. He is shown, to tap: every spray still amber (he has
    /// not chosen: saved as it is, it is not put on a source), and every spray that barely touched another source and
    /// whose card he has not been to.
    static func save(_ page: DotDayPage, placed: [String: DayPlaced], sprays: [String: TallySpray]) -> DaySave {
        var on = 0, off = 0, gallons = 0.0, gaps: [DaySaveGap] = [], wrong = 0, maybe = 0.0
        for item in page.items {
            let now = DotWork.dayNow(item, placed)
            // (App 45) A MISTAKE IS NEITHER ON A SOURCE NOR OFF ONE, and its gallons are not in "Sprayed": they are
            // what MAY have gone out. His words: "It's essentially 'potential' waste not actual waste. A tech might
            // have the mixrite off. In that case it would be just water."
            if now.state == .mistake { wrong += 1; maybe += sprays[item.id]?.gallons ?? 0; continue }
            if now.state == .on { on += 1 } else { off += 1 }
            gallons += sprays[item.id]?.gallons ?? 0
            let time = item.line.components(separatedBy: " \u{00B7} ").dropFirst().first ?? ""
            if now.state == .pick {
                gaps.append(DaySaveGap(id: item.id, n: item.n, words: "Spray " + time + " \u{00B7} no source chosen"))
            } else if placed[item.id] == nil, let first = barelyOff(item, placed).first {
                gaps.append(DaySaveGap(id: item.id, n: item.n, words: "Spray " + time + " \u{00B7} barely touched " + first.name))
            }
        }
        let amount = Answers.gallonsWords(gallons)
        var out = DaySave(key: page.key, label: page.label, work: page.items.count, on: on, off: off,
                          products: amount.isEmpty ? [] : [DaySaveLine(name: sprayedWords, amount: amount)],
                          also: wrong > 0 ? [mistakeLine(wrong, maybe)] : [], missing: gaps, unnamed: [])
        out.workWords = countWords(page.items.count)
        if !gaps.isEmpty {
            out.warnTitle = gaps.count == 1 ? "1 spray to look at" : "\(gaps.count) sprays to look at"
            out.warnHint = "Tap one to see it on the map. Saved as it is: a spray with no source chosen is not put on a source, and a barely touched source is not counted as treated."
            out.fixWords = gaps.count == 1 ? "Look at 1 spray" : "Look at \(gaps.count) sprays"
        }
        return out
    }

    /// The save screen's line for the day's mistakes: how many, and what MAY have gone out in them.
    static func mistakeLine(_ n: Int, _ gallons: Double) -> String {
        let amount = Answers.gallonsWords(gallons)
        return (n == 1 ? "1 mistake" : "\(n) mistakes") + (amount.isEmpty ? "" : " \u{00B7} up to " + amount + " may have gone out") + ". Kept, and not counted as work."
    }

    /// SAVE THE DAY: what he signs, as the answers the list review writes. One for every spray the Hub asks about
    /// (a spray that touched nothing with nothing close by is never asked about: nothing is written for it).
    ///   a source it touched: Yes if the spray is on it, No if not
    ///   No to everything it touched (or it touched nothing), with sources close by: the ones he put it on
    ///   (none of them: "Not at a source")
    static func answers(_ page: DotDayPage, placed: [String: DayPlaced], sprays: [String: TallySpray], now: Date) -> [SprayAnswer] {
        var out: [SprayAnswer] = []
        for item in page.items {
            guard let spray = sprays[item.id] else { continue }
            let near = spray.near ?? []
            // (App 45) A MISTAKE: on no source. No to everything it touched, none of the ones close by. A spray that
            // touched nothing with nothing close by is answered for ONLY then.
            let wrong = DotWork.dayNow(item, placed).state == .mistake
            if spray.sources.isEmpty && near.isEmpty {
                if wrong { out.append(SprayAnswer(start: spray.start, end: spray.end, gallons: spray.gallons, said: [], at: now.timeIntervalSince1970, mistake: true)) }
                continue
            }
            let on = Set(DotWork.daySources(item, placed))
            let said = spray.sources.map { SaidSource(id: $0.id, type: $0.type, name: $0.name, treated: on.contains($0.id)) }
            var answer = SprayAnswer(start: spray.start, end: spray.end, gallons: spray.gallons, said: said, at: now.timeIntervalSince1970)
            if !said.contains(where: { $0.treated }) && !near.isEmpty {
                answer.picks = near.filter { on.contains($0.id) }.map { SaidSource(id: $0.id, type: $0.type, name: $0.name, treated: true) }
            }
            if wrong { answer.mistake = true }
            out.append(answer)
        }
        return out
    }
}
