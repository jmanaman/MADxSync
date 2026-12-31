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
//    2. NO BACKGROUND PICTURE. The sources are kept by the app and are all here.
//       The satellite picture behind them is Apple's: Apple keeps what he has
//       looked at, for as long as Apple chooses, and the app cannot make it keep
//       more. Where it is missing, one quiet line says the sources, his position
//       and his sprays are still right. Nothing is blocked.
//    3. A DISTRICT WITH NO SOURCES AT ALL (a new district, before the office has
//       loaded them). The map works and follows him, his work shows, and it is
//       saved as not on a source. One quiet line says why nothing is coloured.
//
//  NOTHING HERE STOPS ANYTHING BEING KEPT. The unit's log is read and sent later
//  in every one of these.
//
//  This file decides and says; the screen is in FieldScreens.swift, and the map
//  tells it when Apple's picture did not load (SourceMap.onPicture).
//
//  Added Dec 30 2026.
//

import Foundation

enum NoMap {
    enum State: Equatable {
        case none
        case noSources(hubDown: Bool)      // 1. nothing kept, and the Hub cannot be reached (hubDown: it is the Hub, not the signal)
        case noPicture                     // 2. the sources are here; Apple's picture is not
        case emptyDistrict                 // 3. the Hub answered: this district has no sources
    }

    /// What is missing, if anything. `sources`: how many the map holds; nil: no map is held at all.
    /// `pictureFailed`: Apple's map said its picture did not load here.
    static func state(sources: Int?, reach: FieldStore.Reach, pictureFailed: Bool) -> State {
        guard let sources = sources else {
            switch reach {
            case .noSignal: return .noSources(hubDown: false)
            case .noHub: return .noSources(hubDown: true)
            case .ok, .loading: return .none          // (it is being asked for now: the top bar says "Loading the map...")
            }
        }
        if sources == 0 { return .emptyDistrict }
        return pictureFailed ? .noPicture : .none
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

    // ---- 2. no background picture ----
    static let noPictureLead = "No background picture here right now."
    static let noPictureRest = " Your sources, your position and your sprays are still right."

    // ---- 3. a district with no sources ----
    static let emptyWords = "This district has no sources on the map yet. Your work still shows, and is saved as not on a source."
}
