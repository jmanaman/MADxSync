//
//  SpotsTests.swift
//  MADxSyncTests
//
//  LARVAE AND PUPAE MARKS (App 15): when one can be made, how long it stands, what
//  goes to the Hub and what comes back, and the words he is shown. The same rules
//  as the field page (js/fieldPage.js, "larvae and pupae marks").
//
//  Nothing here draws a screen or talks to anything. Names, ids and places are made up.
//
//  Added Dec 24 2026 with App 15.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class SpotsTests: XCTestCase {

    private let login = "login-a"
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        return c
    }
    private func at(_ text: String) -> Date { Date(timeIntervalSince1970: (Answers.ms(text) ?? 0) / 1000) }
    private var noon: Date { at("2026-12-24T12:00:00Z") }
    private let here = TapPlace(lat: 40.0001, lon: -100.0002, acc: 6)

    private func spot(_ n: Int, kind: String = "larvae", sent: Bool = false, back: Bool = false, refused: Bool = false,
                      at when: String = "2026-12-24T11:00:00.000Z", who: String? = nil) -> FieldSpot {
        FieldSpot(id: "id-\(n)", who: who ?? login, by: "Sam Field", kind: kind, lat: 40, lon: -100, at: when,
                  plat: nil, plon: nil, acc: nil, sent: sent, back: back, refused: refused)
    }

    // MARK: - Making one

    func testAMarkCarriesWhereThePinStoodAndWhereTheIPadWas() throws {
        let made = try XCTUnwrap(Spots.make(id: "ABCDEF00-2222-4333-8444-555555555555", who: login, name: "Sam Field", kind: "pupae",
                                            lat: 40.5, lon: -100.5, place: here, now: noon))
        XCTAssertEqual(made.id, "abcdef00-2222-4333-8444-555555555555")
        XCTAssertEqual(made.who, login)
        XCTAssertEqual(made.by, "Sam Field")
        XCTAssertEqual(made.kind, "pupae")
        XCTAssertEqual(made.lat, 40.5, "where the pin stood")
        XCTAssertEqual(made.lon, -100.5)
        XCTAssertEqual(made.plat, 40.0001, "where the iPad was")
        XCTAssertEqual(made.plon, -100.0002)
        XCTAssertEqual(made.acc, 6)
        XCTAssertEqual(made.at, "2026-12-24T12:00:00.000Z")
        XCTAssertFalse(made.sent)
        // The iPad did not know where it was: that is left empty, never guessed.
        let lost = try XCTUnwrap(Spots.make(id: "x", who: login, name: "Sam Field", kind: "larvae", lat: 40.5, lon: -100.5, place: nil, now: noon))
        XCTAssertNil(lost.plat)
        XCTAssertNil(lost.plon)
        XCTAssertNil(lost.acc)
    }

    func testWhatCannotBeAMark() {
        func make(who: String = "login-a", name: String = "Sam Field", kind: String = "larvae", lat: Double = 40, lon: Double = -100) -> FieldSpot? {
            Spots.make(id: "x", who: who, name: name, kind: kind, lat: lat, lon: lon, place: nil, now: noon)
        }
        XCTAssertNotNil(make())
        XCTAssertNil(make(who: ""), "nobody is signed in")
        XCTAssertNil(make(name: ""), "a mark goes by his name")
        XCTAssertNil(make(kind: "eggs"), "only Larvae or Pupae")
        XCTAssertNil(make(lat: 91), "not a place on the earth")
        XCTAssertNil(make(lon: -181))
        XCTAssertNil(make(lat: .nan))
    }

    // MARK: - Which stand

    func testAMarkStandsOnTheDayItWasMadeOrUntilItIsTakenBack() {
        // A new day is a clean map (Dec 26 2026). The day is the iPad's own.
        XCTAssertTrue(Spots.stands(spot(1), now: noon, calendar: utc))
        XCTAssertTrue(Spots.stands(spot(1, sent: true, at: "2026-12-24T00:00:30.000Z"), now: noon, calendar: utc), "just after midnight, the same day")
        XCTAssertFalse(Spots.stands(spot(1, sent: true, at: "2026-12-23T23:59:30.000Z"), now: noon, calendar: utc), "yesterday, by half a minute")
        XCTAssertFalse(Spots.stands(spot(1, at: "2026-12-23T23:59:30.000Z"), now: noon, calendar: utc), "not at the Hub yet: still not drawn (it is still sent)")
        XCTAssertFalse(Spots.stands(spot(1, sent: true, back: true), now: noon, calendar: utc))
        XCTAssertFalse(Spots.stands(spot(1, at: "not a time"), now: noon, calendar: utc))
        // The same moment is another day somewhere else: 11 PM on the 23rd in Los Angeles is the 24th in UTC.
        var pacific = Calendar(identifier: .gregorian)
        pacific.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        let late = spot(1, at: "2026-12-24T07:00:00.000Z")
        XCTAssertTrue(Spots.stands(late, now: noon, calendar: utc))
        XCTAssertFalse(Spots.stands(late, now: at("2026-12-24T20:00:00Z"), calendar: pacific), "made at 11 PM on the 23rd there; it is noon on the 24th")
    }

    func testOnlyTheMarksOfTheLoginThatMadeThem() {
        let all = [spot(1), spot(2, who: "login-b"), spot(3)]
        XCTAssertEqual(Spots.mine(all, who: login).map { $0.id }, ["id-1", "id-3"])
        XCTAssertTrue(Spots.mine(all, who: "").isEmpty)
    }

    func testTakingBackAndLettingGo() {
        let all = [spot(1), spot(2, sent: true)]
        XCTAssertEqual(Spots.takeBack(all, all[0]).map { $0.id }, ["id-2"], "the Hub never got it: it is forgotten")
        XCTAssertEqual(Spots.takeBack(all, all[1]).map { $0.back }, [false, true], "the Hub holds it: kept, to tell the Hub")
        let old = "2026-12-23T11:00:00.000Z"
        let kept = [spot(1, sent: true, at: old), spot(2, at: old), spot(3, sent: true, back: true, at: old), spot(4, sent: true), spot(5, sent: true, at: old, who: "login-b")]
        XCTAssertEqual(Spots.tidy(kept, who: login, now: noon, calendar: utc).map { $0.id }, ["id-2", "id-3", "id-4", "id-5"],
                       "only his own, held by the Hub, not taken back, from an earlier day. One never sent is never let go")
    }

    // MARK: - Sending

    func testWhatGoesToTheHub() throws {
        let mine = [spot(1), spot(2, sent: true), spot(3, refused: true), spot(4, sent: true, back: true)]
        XCTAssertEqual(Spots.toSend(mine).map { $0.id }, ["id-1"])
        XCTAssertEqual(Spots.toTakeBack(mine).map { $0.id }, ["id-4"])
        XCTAssertEqual(Spots.toSend((0..<250).map { spot($0) }).count, 200)

        let made = try XCTUnwrap(Spots.make(id: "id-9", who: login, name: "Sam Field", kind: "larvae", lat: 40.5, lon: -100.5, place: here, now: noon))
        let wire = Spots.wire(made)
        XCTAssertEqual(Set(wire.keys), ["id", "kind", "lat", "lon", "at", "by", "plat", "plon", "acc"])
        XCTAssertEqual(wire["kind"] as? String, "larvae")
        XCTAssertEqual(wire["lat"] as? Double, 40.5)
        XCTAssertEqual(wire["plat"] as? Double, 40.0001)
        XCTAssertEqual(wire["by"] as? String, "Sam Field")
        let lost = Spots.wire(spot(1))
        XCTAssertTrue(lost["plat"] is NSNull, "not known is sent as not known, never as 0, 0")
        XCTAssertTrue(lost["plon"] is NSNull)
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: ["p_marks": [wire, lost]]))
    }

    func testWhatTheHubAnswered() {
        let all = [spot(1), spot(2), spot(3, sent: true, back: true)]
        XCTAssertEqual(Spots.held(all, ["id-2"]).map { $0.sent }, [false, true, true])
        XCTAssertEqual(Spots.refused(all, ["id-1"]).map { $0.refused }, [true, false, false])
        XCTAssertEqual(Spots.gone(all, ["id-3"]).map { $0.id }, ["id-1", "id-2"])
        XCTAssertEqual(Spots.held(all, []), all)
    }

    // MARK: - The words

    func testTheCountStillOnTheIPad() {
        let left = Spots.left([spot(1), spot(2, sent: true), spot(3, sent: true, back: true)], now: noon)
        XCTAssertEqual(left.waiting, 2)
        XCTAssertEqual(Spots.leftWords(left), "2 larvae or pupae marks waiting to send.")
        XCTAssertEqual(Spots.leftWords(Spots.left([spot(1)], now: noon)), "1 larvae or pupae mark waiting to send.")
        XCTAssertEqual(Spots.leftWords(Spots.left([spot(2, sent: true)], now: noon)), "")
        XCTAssertEqual(Spots.leftWords(Spots.left([spot(1, at: "2026-12-23T11:00:00.000Z")], now: noon)), "1 larvae or pupae mark waiting to send, for more than a day. Get signal.")
        XCTAssertEqual(Spots.leftWords(Spots.left([spot(1, refused: true)], now: noon)), "The Hub would not take 1 larvae or pupae mark. Tell the office.")
    }

    func testTheCardOfAMark() {
        let ten = "2026-12-24T10:05:00.000Z"
        XCTAssertEqual(Spots.cardWords(spot(1, at: ten), now: noon, calendar: utc), "You marked it today 10:05 AM \u{00B7} waiting to send")
        XCTAssertEqual(Spots.cardWords(spot(1, sent: true, at: ten), now: noon, calendar: utc), "You marked it today 10:05 AM \u{00B7} in the Hub")
        XCTAssertEqual(Spots.cardWords(spot(1, refused: true, at: ten), now: noon, calendar: utc), "You marked it today 10:05 AM \u{00B7} the Hub would not take it. Tell the office.")
        XCTAssertEqual(Spots.cardWords(spot(1, sent: true, at: "2026-12-22T15:40:00.000Z"), now: noon, calendar: utc), "You marked it Dec 22 3:40 PM \u{00B7} in the Hub")
        XCTAssertEqual(Spots.words, ["larvae": "Larvae", "pupae": "Pupae"])
        XCTAssertEqual(Spots.letters, ["larvae": "L", "pupae": "P"])
        XCTAssertEqual(Spots.buttonWords, "Larvae / pupae")
        XCTAssertEqual(Spots.howWords, "Move the map until the pin is on the spot.")
    }

    // MARK: - Kept on the iPad

    func testMarksAreKeptAndComeBackAsTheyWere() throws {
        let book = SpotBook(shelf: "test-" + UUID().uuidString)
        defer { book.empty() }
        XCTAssertEqual(book.load(), [])
        let made = try XCTUnwrap(Spots.make(id: "id-9", who: login, name: "Sam Field", kind: "larvae", lat: 40.5, lon: -100.5, place: here, now: noon))
        XCTAssertTrue(book.save([made, spot(2, sent: true)]))
        XCTAssertEqual(book.load(), [made, spot(2, sent: true)])
    }
}
