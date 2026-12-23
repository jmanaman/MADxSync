//
//  RuleProof.swift
//  MADxSync
//
//  THE RULE CHECK'S MADE-UP CASES, and their right answers.
//
//  Two places use this file, so they can never check different things:
//    - the rule check screen (RuleProofView.swift), on a real iPad
//    - the tests (MADxSyncTests/RuleCheckTests.swift), every time the tests are run
//
//  THE SMALL CASE. One made-up spray on made-up ground, built here in Swift and
//  handed across as text the way real rows will be. A truck drives east for 220
//  feet and sprays 25 feet to one side. North of its path, inside the reach: a
//  field, a ditch and a point site. South of its path: a field close by, and a
//  ditch and a site further out than the reach. One more field is out of reach
//  altogether. Spraying LEFT (north) it must touch the three to the north and
//  nothing else.
//
//  THE BIG CASE. 5,100 made-up sources and 80 made-up sprays, built in JavaScript
//  on the same engine with the rule file's own distances. The numbers that come
//  out must match the numbers the same files gave on the build machine.
//
//  Everything here is made up. It is at 40 north, 100 west, in open country. It
//  reads no district's data and sends nothing anywhere.
//
//  Added Dec 22 2026.
//

import Foundation

enum RuleProof {

    // MARK: - The small case

    struct SmallAnswer {
        let sprays: Int          // how many sprays the rows made
        let touched: [String]    // the names of what the first spray touched, in A to Z order
        let gallons: Double
        let side: String
    }

    /// What a spray to the LEFT must touch.
    static let smallRight = ["North ditch", "North field", "Pump site"]

    /// Runs the small case. side: "L" (north of the path), "R" (south) or "B" (both).
    static func small(with book: RuleBook, side: String = "L", withSources: Bool = true) throws -> SmallAnswer {
        let rowsText = try jsonText(smallRows(side: side))
        let nothing = [[String: Any]]()
        let noSources: [String: Any] = ["fields": nothing, "polylines": nothing, "pointSites": nothing]
        let mapText = try jsonText(withSources ? smallMap() : noSources)
        let answerText = try book.touched(rowsText: rowsText, mapText: mapText, reachFeet: 35)
        let sprays = (try JSONSerialization.jsonObject(with: Data(answerText.utf8))) as? [[String: Any]] ?? []
        let parts = (sprays.first?["parts"] as? [[String: Any]]) ?? []
        return SmallAnswer(sprays: sprays.count,
                           touched: parts.compactMap { $0["name"] as? String }.sorted(),
                           gallons: (sprays.first?["gallons"] as? NSNumber)?.doubleValue ?? -1,
                           side: (sprays.first?["side"] as? String) ?? "")
    }

    static func isRight(_ answer: SmallAnswer) -> Bool {
        answer.sprays == 1 && answer.touched == smallRight && abs(answer.gallons - 0.75) < 0.000001 && answer.side == "L"
    }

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

    private static func smallMap() -> [String: Any] {
        [
            "fields": [
                rect("N", "North field", south: 10, west: 0, height: 100, width: 200),      // starts 10 ft north of the path: inside the 25 ft reach
                rect("S", "South field", south: -110, west: 0, height: 100, width: 200),    // ends 10 ft south of the path: inside the reach, on the other side
                rect("F", "Far field", south: 40, west: 300, height: 100, width: 200)       // 40 ft north and past the end of the path: out of reach
            ],
            "polylines": [
                ditch("D", "North ditch", north: 5, fromEast: 20, toEast: 180),             // 5 ft north of the path: inside the reach
                ditch("X", "South ditch", north: -60, fromEast: 20, toEast: 180)            // 60 ft south: out of reach on either side
            ],
            "pointSites": [
                site("P", "Pump site", north: 15, east: 100),                               // 15 ft north of the path: inside the reach
                site("Q", "South site", north: -40, east: 100)                              // 40 ft south: out of reach on either side
            ]
        ]
    }

    /// The truck drives east for 220 feet along the origin line with its valve open, and the unit logs the side it sprayed to and a 25 foot reach.
    private static func smallRows(side: String) -> [[String: Any]] {
        var n = 0
        func row(_ second: Int, _ action: String, _ east: Double, gallons: Double = 0) -> [String: Any] {
            n += 1
            let p = at(0, east)
            return ["id": "proof-\(n)", "truck_id": "PROOF1", "serial": "PROOF1",
                    "timestamp_iso": String(format: "2026-11-18T10:00:%02dZ", second), "action": action,
                    "gallons": gallons, "ounces": gallons * 2.56, "lat": p.lat, "lon": p.lon, "power_up": 1, "row_no": n]
        }
        return [
            row(0, "RELAY_TOGGLE relay=1 name=\"Slide valve\" state=ON side=\(side) reach=25 cal=never", 0),
            row(5, "SPRAY5_TICK", 70),
            row(10, "SPRAY5_TICK", 140),
            row(15, "SPRAY5_TICK", 210),
            row(16, "SPRAY", 220, gallons: 0.75),
            row(16, "SPRAY5_STOP", 220),
            row(16, "RELAY_TOGGLE relay=1 name=\"Slide valve\" state=OFF dur_ms=16000", 220)
        ]
    }

    private static func jsonText(_ value: Any) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: value)
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: - The big case

    struct BigAnswer {
        let rows: Int
        let sources: Int
        let sprays: Int
        let asked: Int       // sprays that touched something, so there is something to ask
        let parts: Int       // parts of sources touched, over all the sprays
        let sqFt: Int        // square feet of fields covered
        let feet: Int        // feet of ditch covered
    }

    /// What the same files gave on the build machine, Dec 22 2026.
    static let bigRight = BigAnswer(rows: 560, sources: 5100, sprays: 80, asked: 80, parts: 136, sqFt: 252205, feet: 8417)

    /// Hands the engine the JavaScript that builds the big case. Once for each RuleBook, before big(with:).
    static func prepareBig(with book: RuleBook) throws {
        _ = try book.ask(bigCaseScript, doing: "reading the made-up big case")
    }

    /// Builds and runs the big case, and gives back its numbers.
    static func big(with book: RuleBook) throws -> BigAnswer {
        let text = try book.ask("MADxProof.runBig()", doing: "running the big case")
        let got = (try JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] ?? [:]
        func number(_ key: String) -> Int { (got[key] as? NSNumber)?.intValue ?? -1 }
        return BigAnswer(rows: number("rows"), sources: number("sources"), sprays: number("sprays"), asked: number("asked"),
                         parts: number("parts"), sqFt: number("sqFt"), feet: number("feet"))
    }

    /// The counts must be exact. The two areas may differ by a foot or two between one engine's arithmetic and another's.
    static func isRight(_ answer: BigAnswer) -> Bool {
        answer.rows == bigRight.rows && answer.sources == bigRight.sources && answer.sprays == bigRight.sprays
            && answer.asked == bigRight.asked && answer.parts == bigRight.parts
            && abs(answer.sqFt - bigRight.sqFt) <= 2 && abs(answer.feet - bigRight.feet) <= 2
    }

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
