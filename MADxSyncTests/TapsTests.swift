//
//  TapsTests.swift
//  MADxSyncTests
//
//  MARKING A SOURCE (App 12): when a mark can be made, when it stands, what goes
//  to the Hub and what comes back, the words he is shown, and how a marked source
//  is drawn. The same rules as the field page (js/fieldPage.js, part 6).
//
//  Nothing here draws a screen or talks to anything. Names, ids and places are made up.
//
//  Added Dec 24 2026 with App 12.
//

import XCTest
import Foundation
import CoreLocation
@testable import MADxSync

@MainActor
final class TapsTests: XCTestCase {

    private let login = "login-a"
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        return c
    }
    private func at(_ text: String) -> Date { Date(timeIntervalSince1970: (Answers.ms(text) ?? 0) / 1000) }
    private var noon: Date { at("2026-12-24T12:00:00Z") }
    private let here = TapPlace(lat: 40.0001, lon: -100.0002, acc: 6)

    private func make(_ source: String = "F-12", kind: String = "polygon", what: String = "treated", who: String? = nil, name: String = "Sam Field",
                      units: [String]? = ["A0B1C2D3E4F5"], mine: [FieldTap] = [], now: Date? = nil, id: String = "11111111-2222-4333-8444-555555555555") -> FieldTap? {
        Taps.make(id: id, who: who ?? login, name: name, units: units, kind: kind, source: source, what: what, place: here, mine: mine, now: now ?? noon, calendar: utc)
    }
    private func tap(_ n: Int, source: String, kind: String = "polygon", sent: Bool = false, back: Bool = false, refused: Bool = false, at when: String = "2026-12-24T11:00:00.000Z", who: String? = nil) -> FieldTap {
        FieldTap(id: "id-\(n)", who: who ?? login, by: "Sam Field", kind: kind, source: source, tap: "treated", units: ["A0B1C2D3E4F5"], at: when,
                 lat: nil, lon: nil, acc: nil, sent: sent, back: back, refused: refused)
    }

    // MARK: - Making a mark

    func testAMarkCarriesWhoWhichUnitsWhenAndWhere() throws {
        let made = try XCTUnwrap(make(id: "ABCDEF00-2222-4333-8444-555555555555"))
        XCTAssertEqual(made.id, "abcdef00-2222-4333-8444-555555555555", "the id is written the way the Hub writes it back")
        XCTAssertEqual(made.who, login)
        XCTAssertEqual(made.by, "Sam Field")
        XCTAssertEqual(made.kind, "polygon")
        XCTAssertEqual(made.source, "F-12")
        XCTAssertEqual(made.tap, "treated")
        XCTAssertEqual(made.units, ["A0B1C2D3E4F5"])
        XCTAssertEqual(made.at, "2026-12-24T12:00:00.000Z")
        XCTAssertEqual(made.lat, 40.0001)
        XCTAssertEqual(made.lon, -100.0002)
        XCTAssertEqual(made.acc, 6)
        XCTAssertFalse(made.sent)
        XCTAssertFalse(made.back)
        XCTAssertFalse(made.refused)
    }

    func testAMarkWithNoUnitTodayIsStillAMark() throws {
        // "No unit today": he has no hardware of his own. The mark goes by his name alone.
        XCTAssertEqual(try XCTUnwrap(make(units: [])).units, [])
        XCTAssertEqual(try XCTUnwrap(make(what: "observed")).tap, "observed")
    }

    func testWhatCannotBeAMark() {
        XCTAssertNil(make(who: ""), "nobody is signed in")
        XCTAssertNil(make(name: ""), "he has not typed his name")
        XCTAssertNil(make(units: nil), "he has never said which units are his")
        XCTAssertNil(make(what: "sprayed"), "only Treated or Observed")
        XCTAssertNil(make(""), "no source")
    }

    func testOneMarkStandsOnASourceAtATime() throws {
        let first = try XCTUnwrap(make())
        XCTAssertNil(make(mine: [first]), "already marked: he takes it back first")
        XCTAssertNil(make("f-12", mine: [first]), "the same source, whatever the letter case")
        XCTAssertNotNil(make("F-13", mine: [first]), "another source")
        XCTAssertNotNil(make(kind: "ps", mine: [first]), "the same id on another kind of source is another source")
        var back = first
        back.sent = true
        back.back = true
        XCTAssertNotNil(make(mine: [back]), "taken back: it can be marked again")
    }

    // MARK: - Which marks stand

    func testAMarkStandsUntilItIsTakenBackAndOneTheHubHoldsOnlyOnItsOwnDay() {
        let tomorrow = at("2026-12-25T12:00:00Z")
        XCTAssertTrue(Taps.stands(tap(1, source: "F-12"), now: noon, calendar: utc))
        XCTAssertTrue(Taps.stands(tap(1, source: "F-12"), now: tomorrow, calendar: utc), "never sent: it stands until it has gone")
        XCTAssertTrue(Taps.stands(tap(1, source: "F-12", sent: true), now: noon, calendar: utc))
        XCTAssertFalse(Taps.stands(tap(1, source: "F-12", sent: true), now: tomorrow, calendar: utc), "the Hub holds it and its day is over")
        XCTAssertFalse(Taps.stands(tap(1, source: "F-12", sent: true, back: true), now: noon, calendar: utc))
        XCTAssertTrue(Taps.stands(tap(1, source: "F-12", refused: true), now: noon, calendar: utc), "refused: it stays in front of him until he takes it back")
    }

    func testTheIPadShowsOnlyTheMarksOfTheLoginThatMadeThem() {
        let all = [tap(1, source: "F-11"), tap(2, source: "F-12", who: "login-b"), tap(3, source: "F-13")]
        XCTAssertEqual(Taps.mine(all, who: login).map { $0.id }, ["id-1", "id-3"])
        XCTAssertEqual(Taps.mine(all, who: "login-b").map { $0.id }, ["id-2"])
        XCTAssertTrue(Taps.mine(all, who: "").isEmpty)
    }

    func testTheMarkOnOneSource() {
        let mine = [tap(1, source: "F-11", sent: true, back: true), tap(2, source: "F-11"), tap(3, source: "F-12")]
        XCTAssertEqual(Taps.live(mine, kind: "polygon", source: "f-11", now: noon, calendar: utc)?.id, "id-2")
        XCTAssertNil(Taps.live(mine, kind: "polyline", source: "F-11", now: noon, calendar: utc))
        XCTAssertNil(Taps.live(mine, kind: "polygon", source: "F-99", now: noon, calendar: utc))
    }

    // MARK: - Taking back, and letting go

    func testTakingBackAMarkTheHubNeverGotForgetsItAndOneItHoldsIsKeptToTellTheHub() {
        let all = [tap(1, source: "F-11"), tap(2, source: "F-12", sent: true)]
        XCTAssertEqual(Taps.takeBack(all, all[0]).map { $0.id }, ["id-2"])
        let told = Taps.takeBack(all, all[1])
        XCTAssertEqual(told.map { $0.id }, ["id-1", "id-2"])
        XCTAssertEqual(told.map { $0.back }, [false, true])
    }

    func testAMarkTheHubHoldsFromADayGoneByIsLetGo() {
        let old = "2026-12-23T11:00:00.000Z"
        let all = [tap(1, source: "F-11", sent: true, at: old), tap(2, source: "F-12", at: old), tap(3, source: "F-13", sent: true, back: true, at: old),
                   tap(4, source: "F-14", sent: true), tap(5, source: "F-15", sent: true, at: old, who: "login-b")]
        XCTAssertEqual(Taps.tidy(all, who: login, now: noon, calendar: utc).map { $0.id }, ["id-2", "id-3", "id-4", "id-5"],
                       "only his own, held by the Hub, not taken back, from before today")
    }

    // MARK: - Sending

    func testWhatGoesToTheHub() {
        let mine = [tap(1, source: "F-11"), tap(2, source: "F-12", sent: true), tap(3, source: "F-13", refused: true), tap(4, source: "F-14", sent: true, back: true)]
        XCTAssertEqual(Taps.toSend(mine).map { $0.id }, ["id-1"], "not one the Hub holds, and not one it refused")
        XCTAssertEqual(Taps.toTakeBack(mine).map { $0.id }, ["id-4"])
        let many = (0..<250).map { tap($0, source: "F-\($0)") }
        XCTAssertEqual(Taps.toSend(many).count, 200, "the Hub takes no more at a time")
    }

    func testAMarkAsTheHubsDoorTakesIt() throws {
        let made = try XCTUnwrap(make())
        let wire = Taps.wire(made)
        XCTAssertEqual(Set(wire.keys), ["id", "kind", "source", "tap", "units", "at", "lat", "lon", "acc", "by"])
        XCTAssertEqual(wire["id"] as? String, made.id)
        XCTAssertEqual(wire["kind"] as? String, "polygon")
        XCTAssertEqual(wire["source"] as? String, "F-12")
        XCTAssertEqual(wire["tap"] as? String, "treated")
        XCTAssertEqual(wire["units"] as? [String], ["A0B1C2D3E4F5"])
        XCTAssertEqual(wire["at"] as? String, "2026-12-24T12:00:00.000Z")
        XCTAssertEqual(wire["lat"] as? Double, 40.0001)
        XCTAssertEqual(wire["by"] as? String, "Sam Field")
        // With no place known, the place is sent as "not known", never as 0, 0.
        let nowhere = Taps.wire(tap(1, source: "F-11"))
        XCTAssertTrue(nowhere["lat"] is NSNull)
        XCTAssertTrue(nowhere["lon"] is NSNull)
        XCTAssertTrue(nowhere["acc"] is NSNull)
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: ["p_taps": [wire, nowhere]]), "it can be sent as it is")
    }

    func testWhatTheHubAnswered() {
        XCTAssertEqual(Taps.ids(Data("[\"ID-1\",\"id-2\"]".utf8)), ["id-1", "id-2"])
        XCTAssertEqual(Taps.ids(Data("[]".utf8)), [])
        XCTAssertEqual(Taps.ids(Data("{\"message\":\"no\"}".utf8)), [], "not a list: nothing is marked as held")
        let all = [tap(1, source: "F-11"), tap(2, source: "F-12"), tap(3, source: "F-13", sent: true, back: true)]
        XCTAssertEqual(Taps.held(all, ["id-2"]).map { $0.sent }, [false, true, true])
        XCTAssertEqual(Taps.refused(all, ["id-1"]).map { $0.refused }, [true, false, false])
        XCTAssertEqual(Taps.gone(all, ["id-3"]).map { $0.id }, ["id-1", "id-2"])
        XCTAssertEqual(Taps.held(all, []), all, "the Hub held none of them: nothing changes")
    }

    // MARK: - The words

    func testTheCountOfMarksStillOnTheIPad() {
        let mine = [tap(1, source: "F-11"), tap(2, source: "F-12", sent: true), tap(3, source: "F-13", sent: true, back: true)]
        let left = Taps.left(mine, now: noon)
        XCTAssertEqual(left.waiting, 2, "one never sent, and one taken back that the Hub still holds")
        XCTAssertEqual(left.refused, 0)
        XCTAssertFalse(left.late)
        XCTAssertEqual(Taps.leftWords(left), "2 marks waiting to send.")
        XCTAssertEqual(Taps.leftWords(Taps.left([tap(1, source: "F-11")], now: noon)), "1 mark waiting to send.")
        XCTAssertEqual(Taps.leftWords(Taps.left([tap(2, source: "F-12", sent: true)], now: noon)), "", "nothing waiting: nothing is said")
        // After a day it is said louder.
        let late = Taps.left([tap(1, source: "F-11", at: "2026-12-23T11:00:00.000Z")], now: noon)
        XCTAssertTrue(late.late)
        XCTAssertEqual(Taps.leftWords(late), "1 mark waiting to send, for more than a day. Get signal.")
        // One the Hub would not take is not counted as waiting. It is said apart.
        let refused = Taps.left([tap(1, source: "F-11", refused: true), tap(2, source: "F-12")], now: noon)
        XCTAssertEqual(refused.waiting, 1)
        XCTAssertEqual(refused.refused, 1)
        XCTAssertEqual(Taps.leftWords(refused), "1 mark waiting to send. The Hub would not take 1 mark. Tell the office.")
    }

    func testTheCardsLineForAMarkedSource() {
        let ten = "2026-12-24T10:05:00.000Z"
        XCTAssertEqual(Taps.line(tap(1, source: "F-11", at: ten), now: noon, calendar: utc), "Treated, 10:05 AM \u{00B7} waiting to send")
        XCTAssertEqual(Taps.line(tap(1, source: "F-11", sent: true, at: ten), now: noon, calendar: utc), "Treated, 10:05 AM \u{00B7} the Hub has it")
        XCTAssertEqual(Taps.line(tap(1, source: "F-11", refused: true, at: ten), now: noon, calendar: utc), "Treated, 10:05 AM \u{00B7} the Hub would not take it")
        XCTAssertEqual(Taps.line(tap(1, source: "F-11", at: "2026-12-23T10:05:00.000Z"), now: noon, calendar: utc), "Treated, Dec 23, 10:05 AM \u{00B7} waiting to send")
        XCTAssertEqual(Taps.words["observed"], "Observed")
        XCTAssertEqual(Taps.markWords, "Mark it")
    }

    func testWhoIsMarking() {
        XCTAssertEqual(Taps.whoWords(name: "Sam Field", unitNames: ["HEN made up", "DOT made up"]), "Sam Field \u{00B7} HEN made up \u{00B7} DOT made up")
        XCTAssertEqual(Taps.whoWords(name: "Sam Field", unitNames: []), "Sam Field \u{00B7} no unit today")
    }

    // MARK: - On the map

    private func picture() -> MapPicture {
        let spot = CLLocationCoordinate2D(latitude: 40, longitude: -100)
        let sources = [MapSource(n: 0, kind: "polygon", id: "F-11", color: "#00ff88", areas: [], lines: [], point: nil),
                       MapSource(n: 1, kind: "polygon", id: "F-12", color: "#ff0000", areas: [], lines: [], point: nil),
                       MapSource(n: 2, kind: "ps", id: "F-12", color: "#ffff00", areas: [], lines: [], point: spot),
                       MapSource(n: 3, kind: "sd", id: "SD-1", color: "#9ca3af", areas: [], lines: [], point: spot)]
        return MapPicture(district: "Made-up District", office: false, sources: sources, border: [], many: [:], showFrom: [:], meZoom: 16,
                          pickedColor: "#00d9ff", borderColor: "#00d9ff", fieldOutline: "#ffffff", fillOpacity: 0.5, tappedColor: "#ff40ff")
    }

    func testAMarkedSourceIsDrawnInTheMarkedColourAndDashedUntilTheHubHoldsIt() {
        let waiting = tap(1, source: "f-12")
        let drain = tap(2, source: "SD-1", kind: "sd", sent: true)
        let dressed = Taps.dress(picture(), [waiting, drain], now: noon, calendar: utc)
        XCTAssertEqual(dressed.sources.map { $0.color }, ["#00ff88", "#ff40ff~", "#ffff00", "#ff40ff"],
                       "the field he marked (any letter case), not the point with the same id; the drain the Hub holds is solid")
        XCTAssertTrue(TapLook.waits(dressed.sources[1].color))
        XCTAssertFalse(TapLook.waits(dressed.sources[3].color))
        XCTAssertEqual(TapLook.hex(dressed.sources[1].color), "#ff40ff")
        XCTAssertTrue(TapLook.marked(dressed.sources[1].color, tapped: "#FF40FF"))
        XCTAssertTrue(TapLook.marked(dressed.sources[3].color, tapped: "#ff40ff"))
        XCTAssertFalse(TapLook.marked("#00ff88", tapped: "#ff40ff"))
        XCTAssertFalse(TapLook.marked("", tapped: ""), "no picture yet: nothing is a marked source")
    }

    func testAMarkThatNoLongerStandsLeavesTheSourceItsOwnColour() {
        let back = tap(1, source: "F-12", sent: true, back: true)
        let old = tap(2, source: "F-11", sent: true, at: "2026-12-23T11:00:00.000Z")
        XCTAssertEqual(Taps.dress(picture(), [back, old], now: noon, calendar: utc).sources.map { $0.color }, ["#00ff88", "#ff0000", "#ffff00", "#9ca3af"])
        XCTAssertEqual(Taps.dress(picture(), [], now: noon, calendar: utc).sources.map { $0.color }, ["#00ff88", "#ff0000", "#ffff00", "#9ca3af"])
    }

    // MARK: - Kept on the iPad

    func testMarksAreKeptAndComeBackAsTheyWere() throws {
        let book = TapBook(shelf: "test-" + UUID().uuidString)
        defer { book.empty() }
        XCTAssertEqual(book.load(), [], "nothing kept yet")
        let made = try XCTUnwrap(make())
        var held = tap(2, source: "F-13", sent: true)
        held.lat = 40.5
        XCTAssertTrue(book.save([made, held]))
        XCTAssertEqual(book.load(), [made, held])
        XCTAssertTrue(book.save([]))
        XCTAssertEqual(book.load(), [])
    }
}
