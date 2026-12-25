//
//  AnswersTests.swift
//  MADxSyncTests
//
//  WHAT THE TECH SAID ABOUT HIS SPRAYS (App 6): what counts as answered, what
//  goes back into the count, and the words on the answer screens.
//
//  Nothing here draws a screen or talks to anything. Names and times are made up.
//
//  Added Dec 23 2026 with App 6.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class AnswersTests: XCTestCase {

    private func source(_ id: String, _ name: String, type: String = "polygon", barely: Bool = false, letter: String = "") -> TallySource {
        TallySource(id: id, type: type, name: name, barely: barely, letter: letter, color: "#1565c0")
    }
    private func spray(_ minute: Int, _ gallons: Double, _ sources: [TallySource]) -> TallySpray {
        TallySpray(start: String(format: "2026-12-23T18:%02d:00Z", minute), end: String(format: "2026-12-23T18:%02d:30Z", minute), gallons: gallons, sources: sources)
    }
    private func swath(_ spray: TallySpray, _ kind: String) -> MapSwath { MapSwath(start: spray.start, kind: kind, pieces: []) }

    private var f11: TallySource { source("F11", "Field 11") }
    private var f12: TallySource { source("F12", "Field 12") }
    private var ditch: TallySource { source("D1", "North ditch", type: "polyline") }
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// A morning: three sprays on Field 11, one on Field 12, one on the ditch, and two across two sources.
    private func morning() -> SprayTally {
        let clean = [spray(1, 1.5, [f11]), spray(2, 2.0, [f11]), spray(3, 0.7, [f12]), spray(4, 0.7, [f11]), spray(5, 0.3, [ditch])]
        let mixed = [spray(10, 1.1, [source("F12", "Field 12", letter: "A"), source("D1", "North ditch", type: "polyline", letter: "B")]),
                     spray(11, 0.4, [source("F11", "Field 11", letter: "A"), source("F12", "Field 12", barely: true, letter: "B")])]
        return SprayTally(rows: 60, clean: clean, mixed: mixed, noSource: 1, dry: 0, swaths: (clean.map { swath($0, "clean") }) + (mixed.map { swath($0, "mixed") }))
    }

    // MARK: - The one-source sprays, by source

    func testTheOneSourceSpraysAreAskedAboutBySource() throws {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC")), evening = Date(timeIntervalSince1970: try XCTUnwrap(Answers.ms("2026-12-23T20:00:00Z")) / 1000)
        let groups = Answers.groups(morning().clean, now: evening, zone: utc)
        XCTAssertEqual(groups.map { $0.source.name }, ["Field 11", "Field 12", "North ditch"], "in the order each was first sprayed")
        XCTAssertEqual(groups.map { $0.sprays.count }, [3, 1, 1])
        XCTAssertEqual(groups[0].gallons, 4.2, accuracy: 0.0001)
        XCTAssertEqual(groups.map { Answers.groupWords($0) }, ["Today \u{00B7} 3 sprays \u{00B7} 4.2 gal", "Today \u{00B7} 1 spray \u{00B7} 0.7 gal", "Today \u{00B7} 1 spray \u{00B7} 0.3 gal"])
        XCTAssertEqual(Answers.groups([]), [])
    }

    func testOneTapNeverAnswersForAnotherDayTogetherWithToday() throws {
        // (Found on the first run against a Hub: 33 sprays from earlier days were answered with one tap on a
        // button that said "1".) The same source on three days is three lines, each with its day.
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC")), evening = Date(timeIntervalSince1970: try XCTUnwrap(Answers.ms("2026-12-23T20:00:00Z")) / 1000)
        func on(_ day: String) -> TallySpray { TallySpray(start: "2026-12-\(day)T18:00:00+00:00", end: "", gallons: 1, sources: [f11]) }
        let groups = Answers.groups([on("14"), on("14"), on("22"), on("23"), TallySpray(start: "2026-12-23T19:00:00Z", end: "", gallons: 1, sources: [f11])], now: evening, zone: utc)
        XCTAssertEqual(groups.map { $0.day }, ["Dec 14", "Yesterday", "Today"])
        XCTAssertEqual(groups.map { $0.sprays.count }, [2, 1, 2])
        XCTAssertEqual(Set(groups.map { $0.id }).count, 3, "each can be unticked by itself")
        // Unticking the old day answers No for its sprays only.
        let said = Answers.said(groups: groups, no: [groups[0].id], now: now)
        XCTAssertEqual(said.map { $0.said[0].treated }, [false, false, true, true, true])
        // The day is the tech's own day, not the Hub's: 18:00 UTC on the 23rd is still the 23rd in California.
        XCTAssertEqual(Answers.dayWords("2026-12-23T18:00:00Z", now: evening, zone: try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))), "Today")
        XCTAssertEqual(Answers.dayWords("2026-12-23T06:00:00Z", now: evening, zone: try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))), "Yesterday")
        XCTAssertEqual(Answers.dayWords("not a time", now: evening), "")
    }

    func testSavingTheListAnswersEverySprayOnIt() {
        let groups = Answers.groups(morning().clean)
        let all = Answers.said(groups: groups, no: [], now: now)
        XCTAssertEqual(all.count, 5, "every spray gets its answer")
        XCTAssertTrue(all.allSatisfy { $0.said.count == 1 && $0.said[0].treated })
        XCTAssertEqual(all.first, SprayAnswer(start: "2026-12-23T18:01:00Z", end: "2026-12-23T18:01:30Z", gallons: 1.5,
                                              said: [SaidSource(id: "F11", type: "polygon", name: "Field 11", treated: true)], at: 1_800_000_000))
    }

    func testAnUntickedSourceIsANoForEachOfItsSpraysNotAHole() {
        let groups = Answers.groups(morning().clean)
        let some = Answers.said(groups: groups, no: [groups[0].id], now: now)
        XCTAssertEqual(some.count, 5, "a No is an answer too: those sprays are not asked about again")
        XCTAssertEqual(some.filter { !$0.said[0].treated }.map { $0.start }, ["2026-12-23T18:01:00Z", "2026-12-23T18:02:00Z", "2026-12-23T18:04:00Z"], "the three sprays on Field 11")
        XCTAssertEqual(some.filter { $0.said[0].treated }.map { $0.said[0].name }, ["Field 12", "North ditch"])
    }

    // MARK: - A spray across several sources

    func testEverySourceNeedsItsYesOrNo() {
        let two = morning().mixed[0]
        XCTAssertEqual(Answers.startingSaid(two), [:], "nothing is answered for him")
        XCTAssertEqual(Answers.missing(two, [:]).map { $0.letter }, ["A", "B"])
        XCTAssertNil(Answers.said(spray: two, said: [:], now: now))
        XCTAssertNil(Answers.said(spray: two, said: ["F12": true], now: now), "one of two is not an answer")
        XCTAssertEqual(Answers.missing(two, ["F12": true]).map { $0.letter }, ["B"])
        let answer = Answers.said(spray: two, said: ["F12": true, "D1": false], now: now)
        XCTAssertEqual(answer?.said, [SaidSource(id: "F12", type: "polygon", name: "Field 12", treated: true), SaidSource(id: "D1", type: "polyline", name: "North ditch", treated: false)])
        XCTAssertEqual(answer?.start, "2026-12-23T18:10:00Z")
        XCTAssertEqual(answer?.gallons, 1.1)
    }

    func testASourceBarelyTouchedStartsAtNoAsOnTheHub() {
        let clipped = morning().mixed[1]
        XCTAssertEqual(Answers.startingSaid(clipped), ["F12": false])
        XCTAssertEqual(Answers.missing(clipped, Answers.startingSaid(clipped)).map { $0.letter }, ["A"], "only the other one is left to answer")
        // He can still change the barely-touched one to Yes.
        XCTAssertEqual(Answers.said(spray: clipped, said: ["F11": true, "F12": true], now: now)?.said.map { $0.treated }, [true, true])
    }

    // MARK: - The count against what he has said

    func testAnAnsweredSprayLeavesTheCount() {
        let tally = morning()
        let groups = Answers.groups(tally.clean)
        let said = Answers.said(groups: [groups[0]], no: [], now: now)          // the three sprays on Field 11
        let sorted = Answers.sort(tally, said)
        XCTAssertEqual(sorted.open.clean.map { $0.start }, ["2026-12-23T18:03:00Z", "2026-12-23T18:05:00Z"])
        XCTAssertEqual(sorted.open.mixed.count, 2, "the others are untouched")
        XCTAssertEqual(sorted.open.noSource, 1)
        XCTAssertEqual(sorted.stand, said)
        XCTAssertEqual(sorted.stale, [])
        XCTAssertEqual(sorted.open.swaths.count, 7, "an answered spray is still drawn")
    }

    func testWithEverythingAnsweredTheCountIsEmptyButForWhatTheAppDoesNotAsk() throws {
        let tally = morning()
        var said = Answers.said(groups: Answers.groups(tally.clean), no: [], now: now)
        said.append(try XCTUnwrap(Answers.said(spray: tally.mixed[0], said: ["F12": true, "D1": true], now: now)))
        said.append(try XCTUnwrap(Answers.said(spray: tally.mixed[1], said: ["F11": true, "F12": false], now: now)))
        let sorted = Answers.sort(tally, said)
        XCTAssertTrue(sorted.open.clean.isEmpty)
        XCTAssertTrue(sorted.open.mixed.isEmpty)
        XCTAssertEqual(sorted.open.noSource, 1, "the spray that touched no source is not the app's to answer")
        XCTAssertEqual(sorted.stand.count, 7)
    }

    func testAnAnswerIsDroppedWhenItsSprayNowTouchesSomethingElse() {
        // He said Yes to Field 11 for the first spray. Then the office redrew the sources, and that spray
        // now touches Field 11 AND the ditch. What he said was about a different question.
        var tally = morning()
        let said = Answers.said(groups: [Answers.groups(tally.clean)[0]], no: [], now: now)
        let first = tally.clean.removeFirst()
        tally.mixed.insert(TallySpray(start: first.start, end: first.end, gallons: first.gallons, sources: [f11, ditch]), at: 0)
        let sorted = Answers.sort(tally, said)
        XCTAssertEqual(sorted.stale, ["2026-12-23T18:01:00Z"])
        XCTAssertEqual(sorted.stand.map { $0.start }, ["2026-12-23T18:02:00Z", "2026-12-23T18:04:00Z"], "the other two still stand")
        XCTAssertEqual(sorted.open.mixed.first?.start, "2026-12-23T18:01:00Z", "it is back in the count, to be asked as it now stands")
    }

    func testAnAnswerIsDroppedWhenItsSprayNowTouchesADifferentSource() {
        var tally = morning()
        let said = Answers.said(groups: [Answers.groups(tally.clean)[1]], no: [], now: now)        // the spray on Field 12
        tally.clean[2] = spray(3, 0.7, [ditch])                                                    // now it lies on the ditch
        let sorted = Answers.sort(tally, said)
        XCTAssertEqual(sorted.stale, ["2026-12-23T18:03:00Z"])
        XCTAssertTrue(sorted.stand.isEmpty)
        XCTAssertEqual(sorted.open.clean.count, 5)
    }

    func testAnAnswerIsDroppedWhenItsSprayNowTouchesNothing() {
        var tally = morning()
        let said = Answers.said(groups: [Answers.groups(tally.clean)[2]], no: [], now: now)        // the spray on the ditch
        tally.clean.removeLast()                                                                   // the ditch was removed: the spray is still drawn, and touches nothing
        tally.noSource += 1
        let sorted = Answers.sort(tally, said)
        XCTAssertEqual(sorted.stale, ["2026-12-23T18:05:00Z"])
        XCTAssertTrue(sorted.stand.isEmpty)
    }

    func testAnAnswerForASprayTheiPadNoLongerHoldsTheRowsOfStillStands() {
        // The unit's older days are dropped from the iPad after a few days. An answer given for one of them
        // has not been sent yet: it waits.
        let said = Answers.said(groups: Answers.groups(morning().clean), no: [], now: now)
        let sorted = Answers.sort(SprayTally(), said)
        XCTAssertEqual(sorted.stand, said)
        XCTAssertEqual(sorted.stale, [])
    }

    func testTheSameSourceWrittenInAnotherLetterCaseIsTheSameSource() {
        let tally = SprayTally(rows: 5, clean: [spray(1, 1, [source("ABC-1", "Field")])], mixed: [], noSource: 0, dry: 0, swaths: [])
        let said = [SprayAnswer(start: "2026-12-23T18:01:00Z", end: "", gallons: 1, said: [SaidSource(id: "abc-1", type: "polygon", name: "Field", treated: true)], at: 0)]
        XCTAssertEqual(Answers.sort(tally, said).stale, [])
        XCTAssertTrue(Answers.sort(tally, said).open.clean.isEmpty)
    }

    func testASprayAnsweredTwiceIsCountedOnce() {
        let tally = morning()
        let said = Answers.said(groups: [Answers.groups(tally.clean)[1]], no: [], now: now)
        XCTAssertEqual(Answers.sort(tally, said + said).stand.count, 1)
    }

    // MARK: - Kept on the iPad

    // MARK: - "What was it at?" before the log is sent (App 11, Hub 429)

    func testASprayThatTouchedNothingIsAnsweredOnTheiPadBeforeTheLogIsSent() {
        let field = source("F11", "Field 11", letter: "A"), line = source("D1", "North ditch", type: "polyline", letter: "B")
        var lost = spray(20, 0.5, [])
        lost.near = [field, line]
        var tally = SprayTally(rows: 10, clean: [], mixed: [], none: [lost], noSource: 1, asks: true, dry: 0, swaths: [swath(lost, "at")])
        // Not answered yet: it is among what is to answer. The one with nothing close by is only counted.
        var sorted = Answers.sort(tally, [])
        XCTAssertEqual(sorted.open.none.map { $0.start }, [lost.start])
        XCTAssertEqual(sorted.open.noSource, 1)
        XCTAssertTrue(sorted.open.asks)
        // He puts it on the field: the answer stands, and the spray has left the count.
        let put = Answers.said(at: lost, put: ["F11"], now: now)
        sorted = Answers.sort(tally, [put])
        XCTAssertTrue(sorted.open.none.isEmpty)
        XCTAssertEqual(sorted.stand, [put])
        XCTAssertTrue(sorted.held.isEmpty)
        XCTAssertTrue(sorted.stale.isEmpty)
        // "Not at a source" is an answer too.
        let nowhere = Answers.said(at: lost, put: [], now: now)
        sorted = Answers.sort(tally, [nowhere])
        XCTAssertTrue(sorted.open.none.isEmpty)
        XCTAssertEqual(sorted.stand, [nowhere])
        // The office moves the field away: what he said was about a different question. It is dropped and asked again.
        var moved = lost
        moved.near = [line]
        tally.none = [moved]
        sorted = Answers.sort(tally, [put])
        XCTAssertEqual(sorted.stale, [lost.start])
        XCTAssertEqual(sorted.open.none, [moved])
        XCTAssertTrue(sorted.stand.isEmpty)
    }

    func testANoToEverythingIsFollowedByWhatWasItAtBeforeTheLogIsSent() {
        var one = spray(1, 1.5, [f11])
        one.near = [source("D1", "North ditch", type: "polyline", letter: "A")]
        let tally = SprayTally(rows: 5, clean: [one], mixed: [], noSource: 0, asks: true, dry: 0, swaths: [swath(one, "clean")])
        let groups = Answers.groups(tally.clean, now: now)
        let no = Answers.said(groups: groups, no: Set(groups.map { $0.id }), now: now)
        var sorted = Answers.sort(tally, no)
        XCTAssertEqual(sorted.held.count, 1, "his No stands, and waits on what it was at")
        XCTAssertEqual(sorted.open.none.map { $0.start }, [one.start])
        XCTAssertTrue(sorted.open.clean.isEmpty)
        // He says the ditch: nothing is left to ask.
        sorted = Answers.sort(tally, [Answers.said(at: one, put: ["D1"], now: now)])
        XCTAssertTrue(sorted.held.isEmpty)
        XCTAssertTrue(sorted.open.none.isEmpty)
        XCTAssertEqual(sorted.stand.first?.picks?.map { $0.id }, ["D1"])
        XCTAssertEqual(sorted.stand.first?.said.map { $0.treated }, [false])
        // With nothing close by, a No is just a No.
        var alone = one
        alone.near = []
        let lone = SprayTally(rows: 5, clean: [alone], mixed: [], noSource: 0, asks: true, dry: 0, swaths: [swath(alone, "clean")])
        sorted = Answers.sort(lone, no)
        XCTAssertTrue(sorted.held.isEmpty)
        XCTAssertTrue(sorted.open.none.isEmpty)
        XCTAssertEqual(sorted.stand.count, 1)
    }

    func testOnceTheHubHoldsASprayTheHubsListOfWhatIsCloseByIsTheOneAsked() throws {
        // Two sprays that touched nothing. The Hub holds the first (its view reaches 18:30) and sees a different
        // source close by than the iPad did. The second is still the iPad's own.
        var early = spray(20, 0.5, []), late = spray(50, 0.4, [])
        early.near = [source("F11", "Field 11", letter: "A")]
        late.near = [source("F12", "Field 12", letter: "A")]
        let tally = SprayTally(rows: 10, clean: [], mixed: [], none: [early, late], noSource: 0, asks: true, dry: 0, swaths: [swath(early, "at"), swath(late, "at")])
        var hubs = early
        hubs.near = [source("D1", "North ditch", type: "polyline", letter: "A")]
        let hub = HubView(upload: "u1", toMs: try XCTUnwrap(Answers.ms("2026-12-23T18:30:00Z")), clean: [], mixed: [], none: [hubs], more: false, at: 0)
        var sorted = Answers.sort(tally, [], hub: hub)
        XCTAssertEqual(sorted.open.none, [hubs, late], "each spray once: the Hub's view of the one it holds, the iPad's of the other")
        XCTAssertEqual(sorted.open.noSource, 0, "a spray that is asked about is not also counted as one that is not")
        // What he picked from the iPad's list is not close by in the Hub's view: dropped, and asked again from the Hub's.
        sorted = Answers.sort(tally, [Answers.said(at: early, put: ["F11"], now: now), Answers.said(at: late, put: ["F12"], now: now)], hub: hub)
        XCTAssertEqual(sorted.stale, [early.start])
        XCTAssertEqual(sorted.open.none, [hubs])
        XCTAssertEqual(sorted.stand.map { $0.start }, [late.start])
    }

    func testAnswersAreKeptByUnitAndComeBackAsTheyWere() throws {
        let book = AnswerBook(shelf: "test-" + UUID().uuidString)
        defer { book.empty() }
        XCTAssertEqual(book.load("A0B1C2D3E4F5"), [])
        let tally = morning()
        var said = Answers.said(groups: Answers.groups(tally.clean), no: [], now: now)
        said.append(try XCTUnwrap(Answers.said(spray: tally.mixed[0], said: ["F12": true, "D1": false], now: now)))
        XCTAssertTrue(book.save("A0B1C2D3E4F5", said))
        XCTAssertEqual(book.load("A0B1C2D3E4F5"), said)
        XCTAssertEqual(book.load("FFFFFFFFFFFF"), [], "another unit's answers are its own")
        XCTAssertTrue(book.save("A0B1C2D3E4F5", []))
        XCTAssertEqual(book.load("A0B1C2D3E4F5"), [], "taken back: gone")
    }

    // MARK: - The words

    func testTheWordsOnTheAnswerScreensAreTheHubsReviews() throws {
        // The save button counts SPRAYS: one tap can answer for many.
        XCTAssertEqual(Answers.saveWords(sprays: 33, of: 33), "Yes, I treated all 33 sprays")
        XCTAssertEqual(Answers.saveWords(sprays: 4, of: 37), "Yes, I treated 4 sprays")
        XCTAssertEqual(Answers.saveWords(sprays: 1, of: 37), "Yes, I treated 1 spray")
        XCTAssertEqual(Answers.saveWords(sprays: 1, of: 1), "Yes, I treated it")
        XCTAssertEqual(Answers.saveWords(sprays: 0, of: 3), "None of these")
        let a = source("1", "A", letter: "A"), b = source("2", "B", letter: "B"), c = source("3", "C", letter: "C")
        XCTAssertEqual(Answers.nextWords(missing: []), "Next")
        XCTAssertEqual(Answers.nextWords(missing: [b]), "Answer B first")
        XCTAssertEqual(Answers.nextWords(missing: [a, b]), "Answer A and B first")
        XCTAssertEqual(Answers.nextWords(missing: [a, b, c]), "Answer A, B and C first")
        XCTAssertEqual(Answers.gallonsWords(1.14), "1.1 gal")
        XCTAssertEqual(Answers.gallonsWords(12.4), "12 gal")
        XCTAssertEqual(Answers.gallonsWords(0), "", "valve 2 has no meter: no amount is shown, not a made-up one")
        XCTAssertEqual(Answers.timeWords("2026-12-23T18:42:00Z", zone: try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))), "Dec 23, 10:42 AM")
        XCTAssertEqual(Answers.timeWords("not a time"), "")
        XCTAssertEqual(Answers.answeredWords(1), "1 spray answered, not sent yet")
        XCTAssertEqual(Answers.answeredWords(5), "5 sprays answered, not sent yet")
        XCTAssertEqual(MixedAnswerSheet.leftWords(1), "1 spray to answer.")
        XCTAssertEqual(MixedAnswerSheet.leftWords(2), "2 sprays to answer.")
        XCTAssertEqual(String(MixedAnswerSheet.question.characters), "Which did you treat? Tap Yes or No for every one.")
    }
}
