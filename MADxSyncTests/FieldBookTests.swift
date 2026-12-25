//
//  FieldBookTests.swift
//  MADxSyncTests
//
//  THE MAP RULES GIVE THE RIGHT ANSWERS INSIDE THE APP.
//
//  A made-up district (positions near 40,-100, made-up names) is handed to
//  Field/FieldBook.swift the way the Hub's doors would hand it over, and the
//  colours, shapes and card words are checked.
//
//  The card's words are held to what the Hub's field page said for the same
//  sources on Dec 23 2026 (the bridge file writes them: see fieldBridge.js.txt).
//
//  Added Dec 23 2026 with App 3.
//

import XCTest
import Foundation
import CoreLocation
@testable import MADxSync

@MainActor
final class FieldBookTests: XCTestCase {

    // The Hub's own colours (js/config.js).
    private let fresh = "#00ff88", recent = "#ffff00", aging = "#ffa500", overdue = "#ff4444", never = "#ff0000", pushedOff = "#888888"

    /// Noon, this many days back on the calendar. (The Hub counts days from midnight to midnight, so a test that
    /// counted hours would read differently in the small hours of the morning.)
    private func daysAgo(_ n: Int) -> Date {
        let calendar = Calendar.current
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        return calendar.date(byAdding: .day, value: -n, to: noon) ?? noon
    }
    private func iso(_ when: Date) -> String { ISO8601DateFormatter().string(from: when) }
    private func square(_ lat: Double, _ lon: Double, _ d: Double) -> [String: Any] {
        let ring: [[Double]] = [[lon, lat], [lon + d, lat], [lon + d, lat + d], [lon, lat + d], [lon, lat]]
        return ["type": "Polygon", "coordinates": [ring]]
    }
    private func lineShape(_ points: [[Double]]) -> [String: Any] {
        ["type": "LineString", "coordinates": points]
    }
    private func text(_ made: Any) throws -> String {
        String(data: try JSONSerialization.data(withJSONObject: made), encoding: .utf8) ?? ""
    }

    private func status(last: [[String: Any]]? = nil) throws -> String {
        let words: [String: [String: String]] = ["polygon": ["one": "Field", "many": "Fields"], "polyline": ["one": "Ditch", "many": "Ditches"],
                                                 "ps": ["one": "Point site", "many": "Point sites"], "sd": ["one": "Storm drain", "many": "Storm drains"]]
        let district: [String: Any] = ["name": "Made-up District", "source_words": words, "drain_cycle_days": 30]
        let usual: [[String: Any]] = [
            ["id": "F-11", "at": iso(daysAgo(1)), "how": "truck"],
            ["id": "F-12", "at": iso(daysAgo(16)), "how": "dot"],
            ["id": "D-1", "at": iso(daysAgo(6)), "how": "phone", "observed": true],
            ["id": "SD-1", "at": iso(daysAgo(20)), "how": "app"]
        ]
        let cycles: [[String: Any]] = [["t": "polygon", "id": "F-12", "days": 14], ["t": "pointsite", "id": "P-1", "days": 9999]]
        let top: [String: Any] = ["stamp": "s1", "office": false, "district": district, "cycles": cycles, "last": last ?? usual]
        return try text(top)
    }

    private func kinds() throws -> String {
        let fields: [[String: Any]] = [
            ["id": "F-11", "name": "Field 11", "acres": 12.34, "g": square(40, -100, 0.01), "habitat": "Pasture", "priority": "High"],
            ["id": "F-12", "name": "Field 12", "acres": 1, "g": square(40.02, -100, 0.01), "description": " north gate ", "access_desc": "key 4", "comments": "dog"],
            // A field stored as a line that closes on itself: it is still drawn as a field.
            ["id": "F-13", "name": "", "g": lineShape([[-100.1, 40], [-100.09, 40], [-100.09, 40.01], [-100.1, 40]])],
            // No shape at all: left off the map.
            ["id": "F-BAD", "name": "no shape", "g": NSNull()]
        ]
        let ditches: [[String: Any]] = [["id": "D-1", "name": "North ditch", "length_ft": 1234.6, "g": lineShape([[-100, 40.05], [-99.99, 40.06]])]]
        let sites: [[String: Any]] = [["id": "P-1", "name": "Pump", "lat": 40.03, "lon": -100.03], ["id": "P-2", "name": "-", "lat": 40.04, "lon": -100.03]]
        // The second drain has no place (0, 0): left off the map.
        let drains: [[String: Any]] = [["id": "SD-1", "name": "Drain 1", "lat": 40.05, "lon": -100.03, "type": "Curb", "jurisdiction": "City"], ["id": "SD-2", "lat": 0, "lon": 0]]
        let border: [[String: Any]] = [["id": "b", "g": square(39.9, -100.2, 0.4)]]
        let top: [String: Any] = ["polygon": fields, "polyline": ditches, "ps": sites, "sd": drains, "boundary": border]
        return try text(top)
    }

    private func cardWords(_ book: FieldBook, _ n: Int) throws -> [String] {
        try book.card(n).map { ($0.label.isEmpty ? "" : $0.label + ": ") + $0.text }
    }

    func testEverySourceWithAShapeIsDrawnInTheHubsColour() throws {
        let book = try FieldBook()
        let p = try book.put(statusText: status(), kindsText: kinds())
        XCTAssertEqual(p.district, "Made-up District")
        XCTAssertFalse(p.office)
        XCTAssertEqual(p.sources.map { $0.kind }, ["polygon", "polygon", "polygon", "polyline", "ps", "ps", "sd"], "the source with no shape and the drain with no place are left off")
        XCTAssertEqual(p.sources.map { $0.n }, [0, 1, 2, 3, 4, 5, 6])
        XCTAssertEqual(p.sources.map { $0.id }.prefix(3), ["F-11", "F-12", "F-13"], "each source's own id at the Hub: what a mark names (App 12)")
        XCTAssertEqual(p.tappedColor, "#ff40ff", "the one colour of a marked source, from the Hub's own file")
        // treated yesterday on a 7-day cycle; 16 days ago on a 14-day cycle; never; 6 days ago on 7; pushed off; never; 20 days ago on the district's 30
        XCTAssertEqual(p.sources.map { $0.color }, [fresh, overdue, never, aging, pushedOff, never, recent])
    }

    func testShapesComeThroughAsTheHubDrawsThem() throws {
        let book = try FieldBook()
        let p = try book.put(statusText: status(), kindsText: kinds())
        XCTAssertEqual(p.sources[0].areas.count, 1)
        XCTAssertEqual(p.sources[0].areas[0].count, 1, "one outer edge, no holes")
        XCTAssertEqual(p.sources[0].areas[0][0].count, 5)
        XCTAssertEqual(p.sources[0].areas[0][0][0].latitude, 40, accuracy: 1e-9)
        XCTAssertEqual(p.sources[0].areas[0][0][0].longitude, -100, accuracy: 1e-9)
        XCTAssertEqual(p.sources[2].areas[0][0].count, 4, "the field stored as a line is a field")
        XCTAssertEqual(p.sources[3].lines.count, 1)
        XCTAssertEqual(p.sources[3].lines[0].count, 2)
        XCTAssertEqual(try XCTUnwrap(p.sources[4].point).latitude, 40.03, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(p.sources[4].point).longitude, -100.03, accuracy: 1e-9)
        XCTAssertEqual(p.border.count, 1)
        XCTAssertEqual(p.border[0].count, 5)
    }

    func testTheWordsAndNumbersTheMapNeedsAreTheHubs() throws {
        let book = try FieldBook()
        let p = try book.put(statusText: status(), kindsText: kinds())
        XCTAssertEqual(p.many, ["polygon": "Fields", "polyline": "Ditches", "ps": "Point sites", "sd": "Storm drains"])
        XCTAssertEqual(p.showFrom, ["ps": 12, "sd": 14])
        XCTAssertEqual(p.meZoom, 16)
        XCTAssertEqual(p.pickedColor, "#00d9ff")
        XCTAssertEqual(p.borderColor, "#00d9ff")
        XCTAssertEqual(p.fieldOutline, "#ffffff")
        XCTAssertEqual(p.fillOpacity, 0.5)
    }

    func testTheCardSaysWhatTheFieldPageSays() throws {
        let book = try FieldBook()
        _ = try book.put(statusText: status(), kindsText: kinds())
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US")
        day.dateFormat = "MMM d, yyyy"
        XCTAssertEqual(try cardWords(book, 0), ["Field 11", "Field \u{00B7} 12.3 acres", "OK \u{00B7} last treated yesterday \u{00B7} cycle 7 days",
                                               "Last: " + day.string(from: daysAgo(1)) + ", truck", "Pasture \u{00B7} High"])
        XCTAssertEqual(try cardWords(book, 1), ["Field 12", "Field \u{00B7} 1 acre", "DUE \u{00B7} last treated 16 days ago \u{00B7} cycle 14 days",
                                               "Last: " + day.string(from: daysAgo(16)) + ", DOT", "Location: north gate", "Access: key 4", "Comments: dog"])
        XCTAssertEqual(try cardWords(book, 2), ["Field #f13", "Field", "NEVER TREATED \u{00B7} cycle 7 days"], "a source with no name goes by its kind and a short tag")
        XCTAssertEqual(try cardWords(book, 3), ["North ditch", "Ditch \u{00B7} 1,235 ft", "DUE SOON \u{00B7} last treated 6 days ago \u{00B7} cycle 7 days",
                                               "Last: " + day.string(from: daysAgo(6)) + ", phone only (observed)"])
        XCTAssertEqual(try cardWords(book, 4), ["Pump", "Point site", "PUSHED OFF"])
        XCTAssertEqual(try cardWords(book, 6).first, "Drain 1")
        XCTAssertEqual(try cardWords(book, 6).last, "Curb \u{00B7} City")
    }

    func testTheStateLineCarriesTheSourcesColour() throws {
        let book = try FieldBook()
        _ = try book.put(statusText: status(), kindsText: kinds())
        let state = try XCTUnwrap(try book.card(1).first(where: { $0.cls == "state" }))
        XCTAssertEqual(state.color, overdue)
        XCTAssertEqual(try book.card(1).first?.cls, "name")
    }

    func testThereIsNoCardForASourceThatIsNotThere() throws {
        let book = try FieldBook()
        _ = try book.put(statusText: status(), kindsText: kinds())
        XCTAssertEqual(try book.card(99), [])
        XCTAssertEqual(try book.card(-1), [])
    }

    func testNewLastTreatedTimesChangeTheColoursAndTheCard() throws {
        let book = try FieldBook()
        _ = try book.put(statusText: status(), kindsText: kinds())
        let newer: [[String: Any]] = [["id": "F-12", "at": iso(Date()), "how": "truck"]]
        let colors = try book.setLast(lastText: text(newer))
        XCTAssertEqual(colors, [never, fresh, never, never, pushedOff, never, never], "only Field 12 has a time now, and it was today")
        XCTAssertEqual(try cardWords(book, 1)[2], "OK \u{00B7} last treated today \u{00B7} cycle 14 days")
        XCTAssertEqual(try book.colors(), colors, "asked again with nothing changed, the colours are the same")
    }

    // MARK: - Names for "Finish my taps" (App 13)

    func testASourceIsNamedAsTheFieldPageNamesIt() throws {
        let book = try FieldBook()
        _ = try book.put(statusText: status(), kindsText: kinds())
        let named = try book.names([(kind: "polygon", id: "f-11"), (kind: "polygon", id: "gone-9"), (kind: "sd", id: "F-11")])
        XCTAssertEqual(named.map { $0.name }, ["Field 11", "Field #one9", "Storm drain #f11"],
                       "its own name, whatever the letter case of the id; one that is not on this map, or is another kind, by its kind and the end of its id")
        XCTAssertEqual(named.map { $0.one }, ["Field", "Field", "Storm drain"])
        XCTAssertTrue(try book.names([]).isEmpty)
    }

    /// "Add a source" (App 18): the district's own word for one of each kind a tech can add.
    func testTheKindsATechCanAddAreSaidInTheDistrictsWords() throws {
        let book = try FieldBook()
        _ = try book.put(statusText: status(), kindsText: kinds())
        let words = try book.kinds()
        XCTAssertEqual(Set(words.keys), ["pointsite", "stormdrain", "polyline", "polygon"], "by what the office's list calls the kind")
        XCTAssertEqual(words["polygon"], "Field")
        XCTAssertEqual(words["stormdrain"], "Storm drain")
        XCTAssertFalse(words.values.contains(""))
    }

    // MARK: - The total put on a source (Hub 429)

    /// The card of Field 12 when the Hub says this about its last treatment.
    private func totalLines(_ sum: [String: Any]?) throws -> [String] {
        var line: [String: Any] = ["id": "F-12", "at": iso(Date()), "how": "truck"]
        if let sum = sum { line["sum"] = sum }
        let book = try FieldBook()
        _ = try book.put(statusText: status(last: [line]), kindsText: kinds())
        return try book.card(1).filter { $0.cls == "total" || $0.cls == "shared" }.map { $0.cls + ": " + $0.text }
    }

    func testTheCardSaysTheTotalPutOnTheSourceInOneLine() throws {
        // Ten sprays are one line. The Hub added them up; the app only says it. (The same words as the field page:
        // the Hub's own files gave these, run outside the app.)
        XCTAssertEqual(try totalLines(["n": 10, "gal": 4.9, "oz": 12.25, "chem": "BTI"]), ["total: Total (10 sprays): 4.90 gal \u{00B7} BTI 12.25 oz"])
        XCTAssertEqual(try totalLines(["n": 1, "gal": 1.5, "oz": 2]), ["total: Total (1 spray): 1.50 gal \u{00B7} 2.00 oz"])
        XCTAssertEqual(try totalLines(["n": 2, "gal": 3, "chem": "BTI"]), ["total: Total (2 sprays): 3.00 gal \u{00B7} BTI"])
        XCTAssertEqual(try totalLines(["n": 3, "gal": 3.5, "oz": 2, "chem": "BTI", "oil": "Oil"]), ["total: Total (3 sprays): 3.50 gal \u{00B7} BTI 2.00 oz \u{00B7} oil line: Oil"])
        XCTAssertEqual(try totalLines(["n": 1, "chem": "BTI"]), ["total: Total (1 spray): BTI"])
    }

    func testASprayAlsoPutOnAnotherSourceIsSaidUnderTheTotal() throws {
        XCTAssertEqual(try totalLines(["n": 10, "gal": 4.9, "oz": 12.25, "chem": "BTI", "shared": 1]),
                       ["total: Total (10 sprays): 4.90 gal \u{00B7} BTI 12.25 oz", "shared: 1 of them was also put on another source."])
        XCTAssertEqual(try totalLines(["n": 4, "gal": 2, "shared": 3]), ["total: Total (4 sprays): 2.00 gal", "shared: 3 of them were also put on another source."])
        XCTAssertEqual(try totalLines(["n": 1, "gal": 1, "shared": 1]), ["total: Total (1 spray): 1.00 gal", "shared: This spray was also put on another source."])
    }

    func testWithNothingMeasuredThereIsNoTotalLineAtAll() throws {
        // Never "0.00 gal": a nought on the card would read as something measured.
        XCTAssertEqual(try totalLines(nil), [])
        XCTAssertEqual(try totalLines(["n": 1]), [])
        XCTAssertEqual(try totalLines(["n": 2, "gal": 0, "oz": 0]), [])
        XCTAssertEqual(try totalLines(["gal": 5]), [], "a total that does not say how many sprays it is of is not said")
        XCTAssertEqual(try totalLines(["n": 1, "shared": 1]), [], "and no note stands under a total that is not there")
    }

    func testTheTotalStandsStraightUnderTheLastLine() throws {
        var line: [String: Any] = ["id": "F-12", "at": iso(Date()), "how": "truck"]
        line["sum"] = ["n": 2, "gal": 1.25] as [String: Any]
        let book = try FieldBook()
        _ = try book.put(statusText: status(last: [line]), kindsText: kinds())
        let classes = try book.card(1).map { $0.cls }
        XCTAssertEqual(Array(classes.prefix(5)), ["name", "sub", "state", "last", "total"])
        // New times with no total: the line is gone again.
        let plain: [[String: Any]] = [["id": "F-12", "at": iso(Date()), "how": "truck"]]
        _ = try book.setLast(lastText: text(plain))
        let after = try book.card(1).map { $0.cls }
        XCTAssertFalse(after.contains("total"))
    }

    func testTheSourcesOwnIdIsMatchedInAnyLetterCase() throws {
        // The database hands "last treated" by the source's ID; the Hub matches it whatever case it is written in.
        let book = try FieldBook()
        let small: [[String: Any]] = [["id": "f-11", "at": iso(Date()), "how": "truck"]]
        let p = try book.put(statusText: status(last: small), kindsText: kinds())
        XCTAssertEqual(p.sources[0].color, fresh)
    }

    func testADistrictWithNoSourcesDrawsNothingAndDoesNotFail() throws {
        let book = try FieldBook()
        let empty: [Any] = []
        let district: [String: Any] = ["name": "Empty District"]
        let top: [String: Any] = ["stamp": "s0", "district": district, "cycles": empty, "last": empty]
        let noSources: [String: Any] = ["polygon": empty, "polyline": empty, "ps": empty, "sd": empty, "boundary": empty]
        let p = try book.put(statusText: text(top), kindsText: text(noSources))
        XCTAssertEqual(p.district, "Empty District")
        XCTAssertTrue(p.sources.isEmpty)
        XCTAssertTrue(p.border.isEmpty)
        XCTAssertEqual(p.many["polygon"], "Shapes", "with no words of its own a district gets the plain ones")
        XCTAssertEqual(try book.colors(), [])
    }

    func testAnAnswerThatIsNotAnAnswerIsSaidInWords() throws {
        let book = try FieldBook()
        XCTAssertThrowsError(try book.put(statusText: "this is not what the Hub sends", kindsText: "{}")) { error in
            let words = (error as? RuleBook.Failure)?.words ?? ""
            XCTAssertTrue(words.hasPrefix("The map rules failed while reading the district's sources"), words)
        }
        // ...and the book still works afterwards.
        XCTAssertEqual(try book.put(statusText: status(), kindsText: kinds()).sources.count, 7)
    }
}
