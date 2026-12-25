//
//  FlagsTests.swift
//  MADxSyncTests
//
//  FLAGS (App 17): reading what the Hub answers, which flags still stand, what goes
//  to the Hub, and the words. The same rules as the field page (js/fieldPage.js, "flags").
//
//  Nothing here draws a screen or talks to anything. Names, ids and places are made up.
//
//  Added Dec 24 2026 with App 17.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class FlagsTests: XCTestCase {

    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        return c
    }
    private func at(_ text: String) -> Date { Date(timeIntervalSince1970: (Answers.ms(text) ?? 0) / 1000) }
    private var noon: Date { at("2026-12-24T12:00:00Z") }
    private func flag(_ n: Int, at when: String = "2026-12-24T09:00:00+00:00", note: String = "wasp nest") -> HubFlag {
        HubFlag(id: "id-\(n)", lat: 40, lon: -100, note: note, by: "Sam Field", at: when)
    }

    func testTheHubsListIsReadAndNothingBackMeansNothingChanged() throws {
        let sent: [String: Any] = ["stamp": "2026-12-24 09:00:00+00", "days": 7,
                                   "flags": [["id": "AAA-1", "lat": 40.5, "lon": -100.5, "note": "wasp nest", "by": "Sam Field", "at": "2026-12-24T09:00:00+00:00"],
                                             ["id": "bbb-2", "lat": 41, "lon": -101], ["id": "ccc-3", "note": "no place"]]]
        let answer = try XCTUnwrap(Flags.answer(try JSONSerialization.data(withJSONObject: sent)))
        XCTAssertEqual(answer, .fresh(flags: [HubFlag(id: "aaa-1", lat: 40.5, lon: -100.5, note: "wasp nest", by: "Sam Field", at: "2026-12-24T09:00:00+00:00"),
                                              HubFlag(id: "bbb-2", lat: 41, lon: -101, note: "", by: "", at: "")],
                                      stamp: "2026-12-24 09:00:00+00", days: 7), "a flag with no place is left off")
        XCTAssertEqual(Flags.answer(Data("null".utf8)), .unchanged, "no flag was dropped or removed since: nothing is handed over")
        XCTAssertNil(Flags.answer(Data("{\"message\":\"no\"}".utf8)))
        XCTAssertNil(Flags.answer(Data("oops".utf8)))
        // The Hub did not say how many days: seven.
        let plain = try XCTUnwrap(Flags.answer(try JSONSerialization.data(withJSONObject: ["stamp": "s", "flags": [[String: Any]]()] as [String: Any])))
        XCTAssertEqual(plain, .fresh(flags: [], stamp: "s", days: 7))
    }

    func testAFlagClearsItselfAfterItsDays() {
        let all = [flag(1), flag(2, at: "2026-12-17T12:30:00+00:00"), flag(3, at: "2026-12-17T11:30:00+00:00"), flag(4, at: "not a time")]
        XCTAssertEqual(Flags.standing(all, days: 7, now: noon).map { $0.id }, ["id-1", "id-2"], "seven days from when it was dropped, by the iPad's own clock")
        XCTAssertEqual(Flags.standing(all, days: 3, now: noon).map { $0.id }, ["id-1"], "the Hub's own number of days")
    }

    func testAFlagAsTheHubsDoorTakesIt() throws {
        let wire = Flags.wire(id: "ABC-1", lat: 40.5, lon: -100.5, note: String(repeating: "a", count: 200), by: "Sam Field")
        XCTAssertEqual(Set(wire.keys), ["id", "lat", "lon", "note", "by"])
        XCTAssertEqual(wire["id"] as? String, "abc-1")
        XCTAssertEqual(wire["lat"] as? Double, 40.5)
        XCTAssertEqual((wire["note"] as? String)?.count, 140, "no more than the Hub keeps")
        XCTAssertEqual(wire["by"] as? String, "Sam Field")
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: ["p_flag": wire]))
    }

    func testTheFlagHeDroppedIsDrawnAtOnce() {
        let now = Flags.dropped([flag(1), flag(2)], id: "ID-2", lat: 41, lon: -101, note: "  new words  ", by: "Sam Field", now: noon)
        XCTAssertEqual(now.map { $0.id }, ["id-2", "id-1"], "first, and once: a send tried again is one flag, not two")
        XCTAssertEqual(now[0].note, "new words")
        XCTAssertEqual(now[0].lat, 41)
        XCTAssertEqual(now[0].at, "2026-12-24T12:00:00.000Z")
    }

    func testTheWords() {
        XCTAssertEqual(Flags.whoWords(flag(1, at: "2026-12-24T09:05:00+00:00"), now: noon, calendar: utc), "Dropped by Sam Field \u{00B7} today 9:05 AM")
        XCTAssertEqual(Flags.whoWords(flag(1, at: "2026-12-22T15:40:00+00:00"), now: noon, calendar: utc), "Dropped by Sam Field \u{00B7} Dec 22 3:40 PM")
        XCTAssertEqual(Flags.buttonWords, "Drop a flag")
        XCTAssertEqual(Flags.whereWords, "Move the map until the pin stands on it.")
        XCTAssertEqual(Flags.nextWords, "Next: say what it is")
        XCTAssertEqual(Flags.dropWords, "Drop the flag")
        XCTAssertEqual(Flags.removeWords, "Remove this flag")
        XCTAssertEqual(Flags.notSentWords, "No signal. Not sent. Tap again.")
        XCTAssertEqual(Flags.noteMost, 140)
    }
}
