//
//  HubChoice.swift
//  MADxSync
//
//  WHICH HUB THIS COPY OF THE APP TALKS TO. THE ONE RULE.
//
//      started from Xcode (a Debug build)          ->  the PRACTICE Hub (made-up data only)
//      from TestFlight or the App Store (Release)  ->  the real Hub
//
//  Nobody flips a switch. A copy of the app that a tech can install is always a
//  Release build, so it can never be sent to practice, and a copy run from Xcode
//  can never touch a real district.
//
//  On practice every screen wears the PRACTICE mark, in the same words and the
//  same red as the practice Hub's website (the Hub's js/practice.js).
//
//  The two keys here are PUBLIC keys (the kind the Hub's website hands every
//  browser). The database's own rules decide what a login may see.
//
//  Added Dec 23 2026 with App 3.
//

import Foundation

enum HubChoice {

    /// The practice project (the Hub's js/practice.js names the same address).
    static let practiceAddress = "https://cgatchtvxssqqqvmsszz.supabase.co"
    static let practiceKey = "sb_publishable_9jiRaSwWZ6m1ADz1OQgXcQ_XASQrP6b"

    /// The words of the mark, as the practice Hub's website says them.
    static let practiceWords = "PRACTICE HUB \u{00B7} not the live Hub"

    static var isPractice: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    static var address: String { isPractice ? practiceAddress : SupabaseConfig.url }
    static var key: String { isPractice ? practiceKey : SupabaseConfig.publishableKey }

    /// A short word that keeps what one Hub put on this iPad apart from what the other put on it.
    static var shelf: String { isPractice ? "practice" : "live" }
}
