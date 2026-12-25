//
//  FieldPartsTests.swift
//  MADxSyncTests
//
//  THE SMALL PARTS OF APP 3, each checked on its own:
//    - which Hub this copy of the app talks to (practice, when run from Xcode)
//    - what the sign-in service's answers mean, and the words shown for them
//    - what an answer from one of the Hub's doors means
//    - the words at the top of the map, and the rules for the name and the units
//    - finding which source a finger tapped
//
//  Nothing here signs in, asks the Hub, or reads this iPad's keychain.
//  Tokens and keys below are made up.
//
//  Added Dec 23 2026 with App 3.
//

import XCTest
import Foundation
import CoreGraphics
import CoreLocation
import MapKit
import UIKit
@testable import MADxSync

@MainActor
final class FieldPartsTests: XCTestCase {

    // MARK: - Which Hub

    func testACopyRunFromXcodeTalksToThePracticeHubAndNeverTheRealOne() {
        // The tests are always a Debug build, the kind Xcode runs. A tech's copy is a Release build.
        XCTAssertTrue(HubChoice.isPractice)
        XCTAssertEqual(HubChoice.address, HubChoice.practiceAddress)
        XCTAssertEqual(HubChoice.key, HubChoice.practiceKey)
        XCTAssertNotEqual(HubChoice.address, SupabaseConfig.url)
        XCTAssertNotEqual(HubChoice.key, SupabaseConfig.publishableKey)
        XCTAssertEqual(HubChoice.shelf, "practice")
    }

    func testBothKeysArePublicKeysAndBothAddressesAreSecure() {
        for key in [HubChoice.practiceKey, SupabaseConfig.publishableKey] {
            XCTAssertTrue(key.hasPrefix("sb_publishable_"), "Only a PUBLIC key may be inside the app. Never a secret one.")
        }
        for address in [HubChoice.practiceAddress, SupabaseConfig.url] {
            XCTAssertTrue(address.hasPrefix("https://") && address.hasSuffix(".supabase.co"))
        }
        XCTAssertEqual(HubChoice.practiceWords, "PRACTICE HUB \u{00B7} not the live Hub", "the same words the practice Hub's website wears")
    }

    // MARK: - Signing in

    func testTheWordsForASignInThatDidNotWorkAreTheFieldPages() {
        XCTAssertEqual(FieldDoor.signInWords(status: 400, errorCode: "invalid_credentials", message: "Invalid login credentials"), "Wrong email or password.")
        XCTAssertEqual(FieldDoor.signInWords(status: 400, errorCode: "email_not_confirmed", message: "Email not confirmed"), "This login was never confirmed. Tell the office.")
        XCTAssertEqual(FieldDoor.signInWords(status: 0, errorCode: "", message: ""), "Could not sign in. Check the signal and try again.")
        XCTAssertEqual(FieldDoor.signInWords(status: 429, errorCode: "over_request_rate_limit", message: "Too many requests"), "Could not sign in: Too many requests")
        XCTAssertEqual(FieldDoor.signInWords(status: 500, errorCode: "", message: ""), "Could not sign in: the sign-in service refused.")
    }

    func testASignInIsReadOutOfWhatTheSignInServiceSends() throws {
        let user: [String: String] = ["id": "made-up-user"]
        let answer: [String: Any] = ["access_token": "made-up-access", "refresh_token": "made-up-refresh", "expires_in": 3600, "user": user]
        let sent = try JSONSerialization.data(withJSONObject: answer)
        let got = try XCTUnwrap(FieldDoor.sessionFrom(sent, now: 1000))
        XCTAssertEqual(got, FieldSession(access: "made-up-access", refresh: "made-up-refresh", expires: 4600, userId: "made-up-user"))
    }

    func testWhatIsNotASignInIsNotTakenForOne() throws {
        XCTAssertNil(FieldDoor.sessionFrom(Data("not an answer".utf8), now: 0))
        XCTAssertNil(FieldDoor.sessionFrom(try JSONSerialization.data(withJSONObject: ["error_code": "invalid_credentials"]), now: 0))
        XCTAssertNil(FieldDoor.sessionFrom(try JSONSerialization.data(withJSONObject: ["access_token": "made-up-access"]), now: 0), "no way to renew it: not kept")
        XCTAssertNil(FieldDoor.sessionFrom(try JSONSerialization.data(withJSONObject: ["access_token": "", "refresh_token": "made-up-refresh"]), now: 0))
    }

    // MARK: - The Hub's doors

    private func kind(_ answer: DoorAnswer) -> String {
        switch answer {
        case .ok(let data): return "ok " + (String(data: data, encoding: .utf8) ?? "")
        case .signInAgain: return "signInAgain"
        case .notSetUp: return "notSetUp"
        case .noSignal: return "noSignal"
        case .hubRefused: return "hubRefused"
        case .hubSaidNo(let words): return "hubSaidNo " + words
        }
    }

    func testWhatAnAnswerFromADoorMeans() throws {
        XCTAssertEqual(kind(FieldDoor.read(status: 200, data: Data("[1]".utf8))), "ok [1]")
        XCTAssertEqual(kind(FieldDoor.read(status: 401, data: Data())), "signInAgain")
        let refused = try JSONSerialization.data(withJSONObject: ["code": "P0001", "message": "Sign in first."])
        XCTAssertEqual(kind(FieldDoor.read(status: 400, data: refused)), "notSetUp", "a login that is in no district's list")
        let other = try JSONSerialization.data(withJSONObject: ["code": "42883", "message": "function does not exist"])
        XCTAssertEqual(kind(FieldDoor.read(status: 404, data: other)), "hubRefused")
        XCTAssertEqual(kind(FieldDoor.read(status: 500, data: Data("oops".utf8))), "hubRefused")
        // A refusal by one of the Hub's own rules is told apart: asking again will not change it (App 12: a mark it will not take).
        for code in ["P0001", "22P02", "23514"] {
            let no = try JSONSerialization.data(withJSONObject: ["code": code, "message": "field_tap: that unit is not one of this district's."])
            XCTAssertEqual(kind(FieldDoor.read(status: 400, data: no)), "hubSaidNo field_tap: that unit is not one of this district's.", code)
        }
        let fault = try JSONSerialization.data(withJSONObject: ["code": "57014", "message": "canceling statement due to statement timeout"])
        XCTAssertEqual(kind(FieldDoor.read(status: 500, data: fault)), "hubRefused", "a fault may be different next time: it is tried again")
    }

    // MARK: - The words at the top of the map

    func testTheStatusWordsAreTheFieldPages() {
        XCTAssertEqual(FieldStore.statusWords(.ok, from: "9:42 AM"), "Up to date \u{00B7} 9:42 AM")
        XCTAssertEqual(FieldStore.statusWords(.loading, from: ""), "Loading the map\u{2026}")
        XCTAssertEqual(FieldStore.statusWords(.loading, from: "9:42 AM"), "Checking\u{2026} this map is from 9:42 AM")
        XCTAssertEqual(FieldStore.statusWords(.noSignal, from: "Nov 28, 9:42 AM"), "No signal. This map is from Nov 28, 9:42 AM.")
        XCTAssertEqual(FieldStore.statusWords(.noSignal, from: ""), "No signal. The map will load when the Hub can be reached.")
        XCTAssertEqual(FieldStore.statusWords(.noHub, from: "9:42 AM"), "The Hub is not answering. This map is from 9:42 AM.")
        XCTAssertEqual(FieldStore.statusWords(.noHub, from: ""), "The Hub is not answering. The map will load when the Hub can be reached.")
    }

    func testTheTimeOfTheMapIsSaidWithItsDayWhenItWasNotToday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let at = { (day: Int, hour: Int, minute: Int) -> Date in
            calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)) ?? Date()
        }
        XCTAssertEqual(FieldStore.timeText(at(28, 9, 42), now: at(28, 16, 5), calendar: calendar), "9:42 AM")
        XCTAssertEqual(FieldStore.timeText(at(28, 21, 7), now: at(29, 6, 0), calendar: calendar), "Nov 28, 9:07 PM")
    }

    // MARK: - His name and his units

    func testANameAndAnAnswerAboutUnitsAreBothNeeded() {
        XCTAssertEqual(FieldStore.unitsProblem(name: "   ", serials: ["A"], none: false), "Type your name first.")
        XCTAssertEqual(FieldStore.unitsProblem(name: "Made Up", serials: [], none: false), "Pick your units, or \"No unit today\".")
        XCTAssertNil(FieldStore.unitsProblem(name: "Made Up", serials: ["A"], none: false))
        XCTAssertNil(FieldStore.unitsProblem(name: "Made Up", serials: [], none: true), "no hardware of his own today is an answer")
    }

    func testAUnitsSmallWordIsTheFieldPages() {
        XCTAssertEqual(HubUnit(serial: "A", name: "DOT-0001", type: "DOT").kindWord, "DOT")
        XCTAssertEqual(HubUnit(serial: "B", name: "Truck 1", type: "HEN").kindWord, "truck")
        XCTAssertEqual(HubUnit(serial: "C", name: "Unit", type: "").kindWord, "")
    }

    // MARK: - Which source a finger tapped

    private func at(_ lat: Double, _ lon: Double) -> CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
    private func box(_ lat: Double, _ lon: Double, _ d: Double) -> [CLLocationCoordinate2D] {
        [at(lat, lon), at(lat, lon + d), at(lat + d, lon + d), at(lat + d, lon)]
    }
    private func field(_ n: Int, _ rings: [[CLLocationCoordinate2D]]) -> MapShape {
        MapShape(MapSource(n: n, kind: "polygon", color: "#00ff88", areas: [rings], lines: [], point: nil))
    }
    private func line(_ n: Int, _ path: [CLLocationCoordinate2D]) -> MapShape {
        MapShape(MapSource(n: n, kind: "polyline", color: "#00ff88", areas: [], lines: [path], point: nil))
    }
    private func dot(_ n: Int, _ kind: String, _ place: CLLocationCoordinate2D) -> MapShape {
        MapShape(MapSource(n: n, kind: kind, color: "#00ff88", areas: [], lines: [], point: place))
    }
    private let showFrom: [String: Double] = ["ps": 12, "sd": 14]
    /// About 20 metres on the ground, in the map's own units, at this latitude.
    private var reach: Double { 20 * MKMapPointsPerMeterAtLatitude(40) }
    private func hit(_ place: CLLocationCoordinate2D, _ shapes: [MapShape], zoom: Double = 16) -> Int? {
        MapShape.hit(MKMapPoint(place), in: shapes, reach: reach, zoom: zoom, showFrom: showFrom)
    }

    func testADrainHeIsLookingOverCanBeTappedAtEveryZoom() {
        // (App 14.) Far out, a drain is not on the map and cannot be tapped. One of a day's drains being looked over is.
        let plain = dot(0, "sd", at(40, -100))
        let looked = MapShape(MapSource(n: 1, kind: "sd", color: "#ff40ff", areas: [], lines: [], point: at(40.01, -100)), always: true)
        XCTAssertNil(hit(at(40, -100), [plain, looked], zoom: 11))
        XCTAssertEqual(hit(at(40.01, -100), [plain, looked], zoom: 11), 1)
        XCTAssertEqual(hit(at(40, -100), [plain, looked], zoom: 15), 0, "close in, both can")
    }

    func testATapInsideAFieldIsThatFieldAndATapOutsideIsNothing() {
        let shapes = [field(0, [box(40, -100, 0.01)]), field(1, [box(40.02, -100, 0.01)])]
        XCTAssertEqual(hit(at(40.005, -99.995), shapes), 0)
        XCTAssertEqual(hit(at(40.025, -99.995), shapes), 1)
        XCTAssertNil(hit(at(40.015, -99.995), shapes), "between the two")
        XCTAssertNil(hit(at(41, -99), shapes))
    }

    func testATapInAFieldsHoleIsNotThatField() {
        let holed = field(0, [box(40, -100, 0.01), box(40.004, -99.996, 0.002)])
        XCTAssertNil(hit(at(40.005, -99.995), [holed]), "inside the hole")
        XCTAssertEqual(hit(at(40.001, -99.999), [holed]), 0, "inside the field, outside the hole")
    }

    func testOfTwoFieldsOneInsideTheOtherTheSmallerIsTapped() {
        let big = field(0, [box(40, -100, 0.02)]), small = field(1, [box(40.005, -99.995, 0.002)])
        XCTAssertEqual(hit(at(40.006, -99.994), [big, small]), 1)
        XCTAssertEqual(hit(at(40.006, -99.994), [small, big]), 1, "whichever order they came in")
        XCTAssertEqual(hit(at(40.015, -99.985), [big, small]), 0)
    }

    func testALineIsTappedFromCloseByAndWinsOverTheFieldUnderIt() {
        let ditch = line(1, [at(40.005, -100), at(40.005, -99.99)])
        let under = field(0, [box(40, -100, 0.01)])
        XCTAssertEqual(hit(at(40.00505, -99.995), [under, ditch]), 1, "about 5 metres off the line")
        XCTAssertEqual(hit(at(40.008, -99.995), [under, ditch]), 0, "300 metres off the line: the field")
        XCTAssertNil(hit(at(40.00505, -100.02), [ditch]), "past the end of the line")
    }

    func testAPointWinsOverEverythingButOnlyWhenItIsDrawn() {
        let under = field(0, [box(40, -100, 0.01)])
        let site = dot(1, "ps", at(40.005, -99.995)), drain = dot(2, "sd", at(40.007, -99.995))
        XCTAssertEqual(hit(at(40.00505, -99.995), [under, site, drain]), 1)
        XCTAssertEqual(hit(at(40.00705, -99.995), [under, site, drain]), 2)
        // Further out than the Hub draws that kind of point, it is not on the map and cannot be tapped: the field is.
        XCTAssertEqual(hit(at(40.00705, -99.995), [under, site, drain], zoom: 13), 0)
        XCTAssertEqual(hit(at(40.00505, -99.995), [under, site, drain], zoom: 13), 1)
        XCTAssertEqual(hit(at(40.00505, -99.995), [under, site, drain], zoom: 11), 0)
    }

    func testOfTwoPointsTheNearerIsTapped() {
        let a = dot(0, "ps", at(40.0050, -99.995)), b = dot(1, "ps", at(40.0051, -99.995))
        XCTAssertEqual(hit(at(40.00502, -99.995), [a, b]), 0)
        XCTAssertEqual(hit(at(40.00509, -99.995), [a, b]), 1)
    }

    func testTheZoomIsCountedTheWayTheHubsMapCountsIt() {
        // At the Hub's zoom 20 one screen point covers one of the map's own units; each step out halves it.
        XCTAssertEqual(MapHit.zoom(scale: 1), 20, accuracy: 1e-9)
        XCTAssertEqual(MapHit.zoom(scale: 1.0 / 16), 16, accuracy: 1e-9)
        XCTAssertEqual(MapHit.zoom(scale: 1.0 / 256), 12, accuracy: 1e-9)
        XCTAssertEqual(MapHit.zoom(scale: 0), 0)
    }

    func testAColourWrittenTheHubsWayIsRead() {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        XCTAssertTrue(HubColor.ui("#00ff88").getRed(&r, green: &g, blue: &b, alpha: &a))
        XCTAssertEqual(r, 0, accuracy: 0.001); XCTAssertEqual(g, 1, accuracy: 0.001); XCTAssertEqual(b, 0x88 / 255.0, accuracy: 0.001); XCTAssertEqual(a, 1, accuracy: 0.001)
        XCTAssertTrue(HubColor.ui("#333", alpha: 0.5).getRed(&r, green: &g, blue: &b, alpha: &a))
        XCTAssertEqual(r, 0x33 / 255.0, accuracy: 0.001); XCTAssertEqual(a, 0.5, accuracy: 0.001)
    }
}
