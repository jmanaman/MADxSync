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

    func testTheHubsFiveFilesAreExactlyTheOnesTheHubHolds() {
        XCTAssertEqual(FieldBook.hubFingerprints.keys.sorted(), ["config.js", "fieldMap.js", "sourceNotes.js", "sourceWords.js", "utils.js"])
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

    func testTheTwoBooksCarryNoFileOfTheSameName() {
        // Both sets of files sit in one app. Two files of one name would be one file, and one book would run the other's.
        XCTAssertTrue(Set(FieldBook.fileNames).isDisjoint(with: Set(RuleBook.fileNames)))
    }
}
