//
//  HistoryTests.swift
//  MADxSyncTests
//
//  THE SOURCE'S TREATMENTS ON ITS CARD (App 32; Field/History.swift).
//  The card is the Hub's own: the Hub's file makes it, inside the iPad, from the lines the Hub's door hands over.
//  These tests hand it made-up lines (the same ones the Hub's own tests read) and hold the model it gives back,
//  what is kept for when there is no signal, and the words said then. No amount is worked out in the app.
//  Made-up names only.
//

import XCTest
import SwiftUI
@testable import MADxSync

final class HistoryTests: XCTestCase {
    /// One made-up day and the day before, as the Hub's door hands them over (field_source_history): two sprays by one
    /// truck (the second put on two sources, with its oil pump on), one by a truck with no line named and its power
    /// lost, a DOT's spot typed in gallons, and the day before a DOT's Observed press.
    private let lines = """
    [{"how":"truck","id":"t1","unit":"Truck one","unit_key":"u1","start":"2026-12-29T20:03:00Z","end":"2026-12-29T20:04:00Z","shared":1,"gallons":2.48,"valves":"1","estimate":false,"chem1":"Made-up BTI","ounces":6.37},
     {"how":"truck","id":"t2","unit":"Truck one","unit_key":"u1","start":"2026-12-29T20:10:00Z","end":"2026-12-29T20:12:00Z","shared":2,"gallons":6.26,"valves":"12","estimate":false,"chem1":"Made-up BTI","oil":"Made-up oil"},
     {"how":"truck","id":"t3","unit":"Bare truck","unit_key":"u2","start":"2026-12-29T21:00:00Z","end":"2026-12-29T21:01:00Z","shared":1,"gallons":1,"valves":"1","estimate":true,"chem1":"Bare truck, Chem 1 (not named)"},
     {"how":"dot","id":"d1","unit":"Card DOT","unit_key":"u3","start":"2026-12-29T22:23:00Z","end":"2026-12-29T22:23:00Z","shared":1,"what":"spot","product":"Card oil","amount":0.25,"amount_unit":"gal","method":"backpack"},
     {"how":"dot","id":"d2","unit":"Card DOT","unit_key":"u3","start":"2026-12-28T21:00:00Z","end":"2026-12-28T21:00:00Z","shared":1,"what":"observed"}]
    """
    private let products = [HubProduct(id: "1", label: "Card oil", unit: "fl oz")]

    private func said(_ spans: [HistorySpan]) -> String { spans.map { $0.r + ":" + $0.t }.joined(separator: " | ") }

    // MARK: - The card is the Hub's

    func testTheHubsOwnFileMakesTheCardInsideTheApp() throws {
        let days = try FieldBook().history(lines: lines, products: products)
        XCTAssertEqual(days.map { $0.kind }, ["treatment", "observed"], "one entry for each day, the newest first")
        let day = days[0]
        XCTAssertEqual(day.head.map { $0.r }, ["strong", "quiet", "kind", "quiet"])
        XCTAssertEqual(day.head[2].t, "Treatment")
        XCTAssertEqual(day.head[3].t, "\u{00B7} 3 units", "three units in one day are ONE treatment")
        XCTAssertEqual(day.units.count, 3)
    }

    func testTheDaysAmountsAreAddedUpByTheHubsFileNotTheApp() throws {
        let total = try FieldBook().history(lines: lines, products: products)[0].total.map { said($0.spans) }
        // 2.48 + half of the 6.26 he put on two sources = 5.61: a shared spray is SPLIT, as the Operations Report splits it.
        XCTAssertEqual(total[0], "amount:5.61 gal | name:Made-up BTI")
        XCTAssertEqual(total[1], "quiet:3.13 gal of it is an equal share of work put on more than one source")
        XCTAssertTrue(total.contains("name:Made-up oil | quiet:pump on"), "an oil pump that was on is named, with no amount invented")
    }

    func testEveryProblemIsMarkedForTheEye() throws {
        let rows = try FieldBook().history(lines: lines, products: products)[0].total
        let total = rows.map { said($0.spans) }
        XCTAssertTrue(total.contains("amount:1.00 gal | warn:Bare truck, Chem 1 (not named)"), "a line nobody named is a warning, under its unit's name")
        XCTAssertTrue(total.contains("warn:1.00 gal of it is an ESTIMATE (power was lost)"))
        XCTAssertEqual(rows.first { $0.spans.first?.t.hasSuffix("ESTIMATE (power was lost)") == true }?.inset, true, "what is said OF a line is set in under it")
    }

    func testATypedAmountIsReadThroughTheProductListAsTheReportReadsIt() throws {
        let book = try FieldBook()
        let day = try book.history(lines: lines, products: products)[0]
        XCTAssertTrue(day.total.map { said($0.spans) }.contains("amount:32.00 fl oz | name:Card oil"), "a quarter gallon of a product counted in fl oz")
        XCTAssertEqual(day.units[2].more, ["Card oil: 32.00 fl oz (entered as 0.25 gal) \u{00B7} backpack"], "what he typed is kept beside it")
        // The product list not known (it could not be read): the amount still shows, as typed.
        XCTAssertTrue(try book.history(lines: lines, products: nil)[0].total.map { said($0.spans) }.contains("amount:0.25 gal | name:Card oil"))
    }

    func testADayWithOnlyObservedIsItsOwnKindWithNoAmounts() throws {
        let day = try FieldBook().history(lines: lines, products: products)[1]
        XCTAssertEqual(day.head[2].t, "Observed, no product")
        XCTAssertEqual(day.head[3].t, "\u{00B7} Card DOT", "a day with one unit names it in its heading")
        XCTAssertTrue(day.total.isEmpty)
        XCTAssertTrue(day.units[0].rows.isEmpty)
    }

    func testAUnitWithSeveralPiecesListsEachOneAndOneWithOneDoesNot() throws {
        let units = try FieldBook().history(lines: lines, products: products)[0].units
        XCTAssertEqual(units[0].each.count, 2)
        XCTAssertTrue(units[0].each[1].hasSuffix("Made-up BTI: 3.13 gal, an equal share of 6.26 gal put on 2 sources; Made-up oil: pump on"), units[0].each[1])
        XCTAssertTrue(units[1].each.isEmpty)
    }

    func testNoLinesIsNoCardAndWhatIsNotLinesIsSaidNotGuessed() throws {
        let book = try FieldBook()
        XCTAssertEqual(try book.history(lines: "[]", products: products), [])
        XCTAssertEqual(try book.history(lines: "{\"not\":\"a list\"}", products: nil), [])
        XCTAssertThrowsError(try book.history(lines: "not json", products: nil))
    }

    // MARK: - How each part looks

    func testAmountsAreBrightAndProblemsAreAmber() {
        let words = HistoryPanel.words([HistorySpan(t: "5.61 gal", r: "amount"), HistorySpan(t: "Chem 1 (not named)", r: "warn"), HistorySpan(t: "pump on", r: "quiet")], kind: "treatment")
        XCTAssertEqual(String(words.characters), "5.61\u{00A0}gal Chem 1 (not named) pump on", "side by side, one space between; an amount is never broken across two lines")
        XCTAssertEqual(HistoryPanel.unbroken("7.82 oz"), "7.82\u{00A0}oz")
        let color = { (run: AttributedString.Runs.Run) -> Color? in run[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] }
        let colors = words.runs.map(color)
        XCTAssertEqual(colors, [HistoryPanel.amount, HistoryPanel.warn, FieldLook.quiet] as [Color?])
        let kind = { (k: String) -> Color? in HistoryPanel.words([HistorySpan(t: "x", r: "kind")], kind: k).runs.first.flatMap(color) }
        XCTAssertEqual(kind("treatment"), HistoryPanel.treatment)
        XCTAssertEqual(kind("observed"), HistoryPanel.warn)
    }

    // MARK: - What the door hands over, and what is kept for no signal

    func testTheDoorsAnswerIsReadAndAnythingElseIsNot() {
        XCTAssertEqual(History.lines(Data("{\"lines\":[]}".utf8)), "[]")
        XCTAssertNotNil(History.lines(Data(("{\"lines\":" + lines + "}").utf8)))
        XCTAssertNil(History.lines(Data("[]".utf8)))
        XCTAssertNil(History.lines(Data("{\"message\":\"Sign in first.\"}".utf8)))
        XCTAssertNil(History.lines(Data("gateway timeout".utf8)))
    }

    func testTheLastCopyOfEachSourceIsKeptByWhoReadIt() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var all = History.keep([], who: "ann", key: "polygon:a", lines: "[1]", now: t0)
        all = History.keep(all, who: "ann", key: "polygon:b", lines: "[2]", now: t0.addingTimeInterval(60))
        all = History.keep(all, who: "ann", key: "polygon:a", lines: "[3]", now: t0.addingTimeInterval(120))
        XCTAssertEqual(all.map { $0.key }, ["polygon:a", "polygon:b"], "a source read again takes the place of its older copy, newest first")
        XCTAssertEqual(History.find(all, who: "ann", key: "polygon:a")?.lines, "[3]")
        XCTAssertNil(History.find(all, who: "bo", key: "polygon:a"), "another login on \(Phone.here) is not shown what Ann read")
        XCTAssertNil(History.find(all, who: "ann", key: "polygon:c"))
        for n in 0..<60 { all = History.keep(all, who: "ann", key: "polygon:n\(n)", lines: "[]", now: t0) }
        XCTAssertEqual(all.count, History.kept, "no more than the last \(History.kept) are kept")
        XCTAssertNil(History.find(all, who: "ann", key: "polygon:a"), "the oldest are let go")
    }

    func testTheKeptCopiesAreWrittenToTheIPadAndReadBack() {
        let book = HistoryBook(shelf: "test-history")
        book.empty()
        XCTAssertEqual(book.load(), [])
        let all = History.keep([], who: "ann", key: "polygon:a", lines: lines, now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertTrue(book.save(all))
        XCTAssertEqual(book.load(), all)
        XCTAssertEqual(HistoryBook(shelf: "test-history-other").load(), [], "another Hub's copies are another file")
        book.empty()
    }

    func testWithNoSignalTheCardSaysHowOldItsCopyIs() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(History.staleWords(read: now.addingTimeInterval(-30), now: now), "No signal. This is what \(Phone.here) last saw, just now.")
        XCTAssertEqual(History.ago(now.addingTimeInterval(-45 * 60), now: now), "45 minutes ago")
        XCTAssertEqual(History.ago(now.addingTimeInterval(-3 * 3600), now: now), "3 hours ago")
        XCTAssertEqual(History.ago(now.addingTimeInterval(-3 * 86400), now: now), "3 days ago")
        XCTAssertEqual(History.ago(now.addingTimeInterval(600), now: now), "just now", "a clock set wrong never reads as time to come")
        XCTAssertEqual(History.nothingWords, "No signal. The treatments on this source cannot be read now.")
    }

    func testACardWithNothingToSayIsNotDrawn() {
        XCTAssertTrue(HistoryCard().isEmpty)
        XCTAssertFalse(HistoryCard(days: [], note: History.readingWords).isEmpty)
    }
}
