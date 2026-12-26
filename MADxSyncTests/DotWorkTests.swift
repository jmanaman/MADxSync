//
//  DotWorkTests.swift
//  MADxSyncTests
//
//  A DOT'S {"ok":true,"unit_name":"DOT-E4F5","products":[{"id":"p1","name":"Made-up product","unit":"oz"}],"sources":{"fields":[{"id":"F0","name":"F0","points":[[35.99986263736264,-119.50016921867676],[35.99986263736264,-119.49983078132324],[36.00013736263736,-119.49983078132324],[36.00013736263736,-119.50016921867676]]},{"id":"F1","name":"F1","points":[[35.99986263736264,-119.49678484514159],[35.99986263736264,-119.49644640778808],[36.00013736263736,-119.49644640778808],[36.00013736263736,-119.49678484514159]]},{"id":"F3","name":"F3","points":[[35.99986263736264,-119.49001609807128],[35.99986263736264,-119.48967766071776],[36.00013736263736,-119.48967766071776],[36.00013736263736,-119.49001609807128]]}],"polylines":[],"pointSites":[{"id":"S2","name":"S2","lat":36,"lon":-119.49319740919432}],"drains":[]},"drain_near_feet":0,"drain_map_feet":0,"map_near":[],"presses":[{"id":"p0","power_up":1,"row_no":1,"time":"2026-11-08T17:00:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.5,"weak_fix":false,"tags":[]},{"id":"p1","power_up":1,"row_no":1,"time":"2026-11-08T17:10:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.49661562646484,"weak_fix":false,"tags":[]},{"id":"o2","power_up":1,"row_no":1,"time":"2026-11-08T17:20:00Z","kind":"OBSERVED","reach_ft":25,"slot":null,"amount":null,"unit":null,"method":null,"amount_said":null,"lat":36,"lon":-119.49323125292968,"weak_fix":false,"tags":[]}],"breadcrumbs":[{"id":"c3","started_at":"2026-11-08T17:30:00Z","ended_at":"2026-11-08T17:40:00.000Z","kind":"source","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.48998225433593],[36,-119.48971150445311]],"weak_points":0,"tags":[],"sources_looked_up":true}]} WAITING FOR HIS ANSWERS (App 20): what the Hub's own DOT review file,
//  run inside the app, makes of the work the Hub hands over, and the strip's line.
//  The work below is made up (a made-up DOT, places near 40, -100): two spot
//  treatments and a breadcrumb in fields, and an observed press at a point.
//
//  Added Dec 24 2026 with App 20.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class DotWorkTests: XCTestCase {

    private let work = #"""
{"ok":true,"unit_name":"DOT-E4F5","products":[{"id":"p1","name":"Made-up product","unit":"oz"}],"sources":{"fields":[{"id":"F0","name":"F0","points":[[35.99986263736264,-119.50016921867676],[35.99986263736264,-119.49983078132324],[36.00013736263736,-119.49983078132324],[36.00013736263736,-119.50016921867676]]},{"id":"F1","name":"F1","points":[[35.99986263736264,-119.49678484514159],[35.99986263736264,-119.49644640778808],[36.00013736263736,-119.49644640778808],[36.00013736263736,-119.49678484514159]]},{"id":"F3","name":"F3","points":[[35.99986263736264,-119.49001609807128],[35.99986263736264,-119.48967766071776],[36.00013736263736,-119.48967766071776],[36.00013736263736,-119.49001609807128]]}],"polylines":[],"pointSites":[{"id":"S2","name":"S2","lat":36,"lon":-119.49319740919432}],"drains":[]},"drain_near_feet":0,"drain_map_feet":0,"map_near":[],"presses":[{"id":"p0","power_up":1,"row_no":1,"time":"2026-11-08T17:00:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.5,"weak_fix":false,"tags":[]},{"id":"p1","power_up":1,"row_no":1,"time":"2026-11-08T17:10:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.49661562646484,"weak_fix":false,"tags":[]},{"id":"o2","power_up":1,"row_no":1,"time":"2026-11-08T17:20:00Z","kind":"OBSERVED","reach_ft":25,"slot":null,"amount":null,"unit":null,"method":null,"amount_said":null,"lat":36,"lon":-119.49323125292968,"weak_fix":false,"tags":[]}],"breadcrumbs":[{"id":"c3","started_at":"2026-11-08T17:30:00Z","ended_at":"2026-11-08T17:40:00.000Z","kind":"source","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.48998225433593],[36,-119.48971150445311]],"weak_points":0,"tags":[],"sources_looked_up":true}]}
"""#

    func testTheHubsOwnReviewFileSaysWhatThereIsToAsk() throws {
        let book = try FieldBook()
        let offer = try XCTUnwrap(try book.dotOffer(Data(work.utf8)))
        XCTAssertEqual(offer, DotOffer(asked: 5, words: "1 breadcrumb, 2 spot treatments and 1 observed", unit: "DOT-E4F5"),
                       "counted and worded as the review on the upload page does")
        // No work: nothing to ask.
        var none = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(work.utf8)) as? [String: Any])
        none["presses"] = [Any](); none["breadcrumbs"] = [Any]()
        XCTAssertEqual(try book.dotOffer(try JSONSerialization.data(withJSONObject: none))?.asked, 0)
        // Not a review's answer.
        XCTAssertNil(try book.dotOffer(Data(#"{"ok":false,"code":"no_review"}"#.utf8)))
        XCTAssertNil(try book.dotOffer(Data("null".utf8)))
    }

    // ---- the review's first screens (App 21) ----

    // The same work with a second breadcrumb the DOT was never told the kind of, and last time's product for slot 2.
    private let work2 = #"""
{"ok":true,"unit_name":"DOT-E4F5","products":[{"id":"p1","name":"Made-up product","unit":"oz"}],"sources":{"fields":[{"id":"F0","name":"F0","points":[[35.99986263736264,-119.50016921867676],[35.99986263736264,-119.49983078132324],[36.00013736263736,-119.49983078132324],[36.00013736263736,-119.50016921867676]]},{"id":"F1","name":"F1","points":[[35.99986263736264,-119.49678484514159],[35.99986263736264,-119.49644640778808],[36.00013736263736,-119.49644640778808],[36.00013736263736,-119.49678484514159]]},{"id":"F3","name":"F3","points":[[35.99986263736264,-119.49001609807128],[35.99986263736264,-119.48967766071776],[36.00013736263736,-119.48967766071776],[36.00013736263736,-119.49001609807128]]}],"polylines":[],"pointSites":[{"id":"S2","name":"S2","lat":36,"lon":-119.49319740919432}],"drains":[]},"drain_near_feet":0,"drain_map_feet":0,"map_near":[],"presses":[{"id":"p0","power_up":1,"row_no":1,"time":"2026-11-08T17:00:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.5,"weak_fix":false,"tags":[]},{"id":"p1","power_up":1,"row_no":1,"time":"2026-11-08T17:10:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.49661562646484,"weak_fix":false,"tags":[]},{"id":"o2","power_up":1,"row_no":1,"time":"2026-11-08T17:20:00Z","kind":"OBSERVED","reach_ft":25,"slot":null,"amount":null,"unit":null,"method":null,"amount_said":null,"lat":36,"lon":-119.49323125292968,"weak_fix":false,"tags":[]}],"breadcrumbs":[{"id":"c3","started_at":"2026-11-08T17:30:00Z","ended_at":"2026-11-08T17:40:00.000Z","kind":"source","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.48998225433593],[36,-119.48971150445311]],"weak_points":0,"tags":[],"sources_looked_up":true},{"id":"c4","started_at":"2026-11-08T18:00:00Z","ended_at":"2026-11-08T18:10:00.000Z","kind":null,"slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.47969375878904],[36,-119.47955838384763]],"weak_points":0,"tags":[],"sources_looked_up":true}],"slot_names":[{"day":"2026-11-01","slot":2,"product":"p1"}]}
"""#

    func testOpeningTheReviewFillsInLastTimesProducts() throws {
        let book = try FieldBook()
        let filled = try XCTUnwrap(try book.dotOpen(Data(work2.utf8)))
        XCTAssertEqual(filled.count, 1, "slot 2 was named before; slot 1 never was")
        XCTAssertEqual(filled.values.first, "p1")
        XCTAssertEqual(filled.keys.first?.hasSuffix("|2"), true, "a slot is named by its day and its number")
        XCTAssertNil(try book.dotOpen(Data(#"{"ok":false,"code":"no_review"}"#.utf8)))
        XCTAssertNil(try book.dotModel(DotSaid()), "nothing is open: there are no screens")
    }

    func testTheScreensAreTheReviewsOwn() throws {
        let book = try FieldBook()
        var said = DotSaid(product: try XCTUnwrap(try book.dotOpen(Data(work2.utf8))))
        var model = try XCTUnwrap(try book.dotModel(said))
        XCTAssertEqual(model.unit, "DOT-E4F5")
        XCTAssertEqual(model.products, [DotProduct(id: "p1", name: "Made-up product")])
        XCTAssertEqual(DotWork.steps(model), ["slots", "crumbs", "one"])
        // 1. The slots: one filled in from last time, one still to pick.
        let slots = model.slots.days.flatMap { $0.slots }
        XCTAssertEqual(model.slots.title, "What was in each slot?")
        XCTAssertEqual(model.slots.intro, "You used 2 slots.")
        XCTAssertEqual(slots.map { $0.name }, ["P1", "P2"])
        XCTAssertEqual(slots.map { $0.product }, ["", "p1"])
        XCTAssertEqual(model.slots.filled, 1)
        XCTAssertFalse(model.slots.ready)
        XCTAssertEqual(model.slots.next, "Pick P1 first")
        XCTAssertFalse(model.slots.noProducts)
        said.product[slots[0].key] = "p1"
        model = try XCTUnwrap(try book.dotModel(said))
        XCTAssertTrue(model.slots.ready)
        XCTAssertEqual(model.slots.next, "Next")
        // 2. The breadcrumbs: the DOT's own answer is shown; one it never got has to be picked.
        XCTAssertEqual(model.crumbs.title, "Your 2 breadcrumbs")
        XCTAssertEqual(model.crumbs.rows.map { $0.id }, ["c3", "c4"])
        XCTAssertEqual(model.crumbs.rows.map { $0.kind }, ["source", ""])
        XCTAssertEqual(model.crumbs.rows[1].line, "Not said on the DOT. Pick one.")
        XCTAssertTrue(model.crumbs.rows[0].head.hasSuffix("\u{00B7} Made-up product"), model.crumbs.rows[0].head)
        XCTAssertFalse(model.crumbs.ready)
        XCTAssertTrue(model.crumbs.next.hasPrefix("Answer ") && model.crumbs.next.hasSuffix(" first"), model.crumbs.next)
        said.kind["c4"] = "route"
        model = try XCTUnwrap(try book.dotModel(said))
        XCTAssertTrue(model.crumbs.ready)
        XCTAssertEqual(model.crumbs.next, "Next")
        // 3. The ticked list: everything that touched one source, ticked. A route touches nothing and is not on it.
        XCTAssertEqual(model.one.band, "4 pieces of work. Already ticked for you.")
        XCTAssertEqual(model.one.title, "Did you treat these?")
        XCTAssertEqual(model.one.rows.map { $0.id }, ["p0", "p1", "o2", "c3"])
        XCTAssertEqual(model.one.rows.map { $0.source }, ["F0", "F1", "S2", "F3"])
        XCTAssertEqual(model.one.rows.map { $0.ticked }, [true, true, true, true])
        XCTAssertTrue(model.one.rows[2].line.hasSuffix("observed \u{00B7} no product"), model.one.rows[2].line)
        XCTAssertTrue(model.one.rows[0].line.hasSuffix("spot \u{00B7} Made-up product \u{00B7} 2 oz"), model.one.rows[0].line)
        XCTAssertEqual(model.later, 0)
        // He says the first breadcrumb was a route too: it leaves the list.
        said.kind["c3"] = "route"
        model = try XCTUnwrap(try book.dotModel(said))
        XCTAssertEqual(model.one.rows.map { $0.id }, ["p0", "p1", "o2"])
        XCTAssertEqual(model.one.band, "3 pieces of work. Already ticked for you.")
    }

    func testTheTickedListsButtonAndHisTicks() throws {
        let book = try FieldBook()
        XCTAssertEqual(book.dotTickWords(4, of: 4), "Yes, all 4")
        XCTAssertEqual(book.dotTickWords(2, of: 4), "Yes to 2 of 4")
        XCTAssertEqual(book.dotTickWords(0, of: 4), "None of these")
        XCTAssertEqual(book.dotTickWords(1, of: 1), "Yes")
        let row = DotOneRow(id: "p0", what: "spot", source: "F0", sourceId: "F0", line: "", note: "", ticked: true)
        let unticked = DotOneRow(id: "p9", what: "spot", source: "F9", sourceId: "F9", line: "", note: "why", ticked: false)
        var said = DotSaid()
        XCTAssertTrue(DotWork.ticked(row, said), "as the review starts it")
        XCTAssertFalse(DotWork.ticked(unticked, said), "his tap and his DOT do not agree: it starts unticked")
        said.ticks["p0"] = false; said.ticks["p9"] = true
        XCTAssertFalse(DotWork.ticked(row, said), "his own change stands")
        XCTAssertTrue(DotWork.ticked(unticked, said))
        XCTAssertEqual(DotWork.checkWords("DOT-E4F5"), "Check DOT-E4F5 work")
        XCTAssertEqual(DotWork.checkWords(""), "Check DOT work")
    }

    func testTheStripsLine() {
        let offer = DotOffer(asked: 5, words: "1 breadcrumb, 2 spot treatments and 1 observed", unit: "DOT-E4F5")
        XCTAssertEqual(DotWork.line(offer, name: "DOT-0000"), "DOT-E4F5 work to check: 1 breadcrumb, 2 spot treatments and 1 observed.")
        XCTAssertEqual(DotWork.line(DotOffer(asked: 1, words: "1 observed", unit: ""), name: "DOT-0000"), "DOT-0000 work to check: 1 observed.")
        XCTAssertEqual(DotWork.line(DotOffer(asked: 1, words: "1 observed", unit: ""), name: ""), "DOT work to check: 1 observed.")
        XCTAssertEqual(DotWork.line(DotOffer(asked: 0, words: "", unit: "DOT-E4F5"), name: ""), "", "nothing waits: nothing is said")
        XCTAssertEqual(DotWork.line(nil, name: "DOT-E4F5"), "")
    }

    func testTheLastDotIsKeptForEachHub() throws {
        let keep = try XCTUnwrap(UserDefaults(suiteName: "madx.test.dotwork"))
        keep.removePersistentDomain(forName: "madx.test.dotwork")
        XCTAssertNil(DotWork.last(shelf: "practice", in: keep))
        DotWork.remember(LastDot(serial: "A0B1C2D3E4F5", name: "DOT-E4F5"), shelf: "practice", in: keep)
        XCTAssertEqual(DotWork.last(shelf: "practice", in: keep), LastDot(serial: "A0B1C2D3E4F5", name: "DOT-E4F5"))
        XCTAssertNil(DotWork.last(shelf: "real", in: keep), "practice and real never mix")
        keep.removePersistentDomain(forName: "madx.test.dotwork")
    }
}
