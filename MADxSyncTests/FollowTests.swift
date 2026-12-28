//
//  FollowTests.swift
//  MADxSyncTests
//
//  The map follows the truck (App 24): when it moves, and when it must not.
//

import XCTest
@testable import MADxSync

final class FollowTests: XCTestCase {

    func testItGoesToHimTheFirstTimeAndSlidesAfter() {
        XCTAssertEqual(Follow.move(following: true, held: false, found: false, feet: 0), .first)
        XCTAssertEqual(Follow.move(following: true, held: false, found: true, feet: 60), .slide)
    }

    func testAParkedTruckDoesNotShakeTheMap() {
        XCTAssertEqual(Follow.move(following: true, held: false, found: true, feet: 4), .stay)
        XCTAssertEqual(Follow.move(following: true, held: false, found: true, feet: Follow.leastFeet), .slide)
    }

    func testItStopsWhenHeDragsTheMapAway() {
        XCTAssertEqual(Follow.move(following: false, held: false, found: true, feet: 500), .stay)
        XCTAssertEqual(Follow.move(following: false, held: false, found: false, feet: 0), .stay, "not even the first time: he is looking at something")
    }

    func testTheMapNeverMovesUnderAPinHeIsPlacing() {
        XCTAssertEqual(Follow.move(following: true, held: true, found: true, feet: 500), .stay)
        XCTAssertEqual(Follow.move(following: true, held: true, found: false, feet: 0), .stay)
    }

    // A ROW THAT WRAPS (App 29i): side by side while there is room, and the rest on the next line at full size.
    func testARowThatWraps() {
        let b = CGSize(width: 100, height: 44)
        // An iPad: four buttons of 100 with 8 between them fit in 800, on one line.
        let wide = FlowRow.place([b, b, b, b], width: 800, spacing: 8, lineSpacing: 8)
        XCTAssertEqual(wide.at.map(\.x), [0, 108, 216, 324])
        XCTAssertEqual(wide.at.map(\.y), [0, 0, 0, 0])
        XCTAssertEqual(wide.size, CGSize(width: 424, height: 44))
        // Narrower: 320 takes three on a line (the third ends at 316) and the fourth goes down. 300 takes two.
        let three = FlowRow.place([b, b, b, b], width: 320, spacing: 8, lineSpacing: 8)
        XCTAssertEqual(three.at.map(\.y), [0, 0, 0, 52])
        let two = FlowRow.place([b, b, b, b], width: 300, spacing: 8, lineSpacing: 8)
        XCTAssertEqual(two.at.map(\.x), [0, 108, 0, 108])
        XCTAssertEqual(two.at.map(\.y), [0, 0, 52, 52])
        XCTAssertEqual(two.size, CGSize(width: 208, height: 96))
        XCTAssertEqual(two.widths, [100, 100, 100, 100], "nothing is squeezed")
        // One thing wider than the row has a line to itself, and is given the row's width.
        let long = FlowRow.place([b, CGSize(width: 500, height: 20), b], width: 300, spacing: 8, lineSpacing: 8)
        XCTAssertEqual(long.at.map(\.y), [0, 52, 80])
        XCTAssertEqual(long.widths, [100, 300, 100])
        // A taller thing on a line sets that line's height.
        let tall = FlowRow.place([b, CGSize(width: 100, height: 60), b], width: 216, spacing: 8, lineSpacing: 8)
        XCTAssertEqual(tall.at.map(\.y), [0, 0, 68])
        XCTAssertEqual(FlowRow.place([], width: 300, spacing: 8, lineSpacing: 8).size, .zero)
    }
}
