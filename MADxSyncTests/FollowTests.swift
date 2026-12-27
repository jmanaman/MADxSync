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
}
