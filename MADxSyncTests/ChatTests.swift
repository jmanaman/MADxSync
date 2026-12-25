//
//  ChatTests.swift
//  MADxSyncTests
//
//  CHAT ON A SOURCE (App 16): what can be a line, what goes to the Hub, reading
//  what the Hub answers, what the card shows, the bubbles, and the words. The same
//  rules as the field page (js/fieldPage.js, "chat on a source").
//
//  Nothing here draws a screen or talks to anything. Names, ids and words are made up.
//
//  Added Dec 24 2026 with App 16.
//

import XCTest
import Foundation
import CoreLocation
@testable import MADxSync

@MainActor
final class ChatTests: XCTestCase {

    private let login = "login-a"
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        return c
    }
    private func at(_ text: String) -> Date { Date(timeIntervalSince1970: (Answers.ms(text) ?? 0) / 1000) }
    private var noon: Date { at("2026-12-24T12:00:00Z") }

    private func line(_ n: Int, source: String = "f-12", kind: String = "polygon", refused: Bool = false,
                      at when: String = "2026-12-24T11:00:00.000Z", who: String? = nil) -> ChatLine {
        ChatLine(id: "id-\(n)", who: who ?? login, kind: kind, source: source, words: "line \(n)", by: "Sam Field", at: when, refused: refused)
    }
    private func hub(_ n: Int, at when: String = "2026-12-24T09:00:00+00:00") -> HubChatLine {
        HubChatLine(id: "hub-\(n)", words: "hub line \(n)", by: "Pat Office", at: when)
    }

    // MARK: - Writing

    func testALineCarriesItsSourceHisNameAndWhen() throws {
        let made = try XCTUnwrap(Chat.make(id: "ABCDEF00-2222-4333-8444-555555555555", who: login, name: "Sam Field", kind: "polygon", source: "F-12",
                                           words: "  gate code changed  ", now: noon))
        XCTAssertEqual(made.id, "abcdef00-2222-4333-8444-555555555555")
        XCTAssertEqual(made.source, "f-12", "the source's id in small letters, as the Hub keeps it")
        XCTAssertEqual(made.kind, "polygon")
        XCTAssertEqual(made.words, "gate code changed", "no space at either end")
        XCTAssertEqual(made.by, "Sam Field")
        XCTAssertEqual(made.at, "2026-12-24T12:00:00.000Z")
        XCTAssertFalse(made.refused)
        // No more than 200 letters go.
        let long = try XCTUnwrap(Chat.make(id: "x", who: login, name: "Sam Field", kind: "polygon", source: "F-12", words: String(repeating: "a", count: 300), now: noon))
        XCTAssertEqual(long.words.count, 200)
    }

    func testWhatCannotBeALine() {
        func make(who: String = "login-a", name: String = "Sam Field", source: String = "F-12", words: String = "hello") -> ChatLine? {
            Chat.make(id: "x", who: who, name: name, kind: "polygon", source: source, words: words, now: noon)
        }
        XCTAssertNotNil(make())
        XCTAssertNil(make(who: ""))
        XCTAssertNil(make(name: ""), "a line goes under his name")
        XCTAssertNil(make(source: ""))
        XCTAssertNil(make(words: "   \n "), "nothing but space is not a line")
    }

    func testWhatGoesToTheHub() throws {
        let all = [line(1), line(2, refused: true), line(3, who: "login-b"), line(4, source: "f-13")]
        let mine = Chat.mine(all, who: login)
        XCTAssertEqual(mine.map { $0.id }, ["id-1", "id-2", "id-4"])
        XCTAssertEqual(Chat.toSend(mine).map { $0.id }, ["id-1", "id-4"], "not one the Hub refused")
        XCTAssertEqual(Chat.toSend((0..<80).map { line($0) }).count, 50, "the Hub takes no more at a time")
        let wire = Chat.wire(line(1))
        XCTAssertEqual(Set(wire.keys), ["id", "kind", "source", "words", "by", "at"])
        XCTAssertEqual(wire["source"] as? String, "f-12")
        XCTAssertEqual(wire["words"] as? String, "line 1")
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: ["p_lines": [wire]]))
        // The Hub holds it: the iPad lets it go. The Hub refused it: it stays, marked.
        XCTAssertEqual(Chat.held(all, ["id-1", "id-4"]).map { $0.id }, ["id-2", "id-3"])
        XCTAssertEqual(Chat.refused(all, "id-1").map { $0.refused }, [true, true, false, false])
    }

    func testHisLinesStillOnTheIPadForOneSourceNewestFirst() {
        let mine = [line(1, at: "2026-12-24T09:00:00.000Z"), line(2, at: "2026-12-24T11:00:00.000Z"), line(3, source: "f-13"), line(4, kind: "ps")]
        XCTAssertEqual(Chat.waiting(mine, kind: "polygon", source: "F-12").map { $0.id }, ["id-2", "id-1"], "whatever the letter case of the id asked for")
        XCTAssertTrue(Chat.waiting(mine, kind: "polyline", source: "f-12").isEmpty)
    }

    // MARK: - Reading the Hub

    func testTheCountsAreReadAndNothingBackMeansNothingChanged() throws {
        let sent: [String: Any] = ["stamp": "2026-12-24 11:00:00+00", "counts": [["kind": "polygon", "id": "F-12", "n": 4, "new": ["2026-12-24T10:00:00+00:00"]],
                                                                                 ["kind": "sd", "id": "sd-1", "n": 1], ["kind": "ps"]]]
        let answer = try XCTUnwrap(Chat.counts(try JSONSerialization.data(withJSONObject: sent)))
        XCTAssertEqual(answer, .fresh(counts: [ChatCount(kind: "polygon", id: "f-12", n: 4, fresh: ["2026-12-24T10:00:00+00:00"]),
                                               ChatCount(kind: "sd", id: "sd-1", n: 1, fresh: [])], stamp: "2026-12-24 11:00:00+00"))
        XCTAssertEqual(Chat.counts(Data("null".utf8)), .unchanged, "nothing was said or cleared since: nothing is handed over")
        XCTAssertNil(Chat.counts(Data("{\"message\":\"no\"}".utf8)))
        XCTAssertNil(Chat.counts(Data("oops".utf8)))
    }

    func testHowManyLinesASourceHas() {
        let counts = [ChatCount(kind: "polygon", id: "f-12", n: 4, fresh: [])]
        XCTAssertEqual(Chat.count(counts, kind: "polygon", source: "F-12"), 4)
        XCTAssertEqual(Chat.count(counts, kind: "polygon", source: "F-13"), 0, "told, and it has none: the Hub is not asked for its words")
        XCTAssertEqual(Chat.count(counts, kind: "ps", source: "F-12"), 0)
        XCTAssertNil(Chat.count(nil, kind: "polygon", source: "F-12"), "not told yet")
    }

    func testTheLinesOfASourceAreReadAsTheyCame() throws {
        let sent: [[String: Any]] = [["id": "AAA-1", "words": "gate code changed", "by": "Pat Office", "at": "2026-12-24T09:00:00+00:00", "from": "hub"],
                                     ["id": "bbb-2", "words": "ok"], ["words": "no id"]]
        XCTAssertEqual(Chat.lines(try JSONSerialization.data(withJSONObject: sent)),
                       [HubChatLine(id: "aaa-1", words: "gate code changed", by: "Pat Office", at: "2026-12-24T09:00:00+00:00"), HubChatLine(id: "bbb-2", words: "ok", by: "", at: "")])
        XCTAssertEqual(Chat.lines(Data("[]".utf8)), [])
        XCTAssertNil(Chat.lines(Data("{}".utf8)))
    }

    // MARK: - The card

    func testTheCardShowsHisOwnWaitingLinesFirstThenTheHubs() {
        let card = Chat.card(waiting: [line(1)], hub: [hub(1), hub(2)], count: 2, failed: false)
        XCTAssertEqual(card.lines.map { $0.id }, ["id-1", "hub-1", "hub-2"])
        XCTAssertEqual(card.lines.map { $0.waiting }, [true, false, false])
        XCTAssertEqual(card.note, "")
    }

    func testWhatStandsInPlaceOfTheLines() {
        XCTAssertEqual(Chat.card(waiting: [], hub: nil, count: 3, failed: false).note, "Reading...")
        XCTAssertEqual(Chat.card(waiting: [], hub: nil, count: nil, failed: false).note, "Reading...", "not told how many yet: it is asked")
        XCTAssertEqual(Chat.card(waiting: [], hub: nil, count: 3, failed: true).note, "3 lines in the Hub. No signal: cannot be read now.")
        XCTAssertEqual(Chat.card(waiting: [], hub: nil, count: 1, failed: true).note, "1 line in the Hub. No signal: cannot be read now.")
        XCTAssertEqual(Chat.card(waiting: [], hub: nil, count: nil, failed: true).note, "No signal. The chat cannot be read now.")
        XCTAssertEqual(Chat.card(waiting: [], hub: [], count: 0, failed: false).note, "Nothing written yet.")
        XCTAssertEqual(Chat.card(waiting: [], hub: nil, count: 0, failed: false).note, "Nothing written yet.", "told it has none: nothing is read")
        // His own line shows even when the Hub's cannot be read.
        let offline = Chat.card(waiting: [line(1)], hub: nil, count: 3, failed: true)
        XCTAssertEqual(offline.lines.map { $0.id }, ["id-1"])
        XCTAssertEqual(offline.note, "3 lines in the Hub. No signal: cannot be read now.")
    }

    func testTheWordsUnderALine() {
        let said = ShownChat(id: "a", words: "w", by: "Pat Office", at: "2026-12-24T09:05:00+00:00", waiting: false, refused: false)
        XCTAssertEqual(Chat.footWords(said, now: noon, calendar: utc), "Pat Office \u{00B7} today 9:05 AM")
        let waiting = ShownChat(id: "a", words: "w", by: "Sam Field", at: "2026-12-23T15:40:00.000Z", waiting: true, refused: false)
        XCTAssertEqual(Chat.footWords(waiting, now: noon, calendar: utc), "Sam Field \u{00B7} Dec 23 3:40 PM \u{00B7} waiting to send")
        let refused = ShownChat(id: "a", words: "w", by: "Sam Field", at: "2026-12-24T09:05:00.000Z", waiting: true, refused: true)
        XCTAssertEqual(Chat.footWords(refused, now: noon, calendar: utc), "Sam Field \u{00B7} today 9:05 AM \u{00B7} the Hub would not take it")
        XCTAssertEqual(Chat.olderWords(7), "Show older (7)")
        XCTAssertEqual(Chat.shown, 3)
        XCTAssertEqual(Chat.headWords, "Chat")
        XCTAssertEqual(Chat.writeWords, "Write to the other techs")
        XCTAssertEqual(Chat.askWords, "Clear this line?")
    }

    func testTheCountStillOnTheIPad() {
        XCTAssertEqual(Chat.leftWords(Chat.left([line(1), line(2)], now: noon)), "2 chat lines waiting to send.")
        XCTAssertEqual(Chat.leftWords(Chat.left([line(1)], now: noon)), "1 chat line waiting to send.")
        XCTAssertEqual(Chat.leftWords(Chat.left([], now: noon)), "")
        XCTAssertEqual(Chat.leftWords(Chat.left([line(1, at: "2026-12-23T11:00:00.000Z")], now: noon)), "1 chat line waiting to send, for more than a day. Get signal.")
        XCTAssertEqual(Chat.leftWords(Chat.left([line(1, refused: true)], now: noon)), "The Hub would not take 1 chat line. Open the source to see which.")
    }

    // MARK: - The bubbles

    func testABubbleCountsTheLinesOfTheLastDayAndFadesByItself() {
        let counts = [ChatCount(kind: "polygon", id: "f-12", n: 5, fresh: ["2026-12-24T10:00:00+00:00", "2026-12-23T13:00:00+00:00", "2026-12-23T11:00:00+00:00"]),
                      ChatCount(kind: "sd", id: "sd-1", n: 2, fresh: ["2026-12-22T10:00:00+00:00"]),
                      ChatCount(kind: "ps", id: "p-1", n: 1, fresh: [])]
        let bubbles = Chat.bubbles(counts, [], now: noon)
        XCTAssertEqual(bubbles, [ChatBubble(kind: "polygon", id: "f-12", n: 2, wait: false)],
                       "two of the field's five lines are from the last 24 hours; the drain's and the point's are all older: no bubble, the lines stay on the card")
        // An hour and a half later the older of the two has had its day.
        XCTAssertEqual(Chat.bubbles(counts, [], now: at("2026-12-24T13:30:00Z")).first?.n, 1)
        XCTAssertTrue(Chat.bubbles(counts, [], now: at("2026-12-26T12:00:00Z")).isEmpty)
    }

    func testHisOwnWaitingLinesAreCountedOnTop() {
        let counts = [ChatCount(kind: "polygon", id: "f-12", n: 1, fresh: ["2026-12-24T10:00:00+00:00"])]
        let bubbles = Chat.bubbles(counts, [line(1), line(2, source: "f-13"), line(3, source: "f-14", at: "2026-12-22T11:00:00.000Z")], now: noon)
        XCTAssertEqual(bubbles, [ChatBubble(kind: "polygon", id: "f-12", n: 2, wait: false), ChatBubble(kind: "polygon", id: "f-13", n: 1, wait: true)],
                       "on a source the Hub has lines for: one more. On one it has none for: a bubble of its own, marked as waiting. An old waiting line: none")
        XCTAssertTrue(Chat.bubbles(nil, [], now: noon).isEmpty)
        XCTAssertEqual(Chat.bubbleWords(7), "7")
        XCTAssertEqual(Chat.bubbleWords(140), "99+")
        XCTAssertEqual(Chat.from, ["polygon": 12, "polyline": 12, "ps": 12, "sd": 14])
    }

    func testWhereASourcesBubbleStands() throws {
        let spot = CLLocationCoordinate2D(latitude: 40.5, longitude: -100.5)
        let point = MapSource(n: 0, kind: "ps", id: "P-1", color: "#00ff88", areas: [], lines: [], point: spot)
        XCTAssertEqual(FieldStore.centre(of: point)?.latitude, 40.5)
        let ring = [CLLocationCoordinate2D(latitude: 40, longitude: -100), CLLocationCoordinate2D(latitude: 40, longitude: -99.98),
                    CLLocationCoordinate2D(latitude: 40.02, longitude: -99.98), CLLocationCoordinate2D(latitude: 40.02, longitude: -100)]
        let field = MapSource(n: 1, kind: "polygon", id: "F-1", color: "#00ff88", areas: [[ring]], lines: [], point: nil)
        let middle = try XCTUnwrap(FieldStore.centre(of: field))
        XCTAssertEqual(middle.latitude, 40.01, accuracy: 0.000001)
        XCTAssertEqual(middle.longitude, -99.99, accuracy: 0.000001)
        let ditch = MapSource(n: 2, kind: "polyline", id: "D-1", color: "#00ff88", areas: [], lines: [[ring[0], ring[2]]], point: nil)
        XCTAssertEqual(try XCTUnwrap(FieldStore.centre(of: ditch)).latitude, 40.01, accuracy: 0.000001)
        XCTAssertNil(FieldStore.centre(of: MapSource(n: 3, kind: "polygon", id: "F-2", color: "#00ff88", areas: [], lines: [], point: nil)))
    }

    // MARK: - Kept on the iPad

    func testLinesAreKeptAndComeBackAsTheyWere() {
        let book = ChatBook(shelf: "test-" + UUID().uuidString)
        defer { book.empty() }
        XCTAssertEqual(book.load(), [])
        XCTAssertTrue(book.save([line(1), line(2, refused: true)]))
        XCTAssertEqual(book.load(), [line(1), line(2, refused: true)])
    }
}
