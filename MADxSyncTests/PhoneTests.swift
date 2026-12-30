//
//  PhoneTests.swift
//  MADxSyncTests
//
//  THE APP ON A PHONE (App 34; Field/Phone.swift). What is decided and said there. How it looks is checked by eye.
//  Made-up names only.
//

import XCTest
import UIKit
@testable import MADxSync

final class PhoneTests: XCTestCase {
    func testAnIPhoneIsAPhoneAndSoIsAnyScreenAsNarrow() {
        XCTAssertTrue(Phone.isPhone(idiom: .phone, compact: true))
        XCTAssertTrue(Phone.isPhone(idiom: .phone, compact: false), "a big iPhone on its side is still a phone")
        XCTAssertTrue(Phone.isPhone(idiom: .pad, compact: true), "an iPad sharing its screen with another app")
        XCTAssertFalse(Phone.isPhone(idiom: .pad, compact: false), "AN iPAD AT ITS FULL WIDTH IS UNCHANGED")
    }

    func testTheFoldedDayPanelSaysWhatIsStillHisToSort() {
        XCTAssertEqual(Phone.sortWords(DotDayCounts(on: 3, pick: 2, none: 1, route: 0)), "2 to sort")
        XCTAssertEqual(Phone.sortWords(DotDayCounts(on: 3, pick: 2, none: 1, route: 0)), DotWork.DayState.pick.words(2), "the Day Page's own words for it")
        XCTAssertEqual(Phone.sortWords(DotDayCounts(on: 3, pick: 0, none: 1, route: 0)), "", "nothing to sort: nothing said")
    }

    func testTheFoldedStripNamesTheUnitAndItsFlowEstimateOnOneLine() {
        let totals = UnitTotals(gallons: 12.44, products: [UnitProduct(line: 1, name: "", ounces: 38.04)])
        XCTAssertEqual(Phone.stripLine(name: "HEN alpha", totals: totals), "HEN alpha \u{00B7} 12.44 gal \u{00B7} Chem 1 38.04 oz")
        XCTAssertTrue(Phone.stripLine(name: "HEN alpha", totals: totals).hasSuffix(UnitStrip.totalsWords(totals)), "the numbers are the strip's own: he copies them down")
        XCTAssertEqual(Phone.stripLine(name: "DOT one", totals: nil), "DOT one", "a DOT has no flow estimate")
        XCTAssertEqual(Phone.stripLine(name: nil, totals: nil), UnitStrip.noUnitWords)
        XCTAssertEqual(Phone.stripLine(name: "", totals: totals), UnitStrip.noUnitWords)
    }

    func testTheMenuNamesHisUnits() {
        XCTAssertEqual(Phone.unitsWords("HEN alpha, DOT one"), "Your units: HEN alpha, DOT one")
        XCTAssertEqual(Phone.unitsWords(""), "Your units")
    }

    func testAPhoneIsNotCalledAnIPad() {
        XCTAssertEqual(Phone.name(idiom: .phone), "this phone")
        XCTAssertEqual(Phone.name(idiom: .pad), "this iPad")
        XCTAssertEqual(Phone.hereCap, "T" + String(Phone.here.dropFirst()), "the same word at the start of a line")
        XCTAssertTrue(Phone.hereCap == "This phone" || Phone.hereCap == "This iPad")
        // Every line that names the device says the one in his hand.
        XCTAssertTrue(Phone.unitsKeptWords.contains(Phone.here))
        XCTAssertTrue(UnitStrip.savedWords.contains(Phone.here))
        XCTAssertTrue(DotWork.keptWords.contains(Phone.here))
        XCTAssertTrue(Flags.keptWords.contains(Phone.here))
        XCTAssertTrue(Taps.notKeptWords.hasPrefix(Phone.hereCap))
    }

    func testASourcesCardLeavesHalfTheScreenToTheMap() {
        XCTAssertLessThanOrEqual(Phone.cardShare, 0.5)
        XCTAssertGreaterThan(Phone.cardShare, 0.3)
    }
}
