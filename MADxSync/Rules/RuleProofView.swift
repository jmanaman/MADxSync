//
//  RuleProofView.swift
//  MADxSync
//
//  THE RULE CHECK. One screen, one button.
//
//  It answers one question before anything is built on top of it: does the Hub's
//  own rule file run on a real iPad, give the right answer, and run fast enough?
//
//  What it does when the button is tapped:
//    1. Starts the engine and reads the three files (RuleBook.swift).
//    2. THE SMALL CASE. One made-up spray on made-up ground, built here in Swift
//       and handed across the same way real rows will be. The right answer is
//       known: it touched the north field, the north ditch and the pump site, and
//       nothing to the south or far away.
//    3. THE BIG CASE. 5,100 made-up sources and 80 made-up sprays, run three
//       times and timed. The numbers that come out must match the numbers the
//       same files gave on the build machine.
//
//  Everything here is made up. It is at 40 north, 100 west, in open country. It
//  reads no district's data, signs in to nothing and sends nothing anywhere.
//
//  HOW TO OPEN IT: run the app from Xcode with the scheme "MADxSync Rule Check"
//  (it starts the app with the word -ruleCheck). A tech never sees this screen.
//
//  Added Dec 22 2026.
//

import SwiftUI
import UIKit

struct RuleProofLine: Identifiable {
    let id = UUID()
    let mark: String      // "PASS", "FAIL" or "" for a plain line
    let words: String
}

struct RuleProofView: View {
    @State private var lines: [RuleProofLine] = []
    @State private var working = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Rule file check")
                    .font(.largeTitle.bold())
                Text("This runs the Hub's own rule file on this iPad, on made-up ground. Nothing is sent anywhere.")
                    .font(.body)
                    .foregroundColor(.secondary)
                Button(action: start) {
                    Text(working ? "Working..." : "Run the check")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(working ? Color.gray : Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .disabled(working)
                ForEach(lines) { line in
                    HStack(alignment: .top, spacing: 10) {
                        if !line.mark.isEmpty {
                            Text(line.mark)
                                .font(.body.bold())
                                .foregroundColor(line.mark == "PASS" ? .green : .red)
                                .frame(width: 52, alignment: .leading)
                        }
                        Text(line.words)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - The check

    private func start() {
        working = true
        lines = []
        Task { @MainActor in
            // A short wait first, so "Working..." shows before the iPad gets busy.
            try? await Task.sleep(nanoseconds: 150_000_000)
            lines = RuleProofView.runCheck()
            working = false
        }
    }

    private static func runCheck() -> [RuleProofLine] {
        var out: [RuleProofLine] = []
        func say(_ words: String) { out.append(RuleProofLine(mark: "", words: words)) }
        func mark(_ ok: Bool, _ words: String) { out.append(RuleProofLine(mark: ok ? "PASS" : "FAIL", words: words)) }
        var allGood = true

        say("This iPad: \(machineName()), \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")

        // 1. Start the engine and read the files.
        let book: RuleBook
        var clock = CFAbsoluteTimeGetCurrent()
        do {
            book = try RuleBook()
        } catch let failure as RuleBook.Failure {
            mark(false, failure.words)
            return out
        } catch {
            mark(false, "The rule file could not be started: \(error.localizedDescription)")
            return out
        }
        mark(true, "The engine started and read the three files in \(milliseconds(since: clock)) ms.")
        for file in book.filesRead { say("   " + file) }

        // 2. The small case, handed across as text the way real rows will be.
        do {
            let rowsText = try jsonText(smallRows())
            let mapText = try jsonText(smallMap())
            clock = CFAbsoluteTimeGetCurrent()
            let answerText = try book.touched(rowsText: rowsText, mapText: mapText, reachFeet: 35)
            let took = milliseconds(since: clock)
            let sprays = (try JSONSerialization.jsonObject(with: Data(answerText.utf8))) as? [[String: Any]] ?? []
            let parts = (sprays.first?["parts"] as? [[String: Any]]) ?? []
            let names = parts.compactMap { $0["name"] as? String }.sorted()
            let gallons = (sprays.first?["gallons"] as? NSNumber)?.doubleValue ?? -1
            let side = (sprays.first?["side"] as? String) ?? ""
            let right = sprays.count == 1 && names == ["North ditch", "North field", "Pump site"] && abs(gallons - 0.75) < 0.000001 && side == "L"
            allGood = allGood && right
            mark(right, "One spray, 0.75 gallons, to the left. It touched: \(names.isEmpty ? "nothing" : names.joined(separator: ", ")). (\(took) ms)")
            say("   Right answer: North ditch, North field, Pump site. Not the south field, the south ditch, the south site or the far field.")
        } catch let failure as RuleBook.Failure {
            allGood = false
            mark(false, failure.words)
        } catch {
            allGood = false
            mark(false, "The small case could not be run: \(error.localizedDescription)")
        }

        // 3. The big case, three times, timed.
        do {
            _ = try book.ask(bigCaseScript, doing: "reading the made-up big case")
            var times: [Int] = []
            var last = ""
            for _ in 0..<3 {
                clock = CFAbsoluteTimeGetCurrent()
                last = try book.ask("MADxProof.runBig()", doing: "running the big case")
                times.append(milliseconds(since: clock))
            }
            let got = (try JSONSerialization.jsonObject(with: Data(last.utf8))) as? [String: Any] ?? [:]
            func number(_ key: String) -> Int { (got[key] as? NSNumber)?.intValue ?? -1 }
            // What the same files gave on the build machine, Dec 22 2026.
            let right = number("rows") == 560 && number("sources") == 5100 && number("sprays") == 80 && number("asked") == 80
                && number("parts") == 136 && abs(number("sqFt") - 252205) <= 2 && abs(number("feet") - 8417) <= 2
            allGood = allGood && right
            mark(right, "\(number("sprays")) sprays against \(number("sources")) sources: \(number("asked")) had something to ask, \(number("parts")) parts of sources touched, \(number("sqFt")) sq ft and \(number("feet")) ft covered.")
            say("   Right answer: 80 sprays, 5100 sources, 80 to ask, 136 parts, 252205 sq ft, 8417 ft.")
            say("   Time for all 80 sprays, three runs: \(times.map { String($0) + " ms" }.joined(separator: ", ")). The build machine took about 230 ms.")
        } catch let failure as RuleBook.Failure {
            allGood = false
            mark(false, failure.words)
        } catch {
            allGood = false
            mark(false, "The big case could not be run: \(error.localizedDescription)")
        }

        mark(allGood, allGood ? "The Hub's rule file runs on this iPad and gives the right answers." : "Something is wrong. Send a screenshot of this screen.")
        return out
    }

    // MARK: - The made-up small case

    /// A spot north and east of the made-up origin, in feet. (The big case does the same in JavaScript, with the rule file's own numbers.)
    private static func at(_ north: Double, _ east: Double) -> (lat: Double, lon: Double) {
        (lat: 40.0 + north / 364000.0, lon: -100.0 + east / (365228.0 * cos(40.0 * Double.pi / 180.0)))
    }

    private static func corner(_ north: Double, _ east: Double) -> [Double] {
        let p = at(north, east)
        return [p.lat, p.lon]
    }

    /// A rectangle given by its south-west corner and its size, in feet.
    private static func rect(_ id: String, _ name: String, south: Double, west: Double, height: Double, width: Double) -> [String: Any] {
        ["id": id, "name": name, "points": [corner(south, west), corner(south, west + width), corner(south + height, west + width), corner(south + height, west)]]
    }

    /// A ditch running east and west, a set distance north of the origin line.
    private static func ditch(_ id: String, _ name: String, north: Double, fromEast: Double, toEast: Double) -> [String: Any] {
        ["id": id, "name": name, "points": [corner(north, fromEast), corner(north, toEast)]]
    }

    private static func site(_ id: String, _ name: String, north: Double, east: Double) -> [String: Any] {
        let p = at(north, east)
        return ["id": id, "name": name, "lat": p.lat, "lon": p.lon]
    }

    /// The truck drives east for 220 feet along the origin line, spraying 25 feet to its LEFT, which is north.
    private static func smallMap() -> [String: Any] {
        [
            "fields": [
                rect("N", "North field", south: 10, west: 0, height: 100, width: 200),      // 10 ft north of the path: inside the 25 ft reach
                rect("S", "South field", south: -110, west: 0, height: 100, width: 200),    // south of the path: the wrong side
                rect("F", "Far field", south: 40, west: 300, height: 100, width: 200)       // 40 ft north and past the end: out of reach
            ],
            "polylines": [
                ditch("D", "North ditch", north: 5, fromEast: 20, toEast: 180),       // 5 ft north of the path: inside the reach
                ditch("X", "South ditch", north: -60, fromEast: 20, toEast: 180)      // south of the path: the wrong side
            ],
            "pointSites": [
                site("P", "Pump site", north: 15, east: 100),                         // 15 ft north of the path: inside the reach
                site("Q", "South site", north: -40, east: 100)                        // south of the path: the wrong side
            ]
        ]
    }

    private static func smallRows() -> [[String: Any]] {
        var n = 0
        func row(_ second: Int, _ action: String, _ east: Double, gallons: Double = 0) -> [String: Any] {
            n += 1
            let p = at(0, east)
            return ["id": "proof-\(n)", "truck_id": "PROOF1", "serial": "PROOF1",
                    "timestamp_iso": String(format: "2026-11-18T10:00:%02dZ", second), "action": action,
                    "gallons": gallons, "ounces": gallons * 2.56, "lat": p.lat, "lon": p.lon, "power_up": 1, "row_no": n]
        }
        return [
            row(0, "RELAY_TOGGLE relay=1 name=\"Slide valve\" state=ON side=L reach=25 cal=never", 0),
            row(5, "SPRAY5_TICK", 70),
            row(10, "SPRAY5_TICK", 140),
            row(15, "SPRAY5_TICK", 210),
            row(16, "SPRAY", 220, gallons: 0.75),
            row(16, "SPRAY5_STOP", 220),
            row(16, "RELAY_TOGGLE relay=1 name=\"Slide valve\" state=OFF dur_ms=16000", 220)
        ]
    }

    // MARK: - Small helpers

    private static func jsonText(_ value: Any) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: value)
        return String(decoding: data, as: UTF8.self)
    }

    private static func milliseconds(since start: CFAbsoluteTime) -> Int {
        Int(((CFAbsoluteTimeGetCurrent() - start) * 1000).rounded())
    }

    /// The model of this iPad as Apple numbers it, such as "iPad13,18".
    private static func machineName() -> String {
        var info = utsname()
        uname(&info)
        return withUnsafePointer(to: &info.machine) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }

    // MARK: - The made-up big case

    /// JavaScript, run on the same engine as the rule file. It builds 5,100 made-up sources and 80 made-up sprays
    /// with the rule file's own distances, runs them, and gives back a few numbers that must be the same everywhere.
    private static let bigCaseScript = #"""
// MADE-UP GROUND for the rule check. Not a real place: a point at 40 north, 100 west, in open country.
// The same text runs on the iPad and on the build machine, so the two can be held to the same answer.
var MADxProof = {
    ORIGIN: { lat: 40.0, lon: -100.0 },
    at: function(north, east) {
        return { lat: this.ORIGIN.lat + north / TruckBand.FEET_PER_DEGREE_LAT, lon: this.ORIGIN.lon + east / TruckBand.feetPerDegreeLon(this.ORIGIN.lat) };
    },
    corner: function(north, east) { var p = this.at(north, east); return [p.lat, p.lon]; },
    rect: function(id, name, south, west, height, width) {
        return { id: id, name: name, points: [this.corner(south, west), this.corner(south, west + width), this.corner(south + height, west + width), this.corner(south + height, west)] };
    },
    // One spray: a truck driving east for 220 feet, spraying to its LEFT (north), 25 feet out.
    sprayRows: function(serial, minute, north, east0, gallons) {
        var self = this, n = 0, t = function(sec) { return '2026-11-18T' + ('0' + (10 + Math.floor(minute / 60))).slice(-2) + ':' + ('0' + (minute % 60)).slice(-2) + ':' + ('0' + sec).slice(-2) + 'Z'; };
        var row = function(sec, action, east, more) {
            var p = self.at(north, east0 + east), r = { id: serial + '-' + minute + '-' + (++n), truck_id: serial, serial: serial, timestamp_iso: t(sec), action: action, gallons: 0, ounces: 0, lat: p.lat, lon: p.lon, power_up: 1, row_no: minute * 100 + n };
            for (var k in (more || {})) r[k] = more[k];
            return r;
        };
        return [row(0, 'RELAY_TOGGLE relay=1 name="Slide valve" state=ON side=L reach=25 cal=never', 0), row(5, 'SPRAY5_TICK', 70), row(10, 'SPRAY5_TICK', 140), row(15, 'SPRAY5_TICK', 210),
                row(16, 'SPRAY', 220, { gallons: gallons, ounces: gallons * 2.56 }), row(16, 'SPRAY5_STOP', 220), row(16, 'RELAY_TOGGLE relay=1 name="Slide valve" state=OFF dur_ms=16000', 220)];
    },
    // THE BIG CASE: a district's worth of sources and a day's worth of sprays, to time the rule file.
    //   5,100 sources: 3,000 fields, 1,500 ditches, 600 point sites, laid out on a grid.
    //   80 sprays, each along the south edge of a different field.
    big: function() {
        var fields = [], polylines = [], pointSites = [], rows = [], i;
        for (i = 0; i < 3000; i++) { var c = i % 60, r = Math.floor(i / 60); fields.push(this.rect('F' + i, 'Field ' + i, r * 400 + 10, c * 400, 300, 300)); }
        for (i = 0; i < 1500; i++) { var c2 = i % 60, r2 = Math.floor(i / 60); polylines.push({ id: 'D' + i, name: 'Ditch ' + i, points: [this.corner(r2 * 800 + 5, c2 * 400), this.corner(r2 * 800 + 5, c2 * 400 + 300)] }); }
        for (i = 0; i < 600; i++) { var c3 = i % 60, r3 = Math.floor(i / 60); var p = this.at(r3 * 2000 + 20, c3 * 400 + 150); pointSites.push({ id: 'P' + i, name: 'Site ' + i, lat: p.lat, lon: p.lon }); }
        for (i = 0; i < 80; i++) { var col = (i * 7) % 60, rw = (i * 3) % 50; rows = rows.concat(this.sprayRows('PROOF' + (i % 4), i, rw * 400, col * 400 + 40, 1 + i / 100)); }
        return { rows: rows, map: { fields: fields, polylines: polylines, pointSites: pointSites } };
    },
    // Run the big case and say what came of it, in a few numbers that must be the same everywhere.
    runBig: function() {
        var b = this.big(), text = MADxRules.touched(JSON.stringify(b.rows), JSON.stringify(b.map), 35), list = JSON.parse(text), parts = 0, asked = 0, sq = 0, ft = 0;
        for (var i = 0; i < list.length; i++) { parts += list[i].parts.length; if (list[i].parts.length) asked++; for (var j = 0; j < list[i].parts.length; j++) { sq += list[i].parts[j].coveredSqFt || 0; ft += list[i].parts[j].coveredFeet || 0; } }
        return JSON.stringify({ rows: b.rows.length, sources: b.map.fields.length + b.map.polylines.length + b.map.pointSites.length, sprays: list.length, asked: asked, parts: parts, sqFt: Math.round(sq), feet: Math.round(ft) });
    }
};
"""#
}
