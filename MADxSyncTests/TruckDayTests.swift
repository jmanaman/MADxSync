//
//  TruckDayTests.swift
//  MADxSyncTests
//
//  A TRUCK'S DAY PAGE (App 31a, Field/TruckDay.swift): what the page shows for each spray before he touches it,
//  and what Save writes. Made-up sources and times; no real district's data.
//

import XCTest
import CoreLocation
@testable import MADxSync

final class TruckDayTests: XCTestCase {

    private let utc = TimeZone(identifier: "UTC")!
    private func src(_ id: String, barely: Bool = false, feet: Double? = nil) -> TallySource {
        TallySource(id: id, type: "polygon", name: "Field " + id, barely: barely, letter: "", color: "", feet: feet)
    }
    private func spray(_ start: String, _ sources: [TallySource] = [], near: [TallySource] = [], gallons: Double = 2) -> TallySpray {
        var one = TallySpray(start: start, end: start, gallons: gallons, sources: sources)
        one.near = near
        one.mid = [36.0, -119.0]
        return one
    }
    private func page(_ open: SprayTally, starts: [String] = [], key: String = "") -> (page: DotDayPage, sprays: [String: TallySpray])? {
        TruckDay.page(open: open, starts: starts, key: key, zone: utc) { _, _ in [:] }
    }
    // One day: 1 squarely on A and B and barely on C; 2 touched nothing with P close by; 3 touched nothing at all.
    private var day: SprayTally {
        var open = SprayTally()
        open.mixed = [spray("2026-12-28T18:00:00Z", [src("A"), src("B"), src("C", barely: true)], gallons: 6)]
        open.none = [spray("2026-12-28T18:10:00Z", near: [src("P", feet: 40)], gallons: 1.5)]
        open.plain = [spray("2026-12-28T18:20:00Z", gallons: 0.5)]
        return open
    }

    func testASprayIsOnEverySourceItSquarelyCoveredAndNeverOnOneItBarelyTouched() throws {
        let made = try XCTUnwrap(page(day))
        let one = made.page.items[0]
        XCTAssertEqual(one.state, "on")
        XCTAssertEqual(DotWork.daySources(one, [:]), ["A", "B"])
        XCTAssertEqual(one.says, "It touched 2 sources. On all 2. Field C was barely touched: not on it.")
        XCTAssertEqual(one.line, "Spray \u{00B7} 6:00 PM \u{00B7} 6.0 gal")
        XCTAssertEqual(one.truck, true)
    }

    func testTouchedNothingIsAmberWithASourceCloseByAndGreyWithout() throws {
        let made = try XCTUnwrap(page(day))
        XCTAssertEqual(made.page.items.map { $0.state }, ["on", "pick", "none"])
        XCTAssertEqual(made.page.items.map { $0.n }, [1, 2, 3])
        XCTAssertEqual(made.page.counts, DotDayCounts(on: 1, pick: 1, none: 1, route: 0))
        XCTAssertEqual(made.page.items[1].says, "It touched no source. 1 is close by.")
        XCTAssertEqual(DotWork.dayTitle(made.page), "Monday Dec 28 \u{00B7} 3 sprays")
    }

    func testASprayKeepsItsNumberWhenAnEarlierOneIsAlreadyAnswered() throws {
        // The iPad holds a spray from 17:50 that he has answered for: it is not on the page, and it is still number 1.
        let made = try XCTUnwrap(page(day, starts: ["2026-12-28T17:50:00Z"]))
        XCTAssertEqual(made.page.items.map { $0.n }, [2, 3, 4])
    }

    func testADayIsOnThePageOnlyWhileASprayOfItWaitsOldestFirst() throws {
        var open = day
        open.clean = [spray("2026-12-27T20:00:00Z", [src("A")])]
        open.plain.append(spray("2026-12-26T20:00:00Z"))            // a day with nothing to ask: no page of its own
        let made = try XCTUnwrap(page(open))
        XCTAssertEqual(made.page.days.map { $0.key }, ["2026-12-27", "2026-12-28"])
        XCTAssertEqual(made.page.key, "2026-12-27")
        XCTAssertEqual(try XCTUnwrap(page(open, key: "2026-12-28")).page.items.count, 3)
        XCTAssertNil(page(SprayTally()))
    }

    func testSaveWritesTheAnswersTheListReviewWrites() throws {
        let made = try XCTUnwrap(page(day))
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // Untouched: Yes for A and B, No for the barely touched C. The amber one: "Not at a source". The grey one: nothing.
        var said = TruckDay.answers(made.page, placed: [:], sprays: made.sprays, now: now)
        XCTAssertEqual(said.count, 2)
        XCTAssertEqual(said[0].said.map { $0.treated }, [true, true, false])
        XCTAssertNil(said[0].picks)
        XCTAssertEqual(said[1].said, [])
        XCTAssertEqual(said[1].picks, [])
        // He put number 2 on the source close by, and took number 1 off everything.
        let placed = [made.page.items[1].id: DayPlaced(source: "P"), made.page.items[0].id: DayPlaced()]
        said = TruckDay.answers(made.page, placed: placed, sprays: made.sprays, now: now)
        XCTAssertEqual(said[0].said.map { $0.treated }, [false, false, false])
        XCTAssertNil(said[0].picks)                                   // (nothing close by number 1: "What was it at?" is not asked)
        XCTAssertEqual(said[1].picks?.map { $0.id }, ["P"])
        // Every answer fits its spray as the count knows it: none is dropped as stale.
        for answer in said { XCTAssertTrue(Answers.fits(answer, try XCTUnwrap(made.sprays[Answers.moment(answer.start)]))) }
    }

    func testNoToAllItTouchedWithSourcesCloseByIsAnsweredInOneGo() throws {
        var open = SprayTally()
        open.clean = [spray("2026-12-28T18:00:00Z", [src("A")], near: [src("P", feet: 30)])]
        let made = try XCTUnwrap(page(open))
        let id = made.page.items[0].id
        let said = TruckDay.answers(made.page, placed: [id: DayPlaced(none: true)], sprays: made.sprays, now: Date())
        XCTAssertEqual(said[0].said.map { $0.treated }, [false])
        XCTAssertEqual(said[0].picks, [])                             // "Not at a source": it does not wait on "What was it at?"
        XCTAssertFalse(Answers.waitsOnAt(said[0], try XCTUnwrap(made.sprays[id])))
    }

    func testTheSaveScreenPointsAtAmberSpraysAndBarelyTouchedSources() throws {
        let made = try XCTUnwrap(page(day))
        var save = TruckDay.save(made.page, placed: [:], sprays: made.sprays)
        XCTAssertEqual([save.on, save.off], [1, 2])
        XCTAssertEqual(save.products, [DaySaveLine(name: "Sprayed", amount: "8.0 gal")])
        XCTAssertEqual(save.missing.map { $0.n }, [1, 2])
        XCTAssertEqual(save.missing.map { $0.words }, ["Spray 6:00 PM \u{00B7} barely touched Field C", "Spray 6:10 PM \u{00B7} no source chosen"])
        XCTAssertEqual(DotWork.dayWarnTitle(save), "2 sprays to look at")
        XCTAssertEqual(DotWork.dayFixWords(save), "Look at 2 sprays")
        XCTAssertEqual(DotWork.daySheetSmall(save, name: "HEN-TEST"), "HEN-TEST \u{00B7} 3 sprays")
        // Once he has been to a card and said, it is his: nothing more is pointed at.
        let placed = [made.page.items[0].id: DayPlaced(source: "A", more: ["B"]), made.page.items[1].id: DayPlaced(none: true)]
        save = TruckDay.save(made.page, placed: placed, sprays: made.sprays)
        XCTAssertTrue(save.missing.isEmpty)
        XCTAssertFalse(save.warns)
    }

    func testASprayGoesOnSourcesItTouchedOrOnesCloseByNeverBoth() throws {
        var open = SprayTally()
        open.mixed = [spray("2026-12-28T18:00:00Z", [src("A"), src("C", barely: true)], near: [src("P", feet: 30)])]
        let item = try XCTUnwrap(page(open)).page.items[0]
        XCTAssertTrue(TruckDay.mayAdd(item, source: "C", to: ["A"]))
        XCTAssertFalse(TruckDay.mayAdd(item, source: "P", to: ["A"]))
        XCTAssertFalse(TruckDay.mayAdd(item, source: "A", to: ["P"]))
    }

    func testOnlyTheSourcesItTouchedAreLitWhileItIsOnOneOfThem() throws {
        var open = SprayTally()
        open.mixed = [spray("2026-12-28T18:00:00Z", [src("A"), src("C", barely: true)], near: [src("P", feet: 30)])]
        let item = try XCTUnwrap(page(open)).page.items[0]
        // Green on A: A and the barely touched C can be tapped. The source close by is not lit: the Hub would not take it.
        XCTAssertEqual(DotWork.dayOffered(item, [:]).map { $0.id }, ["A", "C"])
        // Taken off everything it touched, or put on the one close by: every one of them is his to tap.
        XCTAssertEqual(DotWork.dayOffered(item, [item.id: DayPlaced()]).map { $0.id }, ["A", "C", "P"])
        XCTAssertEqual(DotWork.dayOffered(item, [item.id: DayPlaced(source: "P")]).map { $0.id }, ["A", "C", "P"])
    }

    func testSaveSaysWhereHisSpraysAreGoing() {
        // In reach with the valve closed: Save takes the truck's log and sends it. Otherwise he is told the one thing to do.
        XCTAssertEqual(TruckDay.savedSmall(.sending, name: "HEN-TEST"), "Sending to the Hub now.")
        XCTAssertEqual(TruckDay.savedSmall(.away, name: "HEN-TEST"), "Kept on \(Phone.here). Join HEN-TEST's Wi-Fi, then tap Send to the Hub.")
        XCTAssertEqual(TruckDay.savedSmall(.away, name: ""), "Kept on \(Phone.here). Join your unit's Wi-Fi, then tap Send to the Hub.")
        XCTAssertEqual(TruckDay.savedSmall(.valveOpen, name: "HEN-TEST"), "Kept on \(Phone.here). Close the valve, then tap Send to the Hub.")
        // A truck's button says what he sees; a DOT's work is still pulled.
        XCTAssertEqual(UnitStrip.sendWords(dot: false), "Send to the Hub")
        XCTAssertEqual(UnitStrip.sendWords(dot: true), "Pull your work")
    }

    func testANumberNeverStandsOnTheMapWithNoSwathUnderIt() {
        let quad = [[36.0, -119.0], [36.0, -118.999], [36.001, -118.999], [36.001, -119.0]]
        // The first spray was read off the truck by this iPad; the second came back from the Hub with the Hub's swath;
        // the third has neither.
        var fromHub = spray("2026-12-28T18:10:00+00:00", [src("A")])
        fromHub.band = [BandPiece(type: "BTI", color: "#ffff00", points: quad), BandPiece(type: "OIL", color: "#8000ff", points: [[36, -119]])]
        let sprays = ["1": spray("2026-12-28T18:00:00Z", [src("A")]), "2": fromHub, "3": spray("2026-12-28T18:20:00Z", [src("A")])]
        let ring = quad.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }
        let own = [MapSwath(start: "2026-12-28T18:00:00Z", kind: "clean", pieces: [SwathPiece(type: "BTI", color: "#ffff00", points: ring)]),
                   MapSwath(start: "2026-12-27T18:00:00Z", kind: "clean", pieces: [SwathPiece(type: "BTI", color: "#ffff00", points: ring)])]
        // (The page names a spray by the moment it began, however that moment is written.)
        let keyed = Dictionary(uniqueKeysWithValues: sprays.values.map { (Answers.moment($0.start), $0) })
        let drawn = TruckDay.swaths(keyed, own: own)
        XCTAssertEqual(drawn.map { $0.start }.sorted(), ["2026-12-28T18:00:00Z", "2026-12-28T18:10:00+00:00"], "its own, then the Hub's; another day's is not drawn")
        let hubs = drawn.first { $0.start == "2026-12-28T18:10:00+00:00" }
        XCTAssertEqual(hubs?.pieces.map { $0.color }, ["#ffff00"], "a piece that is not a shape is left out")
        XCTAssertEqual(hubs?.pieces.first?.points.count, 4)
    }

    func testTheMapGoesToThePieceOfWorkHeTappedInTheAmberBox() throws {
        let made = try XCTUnwrap(page(day))
        // The page as it opens: the whole day in view.
        let whole = try XCTUnwrap(FieldBook.dayLook(made.page))
        XCTAssertEqual(whole.fitKey, "day:2026-12-28")
        XCTAssertTrue(whole.focus.isEmpty)
        // He tapped number 2 in the save screen's amber box: the map goes to it. A second tap on it moves the map again.
        let two = made.page.items[1]
        let gone = try XCTUnwrap(FieldBook.dayLook(made.page, go: two.id, goCount: 1))
        XCTAssertEqual(gone.focus, [[36.0, -119.0]])
        XCTAssertEqual(gone.fitKey, "day:2026-12-28:go:" + two.id + ":1")
        XCTAssertNotEqual(try XCTUnwrap(FieldBook.dayLook(made.page, go: two.id, goCount: 2)).fitKey, gone.fitKey)
        // A piece of work that is not on this page: the whole day, as before.
        XCTAssertEqual(try XCTUnwrap(FieldBook.dayLook(made.page, go: "not on the page", goCount: 3)).fitKey, "day:2026-12-28")
    }

    func testEverySprayThePagesCanShowIsKeptFor() {
        XCTAssertEqual(TruckDay.workIds(open: day).count, 3)
    }
}
