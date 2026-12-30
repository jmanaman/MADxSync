//
//  AddSourceTests.swift
//  MADxSyncTests
//
//  ADD A SOURCE (App 18): what can be built, what is kept on the iPad, what goes to
//  the Hub, what the Hub hands back, and the words. The same rules as the field page
//  (js/fieldPage.js, "add a source") and the Hub's door (field_add_source).
//
//  Nothing here draws a screen or talks to anything. Names, ids and places are made up.
//
//  Added Dec 24 2026 with App 18.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class AddSourceTests: XCTestCase {

    private var noon: Date { Date(timeIntervalSince1970: (Answers.ms("2026-12-24T12:00:00Z") ?? 0) / 1000) }
    private let who = "sam@x.test"
    private func make(_ kind: String, at: [Double]? = nil, corners: [[Double]] = [], name: String = "", note: String = "", id: String = "ABC-1") -> NewSource? {
        Adds.make(id: id, who: who, by: "Sam Field", kind: kind, at: at, corners: corners, name: name, note: note, now: noon)
    }
    private let square: [[Double]] = [[40, -100], [40, -99.999], [40.001, -99.999], [40.001, -100]]

    func testTheKindsAndTheirCorners() {
        XCTAssertEqual(Adds.kinds.map { $0.kind }, ["pointsite", "stormdrain", "polyline", "polygon"], "the field page's, in its order")
        XCTAssertEqual(Adds.kinds.map { $0.word }, ["ps", "sd", "polyline", "polygon"])
        XCTAssertEqual([nil, "pointsite", "stormdrain", "polyline", "polygon"].map { Adds.need($0) }, [0, 0, 0, 2, 3])
        XCTAssertFalse(Adds.isShape("stormdrain"))
        XCTAssertTrue(Adds.isShape("polyline"))
        // Enough on the map to go on to its name?
        XCTAssertFalse(Adds.placed(nil, corners: 9), "no kind yet")
        XCTAssertTrue(Adds.placed("pointsite", corners: 0))
        XCTAssertFalse(Adds.placed("polyline", corners: 1))
        XCTAssertTrue(Adds.placed("polyline", corners: 2))
        XCTAssertFalse(Adds.placed("polygon", corners: 2))
        XCTAssertTrue(Adds.placed("polygon", corners: 3))
        XCTAssertEqual(Adds.most, 200, "the Hub takes no more corners")
    }

    func testAPointIsBuilt() throws {
        let made = try XCTUnwrap(make("stormdrain", at: [40.5, -100.5], name: "  " + String(repeating: "n", count: 100), note: String(repeating: "x", count: 400)))
        XCTAssertEqual(made.id, "abc-1")
        XCTAssertEqual(made.lat, 40.5)
        XCTAssertEqual(made.lon, -100.5)
        XCTAssertEqual(made.points, [])
        XCTAssertEqual(made.name.count, 80, "no more than the Hub keeps")
        XCTAssertEqual(made.note.count, 300)
        XCTAssertEqual(made.at, "2026-12-24T12:00:00.000Z")
        XCTAssertNil(make("pointsite"), "no place")
        XCTAssertNil(make("pointsite", at: [0, 0]), "the Hub takes 0, 0 for no place at all")
        XCTAssertNil(make("pointsite", at: [140, -100]), "not on the earth")
        XCTAssertNil(make("pond", at: [40, -100]), "not a kind")
        XCTAssertNil(Adds.make(id: "a", who: "", by: "Sam Field", kind: "pointsite", at: [40, -100], corners: [], name: "", note: "", now: noon), "nobody signed in")
        XCTAssertNil(Adds.make(id: "a", who: who, by: "", kind: "pointsite", at: [40, -100], corners: [], name: "", note: "", now: noon), "the Hub needs the name of who sent it")
    }

    func testAShapeIsBuiltFromItsCornersInHisOrder() throws {
        let field = try XCTUnwrap(make("polygon", corners: square, name: "Back lot"))
        XCTAssertEqual(field.points, square)
        XCTAssertNil(field.lat)
        XCTAssertNil(make("polygon", corners: Array(square.prefix(2))), "a field needs three corners")
        XCTAssertNotNil(make("polyline", corners: Array(square.prefix(2))))
        XCTAssertNil(make("polyline", corners: Array(square.prefix(1))), "a ditch needs two")
        XCTAssertNil(make("polyline", corners: [[40, -100], [0, 0]]), "a corner that is no place")
        XCTAssertNil(make("polyline", corners: [[40, -100], [40]]), "a corner that is not a place")
        XCTAssertNil(make("polyline", corners: Array(repeating: [40, -100], count: 201)), "more corners than the Hub takes")
        XCTAssertNotNil(make("polyline", corners: Array(repeating: [40, -100], count: 200)))
    }

    func testASourceAsTheHubsDoorTakesIt() throws {
        let point = Adds.wire(try XCTUnwrap(make("pointsite", at: [40.5, -100.5], name: "Pump", note: "by the gate")))
        XCTAssertEqual(Set(point.keys), ["id", "kind", "name", "note", "by", "lat", "lon"])
        XCTAssertEqual(point["id"] as? String, "abc-1")
        XCTAssertEqual(point["kind"] as? String, "pointsite")
        XCTAssertEqual(point["by"] as? String, "Sam Field")
        XCTAssertEqual(point["lat"] as? Double, 40.5)
        XCTAssertEqual(point["lon"] as? Double, -100.5)
        let shape = Adds.wire(try XCTUnwrap(make("polygon", corners: square)))
        XCTAssertEqual(Set(shape.keys), ["id", "kind", "name", "note", "by", "points"], "a shape goes as its corners, with no lat or lon")
        XCTAssertEqual(shape["points"] as? [[Double]], square, "each lat then lon, in his order")
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: ["p_source": shape]))
    }

    func testWhatIsKeptAndWhatIsSent() throws {
        let one = try XCTUnwrap(make("pointsite", at: [40, -100], id: "id-1"))
        let two = try XCTUnwrap(make("polygon", corners: square, id: "id-2"))
        let other = try XCTUnwrap(Adds.make(id: "id-3", who: "pat@x.test", by: "Pat Made-up", kind: "pointsite", at: [40, -100], corners: [], name: "", note: "", now: noon))
        var no = one; no.refused = true
        // Sent again after a refusal: one source, and the new one stands.
        XCTAssertEqual(Adds.keep([no, two], one), [two, one])
        let all = Adds.refused([one, two, other], "id-2")
        XCTAssertEqual(all.map { $0.refused }, [false, true, false])
        let mine = Adds.mine(all, who: who)
        XCTAssertEqual(mine.map { $0.id }, ["id-1", "id-2"], "another login's on \(Phone.here) are not his")
        XCTAssertEqual(Adds.mine(all, who: ""), [])
        XCTAssertEqual(Adds.toSend(mine).map { $0.id }, ["id-1"], "a refused one is not sent again")
        XCTAssertEqual(Adds.gone(all, "id-1").map { $0.id }, ["id-2", "id-3"])
        XCTAssertEqual(Adds.leftWords([]), "")
        XCTAssertEqual(Adds.leftWords([one]), "1 new source waiting to send.")
        XCTAssertEqual(Adds.leftWords(mine + [one]), "2 new sources waiting to send. The Hub would not take 1 new source. Tell the office.")
    }

    func testTheHubsListOfWhatIsWaitingIsRead() throws {
        let sent: [Any] = [["id": "AAA-1", "kind": "pointsite", "name": "Pump", "lat": 40.5, "lon": -100.5],
                           ["id": "bbb-2", "kind": "polygon", "name": "", "points": square],
                           ["id": "ccc-3", "kind": "polyline", "name": "one corner", "points": [[40, -100]]],
                           ["id": "ddd-4", "kind": "pointsite", "name": "no place"],
                           ["kind": "pointsite", "lat": 40, "lon": -100], "junk"]
        let list = try XCTUnwrap(Adds.pending(try JSONSerialization.data(withJSONObject: sent)))
        XCTAssertEqual(list, [HubPending(id: "aaa-1", kind: "pointsite", name: "Pump", lat: 40.5, lon: -100.5),
                              HubPending(id: "bbb-2", kind: "polygon", name: "", points: square)], "one with nothing to draw is left off")
        XCTAssertEqual(Adds.pending(Data("[]".utf8)), [])
        XCTAssertNil(Adds.pending(Data("{\"message\":\"no\"}".utf8)))
        XCTAssertNil(Adds.pending(Data("null".utf8)))
        // Where its "+" stands: the point, or a shape's first corner.
        XCTAssertEqual(Adds.foot(list[0])?.lat, 40.5)
        XCTAssertEqual(Adds.foot(list[1])?.lon, -100)
        XCTAssertNil(Adds.foot(HubPending(id: "x", kind: "pointsite", name: "")))
        // One of his own still on this iPad is drawn once (as his), not twice.
        let own = try XCTUnwrap(make("pointsite", at: [40.5, -100.5], id: "aaa-1"))
        XCTAssertEqual(Adds.shown(list, [own]).map { $0.id }, ["bbb-2"])
        XCTAssertEqual(Adds.asHub(own), HubPending(id: "aaa-1", kind: "pointsite", name: "", lat: 40.5, lon: -100.5))
    }

    func testTheBookKeepsThem() throws {
        let book = AddBook(shelf: "test-adds")
        book.empty()
        XCTAssertEqual(book.load(), [])
        let kept = [try XCTUnwrap(make("pointsite", at: [40, -100], id: "id-1")), try XCTUnwrap(make("polygon", corners: square, id: "id-2"))]
        XCTAssertTrue(book.save(kept))
        XCTAssertEqual(book.load(), kept)
        book.empty()
        XCTAssertEqual(book.load(), [])
    }

    func testTheWords() {
        XCTAssertEqual(Adds.howWords(nil), "What is it? Then move the map until the pin stands on it.")
        XCTAssertEqual(Adds.howWords("stormdrain"), "Move the map until the pin stands on it.")
        XCTAssertEqual(Adds.howWords("polygon"), "Put the pin on a corner, tap Add corner. Go round in order.")
        XCTAssertEqual(Adds.countWords("polygon", corners: 0), "0 corners. It needs 3 or more.")
        XCTAssertEqual(Adds.countWords("polyline", corners: 1), "1 corner. It needs 2 or more.")
        XCTAssertEqual(Adds.countWords("polygon", corners: 4), "4 corners.")
        XCTAssertEqual(Adds.titleWords("Storm Drain"), "New storm drain")
        XCTAssertEqual(Adds.word("polygon", ["polygon": "Field"]), "Field")
        XCTAssertEqual(Adds.word("polygon", [:]), "")
        XCTAssertEqual(Adds.buttonWords, "Add a source")
        XCTAssertEqual(Adds.sendWords, "Send to the office")
        XCTAssertEqual(Adds.sentWords, "Sent to the office. It shows grey on your map until they add it.")
        XCTAssertEqual(Adds.officeWords, "Waiting for the office. Not a source yet.")
        // He is never told to tap again (Dec 24 2026).
        for words in [Adds.keptWords, Adds.notKeptWords, Adds.signalWords, Adds.refusedWords, Adds.sentWords] {
            XCTAssertFalse(words.lowercased().contains("again"), words)
        }
    }
}
