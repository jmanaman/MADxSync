//
//  Phone.swift
//  MADxSync
//
//  THE APP ON A PHONE (App 34).
//
//  The same app, the same map, the same Day Page, the same words and buttons. On
//  a phone only WHERE THINGS SIT changes, so the map keeps most of the screen:
//
//    - The top bar is one line. His units and Sign out are in a menu.
//    - The map's tools stand one over the other on the right, and step aside
//      while a card is open.
//    - The unit strip is folded to what he has to know and the one thing to do
//      next. A tap on its line opens all of it. While the Day Page is open it
//      shows only if something is wrong.
//    - The Day Page is one thin strip, on a phone and on an iPad alike (App 39):
//      the card of a number comes up only when he taps it, and the rest of the
//      day is in the strip's menu.
//    - A source's card never grows past half the screen: it scrolls.
//    - His name and his units are a screen of their own that scrolls, so the
//      keyboard can never shut him out of the list or of Done (App 34b).
//
//  AN iPAD AT ITS FULL WIDTH IS UNCHANGED. "A phone" here is an iPhone, or any
//  screen as narrow as one (an iPad sharing its screen with another app).
//
//  This file holds what is decided and said; the screens are in
//  FieldScreens.swift and Unit/UnitStrip.swift.
//
//  Added Dec 30 2026.
//

import Foundation
import UIKit

enum Phone {
    /// Is the screen to be laid out as a phone's?
    static func isPhone(idiom: UIUserInterfaceIdiom, compact: Bool) -> Bool { idiom == .phone || compact }

    /// A source's card is never taller than this share of the screen: it scrolls past that.
    static let cardShare = 0.5

    // ---- the top bar ----
    static let menuWords = "Your units, and sign out"
    static let noUnitsWords = "Your units"
    static func unitsWords(_ mine: String) -> String { mine.isEmpty ? noUnitsWords : "Your units: " + mine }
    static let signOutWords = "Sign out"
    static let signOutAsk = "Sign out of the Hub?"
    static let signOutNo = "Stay signed in"

    // ---- what the thing in his hand is called (App 36) ----
    /// "this iPad" on an iPad, "this phone" on a phone: every line that names it says the right one.
    /// (By what the device IS, not by how wide the screen is: an iPad sharing its screen is still an iPad.)
    static func name(idiom: UIUserInterfaceIdiom) -> String { idiom == .phone ? "this phone" : "this iPad" }
    static let here = name(idiom: UIDevice.current.userInterfaceIdiom)
    static let hereCap = "T" + String(here.dropFirst())

    // ---- his name and his units ----
    static let unitsKeptWords = "Kept on " + here + " until you change it."

    // ---- the Day Page's strip ----
    static let saveWords = "Save"

    // ---- the unit strip, folded ----
    static let stripOpenWords = "Show all of the unit strip"
    static let stripFoldWords = "Fold the unit strip"
    /// The unit in reach and its flow estimate, on one line: "HEN alpha · 12.44 gal · Chem 1 38.04 oz".
    /// No unit in reach: the strip's own words for that.
    static func stripLine(name: String?, totals: UnitTotals?) -> String {
        guard let name = name, !name.isEmpty else { return UnitStrip.noUnitWords }
        guard let totals = totals else { return name }
        return name + " \u{00B7} " + UnitStrip.totalsWords(totals)
    }
}
