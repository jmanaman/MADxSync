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
