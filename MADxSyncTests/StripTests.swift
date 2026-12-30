//
//  StripTests.swift
//  MADxSyncTests
//
//  THE STRIP UNDER THE MAP: what it tells a tech to do, and in what order.
//
//  One bright button at a time: the next thing to do. Saving a truck's day page sends, so Send is for what Save could not.
//  One line says where things stand. Nothing about logs, rows or receipts.
//
//  (Written after the strip before this one was tried on a real iPad: it showed a
//  count to tap and a "Take the log" button side by side, the big button was the
//  wrong one to tap first, and after "Sent" the count was still there. Each of
//  those is a test below.)
//
//  Added Dec 24 2026 with App 10.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class StripTests: XCTestCase {

    /// A unit in reach that has sprayed since its log was last read.
    private func working() -> StripFacts {
        var f = StripFacts()
        f.unitName = "HEN made up"; f.inReach = true; f.anySprays = true; f.hasNew = true
        return f
    }

    // MARK: - The order

    func testWithSpraysToAnswerTheAnswerButtonIsTheBrightOne() {
        var f = working()
        f.toAnswer = 3; f.names = "Field 11"
        let plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.answer, "Check 3 sprays")
        XCTAssertEqual(plan.send, "Send to the Hub", "a truck's sprays are on the screen already: the button sends them")
        XCTAssertFalse(plan.sendBright, "it must not be the thing that catches the eye first")
        XCTAssertEqual(plan.sendHint, "Save does this for you.", "under the button: why he can leave it alone")
        XCTAssertTrue(plan.sendWorks, "but it works: a tech who is unsure of one spray must not be kept from sending the rest")
        XCTAssertEqual(plan.status, "")
        f.toAnswer = 1
        XCTAssertEqual(UnitStrip.plan(f).answer, "Check 1 spray")
    }

    func testWhenEverythingIsAnsweredSendIsTheBrightOne() {
        var f = working()
        f.answered = 3; f.needLog = 3
        let plan = UnitStrip.plan(f)
        XCTAssertNil(plan.answer)
        XCTAssertEqual(plan.answeredLine, "3 sprays answered")
        XCTAssertTrue(plan.sendBright)
        f.answered = 1; f.needLog = 1
        XCTAssertEqual(UnitStrip.plan(f).answeredLine, "1 spray answered")
    }

    func testAfterSendingWithNothingLeftItSaysAllDone() {
        // The log was read after his newest spray, the Hub has his answers, nothing is waiting.
        var f = working()
        f.hasNew = false
        let plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "All done. Everything is at the Hub.")
        XCTAssertEqual(plan.kind, .good)
        XCTAssertNil(plan.answer)
        XCTAssertNil(plan.answeredLine)
        XCTAssertFalse(plan.sendBright, "there is nothing new: the button does not ask to be tapped again")
    }

    func testItNeverSaysAllDoneWhileSomethingIsLeft() {
        var f = working()
        f.hasNew = false; f.toAnswer = 1
        XCTAssertNotEqual(UnitStrip.plan(f).status, UnitStrip.doneWords, "a spray to answer")
        f.toAnswer = 0; f.answered = 2; f.needLog = 2
        XCTAssertNotEqual(UnitStrip.plan(f).status, UnitStrip.doneWords, "answers not at the Hub")
        f.answered = 0; f.needLog = 0; f.hasNew = true
        XCTAssertNotEqual(UnitStrip.plan(f).status, UnitStrip.doneWords, "sprays the Hub has not been sent")
        f.hasNew = false; f.waitingLogs = 1
        XCTAssertNotEqual(UnitStrip.plan(f).status, UnitStrip.doneWords, "a log not yet at the Hub")
        f.waitingLogs = 0; f.anySprays = false
        XCTAssertEqual(UnitStrip.plan(f).status, "", "and with nothing sprayed at all there is nothing to be done with")
    }

    // MARK: - The one line

    func testTheLineUnderATrucksSendButtonSaysWhatItIsForRightNow() {
        // Sprays answered and the truck has sprayed since its log was read: lit, and it says so.
        var f = working()
        f.answered = 3; f.needLog = 3
        var plan = UnitStrip.plan(f)
        XCTAssertTrue(plan.sendBright)
        XCTAssertEqual(plan.sendHint, "Not at the Hub yet. Tap to send.")
        // Nothing sprayed since, nothing waiting: he is told there is nothing to do.
        f = working(); f.hasNew = false
        plan = UnitStrip.plan(f)
        XCTAssertFalse(plan.sendBright)
        XCTAssertEqual(plan.sendHint, "Nothing new to send.")
        // The valve is open: the button itself says what to do, and nothing is added under it.
        f.valveOpen = true
        XCTAssertNil(UnitStrip.plan(f).sendHint)
        // A DOT's button has its own words; and with no unit in reach there is no button.
        f = working(); f.dot = true
        XCTAssertNil(UnitStrip.plan(f).sendHint)
        f = working(); f.inReach = false
        XCTAssertNil(UnitStrip.plan(f).sendHint)
    }

    func testWhileItIsGoingItSaysSoAndNothingElse() {
        var f = working()
        f.taking = true
        var plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Reading HEN made up\u{2026} Stay near it.")
        XCTAssertEqual(plan.kind, .busy)
        XCTAssertFalse(plan.sendWorks, "not tapped twice")
        f.taking = false; f.hasNew = false; f.waitingLogs = 1; f.sending = true
        plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Sending to the Hub\u{2026}")
        XCTAssertEqual(plan.kind, .busy)
        // Answers for sprays the Hub already holds go by themselves: the same words.
        f.waitingLogs = 0; f.sending = false; f.answered = 2; f.toGo = 2
        XCTAssertEqual(UnitStrip.plan(f).status, "Sending to the Hub\u{2026}")
    }

    func testAnswersThatAreNotGoingNowNeverJustSpin() {
        var f = working()
        f.hasNew = false; f.waitingLogs = 0; f.sending = false; f.answered = 2; f.toGo = 2
        // Going within seconds: the wheel, as before.
        f.sendWait = .soon
        XCTAssertEqual(UnitStrip.plan(f).kind, .busy)
        // The app's own brake (many saves in an hour): no wheel, and the time it goes by itself.
        f.sendWait = .until(Date(timeIntervalSince1970: 1_798_060_000), hubAsked: false); f.sendAt = "1:36 PM"
        var plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Saved, not sent yet. It sends by itself at 1:36 PM.")
        XCTAssertEqual(plan.kind, .warn, "no wheel turning: nothing is being sent now")
        // The Hub's brake: said so.
        f.sendWait = .until(Date(timeIntervalSince1970: 1_798_060_000), hubAsked: true); f.sendAt = "2:25 PM"
        XCTAssertEqual(UnitStrip.plan(f).status, "Saved, not sent yet. The Hub asked the app to wait. It sends by itself at 2:25 PM.")
        // The Hub will not take them until the unit's log is sent again: what to do, by the unit's name.
        f.sendWait = .needUnit; f.sendAt = ""
        plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Saved, not sent yet. Join HEN made up's Wi-Fi, then tap Send to the Hub.")
        XCTAssertEqual(plan.kind, .warn)
        // Nothing waiting to go: none of this is said.
        f.toGo = 0; f.answered = 0
        XCTAssertFalse(UnitStrip.plan(f).status.hasPrefix(UnitStrip.notSentWords))
    }

    func testWithNoSignalItSaysItIsSavedAndWillSendByItself() {
        var f = working()
        f.hasNew = false; f.waitingLogs = 1
        var plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Saved on \(Phone.here). It sends by itself when there is signal.")
        XCTAssertEqual(plan.kind, .warn)
        f.waitingWhy = "Too many uploads. Try again in an hour."
        plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Saved on \(Phone.here). Too many uploads. Try again in an hour.")
    }

    func testWhatTheHubMadeOfHisAnswersIsSaid() {
        var f = working()
        f.hasNew = false; f.hubSaid = "The Hub took your answers for 3 sprays."
        let plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "The Hub took your answers for 3 sprays.")
        XCTAssertEqual(plan.kind, .good)
    }

    func testSomethingThatNeedsAPersonIsAlwaysSaid() {
        var f = working()
        f.hasNew = false; f.hubSaid = "The Hub took your answers for 3 sprays."
        f.trouble = "New unit. Saved, waiting to be added."
        var plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "New unit. Saved, waiting to be added.", "held for the office: said before any good news")
        XCTAssertEqual(plan.kind, .warn)
        f.trouble = "The unit stopped answering. Nothing was pulled. Stay near it and tap Pull your work again."; f.troubleIsBad = true
        plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.kind, .bad)
        XCTAssertNotEqual(plan.status, UnitStrip.doneWords)
    }

    // MARK: - Sending needs the unit

    func testTheValveIsNamedOnTheButtonBeforeHeTaps() {
        var f = working()
        f.valveOpen = true
        let plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.send, "Close the valve first")
        XCTAssertFalse(plan.sendWorks)
        XCTAssertFalse(plan.sendBright)
    }

    func testAwayFromTheUnitThereIsNoSendButtonAndHeIsToldWhereToGo() {
        var f = working()
        f.inReach = false; f.answered = 2; f.needLog = 2
        let plan = UnitStrip.plan(f)
        XCTAssertNil(plan.send)
        XCTAssertEqual(plan.status, "Saved on \(Phone.here). Join HEN made up's Wi-Fi, then tap Send to the Hub.")
        XCTAssertEqual(plan.kind, .warn)
        // He can still answer away from the unit.
        f.toAnswer = 1
        XCTAssertEqual(UnitStrip.plan(f).answer, "Check 1 spray")
    }

    func testAUnitThatHasNotSprayedSinceItsLogWasReadHasNothingNew() {
        XCTAssertFalse(UnitStrip.hasNew(newestSprayMs: nil, lastTaken: nil), "no spray seen")
        XCTAssertTrue(UnitStrip.hasNew(newestSprayMs: 1_798_049_100_000, lastTaken: nil), "the unit has not said when its log was read")
        XCTAssertTrue(UnitStrip.hasNew(newestSprayMs: 1_798_049_100_000, lastTaken: 0), "never read")
        XCTAssertTrue(UnitStrip.hasNew(newestSprayMs: 1_798_049_100_000, lastTaken: 1), "read at a time the unit did not know")
        XCTAssertTrue(UnitStrip.hasNew(newestSprayMs: 1_798_049_100_000, lastTaken: 1_798_049_000), "read before that spray")
        XCTAssertFalse(UnitStrip.hasNew(newestSprayMs: 1_798_049_100_000, lastTaken: 1_798_049_200), "read after it")
    }

    // MARK: - What it does not say

    func testAPlainGoodReceiptIsNotPutInFrontOfHim() {
        // (The Hub's green receipt reads "Done. HEN made up: 17 new rows, 971 already in." That is the office's.)
        let all: [StripFacts] = {
            var a = working(); a.toAnswer = 3
            var b = working(); b.answered = 3; b.needLog = 3
            var c = working(); c.hasNew = false
            var d = working(); d.hasNew = false; d.waitingLogs = 1; d.sending = true
            return [a, b, c, d]
        }()
        for f in all {
            let plan = UnitStrip.plan(f)
            let shown = [plan.status, plan.answer ?? "", plan.answeredLine ?? "", plan.send ?? "", plan.note ?? ""].joined(separator: " ").lowercased()
            XCTAssertFalse(shown.contains("row"), shown)
            XCTAssertFalse(shown.contains("log"), shown)
            XCTAssertFalse(shown.contains("sent"), shown)
        }
    }

    func testSpraysThatTouchedNothingAreNamedSoALaterQuestionIsNoSurprise() {
        var f = working()
        f.noSource = 2
        XCTAssertEqual(UnitStrip.plan(f).note, "2 sprays touched no source. You may be asked what it was at after you send.")
        f.noSource = 1
        XCTAssertEqual(UnitStrip.plan(f).note, "1 spray touched no source. You may be asked what it was at after you send.")
        f.noSource = 0
        XCTAssertNil(UnitStrip.plan(f).note)
    }

    func testOnceTheAppAsksBeforeTheSendNoLaterQuestionIsPromised() {
        // (Hub 429.) The sprays with something close by are among what is to answer. The rest have nothing close
        // by: nobody will ask about them, so the strip says nothing about them.
        var f = working()
        f.noSource = 2
        f.asksNow = true
        XCTAssertNil(UnitStrip.plan(f).note)
        f.asksNow = false
        XCTAssertNotNil(UnitStrip.plan(f).note, "with a Hub that does not say how close is close by, he is still told")
    }
}
