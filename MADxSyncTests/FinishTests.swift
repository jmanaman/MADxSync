//
//  FinishTests.swift
//  MADxSyncTests
//
//  "FINISH MY TAPS" AND THE STORM DRAIN TOOL (App 13): reading the Hub's list, the
//  days, every word on the screen, and when a Save can be pressed. The same rules
//  and words as the field page (js/fieldPage.js, showFinish and _drainBox).
//
//  Nothing here draws a screen or talks to anything. Names, ids and products are made up.
//
//  Added Dec 24 2026 with App 13.
//

import XCTest
import Foundation
import CoreLocation
@testable import MADxSync

@MainActor
final class FinishTests: XCTestCase {

    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        return c
    }
    private func at(_ text: String) -> Date { Date(timeIntervalSince1970: (Answers.ms(text) ?? 0) / 1000) }
    private var noon: Date { at("2026-12-24T12:00:00Z") }
    private func left(_ n: Int, kind: String = "polygon", tap: String = "treated", at when: String = "2026-12-24T10:05:00+00:00") -> LeftTap {
        LeftTap(id: "id-\(n)", kind: kind, source: "S-\(n)", tap: tap, at: when)
    }
    private let products = [HubProduct(id: "p-1", label: "Made-up Briquet", unit: "briq"), HubProduct(id: "p-2", label: "Made-up Liquid", unit: "fl oz"),
                            HubProduct(id: "p-3", label: "Made-up Odd", unit: "barrel")]

    // MARK: - Reading the Hub

    func testTheHubsListIsReadAsItCame() throws {
        let sent: [[String: Any]] = [["id": "AAAA-1", "kind": "sd", "source": "SD-1", "tap": "treated", "at": "2026-12-24T10:05:00+00:00"],
                                     ["id": "bbbb-2", "kind": "polygon", "source": "F-12", "tap": "observed", "at": "2026-12-23T09:00:00+00:00"],
                                     ["id": "cccc-3", "kind": "polygon"]]
        let list = try XCTUnwrap(Finish.list(try JSONSerialization.data(withJSONObject: sent)))
        XCTAssertEqual(list, [LeftTap(id: "aaaa-1", kind: "sd", source: "SD-1", tap: "treated", at: "2026-12-24T10:05:00+00:00"),
                              LeftTap(id: "bbbb-2", kind: "polygon", source: "F-12", tap: "observed", at: "2026-12-23T09:00:00+00:00")],
                       "in the Hub's order (newest first); a line that is not a tap is left out")
        XCTAssertEqual(Finish.list(Data("[]".utf8)), [])
        XCTAssertNil(Finish.list(Data("{\"message\":\"no\"}".utf8)), "not a list: the list on the screen stays as it was")
        XCTAssertNil(Finish.list(Data("oops".utf8)))
    }

    func testTheProductsAreReadAsTheOfficeListedThem() throws {
        let sent: [[String: Any]] = [["id": "p-1", "label": "Made-up Briquet", "unit": "briq"], ["id": "p-2", "label": "Made-up Liquid"], ["label": "no id"]]
        let list = try XCTUnwrap(Finish.products(try JSONSerialization.data(withJSONObject: sent)))
        XCTAssertEqual(list, [HubProduct(id: "p-1", label: "Made-up Briquet", unit: "briq"), HubProduct(id: "p-2", label: "Made-up Liquid", unit: "")])
        XCTAssertEqual(Finish.products(Data("[]".utf8)), [], "the office has listed none: that is an answer")
        XCTAssertNil(Finish.products(Data("{}".utf8)))
    }

    // MARK: - The button on the map

    func testTheButtonSaysHowManyAndTurnsRedAfterADay() {
        XCTAssertEqual(Finish.leftWords(1), "1 tap not finished")
        XCTAssertEqual(Finish.leftWords(14), "14 taps not finished")
        XCTAssertFalse(Finish.isLate(left(1, at: "2026-12-23T12:30:00+00:00"), now: noon))
        XCTAssertTrue(Finish.isLate(left(1, at: "2026-12-23T11:30:00+00:00"), now: noon), "more than a day old")
        XCTAssertFalse(Finish.isLate(left(1, at: "not a time"), now: noon))
    }

    // MARK: - The list

    func testOnlyAStormDrainTappedTreatedGoesInADaysBox() {
        XCTAssertTrue(Finish.isDrain(left(1, kind: "sd")))
        XCTAssertFalse(Finish.isDrain(left(1, kind: "sd", tap: "observed")), "an observed drain is a plain row: nothing went in it")
        XCTAssertFalse(Finish.isDrain(left(1, kind: "ps")))
        XCTAssertFalse(Finish.isDrain(left(1)))
    }

    func testTheDaysWords() {
        XCTAssertEqual(Finish.dayWords("2026-12-24T00:10:00+00:00", now: noon, calendar: utc), "Today")
        XCTAssertEqual(Finish.dayWords("2026-12-23T23:50:00+00:00", now: noon, calendar: utc), "Yesterday")
        XCTAssertEqual(Finish.dayWords("2026-12-22T10:00:00+00:00", now: noon, calendar: utc), "Tue, Dec 22")
        XCTAssertEqual(Finish.timeWords("2026-12-24T10:05:00+00:00", calendar: utc), "10:05 AM")
        XCTAssertEqual(Finish.timeWords("2026-12-24T15:40:00.000Z", calendar: utc), "3:40 PM")
    }

    func testTheListIsShownADayAtATimeInTheHubsOrder() {
        let list = [left(1), left(2, at: "2026-12-24T08:00:00+00:00"), left(3, at: "2026-12-23T09:00:00+00:00"), left(4, at: "2026-12-20T09:00:00+00:00"), left(5, at: "2026-12-23T07:00:00+00:00")]
        let days = Finish.days(list, now: noon, calendar: utc)
        XCTAssertEqual(days.map { $0.day }, ["Today", "Yesterday", "Sun, Dec 20"])
        XCTAssertEqual(days.map { $0.taps.map { $0.id } }, [["id-1", "id-2"], ["id-3", "id-5"], ["id-4"]])
        XCTAssertTrue(Finish.days([], now: noon, calendar: utc).isEmpty)
    }

    func testTheWordsOfAPlainRow() {
        XCTAssertEqual(Finish.rowWords(one: "Field", left(1), calendar: utc), "Field \u{00B7} tapped Treated \u{00B7} 10:05 AM")
        XCTAssertEqual(Finish.rowWords(one: "Ditch", left(1, kind: "polyline", tap: "observed"), calendar: utc), "Ditch \u{00B7} tapped Observed \u{00B7} 10:05 AM")
        XCTAssertEqual(Finish.yesWords(left(1)), "I treated it")
        XCTAssertEqual(Finish.yesWords(left(1, tap: "observed")), "I observed it", "what he tapped is what he says")
        XCTAssertEqual(Finish.mistakeWords, "Mistake")
        XCTAssertEqual(Finish.title, "Finish my taps")
        XCTAssertEqual(Finish.allMistakesWords(14), "All 14 were mistakes")
        XCTAssertTrue(Finish.introWords(1).hasPrefix("1 tap nothing has answered yet."))
        XCTAssertTrue(Finish.introWords(3).hasPrefix("3 taps nothing has answered yet."))
    }

    func testNothingIsSavedUntilHeHasAnsweredOne() {
        XCTAssertEqual(Finish.saveWords(0).words, "Answer one to save")
        XCTAssertFalse(Finish.saveWords(0).works)
        XCTAssertEqual(Finish.saveWords(1).words, "Save 1 answer")
        XCTAssertTrue(Finish.saveWords(1).works)
        XCTAssertEqual(Finish.saveWords(5).words, "Save 5 answers")
        XCTAssertEqual(Finish.notSavedWords(asked: 5, gone: 5), "")
        XCTAssertEqual(Finish.notSavedWords(asked: 5, gone: 2), "No signal: 3 not saved. Nothing is lost. Tap Save again.")
    }

    // MARK: - A day's storm drains

    func testWhatHePutInABoxIsReadyOnlyWhenEveryLineIsWhole() {
        XCTAssertEqual(Finish.drainAnswer([DrainRow()]), .notYet("Pick a product to save"))
        XCTAssertEqual(Finish.drainAnswer([DrainRow(product: "p-1", amount: "", unit: "briq")]), .notYet("Say how much to save"))
        for bad in ["0", "-1", "abc", "  ", "1e999"] {
            XCTAssertEqual(Finish.drainAnswer([DrainRow(product: "p-1", amount: bad, unit: "briq")]), .notYet("Say how much to save"), bad)
        }
        XCTAssertEqual(Finish.drainAnswer([DrainRow(product: "p-1", amount: "1", unit: "")]), .notYet("Pick the unit to save"))
        XCTAssertEqual(Finish.drainAnswer([DrainRow(product: "p-1", amount: "1", unit: "briq"), DrainRow(product: "p-1", amount: "2", unit: "briq")]),
                       .notYet("The same product is there twice"))
        XCTAssertEqual(Finish.drainAnswer([DrainRow(product: "p-1", amount: "1", unit: "briq"), DrainRow()]), .notYet("Pick a product to save"),
                       "a second line he added and left empty holds the Save")
        XCTAssertEqual(Finish.drainAnswer([DrainRow(product: "p-1", amount: " 1 ", unit: "briq"), DrainRow(product: "p-2", amount: "0.5", unit: "fl oz")]),
                       .ready([DrainDose(product: "p-1", amount: 1, unit: "briq"), DrainDose(product: "p-2", amount: 0.5, unit: "fl oz")]))
        XCTAssertEqual(Finish.drainAnswer([DrainRow(product: "p-2", amount: "0,5", unit: "fl oz")]), .ready([DrainDose(product: "p-2", amount: 0.5, unit: "fl oz")]),
                       "a comma typed for the point is read as the point")
    }

    func testADoseAsTheHubsDoorTakesIt() throws {
        let wire = DrainDose(product: "p-1", amount: 1.5, unit: "briq").wire
        XCTAssertEqual(Set(wire.keys), ["product", "amount", "unit"])
        XCTAssertEqual(wire["product"] as? String, "p-1")
        XCTAssertEqual(wire["amount"] as? Double, 1.5)
        XCTAssertEqual(wire["unit"] as? String, "briq")
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: ["p_ids": ["id-1"], "p_what": [wire]]))
    }

    func testPickingAProductSetsTheUnitTheOfficeCountsItIn() {
        XCTAssertEqual(Finish.picked(DrainRow(), product: "p-1", from: products), DrainRow(product: "p-1", amount: "", unit: "briq"))
        XCTAssertEqual(Finish.picked(DrainRow(product: "p-1", amount: "2", unit: "briq"), product: "p-2", from: products), DrainRow(product: "p-2", amount: "2", unit: "fl oz"),
                       "what he typed stays; the unit follows the product")
        XCTAssertEqual(Finish.picked(DrainRow(product: "p-1", amount: "2", unit: "briq"), product: "p-3", from: products).unit, "briq",
                       "a unit that is not one a tech can pick is not put in the box")
        XCTAssertEqual(Finish.picked(DrainRow(product: "p-1", amount: "2", unit: "briq"), product: "", from: products), DrainRow(product: "", amount: "2", unit: "briq"))
    }

    func testTheUnitsAreTheHubsOwnList() {
        // The Hub's js/units.js (MadxUnits.LIST), which the database holds too. Change one, change all.
        XCTAssertEqual(Finish.units, ["fl oz", "oz", "gal", "lb", "grams", "mL", "L", "each", "pouch", "briq", "packet", "tablet"])
        XCTAssertEqual(Finish.drainMost, 4)
    }

    func testTheSaveButtonOfADaysBox() {
        let ready = DrainAnswer.ready([DrainDose(product: "p-1", amount: 1, unit: "briq")])
        let not = DrainAnswer.notYet("Say how much to save")
        var save = Finish.drainSave(keep: 14, out: 0, answer: ready, products: 3)
        XCTAssertEqual(save.words, "Save 14 treated")
        XCTAssertTrue(save.works)
        save = Finish.drainSave(keep: 12, out: 2, answer: ready, products: 3)
        XCTAssertEqual(save.words, "Save 12 treated and 2 mistakes")
        save = Finish.drainSave(keep: 13, out: 1, answer: ready, products: 3)
        XCTAssertEqual(save.words, "Save 13 treated and 1 mistake")
        // What is missing is said ON the button, and it does not work.
        save = Finish.drainSave(keep: 14, out: 0, answer: not, products: 3)
        XCTAssertEqual(save.words, "Say how much to save")
        XCTAssertFalse(save.works)
        // Every drain marked a mistake: there is nothing to say a product for, and it can be saved at once.
        save = Finish.drainSave(keep: 0, out: 14, answer: not, products: nil)
        XCTAssertEqual(save.words, "Save 14 mistakes")
        XCTAssertTrue(save.works)
        XCTAssertEqual(Finish.drainSave(keep: 0, out: 1, answer: not, products: 0).words, "Save 1 mistake")
        // No products known, or none listed: nothing can be saved as treated.
        for none in [nil, 0] as [Int?] {
            save = Finish.drainSave(keep: 14, out: 0, answer: ready, products: none)
            XCTAssertEqual(save.words, "No products to pick from")
            XCTAssertFalse(save.works)
        }
    }

    func testTheWordsOfADaysBox() {
        XCTAssertEqual(Finish.drainHead(many: "Storm drains", 14), "Storm drains: 14 tapped Treated")
        XCTAssertEqual(Finish.drainQuestion(day: "Today", asking: true), "Today. One answer for all of them: what went in EACH one?")
        XCTAssertEqual(Finish.drainQuestion(day: "Today", asking: false), "Today.")
        XCTAssertEqual(Finish.removedWords(out: 0, keep: 14), "")
        XCTAssertEqual(Finish.removedWords(out: 1, keep: 13), "1 removed as a mistake. 13 will be saved as treated.")
        XCTAssertEqual(Finish.removedWords(out: 2, keep: 12), "2 removed as mistakes. 12 will be saved as treated.")
        XCTAssertEqual(Finish.productLabel(0), "Product")
        XCTAssertEqual(Finish.productLabel(1), "Product 2")
        XCTAssertEqual(Finish.undoWords, "Undo")
        XCTAssertEqual(Finish.savingWords(done: 200, of: 340), "Saving... 200 of 340")
    }

    func testAfterABoxIsSaved() {
        XCTAssertEqual(Finish.drainNote(asked: 14, gone: 14, refused: ""), "")
        XCTAssertEqual(Finish.drainNote(asked: 14, gone: 10, refused: ""), "No signal: 4 not saved. Nothing is lost, and what you typed is still here. Tap Save again.")
        XCTAssertEqual(Finish.drainNote(asked: 14, gone: 0, refused: "field_drains_done: that product is not one of this district's."),
                       "The Hub would not take that: field_drains_done: that product is not one of this district's.")
    }

    // MARK: - A day's drains on the map (App 14)

    private func drain(_ n: Int, source: String) -> LeftTap {
        LeftTap(id: "id-\(n)", kind: "sd", source: source, tap: "treated", at: "2026-12-24T10:05:00+00:00")
    }

    func testATapOnADrainTakesItOutAndATapAgainPutsItBack() {
        // Two taps on one drain (he tapped it twice that day), and one on another.
        let day = [drain(1, source: "SD-1"), drain(2, source: "sd-1"), drain(3, source: "SD-2")]
        var said = Finish.flip([:], day, kind: "sd", source: "SD-1")
        XCTAssertEqual(said, ["id-1": false, "id-2": false], "every tap of that day on that drain, whatever the letter case")
        said = Finish.flip(said, day, kind: "sd", source: "SD-2")
        XCTAssertEqual(said, ["id-1": false, "id-2": false, "id-3": false])
        said = Finish.flip(said, day, kind: "sd", source: "sd-1")
        XCTAssertEqual(said, ["id-3": false], "tapped again: back in the answer")
        // A tap on anything that is not one of the day's drains changes nothing.
        XCTAssertEqual(Finish.flip(said, day, kind: "sd", source: "SD-9"), said)
        XCTAssertEqual(Finish.flip(said, day, kind: "polygon", source: "SD-1"), said, "a field with the same id is not that drain")
        XCTAssertEqual(Finish.flip(said, [], kind: "sd", source: "SD-1"), said)
    }

    func testTheWordsOverTheMap() {
        let day = [drain(1, source: "SD-1"), drain(2, source: "SD-2"), drain(3, source: "SD-3")]
        XCTAssertEqual(Finish.overWords(day, [:], onMap: 3), "3 of 3 will be saved. Tap one to remove it. Tap it again to undo.")
        XCTAssertEqual(Finish.overWords(day, ["id-2": false], onMap: 3), "2 of 3 will be saved. 1 removed. Tap one to remove it. Tap it again to undo.")
        XCTAssertEqual(Finish.overWords(day, ["id-2": false], onMap: 2), "2 of 3 will be saved. 1 removed. Tap one to remove it. Tap it again to undo. Some are not on this map.")
        // Two taps on one drain are one drain on the map.
        XCTAssertEqual(Finish.overWords([drain(1, source: "SD-1"), drain(2, source: "sd-1")], [:], onMap: 1), "2 of 2 will be saved. Tap one to remove it. Tap it again to undo.")
        XCTAssertEqual(Finish.seeWords, "See them on the map")
        XCTAssertEqual(Finish.backWords, "Back to the answer")
    }

    private func picture() -> MapPicture {
        let spot = CLLocationCoordinate2D(latitude: 40, longitude: -100)
        let sources = [MapSource(n: 0, kind: "polygon", id: "SD-1", color: "#00ff88", areas: [], lines: [], point: nil),
                       MapSource(n: 1, kind: "sd", id: "SD-1", color: "#ff40ff", areas: [], lines: [], point: spot),
                       MapSource(n: 2, kind: "sd", id: "SD-2", color: "#ff0000", areas: [], lines: [], point: spot),
                       MapSource(n: 3, kind: "sd", id: "SD-3", color: "#9ca3af", areas: [], lines: [], point: spot),
                       MapSource(n: 4, kind: "ps", id: "SD-2", color: "#ffff00", areas: [], lines: [], point: spot)]
        return MapPicture(district: "Made-up District", office: false, sources: sources, border: [], many: [:], showFrom: [:], meZoom: 16,
                          pickedColor: "#00d9ff", borderColor: "#00d9ff", fieldOutline: "#ffffff", fillOpacity: 0.5, tappedColor: "#ff40ff")
    }

    func testTheDaysDrainsStandOutOnTheMapAndTheOnesTakenOutAreHollow() {
        let day = [drain(1, source: "sd-1"), drain(2, source: "SD-2")]
        let over = Finish.overList(day, ["id-2": false])
        XCTAssertEqual(over, ["sd-1": false, "sd-2": true])
        let shown = Finish.dressOver(picture(), over)
        XCTAssertEqual(shown.sources.map { $0.color }, ["#00ff88", "#ff40ff", "#14181f~", "#9ca3af", "#ffff00"],
                       "in the answer: the tapped colour. Taken out: hollow, ringed dark. Not one of the day's drains (or not a drain at all): as it was")
        XCTAssertTrue(TapLook.waits(shown.sources[2].color), "drawn hollow")
        XCTAssertEqual(shown.always, [1, 2], "the day's drains are on the map, and can be tapped, at every zoom")
        // Not looking over anything: the picture is untouched.
        XCTAssertEqual(Finish.dressOver(picture(), nil).sources.map { $0.color }, picture().sources.map { $0.color })
        XCTAssertTrue(Finish.dressOver(picture(), nil).always.isEmpty)
        XCTAssertTrue(Finish.dressOver(picture(), [:]).always.isEmpty)
    }

    // MARK: - Sending

    func testIdsGoInBunchesTheHubTakes() {
        let ids = (0..<450).map { "id-\($0)" }
        let bunches = Finish.bunches(ids)
        XCTAssertEqual(bunches.map { $0.count }, [200, 200, 50])
        XCTAssertEqual(bunches.flatMap { $0 }, ids, "every id, once, in order")
        XCTAssertEqual(Finish.bunches([]), [])
        XCTAssertEqual(Finish.bunches(["a", "b", "c"], of: 2), [["a", "b"], ["c"]])
    }
}
