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
        XCTAssertEqual(NoMap.state(sources: nil, reach: .noSignal, pictureFailed: false), .noSources(hubDown: false))
        XCTAssertEqual(NoMap.state(sources: nil, reach: .noHub, pictureFailed: false), .noSources(hubDown: true), "the Hub, not the signal: said as it is")
        XCTAssertEqual(NoMap.state(sources: nil, reach: .noSignal, pictureFailed: true), .noSources(hubDown: false), "the bigger thing missing is the one said")
    }

    func testWhileTheMapIsBeingAskedForNothingIsSaid() {
        XCTAssertEqual(NoMap.state(sources: nil, reach: .loading, pictureFailed: false), .none)
        XCTAssertEqual(NoMap.state(sources: nil, reach: .ok, pictureFailed: false), .none)
    }

    func testSourcesKeptAndNoPictureIsOneQuietLine() {
        XCTAssertEqual(NoMap.state(sources: 40, reach: .noSignal, pictureFailed: true), .noPicture)
        XCTAssertEqual(NoMap.state(sources: 40, reach: .ok, pictureFailed: true), .noPicture, "whatever the top bar says of the Hub: it is the picture that is not here")
        XCTAssertEqual(NoMap.state(sources: 40, reach: .noSignal, pictureFailed: false), .none, "no signal with the picture kept: the top bar says it, and that is enough")
        XCTAssertEqual(NoMap.state(sources: 40, reach: .ok, pictureFailed: false), .none)
    }

    func testADistrictWithNoSourcesSaysSoWithOrWithoutSignal() {
        XCTAssertEqual(NoMap.state(sources: 0, reach: .ok, pictureFailed: false), .emptyDistrict)
        XCTAssertEqual(NoMap.state(sources: 0, reach: .noSignal, pictureFailed: true), .emptyDistrict)
    }

    func testTheWordsNameTheDeviceInHisHandAndPromiseOnlyWhatIsTrue() {
        XCTAssertTrue(NoMap.noSourcesTitle.contains(Phone.here))
        XCTAssertTrue(NoMap.noSourcesWhy(hubDown: false).hasPrefix(Phone.hereCap))
        XCTAssertTrue(NoMap.noSourcesWhy(hubDown: true).hasPrefix("The Hub is not answering"))
        XCTAssertTrue((NoMap.noSourcesSafe + NoMap.noSourcesSafeMore).contains("goes to the Hub by itself"))
        XCTAssertFalse(NoMap.noPictureLead.lowercased().contains("signal"), "the picture can be missing with signal too: the line does not say why")
        XCTAssertTrue(NoMap.emptyWords.contains("not on a source"))
    }
}
