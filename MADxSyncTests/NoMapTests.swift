//
//  NoMapTests.swift
//  MADxSyncTests
//
//  WHEN THERE IS NO MAP (App 37; Field/NoMap.swift): which of the three things is missing, and what is said.
//

import XCTest
@testable import MADxSync

final class NoMapTests: XCTestCase {
    func testWithNothingKeptAndNoSignalItSaysThereAreNoSourcesYet() {
        XCTAssertEqual(NoMap.state(sources: nil, reach: .noSignal, noteGone: false), .noSources(hubDown: false))
        XCTAssertEqual(NoMap.state(sources: nil, reach: .noHub, noteGone: false), .noSources(hubDown: true), "the Hub, not the signal: said as it is")
        XCTAssertEqual(NoMap.state(sources: nil, reach: .noSignal, noteGone: true), .noSources(hubDown: false), "this one cannot be put away: nothing works until it is fixed")
    }

    func testWhileTheMapIsBeingAskedForNothingIsSaid() {
        XCTAssertEqual(NoMap.state(sources: nil, reach: .loading, noteGone: false), .none)
        XCTAssertEqual(NoMap.state(sources: nil, reach: .ok, noteGone: false), .none)
    }

    func testWithNoSignalOneLineSaysThePictureIsOnlyWhereHeHasLooked() {
        XCTAssertEqual(NoMap.state(sources: 40, reach: .noSignal, noteGone: false), .pictureAsSeen)
        XCTAssertEqual(NoMap.state(sources: 40, reach: .noHub, noteGone: false), .pictureAsSeen)
        XCTAssertEqual(NoMap.state(sources: 40, reach: .noSignal, noteGone: true), .none, "he has read it and put it away")
        XCTAssertEqual(NoMap.state(sources: 40, reach: .ok, noteGone: false), .none, "with signal the picture loads: nothing to say")
        XCTAssertEqual(NoMap.state(sources: 40, reach: .loading, noteGone: false), .none)
    }

    func testADistrictWithNoSourcesSaysSoWithOrWithoutSignal() {
        XCTAssertEqual(NoMap.state(sources: 0, reach: .ok, noteGone: false), .emptyDistrict)
        XCTAssertEqual(NoMap.state(sources: 0, reach: .noSignal, noteGone: true), .emptyDistrict)
    }

    func testTheWordsNameTheDeviceInHisHandAndPromiseOnlyWhatIsTrue() {
        XCTAssertTrue(NoMap.noSourcesTitle.contains(Phone.here))
        XCTAssertTrue(NoMap.noSourcesWhy(hubDown: false).hasPrefix(Phone.hereCap))
        XCTAssertTrue(NoMap.noSourcesWhy(hubDown: true).hasPrefix("The Hub is not answering"))
        XCTAssertTrue((NoMap.noSourcesSafe + NoMap.noSourcesSafeMore).contains("goes to the Hub by itself"))
        // The app cannot see what Apple's map holds: the line says what is true everywhere, never "no picture here".
        XCTAssertTrue(NoMap.asSeenRest.contains("only where \(Phone.here) has looked before"))
        XCTAssertFalse((NoMap.asSeenLead + NoMap.asSeenRest).lowercased().contains("no background picture"))
        XCTAssertTrue(NoMap.emptyWords.contains("not on a source"))
    }
}
