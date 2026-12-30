//
//  UnitLogTests.swift
//  MADxSyncTests
//
//  TAKING A UNIT'S LOG AND SENDING IT (App 4), each part checked on its own:
//    - is a file a whole MADx log, by the Hub's own four checks
//    - what a unit's answers mean
//    - what the Hub's upload door's answers mean for the copy on the iPad
//    - logs kept on the iPad, and the words on the strip
//
//  Nothing here talks to a unit or to the Hub. The serial, names and positions
//  are made up. The checksums were worked out outside the app (Python's zlib),
//  so the app's own arithmetic is not checking itself.
//
//  Added Dec 23 2026 with App 4.
//

import XCTest
import Foundation
@testable import MADxSync

@MainActor
final class UnitLogTests: XCTestCase {

    // A small log exactly as a unit writes it: every line ends CR LF. Its checksum is FA7776F8.
    private let body = "#MADX,1,HEN,A0B1C2D3E4F5,HEN made up,v1.0.8-c3-hen,7,2026-12-23T20:00:00Z\r\n"
        + "timestamp_iso,header,subheader,action,gallons,ounces,psi,mix,relays,lat,lon\r\n"
        + "2026-12-23T19:00:00Z,7,1,\"RELAY_TOGGLE relay=1 name=\"\"Slide valve\"\" state=ON side=L reach=25\",0,0,0,0,001,40.000000,-100.000000\r\n"
        + "2026-12-23T19:00:05Z,7,2,SPRAY5_TICK,0.100,0.200,60,2.560,001,40.000100,-100.000000\r\n"
        + "2026-12-23T19:00:09Z,7,3,SPRAY,0.307,0.786,60,2.560,001,40.000200,-100.000000\r\n"
    private func file(_ end: String = "#END,3,FA7776F8\r\n") -> Data { Data((body + end).utf8) }
    private let head = LogFile.Head(type: "HEN", serial: "A0B1C2D3E4F5", name: "HEN made up", firmware: "v1.0.8-c3-hen")

    // MARK: - Is it a whole log

    func testTheChecksumIsTheOneEveryoneElseUses() {
        // The standard check value of CRC-32: the nine characters 1 to 9 give CBF43926.
        let nine = Array("123456789".utf8)
        XCTAssertEqual(LogFile.crc32(nine, upTo: nine.count), 0xCBF43926)
        XCTAssertEqual(LogFile.crc32(Array(body.utf8), upTo: body.utf8.count), 0xFA7776F8)
        XCTAssertEqual(LogFile.crc32(nine, upTo: 0), 0)
    }

    func testAFileAsTheUnitWroteItIsWhole() {
        XCTAssertEqual(LogFile.check(file()), LogFile.Verdict(whole: true, head: head, rows: 3))
        XCTAssertTrue(LogFile.check(file("#END,3,fa7776f8\r\n")).whole, "small letters in the checksum are the same checksum")
        XCTAssertTrue(LogFile.check(file("#END,3,FA7776F8")).whole, "with no line end after the last line")
    }

    func testLineEndsAPhoneRewroteAndAMarkAtTheStartDoNotFailIt() {
        // Neither touches the data, and the Hub undoes both before it checks.
        let unix = Data((body + "#END,3,FA7776F8\r\n").replacingOccurrences(of: "\r\n", with: "\n").utf8)
        XCTAssertTrue(LogFile.check(unix).whole)
        XCTAssertTrue(LogFile.check(Data([0xEF, 0xBB, 0xBF]) + file()).whole)
    }

    func testAChangedMissingOrAddedCharacterFailsIt() {
        let changed = Data((body.replacingOccurrences(of: "0.307", with: "0.317") + "#END,3,FA7776F8\r\n").utf8)
        XCTAssertFalse(LogFile.check(changed).whole)
        XCTAssertEqual(LogFile.check(changed).head, head, "it still says whose file it is")
        XCTAssertFalse(LogFile.check(Data((body.replacingOccurrences(of: "SPRAY5_TICK", with: "SPRAY5_TIC") + "#END,3,FA7776F8\r\n").utf8)).whole)
        XCTAssertFalse(LogFile.check(Data((body + " " + "#END,3,FA7776F8\r\n").utf8)).whole)
    }

    func testAFileThatStoppedPartwayIsNotWhole() {
        XCTAssertFalse(LogFile.check(Data(body.utf8)).whole, "no last line")
        XCTAssertFalse(LogFile.check(Data(body.prefix(200).utf8)).whole)
        XCTAssertFalse(LogFile.check(file("#END,3,FA77")).whole, "the last line cut short")
        XCTAssertFalse(LogFile.check(file("#END,4,FA7776F8\r\n")).whole, "the row count is not the number of rows")
        XCTAssertFalse(LogFile.check(file("#END,3,00000000\r\n")).whole, "the checksum is not the file's")
        XCTAssertFalse(LogFile.check(Data()).whole)
    }

    func testWhatIsNotAMADxLogIsNotOne() {
        XCTAssertNil(LogFile.check(Data("<html>Close the valve first.</html>".utf8)).head)
        XCTAssertNil(LogFile.head(Array("#MADX,1,HEN,NOT-A-SERIAL,Name,v1,7,2026-12-23T20:00:00Z\r\n".utf8)))
        XCTAssertNil(LogFile.head(Array("#MADX,1,HEN,A0B1C2D3E4F5,Name\r\n".utf8)), "too few parts on the first line")
        XCTAssertEqual(LogFile.head(Array("#MADX,1,FLO,a0b1c2d3e4f5, FLO made up ,v1.0.8-s3-flo,2,1970-01-01T00:00:09Z\r\n".utf8)),
                       LogFile.Head(type: "FLO", serial: "A0B1C2D3E4F5", name: "FLO made up", firmware: "v1.0.8-s3-flo"))
    }

    // MARK: - What a unit says

    func testAUnitSaysWhoItIs() throws {
        let said = Data(#"{"ssid":"HEN made up","serial":"a0b1c2d3e4f5","firmware":"hen","version":"v1.0.8-c3-hen","variant":"hen","wdArmed":true}"#.utf8)
        let unit = try XCTUnwrap(UnitLink.identity(from: said))
        XCTAssertEqual(unit, UnitIdentity(serial: "A0B1C2D3E4F5", name: "HEN made up", version: "v1.0.8-c3-hen"))
        XCTAssertEqual(unit.lastFour, "E4F5")
        XCTAssertEqual(UnitLink.identity(from: Data(#"{"ssid":"","serial":"A0B1C2D3E4F5"}"#.utf8))?.name, "Unit E4F5")
    }

    func testSomethingElseAtThatAddressIsNotTakenForAUnit() {
        // A home router can sit at the same address. Only a MADx unit's answer counts.
        XCTAssertNil(UnitLink.identity(from: Data("<html>Router login</html>".utf8)))
        XCTAssertNil(UnitLink.identity(from: Data(#"{"serial":"12345"}"#.utf8)))
        XCTAssertNil(UnitLink.identity(from: Data(#"{"ssid":"HEN made up"}"#.utf8)))
    }

    func testWhenAUnitsLogWasLastTaken() {
        XCTAssertEqual(UnitLink.lastTaken(from: Data(#"{"days":3,"busy":0,"last":1798000000}"#.utf8)), 1798000000)
        XCTAssertNil(UnitLink.lastTaken(from: Data(#"{"days":3,"busy":0,"last":0}"#.utf8)), "never taken")
        XCTAssertNil(UnitLink.lastTaken(from: Data(#"{"days":3,"busy":0,"last":1}"#.utf8)), "taken, but the unit had no clock then")
        XCTAssertNil(UnitLink.lastTaken(from: Data("not an answer".utf8)))
    }

    // MARK: - What the Hub's upload door says

    private func door(_ answer: [String: Any], status: Int = 200) throws -> SendResult {
        HubUpload.read(status: status, data: try JSONSerialization.data(withJSONObject: answer))
    }

    func testAGreenReceiptMeansTheHubHasIt() throws {
        let green: [String: Any] = ["ok": true, "code": "done", "color": "green", "message": "Done. HEN made up: 3 new rows, 0 already in.", "new_rows": 3]
        XCTAssertEqual(try door(green), .delivered(color: "green", words: "Done. HEN made up: 3 new rows, 0 already in.", pass: nil, dot: nil))
    }

    func testATrucksGreenReceiptCarriesThePassThatOpensItsReview() throws {
        var green: [String: Any] = ["ok": true, "code": "done", "color": "green", "message": "Done.", "unit_type": "HEN",
                                    "upload_id": "11111111-2222-3333-4444-555555555555", "review_key": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"]
        XCTAssertEqual(try door(green), .delivered(color: "green", words: "Done.", pass: ReviewPass(upload: "11111111-2222-3333-4444-555555555555", key: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"), dot: nil))
        // A DOT's receipt carries a pass of its own, under other names: the truck's review is never opened for a DOT.
        green = ["ok": true, "code": "done", "color": "green", "message": "Done.", "unit_type": "DOT",
                 "dot_upload_id": "11111111-2222-3333-4444-555555555555", "dot_review_key": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"]
        XCTAssertEqual(try door(green), .delivered(color: "green", words: "Done.", pass: nil, dot: ReviewPass(upload: "11111111-2222-3333-4444-555555555555", key: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")),
                       "kept apart, for the DOT's own review")
        // Half a pass is no pass.
        green = ["ok": true, "code": "done", "color": "green", "message": "Done.", "upload_id": "11111111-2222-3333-4444-555555555555"]
        XCTAssertEqual(try door(green), .delivered(color: "green", words: "Done.", pass: nil, dot: nil))
    }

    func testTheUnitsFlowEstimateIsReadAsTheUnitWritesIt() {
        // Gallons and the first product come from one page; the second and third, and the names, from another.
        let one = Data("gallons=12.44&chemical=38.04".utf8)
        XCTAssertEqual(UnitLink.totals(from: one, ext: nil), UnitTotals(gallons: 12.44, products: [UnitProduct(line: 1, name: "", ounces: 38.04)]))
        let named = Data(#"{"cal":0,"mix2":0.000,"mix3":0.000,"oz1":38.04,"oz2":0.00,"oz3":0.00,"n1":"BTI","n2":"","n3":""}"#.utf8)
        XCTAssertEqual(UnitLink.totals(from: one, ext: named), UnitTotals(gallons: 12.44, products: [UnitProduct(line: 1, name: "BTI", ounces: 38.04)]),
                       "a product with no mix set is not shown, as on the unit's own card")
        let three = Data(#"{"mix2":0.500,"mix3":0.250,"oz1":38.04,"oz2":6.22,"oz3":3.11,"n1":"BTI","n2":"Altosid","n3":""}"#.utf8)
        XCTAssertEqual(UnitLink.totals(from: one, ext: three),
                       UnitTotals(gallons: 12.44, products: [UnitProduct(line: 1, name: "BTI", ounces: 38.04), UnitProduct(line: 2, name: "Altosid", ounces: 6.22), UnitProduct(line: 3, name: "", ounces: 3.11)]))
        let third = Data(#"{"mix2":0,"mix3":0.250,"oz2":9.99,"oz3":3.11,"n1":"","n2":"x","n3":"Oil"}"#.utf8)
        XCTAssertEqual(UnitLink.totals(from: one, ext: third)?.products.map { $0.line }, [1, 3], "the third without the second")
        XCTAssertEqual(UnitLink.totals(from: Data("gallons=0.00&chemical=0.00\n".utf8), ext: nil)?.gallons, 0, "just reset")
        XCTAssertEqual(UnitLink.totals(from: one, ext: Data("<html>".utf8))?.products.count, 1, "the second page unreadable: gallons and the first product still show")
        // Not that: nothing is shown, rather than a made-up number.
        XCTAssertNil(UnitLink.totals(from: Data("gallons=12.34".utf8), ext: three))
        XCTAssertNil(UnitLink.totals(from: Data("gallons=abc&chemical=5".utf8), ext: nil))
        XCTAssertNil(UnitLink.totals(from: Data("gallons=-1&chemical=5".utf8), ext: nil))
        XCTAssertNil(UnitLink.totals(from: Data("gallons=nan&chemical=5".utf8), ext: nil))
        XCTAssertNil(UnitLink.totals(from: Data("<html>".utf8), ext: nil))
    }

    func testTheFlowEstimateReadsAsOnTheUnitsOwnCard() throws {
        // A tech copies these numbers into another system: the same words and the same two decimals as the unit shows.
        let totals = try XCTUnwrap(UnitLink.totals(from: Data("gallons=12.44&chemical=38.04".utf8),
                                                   ext: Data(#"{"mix2":0.5,"mix3":0,"oz2":6.2,"n1":"BTI","n2":""}"#.utf8)))
        XCTAssertEqual(UnitStrip.totalsLines(totals).map { $0.label + " " + $0.amount }, ["Gallons 12.44", "Chem 1 (BTI) 38.04 oz", "Chem 2 6.20 oz"])
        XCTAssertEqual(UnitStrip.totalsWords(totals), "12.44 gal \u{00B7} Chem 1 (BTI) 38.04 oz \u{00B7} Chem 2 6.20 oz")
        XCTAssertEqual(UnitStrip.totalsWords(UnitTotals(gallons: 0, products: [UnitProduct(line: 1, name: "", ounces: 0)])), "0.00 gal \u{00B7} Chem 1 0.00 oz")
    }

    func testTheOnlyThingTheAppTellsAUnitIsToResetItsCounter() {
        XCTAssertEqual(UnitLink.resetCommand, "RESET_TOTALS", "the unit's own Reset Totals button sends exactly this")
    }

    func testTheUnitsPageOnlyEverShowsTheUnit() {
        let unit = "http://192.168.4.1"
        XCTAssertTrue(UnitWeb.isUnits(URL(string: "http://192.168.4.1/"), unit: unit))
        XCTAssertTrue(UnitWeb.isUnits(URL(string: "http://192.168.4.1/cmd?relay=1"), unit: unit))
        XCTAssertTrue(UnitWeb.isUnits(URL(string: "http://192.168.4.1:80/get_totals"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnits(URL(string: "https://192.168.4.1/"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnits(URL(string: "http://192.168.4.2/"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnits(URL(string: "http://example.com/"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnits(URL(string: "http://192.168.4.1:8080/"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnits(nil, unit: unit))
    }

    func testAFileTheUnitsPageMadeIsTakenAndNobodyElses() {
        let unit = "http://192.168.4.1"
        XCTAssertTrue(UnitWeb.isUnitsOwnFile(URL(string: "blob:http://192.168.4.1/0f6a2c1e-1111-2222-3333-444455556666"), unit: unit), "the Job Sheet's picture")
        XCTAssertFalse(UnitWeb.isUnitsOwnFile(URL(string: "blob:http://192.168.4.2/0f6a2c1e"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnitsOwnFile(URL(string: "blob:https://example.com/0f6a2c1e"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnitsOwnFile(URL(string: "http://192.168.4.1/logs/all"), unit: unit), "a plain address is not a made file")
        XCTAssertFalse(UnitWeb.isUnitsOwnFile(URL(string: "data:text/plain,hello"), unit: unit))
        XCTAssertFalse(UnitWeb.isUnitsOwnFile(nil, unit: unit))
        XCTAssertFalse(UnitWeb.isUnits(URL(string: "blob:http://192.168.4.1/0f6a2c1e"), unit: unit), "and it is never OPENED as a page")
    }

    func testWhatTheUnitSaysToSaveIsSavedNotShown() {
        XCTAssertTrue(UnitWeb.isFile(disposition: "attachment; filename=\"MADx-logs_HEN-0000.csv\"", canShow: true), "the log file: a web view can draw a csv, and must not")
        XCTAssertTrue(UnitWeb.isFile(disposition: " Attachment", canShow: true))
        XCTAssertFalse(UnitWeb.isFile(disposition: nil, canShow: true), "the unit's own pages are shown")
        XCTAssertFalse(UnitWeb.isFile(disposition: "inline", canShow: true))
        XCTAssertTrue(UnitWeb.isFile(disposition: nil, canShow: false), "what cannot be shown is saved")
    }

    func testAPageLoadThatBecameAFileIsNotThePageFailingToOpen() {
        XCTAssertTrue(UnitWeb.isNoTrouble(NSError(domain: "WebKitErrorDomain", code: 102)), "the load stopped because the answer was a file")
        XCTAssertTrue(UnitWeb.isNoTrouble(NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled)))
        XCTAssertFalse(UnitWeb.isNoTrouble(NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)), "the unit not answering IS trouble")
        XCTAssertFalse(UnitWeb.isNoTrouble(NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost)))
        XCTAssertFalse(UnitWeb.isNoTrouble(NSError(domain: "WebKitErrorDomain", code: 101)))
    }

    func testTheFobsAndRelayModulesUpdatePagesAreKnownAndNothingElseIs() {
        let unit = "http://192.168.4.1"
        XCTAssertTrue(UnitWeb.isPartsUpdate(URL(string: "http://192.168.4.2/update"), unit: unit), "the relay module")
        XCTAssertTrue(UnitWeb.isPartsUpdate(URL(string: "http://192.168.4.3/update"), unit: unit), "the fob")
        XCTAssertFalse(UnitWeb.isUnits(URL(string: "http://192.168.4.2/update"), unit: unit), "known, and still never opened in the app")
        XCTAssertFalse(UnitWeb.isPartsUpdate(URL(string: "http://192.168.4.1/update"), unit: unit), "the unit's own update page opens in the app")
        XCTAssertFalse(UnitWeb.isPartsUpdate(URL(string: "http://192.168.4.4/update"), unit: unit))
        XCTAssertFalse(UnitWeb.isPartsUpdate(URL(string: "http://192.168.5.2/update"), unit: unit), "another network")
        XCTAssertFalse(UnitWeb.isPartsUpdate(URL(string: "http://192.168.4.2/"), unit: unit))
        XCTAssertFalse(UnitWeb.isPartsUpdate(URL(string: "http://192.168.4.2/update?to=http://example.com"), unit: unit))
        XCTAssertFalse(UnitWeb.isPartsUpdate(URL(string: "https://192.168.4.2/update"), unit: unit))
        XCTAssertFalse(UnitWeb.isPartsUpdate(URL(string: "http://example.com/update"), unit: unit))
        XCTAssertFalse(UnitWeb.isPartsUpdate(nil, unit: unit))
        XCTAssertTrue(UnitWeb.partsWords.contains("Safari"))
    }

    func testAFileIsSavedUnderTheUnitsNameAndNeverAsAPath() {
        XCTAssertEqual(UnitWeb.fileName("MADx-logs_HEN-0000_2026-12-29.csv"), "MADx-logs_HEN-0000_2026-12-29.csv")
        XCTAssertEqual(UnitWeb.fileName("../../Library/x.csv"), "Library-x.csv")
        XCTAssertEqual(UnitWeb.fileName("job sheet.png"), "job-sheet.png")
        XCTAssertEqual(UnitWeb.fileName(""), "MADx-file")
        XCTAssertEqual(UnitWeb.fileName("..."), "MADx-file")
        XCTAssertFalse(UnitWeb.fileName("a/b\\c").contains("/"))
    }

    func testTheUnitSaysWhenAValveIsOpen() {
        XCTAssertTrue(UnitLink.valveOpen(from: Data(#"{"days":3,"busy":1,"last":0}"#.utf8)))
        XCTAssertFalse(UnitLink.valveOpen(from: Data(#"{"days":3,"busy":0,"last":0}"#.utf8)))
        XCTAssertFalse(UnitLink.valveOpen(from: Data("not an answer".utf8)), "not known is not open: the unit itself still refuses")
    }

    func testAFileTheHubSavedAndIsHoldingIsNotSentAgain() throws {
        let newUnit: [String: Any] = ["ok": false, "code": "held_new_unit", "color": "amber", "message": "New unit. Saved, waiting to be added."]
        XCTAssertEqual(try door(newUnit), .delivered(color: "amber", words: "New unit. Saved, waiting to be added.", pass: nil, dot: nil))
        let cannotRead: [String: Any] = ["ok": false, "code": "held_cannot_read", "color": "amber", "message": "Saved. The Hub needs an update before it can read this file."]
        XCTAssertEqual(try door(cannotRead), .delivered(color: "amber", words: "Saved. The Hub needs an update before it can read this file.", pass: nil, dot: nil))
    }

    func testAFileTheHubWillNeverTakeIsNotSentAgain() throws {
        let notComplete: [String: Any] = ["ok": false, "code": "not_complete", "color": "red", "message": "File is not complete. Download it again."]
        XCTAssertEqual(try door(notComplete), .refused(words: "File is not complete. Download it again."))
        let notMadx: [String: Any] = ["ok": false, "code": "not_madx", "color": "red", "message": "Not a MADx log file."]
        XCTAssertEqual(try door(notMadx), .refused(words: "Not a MADx log file."))
    }

    func testAnythingElseIsKeptAndTriedAgain() throws {
        let tooMany: [String: Any] = ["ok": false, "code": "too_many", "color": "red", "message": "Too many uploads. Try again in an hour."]
        XCTAssertEqual(try door(tooMany), .later(words: "Too many uploads. Try again in an hour."))
        let hubError: [String: Any] = ["ok": false, "code": "hub_error", "color": "red", "message": "Hub is not answering. Try again later."]
        XCTAssertEqual(try door(hubError, status: 500), .later(words: "Hub is not answering. Try again later."))
        XCTAssertEqual(HubUpload.read(status: 502, data: Data("<html>Bad gateway</html>".utf8)), .later(words: "Hub is not answering. It will try again."))
        // An answer that says ok but is not the receipt the app knows: the copy is NOT removed.
        let odd: [String: Any] = ["ok": true, "code": "something_new"]
        XCTAssertEqual(try door(odd), .later(words: "Hub is not answering. It will try again."))
    }

    // MARK: - Kept on the iPad

    func testALogIsKeptExactlyAsItCameUntilItIsRemoved() throws {
        let outbox = Outbox(shelf: "test-" + UUID().uuidString)
        defer { outbox.empty() }
        XCTAssertEqual(outbox.list(), [])
        let first = try XCTUnwrap(outbox.add(file: file(), head: head, rows: 3, now: Date(timeIntervalSince1970: 1000)))
        let second = try XCTUnwrap(outbox.add(file: Data("another".utf8), head: head, rows: 0, now: Date(timeIntervalSince1970: 500)))
        XCTAssertEqual(outbox.list().map { $0.id }, [second.id, first.id], "oldest first")
        XCTAssertEqual(outbox.file(first.id), file(), "byte for byte")
        XCTAssertEqual(first.serial, "A0B1C2D3E4F5")
        XCTAssertEqual(first.bytes, file().count)

        var tried = first
        tried.tries = 2; tried.said = "No signal. It will send when there is signal."
        XCTAssertTrue(outbox.save(tried))
        XCTAssertEqual(outbox.list().last, tried)
        XCTAssertEqual(outbox.file(first.id), file(), "a new note does not touch the log")

        outbox.remove(first.id)
        XCTAssertEqual(outbox.list().map { $0.id }, [second.id])
        XCTAssertNil(outbox.file(first.id))
    }

    func testTwoHubsNeverShareAShelf() throws {
        let practice = Outbox(shelf: "test-a-" + UUID().uuidString), live = Outbox(shelf: "test-b-" + UUID().uuidString)
        defer { practice.empty(); live.empty() }
        _ = try XCTUnwrap(practice.add(file: file(), head: head, rows: 3, now: Date()))
        XCTAssertEqual(practice.list().count, 1)
        XCTAssertEqual(live.list().count, 0)
    }

    // MARK: - The words on the strip

    func testTheStripsOtherWords() {
        let unit = UnitIdentity(serial: "A0B1C2D3E4F5", name: "HEN made up", version: "v1.0.8-c3-hen")
        XCTAssertTrue(UnitStore.isMine(unit, mine: ["a0b1c2d3e4f5 "]))
        XCTAssertFalse(UnitStore.isMine(unit, mine: ["FFFFFFFFFFFF"]))
        XCTAssertFalse(UnitStore.isMine(unit, mine: []))
        XCTAssertEqual(UnitStrip.unitDetail(unit, mine: ["A0B1C2D3E4F5"]), "one of your units")
        XCTAssertEqual(UnitStrip.unitDetail(unit, mine: []), "NOT one of your units today")
    }

}
