//
//  RuleFilesTests.swift
//  MADxSyncTests
//
//  THE APP'S RULE FILES ARE THE HUB'S RULE FILES.
//
//  The app runs its own copies of the Hub's truckBand.js and unitLines.js
//  (MADxSync/Rules). If a copy is ever changed here, or the Hub's file moves on
//  and the copy is not replaced, the app and the Hub can disagree about what a
//  spray touched, and nobody would see it happen. These tests are how it is seen.
//
//  The Hub's own check (tests/static/check_repo.mjs in the Hub's repo) holds the
//  Hub's two files to the same two fingerprints.
//
//  Added Dec 22 2026.
//

import XCTest
@testable import MADxSync

@MainActor
final class RuleFilesTests: XCTestCase {

    func testEveryFileTheRuleBookRunsIsInsideTheApp() {
        for name in RuleBook.fileNames {
            XCTAssertNotNil(RuleBook.fingerprint(ofFile: name), "\(name).txt is not inside the app. It belongs in MADxSync/Rules.")
        }
    }

    func testTheHubsTwoFilesAreExactlyTheOnesTheHubHolds() {
        XCTAssertEqual(RuleBook.hubFingerprints.keys.sorted(), ["truckBand.js", "unitLines.js"])
        for (name, known) in RuleBook.hubFingerprints {
            XCTAssertEqual(RuleBook.fingerprint(ofFile: name), known,
                           "\(name).txt is not the file the Hub holds. Copy the Hub's js/\(name) into MADxSync/Rules again, or, if the Hub's file changed on purpose, change the fingerprint in RuleBook.swift to the one the Hub's check prints.")
        }
    }

    func testTheHubsFilesHaveUnixLineEnds() throws {
        // A file saved on a PC with Windows line ends is a different file to a fingerprint, though it runs the same.
        for name in RuleBook.hubFingerprints.keys {
            let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "txt"))
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.contains("\r"), "\(name).txt has Windows line ends.")
        }
    }
}
