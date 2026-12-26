//
//  DayTests.swift
//  MADxSyncTests
//
//  A NEW DAY IS A CLEAN MAP (App 20b): which swaths are drawn. (Which larvae and pupae
//  letters stand is in SpotsTests.) Times and places are made up.
//
//  Added Dec 26 2026 with App 20b.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class DayTests: XCTestCase {

    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        return c
    }
    private var pacific: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        return c
    }
    private func at(_ text: String) -> Date { Date(timeIntervalSince1970: (Answers.ms(text) ?? 0) / 1000) }
    private func swath(_ start: String) -> MapSwath { MapSwath(start: start, kind: "clean", pieces: []) }

    func testTheDayIsTheIPadsOwn() {
        let noon = at("2026-12-26T12:00:00Z")
        XCTAssertTrue(Day.isToday("2026-12-26T00:00:05Z", now: noon, calendar: utc))
        XCTAssertTrue(Day.isToday("2026-12-26T23:59:55.000Z", now: noon, calendar: utc), "as the app writes a time, too")
        XCTAssertFalse(Day.isToday("2026-12-25T23:59:55Z", now: noon, calendar: utc))
        XCTAssertFalse(Day.isToday("2026-12-27T00:00:05Z", now: noon, calendar: utc))
        XCTAssertFalse(Day.isToday("not a time", now: noon, calendar: utc))
        XCTAssertFalse(Day.isToday("", now: noon, calendar: utc))
        // 6 AM UTC on the 26th is 10 PM on the 25th in Los Angeles: yesterday there, at noon on the 26th.
        XCTAssertFalse(Day.isToday("2026-12-26T06:00:00Z", now: at("2026-12-26T20:00:00Z"), calendar: pacific))
        XCTAssertTrue(Day.isToday("2026-12-26T09:00:00Z", now: at("2026-12-26T20:00:00Z"), calendar: pacific), "1 AM there")
    }

    func testOnlyTodaysSwathsAreDrawn() {
        let noon = at("2026-12-26T12:00:00Z")
        let all = [swath("2026-12-24T17:00:00Z"), swath("2026-12-25T17:00:00Z"), swath("2026-12-26T09:00:00Z"), swath("2026-12-26T11:00:00Z")]
        XCTAssertEqual(Day.swaths(all, now: noon, calendar: utc).map { $0.start }, ["2026-12-26T09:00:00Z", "2026-12-26T11:00:00Z"])
        XCTAssertEqual(Day.swaths(all, now: at("2026-12-27T12:00:00Z"), calendar: utc), [], "the next day: a clean map")
        XCTAssertEqual(Day.swaths([], now: noon, calendar: utc), [])
    }

    func testASprayHeIsAnsweringIsDrawnWhateverDayItIsFrom() {
        let noon = at("2026-12-26T12:00:00Z")
        let all = [swath("2026-12-24T17:00:00Z"), swath("2026-12-25T17:00:00Z"), swath("2026-12-26T09:00:00Z")]
        // Yesterday's spray he never answered: drawn while he is answering, in its place among the rest.
        XCTAssertEqual(Day.swaths(all, now: noon, asking: ["2026-12-25T17:00:00Z"], calendar: utc).map { $0.start },
                       ["2026-12-25T17:00:00Z", "2026-12-26T09:00:00Z"])
        XCTAssertEqual(Day.swaths(all, now: noon, asking: ["a spray the iPad does not hold"], calendar: utc).map { $0.start }, ["2026-12-26T09:00:00Z"])
    }
}
