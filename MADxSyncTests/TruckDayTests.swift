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

    // MARK: - A truck's spray marked a mistake (App 45)

    func testATrucksSprayCanBeMarkedAMistakeAndIsThenOnNoSource() throws {
        let made = try XCTUnwrap(page(day)), items = made.page.items
        let wrong = DayPlaced(mistake: true)
        // Green, amber or grey: any of them may be marked, and is then a mistake whatever the Hub worked out.
        for item in items {
            XCTAssertTrue(DotWork.dayMayMistake(item, [:]))
            XCTAssertEqual(DotWork.dayNow(item, [item.id: wrong]).state, .mistake)
            XCTAssertEqual(DotWork.daySources(item, [item.id: wrong]), [])
            XCTAssertEqual(DotWork.dayNeeds(item, [item.id: wrong]), [])
            XCTAssertFalse(DotWork.dayMayMistake(item, [item.id: wrong]), "it is one already: its card offers Not a mistake")
            XCTAssertEqual(DotWork.dayLead(item, [item.id: wrong]), ["day-not-mistake"])
            XCTAssertEqual(DotWork.daySays(item, [item.id: wrong]), "Marked a mistake. It will not be counted.")
            XCTAssertEqual(DotWork.dayRing(item, [item.id: wrong]), DotWork.mistakeRing)
            XCTAssertEqual(DotWork.dayBar(item, [item.id: wrong], adding: false).state, "mistake")
        }
        // Taken back (nothing kept for it): it stands as the Hub worked it out again.
        XCTAssertEqual(items.map { DotWork.dayNow($0, [:]).state }, [.on, .pick, .none])
        // A page kept by an older app has no such mark: not a mistake.
        let old = try JSONDecoder().decode(DayPlaced.self, from: Data(#"{"source":"A","more":[],"none":false}"#.utf8))
        XCTAssertNil(old.mistake)
        XCTAssertEqual(DotWork.dayNow(items[0], [items[0].id: old]).state, .on)
        // The pile's one line takes a truck's sprays too.
        XCTAssertEqual(DotWork.dayPileMistake(items, [:]), DotWork.PileMistake(wrong: true, ids: items.map { $0.id }, words: "All 3 here were a mistake"))
        XCTAssertEqual(DotWork.dayPileMistake(items, Dictionary(uniqueKeysWithValues: items.map { ($0.id, wrong) }))?.words, "None of these 3 were a mistake")
    }

    func testAMistakeIsSavedAsNoToEverythingWithTheMarkAndAloneForAGreySpray() throws {
        let made = try XCTUnwrap(page(day)), items = made.page.items, now = Date(timeIntervalSince1970: 100)
        let wrong = DayPlaced(mistake: true)
        // THE GREEN ONE: No to A, B and C, and the mark.
        var said = TruckDay.answers(made.page, placed: [items[0].id: wrong], sprays: made.sprays, now: now)
        var one = try XCTUnwrap(said.first { $0.start == "2026-12-28T18:00:00Z" })
        XCTAssertEqual(one.said.map { $0.id + ($0.treated ? " yes" : " no") }, ["A no", "B no", "C no"])
        XCTAssertEqual(one.mistake, true)
        XCTAssertNil(one.picks, "nothing is close by: he is not asked what it was at")
        XCTAssertNil(said.first { $0.start == "2026-12-28T18:10:00Z" }?.mistake, "the others go as before, with no mark")
        // THE AMBER ONE: "Not at a source" (no picks), and the mark. It does not wait on "What was it at?".
        said = TruckDay.answers(made.page, placed: [items[1].id: wrong], sprays: made.sprays, now: now)
        one = try XCTUnwrap(said.first { $0.start == "2026-12-28T18:10:00Z" })
        XCTAssertEqual(one.picks, [])
        XCTAssertEqual(one.mistake, true)
        XCTAssertFalse(Answers.waitsOnAt(one, try XCTUnwrap(made.sprays[items[1].id])))
        // THE GREY ONE: nothing is asked about it, so unmarked nothing is written; marked, the mark is all there is.
        XCTAssertNil(TruckDay.answers(made.page, placed: [:], sprays: made.sprays, now: now).first { $0.start == "2026-12-28T18:20:00Z" })
        said = TruckDay.answers(made.page, placed: [items[2].id: wrong], sprays: made.sprays, now: now)
        one = try XCTUnwrap(said.first { $0.start == "2026-12-28T18:20:00Z" })
        XCTAssertEqual(one.said, [])
        XCTAssertNil(one.picks)
        XCTAssertEqual(one.mistake, true)
        XCTAssertEqual(one.gallons, 0.5)
        // An answer kept by an older app has no mark, and still reads.
        let old = try JSONDecoder().decode(SprayAnswer.self, from: Data(#"{"start":"2026-12-28T18:00:00Z","end":"","gallons":1,"said":[],"at":0}"#.utf8))
        XCTAssertNil(old.mistake)
    }

    func testTheSaveScreenSaysMistakesApartAsWhatMayHaveGoneOut() throws {
        let made = try XCTUnwrap(page(day)), items = made.page.items, wrong = DayPlaced(mistake: true)
        // The green one (6 gal) and the grey one (0.5 gal) are mistakes; the amber one (1.5 gal) is left as it is.
        let save = TruckDay.save(made.page, placed: [items[0].id: wrong, items[2].id: wrong], sprays: made.sprays)
        XCTAssertEqual([save.on, save.off], [0, 1], "a mistake is neither on a source nor off one")
        XCTAssertEqual(save.products, [DaySaveLine(name: "Sprayed", amount: "1.5 gal")], "its gallons are not in Sprayed")
        XCTAssertEqual(save.also, ["2 mistakes \u{00B7} up to 6.5 gal may have gone out. Kept, and not counted as work."])
        XCTAssertEqual(save.missing.map { $0.n }, [2], "a mistake is nothing to look at")
        XCTAssertEqual(TruckDay.mistakeLine(1, 0), "1 mistake. Kept, and not counted as work.")
        XCTAssertEqual(TruckDay.save(made.page, placed: [:], sprays: made.sprays).also, [], "none: no such line")
        XCTAssertEqual(DotWork.dayCounts(made.page, [items[0].id: wrong]), DotDayCounts(on: 0, pick: 1, none: 1, route: 0, mistake: 1))
    }

    func testAGreySprayMarkedAMistakeStandsUntilItIsSentAndIsNotOnThePageAgain() throws {
        var tally = SprayTally()
        tally.plain = [spray("2026-12-28T18:20:00Z", gallons: 0.5), spray("2026-12-28T18:30:00Z", gallons: 0.5)]
        tally.swaths = [MapSwath(start: "2026-12-28T18:20:00Z", kind: "none", pieces: []), MapSwath(start: "2026-12-28T18:30:00Z", kind: "none", pieces: [])]
        let mark = SprayAnswer(start: "2026-12-28T18:20:00Z", end: "2026-12-28T18:20:00Z", gallons: 0.5, said: [], at: 0, mistake: true)
        // While his mark waits on this iPad: it stands (it is not thrown out as an answer nobody asked for) ...
        var sorted = Answers.sort(tally, [mark])
        XCTAssertEqual(sorted.stand, [mark])
        XCTAssertEqual(sorted.stale, [])
        // ... and that spray is not among the grey ones any more. The other one is.
        XCTAssertEqual(sorted.open.plain.map { $0.start }, ["2026-12-28T18:30:00Z"])
        // The same "answer" with no mark, for a spray nobody asks about, is dropped as before.
        let stray = SprayAnswer(start: "2026-12-28T18:20:00Z", end: "", gallons: 0.5, said: [], at: 0)
        sorted = Answers.sort(tally, [stray])
        XCTAssertEqual(sorted.stand, [])
        XCTAssertEqual(sorted.stale, ["2026-12-28T18:20:00Z"])
        XCTAssertEqual(sorted.open.plain.count, 2)
        // Once the Hub holds the mark (its view says so), the iPad lets go of his answer, and the spray stays off the page.
        let hub = HubView(upload: "u1", toMs: try XCTUnwrap(Answers.ms("2026-12-28T18:40:00Z")), clean: [], mixed: [], more: false, at: 0,
                          mistakes: [try XCTUnwrap(Answers.ms("2026-12-28T18:20:00Z"))])
        sorted = Answers.sort(tally, [], hub: hub)
        XCTAssertEqual(sorted.open.plain.map { $0.start }, ["2026-12-28T18:30:00Z"])
        // A view kept by an older app has no such list: every grey spray is on the page, as before.
        let older = try JSONDecoder().decode(HubView.self, from: Data(#"{"upload":"u1","toMs":0,"clean":[],"mixed":[],"more":false,"at":0}"#.utf8))
        XCTAssertNil(older.mistakes)
        XCTAssertEqual(Answers.sort(tally, [], hub: older).open.plain.count, 2)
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
