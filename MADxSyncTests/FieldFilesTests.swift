//
//  FieldFilesTests.swift
//  MADxSyncTests
//
//  THE APP'S MAP RULES ARE THE HUB'S MAP RULES.
//
//  The app runs its own copies of five of the Hub's files (MADxSync/Field) to work
//  out a source's colour, cycle, name and shape. If a copy is changed here, or the
//  Hub's file moves on and the copy is not replaced, the app and the Hub can show
//  one source in two colours. These tests are how that is seen.
//
//  The Hub's own check (tests/static/check_repo.mjs in the Hub's repo) holds the
//  Hub's five files to the same five fingerprints.
//
//  Added Dec 23 2026 with App 3.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class FieldFilesTests: XCTestCase {

    func testEveryFileTheFieldBookRunsIsInsideTheApp() {
        for name in FieldBook.fileNames {
            XCTAssertNotNil(RuleBook.fingerprint(ofFile: name), "\(name).txt is not inside the app. It belongs in MADxSync/Field.")
        }
    }

    func testTheHubsFilesAreExactlyTheOnesTheHubHolds() {
        XCTAssertEqual(FieldBook.hubFingerprints.keys.sorted(), ["config.js", "dotReach.js", "dotReview.js", "fieldMap.js", "reportNumbers.js", "sourceHistory.js", "sourceNotes.js", "sourceWords.js", "sprayReview.js", "utils.js"])
        for (name, known) in FieldBook.hubFingerprints {
            XCTAssertEqual(RuleBook.fingerprint(ofFile: name), known,
                           "\(name).txt is not the file the Hub holds. Copy the Hub's js/\(name) into MADxSync/Field again, or, if the Hub's file changed on purpose, change the fingerprint in FieldBook.swift to the one the Hub's check prints.")
        }
    }

    func testTheHubsFilesHaveUnixLineEnds() throws {
        for name in FieldBook.hubFingerprints.keys {
            let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "txt"))
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.contains("\r"), "\(name).txt has Windows line ends. Copy it from the Hub's repo on GitHub, not from a PC folder.")
        }
    }

    func testEveryHubFileTheAppRunsIsHeldToAFingerprint() {
        // The field book runs the rule check's two Hub files as well (one copy of each in the app, not two).
        // Every file either book runs is the app's own bridge, or a Hub file held to a fingerprint by one of them.
        let own: Set<String> = ["fieldBridge.js", "reviewBridge.js", "ruleBridge.js", "dotBridge.js"]
        let held = Set(FieldBook.hubFingerprints.keys).union(RuleBook.hubFingerprints.keys)
        for name in FieldBook.fileNames + RuleBook.fileNames {
            XCTAssertTrue(own.contains(name) || held.contains(name), "\(name) is run inside the app but nothing holds it to the Hub's copy.")
        }
        XCTAssertTrue(Set(FieldBook.hubFingerprints.keys).isDisjoint(with: Set(RuleBook.hubFingerprints.keys)), "a file held twice could be held to two different fingerprints")
    }
}
