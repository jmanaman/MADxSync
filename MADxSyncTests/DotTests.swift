//
//  DotTests.swift
//  MADxSyncTests
//
//  A DOT IN REACH (App 19): what it says of itself, its log as a whole file, what the
//  strip shows, and what is kept of it. (The madx-pager repo: /api/config in
//  src/main.cpp, and docs/DOT_LOG_CONTRACT.md.)
//
//  Nothing here talks to a DOT or to the Hub. The serial, names and places are made up.
//
//  Added Dec 24 2026 with App 19.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class DotTests: XCTestCase {

    // What a DOT answers at /api/config (the parts the app reads, and some it does not).
    private func config(_ more: [String: Any] = [:]) throws -> Data {
        var said: [String: Any] = ["armed": 2, "reach": 25, "slots": [["dose": 0.25, "unit": "gal", "method": "backpack", "name": ""]],
                                   "device_id": "a0b1c2d3e4f5", "firmware": "2.0.0-s13", "busy": false, "battery_pct": 82, "battery_voltage": 3.9,
                                   "log_days": 3, "log_last": 1798000000, "day": "2026-12-24", "ap_secs_left": 600]
        for (key, value) in more { said[key] = value }
        return try JSONSerialization.data(withJSONObject: said)
    }

    func testADotSaysWhoItIs() throws {
        let dot = try XCTUnwrap(UnitLink.dot(from: try config()))
        XCTAssertEqual(dot.identity, UnitIdentity(serial: "A0B1C2D3E4F5", name: "DOT-E4F5", version: "2.0.0-s13", dot: true), "named as its own log file names it")
        XCTAssertFalse(dot.busy)
        XCTAssertEqual(dot.lastTaken, 1798000000)
        XCTAssertEqual(dot.battery, 82)
        // A breadcrumb is running: it will not hand its log over.
        XCTAssertEqual(try XCTUnwrap(UnitLink.dot(from: try config(["busy": true]))).busy, true)
        XCTAssertNil(try XCTUnwrap(UnitLink.dot(from: try config(["log_last": 0]))).lastTaken, "never taken")
        XCTAssertNil(try XCTUnwrap(UnitLink.dot(from: try config(["log_last": 1]))).lastTaken, "taken, but it had no clock then")
        XCTAssertNil(try XCTUnwrap(UnitLink.dot(from: try config(["battery_pct": 140]))).battery, "not a percent")
    }

    func testWhatIsNotADotIsNotTakenForOne() throws {
        XCTAssertNil(UnitLink.dot(from: try config(["device_id": "DOT-89AC"])), "a serial is 12 hex digits")
        XCTAssertNil(UnitLink.dot(from: try JSONSerialization.data(withJSONObject: ["device_id": "A0B1C2D3E4F5"])), "no firmware: not a DOT's answer")
        XCTAssertNil(UnitLink.dot(from: Data("<html>a router's page</html>".utf8)))
        // A truck unit's answer is not a DOT's, and a DOT's is not a truck's.
        XCTAssertNil(UnitLink.dot(from: Data(#"{"ssid":"HEN made up","serial":"A0B1C2D3E4F5","firmware":"hen","version":"v1"}"#.utf8)))
        XCTAssertNil(UnitLink.identity(from: try config()))
        XCTAssertFalse(UnitIdentity(serial: "A0B1C2D3E4F5", name: "HEN made up", version: "v1").dot, "a truck unit, unless said")
    }

    // A small DOT log exactly as a DOT writes it. Its checksum is 1AF3DD21.
    private let body = "#MADX,1,DOT,A0B1C2D3E4F5,DOT-E4F5,2.0.0-s13,12,2026-12-24T20:00:00Z\r\n"
        + "timestamp_iso,power_up,row,action,slot,amount,unit,method,lat,lon,sats,hdop,battery\r\n"
        + "2026-12-24T16:42:05Z,12,7,LARVAE,,,,,40.000100,-100.000200,9,0.9,82\r\n"
        + "2026-12-24T18:02:44Z,12,23,SPOT reach=25,2,0.25,gal,backpack,40.000500,-100.000600,9,0.9,80\r\n"

    func testADotsLogIsCheckedAndKeptLikeAnyUnits() throws {
        let file = Data((body + "#END,2,1AF3DD21\r\n").utf8)
        let verdict = LogFile.check(file)
        let head = LogFile.Head(type: "DOT", serial: "A0B1C2D3E4F5", name: "DOT-E4F5", firmware: "2.0.0-s13")
        XCTAssertEqual(verdict, LogFile.Verdict(whole: true, head: head, rows: 2))
        XCTAssertFalse(LogFile.check(Data((body + "#END,3,1AF3DD21\r\n").utf8)).whole, "a row short")
        // Kept to send, and marked as a DOT's: when the Hub has it, he is told.
        let box = Outbox(shelf: "test-dot")
        box.empty()
        let kept = try XCTUnwrap(box.add(file: file, head: head, rows: 2, now: Date(timeIntervalSince1970: 1_798_000_000)))
        XCTAssertEqual(kept.dot, true)
        XCTAssertEqual(box.list().first?.dot, true)
        XCTAssertEqual(box.file(kept.id), file, "as the DOT sent it, untouched")
        let truck = try XCTUnwrap(box.add(file: file, head: LogFile.Head(type: "HEN", serial: "A0B1C2D3E4F5", name: "HEN made up", firmware: "v1"), rows: 2, now: Date(timeIntervalSince1970: 1_798_000_100)))
        XCTAssertNil(truck.dot)
        box.empty()
        // A log kept by the app before it took DOT logs has no such mark: it is still read.
        let old = Data(#"{"id":"x","serial":"A0B1C2D3E4F5","name":"HEN made up","takenAt":1,"bytes":10,"rows":2,"tries":0,"said":""}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(WaitingLog.self, from: old).dot)
    }

    func testTheStripWithADotInReach() {
        var f = StripFacts()
        f.dot = true; f.reachName = "DOT-E4F5"
        var plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.send, "Pull your work")
        XCTAssertTrue(plan.sendWorks)
        XCTAssertTrue(plan.sendBright, "he joined the DOT's Wi-Fi to send its log: it is the thing to do")
        XCTAssertEqual(plan.status, "")
        // A breadcrumb is running.
        f.valveOpen = true
        plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.send, "Stop the breadcrumb first")
        XCTAssertFalse(plan.sendWorks)
        XCTAssertFalse(plan.sendBright)
        // Its log is being read: the DOT is named, not the truck whose sprays are being counted.
        f.valveOpen = false; f.taking = true; f.unitName = "HEN made up"
        plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Reading DOT-E4F5\u{2026} Stay near it.")
        XCTAssertFalse(plan.sendWorks)
        // The Hub has it: he is told, in green.
        f.taking = false; f.trouble = UnitStore.dotDoneWords("DOT-E4F5"); f.troubleIsGood = true
        plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "DOT-E4F5 is at the Hub.")
        XCTAssertEqual(plan.kind, .good)
    }

    func testATrucksSpraysStillAskForTheTruckWithADotInReach() {
        // He has answers that go only with the truck's log, and it is the DOT that is in reach.
        var f = StripFacts()
        f.dot = true; f.reachName = "DOT-E4F5"; f.inReach = false
        f.unitName = "HEN made up"; f.answered = 2; f.needLog = 2; f.anySprays = true
        let plan = UnitStrip.plan(f)
        XCTAssertEqual(plan.status, "Saved on \(Phone.here). Join HEN made up's Wi-Fi, then tap Send to the Hub.")
        XCTAssertEqual(plan.answeredLine, "2 sprays answered")
        XCTAssertEqual(plan.send, "Pull your work", "the DOT's own log can still be sent")
    }

    func testTheWords() {
        XCTAssertEqual(UnitStrip.dotDetail(battery: 82), "DOT \u{00B7} battery 82%")
        XCTAssertEqual(UnitStrip.dotDetail(battery: nil), "DOT")
        XCTAssertEqual(UnitStrip.dotPageWords, "Open the DOT's page")
        XCTAssertEqual(UnitStore.dotBusyWords, "Stop the breadcrumb on the DOT first. Then tap Pull your work.")
        XCTAssertEqual(UnitStrip.noUnitWords, "No unit in reach. Join your unit's Wi-Fi to see its sprays, or your DOT's to send its log.")
    }
}
