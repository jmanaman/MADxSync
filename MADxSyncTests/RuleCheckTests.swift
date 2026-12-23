//
//  RuleCheckTests.swift
//  MADxSyncTests
//
//  THE RULE CHECK, RUN AS A TEST.
//
//  The same made-up cases as the rule check screen (MADxSync/Rules/RuleProof.swift),
//  and a few more that the screen has no room for. They show that the Hub's rule
//  file, run inside the app, answers the way it answers on the Hub.
//
//  Added Dec 22 2026.
//

import XCTest
@testable import MADxSync

@MainActor
final class RuleCheckTests: XCTestCase {

    func testTheEngineStartsAndReadsTheThreeFiles() throws {
        let book = try RuleBook()
        XCTAssertEqual(book.filesRead.count, 3)
    }

    func testASprayToTheLeftTouchesWhatIsNorthOfItAndInReach() throws {
        let answer = try RuleProof.small(with: try RuleBook())
        XCTAssertEqual(answer.sprays, 1)
        XCTAssertEqual(answer.touched, ["North ditch", "North field", "Pump site"])
        XCTAssertEqual(answer.gallons, 0.75, accuracy: 0.000001)
        XCTAssertEqual(answer.side, "L")
        XCTAssertTrue(RuleProof.isRight(answer))
    }

    func testTheSameSprayToTheRightTouchesOnlyTheSouthField() throws {
        // The south ditch (60 ft) and the south site (40 ft) are further out than the 25 ft reach.
        let answer = try RuleProof.small(with: try RuleBook(), side: "R")
        XCTAssertEqual(answer.touched, ["South field"])
        XCTAssertEqual(answer.side, "R")
        XCTAssertFalse(RuleProof.isRight(answer), "The check for the small case must not pass a spray to the wrong side.")
    }

    func testTheSameSprayToBothSidesTouchesBoth() throws {
        let answer = try RuleProof.small(with: try RuleBook(), side: "B")
        XCTAssertEqual(answer.touched, ["North ditch", "North field", "Pump site", "South field"])
    }

    func testWithNoSourcesThereIsASprayAndNothingToAsk() throws {
        // A district that keeps no sources on the Hub: the spray is still a spray, with its gallons.
        let answer = try RuleProof.small(with: try RuleBook(), withSources: false)
        XCTAssertEqual(answer.sprays, 1)
        XCTAssertEqual(answer.touched, [String]())
        XCTAssertEqual(answer.gallons, 0.75, accuracy: 0.000001)
    }

    func testEightySpraysAgainstFiveThousandSourcesGiveTheBuildMachinesNumbers() throws {
        let book = try RuleBook()
        try RuleProof.prepareBig(with: book)
        let answer = try RuleProof.big(with: book)
        XCTAssertEqual(answer.rows, 560)
        XCTAssertEqual(answer.sources, 5100)
        XCTAssertEqual(answer.sprays, 80)
        XCTAssertEqual(answer.asked, 80)
        XCTAssertEqual(answer.parts, 136)
        XCTAssertEqual(answer.sqFt, 252205, accuracy: 2)
        XCTAssertEqual(answer.feet, 8417, accuracy: 2)
        XCTAssertTrue(RuleProof.isRight(answer))
    }

    func testTheBigCaseGivesTheSameNumbersEveryTime() throws {
        let book = try RuleBook()
        try RuleProof.prepareBig(with: book)
        let first = try RuleProof.big(with: book)
        let second = try RuleProof.big(with: book)
        XCTAssertEqual(first.parts, second.parts)
        XCTAssertEqual(first.sqFt, second.sqFt)
        XCTAssertEqual(first.feet, second.feet)
    }

    func testAMistakeInsideTheEngineIsSaidInWordsAndDoesNotStopTheNextQuestion() throws {
        let book = try RuleBook()
        XCTAssertThrowsError(try book.ask("thereIsNoSuchThing.atAll()", doing: "asking for something that is not there")) { error in
            let words = (error as? RuleBook.Failure)?.words ?? ""
            XCTAssertTrue(words.contains("asking for something that is not there"), words)
        }
        // The engine is still good for the next question.
        XCTAssertTrue(RuleProof.isRight(try RuleProof.small(with: book)))
    }

    func testRowsThatAreNotRowsAreSaidInWords() throws {
        let book = try RuleBook()
        XCTAssertThrowsError(try book.touched(rowsText: "this is not a list", mapText: "{}", reachFeet: 35)) { error in
            XCTAssertNotNil(error as? RuleBook.Failure)
        }
    }
}
