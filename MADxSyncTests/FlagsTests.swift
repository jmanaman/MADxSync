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

    // ---- kept on this iPad until there is signal ----

    private func kept(_ n: Int, who: String = "sam@x.test") -> KeptFlag {
        KeptFlag(id: "id-\(n)", who: who, by: "Sam Field", lat: 40, lon: -100, note: "wasp nest", at: "2026-12-24T12:00:00.000Z")
    }

    func testAFlagDroppedWithNoSignalIsKept() throws {
        let made = try XCTUnwrap(Flags.make(id: "ABC-1", who: "sam@x.test", name: "Sam Field", lat: 40.5, lon: -100.5, note: "  " + String(repeating: "a", count: 200), now: noon))
        XCTAssertEqual(made.id, "abc-1")
        XCTAssertEqual(made.note.count, 140)
        XCTAssertEqual(made.at, "2026-12-24T12:00:00.000Z")
        XCTAssertFalse(made.remove)
        XCTAssertNil(Flags.make(id: "a", who: "", name: "Sam Field", lat: 40, lon: -100, note: "", now: noon), "nobody signed in")
        XCTAssertNil(Flags.make(id: "a", who: "sam@x.test", name: "", lat: 40, lon: -100, note: "", now: noon), "no name")
        XCTAssertNil(Flags.make(id: "a", who: "sam@x.test", name: "Sam Field", lat: 140, lon: -100, note: "", now: noon), "not on the earth")
        // Dropped again after a refusal: one flag, and the new one stands.
        var old = kept(1); old.refused = true
        XCTAssertEqual(Flags.keep([old, kept(2)], kept(1)), [kept(2), kept(1)])
        XCTAssertEqual(Flags.asHub(kept(1)), HubFlag(id: "id-1", lat: 40, lon: -100, note: "wasp nest", by: "Sam Field", at: "2026-12-24T12:00:00.000Z"))
    }

    func testWhatGoesToTheHubAndWhatHeSees() {
        var no = kept(3); no.refused = true
        let remove = KeptFlag(id: "id-9", who: "sam@x.test", by: "Sam Field", at: "2026-12-24T12:00:00.000Z", remove: true)
        let all = [kept(1), kept(2, who: "pat@x.test"), no, remove]
        let mine = Flags.mine(all, who: "sam@x.test")
        XCTAssertEqual(mine.map { $0.id }, ["id-1", "id-3", "id-9"], "another login's flags on \(Phone.here) are not his")
        XCTAssertEqual(Flags.mine(all, who: ""), [])
        XCTAssertEqual(Flags.toDrop(mine).map { $0.id }, ["id-1"], "a refused flag is not sent again")
        XCTAssertEqual(Flags.toRemove(mine).map { $0.id }, ["id-9"])
        XCTAssertEqual(Flags.waiting(mine).map { $0.id }, ["id-1", "id-3"], "drawn dashed; a removal is not a flag")
        // The Hub's list as he sees it: the one he removed is off at once, and his own waiting one is not drawn twice.
        XCTAssertEqual(Flags.shown([flag(1), flag(5), flag(9)], mine).map { $0.id }, ["id-5"])
        XCTAssertEqual(Flags.refused(all, "id-1")[0].refused, true)
        XCTAssertEqual(Flags.gone(all, "id-1").map { $0.id }, ["id-2", "id-3", "id-9"])
    }

    func testRemovingAFlagWithNoSignal() {
        // One still waiting here was never at the Hub: it is forgotten, and the Hub is told nothing.
        XCTAssertEqual(Flags.removed([kept(1), kept(2)], id: "ID-1", who: "sam@x.test", name: "Sam Field", now: noon), [kept(2)])
        // One of the Hub's: kept, to tell the Hub. Once.
        let once = Flags.removed([kept(2)], id: "ID-7", who: "sam@x.test", name: "Sam Field", now: noon)
        XCTAssertEqual(once, [kept(2), KeptFlag(id: "id-7", who: "sam@x.test", by: "Sam Field", at: "2026-12-24T12:00:00.000Z", remove: true)])
        XCTAssertEqual(Flags.removed(once, id: "id-7", who: "sam@x.test", name: "Sam Field", now: noon), once)
        XCTAssertEqual(Flags.removed([], id: "id-7", who: "", name: "", now: noon), [], "nobody signed in")
    }

    func testTheWaitingWords() {
        var no = kept(3); no.refused = true
        let remove = KeptFlag(id: "id-9", who: "sam@x.test", by: "Sam Field", at: "", remove: true)
        XCTAssertEqual(Flags.leftWords([]), "")
        XCTAssertEqual(Flags.leftWords([kept(1)]), "1 flag waiting to send.")
        XCTAssertEqual(Flags.leftWords([kept(1), kept(2), remove, no]), "2 flags waiting to send. 1 removed flag waiting to send. The Hub would not take 1 flag. Tell the office.")
    }

    func testTheBookKeepsThem() {
        let book = FlagBook(shelf: "test-flags")
        book.empty()
        XCTAssertEqual(book.load(), [])
        XCTAssertTrue(book.save([kept(1), kept(2)]))
        XCTAssertEqual(book.load(), [kept(1), kept(2)])
        book.empty()
        XCTAssertEqual(book.load(), [])
    }

    func testTheWords() {
        XCTAssertEqual(Flags.whoWords(flag(1, at: "2026-12-24T09:05:00+00:00"), now: noon, calendar: utc), "Dropped by Sam Field \u{00B7} today 9:05 AM")
        XCTAssertEqual(Flags.whoWords(flag(1, at: "2026-12-22T15:40:00+00:00"), now: noon, calendar: utc), "Dropped by Sam Field \u{00B7} Dec 22 3:40 PM")
        XCTAssertEqual(Flags.buttonWords, "Drop a flag")
        XCTAssertEqual(Flags.whereWords, "Move the map until the pin stands on it.")
        XCTAssertEqual(Flags.nextWords, "Next: say what it is")
        XCTAssertEqual(Flags.dropWords, "Drop the flag")
        XCTAssertEqual(Flags.removeWords, "Remove this flag")
        XCTAssertEqual(Flags.keptWords, "No signal. The flag is kept on \(Phone.here). It drops by itself when signal returns.")
        // He is never told to tap again (Dec 24 2026).
        for words in [Flags.keptWords, Flags.notKeptWords, Flags.waitingWords, Flags.refusedWords, Flags.sentWords] {
            XCTAssertFalse(words.lowercased().contains("again"), words)
        }
        XCTAssertEqual(Flags.noteMost, 140)
    }
}
