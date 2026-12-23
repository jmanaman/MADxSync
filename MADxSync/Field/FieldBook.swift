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
//  THE HUB'S FIVE FILES ARE HELD TO A FINGERPRINT (hubFingerprints, below), and the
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
}

/// One line of the card for a tapped source.
struct CardLine: Identifiable, Equatable {
    let id: Int
    let cls: String          // name, sub, state, last, facts or text
    let label: String        // "Location", or nothing
    let text: String
    let color: String        // the state line carries the source's colour; else nothing
}

final class FieldBook {

    /// The files, in the order they are run.
    static let fileNames = ["config.js", "utils.js", "sourceWords.js", "sourceNotes.js", "fieldMap.js", "fieldBridge.js"]

    /// The Hub's five files, each with the fingerprint (SHA-256) of the file exactly as the Hub's repo holds it.
    /// These are the files as of Hub 427. The Hub's tests/static/check_repo.mjs holds the same five.
    static let hubFingerprints: [String: String] = [
        "config.js": "b94e55e828e683d292b741384782f00496f5123ac60b2d0ec7088b3f4b7ec6dc",
        "utils.js": "bf25a128d7f95921f5ddb61bf40314965daf0e2cbb3a858020cbdb4ee525b84b",
        "sourceWords.js": "b0311de071d8631bfe1728f6c46b70b6324eefca4afd44809ccf626533dc0618",
        "sourceNotes.js": "975f5821fb901c9b63af2907604240f34baa712e1725f362c6049987c3220c5f",
        "fieldMap.js": "c8de442c9164193fcf6b13b511cdcd73152e6c17a133fd1d0e7ebcfa4b4b2f82"
    ]

    private let context: JSContext

    /// Starts the engine and runs the six files. Throws if a file is missing or will not run.
    init() throws {
        guard let made = JSContext() else {
            throw RuleBook.Failure(words: "This iPad could not start its JavaScript engine.")
        }
        context = made
        for name in FieldBook.fileNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "txt") else {
                throw RuleBook.Failure(words: "The file \(name).txt is not inside the app. It should be in the Field folder.")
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
            sources.append(MapSource(n: n, kind: kind, color: color, areas: areas, lines: lines, point: point))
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
            fillOpacity: (top["fillOpacity"] as? NSNumber)?.doubleValue ?? 0.5
        )
    }

    /// New "last treated" times from the Hub (field_status().last, as the Hub sent it).
    /// Returns every source's colour, by its number.
    func setLast(lastText: String) throws -> [String] {
        try colorList(call("setLast", [lastText], doing: "reading the new last-treated times"))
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

    // MARK: - Inside

    private func colorList(_ text: String) throws -> [String] {
        guard let data = text.data(using: .utf8), let list = (try? JSONSerialization.jsonObject(with: data)) as? [String] else {
            throw RuleBook.Failure(words: "The map rules gave colours the app could not read.")
        }
        return list
    }

    private func call(_ name: String, _ arguments: [Any], doing what: String) throws -> String {
        guard let bridge = context.objectForKeyedSubscript("MADxField"), !bridge.isUndefined else {
            throw RuleBook.Failure(words: "The bridge file did not load: MADxField is missing.")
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
