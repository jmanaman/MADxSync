//
//  NoMap.swift
//  MADxSync
//
//  WHEN THERE IS NO MAP (App 37).
//
//  Three different things can be missing, and the app says which, in plain words:
//
//    1. NO SOURCES ON THIS DEVICE YET. It has never reached the Hub since he signed
//       in, so nothing is kept. A panel says so, says the unit's work is safe, and
//       says what fixes it. Sprays cannot be checked against sources that are not
//       here: that would be a guess.
//    2. NO SIGNAL, AND THE PICTURE IS ONLY WHERE HE HAS LOOKED. The sources are
//       kept by the app and are all here. The satellite picture behind them is
//       Apple's: Apple keeps what he has looked at, for as long as Apple chooses,
//       and the app cannot make it keep more or find out what it holds. So with
//       no signal one quiet line says what is true everywhere: the picture shows
//       only where this device has looked before, and the sources, his position
//       and his sprays are all here. He can put the line away.
//       (App 37 first asked Apple's map whether its picture had loaded. What the
//       map reports is about loading, not about what is on the screen: the line
//       showed over a picture that was plainly there, and not over a blank one.
//       App 37b says only what the app knows.)
//    3. A DISTRICT WITH NO SOURCES AT ALL (a new district, before the office has
//       loaded them). The map works and follows him, his work shows, and it is
//       saved as not on a source. One quiet line says why nothing is coloured.
//
//  NOTHING HERE STOPS ANYTHING BEING KEPT. The unit's log is read and sent later
//  in every one of these.
//
//  This file decides and says; the screen is in FieldScreens.swift.
//
//  Added Dec 30 2026.
//

import Foundation

enum NoMap {
    enum State: Equatable {
        case none
        case noSources(hubDown: Bool)      // 1. nothing kept, and the Hub cannot be reached (hubDown: it is the Hub, not the signal)
        case pictureAsSeen                 // 2. no signal: the sources are all here; the picture only where he has looked
        case emptyDistrict                 // 3. the Hub answered: this district has no sources
    }

    /// What is missing, if anything. `sources`: how many the map holds; nil: no map is held at all.
    /// `noteGone`: he has put the line about the picture away since signal was lost.
    static func state(sources: Int?, reach: FieldStore.Reach, noteGone: Bool) -> State {
        let cut = reach == .noSignal || reach == .noHub
        guard let sources = sources else {
            // (While it is being asked for, the top bar says "Loading the map...".)
            return cut ? .noSources(hubDown: reach == .noHub) : .none
        }
        if sources == 0 { return .emptyDistrict }
        return cut && !noteGone ? .pictureAsSeen : .none
    }

    // ---- 1. no sources on this device yet ----
    static let noSourcesTitle = "No sources on \(Phone.here) yet"
    static func noSourcesWhy(hubDown: Bool) -> String {
        hubDown ? "The Hub is not answering, so \(Phone.here) has no sources to show yet."
                : "\(Phone.hereCap) has not reached the Hub since you signed in, so it has no sources to show."
    }
    static let noSourcesSafe = "Your unit's work is safe."
    static let noSourcesSafeMore = " It is read and kept, and it goes to the Hub by itself when there is signal."
    static let noSourcesThen = "Sprays cannot be checked until the sources are here. Get signal once and they are kept on \(Phone.here) from then on."
    static let againWords = "Try again now"

    // ---- 2. no signal: the picture only where he has looked ----
    static let asSeenLead = "No signal."
    static let asSeenRest = " The background picture shows only where \(Phone.here) has looked before. Your sources, your position and your sprays are all here."
    static let putAwayWords = "Put this line away"

    // ---- 3. a district with no sources ----
    static let emptyWords = "This district has no sources on the map yet. Your work still shows, and is saved as not on a source."
}
