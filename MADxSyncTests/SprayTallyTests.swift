//
//  SprayTallyTests.swift
//  MADxSyncTests
//
//  THE APP COUNTS A TRUCK'S SPRAYS THE WAY THE HUB'S REVIEW WOULD (App 5).
//
//  A made-up morning (positions near 40,-100, made-up names) is handed to the
//  app the way a unit hands over its day: five turns of the switch, and four
//  lines that are not part of any spray.
//     1. along the edge between two fields: touches a field, a ditch and a point site
//     2. inside the south field
//     3. inside the south field again
//     4. a long way from everything
//     5. a click of the switch with nothing coming out
//  The Hub's own review file sorts them. The same sprays and sources, run through
//  the same Hub files outside the app (Node), gave the counts these tests expect.
//
//  Also here: reading a unit's new rows piece by piece, and the words of the count.
//
//  Added Dec 23 2026 with App 5.
//

import XCTest
import Foundation
import CoreLocation
@testable import MADxSync

@MainActor
final class SprayTallyTests: XCTestCase {

    // MARK: - The made-up district and the made-up morning

    private func text(_ made: Any) throws -> String {
        String(data: try JSONSerialization.data(withJSONObject: made), encoding: .utf8) ?? ""
    }
    private func field(_ id: String, _ name: String, _ south: Double, _ west: Double, _ north: Double, _ east: Double) -> [String: Any] {
        let ring: [[Double]] = [[west, south], [east, south], [east, north], [west, north], [west, south]]
        let shape: [String: Any] = ["type": "Polygon", "coordinates": [ring]]
        return ["id": id, "name": name, "g": shape]
    }
    private func ditch(_ id: String, _ name: String, _ lat: Double) -> [String: Any] {
        let path: [[Double]] = [[-99.9999285154868, lat], [-99.9993566393812, lat]]
        let shape: [String: Any] = ["type": "LineString", "coordinates": path]
        return ["id": id, "name": name, "g": shape]
    }
    private func sources(empty: Bool = false) throws -> String {
        let none: [Any] = []
        let fields: [[String: Any]] = [
            field("N", "North field", 40.00002747252747, -100, 40.0003021978022, -99.999285154868),
            field("S", "South field", 39.9996978021978, -100, 39.99997252747253, -99.999285154868),
            field("F", "Far field", 40.00010989010989, -99.99892773230202, 40.00038461538462, -99.99821288717003)
        ]
        let ditches: [[String: Any]] = [ditch("D", "North ditch", 40.00001373626374), ditch("X", "South ditch", 39.99983516483516)]
        let sites: [[String: Any]] = [["id": "P", "name": "Pump site", "lat": 40.00004120879121, "lon": -99.999642577434],
                                      ["id": "Q", "name": "South site", "lat": 39.99989010989011, "lon": -99.999642577434]]
        // The second kind of point is never offered to a truck, however close.
        let drains: [[String: Any]] = [["id": "SD1", "name": "Drain", "lat": 40.0000, "lon": -99.9996]]
        let top: [String: Any] = empty ? ["polygon": none, "polyline": none, "ps": none, "sd": none, "boundary": none]
                                       : ["polygon": fields, "polyline": ditches, "ps": sites, "sd": drains, "boundary": none]
        return try text(top)
    }
    private func status() throws -> String {
        let none: [Any] = []
        let district: [String: Any] = ["name": "Made-up District"]
        let top: [String: Any] = ["stamp": "s", "district": district, "cycles": none, "last": none]
        return try text(top)
    }

    private let on = "\"RELAY_TOGGLE relay=1 name=\"\"Slide valve\"\" state=ON side=L reach=25 cal=never\""
    private func off(_ ms: Int) -> String { "\"RELAY_TOGGLE relay=1 name=\"\"Slide valve\"\" state=OFF dur_ms=\(ms)\"" }

    /// One morning's day file, exactly as a unit writes it.
    private func morning() -> String {
        var n = 0
        func row(_ time: String, _ action: String, _ gallons: String, _ lat: Double, _ lon: Double, powerUp: Int = 7) -> String {
            n += 1
            return "\(time),\(powerUp),\(n),\(action),\(gallons),0,60,2.560,001,\(String(format: "%.6f", lat)),\(String(format: "%.6f", lon))\r\n"
        }
        var day = "timestamp_iso,header,subheader,action,gallons,ounces,psi,mix,relays,lat,lon\r\n"
        // 1. along the edge between the two fields, spraying to the left (north)
        day += row("2026-12-23T18:00:00Z", on, "0", 40, -100) + row("2026-12-23T18:00:05Z", "SPRAY5_TICK", "0.2", 40, -99.99975)
        day += row("2026-12-23T18:00:10Z", "SPRAY5_TICK", "0.4", 40, -99.9995) + row("2026-12-23T18:00:15Z", "SPRAY5_TICK", "0.6", 40, -99.99925)
        day += row("2026-12-23T18:00:16Z", "SPRAY", "0.75", 40, -99.999214) + row("2026-12-23T18:00:16Z", "SPRAY5_STOP", "0", 40, -99.999214)
        day += row("2026-12-23T18:00:16Z", off(16000), "0", 40, -99.999214)
        // 2. inside the south field
        day += row("2026-12-23T18:05:00Z", on, "0", 39.99975, -99.9998) + row("2026-12-23T18:05:05Z", "SPRAY5_TICK", "0.2", 39.99975, -99.9996)
        day += row("2026-12-23T18:05:09Z", "SPRAY", "0.4", 39.99975, -99.9995) + row("2026-12-23T18:05:09Z", "SPRAY5_STOP", "0", 39.99975, -99.9995)
        day += row("2026-12-23T18:05:09Z", off(9000), "0", 39.99975, -99.9995)
        // 3. inside the south field again
        day += row("2026-12-23T18:06:00Z", on, "0", 39.99975, -99.9995) + row("2026-12-23T18:06:05Z", "SPRAY5_TICK", "0.2", 39.99975, -99.9997)
        day += row("2026-12-23T18:06:08Z", "SPRAY", "0.3", 39.99975, -99.9998) + row("2026-12-23T18:06:08Z", "SPRAY5_STOP", "0", 39.99975, -99.9998)
        day += row("2026-12-23T18:06:08Z", off(8000), "0", 39.99975, -99.9998)
        // 4. a long way from everything
        day += row("2026-12-23T18:20:00Z", on, "0", 40.01, -100) + row("2026-12-23T18:20:05Z", "SPRAY5_TICK", "0.2", 40.01, -99.9997)
        day += row("2026-12-23T18:20:08Z", "SPRAY", "0.3", 40.01, -99.9995) + row("2026-12-23T18:20:08Z", "SPRAY5_STOP", "0", 40.01, -99.9995)
        day += row("2026-12-23T18:20:08Z", off(8000), "0", 40.01, -99.9995)
        // 5. a click of the switch with nothing coming out
        day += row("2026-12-23T18:30:00Z", on, "0", 39.99975, -99.9998) + row("2026-12-23T18:30:00Z", "SPRAY", "0", 39.99975, -99.9998)
        day += row("2026-12-23T18:30:00Z", "SPRAY5_STOP", "0", 39.99975, -99.9998) + row("2026-12-23T18:30:00Z", off(300), "0", 39.99975, -99.9998)
        // Not part of any spray: a job marker, a row from before the unit knew the time, a row with no position,
        // and a line the unit was still writing.
        day += row("2026-12-23T18:31:00Z", "JOB Smith farm", "0", 39.99975, -99.9998)
        day += row("1970-01-01T00:00:09Z", "SPRAY", "0.5", 39.99975, -99.9998, powerUp: 8)
        day += row("2026-12-23T18:32:00Z", "SPRAY", "0.5", 0, 0)
        day += "2026-12-23T18:33:00Z,7,99,SPRAY,0.9"
        return day
    }

    private func book(empty: Bool = false) throws -> FieldBook {
        let book = try FieldBook()
        _ = try book.put(statusText: status(), kindsText: sources(empty: empty))
        return book
    }

    // MARK: - The count

    func testTheSpraysAreSortedTheWayTheHubsReviewSortsThem() throws {
        let tally = try book().tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertEqual(tally.clean.map { $0.start }, ["2026-12-23T18:05:00Z", "2026-12-23T18:06:00Z"], "two sprays that touched one source each")
        XCTAssertEqual(tally.clean.map { $0.sources.map { $0.name } }, [["South field"], ["South field"]])
        XCTAssertEqual(tally.clean.map { $0.gallons }, [0.4, 0.3])
        XCTAssertEqual(tally.mixed.map { $0.start }, ["2026-12-23T18:00:00Z"], "one spray that touched more than one source")
        XCTAssertEqual(tally.mixed[0].sources.map { $0.letter + " " + $0.name }, ["A North ditch", "B North field", "C Pump site"])
        XCTAssertEqual(tally.mixed[0].sources.map { $0.type }, ["polyline", "polygon", "ps"])
        XCTAssertEqual(tally.mixed[0].sources.map { $0.id }, ["D", "N", "P"])
        XCTAssertEqual(tally.mixed[0].gallons, 0.75)
        XCTAssertEqual(tally.mixed[0].end, "2026-12-23T18:00:16Z")
        XCTAssertEqual(tally.noSource, 1, "the spray a long way from everything")
        XCTAssertEqual(tally.dry, 1, "a click of the switch with nothing coming out is not a spray")
        XCTAssertFalse(tally.isEmpty)
        XCTAssertEqual(tally.cleanNames, ["South field"], "a source sprayed twice is named once")
    }

    func testEachLetterOfAQuestionHasItsPlaceOnTheMap() throws {
        // A spray about 110 ft south of the south field is asked about. Its letters, as the answer screen lists them.
        func lettered(_ id: String, _ type: String, _ letter: String) -> TallySource { TallySource(id: id, type: type, name: "", barely: false, letter: letter, color: "#1565c0") }
        let marks = try book().marks(mid: [39.9993, -99.9995], sources: [lettered("s", "polygon", "A"), lettered("D", "polyline", "B"), lettered("N", "polygon", "C"),
                                                                        lettered("P", "ps", "D"), lettered("GONE", "polygon", "E")])
        XCTAssertEqual(marks.map { $0.letter }, ["A", "B", "C", "D"], "a source \(Phone.here) does not hold gets no letter; the others do, whatever case the id is written in")
        XCTAssertEqual(marks.map { $0.closed }, [true, false, true, false])
        XCTAssertEqual(marks.map { $0.outline.count }, [5, 2, 5, 0], "a field and a line are outlined; a point is only its letter")
        // A field's letter stands INSIDE it (two fields that share an edge must not share a letter).
        XCTAssertGreaterThan(marks[0].at.latitude, 39.9996978021978)
        XCTAssertLessThan(marks[0].at.latitude, 39.99997252747253)
        XCTAssertGreaterThan(marks[2].at.latitude, 40.00002747252747)
        // A line's letter stands on the line, at the place nearest the spray; a point's on the point.
        XCTAssertEqual(marks[1].at.latitude, 40.00001373626374, accuracy: 0.0000001)
        XCTAssertEqual(marks[1].at.longitude, -99.9995, accuracy: 0.0000001)
        XCTAssertEqual(marks[3].at.latitude, 40.00004120879121, accuracy: 0.0000001)
        XCTAssertEqual(marks[3].at.longitude, -99.999642577434, accuracy: 0.0000001)
        XCTAssertTrue(try book().marks(mid: [], sources: [lettered("N", "polygon", "A")]).isEmpty)
        XCTAssertTrue(try book().marks(mid: [39.9993, -99.9995], sources: []).isEmpty)
    }

    func testOnlyTheRowsTheHubsReviewIsHandedAreCounted() throws {
        // 30 lines after the column names. Left out: the job marker, the row from before the unit knew the time,
        // the row with no position, and the line that was still being written.
        XCTAssertEqual(try book().tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up").rows, 26)
    }

    func testEveryRealSprayHasASwathToDraw() throws {
        let tally = try book().tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertEqual(tally.swaths.map { $0.start }, ["2026-12-23T18:00:00Z", "2026-12-23T18:05:00Z", "2026-12-23T18:06:00Z", "2026-12-23T18:20:00Z"])
        XCTAssertEqual(tally.swaths.map { $0.kind }, ["mixed", "clean", "clean", "none"], "the dry click has no swath; the far spray has one")
        for swath in tally.swaths {
            XCTAssertFalse(swath.pieces.isEmpty)
            for piece in swath.pieces {
                XCTAssertGreaterThanOrEqual(piece.points.count, 3)
                XCTAssertEqual(piece.type, "BTI", "valve 1")
                XCTAssertEqual(piece.color, "#ffff00", "the Hub's own colour for valve 1")
            }
        }
        // The first spray ran east along latitude 40 spraying left: its swath is north of the path, about 25 ft deep.
        let lats = tally.swaths[0].pieces.flatMap { $0.points }.map { $0.latitude }
        XCTAssertEqual(try XCTUnwrap(lats.min()), 40, accuracy: 0.00001)
        XCTAssertEqual(try XCTUnwrap(lats.max()), 40 + 25.0 / 364000, accuracy: 0.00001)
    }

    func testASwathIsDrawnInTheHubsColourForTheValvesThatWereOpen() throws {
        // Valve 2 has no meter, so a spray that used it counts with nothing measured. Then both valves together.
        var n = 0
        func row(_ time: String, _ action: String, _ lon: Double) -> String {
            n += 1
            return "\(time),7,\(n),\(action),0,0,60,2.560,000,39.999750,\(String(format: "%.6f", lon))\r\n"
        }
        func valve(_ relay: Int, _ state: String) -> String { "\"RELAY_TOGGLE relay=\(relay) name=\"\"Valve\"\" state=\(state) side=L reach=25\"" }
        var day = row("2026-12-23T19:00:00Z", valve(2, "ON"), -99.9998) + row("2026-12-23T19:00:05Z", "SPRAY5_TICK", -99.9996) + row("2026-12-23T19:00:09Z", valve(2, "OFF"), -99.9995)
        day += row("2026-12-23T19:10:00Z", valve(1, "ON"), -99.9998) + row("2026-12-23T19:10:00Z", valve(2, "ON"), -99.9998) + row("2026-12-23T19:10:05Z", "SPRAY5_TICK", -99.9996)
        day += row("2026-12-23T19:10:09Z", valve(1, "OFF"), -99.9995) + row("2026-12-23T19:10:09Z", valve(2, "OFF"), -99.9995)
        let tally = try book().tally(texts: [day], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertEqual(tally.swaths.map { Set($0.pieces.map { $0.type }) }, [["OIL"], ["BTI_OIL"]])
        XCTAssertEqual(tally.swaths.map { Set($0.pieces.map { $0.color }) }, [["#0066ff"], ["#9932cc"]], "blue for valve 2, purple for both, as on the Hub's map")
        // Both are real sprays, and both are counted. (How many sources each touched is the Hub's own rule and is
        // not what this test is about: a valve-2 spray reaches further than the valve-1 sprays of the morning.)
        XCTAssertEqual(tally.clean.count + tally.mixed.count, 2)
        XCTAssertEqual(tally.dry, 0, "valve 2 has no meter, so nothing measured does not make it a dry click")
    }

    func testADayReadTwiceIsCountedOnce() throws {
        let once = try book().tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        let twice = try book().tally(texts: [morning(), morning()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertEqual(twice, once)
        XCTAssertEqual(twice.rows, 26)
    }

    func testWithNothingReadThereIsNothingCounted() throws {
        let made = try book()
        XCTAssertEqual(try made.tally(texts: [], serial: "A0B1C2D3E4F5", name: "HEN made up"), SprayTally())
        XCTAssertTrue(try made.tally(texts: ["timestamp_iso,header,subheader,action,gallons,ounces,psi,mix,relays,lat,lon\r\n"], serial: "A0B1C2D3E4F5", name: "HEN made up").isEmpty)
        XCTAssertTrue(try made.tally(texts: ["not a log at all"], serial: "A0B1C2D3E4F5", name: "HEN made up").isEmpty)
    }

    func testInADistrictWithNoSourcesEverySprayTouchedNoSource() throws {
        let tally = try book(empty: true).tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertTrue(tally.clean.isEmpty)
        XCTAssertTrue(tally.mixed.isEmpty)
        XCTAssertEqual(tally.noSource, 4)
        XCTAssertEqual(tally.swaths.map { $0.kind }, ["none", "none", "none", "none"])
    }

    func testTheSameSpraysAreCountedAgainWhenTheSourcesChange() throws {
        // The office removes every source: one book, handed the new sources, counts the same rows differently.
        let made = try book()
        XCTAssertEqual(try made.tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up").mixed.count, 1)
        _ = try made.put(statusText: status(), kindsText: sources(empty: true))
        XCTAssertEqual(try made.tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up").noSource, 4)
    }

    // MARK: - "What was it at?" asked before the send (App 11, Hub 429)

    /// The same made-up district, with the Hub saying how far "close by" reaches (field_status().district.source_pick_feet).
    /// nil: a Hub that does not say.
    private func book(closeBy feet: Any?) throws -> FieldBook {
        let none: [Any] = []
        var district: [String: Any] = ["name": "Made-up District"]
        if let feet = feet { district["source_pick_feet"] = feet }
        let top: [String: Any] = ["stamp": "s", "district": district, "cycles": none, "last": none]
        let book = try FieldBook()
        _ = try book.put(statusText: try text(top), kindsText: sources())
        return book
    }

    /// One more spray, later that morning: about 120 ft south of the south field. It touches nothing.
    private func southOfTheField() -> String {
        var n = 200
        func row(_ time: String, _ action: String, _ gallons: String, _ lon: Double) -> String {
            n += 1
            return "\(time),7,\(n),\(action),\(gallons),0,60,2.560,001,39.999300,\(String(format: "%.6f", lon))\r\n"
        }
        return row("2026-12-23T18:10:00Z", on, "0", -99.9998) + row("2026-12-23T18:10:05Z", "SPRAY5_TICK", "0.2", -99.9996)
            + row("2026-12-23T18:10:09Z", "SPRAY", "0.5", -99.9995) + row("2026-12-23T18:10:09Z", "SPRAY5_STOP", "0", -99.9995) + row("2026-12-23T18:10:09Z", off(9000), "0", -99.9995)
    }
    private func near(_ spray: TallySpray) -> [String]? { spray.near.map { $0.map { "\($0.letter) \($0.id) \($0.type) \(Int(($0.feet ?? -1).rounded()))" } } }

    func testASprayThatTouchedNothingIsAskedAboutBeforeTheSendOnceTheHubSaysHowCloseIsCloseBy() throws {
        let tally = try book(closeBy: 500).tally(texts: [morning(), southOfTheField()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertTrue(tally.asks)
        XCTAssertEqual(tally.none.map { $0.start }, ["2026-12-23T18:10:00Z"], "touched nothing, with sources close by: it is asked about now")
        XCTAssertEqual(tally.none[0].sources, [])
        XCTAssertEqual(tally.none[0].gallons, 0.5)
        XCTAssertEqual(near(tally.none[0]), ["A S polygon 120", "B X polyline 170", "C Q ps 190", "D D polyline 235", "E N polygon 240", "F P ps 245", "G F polygon 314"],
                       "the sources close by, nearest first, lettered across every kind, as the Hub's review lists them")
        XCTAssertEqual(tally.none[0].mid, [39.9993, -99.9995], "where the map looks when he is asked")
        XCTAssertEqual(tally.noSource, 1, "the spray a long way from everything has nothing close by: there is nothing to ask, now or later")
        XCTAssertEqual(tally.swaths.map { $0.kind }, ["mixed", "clean", "clean", "at", "none"])
        // (App 31a) That one is on the truck's day page as a grey number: when, how much, and where its number stands.
        XCTAssertEqual(tally.plain.map { $0.start }, ["2026-12-23T18:20:00Z"])
        XCTAssertEqual(tally.plain[0].gallons, 0.3)
        XCTAssertEqual(tally.plain[0].mid, [40.01, -99.9995])
        XCTAssertEqual(tally.plain[0].near, [])
        // The sprays that did touch something carry their close-by sources too: for after a No to everything.
        XCTAssertEqual(tally.clean.map { $0.start }, ["2026-12-23T18:05:00Z", "2026-12-23T18:06:00Z"])
        XCTAssertEqual(tally.clean[0].near?.map { $0.id }, ["X", "Q", "D", "N", "P", "F"], "never the source it touched")
        XCTAssertEqual(tally.mixed[0].near?.map { $0.id }, ["S", "Q", "X", "F"])
    }

    func testCloseByReachesOnlyAsFarAsTheDistrictSays() throws {
        let tally = try book(closeBy: 150).tally(texts: [morning(), southOfTheField()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertEqual(near(tally.none[0]), ["A S polygon 120"], "the ditch 170 ft away is not close by in a district that says 150")
        XCTAssertEqual(tally.noSource, 1)
    }

    func testADistrictThatNeverAsksIsNeverAsked() throws {
        // 0 is the district's own choice: "What was it at?" is never asked there, on the Hub or here.
        let tally = try book(closeBy: 0).tally(texts: [morning(), southOfTheField()], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertTrue(tally.asks, "the distance is known: it is nothing")
        XCTAssertTrue(tally.none.isEmpty)
        XCTAssertEqual(tally.noSource, 2)
        XCTAssertEqual(tally.clean[0].near, [], "nothing is close by, so a No to everything is not followed by a question")
        XCTAssertEqual(tally.plain.count, 2, "both are grey numbers on the day page")
        XCTAssertEqual(tally.swaths.map { $0.kind }, ["mixed", "clean", "clean", "none", "none"])
    }

    func testWithAHubThatDoesNotSayHowCloseItIsAskedAfterTheSendAsBefore() throws {
        for told in [nil, "far", -5, 9000] as [Any?] {
            let tally = try book(closeBy: told).tally(texts: [morning(), southOfTheField()], serial: "A0B1C2D3E4F5", name: "HEN made up")
            XCTAssertFalse(tally.asks, "\(String(describing: told)) is not a distance")
            XCTAssertTrue(tally.none.isEmpty)
            XCTAssertEqual(tally.noSource, 2, "both sprays that touched nothing wait for the Hub's own view")
            XCTAssertNil(tally.clean[0].near, "not known is not the same as nothing close by")
            XCTAssertTrue(tally.plain.isEmpty, "the Hub may still ask about them: the day page must not call them \"not on a source\"")
            XCTAssertEqual(tally.swaths.map { $0.kind }, ["mixed", "clean", "clean", "none", "none"])
        }
    }

    func testADistanceTheOfficeChangesIsUsedFromTheNextLook() throws {
        // Only the times changed, so the sources are not handed over again: the district's numbers still are.
        let made = try book(closeBy: nil)
        XCTAssertFalse(try made.setClose(districtText: text(["name": "Made-up District"] as [String: Any])), "still not told: nothing to count again")
        XCTAssertTrue(try made.setClose(districtText: text(["name": "Made-up District", "source_pick_feet": 500] as [String: Any])), "told for the first time: count again")
        XCTAssertEqual(try made.tally(texts: [morning(), southOfTheField()], serial: "A0B1C2D3E4F5", name: "HEN made up").none.count, 1)
        XCTAssertFalse(try made.setClose(districtText: text(["name": "Made-up District", "source_pick_feet": 500] as [String: Any])), "the same again: nothing to count again")
        XCTAssertTrue(try made.setClose(districtText: text(["name": "Made-up District", "source_pick_feet": 150] as [String: Any])))
        XCTAssertEqual(try made.tally(texts: [morning(), southOfTheField()], serial: "A0B1C2D3E4F5", name: "HEN made up").none[0].near?.count, 1)
        XCTAssertFalse(try made.setClose(districtText: "null"), "an answer with no district in it changes nothing")
        XCTAssertEqual(try made.tally(texts: [morning(), southOfTheField()], serial: "A0B1C2D3E4F5", name: "HEN made up").none[0].near?.count, 1)
    }

    // MARK: - The valve that is open right now (App 31f)

    /// A log of one spray with valve 1 only: the valve opened `ago` seconds ago and has not closed. Nothing is
    /// measured yet (a unit writes the gallons when the valve closes).
    private func stillOpen(_ ago: TimeInterval) -> String {
        let f = ISO8601DateFormatter()
        func at(_ seconds: TimeInterval) -> String { f.string(from: Date().addingTimeInterval(-seconds)) }
        let on = "\"RELAY_TOGGLE relay=1 name=\"\"Slide valve\"\" state=ON side=L reach=25 cal=never\""
        return "timestamp_iso,header,subheader,action,gallons,ounces,psi,mix,relays,lat,lon\r\n"
            + "\(at(ago)),7,1,\(on),0,0,60,2.560,001,39.999750,-99.999800\r\n"
            + "\(at(ago - 5)),7,2,SPRAY5_TICK,0.2,0,60,2.560,001,39.999750,-99.999600\r\n"
            + "\(at(ago - 10)),7,3,SPRAY5_TICK,0.4,0,60,2.560,001,39.999750,-99.999400\r\n"
    }

    func testTheSwathFollowsTheTruckWhileOnlyTheSlideValveIsOpen() throws {
        let made = try book()
        // Open now, newest row two seconds old: its swath is drawn, and it is not counted or asked about yet.
        let now = try made.tally(texts: [stillOpen(12)], serial: "A0B1C2D3E4F5", name: "HEN made up")
        XCTAssertEqual(now.swaths.count, 1, "it follows the truck before the valve closes")
        XCTAssertEqual(now.swaths.first?.kind, "none")
        XCTAssertEqual(now.clean.count + now.mixed.count + now.none.count + now.plain.count, 0, "nothing is asked until it closes with something measured")
        // A valve the log left open an hour ago (the unit lost power): not drawn. That is not "right now".
        XCTAssertTrue(try made.tally(texts: [stillOpen(3600)], serial: "A0B1C2D3E4F5", name: "HEN made up").swaths.isEmpty)
        // And a finished log is counted and drawn exactly as before.
        XCTAssertEqual(try made.tally(texts: [morning()], serial: "A0B1C2D3E4F5", name: "HEN made up").swaths.count, 4)
    }

    // MARK: - The words of the count

    func testTheWordsOfTheCount() {
        XCTAssertEqual(UnitStrip.names(["Field 11"]), "Field 11")
        XCTAssertEqual(UnitStrip.names(["Field 11", "Field 12", "North ditch"]), "Field 11, Field 12, North ditch")
        XCTAssertEqual(UnitStrip.names(["Field 11", "Field 12", "North ditch", "Pump", "Field 9"]), "Field 11, Field 12 and 3 more")
        XCTAssertEqual(UnitStrip.names([]), "")
    }

    // MARK: - Reading a unit's new rows, piece by piece

    func testOnlyWholeLinesAreKept() {
        XCTAssertEqual(UnitWatch.wholeLines(Data("one\r\ntwo\r\nthr".utf8)), Data("one\r\ntwo\r\n".utf8))
        XCTAssertEqual(UnitWatch.wholeLines(Data("one\r\n".utf8)), Data("one\r\n".utf8))
        XCTAssertEqual(UnitWatch.wholeLines(Data("a line still being written".utf8)), Data())
        XCTAssertEqual(UnitWatch.wholeLines(Data()), Data())
    }

    func testAUnitsAnswerIsReadFromItsHeaders() {
        let piece = UnitWatch.piece(headers: ["X-Track-Day": "2026-12-23", "X-Track-Size": "5120", "X-Track-Next": "5120", "X-Track-Reset": "0"], data: Data("x".utf8))
        XCTAssertEqual(piece, TrackPiece(day: "2026-12-23", size: 5120, reset: false, data: Data("x".utf8)))
        XCTAssertEqual(UnitWatch.piece(headers: ["x-track-day": "2026-12-23", "x-track-size": "0", "x-track-reset": "1"], data: Data())?.reset, true, "whatever case the names arrive in")
        XCTAssertNil(UnitWatch.piece(headers: ["Content-Type": "text/html"], data: Data("<html>".utf8)), "something else at that address is not a unit")
        XCTAssertNil(UnitWatch.piece(headers: ["X-Track-Day": "2026-12-23", "X-Track-Size": "lots"], data: Data()))
    }

    func testWhereTheNextReadStarts() {
        let mark = WatchMark(day: "2026-12-23", offset: 100, name: "HEN made up")
        func piece(_ day: String, _ text: String, reset: Bool = false) -> TrackPiece { TrackPiece(day: day, size: 9999, reset: reset, data: Data(text.utf8)) }

        // The same day, read on from where it was: what is kept is added, and a line still being written is left.
        var step = UnitWatch.step(mark: mark, piece: piece("2026-12-23", "row a\r\nrow b\r\nro"), asked: 100)
        XCTAssertFalse(step.fresh)
        XCTAssertEqual(step.keep, Data("row a\r\nrow b\r\n".utf8))
        XCTAssertEqual(step.next, 114)

        // Nothing new.
        step = UnitWatch.step(mark: mark, piece: piece("2026-12-23", ""), asked: 100)
        XCTAssertFalse(step.fresh)
        XCTAssertEqual(step.keep, Data())
        XCTAssertEqual(step.next, 100)

        // A unit never read before, a new day, and a unit that started its file again: read from the top.
        for from in [UnitWatch.step(mark: nil, piece: piece("2026-12-23", "row a\r\n"), asked: 0),
                     UnitWatch.step(mark: mark, piece: piece("2026-12-24", "row a\r\n"), asked: 0),
                     UnitWatch.step(mark: mark, piece: piece("2026-12-23", "row a\r\n", reset: true), asked: 100)] {
            XCTAssertTrue(from.fresh)
            XCTAssertEqual(from.keep, Data("row a\r\n".utf8))
            XCTAssertEqual(from.next, 7)
        }
    }

    func testWhatWasReadIsKeptOnTheiPadByUnitAndByDay() {
        let watch = UnitWatch(shelf: "test-" + UUID().uuidString)
        defer { watch.empty() }
        XCTAssertNil(watch.mark("A0B1C2D3E4F5"))
        XCTAssertEqual(watch.texts("A0B1C2D3E4F5"), [])

        XCTAssertTrue(watch.keep("A0B1C2D3E4F5", name: "HEN made up", day: "2026-12-23", lines: Data("row a\r\n".utf8), fresh: true, next: 7))
        XCTAssertTrue(watch.keep("A0B1C2D3E4F5", name: "HEN made up", day: "2026-12-23", lines: Data("row b\r\n".utf8), fresh: false, next: 14))
        XCTAssertEqual(watch.texts("A0B1C2D3E4F5"), ["row a\r\nrow b\r\n"], "added to, in the order read")
        XCTAssertEqual(watch.mark("A0B1C2D3E4F5"), WatchMark(day: "2026-12-23", offset: 14, name: "HEN made up"))

        // The next day starts its own file; the day before is still there.
        XCTAssertTrue(watch.keep("A0B1C2D3E4F5", name: "HEN made up", day: "2026-12-24", lines: Data("row c\r\n".utf8), fresh: true, next: 7))
        XCTAssertEqual(watch.texts("A0B1C2D3E4F5"), ["row a\r\nrow b\r\n", "row c\r\n"], "oldest day first")

        // A unit that started a day's file again: what was kept of that day is replaced, not added to.
        XCTAssertTrue(watch.keep("A0B1C2D3E4F5", name: "HEN made up", day: "2026-12-24", lines: Data("row d\r\n".utf8), fresh: true, next: 7))
        XCTAssertEqual(watch.texts("A0B1C2D3E4F5"), ["row a\r\nrow b\r\n", "row d\r\n"])

        // Another unit's rows are its own.
        XCTAssertEqual(watch.texts("FFFFFFFFFFFF"), [])

        // Only the newest few days are kept.
        for day in ["2026-12-25", "2026-12-26", "2026-12-27"] {
            XCTAssertTrue(watch.keep("A0B1C2D3E4F5", name: "HEN made up", day: day, lines: Data((day + "\r\n").utf8), fresh: true, next: 12))
        }
        XCTAssertEqual(watch.texts("A0B1C2D3E4F5"), ["2026-12-25\r\n", "2026-12-26\r\n", "2026-12-27\r\n"])
    }
}
