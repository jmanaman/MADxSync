//
//  HubReviewTests.swift
//  MADxSyncTests
//
//  WHAT HE SAID GOES TO THE HUB, AND THE HUB DECIDES (App 7).
//
//  What the Hub's upload function hands over for "review_data" is made up here
//  (positions near 40,-100, made-up names and ids), in the Hub's own shape and
//  with the Hub's own way of writing a time. The Hub's review file, inside the
//  app, sorts it. The same data run through the same Hub files outside the app
//  (Node) gave the answers these tests expect.
//
//  Nothing here talks to a Hub.
//
//  Added Dec 23 2026 with App 7.
//

import XCTest
import Foundation
import CoreLocation
import CoreGraphics
@testable import MADxSync

@MainActor
final class HubReviewTests: XCTestCase {

    // MARK: - What the Hub hands over (made up)

    private func box(_ id: String, _ name: String, _ south: Double, _ west: Double, _ north: Double, _ east: Double) -> [String: Any] {
        let points: [[Double]] = [[south, west], [south, east], [north, east], [north, west], [south, west]]
        return ["id": id, "name": name, "points": points]
    }

    /// Four sprays: one across a ditch, a field and a point site (18:00), one inside the south field (18:05),
    /// one about 120 ft south of the south field, touching nothing (18:10), and one a long way from everything
    /// (18:20). `answers`: what the Hub already holds an answer for. `pickFeet`: the district's own distance
    /// for "What was it at?" (0: it has switched the question off).
    private func handedOver(answers: [[String: Any]] = [], pickFeet: Int = 500) throws -> Data {
        let ditchPath: [[Double]] = [[40.00001373626374, -99.9999285154868], [40.00001373626374, -99.9993566393812]]
        let fields: [[String: Any]] = [box("N", "North field", 40.00002747252747, -100, 40.0003021978022, -99.999285154868),
                                       box("S", "South field", 39.9996978021978, -100, 39.99997252747253, -99.999285154868)]
        let lines: [[String: Any]] = [["id": "D", "name": "North ditch", "points": ditchPath]]
        let sites: [[String: Any]] = [["id": "P", "name": "Pump site", "lat": 40.00004120879121, "lon": -99.999642577434]]
        let sources: [String: Any] = ["fields": fields, "polylines": lines, "pointSites": sites]
        var n = 0
        func row(_ time: String, _ action: String, _ gallons: Double, _ lat: Double, _ lon: Double) -> [String: Any] {
            n += 1
            return ["id": "A0B1C2D3E4F5:7:\(n)", "truck_id": "HEN made up", "timestamp_iso": "2026-12-23T\(time)+00:00", "action": action,
                    "gallons": gallons, "ounces": 0, "lat": lat, "lon": lon, "power_up": 7, "row_no": n, "estimate": false]
        }
        let on = "RELAY_TOGGLE relay=1 name=\"Slide valve\" state=ON side=L reach=25 cal=never"
        func off(_ ms: Int) -> String { "RELAY_TOGGLE relay=1 name=\"Slide valve\" state=OFF dur_ms=\(ms)" }
        let rows: [[String: Any]] = [
            row("18:00:00", on, 0, 40, -100), row("18:00:05", "SPRAY5_TICK", 0, 40, -99.99975), row("18:00:10", "SPRAY5_TICK", 0, 40, -99.9995),
            row("18:00:15", "SPRAY5_TICK", 0, 40, -99.99925), row("18:00:16", "SPRAY", 0.75, 40, -99.999214), row("18:00:16", "SPRAY5_STOP", 0, 40, -99.999214),
            row("18:00:16", off(16000), 0, 40, -99.999214),
            row("18:05:00", on, 0, 39.99975, -99.9998), row("18:05:05", "SPRAY5_TICK", 0, 39.99975, -99.9996), row("18:05:09", "SPRAY", 0.4, 39.99975, -99.9995),
            row("18:05:09", "SPRAY5_STOP", 0, 39.99975, -99.9995), row("18:05:09", off(9000), 0, 39.99975, -99.9995),
            row("18:10:00", on, 0, 39.9993, -99.9998), row("18:10:05", "SPRAY5_TICK", 0, 39.9993, -99.9996), row("18:10:09", "SPRAY", 0.5, 39.9993, -99.9995),
            row("18:10:09", "SPRAY5_STOP", 0, 39.9993, -99.9995), row("18:10:09", off(9000), 0, 39.9993, -99.9995),
            row("18:20:00", on, 0, 40.01, -100), row("18:20:05", "SPRAY5_TICK", 0, 40.01, -99.9997), row("18:20:08", "SPRAY", 0.3, 40.01, -99.9995),
            row("18:20:08", "SPRAY5_STOP", 0, 40.01, -99.9995), row("18:20:08", off(8000), 0, 40.01, -99.9995)
        ]
        let none: [Any] = []
        let top: [String: Any] = ["ok": true, "rows": rows, "sources": sources, "answers": answers, "taps": none, "source_pick_feet": pickFeet, "more": false,
                                  "map": "0123456789abcdef0123456789abcdef", "new_from": "2026-12-23T18:00:00.000Z", "new_to": "2026-12-23T18:20:08.000Z"]
        return try JSONSerialization.data(withJSONObject: top)
    }

    /// picks: "What was it at?": the sources he put the spray on (empty: "Not at a source"; nil: not asked).
    private func said(_ start: String, _ sources: [(String, String, Bool)], picks: [(String, String)]? = nil) -> SprayAnswer {
        SprayAnswer(start: start, end: "", gallons: 0, said: sources.map { SaidSource(id: $0.0, type: $0.1, name: "", treated: $0.2) }, at: 0,
                    picks: picks.map { list in list.map { SaidSource(id: $0.0, type: $0.1, name: "", treated: true) } })
    }

    // MARK: - The Hub's view, sorted by the Hub's own file

    func testTheHubsViewIsSortedByTheHubsOwnReview() throws {
        let plan = try FieldBook().hubPlan(try handedOver())
        XCTAssertEqual(plan.clean.map { $0.start }, ["2026-12-23T18:05:00+00:00"], "as the Hub writes the time")
        XCTAssertEqual(plan.clean.first?.sources.map { $0.id }, ["S"])
        XCTAssertEqual(plan.clean.first?.gallons, 0.4)
        XCTAssertEqual(plan.mixed.map { $0.start }, ["2026-12-23T18:00:00+00:00"])
        XCTAssertEqual(plan.mixed.first?.sources.map { $0.letter + " " + $0.name }, ["A North ditch", "B North field", "C Pump site"])
        XCTAssertEqual(plan.mixed.first?.mid, [40, -99.99925], "half way along the truck's path: where the map looks")
        XCTAssertEqual(plan.toMs, 1_798_050_008_000, "the view reaches to the unit's newest row at the Hub")
        XCTAssertFalse(plan.more)
        XCTAssertEqual(plan.settled, "2026-12-23T18:00:00.000Z", "settled back to the oldest spray still waiting")
        XCTAssertEqual(plan.map, "0123456789abcdef0123456789abcdef")
    }

    func testASprayTheHubAlreadyHoldsAnAnswerForIsNotAskedAbout() throws {
        let held: [[String: Any]] = [["spray_start": "2026-12-23T18:05:00+00:00", "source_id": "S", "source_type": "polygon", "treated": true],
                                     ["spray_start": "2026-12-23T18:00:00+00:00", "source_id": "N", "source_type": "polygon", "treated": true],
                                     ["spray_start": "2026-12-23T18:10:00+00:00", "source_id": "S", "source_type": "polygon", "treated": false]]
        let plan = try FieldBook().hubPlan(try handedOver(answers: held))
        XCTAssertTrue(plan.clean.isEmpty)
        XCTAssertTrue(plan.mixed.isEmpty)
        XCTAssertTrue(plan.none.isEmpty)
        XCTAssertEqual(plan.settled, "2026-12-23T18:20:08.000Z", "nothing waiting: settled to the end of what was handed over")
    }

    func testAHubThatHoldsNoSprayOfTheUnitReachesNothing() throws {
        let nothing = Data(#"{"ok":true,"new_from":null,"new_to":null,"rows":[],"sources":{"fields":[],"polylines":[],"pointSites":[]},"answers":[],"more":false}"#.utf8)
        let plan = try FieldBook().hubPlan(nothing)
        XCTAssertNil(plan.toMs)
        XCTAssertTrue(plan.clean.isEmpty && plan.mixed.isEmpty)
        XCTAssertEqual(plan.settled, "")
    }

    // MARK: - "What was it at?" (App 8)

    func testASprayThatTouchedNothingIsAskedAboutWhenSourcesAreCloseBy() throws {
        let plan = try FieldBook().hubPlan(try handedOver())
        XCTAssertEqual(plan.none.map { $0.start }, ["2026-12-23T18:10:00+00:00"], "the one a long way from everything is not asked about")
        let spray = try XCTUnwrap(plan.none.first)
        XCTAssertTrue(spray.sources.isEmpty)
        // Nearest first, lettered across every kind, as the Hub's one page lists them.
        XCTAssertEqual((spray.near ?? []).map { "\($0.letter) \($0.id) \($0.type) \(Int(($0.feet ?? 0).rounded()))" }, ["A S polygon 120", "B D polyline 235", "C N polygon 240", "D P ps 245"])
        XCTAssertEqual(spray.mid, [39.9993, -99.9995])
        // (App 31e) Every spray of the Hub's view carries its swath as the Hub worked it out: the truck's day page draws
        // it on an iPad that never read that spray off the truck.
        XCTAssertEqual(spray.band?.map { $0.color }, ["#ffff00", "#ffff00"])
        XCTAssertEqual(spray.band?.map { $0.points.count }, [4, 4])
        XCTAssertEqual(spray.band?.first?.points.first, [39.9993, -99.9998])
        XCTAssertEqual(plan.clean.first?.band?.count, 2)
        XCTAssertEqual(plan.mixed.first?.band?.count, 4)
        // A spray that touched a source also carries what is close by, for when he says No to all it touched.
        XCTAssertEqual((plan.clean.first?.near ?? []).map { $0.id }, ["D", "N", "P"])
    }

    func testADistrictThatSwitchedTheQuestionOffIsNeverAskedIt() throws {
        let plan = try FieldBook().hubPlan(try handedOver(pickFeet: 0))
        XCTAssertTrue(plan.none.isEmpty)
        XCTAssertEqual(plan.clean.first?.near, [])
    }

    func testAMistakeGoesAsHisNosWithTheMarkOrAsTheMarkAlone() throws {
        let book = try FieldBook()
        // (App 45; Hub 459.) The Hub says which sprays it holds a mistake mark for: the moment each began.
        var top = try XCTUnwrap(try JSONSerialization.jsonObject(with: try handedOver()) as? [String: Any])
        top["mistakes"] = ["2026-12-23T18:20:00+00:00", "junk"]
        var plan = try book.hubPlan(try JSONSerialization.data(withJSONObject: top))
        XCTAssertEqual(plan.mistakes, [try XCTUnwrap(Answers.ms("2026-12-23T18:20:00Z"))])
        plan = try book.hubPlan(try handedOver())
        XCTAssertEqual(plan.mistakes, [], "a Hub that does not say: none")
        func wrong(_ start: String, _ sources: [(String, String, Bool)], picks: [(String, String)]? = nil, end: String = "") -> SprayAnswer {
            let one = said(start, sources, picks: picks)
            return SprayAnswer(start: one.start, end: end, gallons: 0, said: one.said, at: 0, picks: one.picks, mistake: true)
        }
        // A spray that touched the south field: his No carries the mark.
        var built = try book.hubAnswers([wrong("2026-12-23T18:05:00Z", [("S", "polygon", false)], picks: [])])
        var one = try XCTUnwrap(built.groups.first)
        XCTAssertEqual(one.map { ($0["source_id"] as? String ?? "") + ((($0["treated"] as? Bool) ?? true) ? " yes" : " no") + ((($0["mistake"] as? Bool) ?? false) ? " mistake" : "") }, ["S no mistake"])
        // A spray that touched nothing, with sources close by: "Not at a source", and every No carries the mark.
        built = try book.hubAnswers([wrong("2026-12-23T18:10:00Z", [], picks: [])])
        one = try XCTUnwrap(built.groups.first)
        XCTAssertEqual(one.count, 4)
        XCTAssertTrue(one.allSatisfy { ($0["treated"] as? Bool) == false && ($0["mistake"] as? Bool) == true })
        // A spray the Hub asks nothing about: THE MARK ALONE, naming no source, with when the spray began and ended.
        built = try book.hubAnswers([wrong("2026-12-23T18:20:00Z", [], end: "2026-12-23T18:20:08Z")])
        XCTAssertEqual(built.sent, ["2026-12-23T18:20:00Z"])
        XCTAssertEqual(built.not, [])
        one = try XCTUnwrap(built.groups.first)
        XCTAssertEqual(one.count, 1)
        XCTAssertEqual(Set(one[0].keys), ["spray_start", "spray_end", "mistake"])
        XCTAssertEqual(one[0]["spray_end"] as? String, "2026-12-23T18:20:08Z")
        XCTAssertEqual(one[0]["mistake"] as? Bool, true)
        // The same with no mark says nothing to the Hub, as before.
        built = try book.hubAnswers([said("2026-12-23T18:20:00Z", [])])
        XCTAssertEqual(built.groups.count, 0)
        XCTAssertEqual(built.not, ["2026-12-23T18:20:00Z"])
        // A YES is never a mistake: the Yes goes, and no mark with it.
        built = try book.hubAnswers([wrong("2026-12-23T18:05:00Z", [("S", "polygon", true)])])
        one = try XCTUnwrap(built.groups.first)
        XCTAssertEqual(one[0]["treated"] as? Bool, true)
        XCTAssertNil(one[0]["mistake"])
    }

    func testHisPicksAreBuiltAsTheHubsOwnReviewBuildsThem() throws {
        let book = try FieldBook()
        _ = try book.hubPlan(try handedOver())
        // He put the spray that touched nothing on the south field.
        var built = try book.hubAnswers([said("2026-12-23T18:10:00Z", [], picks: [("S", "polygon")])])
        XCTAssertEqual(built.sent, ["2026-12-23T18:10:00Z"])
        var one = try XCTUnwrap(built.groups.first)
        XCTAssertEqual(one.count, 1)
        XCTAssertEqual(one[0]["source_id"] as? String, "S")
        XCTAssertEqual(one[0]["treated"] as? Bool, true)
        XCTAssertEqual(one[0]["picked"] as? Bool, true, "marked as put there by him: the spray did not touch it")
        // "Not at a source": his No for every source the HUB'S view shows close by, so the Hub knows it is answered.
        built = try book.hubAnswers([said("2026-12-23T18:10:00Z", [], picks: [])])
        one = try XCTUnwrap(built.groups.first)
        XCTAssertEqual(one.map { ($0["source_id"] as? String ?? "") + ((($0["treated"] as? Bool) ?? true) ? " yes" : " no") }, ["S no", "D no", "N no", "P no"])
        XCTAssertTrue(one.allSatisfy { ($0["picked"] as? Bool) == true })
        // No to what it touched, then put on the ditch close by: his No stands, and the ditch is a Yes he picked.
        built = try book.hubAnswers([said("2026-12-23T18:05:00Z", [("S", "polygon", false)], picks: [("D", "polyline")])])
        one = try XCTUnwrap(built.groups.first)
        XCTAssertEqual(one.map { ($0["source_id"] as? String ?? "") + ((($0["treated"] as? Bool) ?? false) ? " yes" : " no") + ((($0["picked"] as? Bool) ?? false) ? " picked" : "") }, ["S no", "D yes picked"])
        // No to what it touched, and "Not at a source": only his No goes.
        built = try book.hubAnswers([said("2026-12-23T18:05:00Z", [("S", "polygon", false)], picks: [])])
        XCTAssertEqual(built.groups.first?.count, 1)
    }

    func testNothingIsBuiltForAPickTheHubWouldNotOffer() throws {
        let book = try FieldBook()
        _ = try book.hubPlan(try handedOver())
        let built = try book.hubAnswers([
            said("2026-12-23T18:10:00Z", []),                                                    // touched nothing, and he was never asked what it was at
            said("2026-12-23T18:10:00Z", [], picks: [("ZZ", "polygon")]),                        // not a source the Hub's view shows close by
            said("2026-12-23T18:10:00Z", [], picks: [("S", "polygon"), ("S", "polygon")]),       // the same source twice
            said("2026-12-23T18:05:00Z", [("S", "polygon", true)], picks: [("D", "polyline")]),  // Yes to what it touched AND put somewhere else
            said("2026-12-23T18:05:00Z", [("S", "polygon", false)], picks: [("S", "polygon")])   // put on the very source he said No to
        ])
        XCTAssertTrue(built.groups.isEmpty)
        XCTAssertEqual(built.not.count, 5)
    }

    func testASprayToPlaceIsInTheCountUntilHeSaysWhatItWasAt() throws {
        let f = source("F", "Field"), d = TallySource(id: "D", type: "polyline", name: "Ditch", barely: false, letter: "A", color: "", feet: 80)
        var touchedNothing = spray("2026-12-23T18:10:00+00:00", [])
        touchedNothing.near = [d]
        var onField = spray("2026-12-23T18:05:00+00:00", [f])
        onField.near = [d]
        let hub = HubView(upload: "u1", toMs: try XCTUnwrap(Answers.ms("2026-12-23T18:20:00Z")), clean: [onField], mixed: [], none: [touchedNothing], more: false, at: 0)
        let empty = SprayTally()
        // Nothing answered: one to answer, one to place.
        var sorted = Answers.sort(empty, [], hub: hub)
        XCTAssertEqual(sorted.open.clean.count, 1)
        XCTAssertEqual(sorted.open.none.map { $0.start }, ["2026-12-23T18:10:00+00:00"])
        // He says No for the field. That is kept, but NOT ready to go: with a source close by, "What was it at?" follows.
        let no = Answers.said(groups: Answers.groups([onField]), no: [Answers.groups([onField])[0].id], now: now)
        sorted = Answers.sort(empty, no, hub: hub)
        XCTAssertTrue(sorted.open.clean.isEmpty)
        XCTAssertEqual(sorted.open.none.map { $0.start }, ["2026-12-23T18:05:00+00:00", "2026-12-23T18:10:00+00:00"], "both to place now, oldest first")
        XCTAssertEqual(sorted.held, [Answers.moment("2026-12-23T18:05:00Z")])
        XCTAssertEqual(Answers.held(no, sprays: hub.clean), sorted.held)
        // He puts it on the ditch: answered, and ready.
        let placed = Answers.said(at: onField, put: ["D"], now: now)
        XCTAssertEqual(placed.said, [SaidSource(id: "F", type: "polygon", name: "Field", treated: false)], "his No stands")
        XCTAssertEqual(placed.picks, [SaidSource(id: "D", type: "polyline", name: "Ditch", treated: true)])
        sorted = Answers.sort(empty, [placed], hub: hub)
        XCTAssertTrue(sorted.held.isEmpty)
        XCTAssertEqual(sorted.open.none.count, 1)
        // "Not at a source" for the one that touched nothing: answered.
        let nowhere = Answers.said(at: touchedNothing, put: [], now: now)
        XCTAssertEqual(nowhere.picks, [])
        XCTAssertTrue(nowhere.said.isEmpty)
        sorted = Answers.sort(empty, [placed, nowhere], hub: hub)
        XCTAssertTrue(sorted.open.none.isEmpty)
        XCTAssertEqual(sorted.stand.count, 2)
        XCTAssertEqual(AnsweredSheet.lines(placed).map { ($0.yes ? "Yes " : "No ") + $0.words }, ["No Field", "Yes Ditch \u{00B7} you put it there"])
        XCTAssertEqual(AnsweredSheet.lines(nowhere).map { ($0.yes ? "Yes " : "No ") + $0.words }, ["No Not at a source"])
    }

    func testAPickThatIsNoLongerCloseByIsDropped() throws {
        let d = TallySource(id: "D", type: "polyline", name: "Ditch", barely: false, letter: "A", color: "", feet: 80)
        var touchedNothing = spray("2026-12-23T18:10:00+00:00", [])
        touchedNothing.near = [d]
        let placed = Answers.said(at: touchedNothing, put: ["D"], now: now)
        touchedNothing.near = [TallySource(id: "E", type: "polyline", name: "Other ditch", barely: false, letter: "A", color: "", feet: 90)]
        let hub = HubView(upload: "u1", toMs: try XCTUnwrap(Answers.ms("2026-12-23T18:20:00Z")), clean: [], mixed: [], none: [touchedNothing], more: false, at: 0)
        let sorted = Answers.sort(SprayTally(), [placed], hub: hub)
        XCTAssertEqual(sorted.stale, [placed.start])
        XCTAssertEqual(sorted.open.none.count, 1, "asked again, as it now stands")
    }

    func testASprayHeSaidNoToWithNothingCloseByIsJustANo() throws {
        let f = source("F", "Field")
        var onField = spray("2026-12-23T18:05:00+00:00", [f])
        onField.near = []
        let hub = HubView(upload: "u1", toMs: try XCTUnwrap(Answers.ms("2026-12-23T18:20:00Z")), clean: [onField], mixed: [], none: [], more: false, at: 0)
        let no = Answers.said(groups: Answers.groups([onField]), no: [Answers.groups([onField])[0].id], now: now)
        let sorted = Answers.sort(SprayTally(), no, hub: hub)
        XCTAssertTrue(sorted.held.isEmpty)
        XCTAssertTrue(sorted.open.none.isEmpty)
        XCTAssertEqual(sorted.stand.count, 1)
    }

    func testATapOnTheMapFindsTheLetterOrItsField() {
        func mark(_ letter: String, _ south: Double, _ west: Double, closed: Bool = true) -> MapMark {
            let ring = [CLLocationCoordinate2D(latitude: south, longitude: west), CLLocationCoordinate2D(latitude: south, longitude: west + 0.001),
                        CLLocationCoordinate2D(latitude: south + 0.001, longitude: west + 0.001), CLLocationCoordinate2D(latitude: south + 0.001, longitude: west)]
            return MapMark(letter: letter, color: "", at: CLLocationCoordinate2D(latitude: south + 0.0005, longitude: west + 0.0005), outline: ring, closed: closed)
        }
        let marks = [mark("A", 40, -100), mark("B", 40, -99.998), mark("C", 40.002, -100, closed: false)]
        let spots = [CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 100), CGPoint(x: 100, y: 300)]
        let nowhere = CLLocationCoordinate2D(latitude: 41, longitude: -100)
        typealias Map = SourceMap.Coordinator
        // On a letter, or a finger's width from it.
        XCTAssertEqual(Map.letter(at: CGPoint(x: 110, y: 95), place: nowhere, marks: marks, spots: spots), "A")
        XCTAssertEqual(Map.letter(at: CGPoint(x: 100, y: 325), place: nowhere, marks: marks, spots: spots), "C")
        // Between two letters: the nearer one.
        XCTAssertEqual(Map.letter(at: CGPoint(x: 290, y: 120), place: nowhere, marks: marks, spots: spots), "B")
        // Away from every letter but inside a field: that field's letter.
        XCTAssertEqual(Map.letter(at: CGPoint(x: 500, y: 500), place: CLLocationCoordinate2D(latitude: 40.0002, longitude: -99.9975), marks: marks, spots: spots), "B")
        // A line has no inside; and open ground is nothing.
        XCTAssertNil(Map.letter(at: CGPoint(x: 500, y: 500), place: CLLocationCoordinate2D(latitude: 40.0025, longitude: -99.9995), marks: marks, spots: spots))
        XCTAssertNil(Map.letter(at: CGPoint(x: 500, y: 500), place: nowhere, marks: marks, spots: spots))
    }

    // MARK: - Only where the Hub sees the very same sources

    func testAnswersAreBuiltOnlyWhereTheHubSeesTheVerySameSources() throws {
        let book = try FieldBook()
        _ = try book.hubPlan(try handedOver())
        let built = try book.hubAnswers([
            said("2026-12-23T18:05:00Z", [("S", "polygon", true)]),                                               // the same: sent
            said("2026-12-23T18:00:00Z", [("N", "polygon", true), ("D", "polyline", false), ("P", "ps", false)]),   // the same three, in another order: sent
            said("2026-12-23T18:20:00Z", [("S", "polygon", true)]),                                               // by the Hub's rows it touched nothing
            said("2026-12-23T19:00:00Z", [("S", "polygon", true)])                                                // no such spray at the Hub
        ])
        XCTAssertEqual(built.sent, ["2026-12-23T18:05:00Z", "2026-12-23T18:00:00Z"])
        XCTAssertEqual(built.not, ["2026-12-23T18:20:00Z", "2026-12-23T19:00:00Z"])
        XCTAssertEqual(built.groups.count, 2)
        // In the shape the upload function saves, with the HUB'S times and the Hub's own word for the valves.
        let one = try XCTUnwrap(built.groups.first?.first)
        XCTAssertEqual(one["spray_start"] as? String, "2026-12-23T18:05:00+00:00")
        XCTAssertEqual(one["spray_end"] as? String, "2026-12-23T18:05:09+00:00")
        XCTAssertEqual(one["source_id"] as? String, "S")
        XCTAssertEqual(one["source_type"] as? String, "polygon")
        XCTAssertEqual(one["treated"] as? Bool, true)
        XCTAssertEqual(one["valves"] as? String, "1")
        let three = try XCTUnwrap(built.groups.last)
        XCTAssertEqual(three.map { ($0["source_id"] as? String ?? "") + ((($0["treated"] as? Bool) ?? false) ? " yes" : " no") }, ["D no", "N yes", "P no"], "each source gets what HE said for it")
    }

    func testNothingIsBuiltForASprayTheHubSeesDifferently() throws {
        let book = try FieldBook()
        _ = try book.hubPlan(try handedOver())
        // He answered for another source than the Hub sees; for one of three; and for the same source twice.
        let built = try book.hubAnswers([
            said("2026-12-23T18:05:00Z", [("N", "polygon", true)]),
            said("2026-12-23T18:00:00Z", [("N", "polygon", true)]),
            said("2026-12-23T18:00:00Z", [("N", "polygon", true), ("N", "polygon", true), ("N", "polygon", true)])
        ])
        XCTAssertTrue(built.groups.isEmpty, "the app says nothing to the Hub about them")
        XCTAssertEqual(built.not.count, 3)
    }

    func testNothingIsBuiltForASprayTheHubAlreadyHoldsAnAnswerFor() throws {
        let book = try FieldBook()
        let held: [[String: Any]] = [["spray_start": "2026-12-23T18:05:00+00:00", "source_id": "S", "source_type": "polygon", "treated": false]]
        _ = try book.hubPlan(try handedOver(answers: held))
        let built = try book.hubAnswers([said("2026-12-23T18:05:00Z", [("S", "polygon", true)])])
        XCTAssertTrue(built.groups.isEmpty, "what the Hub holds is not overwritten from the iPad")
        XCTAssertEqual(built.not, ["2026-12-23T18:05:00Z"])
    }

    // MARK: - Once the Hub holds a spray, the Hub's view of it is the one counted

    private func source(_ id: String, _ name: String, type: String = "polygon") -> TallySource {
        TallySource(id: id, type: type, name: name, barely: false, letter: "", color: "")
    }
    private func spray(_ start: String, _ sources: [TallySource]) -> TallySpray { TallySpray(start: start, end: start, gallons: 1, sources: sources) }
    private func view(to: String, clean: [TallySpray] = [], mixed: [TallySpray] = [], none: [TallySpray] = [], more: Bool = false, upload: String = "u1") throws -> HubView {
        HubView(upload: upload, toMs: try XCTUnwrap(Answers.ms(to)), clean: clean, mixed: mixed, none: none, more: more, at: 0)
    }

    func testTheSameMomentIsTheSameHoweverItIsWritten() {
        XCTAssertEqual(Answers.ms("2026-12-23T18:05:00Z"), 1_798_049_100_000)
        XCTAssertEqual(Answers.ms("2026-12-23T18:05:00+00:00"), 1_798_049_100_000)
        XCTAssertEqual(Answers.ms("2026-12-23T18:05:00.000Z"), 1_798_049_100_000)
        XCTAssertEqual(Answers.ms("2026-12-23T10:05:00-08:00"), 1_798_049_100_000)
        XCTAssertNil(Answers.ms("not a time"))
    }

    func testSpraysTheHubHoldsAreCountedFromTheHubsView() throws {
        // The iPad counted three sprays. The Hub holds the first two (its view reaches 18:06) and is asking about
        // one of them only, and it sees that one on the ditch as well.
        let f = source("F", "Field"), d = source("D", "Ditch", type: "polyline")
        let local = SprayTally(rows: 30, clean: [spray("2026-12-23T18:05:00Z", [f]), spray("2026-12-23T18:06:00Z", [f]), spray("2026-12-23T18:40:00Z", [f])], mixed: [], noSource: 0, dry: 0, swaths: [])
        let hub = try view(to: "2026-12-23T18:06:08+00:00", mixed: [spray("2026-12-23T18:06:00+00:00", [f, d])])
        let sorted = Answers.sort(local, [], hub: hub)
        XCTAssertEqual(sorted.open.clean.map { $0.start }, ["2026-12-23T18:40:00Z"], "only the spray the Hub does not hold yet is counted from the iPad")
        XCTAssertEqual(sorted.open.mixed.map { $0.start }, ["2026-12-23T18:06:00+00:00"], "the Hub's own view of the one it asks about")
        XCTAssertEqual(sorted.open.mixed.first?.sources.count, 2)
    }

    func testAnAnswerForASprayTheHubSeesDifferentlyIsDroppedAndTheSprayAskedAgain() throws {
        let f = source("F", "Field"), d = source("D", "Ditch", type: "polyline")
        let local = SprayTally(rows: 30, clean: [spray("2026-12-23T18:06:00Z", [f])], mixed: [], noSource: 0, dry: 0, swaths: [])
        let hub = try view(to: "2026-12-23T18:06:08+00:00", mixed: [spray("2026-12-23T18:06:00+00:00", [f, d])])
        let old = said("2026-12-23T18:06:00Z", [("F", "polygon", true)])
        let sorted = Answers.sort(local, [old], hub: hub)
        XCTAssertEqual(sorted.stale, ["2026-12-23T18:06:00Z"])
        XCTAssertTrue(sorted.stand.isEmpty)
        XCTAssertEqual(sorted.open.mixed.count, 1)
        // Answered again, the way the Hub sees it: it stands, and leaves the count.
        let new = said("2026-12-23T18:06:00+00:00", [("F", "polygon", true), ("D", "polyline", false)])
        let again = Answers.sort(local, [new], hub: hub)
        XCTAssertEqual(again.stand, [new])
        XCTAssertTrue(again.open.mixed.isEmpty)
    }

    func testAnAnswerForASprayTheHubHoldsAndIsNotAskingAboutIsDropped() throws {
        let f = source("F", "Field")
        let local = SprayTally(rows: 30, clean: [spray("2026-12-23T18:05:00Z", [f])], mixed: [], noSource: 0, dry: 0, swaths: [])
        let hub = try view(to: "2026-12-23T18:06:08+00:00")
        let sorted = Answers.sort(local, [said("2026-12-23T18:05:00Z", [("F", "polygon", true)])], hub: hub)
        XCTAssertEqual(sorted.stale, ["2026-12-23T18:05:00Z"])
        XCTAssertTrue(sorted.open.clean.isEmpty, "and the iPad does not ask about it either: the Hub holds that spray")
    }

    func testSpraysThatTouchedNoSourceAreCountedOnlyUntilTheHubHoldsThem() throws {
        var local = SprayTally(rows: 30, clean: [], mixed: [], noSource: 2, dry: 0, swaths: [])
        local.swaths = [MapSwath(start: "2026-12-23T18:05:00Z", kind: "none", pieces: []), MapSwath(start: "2026-12-23T18:40:00Z", kind: "none", pieces: []),
                        MapSwath(start: "2026-12-23T18:41:00Z", kind: "clean", pieces: [])]
        XCTAssertEqual(Answers.sort(local, []).open.noSource, 2)
        XCTAssertEqual(Answers.sort(local, [], hub: try view(to: "2026-12-23T18:06:08+00:00")).open.noSource, 1)
    }

    // MARK: - When the app asks the Hub

    private let now = Date(timeIntervalSince1970: 1_798_060_000)
    private func pass(_ upload: String = "u1", age: TimeInterval = 60) -> KeptPass { KeptPass(upload: upload, key: "k", at: now.timeIntervalSince1970 - age) }

    func testWithNoPassTheHubIsNeverAsked() throws {
        XCTAssertFalse(HubRound.due(pass: nil, view: nil, answers: [said("2026-12-23T18:05:00Z", [("F", "polygon", true)])], lastTry: nil, holdUntil: nil, now: now))
        XCTAssertFalse(HubRound.due(pass: pass(age: 13 * 86400 + 1), view: nil, answers: [], lastTry: nil, holdUntil: nil, now: now), "a pass the Hub has closed by now")
    }

    func testANewLogIsAskedAboutAtOnce() throws {
        XCTAssertTrue(HubRound.due(pass: pass(), view: nil, answers: [], lastTry: nil, holdUntil: nil, now: now))
        XCTAssertTrue(HubRound.due(pass: pass("u2"), view: try view(to: "2026-12-23T18:06:08Z", upload: "u1"), answers: [], lastTry: nil, holdUntil: nil, now: now), "a newer log than the view was made with")
        // A try that failed waits a minute, not five.
        XCTAssertFalse(HubRound.due(pass: pass(), view: nil, answers: [], lastTry: now.addingTimeInterval(-59), holdUntil: nil, now: now))
        XCTAssertTrue(HubRound.due(pass: pass(), view: nil, answers: [], lastTry: now.addingTimeInterval(-60), holdUntil: nil, now: now))
    }

    func testWithNothingNewTheHubIsLeftAlone() throws {
        let made = try view(to: "2026-12-23T18:06:08Z")
        XCTAssertFalse(HubRound.due(pass: pass(), view: made, answers: [], lastTry: nil, holdUntil: nil, now: now))
        // An answer for a spray that is not in any log the Hub holds: it waits for the next log. The Hub is not asked.
        XCTAssertFalse(HubRound.due(pass: pass(), view: made, answers: [said("2026-12-23T18:40:00Z", [("F", "polygon", true)])], lastTry: nil, holdUntil: nil, now: now))
    }

    func testAnswersForSpraysTheHubHoldsGoAMomentAfterHisLastOne() throws {
        let made = try view(to: "2026-12-23T18:06:08Z")
        func answered(_ secondsAgo: TimeInterval) -> [SprayAnswer] {
            [SprayAnswer(start: "2026-12-23T18:06:00+00:00", end: "", gallons: 0, said: [SaidSource(id: "F", type: "polygon", name: "", treated: true)], at: now.timeIntervalSince1970 - secondsAgo)]
        }
        // Not while he may still be answering: 20 seconds after his last answer, so a run of answers goes together.
        XCTAssertFalse(HubRound.due(pass: pass(), view: made, answers: answered(19), lastTry: nil, holdUntil: nil, now: now))
        XCTAssertTrue(HubRound.due(pass: pass(), view: made, answers: answered(20), lastTry: nil, holdUntil: nil, now: now))
        // And not on the heels of the last try.
        XCTAssertFalse(HubRound.due(pass: pass(), view: made, answers: answered(60), lastTry: now.addingTimeInterval(-19), holdUntil: nil, now: now))
        XCTAssertTrue(HubRound.due(pass: pass(), view: made, answers: answered(60), lastTry: now.addingTimeInterval(-20), holdUntil: nil, now: now))
    }

    func testWhyAnswersHaveNotGoneIsAlwaysKnown() throws {
        // One answer, for a spray the Hub's view reaches, given a minute ago.
        let one = SprayAnswer(start: "2026-12-23T18:05:00Z", end: "", gallons: 0, said: [SaidSource(id: "F", type: "polygon", name: "", treated: true)], at: now.timeIntervalSince1970 - 60)
        let seen = try view(to: "2026-12-23T18:06:08+00:00")
        // Nothing to send: nothing to say.
        XCTAssertEqual(HubRound.wait(pass: pass(), view: seen, answers: [], lastTry: nil, holdUntil: nil, now: now), .none)
        XCTAssertEqual(HubRound.wait(pass: pass(), view: nil, answers: [one], lastTry: nil, holdUntil: nil, now: now), .none, "no view: the strip asks for the unit's log in its own words")
        // It goes now: "sending".
        XCTAssertEqual(HubRound.wait(pass: pass(), view: seen, answers: [one], lastTry: nil, holdUntil: nil, now: now), .soon)
        XCTAssertTrue(HubRound.due(pass: pass(), view: seen, answers: [one], lastTry: nil, holdUntil: nil, now: now), "and it is in fact due")
        // No pass, or a closed one: it will NEVER go by itself. (This used to show a wheel turning for ever.)
        XCTAssertEqual(HubRound.wait(pass: nil, view: seen, answers: [one], lastTry: nil, holdUntil: nil, now: now), .needUnit)
        XCTAssertEqual(HubRound.wait(pass: pass(age: 13 * 86400 + 1), view: seen, answers: [one], lastTry: nil, holdUntil: nil, now: now), .needUnit)
        // The Hub's own brake: until then, and said to be the Hub's.
        let hold = now.addingTimeInterval(1800)
        XCTAssertEqual(HubRound.wait(pass: pass(), view: seen, answers: [one], lastTry: now, holdUntil: hold, now: now), .until(hold, hubAsked: true))
        // Six rounds in the hour: the next is ten minutes after the last try, and the strip is told when.
        let tried = now.addingTimeInterval(-120)
        let six = (0..<HubRound.quickRounds).map { now.addingTimeInterval(-Double($0) * 100 - 120) }
        XCTAssertEqual(HubRound.wait(pass: pass(), view: seen, answers: [one], recent: six, lastTry: tried, holdUntil: nil, now: now), .until(tried.addingTimeInterval(HubRound.between), hubAsked: false))
        XCTAssertFalse(HubRound.due(pass: pass(), view: seen, answers: [one], recent: six, lastTry: tried, holdUntil: nil, now: now), "and it is in fact not due")
        // Fewer than six: twenty seconds after the last try is "sending".
        XCTAssertEqual(HubRound.wait(pass: pass(), view: seen, answers: [one], recent: [tried], lastTry: now, holdUntil: nil, now: now), .soon)
    }

    func testAfterSixRoundsInAnHourTheyAreTenMinutesApart() throws {
        // The Hub's brake is 300 an hour for one upload and a round costs about 22: six quick ones and then one every
        // ten minutes is at most twelve in any hour.
        let made = try view(to: "2026-12-23T18:06:08Z")
        let answer = [said("2026-12-23T18:06:00+00:00", [("F", "polygon", true)])]
        func ago(_ minutes: [Double]) -> [Date] { minutes.map { now.addingTimeInterval(-$0 * 60) } }
        XCTAssertTrue(HubRound.due(pass: pass(), view: made, answers: answer, recent: ago([1, 2, 3, 4, 5]), lastTry: now.addingTimeInterval(-60), holdUntil: nil, now: now), "the sixth still goes quickly")
        XCTAssertFalse(HubRound.due(pass: pass(), view: made, answers: answer, recent: ago([1, 2, 3, 4, 5, 6]), lastTry: now.addingTimeInterval(-60), holdUntil: nil, now: now))
        XCTAssertFalse(HubRound.due(pass: pass(), view: made, answers: answer, recent: ago([9.9, 12, 13, 14, 15, 16]), lastTry: now.addingTimeInterval(-9.9 * 60), holdUntil: nil, now: now))
        XCTAssertTrue(HubRound.due(pass: pass(), view: made, answers: answer, recent: ago([10, 12, 13, 14, 15, 16]), lastTry: now.addingTimeInterval(-600), holdUntil: nil, now: now))
        // Rounds from more than an hour ago are not counted.
        XCTAssertTrue(HubRound.due(pass: pass(), view: made, answers: answer, recent: ago([1, 61, 62, 63, 64, 65]), lastTry: now.addingTimeInterval(-60), holdUntil: nil, now: now))
        XCTAssertEqual(HubRound.quickRounds * 22 + Int(3600 / HubRound.between) * 22, 264, "a whole hour stays under the Hub's 300")
    }

    func testTheHubsBrakeIsObeyed() throws {
        XCTAssertFalse(HubRound.due(pass: pass(), view: nil, answers: [], lastTry: nil, holdUntil: now.addingTimeInterval(10), now: now))
        XCTAssertTrue(HubRound.due(pass: pass(), view: nil, answers: [], lastTry: nil, holdUntil: now.addingTimeInterval(-10), now: now))
    }

    func testTheNextPartOfALongHistoryIsAskedForOnlyWhenThisPartIsDone() throws {
        let f = source("F", "Field")
        XCTAssertTrue(HubRound.due(pass: pass(), view: try view(to: "2026-12-23T18:06:08Z", more: true), answers: [], lastTry: nil, holdUntil: nil, now: now))
        XCTAssertFalse(HubRound.due(pass: pass(), view: try view(to: "2026-12-23T18:06:08Z", clean: [spray("2026-12-23T18:05:00Z", [f])], more: true), answers: [], lastTry: nil, holdUntil: nil, now: now))
    }

    // MARK: - What is sent, and what he is told

    func testOnlyAnswersForSpraysTheHubsViewReachesAreAskedAbout() throws {
        let all = [said("2026-12-23T18:05:00Z", [("F", "polygon", true)]), said("2026-12-23T18:40:00Z", [("F", "polygon", true)])]
        XCTAssertEqual(HubRound.within(all, toMs: Answers.ms("2026-12-23T18:06:08+00:00")).map { $0.start }, ["2026-12-23T18:05:00Z"])
        XCTAssertTrue(HubRound.within(all, toMs: nil).isEmpty, "a Hub that holds no spray of the unit is asked about none")
    }

    func testASpraysAnswersAreNeverSplitAcrossTwoRequests() {
        func group(_ n: Int) -> [[String: Any]] { (0..<n).map { ["source_id": "s\($0)"] as [String: Any] } }
        XCTAssertTrue(HubRound.requests([]).isEmpty)
        XCTAssertEqual(HubRound.requests([group(1), group(3)]).map { $0.count }, [4])
        // 151 sprays of one answer each: 150, then 1.
        XCTAssertEqual(HubRound.requests(Array(repeating: group(1), count: 151)).map { $0.count }, [150, 1])
        // Sprays of 200 answers each: two fit under 500, the third starts a new request.
        XCTAssertEqual(HubRound.requests([group(200), group(200), group(200)]).map { $0.count }, [400, 200])
        XCTAssertEqual(HubRound.requests([group(1), []]).map { $0.count }, [1])
    }

    func testHeIsToldWhatBecameOfHisAnswers() throws {
        let f = source("F", "Field")
        let asked = [said("2026-12-23T18:01:00Z", [("F", "polygon", true)]), said("2026-12-23T18:02:00Z", [("F", "polygon", true)]),
                     said("2026-12-23T18:03:00Z", [("F", "polygon", true)]), said("2026-12-23T18:04:00Z", [("F", "polygon", true)])]
        // Three were sent. Afterwards the Hub is still asking about the 18:02 one (it would not take it) and the
        // 18:03 one (never sent: it sees other sources). The 18:04 one it was not asking about at all.
        let came = HubRound.outcome(asked: asked, sent: ["2026-12-23T18:01:00Z", "2026-12-23T18:02:00Z"],
                                    stillAsked: [spray("2026-12-23T18:02:00+00:00", [f]), spray("2026-12-23T18:03:00+00:00", [f])])
        XCTAssertEqual(came.took, 1)
        XCTAssertEqual(came.again, 2)
        XCTAssertEqual(came.notAsked, 1)
        XCTAssertEqual(HubRound.words(took: 12, again: 0, notAsked: 0), "The Hub took your answers for 12 sprays.")
        XCTAssertEqual(HubRound.words(took: 1, again: 0, notAsked: 0), "The Hub took your answer for 1 spray.")
        XCTAssertEqual(HubRound.words(took: 10, again: 2, notAsked: 0), "The Hub took your answers for 10 sprays. 2 sprays to answer again: the Hub sees them differently.")
        XCTAssertEqual(HubRound.words(took: 0, again: 1, notAsked: 1), "1 spray to answer again: the Hub sees it differently. 1 answer was not needed: the Hub is not asking about that spray.")
        XCTAssertEqual(HubRound.words(took: 0, again: 0, notAsked: 3), "3 answers were not needed: the Hub is not asking about those sprays.")
        XCTAssertEqual(HubRound.words(took: 0, again: 0, notAsked: 0), "")
    }

    // MARK: - What the review's door says, and what is kept

    func testWhatTheReviewsDoorSays() {
        if case .yes(_, let top) = HubReview.read(Data(#"{"ok":true,"saved":3,"refused":0}"#.utf8)) { XCTAssertEqual(top["saved"] as? Int, 3) } else { XCTFail("ok is yes") }
        if case .closed = HubReview.read(Data(#"{"ok":false,"code":"no_review","message":"This review is not open."}"#.utf8)) {} else { XCTFail("no_review is closed") }
        if case .tooMany = HubReview.read(Data(#"{"ok":false,"code":"too_many","message":"Too many tries. Wait an hour."}"#.utf8)) {} else { XCTFail("too_many is the brake") }
        if case .noSignal = HubReview.read(Data(#"{"ok":false,"code":"hub_error"}"#.utf8)) {} else { XCTFail("a Hub in trouble is tried again later") }
        if case .noSignal = HubReview.read(Data("<html>".utf8)) {} else { XCTFail("not an answer is tried again later") }
    }

    func testThePassAndTheHubsViewAreKeptByUnit() throws {
        let shelf = "test-" + UUID().uuidString
        let passes = HubShelves.passes(shelf), views = HubShelves.views(shelf)
        defer { passes.empty(); views.empty() }
        XCTAssertNil(passes.load("A0B1C2D3E4F5"))
        let kept = KeptPass(upload: "u1", key: "k1", at: 5)
        XCTAssertTrue(passes.save("A0B1C2D3E4F5", kept))
        XCTAssertEqual(passes.load("A0B1C2D3E4F5"), kept)
        XCTAssertNil(passes.load("FFFFFFFFFFFF"), "another unit's pass is its own")
        let made = try view(to: "2026-12-23T18:06:08Z", clean: [spray("2026-12-23T18:05:00+00:00", [source("F", "Field")])], none: [spray("2026-12-23T18:10:00+00:00", [])])
        XCTAssertTrue(views.save("A0B1C2D3E4F5", made))
        XCTAssertEqual(views.load("A0B1C2D3E4F5"), made)
        passes.remove("A0B1C2D3E4F5")
        XCTAssertNil(passes.load("A0B1C2D3E4F5"))
        XCTAssertEqual(views.load("A0B1C2D3E4F5"), made, "the view is a file of its own")
        // A view kept by the app before "What was it at?" was in it still reads (it has no such list).
        let older = try JSONDecoder().decode(HubView.self, from: Data(#"{"upload":"u0","toMs":5,"clean":[{"start":"2026-12-23T18:05:00Z","end":"","gallons":1,"sources":[{"id":"F","type":"polygon","name":"Field","barely":false,"letter":"A","color":""}]}],"mixed":[],"other":3,"more":false,"at":1}"#.utf8))
        XCTAssertNil(older.none)
        XCTAssertNil(older.clean.first?.near)
    }
}
