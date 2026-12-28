//
//  DotWorkTests.swift
//  MADxSyncTests
//
//  A DOT'S WORK WAITING FOR HIS ANSWERS (App 20): what the Hub's own DOT review file,
//  run inside the app, makes of the work the Hub hands over, and the strip's line.
//  The work below is made up (a made-up DOT, places near 40, -100): two spot
//  treatments and a breadcrumb in fields, and an observed press at a point.
//
//  Added Dec 24 2026 with App 20.
//

import XCTest
import CoreLocation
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
        XCTAssertNil(try book.dotStep(DotSaid()), "nothing is open: there are no screens")
    }

    func testTheScreensAreTheReviewsOwn() throws {
        let book = try FieldBook()
        var said = DotSaid(product: try XCTUnwrap(try book.dotOpen(Data(work2.utf8))))
        var model = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(model.unit, "DOT-E4F5")
        XCTAssertEqual(model.products, [DotProduct(id: "p1", name: "Made-up product")])
        XCTAssertEqual(model.screen, "slots", "the review's own ladder: the slots come first")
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
        model = try XCTUnwrap(try book.dotStep(said))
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
        model = try XCTUnwrap(try book.dotStep(said))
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
        model = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(model.one.rows.map { $0.id }, ["p0", "p1", "o2"])
        XCTAssertEqual(model.one.band, "3 pieces of work. Already ticked for you.")
    }

    // ---- the review's own order (App 22) ----

    // Two spot treatments in fields (one beside a ditch too), one that reached a field and a drain, a breadcrumb
    // past two drains, and a breadcrumb the DOT called a route (its sources were never handed over).
    private let work3 = #"""
{"ok":true,"unit_name":"DOT-E4F5","products":[{"id":"p1","name":"Made-up product","unit":"oz"}],"sources":{"fields":[{"id":"F0","name":"F0","points":[[35.99986263736264,-119.50016921867676],[35.99986263736264,-119.49983078132324],[36.00013736263736,-119.49983078132324],[36.00013736263736,-119.50016921867676]]},{"id":"F1","name":"F1","points":[[35.99986263736264,-119.49678484514159],[35.99986263736264,-119.49644640778808],[36.00013736263736,-119.49644640778808],[36.00013736263736,-119.49678484514159]]},{"id":"F4","name":"F4","points":[[35.99986263736264,-119.48663172453611],[35.99986263736264,-119.4862932871826],[36.00013736263736,-119.4862932871826],[36.00013736263736,-119.48663172453611]]}],"polylines":[{"id":"L1","name":"L1","points":[[36.00002747252747,-119.49678484514159],[36.00002747252747,-119.49644640778808]]}],"pointSites":[],"drains":[{"id":"D4","name":"D4","lat":36,"lon":-119.486428662124},{"id":"D6","name":"D6","lat":36,"lon":-119.47965991505369},{"id":"D7","name":"D7","lat":36,"lon":-119.47959222758298}]},"drain_near_feet":0,"drain_map_feet":0,"map_near":[],"slot_names":[],"presses":[{"id":"p0","power_up":1,"row_no":1,"time":"2026-11-08T17:00:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.5,"weak_fix":false,"tags":[]},{"id":"p1","power_up":1,"row_no":1,"time":"2026-11-08T17:10:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.49661562646484,"weak_fix":false,"tags":[]},{"id":"p4","power_up":1,"row_no":1,"time":"2026-11-08T17:40:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.48646250585935,"weak_fix":false,"tags":[]}],"breadcrumbs":[{"id":"c6","started_at":"2026-11-08T18:00:00Z","ended_at":"2026-11-08T18:10:00.000Z","kind":"source","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.47969375878904],[36,-119.47955838384763]],"weak_points":0,"tags":[],"sources_looked_up":true},{"id":"c8","started_at":"2026-11-08T18:30:00Z","ended_at":"2026-11-08T18:40:00.000Z","kind":"route","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.47292501171871],[36,-119.4727896367773]],"weak_points":0,"tags":[],"sources_looked_up":false}]}
"""#

    func testTheLadderIsWalkedAsTheReviewWalksIt() throws {
        let book = try FieldBook()
        var said = DotSaid(product: try XCTUnwrap(try book.dotOpen(Data(work3.utf8))))
        var step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "slots")
        for slot in step.slots.days.flatMap({ $0.slots }) { said.product[slot.key] = "p1" }
        said.slotsDone = true
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "crumbs")
        XCTAssertEqual(step.crumbs.rows.map { $0.id + ":" + $0.kind }, ["c6:source", "c8:route"])
        // He says the route was a source: its sources have to be fetched before anything more is asked.
        said.kind["c8"] = "source"; said.kindsDone = true
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "sources")
        XCTAssertEqual(step.need, ["c8"])
        let got = #"{"ok":true,"breadcrumbs":[{"id":"c8","sources_looked_up":true}],"sources":{"fields":[],"polylines":[],"pointSites":[],"drains":[]}}"#
        XCTAssertFalse(try book.dotAddSources(Data(#"{"ok":false,"code":"too_many"}"#.utf8), asked: ["c8"], last: true), "not an answer: nothing is added")
        XCTAssertEqual(try XCTUnwrap(try book.dotStep(said)).screen, "sources", "still to fetch")
        XCTAssertTrue(try book.dotAddSources(Data(got.utf8), asked: ["c8"], last: true))
        // The breadcrumb past two drains: asked ONCE.
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "drains")
        let drains = try XCTUnwrap(step.drains)
        XCTAssertEqual(drains.id, "c6")
        XCTAssertEqual(drains.count, 2)
        XCTAssertEqual(drains.small, "Breadcrumb 1 of 1")
        XCTAssertEqual(drains.note, "No is saved for all 2. Yes asks about them next.")
        XCTAssertTrue(drains.ask.hasPrefix("Did you treat ") && drains.ask.hasSuffix(" on it?"), drains.ask)
        said.drains["c6"] = false
        // The press that reached a field and a drain: what was it for?
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "mixed")
        let mixed = try XCTUnwrap(step.mixed)
        XCTAssertEqual(mixed.ids, ["p4"])
        XCTAssertEqual(mixed.ask, "What was this for?")
        XCTAssertEqual(mixed.small, "It reached 1 other source too")
        XCTAssertEqual(mixed.options.map { $0.value }, ["drains", "others", "both"])
        XCTAssertEqual(mixed.options[1].head, "Other sources")
        XCTAssertEqual(mixed.options[2].small, "Asks about everything.")
        said.spotFor["p4"] = "others"
        // The ticked list: now with the press he said was for the field. (The breadcrumb whose drains he said No
        // to touched nothing else, and the one whose sources came back empty touched nothing: neither is on it.)
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "one")
        XCTAssertEqual(step.one.rows.map { $0.id + ">" + $0.source }, ["p0>F0", "p4>F4"])
        said.ticks["p4"] = false
        said.yes = DotWork.ticksSaid(step.one.rows, said)
        XCTAssertEqual(said.yes, ["p0": ["F0": true], "p4": ["F4": false]], "Yes or No for the one source, as ticked")
        said.oneDone = true
        // The press beside a field and a ditch: Yes or No for each.
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "several")
        var several = try XCTUnwrap(step.several)
        XCTAssertEqual(several.id, "p1")
        XCTAssertEqual(several.band, "1 of 1. Answer Yes or No for each one.")
        XCTAssertEqual(several.ask, "Which did you treat?")
        XCTAssertEqual(several.rows.map { $0.letter + " " + $0.name + " " + $0.said }, ["A F1 ", "B L1 "])
        XCTAssertFalse(several.ready)
        XCTAssertEqual(several.next, "Answer A and B first")
        said.yes["p1", default: [:]]["F1"] = true
        several = try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).several)
        XCTAssertEqual(several.next, "Answer B first")
        XCTAssertEqual(several.rows.map { $0.said }, ["yes", ""])
        said.yes["p1", default: [:]]["L1"] = false
        several = try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).several)
        XCTAssertTrue(several.ready)
        XCTAssertEqual(several.next, "Next")
        said.severalAt = 1
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "done", "every question answered and no amount missing: the last screen")
        XCTAssertNil(step.several)
    }

    // ---- "What was it at?" and bunches of drains (App 22c) ----

    // work3, and: the district's "close by" distance (300 ft); a press 100 ft from a field and 260 ft from a ditch
    // (it touched nothing); two presses beside two drains that sit close together; a press inside that field, with
    // the ditch 110 ft away.
    private let work4 = #"""
{"ok":true,"unit_name":"DOT-E4F5","products":[{"id":"p1","name":"Made-up product","unit":"oz"}],"sources":{"fields":[{"id":"F0","name":"F0","points":[[35.99986263736264,-119.50016921867676],[35.99986263736264,-119.49983078132324],[36.00013736263736,-119.49983078132324],[36.00013736263736,-119.50016921867676]]},{"id":"F1","name":"F1","points":[[35.99986263736264,-119.49678484514159],[35.99986263736264,-119.49644640778808],[36.00013736263736,-119.49644640778808],[36.00013736263736,-119.49678484514159]]},{"id":"F4","name":"F4","points":[[35.99986263736264,-119.48663172453611],[35.99986263736264,-119.4862932871826],[36.00013736263736,-119.4862932871826],[36.00013736263736,-119.48663172453611]]},{"id":"F9","name":"F9","points":[[35.99986263736264,-119.46920220083004],[35.99986263736264,-119.46886376347652],[36.00013736263736,-119.46886376347652],[36.00013736263736,-119.46920220083004]]}],"polylines":[{"id":"L1","name":"L1","points":[[36.00002747252747,-119.49678484514159],[36.00002747252747,-119.49644640778808]]},{"id":"L9","name":"L9","points":[[35.99989010989011,-119.46866070106441],[36.00010989010989,-119.46866070106441]]}],"pointSites":[],"drains":[{"id":"D4","name":"D4","lat":36,"lon":-119.486428662124},{"id":"D6","name":"D6","lat":36,"lon":-119.47965991505369},{"id":"D7","name":"D7","lat":36,"lon":-119.47959222758298},{"id":"DA","name":"DA","lat":36,"lon":-119.4593705957104},{"id":"DB","name":"DB","lat":36,"lon":-119.45933675197504}]},"drain_near_feet":0,"drain_map_feet":0,"map_near":[],"slot_names":[],"source_pick_feet":300,"presses":[{"id":"p0","power_up":1,"row_no":1,"time":"2026-11-08T17:00:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.5,"weak_fix":false,"tags":[]},{"id":"p1","power_up":1,"row_no":1,"time":"2026-11-08T17:10:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.49661562646484,"weak_fix":false,"tags":[]},{"id":"p4","power_up":1,"row_no":1,"time":"2026-11-08T17:40:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.48646250585935,"weak_fix":false,"tags":[]},{"id":"p9","power_up":1,"row_no":1,"time":"2026-11-08T17:45:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.46954063818355,"weak_fix":false,"tags":[]},{"id":"pA","power_up":1,"row_no":1,"time":"2026-11-08T17:50:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.45938751757807,"weak_fix":false,"tags":[]},{"id":"pB","power_up":1,"row_no":1,"time":"2026-11-08T17:51:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.45935367384271,"weak_fix":false,"tags":[]},{"id":"pC","power_up":1,"row_no":1,"time":"2026-11-08T17:55:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.46903298215328,"weak_fix":false,"tags":[]}],"breadcrumbs":[{"id":"c6","started_at":"2026-11-08T18:00:00Z","ended_at":"2026-11-08T18:10:00.000Z","kind":"source","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.47969375878904],[36,-119.47955838384763]],"weak_points":0,"tags":[],"sources_looked_up":true},{"id":"c8","started_at":"2026-11-08T18:30:00Z","ended_at":"2026-11-08T18:40:00.000Z","kind":"route","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.47292501171871],[36,-119.4727896367773]],"weak_points":0,"tags":[],"sources_looked_up":false}]}
"""#

    func testWhatWasItAtAndABunchOfDrains() throws {
        let book = try FieldBook()
        var said = DotSaid(product: try XCTUnwrap(try book.dotOpen(Data(work4.utf8))))
        said.slotsDone = true; said.kindsDone = true; said.drains["c6"] = false; said.spotFor["p4"] = "others"
        // 1. A press that touched nothing, with a field and a ditch close by: what was it at?
        var step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "at")
        var at = try XCTUnwrap(step.at)
        XCTAssertEqual(at.id, "p9")
        XCTAssertFalse(at.several, "a press is at ONE source")
        XCTAssertEqual(at.fresh, "New spot treatment")
        XCTAssertEqual(at.why, "It touched no source. 2 sources are close by.")
        XCTAssertEqual(at.hint, "Tap one.")
        XCTAssertEqual(at.rows.map { $0.id + " " + $0.letter }, ["F9 A", "L9 B"], "every kind in one list, nearest first, lettered across them")
        XCTAssertTrue(at.rows[1].small.hasSuffix(" ft from where you pressed"), at.rows[1].small)
        XCTAssertEqual(at.rows[0].small, "F9 \u{00B7} 100 ft from where you pressed")
        XCTAssertEqual(at.noneSmall, "Kept as work not on a source.")
        said.at.append(DotAtSaid(id: "p9", picks: ["F9"]))
        // 2. Two presses beside two drains: asked once.
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "bunch")
        var bunch = try XCTUnwrap(step.bunch)
        XCTAssertEqual(bunch.count, 2)
        XCTAssertFalse(bunch.each)
        XCTAssertEqual(bunch.small, "You pressed 2 times")
        XCTAssertEqual(bunch.askAll, "Did you treat all 2?")
        XCTAssertEqual(bunch.notWords, "Not all")
        XCTAssertEqual(bunch.allWords, "Yes, all 2")
        XCTAssertEqual(bunch.drains, ["DA", "DB"])
        // "Not all": the drains one at a time.
        said.bunchEach[bunch.id] = true
        said.bunch[bunch.id] = ["DA": true]
        bunch = try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).bunch)
        XCTAssertTrue(bunch.each)
        XCTAssertEqual(bunch.rows.map { $0.id + ":" + $0.said }, ["DA:yes", "DB:"])
        XCTAssertFalse(bunch.ready)
        XCTAssertEqual(bunch.next, "Answer " + bunch.rows[1].letter + " first")
        // Kept: each drain's answer on every press that reached it.
        let yes = try XCTUnwrap(try book.dotBunchKeep(said, bunch: bunch.id, answers: ["DA": true, "DB": false]))
        XCTAssertEqual(yes, ["pA": ["DA": true, "DB": false], "pB": ["DA": true, "DB": false]])
        XCTAssertNil(try book.dotBunchKeep(said, bunch: "no such bunch", answers: [:]))
        said.yes = yes; said.bunch = [:]
        // 3. The ticked list. (The press he put on the field is answered: it is not asked about again.)
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "one")
        XCTAssertEqual(step.one.rows.map { $0.id }, ["p0", "p4", "pC"])
        said.ticks["pC"] = false
        said.yes = DotWork.ticksSaid(step.one.rows, said); said.oneDone = true
        XCTAssertEqual(said.yes["pA"], ["DA": true, "DB": false], "the bunch's answers stand")
        said.yes["p1"] = ["F1": true, "L1": false]; said.severalAt = 1
        // 4. He said No for the one source a press touched, and a ditch is close by: what was it at?
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "at")
        at = try XCTUnwrap(step.at)
        XCTAssertEqual(at.id, "pC")
        XCTAssertEqual(at.why, "You said No for what it touched. 1 source is close by.")
        XCTAssertEqual(at.rows.map { $0.id }, ["L9"])
        XCTAssertEqual(at.noneSmall, "Your No answers stand.")
        // The map follows: the press, and (in a book holding none of the iPad's sources) no letter.
        XCTAssertEqual(try XCTUnwrap(try book.dotLook(said)).path, [])
        said.at.append(DotAtSaid(id: "pC", picks: []))
        XCTAssertEqual(try XCTUnwrap(try book.dotStep(said)).screen, "done", "not at a source: his No stands, and there is nothing left to ask")
    }

    func testThePutButtonAndWhatGoesToTheReviewFile() {
        XCTAssertEqual(DotWork.putWords(1), "Put it on this 1 source")
        XCTAssertEqual(DotWork.putWords(3), "Put it on these 3 sources")
        var said = DotSaid()
        said.at = [DotAtSaid(id: "c1", picks: ["a", "b"]), DotAtSaid(id: "p2", picks: [])]
        said.bunch["b1"] = ["d1": true]; said.bunchEach["b1"] = true
        let wire = said.wire
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: wire))
        let at = wire["at"] as? [[String: Any]]
        XCTAssertEqual(at?.count, 2)
        XCTAssertEqual(at?[0]["picks"] as? [String], ["a", "b"], "in the order he answered")
        XCTAssertEqual(at?[1]["picks"] as? [String], [])
    }

    // ---- amounts, the last screen, and saving (App 23a) ----

    // work4, and one more spot treatment in the first field that the DOT was never given an amount for.
    private let work5 = #"""
{"ok":true,"unit_name":"DOT-E4F5","products":[{"id":"p1","name":"Made-up product","unit":"oz"}],"sources":{"fields":[{"id":"F0","name":"F0","points":[[35.99986263736264,-119.50016921867676],[35.99986263736264,-119.49983078132324],[36.00013736263736,-119.49983078132324],[36.00013736263736,-119.50016921867676]]},{"id":"F1","name":"F1","points":[[35.99986263736264,-119.49678484514159],[35.99986263736264,-119.49644640778808],[36.00013736263736,-119.49644640778808],[36.00013736263736,-119.49678484514159]]},{"id":"F4","name":"F4","points":[[35.99986263736264,-119.48663172453611],[35.99986263736264,-119.4862932871826],[36.00013736263736,-119.4862932871826],[36.00013736263736,-119.48663172453611]]},{"id":"F9","name":"F9","points":[[35.99986263736264,-119.46920220083004],[35.99986263736264,-119.46886376347652],[36.00013736263736,-119.46886376347652],[36.00013736263736,-119.46920220083004]]}],"polylines":[{"id":"L1","name":"L1","points":[[36.00002747252747,-119.49678484514159],[36.00002747252747,-119.49644640778808]]},{"id":"L9","name":"L9","points":[[35.99989010989011,-119.46866070106441],[36.00010989010989,-119.46866070106441]]}],"pointSites":[],"drains":[{"id":"D4","name":"D4","lat":36,"lon":-119.486428662124},{"id":"D6","name":"D6","lat":36,"lon":-119.47965991505369},{"id":"D7","name":"D7","lat":36,"lon":-119.47959222758298},{"id":"DA","name":"DA","lat":36,"lon":-119.4593705957104},{"id":"DB","name":"DB","lat":36,"lon":-119.45933675197504}]},"drain_near_feet":0,"drain_map_feet":0,"map_near":[],"slot_names":[],"source_pick_feet":300,"presses":[{"id":"p0","power_up":1,"row_no":1,"time":"2026-11-08T17:00:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.5,"weak_fix":false,"tags":[]},{"id":"p1","power_up":1,"row_no":1,"time":"2026-11-08T17:10:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.49661562646484,"weak_fix":false,"tags":[]},{"id":"p4","power_up":1,"row_no":1,"time":"2026-11-08T17:40:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.48646250585935,"weak_fix":false,"tags":[]},{"id":"p9","power_up":1,"row_no":1,"time":"2026-11-08T17:45:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.46954063818355,"weak_fix":false,"tags":[]},{"id":"pA","power_up":1,"row_no":1,"time":"2026-11-08T17:50:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.45938751757807,"weak_fix":false,"tags":[]},{"id":"pB","power_up":1,"row_no":1,"time":"2026-11-08T17:51:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.45935367384271,"weak_fix":false,"tags":[]},{"id":"pC","power_up":1,"row_no":1,"time":"2026-11-08T17:55:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":2,"unit":"oz","method":"hand_can","amount_said":true,"lat":36,"lon":-119.46903298215328,"weak_fix":false,"tags":[]},{"id":"pM","power_up":1,"row_no":1,"time":"2026-11-08T17:58:00Z","kind":"SPOT","reach_ft":25,"slot":2,"amount":null,"unit":null,"method":"hand_can","amount_said":false,"lat":36,"lon":-119.49996615626465,"weak_fix":false,"tags":[]}],"breadcrumbs":[{"id":"c6","started_at":"2026-11-08T18:00:00Z","ended_at":"2026-11-08T18:10:00.000Z","kind":"source","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.47969375878904],[36,-119.47955838384763]],"weak_points":0,"tags":[],"sources_looked_up":true},{"id":"c8","started_at":"2026-11-08T18:30:00Z","ended_at":"2026-11-08T18:40:00.000Z","kind":"route","slot":1,"method":"truck","reach_ft":25,"amount":1,"unit":"gal","amount_said":true,"mistake":false,"finished":true,"points":[[36,-119.47292501171871],[36,-119.4727896367773]],"weak_points":0,"tags":[],"sources_looked_up":false}]}
"""#

    /// Everything answered up to the amounts screen.
    private func answered(_ book: FieldBook) throws -> DotSaid {
        var said = DotSaid(product: try XCTUnwrap(try book.dotOpen(Data(work5.utf8))))
        said.slotsDone = true; said.kindsDone = true; said.drains["c6"] = false; said.spotFor["p4"] = "others"
        said.at.append(DotAtSaid(id: "p9", picks: ["F9"]))
        said.yes = ["pA": ["DA": true, "DB": false], "pB": ["DA": true, "DB": false]]
        let one = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(one.screen, "one")
        said.yes = DotWork.ticksSaid(one.one.rows, said); said.oneDone = true
        said.yes["p1"] = ["F1": true, "L1": false]; said.severalAt = 1
        return said
    }

    func testAnAmountTheDotWasNeverGivenMustBeTypedOrTheWorkMarkedAMistake() throws {
        let book = try FieldBook()
        var said = try answered(book)
        var step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "amounts")
        var amounts = try XCTUnwrap(step.amounts)
        XCTAssertEqual(amounts.title, "One amount is missing")
        XCTAssertEqual(amounts.rows.map { $0.id }, ["pM"])
        XCTAssertTrue(amounts.rows[0].small.hasSuffix("No amount was entered on the DOT."), amounts.rows[0].small)
        XCTAssertFalse(amounts.ready)
        XCTAssertTrue(amounts.next.hasPrefix("Enter the amount for ") && amounts.next.hasSuffix(" first"), amounts.next)
        XCTAssertNil(try book.dotSends(said), "nothing can be sent until the review is at its last screen")
        // Not a number: said so, and still missing.
        said.fix["pM"] = DotFix(typed: "abc", unit: "oz"); said.amountsAsked = true
        amounts = try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).amounts)
        XCTAssertTrue(amounts.rows[0].bad)
        XCTAssertFalse(amounts.ready)
        // A number with no unit is not an amount yet.
        said.fix["pM"] = DotFix(typed: "1.5", unit: "")
        XCTAssertFalse(try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).amounts).ready)
        // A number (a comma for the point is taken) and a unit: ready. The screen stays until he taps its button.
        said.fix["pM"] = DotFix(typed: "1,5", unit: "oz")
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "amounts")
        amounts = try XCTUnwrap(step.amounts)
        XCTAssertTrue(amounts.ready)
        XCTAssertEqual(amounts.next, "Next")
        XCTAssertEqual(amounts.rows.count, 1, "the one he just filled in is still shown")
        said.amountsDone = true
        XCTAssertEqual(try XCTUnwrap(try book.dotStep(said)).screen, "done")
        // Marked a mistake instead: nothing is missing, and the last screen says it is left out.
        said.fix["pM"] = DotFix(typed: "", unit: "", mistake: true)
        step = try XCTUnwrap(try book.dotStep(said))
        XCTAssertEqual(step.screen, "done")
        XCTAssertTrue(try XCTUnwrap(step.done).also.contains("1 mistake left out."))
    }

    func testTheLastScreenAndWhatGoesToTheHub() throws {
        let book = try FieldBook()
        var said = try answered(book)
        said.fix["pM"] = DotFix(typed: "1.5", unit: "oz"); said.amountsAsked = true; said.amountsDone = true
        let done = try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).done)
        XCTAssertEqual(done.title, "Check, then save")
        XCTAssertEqual(done.green, "Yes for 5 sources.", "eight Yes answers on five different sources: a source is counted once")
        XCTAssertEqual(done.said, "You said Yes for 5 sources: 5 treated, 0 observed.")
        XCTAssertFalse(done.more)
        XCTAssertEqual(done.days.count, 1)
        XCTAssertTrue(done.days[0].label.hasSuffix(", by product"), done.days[0].label)
        XCTAssertEqual(done.days[0].products.map { $0.amount }.sorted(), ["15.5 oz", "2 gal"], "seven presses at 2 oz and the typed 1.5; two breadcrumbs at 1 gal")
        XCTAssertTrue(done.also.contains("1 fog/WALS route. A route turns no source green."))
        XCTAssertTrue(done.also.contains("1 piece of work you put on a source close by yourself: saved as Yes for it."))
        // What is sent: one line for EVERY piece of work he was handed, and his Yes and No.
        let sends = try XCTUnwrap(try book.dotSends(said))
        XCTAssertEqual(sends.count, 1)
        XCTAssertEqual(sends[0].work, 10)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: sends[0].body) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["slots", "work", "sources", "added"])
        let work = try XCTUnwrap(body["work"] as? [[String: Any]])
        XCTAssertEqual(work.compactMap { $0["id"] as? String }, ["p0", "p1", "p4", "p9", "pA", "pB", "pC", "pM", "c6", "c8"])
        let typed = try XCTUnwrap(work.first { ($0["id"] as? String) == "pM" })
        XCTAssertEqual(typed["amount"] as? Double, 1.5)
        XCTAssertEqual(typed["unit"] as? String, "oz")
        let crumb = try XCTUnwrap(work.first { ($0["id"] as? String) == "c6" })
        XCTAssertEqual(crumb["kind"] as? String, "source")
        XCTAssertEqual(crumb["drains"] as? Bool, false, "the one answer for all the drains on its path")
        let sources = try XCTUnwrap(body["sources"] as? [[String: Any]])
        let yes = Set(sources.filter { ($0["treated"] as? Bool) == true }.compactMap { (($0["id"] as? String) ?? "") + ">" + (($0["source_id"] as? String) ?? "") })
        XCTAssertEqual(yes, ["p0>F0", "pM>F0", "p1>F1", "p4>F4", "p9>F9", "pA>DA", "pB>DA", "pC>F9"])
        XCTAssertTrue(sources.contains { ($0["id"] as? String) == "p4" && ($0["source_id"] as? String) == "D4" && ($0["treated"] as? Bool) == false },
                      "what the press was NOT for is a No, as its question said")
    }

    // ---- fix something, add a product, what his taps answered (App 23b) ----

    func testFixSomethingKeepsOnlyWhatHeReallyChanged() throws {
        let book = try FieldBook()
        var said = try answered(book)
        said.fix["pM"] = DotFix(typed: "1.5", unit: "oz"); said.amountsAsked = true; said.amountsDone = true
        let done = try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).done)
        XCTAssertTrue(done.canFix)
        XCTAssertEqual(done.taps, 0, "no tap answered anything here")
        XCTAssertEqual(try book.dotTaps(said), [])
        // The list: every spot treatment and breadcrumb as it stands.
        var fixes = try XCTUnwrap(try book.dotFixes(said))
        XCTAssertEqual(fixes.title, "Fix something")
        XCTAssertEqual(fixes.rows.count, 10)
        XCTAssertEqual(fixes.methods.map { $0.name }, ["truck", "hand can", "backpack", "granular spreader", "foot", "other"], "the DOT's own methods, as a person reads them")
        let first = fixes.rows[0]
        XCTAssertEqual(first.id, "p0")
        XCTAssertEqual(first.small, "Spot \u{00B7} 2 oz \u{00B7} hand can")
        XCTAssertEqual([first.amount, first.unit, first.method], ["2", "oz", "hand_can"])
        XCTAssertEqual(first.left, ["p1"])
        XCTAssertFalse(first.full)
        func sentWork(_ id: String) throws -> [String: Any] {
            let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(try book.dotSends(said))[0].body) as? [String: Any])
            return try XCTUnwrap((body["work"] as? [[String: Any]])?.first { ($0["id"] as? String) == id })
        }
        // "Changed" to exactly what the DOT logged: no fix at all.
        said.fix["p0"] = DotFix(typed: "2", unit: "oz", mistake: false, product: "", method: "hand_can")
        XCTAssertEqual(Set(try sentWork("p0").keys), ["id"])
        // A new amount and a new method: those two, and nothing else.
        said.fix["p0"] = DotFix(typed: "3", unit: "oz", mistake: false, product: "", method: "backpack")
        let changed = try sentWork("p0")
        XCTAssertEqual(Set(changed.keys), ["id", "amount", "unit", "method"])
        XCTAssertEqual(changed["amount"] as? Double, 3)
        XCTAssertEqual(changed["method"] as? String, "backpack")
        fixes = try XCTUnwrap(try book.dotFixes(said))
        XCTAssertEqual(fixes.rows[0].small, "Spot \u{00B7} 3 oz \u{00B7} backpack")
        // A product for this one piece of work alone.
        said.fix["p0"]?.product = "p1"
        XCTAssertEqual(try sentWork("p0")["product"] as? String, "p1")
        XCTAssertEqual(try XCTUnwrap(try book.dotFixes(said)).rows[0].left, [], "its own product cannot also be added to it")
        // Marked a mistake.
        said.fix["p0"] = DotFix(typed: "", unit: "", mistake: true)
        XCTAssertEqual(try sentWork("p0")["mistake"] as? Bool, true)
        XCTAssertTrue(try XCTUnwrap(try book.dotFixes(said)).rows[0].mistake)
    }

    func testAProductAddedToAPieceOfWork() throws {
        let book = try FieldBook()
        var said = try answered(book)
        said.fix["pM"] = DotFix(typed: "1.5", unit: "oz"); said.amountsAsked = true; said.amountsDone = true
        // One well formed, one with an amount that is not an amount: only the first is kept.
        said.added["p0"] = [DotAdded(product: "p1", typed: "4", unit: "oz", method: ""), DotAdded(product: "p1", typed: "x", unit: "oz", method: "")]
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(try book.dotSends(said))[0].body) as? [String: Any])
        let added = try XCTUnwrap(body["added"] as? [[String: Any]])
        XCTAssertEqual(added.count, 1)
        XCTAssertEqual(added[0]["id"] as? String, "p0")
        XCTAssertEqual(added[0]["product"] as? String, "p1")
        XCTAssertEqual(added[0]["amount"] as? Double, 4)
        XCTAssertEqual(added[0]["unit"] as? String, "oz")
        // It shows on the work, and counts in the day by product.
        let row = try XCTUnwrap(try XCTUnwrap(try book.dotFixes(said)).rows.first)
        XCTAssertEqual(row.added, [DotFixAdded(product: "p1", name: "Made-up product", amount: "4 oz")])
        XCTAssertEqual(row.left, [], "nothing more to add: it has every product")
        let day = try XCTUnwrap(try XCTUnwrap(try XCTUnwrap(try book.dotStep(said)).done).days.first)
        XCTAssertTrue(day.products.contains(DotDayProduct(name: "Made-up product", amount: "4 oz")))
    }

    func testATypedAmountIsReadAsTheReviewReadsIt() throws {
        let book = try FieldBook()
        XCTAssertEqual(book.dotAmount("1,5"), "1.5", "a comma for the point is taken")
        XCTAssertEqual(book.dotAmount(" 0.25 "), "0.25")
        XCTAssertEqual(book.dotAmount("abc"), "")
        XCTAssertEqual(book.dotAmount("0"), "", "nothing is not an amount")
        XCTAssertEqual(book.dotAmount("-2"), "")
        XCTAssertEqual(book.dotAmount(""), "")
    }

    // ---- numbers, and "Show all on the map" (App 25) ----

    func testEveryPieceOfWorkKeepsOneNumberThroughTheWholeReview() throws {
        let book = try FieldBook()
        var said = try answered(book)
        said.fix["pM"] = DotFix(typed: "1.5", unit: "oz"); said.amountsAsked = true; said.amountsDone = true
        let fixes = try XCTUnwrap(try book.dotFixes(said))
        let numbers = fixes.rows.compactMap { $0.n }
        XCTAssertEqual(numbers.count, fixes.rows.count, "every one has a number")
        XCTAssertEqual(Set(numbers).count, numbers.count, "and no two share one")
        XCTAssertTrue(numbers.allSatisfy { $0 >= 1 })
        // The same work, the same number, on another screen.
        let one = try XCTUnwrap(try book.dotStep(said)).one
        for row in one.rows {
            let there = fixes.rows.first { $0.id == row.id }
            if let there = there { XCTAssertEqual(row.n, there.n, "work \(row.id) is one number everywhere") }
            XCTAssertNotNil(row.n)
        }
        XCTAssertEqual(DotWork.numbered(4, "9:00 AM"), "#4 \u{00B7} 9:00 AM")
        XCTAssertEqual(DotWork.numbered(nil, "9:00 AM"), "9:00 AM")
        XCTAssertEqual(DotWork.numbered(0, "9:00 AM"), "9:00 AM")
    }

    func testATapOnTheMapOfAllTheWorkAnswersOneNumberOrNothing() {
        let spots: [(CGPoint, String)] = [(CGPoint(x: 100, y: 100), "1"), (CGPoint(x: 140, y: 100), "2"), (CGPoint(x: 400, y: 300), "3")]
        XCTAssertEqual(DotWork.numberTap(at: CGPoint(x: 402, y: 296), spots: spots), .one("3"))
        XCTAssertEqual(DotWork.numberTap(at: CGPoint(x: 96, y: 100), spots: spots), .one("1"), "on number 1, and 44 points from number 2")
        XCTAssertEqual(DotWork.numberTap(at: CGPoint(x: 120, y: 100), spots: spots), .tooClose, "between two: a wrong tick is a wrong record, so nothing is changed")
        XCTAssertEqual(DotWork.numberTap(at: CGPoint(x: 250, y: 250), spots: spots), DotWork.NumberTap.none)
        XCTAssertEqual(DotWork.numberTap(at: CGPoint(x: 0, y: 0), spots: []), DotWork.NumberTap.none)
    }

    func testTheNumbersTickedOnThatMapAreTheRowsTicked() {
        var a = DotOneRow(id: "p0", what: "spot", source: "F0", sourceId: "F0", line: "", note: "", ticked: true); a.n = 1
        var b = DotOneRow(id: "p9", what: "spot", source: "F9", sourceId: "F9", line: "", note: "", ticked: true); b.n = 2
        var said = DotSaid()
        XCTAssertEqual(DotWork.tickedNumbers([a, b], said), ["1", "2"])
        said.ticks["p9"] = false                    // unticked on the map or in the list: one answer, kept in one place
        XCTAssertEqual(DotWork.tickedNumbers([a, b], said), ["1"])
        XCTAssertEqual(DotWork.row(numbered: "2", in: [a, b])?.id, "p9")
        XCTAssertNil(DotWork.row(numbered: "7", in: [a, b]))
        XCTAssertNil(DotWork.row(numbered: DotWork.allTooClose, in: [a, b]))
        XCTAssertEqual(DotWork.allCount(1, of: 2), "1 of 2 ticked")
    }

    func testAllTheWorkOnTheMapIsEachNumberWhereHePressed() throws {
        let book = try FieldBook()
        let said = try answered(book)
        let rows = try XCTUnwrap(try book.dotStep(said)).one.rows
        guard let look = try book.dotLookAll(said) else {
            XCTAssertTrue(rows.isEmpty, "nothing to show only when the list is empty")
            return
        }
        XCTAssertTrue(look.all)
        let pins = look.marks.filter { $0.pinned }
        XCTAssertEqual(Set(pins.map { $0.letter }), Set(rows.compactMap { $0.n.map(String.init) }), "one number for each row, and no other")
        XCTAssertTrue(look.marks.filter { !$0.pinned }.allSatisfy { $0.letter.isEmpty }, "a source there has an outline and no letter")
        XCTAssertTrue(look.ties.allSatisfy { $0.count == 2 })
    }

    // ---- the day page (App 26) ----

    func testTheDayPageLaysOutADayAndWhatTheHubCouldWorkOut() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        XCTAssertEqual(page.days.count, 1)
        XCTAssertEqual(page.days[0].count, 10)
        XCTAssertEqual(page.key, page.days[0].key)
        XCTAssertEqual(page.items.map { $0.n }, Array(1...10), "every piece of work of the day, by its number")
        XCTAssertEqual(page.counts, DotDayCounts(on: 3, pick: 5, none: 1, route: 1))
        func item(_ id: String) throws -> DotDayItem { try XCTUnwrap(page.items.first { $0.id == id }) }
        // It touched one source: joined to it.
        XCTAssertEqual(try item("p0").state, "on")
        XCTAssertEqual(try item("p0").says, "On F0.")
        XCTAssertEqual(try item("p0").ties.count, 1)
        // It touched two: his to sort. It touched none, with two close by: his to sort too.
        XCTAssertEqual(try item("p1").state, "pick")
        XCTAssertEqual(try item("p1").says, "It touched 2 sources.")
        XCTAssertEqual(try item("p9").state, "pick")
        XCTAssertEqual(try item("p9").says, "It touched no source. 2 are close by.")
        // A breadcrumb that passed only drains is on no source, and says how many it passed. A route is a route.
        XCTAssertEqual(try item("c6").state, "none")
        XCTAssertEqual(try item("c6").says, "Not on a source. It passed 2 storm drains.")
        XCTAssertEqual(try item("c6").path.count, 2)
        XCTAssertEqual(try item("c8").state, "route")
        // A source a piece of work is on is green though another only has it close by.
        XCTAssertEqual(page.sources.first { $0.id == "F0" }?.state, "on")
        XCTAssertEqual(page.sources.first { $0.id == "F1" }?.state, "pick")
        // A day that is not there: the newest.
        XCTAssertEqual(try XCTUnwrap(try book.dotDay("1999-01-01")).key, page.key)
    }

    func testTheDayPageOnTheMap() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        let look = try XCTUnwrap(FieldBook.dayLook(page))
        XCTAssertTrue(look.day)
        XCTAssertFalse(look.all)
        let pins = look.marks.filter { $0.pinned }
        XCTAssertEqual(pins.map { $0.letter }, (1...10).map(String.init), "one number for each piece of work")
        XCTAssertEqual(pins.first { $0.letter == "1" }?.color, DotWork.DayState.on.color)
        XCTAssertEqual(pins.first { $0.letter == "4" }?.color, DotWork.DayState.pick.color)
        XCTAssertEqual(pins.first { $0.letter == "9" }?.color, DotWork.DayState.none.color)
        XCTAssertEqual(pins.first { $0.letter == "10" }?.color, DotWork.DayState.route.color)
        XCTAssertEqual(look.marks.filter { !$0.pinned }.count, page.sources.count, "every source of the day, outlined")
        XCTAssertTrue(look.marks.filter { !$0.pinned }.allSatisfy { $0.style == "day" || $0.style == "fade" })
        XCTAssertEqual(look.ties.count, 3, "a line only from a number to the ONE source it is on")
        XCTAssertEqual(look.paths.count, 2, "each path he walked")
        // The counts, in words: only the ones that are not nothing.
        XCTAssertEqual(DotWork.dayCounts(page.counts).map { $0.words }, ["3 on a source", "5 to sort", "1 not on a source", "1 route"])
        XCTAssertEqual(DotWork.dayCounts(DotDayCounts(on: 2, pick: 0, none: 0, route: 3)).map { $0.words }, ["2 on a source", "3 routes"])
        XCTAssertEqual(Set(DotWork.DayState.allCases.map { $0.color }).count, DotWork.DayState.allCases.count, "every state has a colour of its own")
    }

    // ---- the day page: tap a number, tap a source (App 27) ----

    func testHePutsAPieceOfWorkOnASourceAndTakesItOff() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        func item(_ id: String) throws -> DotDayItem { try XCTUnwrap(page.items.first { $0.id == id }) }
        var placed: [String: DayPlaced] = [:]
        // As the Hub worked it out.
        XCTAssertEqual(DotWork.dayNow(try item("p0"), placed).state, .on)
        XCTAssertEqual(DotWork.dayNow(try item("p0"), placed).source, "F0")
        XCTAssertEqual(try item("p9").cands.map { $0.id }, ["F9", "L9"], "what it may be put on: nearest first")
        XCTAssertEqual(DotWork.dayCounts(page, placed), page.counts)
        // He taps number 4 (p9), then source L9: it is on L9.
        placed["p9"] = DayPlaced(source: "L9")
        XCTAssertEqual(DotWork.dayNow(try item("p9"), placed).state, .on)
        XCTAssertEqual(DotWork.dayNow(try item("p9"), placed).source, "L9")
        XCTAssertEqual(DotWork.daySays(try item("p9"), placed), "On L9. You put it there.")
        XCTAssertEqual(DotWork.dayCounts(page, placed), DotDayCounts(on: 4, pick: 4, none: 1, route: 1))
        // A source it could never be on is no answer: it stands as he took it off.
        placed["p9"] = DayPlaced(source: "F0")
        XCTAssertEqual(DotWork.dayNow(try item("p9"), placed).state, .pick)
        // He looked, and it is not on a source.
        placed["p9"] = DayPlaced(none: true)
        XCTAssertEqual(DotWork.dayNow(try item("p9"), placed).state, DotWork.DayState.none)
        XCTAssertEqual(DotWork.daySays(try item("p9"), placed), "Not on a source. You said so.")
        XCTAssertEqual(DotWork.dayCounts(page, placed), DotDayCounts(on: 3, pick: 4, none: 2, route: 1))
        // The DOT put number 1 on F0 and that was wrong: he takes it off, and it is his to sort.
        placed["p0"] = DayPlaced()
        XCTAssertEqual(DotWork.dayNow(try item("p0"), placed).state, .pick)
        XCTAssertEqual(DotWork.daySays(try item("p0"), placed), "Taken off its source.")
        // Undo: as the Hub worked it out again.
        placed["p0"] = nil
        XCTAssertEqual(DotWork.dayNow(try item("p0"), placed).state, .on)
        // A route is a route whatever is kept for it.
        placed["c8"] = DayPlaced(source: "F0")
        XCTAssertEqual(DotWork.dayNow(try item("c8"), placed).state, .route)
    }

    func testThePieceOfWorkHePickedLightsOnlyTheSourcesItMayGoOn() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        // Nothing picked: no source can be tapped.
        let plain = try XCTUnwrap(FieldBook.dayLook(page))
        XCTAssertTrue(plain.marks.filter { $0.style == "lit" }.isEmpty)
        XCTAssertEqual(plain.fitKey, "day:" + page.key)
        // Number 4 (p9) picked: F9 and L9 are lit and named for the map by their ids; every other source is faded.
        let picked = try XCTUnwrap(FieldBook.dayLook(page, placed: [:], picked: "4"))
        XCTAssertEqual(Set(picked.marks.filter { $0.style == "lit" }.map { $0.letter }), ["src:F9", "src:L9"])
        XCTAssertTrue(picked.marks.filter { !$0.pinned && $0.style != "lit" }.allSatisfy { $0.style == "fade" })
        XCTAssertEqual(picked.fitKey, plain.fitKey, "the same day: the map does not move when he taps")
        // Put on L9: its number is green and a line joins them.
        let put = try XCTUnwrap(FieldBook.dayLook(page, placed: ["p9": DayPlaced(source: "L9")], picked: "4"))
        XCTAssertEqual(put.marks.first { $0.letter == "4" }?.color, DotWork.DayState.on.color)
        XCTAssertEqual(put.ties.count, plain.ties.count + 1)
    }

    // ---- save the day (App 28) ----

    func testTheDayIsSavedAsHeLeftIt() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        // Number 4 (p9) put on L9; number 2 (p1) looked at and not on a source; number 1 (p0) taken off F0.
        let placed = ["p9": DayPlaced(source: "L9"), "p1": DayPlaced(none: true), "p0": DayPlaced()]
        let made = try XCTUnwrap(try book.dotDaySends(page.key, placed: placed))
        // What is sent is what the Save button said.
        let counts = DotWork.dayCounts(page, placed)
        XCTAssertEqual(made.on, counts.on)
        XCTAssertEqual(made.off, counts.pick + counts.none)
        XCTAssertEqual(DotWork.daySaveWords(counts), "Save: 3 on a source, 6 not on a source")
        XCTAssertEqual(made.sends.count, 1)
        XCTAssertEqual(made.sends[0].work, 10, "every piece of work of the day has been gone through")
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: made.sends[0].body) as? [String: Any])
        let sources = try XCTUnwrap(body["sources"] as? [[String: Any]])
        func said(_ work: String, _ source: String) -> Bool? {
            sources.first { ($0["id"] as? String) == work && ($0["source_id"] as? String) == source }?["treated"] as? Bool
        }
        XCTAssertEqual(said("p9", "L9"), true, "where he put it")
        XCTAssertEqual(sources.first { ($0["id"] as? String) == "p9" }?["source_type"] as? String, "polyline")
        XCTAssertEqual(said("pC", "F9"), true, "what the Hub worked out, left alone")
        XCTAssertEqual(said("pM", "F0"), true)
        XCTAssertEqual(said("p0", "F0"), false, "taken off: a No for the source it touched")
        XCTAssertEqual(said("p1", "F1"), false, "not on a source: a No for each one it touched")
        XCTAssertEqual(said("p1", "L1"), false)
        XCTAssertEqual(said("p4", "F4"), false, "left to sort: on no source")
        XCTAssertNil(said("p9", "F9"), "close by and not touched: nothing is said of it")
        XCTAssertEqual(sources.filter { $0["treated"] as? Bool == true }.count, made.on, "one Yes for each piece of work on a source")
        // Nothing placed: as the Hub worked it out.
        let plain = try XCTUnwrap(try book.dotDaySends(page.key, placed: [:]))
        XCTAssertEqual(plain.on, page.counts.on)
        XCTAssertEqual(plain.off, page.counts.pick + page.counts.none)
    }

    func testTheSaveButtonSaysWhatHeIsSigning() {
        XCTAssertEqual(DotWork.daySaveWords(DotDayCounts(on: 20, pick: 5, none: 4, route: 1)), "Save: 20 on a source, 9 not on a source")
        XCTAssertEqual(DotWork.daySaveWords(DotDayCounts(on: 20, pick: 0, none: 0, route: 0)), "Save: 20 on a source")
        XCTAssertEqual(DotWork.daySaveWords(DotDayCounts(on: 0, pick: 2, none: 0, route: 0)), "Save: 2 not on a source")
        XCTAssertEqual(DotWork.daySaveWords(DotDayCounts(on: 0, pick: 0, none: 0, route: 3)), "Save")
        XCTAssertEqual(DotWork.daySaidWords(DotDayCounts(on: 20, pick: 5, none: 4, route: 1)), "20 on a source. 9 not on a source.")
    }

    func testWhileHeChoosesEveryChoiceIsAmberAndOneWithANumberKeepsAGreenEdge() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        // Number 7 (pC) touched F9 and has L9 close by. F9 has a number on it (pC itself).
        let look = try XCTUnwrap(FieldBook.dayLook(page, placed: [:], picked: "7"))
        let f9 = try XCTUnwrap(look.marks.first { $0.letter == "src:F9" })
        let l9 = try XCTUnwrap(look.marks.first { $0.letter == "src:L9" })
        XCTAssertEqual(f9.style, "lit", "what the work touched: filled")
        XCTAssertEqual(l9.style, "near", "only close by: outlined, and still his to tap")
        XCTAssertEqual(f9.color, DotWork.DayState.pick.color, "amber inside: a place it may go")
        XCTAssertEqual(l9.color, DotWork.DayState.pick.color)
        XCTAssertEqual(f9.edge, DotWork.DayState.on.color, "a green edge: a number is on it already")
        XCTAssertEqual(l9.edge, DotWork.DayState.pick.color)
        XCTAssertEqual(SourceMap.Coordinator.two("#f59e0b|#16a34a").edge, "#16a34a")
        XCTAssertEqual(SourceMap.Coordinator.two("#f59e0b").edge, "#f59e0b")
    }

    // ---- the card's changes (App 29) ----

    func testTheCardChangesAProductAnAmountAMethodAndMarksAMistake() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let plain = try XCTUnwrap(try book.dotDay())
        // As the DOT logged it: number 1 is 2 oz by hand can, number 8 has no amount, and both slots have no product.
        let one = try XCTUnwrap(plain.items.first { $0.id == "p0" })
        XCTAssertEqual([one.amount, one.unit, one.method], ["2", "oz", "hand_can"])
        XCTAssertEqual(one.usesProduct, true)
        XCTAssertEqual(plain.items.first { $0.id == "pM" }?.missing, true)
        XCTAssertEqual(DotWork.dayMissing(plain), "No amount on #8. Tap it, then Change.")
        XCTAssertEqual(plain.unnamed?.map { $0.label }, ["Slot 1", "Slot 2"])
        XCTAssertEqual(plain.methods?.map { $0.name }, ["truck", "hand can", "backpack", "granular spreader", "foot", "other"])
        XCTAssertEqual(plain.products?.count, 1)
        let day = plain.key
        // He names slot 2, changes number 1 to 3 oz by backpack, gives number 8 its amount, and marks number 2 a mistake.
        var fixes = DayFixes()
        fixes.slots[day + "|2"] = "p1"
        fixes.fix["p0"] = DotFix(typed: "3", unit: "oz", mistake: false, product: "", method: "backpack")
        fixes.fix["pM"] = DotFix(typed: "1.5", unit: "oz")
        fixes.fix["p1"] = DotFix(typed: "", unit: "", mistake: true)
        let page = try XCTUnwrap(try book.dotDay("", fixes: fixes))
        XCTAssertEqual(page.items.first { $0.id == "p0" }?.line, "Spot treatment \u{00B7} 9:00 AM \u{00B7} Made-up product \u{00B7} 3 oz \u{00B7} backpack")
        XCTAssertEqual(page.items.first { $0.id == "pM" }?.missing, false)
        XCTAssertEqual(DotWork.dayMissing(page), "")
        XCTAssertEqual(page.unnamed?.map { $0.label }, ["Slot 1"], "slot 2 has its product now")
        XCTAssertEqual(page.items.first { $0.id == "p1" }?.state, "mistake")
        XCTAssertEqual(page.counts, DotDayCounts(on: 3, pick: 4, none: 1, route: 1, mistake: 1))
        XCTAssertEqual(DotWork.dayCounts(page, [:]), page.counts, "the app counts a mistake as the bridge does")
        XCTAssertEqual(DotWork.daySaveWords(page.counts), "Save: 3 on a source, 5 not on a source", "a mistake is neither")
        // What is saved: only what he really changed, as the review sends a fix.
        let made = try XCTUnwrap(try book.dotDaySends(day, placed: [:], fixes: fixes))
        XCTAssertEqual(made.on, 3)
        XCTAssertEqual(made.off, 5)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: made.sends[0].body) as? [String: Any])
        let work = try XCTUnwrap(body["work"] as? [[String: Any]])
        func line(_ id: String) throws -> [String: Any] { try XCTUnwrap(work.first { ($0["id"] as? String) == id }) }
        XCTAssertEqual(Set(try line("p0").keys), ["id", "amount", "unit", "method"])
        XCTAssertEqual(try line("p0")["amount"] as? Double, 3)
        XCTAssertEqual(try line("pM")["amount"] as? Double, 1.5)
        XCTAssertEqual(try line("p1")["mistake"] as? Bool, true)
        XCTAssertEqual(Set(try line("p4").keys), ["id"], "not touched: nothing but that it was gone through")
        XCTAssertTrue((body["sources"] as? [[String: Any]] ?? []).allSatisfy { ($0["id"] as? String) != "p1" }, "a mistake is on no source, and says nothing of any")
        let slots = try XCTUnwrap(body["slots"] as? [[String: Any]])
        XCTAssertEqual(slots.count, 1)
        XCTAssertEqual(slots[0]["product"] as? String, "p1")
        XCTAssertEqual((slots[0]["slot"] as? NSNumber)?.intValue, 2)
        // Put back to exactly what the DOT logged: no fix at all.
        fixes.fix["p0"] = DotFix(typed: "2", unit: "oz", mistake: false, product: "", method: "hand_can")
        let back = try XCTUnwrap(try book.dotDaySends(day, placed: [:], fixes: fixes))
        let again = try XCTUnwrap((try JSONSerialization.jsonObject(with: back.sends[0].body) as? [String: Any])?["work"] as? [[String: Any]])
        XCTAssertEqual(Set(try XCTUnwrap(again.first { ($0["id"] as? String) == "p0" }).keys), ["id"])
    }

    // ---- more than one source, a breadcrumb's kind and drains, an added product (App 29b) ----

    func testOnePieceOfWorkOnMoreThanOneSourceAndTheRestOfTheCard() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let plain = try XCTUnwrap(try book.dotDay())
        let day = plain.key
        // As the DOT logged it: c6 is a source that passed 2 storm drains, c8 is a route.
        let c6 = try XCTUnwrap(plain.items.first { $0.id == "c6" })
        XCTAssertEqual(c6.crumb, true)
        XCTAssertEqual(c6.kindNow, "source")
        XCTAssertEqual(c6.drains, 2)
        XCTAssertNil(c6.drainsSaid)
        XCTAssertEqual(plain.items.first { $0.id == "c8" }?.kindNow, "route")
        // Number 2 (p1) touched F1 and L1: "All 2 it touched". A source it could never be on is dropped.
        let p1 = try XCTUnwrap(plain.items.first { $0.id == "p1" })
        XCTAssertEqual(DotWork.dayTouched(p1), ["F1", "L1"])
        XCTAssertEqual(DotWork.dayAllWords(2), "All 2 it touched")
        let placed = ["p1": DayPlaced(source: "F1", more: ["L1", "ZZ"])]
        XCTAssertEqual(DotWork.daySources(p1, placed), ["F1", "L1"])
        XCTAssertEqual(DotWork.daySays(p1, placed), "On 2 sources. You put it there.")
        XCTAssertEqual(DotWork.daySources(p1, [:]), [], "his to sort: on none yet")
        XCTAssertEqual(try XCTUnwrap(FieldBook.dayLook(plain, placed: placed)).ties.count, 5, "a line to each source it is on")
        // He says c8 is a source after all, that he treated c6's drains, and adds a product to number 1.
        var fixes = DayFixes()
        fixes.kind["c8"] = "source"
        fixes.drains["c6"] = true
        fixes.added["p0"] = [DotAdded(product: "p1", typed: "4", unit: "oz", method: "")]
        let page = try XCTUnwrap(try book.dotDay("", fixes: fixes))
        let c8 = try XCTUnwrap(page.items.first { $0.id == "c8" })
        XCTAssertEqual(c8.kindNow, "source")
        XCTAssertEqual(c8.needs, true, "the Hub never handed over a route's sources: they are fetched")
        XCTAssertEqual(c8.state, "pick")
        XCTAssertEqual(page.items.first { $0.id == "c6" }?.drainsSaid, true)
        XCTAssertEqual(page.items.first { $0.id == "p0" }?.added, [DotFixAdded(product: "p1", name: "Made-up product", amount: "4 oz")])
        XCTAssertEqual(page.counts, DotDayCounts(on: 3, pick: 6, none: 1, route: 0))
        // Saved: Yes for each source it is on, each drain a Yes, the kind he said, and the added product.
        let made = try XCTUnwrap(try book.dotDaySends(day, placed: placed, fixes: fixes))
        XCTAssertEqual(made.on, 4)
        XCTAssertEqual(made.off, 6)
        let counts = DotWork.dayCounts(page, placed)
        XCTAssertEqual([counts.on, counts.pick + counts.none], [made.on, made.off], "what is sent is what the button said")
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: made.sends[0].body) as? [String: Any])
        let sources = try XCTUnwrap(body["sources"] as? [[String: Any]])
        func yes(_ work: String) -> [String] { sources.filter { ($0["id"] as? String) == work && ($0["treated"] as? Bool) == true }.compactMap { $0["source_id"] as? String } }
        XCTAssertEqual(yes("p1"), ["F1", "L1"])
        XCTAssertEqual(yes("c6"), ["D6", "D7"])
        let work = try XCTUnwrap(body["work"] as? [[String: Any]])
        XCTAssertEqual(work.first { ($0["id"] as? String) == "c6" }?["drains"] as? Bool, true)
        XCTAssertEqual(work.first { ($0["id"] as? String) == "c8" }?["kind"] as? String, "source")
        let added = try XCTUnwrap(body["added"] as? [[String: Any]])
        XCTAssertEqual(added.count, 1)
        XCTAssertEqual(added[0]["id"] as? String, "p0")
        XCTAssertEqual(added[0]["amount"] as? Double, 4)
    }

    func testABreadcrumbTheDotWasNotToldTheKindOfAsksOnlyWhichItWas() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        let said = try XCTUnwrap(page.items.first { $0.id == "c6" })        // the DOT called it a source
        XCTAssertFalse(DotWork.dayUnsaid(said))
        let spot = try XCTUnwrap(page.items.first { $0.id == "p9" })        // a spot treatment with sources close by
        XCTAssertFalse(DotWork.dayUnsaid(spot))
        XCTAssertTrue(DotWork.dayCanPlace(spot))
        XCTAssertFalse(DotWork.dayCanPlace(said), "it touched no source and none is close by: nothing to tap")
        // The dark sheet is sized to the day's work, not to the county.
        let box = SourceMap.Coordinator.veil(round: [CLLocationCoordinate2D(latitude: 36.00, longitude: -119.50), CLLocationCoordinate2D(latitude: 36.01, longitude: -119.47)],
                                             or: CLLocationCoordinate2D(latitude: 0, longitude: 0))
        XCTAssertEqual(box.south, 35.98, accuracy: 0.0001)
        XCTAssertEqual(box.north, 36.03, accuracy: 0.0001)
        XCTAssertEqual(box.west, -119.52, accuracy: 0.0001)
        XCTAssertEqual(box.east, -119.45, accuracy: 0.0001)
        // The day page's pieces are on top only when they are the LAST pieces on the map, in their own order.
        final class Piece {}
        let a = Piece(), b = Piece(), c = Piece(), d = Piece()
        let id = { (p: Piece) in ObjectIdentifier(p) }
        XCTAssertTrue(SourceMap.Coordinator.onTop([id(c), id(d)], of: [id(a), id(b), id(c), id(d)]))
        XCTAssertFalse(SourceMap.Coordinator.onTop([id(c), id(d)], of: [id(c), id(d), id(a), id(b)]), "the district's sources were drawn again, over them")
        XCTAssertFalse(SourceMap.Coordinator.onTop([id(c), id(d)], of: [id(a), id(d), id(c)]))
        XCTAssertFalse(SourceMap.Coordinator.onTop([id(c), id(d)], of: [id(d)]))
        let lone = SourceMap.Coordinator.veil(round: [], or: CLLocationCoordinate2D(latitude: 36, longitude: -119))
        XCTAssertEqual(lone.north - lone.south, 0.04, accuracy: 0.0001, "no work placed: round the middle")
    }

    // HIS TAPS ON THE MAP THAT DAY PUT THE WORK ON ITS SOURCE (App 29d).
    func testHisTapsOnTheMapPutTheWorkOnItsSource() throws {
        let book = try FieldBook()
        // That day he tapped Treated on L9 and on F1, and Observed on F0 (where his DOT recorded treatments).
        let taps = #"{"ok":true,"taps":[{"kind":"polyline","id":"L9","tap":"treated","at":"2026-11-08T17:30:00Z"},{"kind":"polygon","id":"F0","tap":"observed","at":"2026-11-08T17:01:00Z"},{"kind":"polygon","id":"F1","tap":"treated","at":"2026-11-08T17:05:00Z"}],"#
        let tapped = work5.replacingOccurrences(of: #"{"ok":true,"#, with: taps)
        XCTAssertNotEqual(tapped, work5)
        _ = try XCTUnwrap(try book.dotOpen(Data(tapped.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        func of(_ id: String) throws -> DotDayItem { try XCTUnwrap(page.items.first { $0.id == id }) }
        XCTAssertEqual(try of("p1").tapped, ["F1"], "it touched F1 and L1, and he tapped F1")
        XCTAssertEqual(try of("p9").tapped, ["L9"], "it touched NO source: his tap on one close by counts")
        XCTAssertEqual(try of("pC").tapped, [], "it touched F9: his tap on L9 next door must not pull it off F9")
        XCTAssertEqual(try of("pC").state, "on")
        XCTAssertEqual(try of("p0").tapped, [], "he tapped Observed, the DOT recorded a treatment: nothing is placed by that tap")
        XCTAssertEqual(try of("p0").says, "On F0. You tapped Observed here, and your DOT recorded a treatment. Your tap was not used.")
        XCTAssertEqual(try of("p4").tapped, [], "no tap on anything it touched")

        // The page opens with those two already on their sources.
        let got = DotWork.dayTapPlaces(page, placed: [:], used: [])
        XCTAssertEqual(got.placed, ["p1": DayPlaced(source: "F1"), "p9": DayPlaced(source: "L9")])
        XCTAssertEqual(got.used, ["p1", "p9"])
        XCTAssertEqual(DotWork.dayCounts(page, got.placed), DotDayCounts(on: 5, pick: 3, none: 1, route: 1))
        XCTAssertEqual(DotWork.daySays(try of("p9"), got.placed), "On L9. Your tap put it there.")
        XCTAssertTrue(DotWork.dayByTap(try of("p1"), got.placed))

        // A number his tap put there, untouched, is how the day came in: there is nothing to start over. Moved, there is.
        XCTAssertFalse(DotWork.dayHasMine(page, placed: got.placed, fixes: DayFixes()))
        XCTAssertTrue(DotWork.dayHasMine(page, placed: ["p1": DayPlaced(source: "L1")], fixes: DayFixes()))
        // Start over: the taps are offered again (they are no longer "used"), and put their work back.
        XCTAssertEqual(DotWork.dayTapPlaces(page, placed: [:], used: []).placed, got.placed)
        // A tap is used ONCE. He takes number 4 off: the same tap does not put it back. Nor after Undo.
        var placed = got.placed
        placed["p9"] = DayPlaced()
        XCTAssertEqual(DotWork.dayTapPlaces(page, placed: placed, used: got.used).placed, placed)
        placed["p9"] = nil
        XCTAssertNil(DotWork.dayTapPlaces(page, placed: placed, used: got.used).placed["p9"])
        // What he had already done with a piece of work stands: his tap does not move it. And its card says HE put it there.
        let own = DotWork.dayTapPlaces(page, placed: ["p1": DayPlaced(source: "L1")], used: [])
        XCTAssertEqual(own.placed["p1"], DayPlaced(source: "L1"))
        XCTAssertTrue(own.used.contains("p1"))
        XCTAssertEqual(DotWork.daySays(try of("p1"), own.placed), "On L1. You put it there.")
        XCTAssertFalse(DotWork.dayByTap(try of("p1"), own.placed))

        // Saved, his taps are answers like any other: Yes where they put it, No for what else it touched.
        let made = try XCTUnwrap(try book.dotDaySends(page.key, placed: got.placed))
        XCTAssertEqual(made.on, 5)
        XCTAssertEqual(made.off, 4)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: made.sends[0].body) as? [String: Any])
        let sources = try XCTUnwrap(body["sources"] as? [[String: Any]])
        func said(_ work: String, _ source: String) -> Bool? {
            sources.first { ($0["id"] as? String) == work && ($0["source_id"] as? String) == source }?["treated"] as? Bool
        }
        XCTAssertEqual(said("p1", "F1"), true)
        XCTAssertEqual(said("p1", "L1"), false)
        XCTAssertEqual(said("p9", "L9"), true)
        XCTAssertEqual(said("pC", "F9"), true)
        XCTAssertNil(said("pC", "L9"))

        // With no taps, nothing is placed for him.
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let plain = try XCTUnwrap(try book.dotDay())
        let none = DotWork.dayTapPlaces(plain, placed: [:], used: [])
        XCTAssertTrue(none.placed.isEmpty)
        XCTAssertTrue(none.used.isEmpty)
    }

    // AN OBSERVED PRESS IS LAID OUT LIKE A TREATMENT (App 29f: "observed should be treated just like treatments"), and
    // a press may be put on a storm drain a little past its reach (App 29e).
    func testAnObservedPressIsLaidOutLikeATreatmentAndADrainPastItsReachIsOffered() throws {
        let book = try FieldBook()
        var data = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(work5.utf8)) as? [String: Any])
        var presses = try XCTUnwrap(data["presses"] as? [[String: Any]])
        // Numbers 4 and 7 (p9: touched nothing, two sources close by. pC: touched F9) were OBSERVED presses.
        for i in presses.indices where ["p9", "pC"].contains(presses[i]["id"] as? String ?? "") { presses[i]["kind"] = "OBSERVED" }
        // One more spot treatment, pD, about 44 feet from a storm drain's pin (DN) and about 300 from another (DF).
        var extra = presses[0]
        extra["id"] = "pD"; extra["row_no"] = 99; extra["time"] = "2026-11-08T19:00:00Z"; extra["lat"] = 36.0005; extra["lon"] = -119.48
        presses.append(extra)
        data["presses"] = presses
        var sources = try XCTUnwrap(data["sources"] as? [String: Any])
        var drains = try XCTUnwrap(sources["drains"] as? [[String: Any]])
        drains.append(["id": "DN", "name": "DN", "lat": 36.0005, "lon": -119.47985])
        drains.append(["id": "DF", "name": "DF", "lat": 36.0005, "lon": -119.479])
        sources["drains"] = drains
        data["sources"] = sources
        data["drain_near_feet"] = 100                      // the district's own "a little past his reach"
        _ = try XCTUnwrap(try book.dotOpen(try JSONSerialization.data(withJSONObject: data)))
        let page = try XCTUnwrap(try book.dotDay())
        func of(_ id: String) throws -> DotDayItem { try XCTUnwrap(page.items.first { $0.id == id }) }

        // The observed press that touched nothing: the sources close by are his to pick, as for a spot treatment.
        XCTAssertEqual(try of("p9").what, "observed")
        XCTAssertEqual(try of("p9").state, "pick")
        XCTAssertEqual(try of("p9").cands.map(\.id), ["F9", "L9"])
        XCTAssertEqual(try of("p9").says, "It touched no source. 2 are close by.")
        XCTAssertTrue(DotWork.dayCanPlace(try of("p9")))
        // The observed press that touched a source is on it, and the one next door is still offered.
        XCTAssertEqual(try of("pC").state, "on")
        XCTAssertEqual(try of("pC").onId, "F9")
        XCTAssertEqual(try of("pC").cands.map(\.id), ["F9", "L9"])
        // The spot treatment by the drain: the drain a little past its reach is his to pick. The far one is not.
        XCTAssertEqual(try of("pD").state, "pick")
        XCTAssertEqual(try of("pD").cands.map(\.id), ["DN"])
        XCTAssertEqual(try of("pD").cands.first?.type, "sd")
        XCTAssertNotEqual(try of("pD").cands.first?.touched, true)
        XCTAssertEqual(try of("pD").says, "It touched no source. 1 is close by.")
        XCTAssertTrue(page.sources.contains { $0.id == "DN" })
        XCTAssertFalse(page.sources.contains { $0.id == "DF" })
        XCTAssertEqual(page.counts, DotDayCounts(on: 3, pick: 6, none: 1, route: 1))

        // He puts it on that drain: saved as a Yes for the drain.
        let made = try XCTUnwrap(try book.dotDaySends(page.key, placed: ["pD": DayPlaced(source: "DN")]))
        XCTAssertEqual(made.on, 4)
        XCTAssertEqual(made.off, 6)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: made.sends[0].body) as? [String: Any])
        let sent = try XCTUnwrap(body["sources"] as? [[String: Any]])
        let drain = try XCTUnwrap(sent.first { ($0["id"] as? String) == "pD" })
        XCTAssertEqual(drain["source_id"] as? String, "DN")
        XCTAssertEqual(drain["source_type"] as? String, "sd")
        XCTAssertEqual(drain["treated"] as? Bool, true)
        XCTAssertNil(sent.first { ($0["id"] as? String) == "p9" }, "left to sort, it is on no source: nothing is said of any source for it")

        // An OBSERVED press by that drain is offered it too.
        for i in presses.indices where (presses[i]["id"] as? String) == "pD" { presses[i]["kind"] = "OBSERVED" }
        data["presses"] = presses
        _ = try XCTUnwrap(try book.dotOpen(try JSONSerialization.data(withJSONObject: data)))
        XCTAssertEqual(try XCTUnwrap(try XCTUnwrap(try book.dotDay()).items.first { $0.id == "pD" }).cands.map(\.id), ["DN"])

        // The district has that distance switched off (0): no drain is offered past its reach.
        data["drain_near_feet"] = 0
        _ = try XCTUnwrap(try book.dotOpen(try JSONSerialization.data(withJSONObject: data)))
        let off = try XCTUnwrap(try XCTUnwrap(try book.dotDay()).items.first { $0.id == "pD" })
        XCTAssertEqual(off.state, "none")
        XCTAssertTrue(off.cands.isEmpty)
    }

    // THE SAVE SCREEN (App 29f): the day's totals, and a loud warning that never blocks.
    func testTheSaveScreenSaysWhatTheDayAddsUpToAndWarnsWithoutBlocking() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())
        // As the DOT sent it: number 8 (pM) has no amount, and slots 1 and 2 have no product yet.
        let raw = try XCTUnwrap(try book.dotDaySave(page.key, placed: [:]))
        XCTAssertEqual(raw.key, page.key)
        XCTAssertEqual(raw.work, 10)
        XCTAssertEqual(raw.on, 3)
        XCTAssertEqual(raw.off, 6)
        XCTAssertEqual(raw.products, [DaySaveLine(name: "P2", amount: "14 oz"), DaySaveLine(name: "P1", amount: "2 gal")])
        XCTAssertEqual(raw.also, ["1 fog/WALS route. A route turns no source green."])
        XCTAssertEqual(raw.missing.map(\.id), ["pM"])
        XCTAssertEqual(raw.missing.first?.n, 8)
        XCTAssertTrue(try XCTUnwrap(raw.missing.first).words.hasPrefix("Spot treatment "))
        XCTAssertEqual(raw.unnamed, ["Slot 1", "Slot 2"])
        XCTAssertTrue(raw.warns)
        XCTAssertEqual(DotWork.daySheetTitle(raw), "Save " + page.label)
        XCTAssertEqual(DotWork.daySheetSmall(raw, name: "DOT-E4F5"), "DOT-E4F5 \u{00B7} 10 pieces of work")
        XCTAssertEqual(DotWork.dayWarnTitle(raw), "1 treatment has no amount. Slot 1, Slot 2 have no product")
        XCTAssertEqual(DotWork.dayFixWords(raw), "Fix 1 amount", "the big button goes to the fix")
        XCTAssertTrue(DotWork.dayGapWords(try XCTUnwrap(raw.missing.first)).hasPrefix("8 \u{00B7} Spot treatment "))
        // SAVING IS NEVER BLOCKED: with the amount still missing the day's answers are made all the same.
        XCTAssertFalse(try XCTUnwrap(try book.dotDaySends(page.key, placed: [:])).sends.isEmpty)

        // He types the amount, names slot 2, marks number 2 a mistake, adds a product to number 1 and puts number 4 on L9.
        var fixes = DayFixes()
        fixes.fix = ["pM": DotFix(typed: "1.5", unit: "oz", mistake: false, product: "", method: ""), "p1": DotFix(typed: "", unit: "", mistake: true, product: "", method: "")]
        fixes.slots = [page.key + "|2": "p1"]
        fixes.added = ["p0": [DotAdded(product: "p1", typed: "4", unit: "oz", method: "")]]
        let fixed = try XCTUnwrap(try book.dotDaySave(page.key, placed: ["p9": DayPlaced(source: "L9")], fixes: fixes))
        XCTAssertEqual(fixed.on, 4)
        XCTAssertEqual(fixed.off, 4)
        XCTAssertEqual(fixed.products, [DaySaveLine(name: "Made-up product", amount: "13.5 oz"), DaySaveLine(name: "P1", amount: "2 gal")],
                       "the amount he typed and the product he added are in the day's total; the mistake is not")
        XCTAssertEqual(fixed.also, ["1 fog/WALS route. A route turns no source green.", "1 mistake left out."])
        XCTAssertTrue(fixed.missing.isEmpty)
        XCTAssertEqual(fixed.unnamed, ["Slot 1"])
        XCTAssertEqual(DotWork.dayWarnTitle(fixed), "Slot 1 has no product")
        XCTAssertEqual(DotWork.dayFixWords(fixed), "Go back", "only a slot to name: the big button goes back to the page's red bar")

        // A SAFETY NET (App 30a): a press with no position cannot be drawn, so it is not on the page. (A DOT refuses a
        // press with no fix, so there should be none.) It is still saved with the day, on no source, and the save screen says so.
        var data = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(work5.utf8)) as? [String: Any])
        var presses = try XCTUnwrap(data["presses"] as? [[String: Any]])
        var lost = presses[0]
        lost["id"] = "pX"; lost["row_no"] = 98; lost["lat"] = NSNull(); lost["lon"] = NSNull()
        presses.append(lost)
        data["presses"] = presses
        _ = try XCTUnwrap(try book.dotOpen(try JSONSerialization.data(withJSONObject: data)))
        let with = try XCTUnwrap(try book.dotDay())
        XCTAssertEqual(with.items.count, 10, "it is not on the page")
        XCTAssertFalse(with.items.contains { $0.id == "pX" })
        let sent = try XCTUnwrap(try book.dotDaySends(with.key, placed: [:]))
        XCTAssertEqual(sent.sends[0].work, 11, "but it is gone through with the day")
        let sentBody = try XCTUnwrap(try JSONSerialization.jsonObject(with: sent.sends[0].body) as? [String: Any])
        XCTAssertTrue((sentBody["work"] as? [[String: Any]] ?? []).contains { ($0["id"] as? String) == "pX" })
        XCTAssertFalse((sentBody["sources"] as? [[String: Any]] ?? []).contains { ($0["id"] as? String) == "pX" }, "and is on no source")
        XCTAssertTrue(try XCTUnwrap(try book.dotDaySave(with.key, placed: [:])).also.contains("1 piece of work had no position. Saved as not on a source."))

        // The words, by themselves.
        let clean = DaySave(key: "k", label: "Saturday Dec 26", work: 1, on: 1, off: 0, products: [], also: [], missing: [], unnamed: [])
        XCTAssertFalse(clean.warns)
        XCTAssertEqual(DotWork.daySheetSmall(clean, name: ""), "1 piece of work")
        XCTAssertEqual(DotWork.dayWarnTitle(clean), "")
        let two = DaySave(key: "k", label: "d", work: 3, on: 1, off: 2, products: [], also: [],
                          missing: [DaySaveGap(id: "a", n: 7, words: "Spot treatment 2:14 PM"), DaySaveGap(id: "b", n: 15, words: "Breadcrumb 3:40 PM")], unnamed: [])
        XCTAssertEqual(DotWork.dayWarnTitle(two), "2 treatments have no amount")
        XCTAssertEqual(DotWork.dayFixWords(two), "Fix 2 amounts")
        XCTAssertEqual(DotWork.dayGapWords(two.missing[1]), "15 \u{00B7} Breadcrumb 3:40 PM")
        XCTAssertTrue(DotWork.dayWarnHint(two).contains("amount not said"))
        // The strip says so while a day page he worked on is not saved.
        XCTAssertEqual(DotWork.line("DOT-E4F5 work to check: 3 spot treatments.", unsaved: true), "DOT-E4F5 work to check: 3 spot treatments. Your day page is not saved yet.")
        XCTAssertEqual(DotWork.line("", unsaved: true), "Your day page is not saved yet.")
        XCTAssertEqual(DotWork.line("x", unsaved: false), "x")
    }

    // THE DAY PAGE IS KEPT AS HE LEFT IT, AND ONLY THE DAY HE SAVED IS FINISHED WITH (App 29d).
    func testTheDayPageIsKeptAndOnlyTheSavedDayIsDropped() throws {
        let book = try FieldBook()
        _ = try XCTUnwrap(try book.dotOpen(Data(work5.utf8)))
        let page = try XCTUnwrap(try book.dotDay())                           // 2026-11-08: p0 ... c8
        var fixes = DayFixes()
        fixes.fix = ["p0": DotFix(typed: "3", unit: "oz", mistake: false, product: "p1", method: "backpack"), "other": DotFix(typed: "", unit: "", mistake: true)]
        fixes.kind = ["c8": "source", "other2": "route"]
        fixes.drains = ["c6": true, "other2": false]
        fixes.added = ["p0": [DotAdded(product: "p1", typed: "4", unit: "oz", method: "")], "other": [DotAdded(product: "p1", typed: "1", unit: "oz", method: "")]]
        fixes.slots = [page.key + "|2": "p1", "1999-01-01|2": "p1"]
        let kept = DayKept(placed: ["p9": DayPlaced(source: "L9", more: ["F9"]), "p1": DayPlaced(none: true), "other": DayPlaced(source: "X")],
                           fixes: fixes, tapsUsed: ["other", "p9"])
        XCTAssertFalse(kept.isEmpty)
        // It goes to the iPad and comes back the same.
        let back = try JSONDecoder().decode(DayKept.self, from: try JSONEncoder().encode(kept))
        XCTAssertEqual(back, kept)
        // He saves that day: its work is finished with, another day's is still kept.
        let left = DotWork.dayLeft(kept, without: page)
        XCTAssertEqual(left.placed, ["other": DayPlaced(source: "X")])
        XCTAssertEqual(left.fixes.fix, ["other": DotFix(typed: "", unit: "", mistake: true)])
        XCTAssertEqual(left.fixes.kind, ["other2": "route"])
        XCTAssertEqual(left.fixes.drains, ["other2": false])
        XCTAssertEqual(left.fixes.added.keys.sorted(), ["other"])
        XCTAssertEqual(left.fixes.slots, ["1999-01-01|2": "p1"])
        XCTAssertEqual(left.tapsUsed, ["other"])
        XCTAssertFalse(left.isEmpty)
        // HE SENDS THE DOT'S LOG AGAIN, with more work in it (App 29g): what he had done is kept BY PIECE OF WORK, so it
        // is all still there. Only work the Hub no longer hands over, and a slot of a day that is gone, are dropped.
        let ids = try book.dotWorkIds()
        XCTAssertEqual(ids, ["p0", "p1", "p4", "p9", "pA", "pB", "pC", "pM", "c6", "c8"])
        let still = DotWork.dayStill(kept, work: ids, days: [page.key])
        XCTAssertEqual(still.placed, ["p9": DayPlaced(source: "L9", more: ["F9"]), "p1": DayPlaced(none: true)])
        XCTAssertEqual(still.fixes.fix.keys.sorted(), ["p0"])
        XCTAssertEqual(still.fixes.kind, ["c8": "source"])
        XCTAssertEqual(still.fixes.drains, ["c6": true])
        XCTAssertEqual(still.fixes.added.keys.sorted(), ["p0"])
        XCTAssertEqual(still.fixes.slots, [page.key + "|2": "p1"])
        XCTAssertEqual(still.tapsUsed, ["p9"])
        // "START THIS DAY OVER": there is something of his on this day while he has placed or changed anything on it...
        XCTAssertTrue(DotWork.dayHasMine(page, placed: kept.placed, fixes: DayFixes()))
        XCTAssertTrue(DotWork.dayHasMine(page, placed: [:], fixes: kept.fixes))
        var slotOnly = DayFixes(); slotOnly.slots = [page.key + "|2": "p1"]
        XCTAssertTrue(DotWork.dayHasMine(page, placed: [:], fixes: slotOnly))
        // ... and nothing when the page is as it came in, or when what he did was all on another day.
        XCTAssertFalse(DotWork.dayHasMine(page, placed: [:], fixes: DayFixes()))
        var elsewhere = DayFixes(); elsewhere.slots = ["1999-01-01|2": "p1"]; elsewhere.kind = ["other2": "route"]
        XCTAssertFalse(DotWork.dayHasMine(page, placed: ["other": DayPlaced(source: "X")], fixes: elsewhere))
        // Starting over drops this day's work and keeps the rest: what is left is what dayLeft says (as after a save).
        XCTAssertFalse(DotWork.dayHasMine(page, placed: left.placed, fixes: left.fixes))
        XCTAssertEqual(DotWork.dayOverTitle(page), "Start " + page.label + " over?")
        // With one day there is nothing to say of other days; with two, the page says so.
        XCTAssertEqual(DotWork.dayManyWords(page), "")
        // With only that day's work on the page, nothing is left to keep.
        let only = DayKept(placed: ["p9": DayPlaced(source: "L9")], fixes: DayFixes(), tapsUsed: ["p9"])
        XCTAssertTrue(DotWork.dayLeft(only, without: page).isEmpty)
        XCTAssertTrue(DayKept(placed: [:], fixes: DayFixes(), tapsUsed: []).isEmpty)
    }

    func testWhatAddingAProductTakes() {
        let amount: (String) -> String = { Double($0) == nil ? "" : $0 }
        XCTAssertEqual(DayEdit.checkAdd(DotAdded(product: "", typed: "4", unit: "oz", method: ""), amount: amount), .noProduct)
        XCTAssertEqual(DayEdit.checkAdd(DotAdded(product: "p1", typed: "x", unit: "oz", method: ""), amount: amount), .badAmount)
        XCTAssertEqual(DayEdit.checkAdd(DotAdded(product: "p1", typed: "4", unit: "", method: ""), amount: amount), .noUnit)
        XCTAssertEqual(DayEdit.checkAdd(DotAdded(product: "p1", typed: "4", unit: "oz", method: ""), amount: amount), .good)
    }

    func testWhatTheCardsDoneTakes() {
        let amount: (String) -> String = { Double($0) == nil ? "" : $0 }
        XCTAssertEqual(DayEdit.check(typed: "", unit: "", amount: amount), .good, "nothing typed: the amount is left as it was")
        XCTAssertEqual(DayEdit.check(typed: "abc", unit: "oz", amount: amount), .badAmount)
        XCTAssertEqual(DayEdit.check(typed: "1.5", unit: "", amount: amount), .noUnit)
        XCTAssertEqual(DayEdit.check(typed: "1.5", unit: "oz", amount: amount), .good)
    }

    func testOnlyTheNumberHePickedIsBrightAndAllAreWhenNoneIs() {
        XCTAssertEqual(DotWork.dayPinStrength(picked: true, anyPicked: true), 1)
        XCTAssertLessThan(DotWork.dayPinStrength(picked: false, anyPicked: true), 0.5, "the others fade back")
        XCTAssertEqual(DotWork.dayPinStrength(picked: false, anyPicked: false), 1, "none picked: every number invites a tap")
    }

    func testHowFarATapIsFromAnOutline() {
        let square = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 100), CGPoint(x: 0, y: 100)]
        XCTAssertEqual(DotWork.farFrom(CGPoint(x: 50, y: -10), square, closed: true), 10, accuracy: 0.01)
        XCTAssertEqual(DotWork.farFrom(CGPoint(x: -20, y: 50), square, closed: true), 20, accuracy: 0.01, "the edge that closes it counts")
        XCTAssertEqual(DotWork.farFrom(CGPoint(x: -20, y: 50), square, closed: false), CGFloat(20 * 20 + 50 * 50).squareRoot(), accuracy: 0.01, "a line has no closing edge")
        XCTAssertEqual(DotWork.farFrom(CGPoint(x: 3, y: 4), [CGPoint(x: 0, y: 0)], closed: false), 5, accuracy: 0.01, "a point source")
        XCTAssertEqual(DotWork.farFrom(CGPoint(x: 3, y: 4), [], closed: false), .greatestFiniteMagnitude)
    }

    func testTheMapIsAskedForAgainOnlyWhenTheHubTookSomething() {
        var tally = DotTally()
        XCTAssertFalse(DotWork.mapAgain(tally), "nothing went: nothing new to draw")
        tally.waiting = 4
        XCTAssertFalse(DotWork.mapAgain(tally), "kept on the iPad with no signal: the Hub has nothing new")
        tally.tooLate = 2
        XCTAssertFalse(DotWork.mapAgain(tally))
        tally.saved = 1
        XCTAssertTrue(DotWork.mapAgain(tally), "the Hub took one: what he treated turns green now")
    }

    func testHowASaveWentInHisWords() {
        let said = "You said Yes for 6 sources: 6 treated, 0 observed."
        XCTAssertEqual(DotWork.result(DotTally(saved: 10), said: said, more: false), DotResult(words: "Saved.", small: said, good: true, refused: "", more: false))
        XCTAssertEqual(DotWork.result(DotTally(saved: 10, refused: 2), said: said, more: true).refused, "The Hub did not keep 2 answers. Tell the office. The rest is saved.")
        XCTAssertTrue(DotWork.result(DotTally(saved: 10), said: said, more: true).more)
        let kept = DotWork.result(DotTally(waiting: 10), said: said, more: true)
        XCTAssertEqual(kept.words, "No signal. Your answers are kept on this iPad. They send by themselves when there is signal.")
        XCTAssertFalse(kept.good)
        XCTAssertFalse(kept.more, "more work is not offered while answers wait")
        XCTAssertEqual(DotWork.result(DotTally(waiting: 10, busy: true), said: said, more: false).words, DotWork.busyKeptWords)
        XCTAssertEqual(DotWork.result(DotTally(tooLate: 10), said: said, more: false).words, "Too late to save these answers. You will be asked again after your next upload.")
        XCTAssertEqual(DotWork.result(DotTally(saved: 5, tooLate: 5), said: said, more: false).words, "Saved.")
        // He is never told to tap again.
        for words in [DotWork.keptWords, DotWork.busyKeptWords, DotWork.tooLateWords, DotWork.waitingLine(3, name: "DOT-E4F5")] {
            XCTAssertFalse(words.lowercased().contains("tap "), words)
        }
        XCTAssertEqual(DotWork.waitingLine(1, name: "DOT-E4F5"), "DOT-E4F5: your answers for 1 piece of work are kept on this iPad. They send by themselves when there is signal.")
        XCTAssertEqual(DotWork.waitingLine(0, name: "DOT-E4F5"), "")
    }

    func testAnswersAreKeptOnTheIPad() throws {
        // The sends waiting to go.
        let queue = DotQueue(shelf: "test-dot-queue")
        queue.empty()
        XCTAssertEqual(queue.load(), [])
        let one = DotSend(id: "a", serial: "A0B1C2D3E4F5", upload: "u1", key: "k1", body: Data(#"{"work":[]}"#.utf8), work: 3)
        let two = DotSend(id: "b", serial: "A0B1C2D3E4F5", upload: "u1", key: "k1", body: Data("{}".utf8), work: 1)
        XCTAssertTrue(queue.save([one, two]))
        XCTAssertEqual(queue.load(), [one, two], "in the order they were saved")
        queue.empty()
        XCTAssertEqual(queue.load(), [])
        // What he was in the middle of: every part of it comes back.
        var said = DotSaid(product: ["2026-11-08|2": "p1"])
        said.kind["c8"] = "source"; said.drains["c6"] = false; said.spotFor["p4"] = "others"
        said.at = [DotAtSaid(id: "p9", picks: ["F9"])]; said.yes["p0"] = ["F0": true]; said.ticks["pC"] = false
        said.bunch["pA"] = ["DA": true]; said.bunchEach["pA"] = true
        said.fix["pM"] = DotFix(typed: "1.5", unit: "oz"); said.slotsDone = true; said.severalAt = 2; said.amountsAsked = true
        let kept = DotKept(upload: "u1", said: said)
        let shelf = HubShelves.dotSaid("test-dot-said")
        XCTAssertTrue(shelf.save("A0B1C2D3E4F5", kept))
        XCTAssertEqual(shelf.load("A0B1C2D3E4F5"), kept)
        shelf.remove("A0B1C2D3E4F5")
        XCTAssertNil(shelf.load("A0B1C2D3E4F5"))
    }

    func testShowMeTheMapFollowsTheQuestionOnTheScreen() throws {
        let book = try FieldBook()
        var said = DotSaid(product: try XCTUnwrap(try book.dotOpen(Data(work3.utf8))))
        said.slotsDone = true; said.kindsDone = true
        // The drains question is about a breadcrumb: the map gets its path. (This book holds none of the iPad's
        // sources, so no source is marked: only a source the iPad holds can be.)
        var look = try XCTUnwrap(try book.dotLook(said))
        XCTAssertEqual(look.path.count, 2, "the path he walked")
        XCTAssertEqual(look.marks, [])
        XCTAssertEqual(look.lat, look.path[1][0], accuracy: 0.000001)
        // "What was this for?" is about a press: one place, no path.
        said.drains["c6"] = false
        look = try XCTUnwrap(try book.dotLook(said))
        XCTAssertEqual(look.path, [])
        // A row of the ticked list, by its own id; then the several-sources question on the screen.
        said.spotFor["p4"] = "others"
        let p0 = try XCTUnwrap(try book.dotLook(said, work: "p0"))
        said.oneDone = true
        let p1 = try XCTUnwrap(try book.dotLook(said))
        XCTAssertNotEqual(p0.lon, p1.lon, "two pieces of work, two places")
        // Past the last question there is nothing to show.
        said.severalAt = 1
        XCTAssertNil(try book.dotLook(said))
        XCTAssertNil(try FieldBook().dotLook(DotSaid()), "no review open")
    }

    func testTheSmallParts() {
        XCTAssertEqual(DotWork.groups([]).count, 0)
        XCTAssertEqual(DotWork.groups((1...45).map { "c\($0)" }).map { $0.count }, [20, 20, 5], "no more in one ask than the Hub takes")
        var said = DotSaid()
        said.kind["c1"] = "route"; said.drains["c1"] = true; said.severalAt = 2
        let wire = said.wire
        XCTAssertEqual(Set(wire.keys), ["product", "kind", "drains", "spotFor", "yes", "at", "bunch", "bunchEach", "fix", "added", "tapYes", "slotsDone", "kindsDone", "oneDone", "severalAt", "amountsAsked", "amountsDone"])
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: wire))
        XCTAssertEqual(wire["severalAt"] as? Int, 2)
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
