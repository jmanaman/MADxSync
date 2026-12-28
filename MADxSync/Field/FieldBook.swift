//
//  FieldBook.swift
//  MADxSync
//
//  THE HUB'S OWN MAP RULES, RUN ON THE iPAD.
//
//  What colour a source is, how many days its cycle is, what it is called and
//  what shape it is drawn as are worked out in ONE place: the Hub's own files,
//  the same five the field page loads. This class runs those SAME files here,
//  inside the app, with no internet (as Rules/RuleBook.swift runs the spray rules).
//
//  So the app and the Hub cannot disagree about which source is due. Nothing in
//  this file decides anything.
//
//  The files it runs (in MADxSync/Field, each ending in .txt so Xcode copies it
//  into the app exactly as it is):
//     config.js.txt  utils.js.txt  sourceWords.js.txt  sourceNotes.js.txt  fieldMap.js.txt
//                           the Hub's files, exact copies
//     fieldBridge.js.txt    the app's own: carries the question in and the answer out
//
//  Since App 5 (Dec 23 2026) it also runs the Hub's SPRAY REVIEW, to count a
//  truck's sprays as it works: which sprays there are, what each touched, and
//  how each is to be asked about.
//     unitLines.js.txt  truckBand.js.txt   the Hub's files (in MADxSync/Rules: the
//                           same two copies the rule check runs, not second copies)
//     dotReach.js.txt  sprayReview.js.txt  the Hub's files, exact copies
//     reviewBridge.js.txt   the app's own: carries the unit's rows in and the count out
//
//  THE HUB'S FILES ARE HELD TO A FINGERPRINT (hubFingerprints, below), and the
//  Hub's own tests hold its files to the same ones. To take a new file from the Hub:
//     1. copy the Hub's js/<name> into MADxSync/Field, with .txt on the end of its name
//     2. change its fingerprint below to the one the Hub's check prints
//     3. run the tests (MADxSyncTests)
//
//  Added Dec 23 2026 with App 3.
//

import Foundation
import CoreLocation
import JavaScriptCore

/// One source, ready to draw. `n` is its number in the book (the card is asked for by it).
struct MapSource {
    let n: Int
    let kind: String                                   // polygon, polyline, ps or sd
    var id: String = ""                                // the source's own id at the Hub (what a mark names)
    var color: String                                  // "#00ff88"
    let areas: [[[CLLocationCoordinate2D]]]            // a field: its parts, each an outer edge and then its holes
    let lines: [[CLLocationCoordinate2D]]              // a line: its parts
    let point: CLLocationCoordinate2D?                 // a point
}

/// Everything the map draws, as the Hub's files worked it out.
struct MapPicture {
    var district: String
    var office: Bool
    var sources: [MapSource]
    var border: [[CLLocationCoordinate2D]]
    var many: [String: String]                         // the district's word for many of each kind
    var showFrom: [String: Double]                     // the zoom from which each kind of point is drawn
    var meZoom: Double
    var pickedColor: String
    var borderColor: String
    var fieldOutline: String
    var fillOpacity: Double
    var tappedColor: String = "#ff40ff"                // a source he has marked (Field/Taps.swift)
    /// Points drawn, a little bigger, and open to a tap at EVERY zoom: the day's storm drains he is looking over
    /// (Field/Finish.swift, "See them on the map"). By their numbers.
    var always: Set<Int> = []
}

/// One source a spray touched, as the Hub's review hands it over.
struct TallySource: Codable, Equatable {
    let id: String
    let type: String         // polygon, polyline or ps
    let name: String
    let barely: Bool         // the swath only just clipped it
    let letter: String       // A, B, C: its letter in a drawing
    let color: String
    var feet: Double? = nil  // for a source close by that the spray did not touch: how far from the swath
}

/// One spray the app has counted, with what it touched.
struct TallySpray: Codable, Equatable {
    let start: String        // when the valve opened, as the unit logged it. This is what names the spray.
    let end: String
    let gallons: Double
    let sources: [TallySource]
    /// The sources close by that it did NOT touch, nearest first: for "What was it at?". The distance that counts
    /// as close is the district's own. nil: that distance is not known on this iPad (a Hub older than 429).
    var near: [TallySource]? = nil
    /// Half way along the truck's path, [lat, lon]: where the map looks when he is asked about it.
    var mid: [Double]? = nil
}

/// One stretch of a spray's swath: its shape, and the Hub's colour for the valves that were open over it.
struct SwathPiece {
    let type: String         // BTI (valve 1), OIL (valve 2) or BTI_OIL (both): the Hub's own words for them
    let color: String        // the Hub's colour for that (its js/config.js SPRAY_COLORS)
    let points: [CLLocationCoordinate2D]
}

/// One spray's swath, to draw on the map.
struct MapSwath: Equatable {
    let start: String
    let kind: String         // clean (one source), mixed (more than one), at ("What was it at?") or none
    let pieces: [SwathPiece]

    static func == (a: MapSwath, b: MapSwath) -> Bool {
        a.start == b.start && a.kind == b.kind && a.pieces.count == b.pieces.count
            && a.pieces.map({ $0.color }) == b.pieces.map({ $0.color }) && a.pieces.map({ $0.points.count }) == b.pieces.map({ $0.points.count })
    }
}

/// The Hub's own view of a unit's sprays, sorted by the Hub's review file from what the Hub handed over (App 7).
struct HubPlan: Equatable {
    var clean: [TallySpray] = []      // the Hub is asking about these: one source each
    var mixed: [TallySpray] = []      // and these: more than one source
    var none: [TallySpray] = []       // and these: touched nothing, with sources close by ("What was it at?")
    var toMs: Double?                 // the moment this view reaches. nil: the Hub holds no spray of this unit
    var more = false                  // only the oldest part of a long history was handed over
    var settled = ""                  // handed back to the Hub with "review_settled", as the upload page does
    var map = ""
}

/// The answers to send, built by the Hub's review file from what he said on the iPad.
struct HubBuilt {
    var groups: [[[String: Any]]] = []     // one group for each spray, in the shape the upload function saves
    var sent: [String] = []                // the sprays those are for
    var not: [String] = []                 // the sprays the Hub sees differently, or is not asking about
}

/// The running count of a truck's sprays, sorted the way the Hub's review sorts them.
struct SprayTally: Equatable {
    var rows = 0                      // spray rows read from the unit
    var clean: [TallySpray] = []      // touched one source each
    var mixed: [TallySpray] = []      // touched more than one source
    var none: [TallySpray] = []       // "What was it at?": touched no source, or he said No to all it touched, with sources close by
    var noSource = 0                  // touched no source, and not asked about (yet)
    /// The district's "close by" distance is known on this iPad, so "What was it at?" is asked from the iPad's own
    /// rows, before the log is sent. false: it is only asked once the Hub holds the log (a Hub older than 429).
    var asks = false
    var dry = 0                       // a click of the switch with nothing coming out: not a spray
    var swaths: [MapSwath] = []

    var isEmpty: Bool { clean.isEmpty && mixed.isEmpty && none.isEmpty && noSource == 0 }

    /// The sources of the one-source sprays, each once, in the order first sprayed.
    var cleanNames: [String] {
        var seen = Set<String>(), out: [String] = []
        for spray in clean {
            guard let s = spray.sources.first, !seen.contains(s.id) else { continue }
            seen.insert(s.id)
            out.append(s.name)
        }
        return out
    }
}

/// One line of the card for a tapped source.
struct CardLine: Identifiable, Equatable {
    let id: Int
    let cls: String          // name, sub, state, last, total, shared, facts or text
    let label: String        // "Location", or nothing
    let text: String
    let color: String        // the state line carries the source's colour; else nothing
}

final class FieldBook {

    /// The files, in the order they are run.
    static let fileNames = ["config.js", "utils.js", "sourceWords.js", "sourceNotes.js", "fieldMap.js", "fieldBridge.js",
                            "unitLines.js", "truckBand.js", "dotReach.js", "sprayReview.js", "reviewBridge.js",
                            "dotReview.js", "dotBridge.js"]

    /// The Hub's files that are kept in MADxSync/Field, each with the fingerprint (SHA-256) of the file exactly as
    /// the Hub's repo holds it. These are the files as of Hub 428. The Hub's tests/static/check_repo.mjs holds the
    /// same ones. (unitLines.js and truckBand.js are held by Rules/RuleBook.swift.)
    static let hubFingerprints: [String: String] = [
        "config.js": "b94e55e828e683d292b741384782f00496f5123ac60b2d0ec7088b3f4b7ec6dc",
        "utils.js": "bf25a128d7f95921f5ddb61bf40314965daf0e2cbb3a858020cbdb4ee525b84b",
        "sourceWords.js": "b0311de071d8631bfe1728f6c46b70b6324eefca4afd44809ccf626533dc0618",
        "sourceNotes.js": "975f5821fb901c9b63af2907604240f34baa712e1725f362c6049987c3220c5f",
        "fieldMap.js": "c31a35d87eebc1e5e3a0d24230968eab7068533d526b0ea44fd25d5bd56e3dbe",
        "dotReach.js": "03c9711300f4e6cee248754cbc3c2191bf0da7947333f7b06201c2052cb482e5",
        "sprayReview.js": "b70ce4d0092c3e0e9e97c13214e02000dbd1e72c373e86496f450bc4834d4f12",
        "dotReview.js": "94ed7e146500eaf9bfbb9da8c925cb97094abfbd12c27ec7ac69a8b95f70f0f9"
    ]

    private let context: JSContext

    /// Starts the engine and runs the files. Throws if a file is missing or will not run.
    init() throws {
        guard let made = JSContext() else {
            throw RuleBook.Failure(words: "This iPad could not start its JavaScript engine.")
        }
        context = made
        for name in FieldBook.fileNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "txt") else {
                throw RuleBook.Failure(words: "The file \(name).txt is not inside the app. It should be in the Field folder (or Rules).")
            }
            let text: String
            do {
                text = try String(contentsOf: url, encoding: .utf8)
            } catch {
                throw RuleBook.Failure(words: "The file \(name).txt is inside the app but could not be read.")
            }
            context.evaluateScript(text, withSourceURL: URL(string: "madx-field://" + name))
            try stopIfBroken(doing: "reading " + name)
        }
    }

    /// Take in what the Hub answered (field_status, and field_sources for each kind), as the Hub sent it.
    func put(statusText: String, kindsText: String) throws -> MapPicture {
        let text = try call("put", [statusText, kindsText], doing: "reading the district's sources")
        // The spray review reads the same sources (reviewBridge.js.txt).
        _ = try call("useSources", [], doing: "handing the sources to the spray review", on: "MADxReview")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw RuleBook.Failure(words: "The map rules gave an answer the app could not read.")
        }
        var sources: [MapSource] = []
        for raw in (top["items"] as? [[String: Any]]) ?? [] {
            guard let n = (raw["n"] as? NSNumber)?.intValue, let kind = raw["kind"] as? String, let color = raw["color"] as? String else { continue }
            let shape = raw["shape"]
            var areas: [[[CLLocationCoordinate2D]]] = []
            var lines: [[CLLocationCoordinate2D]] = []
            var point: CLLocationCoordinate2D?
            if kind == "polygon" {
                for part in (shape as? [[Any]]) ?? [] {
                    let rings = part.map { FieldBook.path($0) }.filter { $0.count >= 3 }
                    if !rings.isEmpty { areas.append(rings) }
                }
                if areas.isEmpty { continue }
            } else if kind == "polyline" {
                lines = ((shape as? [Any]) ?? []).map { FieldBook.path($0) }.filter { $0.count >= 2 }
                if lines.isEmpty { continue }
            } else {
                point = FieldBook.place(shape)
                if point == nil { continue }
            }
            sources.append(MapSource(n: n, kind: kind, id: (raw["id"] as? String) ?? "", color: color, areas: areas, lines: lines, point: point))
        }
        let border = ((top["border"] as? [Any]) ?? []).map { FieldBook.path($0) }.filter { $0.count >= 3 }
        var showFrom: [String: Double] = [:]
        for (kind, zoom) in (top["showFrom"] as? [String: Any]) ?? [:] {
            if let z = (zoom as? NSNumber)?.doubleValue { showFrom[kind] = z }
        }
        return MapPicture(
            district: (top["district"] as? String) ?? "",
            office: (top["office"] as? Bool) ?? false,
            sources: sources,
            border: border,
            many: (top["many"] as? [String: String]) ?? [:],
            showFrom: showFrom,
            meZoom: (top["meZoom"] as? NSNumber)?.doubleValue ?? 16,
            pickedColor: (top["picked"] as? String) ?? "#00d9ff",
            borderColor: (top["borderColor"] as? String) ?? "#00d9ff",
            fieldOutline: (top["fieldOutline"] as? String) ?? "#ffffff",
            fillOpacity: (top["fillOpacity"] as? NSNumber)?.doubleValue ?? 0.5,
            tappedColor: (top["tapped"] as? String) ?? "#ff40ff"
        )
    }

    /// New "last treated" times from the Hub (field_status().last, as the Hub sent it).
    /// Returns every source's colour, by its number.
    func setLast(lastText: String) throws -> [String] {
        try colorList(call("setLast", [lastText], doing: "reading the new last-treated times"))
    }

    /// The name of each of these sources, and the district's word for one of its kind, as the field page says them
    /// ("Finish my taps"). In the order asked.
    func names(_ sources: [(kind: String, id: String)]) throws -> [(name: String, one: String)] {
        let asking = sources.map { ["kind": $0.kind, "id": $0.id] }
        guard let data = try? JSONSerialization.data(withJSONObject: asking), let listText = String(data: data, encoding: .utf8) else { return [] }
        let text = try call("names", [listText], doing: "naming the sources")
        let list = (text.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) }) as? [[String: Any]] ?? []
        return list.map { (($0["name"] as? String) ?? "", ($0["one"] as? String) ?? "") }
    }

    /// The district's word for one of each kind of source a tech can add, by what the office's list calls the kind.
    func kinds() throws -> [String: String] {
        let text = try call("kindWords", [], doing: "reading the district's words")
        return (text.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) }) as? [String: String] ?? [:]
    }

    /// The district's own numbers again (field_status().district, as the Hub sent it): asked when only the times
    /// changed. True if its "close by" distance is not what it was: the sprays are then to be counted again.
    func setClose(districtText: String) throws -> Bool {
        try call("setClose", [districtText], doing: "reading the district's close-by distance") == "1"
    }

    /// Every source's colour as of right now, by its number. (The days keep counting with no signal.)
    func colors() throws -> [String] {
        try colorList(call("colors", [], doing: "working out the colours"))
    }

    /// The lines of the card for one source. Empty when there is no such source.
    func card(_ n: Int) throws -> [CardLine] {
        let text = try call("card", [n], doing: "writing the card")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [] }
        var out: [CardLine] = []
        for raw in (top["lines"] as? [[String: Any]]) ?? [] {
            out.append(CardLine(id: out.count, cls: (raw["cls"] as? String) ?? "", label: (raw["label"] as? String) ?? "",
                                text: (raw["text"] as? String) ?? "", color: (raw["color"] as? String) ?? ""))
        }
        return out
    }

    /// Count a truck's sprays from the unit's day files as the iPad read them (oldest first): which touched one
    /// source, which touched more than one, which touched none, and each spray's swath to draw.
    /// The Hub's own review file sorts them. Nothing here is an answer, and nothing is sent anywhere.
    func tally(texts: [String], serial: String, name: String) throws -> SprayTally {
        let list = String(data: try JSONSerialization.data(withJSONObject: texts), encoding: .utf8) ?? "[]"
        let text = try call("tally", [list, serial, name], doing: "counting the sprays", on: "MADxReview")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw RuleBook.Failure(words: "The spray review gave a count the app could not read.")
        }
        var swaths: [MapSwath] = []
        for raw in (top["swaths"] as? [[String: Any]]) ?? [] {
            var pieces: [SwathPiece] = []
            for piece in (raw["pieces"] as? [[String: Any]]) ?? [] {
                let points = FieldBook.path(piece["points"] ?? [])
                if points.count >= 3 { pieces.append(SwathPiece(type: (piece["type"] as? String) ?? "", color: (piece["color"] as? String) ?? "", points: points)) }
            }
            if !pieces.isEmpty { swaths.append(MapSwath(start: (raw["start"] as? String) ?? "", kind: (raw["kind"] as? String) ?? "", pieces: pieces)) }
        }
        return SprayTally(rows: (top["rows"] as? NSNumber)?.intValue ?? 0, clean: FieldBook.sprays(top["clean"]), mixed: FieldBook.sprays(top["mixed"]),
                          none: FieldBook.sprays(top["none"]), noSource: (top["noSource"] as? NSNumber)?.intValue ?? 0,
                          asks: (top["asks"] as? Bool) ?? false, dry: (top["dry"] as? NSNumber)?.intValue ?? 0, swaths: swaths)
    }

    // MARK: - The Hub's own view (App 7)

    /// Sort what the Hub's upload function answered to "review_data" with the Hub's own review file: the same
    /// file, handed the same thing, as on the upload page. `answer`: the Hub's answer exactly as it came.
    func hubPlan(_ answer: Data) throws -> HubPlan {
        let text = try call("hubPlan", [String(data: answer, encoding: .utf8) ?? "{}"], doing: "reading the Hub's view of the sprays", on: "MADxReview")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw RuleBook.Failure(words: "The spray review gave a view the app could not read.")
        }
        return HubPlan(clean: FieldBook.sprays(top["clean"]), mixed: FieldBook.sprays(top["mixed"]), none: FieldBook.sprays(top["none"]),
                       toMs: (top["to"] as? NSNumber)?.doubleValue, more: (top["more"] as? Bool) ?? false,
                       settled: (top["settled"] as? String) ?? "", map: (top["map"] as? String) ?? "")
    }

    /// What the DOT review would offer for the work the Hub handed over ("dot_review_data", exactly as it came),
    /// worked out by the Hub's own DOT review file. Nothing when that is not a review's answer.
    func dotOffer(_ answer: Data) throws -> DotOffer? {
        let text = try call("offer", [String(data: answer, encoding: .utf8) ?? "null"], doing: "reading the DOT's work", on: "MADxDot")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        return DotOffer(asked: (top["asked"] as? NSNumber)?.intValue ?? 0, words: (top["words"] as? String) ?? "", unit: (top["unit"] as? String) ?? "")
    }

    /// He opened the DOT review: the review file takes the work in and keeps it while he answers. Gives the products
    /// it fills in from last time (slot key: product id). Nothing when that is not a review's answer.
    func dotOpen(_ answer: Data) throws -> [String: String]? {
        let text = try call("open", [String(data: answer, encoding: .utf8) ?? "null"], doing: "opening the DOT review", on: "MADxDot")
        return (text.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) }) as? [String: String]
    }

    /// The review's next screen for what he has answered so far, chosen and worded by the Hub's own review file.
    func dotStep(_ said: DotSaid) throws -> DotStep? {
        let wire = (try? JSONSerialization.data(withJSONObject: said.wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("step", [wire], doing: "reading the DOT review", on: "MADxDot")
        guard let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(DotStep.self, from: data)
    }

    /// Everything he answered, as the upload function saves it, cut into the sends it will take (the review's own
    /// answers() and sends()). Each is { slots, work, sources, added }, as JSON, with how many pieces of work are in
    /// it. Nothing unless the review is at its last screen.
    func dotSends(_ said: DotSaid) throws -> [(body: Data, work: Int)]? {
        let wire = (try? JSONSerialization.data(withJSONObject: said.wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("sends", [wire], doing: "putting the DOT answers together", on: "MADxDot")
        guard let data = text.data(using: .utf8), let all = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return nil }
        var out: [(body: Data, work: Int)] = []
        for one in all {
            guard let body = try? JSONSerialization.data(withJSONObject: one) else { return nil }
            out.append((body, (one["work"] as? [Any])?.count ?? 0))
        }
        return out
    }

    /// "Fix something": every spot treatment and breadcrumb as it stands, worded by the review file.
    func dotFixes(_ said: DotSaid) throws -> DotFixes? {
        let wire = (try? JSONSerialization.data(withJSONObject: said.wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("fixes", [wire], doing: "reading what can be fixed", on: "MADxDot")
        return text.data(using: .utf8).flatMap { try? JSONDecoder().decode(DotFixes.self, from: $0) }
    }

    /// What his taps on the map answered, a block for each piece of work.
    func dotTaps(_ said: DotSaid) throws -> [DotTapItem] {
        let wire = (try? JSONSerialization.data(withJSONObject: said.wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("taps", [wire], doing: "reading what his taps answered", on: "MADxDot")
        return text.data(using: .utf8).flatMap { try? JSONDecoder().decode([DotTapItem].self, from: $0) } ?? []
    }

    /// A typed amount as the review takes it ("1,5" is "1.5"). "" when it is not an amount a DOT could mean.
    func dotAmount(_ typed: String) -> String {
        (try? call("amount", [typed], doing: "reading an amount", on: "MADxDot")) ?? ""
    }

    /// He answered a bunch of drains: each drain's answer goes on every press that reached it, as the review keeps it.
    /// Gives the whole of his Yes and No with the bunch's in it. Nothing when that bunch is not being asked.
    func dotBunchKeep(_ said: DotSaid, bunch: String, answers: [String: Bool]) throws -> [String: [String: Bool]]? {
        let wire = (try? JSONSerialization.data(withJSONObject: said.wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let all = (try? JSONSerialization.data(withJSONObject: answers)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("bunchKeep", [wire, bunch, all], doing: "keeping the answers for the drains", on: "MADxDot")
        return (text.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) }) as? [String: [String: Bool]]
    }

    /// The sources for breadcrumbs he changed from route to source, added to the work the review holds.
    /// `answer`: the Hub's answer for those breadcrumbs, as it came. `last`: nothing more will be asked for them.
    func dotAddSources(_ answer: Data, asked: [String], last: Bool) throws -> Bool {
        let ids = (try? JSONSerialization.data(withJSONObject: asked)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        return try call("addSources", [String(data: answer, encoding: .utf8) ?? "null", ids, last ? "true" : "false"], doing: "adding the breadcrumb's sources", on: "MADxDot") == "true"
    }

    /// The ticked list's button, as the review writes it: "Yes, all 4", "Yes to 2 of 4", "None of these".
    func dotTickWords(_ ticked: Int, of all: Int) -> String {
        (try? call("tickWords", [ticked, all], doing: "wording the DOT review", on: "MADxDot")) ?? ""
    }

    /// Build the answers to send from what he said, against the view hubPlan() read last. Only for a spray the
    /// Hub's view shows touching the very same sources. Call it straight after hubPlan(), with nothing between.
    func hubAnswers(_ answers: [SprayAnswer]) throws -> HubBuilt {
        var said: [[String: Any]] = []
        for answer in answers {
            var sources: [[String: Any]] = []
            for s in answer.said { sources.append(["id": s.id, "type": s.type, "treated": s.treated] as [String: Any]) }
            var one: [String: Any] = ["start": answer.start, "said": sources]
            // "What was it at?": the sources he put the spray on. An empty list: "Not at a source". Left out: not asked.
            if let picks = answer.picks {
                var put: [[String: Any]] = []
                for p in picks { put.append(["id": p.id, "type": p.type] as [String: Any]) }
                one["picks"] = put
            }
            said.append(one)
        }
        let list = String(data: try JSONSerialization.data(withJSONObject: said), encoding: .utf8) ?? "[]"
        let text = try call("hubAnswers", [list], doing: "building the answers for the Hub", on: "MADxReview")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw RuleBook.Failure(words: "The spray review built answers the app could not read.")
        }
        return HubBuilt(groups: (top["groups"] as? [[[String: Any]]]) ?? [], sent: (top["sent"] as? [String]) ?? [], not: (top["not"] as? [String]) ?? [])
    }

    // MARK: - The letters on the map (App 8)

    /// Where each lettered source of a spray stands on the map: its outline, and one place for its letter, nearest
    /// the middle of the spray. Only for sources this iPad holds. For the eye only: it decides nothing.
    func marks(mid: [Double], sources: [TallySource]) throws -> [MapMark] {
        guard mid.count == 2, !sources.isEmpty else { return [] }
        var list: [[String: Any]] = []
        for s in sources { list.append(["id": s.id, "type": s.type, "letter": s.letter, "color": s.color] as [String: Any]) }
        let midText = String(data: try JSONSerialization.data(withJSONObject: mid), encoding: .utf8) ?? "[]"
        let listText = String(data: try JSONSerialization.data(withJSONObject: list), encoding: .utf8) ?? "[]"
        let text = try call("marks", [midText, listText], doing: "placing the letters on the map", on: "MADxReview")
        guard let data = text.data(using: .utf8), let all = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else {
            throw RuleBook.Failure(words: "The spray review gave letters the app could not read.")
        }
        return FieldBook.markList(all)
    }

    private static func markList(_ all: [[String: Any]]) -> [MapMark] {
        var out: [MapMark] = []
        for one in all {
            guard let at = FieldBook.place(one["at"]) else { continue }
            out.append(MapMark(letter: (one["letter"] as? String) ?? "", color: (one["color"] as? String) ?? "", at: at,
                               outline: FieldBook.path(one["points"] ?? []), closed: (one["closed"] as? Bool) ?? false))
        }
        return out
    }

    /// "Show me the map" in the DOT review: where the map looks for the piece of work on the screen (or the one
    /// named), with each source in the question marked. Nothing when there is nothing to show.
    func dotLook(_ said: DotSaid, work: String = "") throws -> MapLook? {
        let wire = (try? JSONSerialization.data(withJSONObject: said.wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("look", [wire, work], doing: "placing the DOT's work on the map", on: "MADxDot")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let mid = FieldBook.place(top["mid"]) else { return nil }
        let path = ((top["path"] as? [Any]) ?? []).compactMap { FieldBook.place($0) }.map { [$0.latitude, $0.longitude] }
        return MapLook(lat: mid.latitude, lon: mid.longitude, marks: FieldBook.markList((top["marks"] as? [[String: Any]]) ?? []), path: path)
    }

    /// "Show all on the map": every piece of work on the DOT review's ticked list, each as its number where he
    /// pressed, its source outlined, and a line between the two. Nothing when there is nothing to show.
    func dotLookAll(_ said: DotSaid) throws -> MapLook? {
        let wire = (try? JSONSerialization.data(withJSONObject: said.wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("lookAll", [wire], doing: "placing all the DOT's work on the map", on: "MADxDot")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let mid = FieldBook.place(top["mid"]) else { return nil }
        var marks: [MapMark] = FieldBook.markList((top["shapes"] as? [[String: Any]]) ?? []).map {
            MapMark(letter: "", color: $0.color, at: $0.at, outline: $0.outline, closed: $0.closed, pinned: false)
        }
        for pin in (top["pins"] as? [[String: Any]]) ?? [] {
            guard let at = FieldBook.place(pin["at"]), let n = (pin["n"] as? NSNumber)?.intValue, n > 0 else { continue }
            marks.append(MapMark(letter: String(n), color: DotWork.pinColor, at: at, outline: [], closed: false))
        }
        guard marks.contains(where: { $0.pinned }) else { return nil }
        let ties = ((top["ties"] as? [[Any]]) ?? []).map { $0.compactMap { FieldBook.place($0) }.map { [$0.latitude, $0.longitude] } }.filter { $0.count == 2 }
        return MapLook(lat: mid.latitude, lon: mid.longitude, marks: marks, path: [], all: true, ties: ties)
    }

    /// THE DAY PAGE: one day of the DOT's work, and what the Hub could work out for each piece ("" the newest day).
    func dotDay(_ key: String = "", fixes: DayFixes = DayFixes()) throws -> DotDayPage? {
        let text = try call("day", [key, fixes.wire], doing: "laying out the day's work", on: "MADxDot")
        return text.data(using: .utf8).flatMap { try? JSONDecoder().decode(DotDayPage.self, from: $0) }
    }

    /// Every piece of work the day page can show, of every day (the bridge's workIds).
    func dotWorkIds() throws -> Set<String> {
        let text = try call("workIds", [], doing: "listing the DOT's work", on: "MADxDot")
        return Set((text.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String]) ?? [])
    }

    /// THE SAVE SCREEN (App 29f): what he is about to sign for that day (the bridge's daySave). Nil with no work held.
    func dotDaySave(_ key: String, placed: [String: DayPlaced], fixes: DayFixes = DayFixes()) throws -> DaySave? {
        let wire = placed.mapValues { ["source": $0.source, "none": $0.none, "more": $0.more] as [String: Any] }
        let json = (try? JSONSerialization.data(withJSONObject: wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("daySave", [key, json, fixes.wire], doing: "adding up the day", on: "MADxDot")
        guard text != "null", let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(DaySave.self, from: data)
    }

    /// SAVE THE DAY: the day page's answers as the upload function takes them, cut into sends, and the counts the
    /// Save button showed him (on a source, not on a source).
    func dotDaySends(_ key: String, placed: [String: DayPlaced], fixes: DayFixes = DayFixes()) throws -> (sends: [(body: Data, work: Int)], on: Int, off: Int)? {
        let wire = placed.mapValues { ["source": $0.source, "none": $0.none, "more": $0.more] as [String: Any] }
        let json = (try? JSONSerialization.data(withJSONObject: wire)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let text = try call("daySends", [key, json, fixes.wire], doing: "putting the day's answers together", on: "MADxDot")
        guard let data = text.data(using: .utf8), let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let all = top["sends"] as? [[String: Any]] else { return nil }
        var out: [(body: Data, work: Int)] = []
        for one in all {
            guard let body = try? JSONSerialization.data(withJSONObject: one) else { return nil }
            out.append((body, (one["work"] as? [Any])?.count ?? 0))
        }
        return (out, (top["on"] as? NSNumber)?.intValue ?? 0, (top["off"] as? NSNumber)?.intValue ?? 0)
    }

    /// That day as the map draws it: every source in the day outlined in its state's colour, every piece of work
    /// as its number in its state's colour, a line from a number to the source it is on, and each path he walked.
    /// placed: what he did on the page. picked: the number he tapped ("" none): only the sources it may be put on
    /// stay lit, each of them a thing he can tap, and every other source fades.
    static func dayLook(_ page: DotDayPage, placed: [String: DayPlaced] = [:], picked: String = "") -> MapLook? {
        func place(_ p: [Double]) -> CLLocationCoordinate2D? {
            guard p.count >= 2 else { return nil }
            let at = CLLocationCoordinate2D(latitude: p[0], longitude: p[1])
            return CLLocationCoordinate2DIsValid(at) ? at : nil
        }
        // Each source as it stands: green with a piece of work on it, amber when one that is still his to sort
        // could be on it, and faded otherwise.
        var on = Set<String>(), could = Set<String>()
        for item in page.items {
            let now = DotWork.dayNow(item, placed)
            DotWork.daySources(item, placed).forEach { on.insert($0) }
            if now.state == .pick { item.cands.forEach { could.insert($0.id) } }
        }
        let chosen = page.items.first { String($0.n) == picked && !picked.isEmpty }
        let offered = Set((chosen.map { DotWork.dayNow($0, placed).state == .route ? [] : $0.cands } ?? []).map { $0.id })
        var marks: [MapMark] = []
        for source in page.sources {
            let outline = source.points.compactMap(place)
            guard let first = outline.first else { continue }
            let color = on.contains(source.id) ? DotWork.DayState.on.color : DotWork.DayState.pick.color
            if offered.contains(source.id) {
                // One he can tap for the piece of work he picked: lit, and named for the map by its id.
                // WHILE HE IS CHOOSING, EVERY CHOICE IS AMBER (App 28): green would say "done". One that already has a
                // number on it keeps a GREEN EDGE: he can see his other work fell there, and add this one to it.
                // The ones the work touched are filled; the ones only close by are outlined (still his to tap).
                let touched = chosen?.cands.first { $0.id == source.id }?.touched == true
                let all = chosen?.cands.contains { $0.touched == true } != true      // it touched none: every one close by is a first choice
                marks.append(MapMark(letter: DotWork.daySourcePrefix + source.id, color: DotWork.DayState.pick.color, at: first, outline: outline,
                                     closed: source.closed, pinned: false, style: touched || all ? "lit" : "near",
                                     edge: on.contains(source.id) ? DotWork.DayState.on.color : DotWork.DayState.pick.color))
            } else {
                let plain = chosen == nil && (on.contains(source.id) || could.contains(source.id))
                marks.append(MapMark(letter: "", color: color, at: first, outline: outline, closed: source.closed, pinned: false, style: plain ? "day" : "fade"))
            }
        }
        var lat = 0.0, lon = 0.0, pins = 0.0
        var ties: [[[Double]]] = []
        for item in page.items {
            guard let at = place(item.at) else { continue }
            let now = DotWork.dayNow(item, placed)
            marks.append(MapMark(letter: String(item.n), color: now.state.color, at: at, outline: [], closed: false))
            lat += at.latitude; lon += at.longitude; pins += 1
            // A line from the number to the source it is on.
            for source in DotWork.daySources(item, placed) {
                if let to = item.cands.first(where: { $0.id == source }), to.at.count >= 2 { ties.append([item.at, to.at]) }
            }
        }
        guard pins > 0 else { return nil }
        return MapLook(lat: lat / pins, lon: lon / pins, marks: marks, path: [], all: false, ties: ties,
                       day: true, paths: page.items.filter { $0.path.count >= 2 }.map { $0.path }, fitKey: "day:" + page.key)
    }

    // MARK: - Inside

    /// A list of sprays as the bridge hands them over.
    private static func sprays(_ raw: Any?) -> [TallySpray] {
        var out: [TallySpray] = []
        func list(_ raw: Any?) -> [TallySource] {
            var sources: [TallySource] = []
            for s in (raw as? [[String: Any]]) ?? [] {
                sources.append(TallySource(id: FieldBook.word(s["id"]), type: (s["type"] as? String) ?? "", name: (s["name"] as? String) ?? "",
                                           barely: (s["barely"] as? Bool) ?? false, letter: (s["letter"] as? String) ?? "", color: (s["color"] as? String) ?? "",
                                           feet: (s["feet"] as? NSNumber)?.doubleValue))
            }
            return sources
        }
        for one in (raw as? [[String: Any]]) ?? [] {
            var spray = TallySpray(start: (one["start"] as? String) ?? "", end: (one["end"] as? String) ?? "",
                                   gallons: (one["gallons"] as? NSNumber)?.doubleValue ?? 0, sources: list(one["sources"]))
            if one["near"] is [Any] { spray.near = list(one["near"]) }
            if let mid = one["mid"] as? [NSNumber], mid.count == 2 { spray.mid = [mid[0].doubleValue, mid[1].doubleValue] }
            out.append(spray)
        }
        return out
    }

    /// A source's ID as text, whether the Hub wrote it as text or as a number.
    private static func word(_ raw: Any?) -> String {
        if let s = raw as? String { return s }
        if let n = raw as? NSNumber { return n.stringValue }
        return ""
    }

    private func colorList(_ text: String) throws -> [String] {
        guard let data = text.data(using: .utf8), let list = (try? JSONSerialization.jsonObject(with: data)) as? [String] else {
            throw RuleBook.Failure(words: "The map rules gave colours the app could not read.")
        }
        return list
    }

    private func call(_ name: String, _ arguments: [Any], doing what: String, on bridgeName: String = "MADxField") throws -> String {
        guard let bridge = context.objectForKeyedSubscript(bridgeName), !bridge.isUndefined else {
            throw RuleBook.Failure(words: "The bridge file did not load: \(bridgeName) is missing.")
        }
        let answer: JSValue? = bridge.invokeMethod(name, withArguments: arguments)
        try stopIfBroken(doing: what)
        guard let got = answer, got.isString, let text = got.toString() else {
            throw RuleBook.Failure(words: "The map rules gave no answer while \(what).")
        }
        return text
    }

    private func stopIfBroken(doing what: String) throws {
        guard let problem = context.exception else { return }
        context.exception = nil
        let reason: String = problem.toString() ?? "no reason given"
        let line: String = problem.objectForKeyedSubscript("line")?.toString() ?? "?"
        throw RuleBook.Failure(words: "The map rules failed while \(what): \(reason) (line \(line))")
    }

    /// [lat, lon] as the Hub's files hand it over.
    private static func place(_ raw: Any?) -> CLLocationCoordinate2D? {
        guard let pair = raw as? [NSNumber], pair.count >= 2 else { return nil }
        let at = CLLocationCoordinate2D(latitude: pair[0].doubleValue, longitude: pair[1].doubleValue)
        return CLLocationCoordinate2DIsValid(at) ? at : nil
    }

    /// A run of [lat, lon] places.
    private static func path(_ raw: Any) -> [CLLocationCoordinate2D] {
        let list = (raw as? [Any]) ?? []
        return list.compactMap { place($0) }
    }
}
