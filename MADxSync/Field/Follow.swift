//
//  Follow.swift
//  MADxSync
//
//  THE MAP FOLLOWS THE TRUCK (App 24, Dec 26 2026).
//
//  As the field page does (the Hub's js/fieldMap.js, "It follows the phone until
//  he drags the map away"): the map slides along with the iPad until he drags it,
//  or the map is taken somewhere to show him something (a source he tapped, a
//  spray he is asked about, a day's drains). "Back to where I am" starts it again.
//
//  Two rules of the app's own:
//    - IT ONLY SLIDES. Following never zooms the map out or in (but for the very
//      first time the iPad is found, which goes to him as the field page does).
//    - IT WAITS WHILE HE IS PLACING SOMETHING. A larvae or pupae mark, a flag and
//      a new source are put at the middle of the map: the map must not move under
//      the pin. It follows again when he is done, if it was following before.
//
//  The decisions are here, as plain code a test can read. The map only obeys.
//

import Foundation

enum Follow {

    /// A move shorter than this does not slide the map: a parked truck's place wanders a little.
    static let leastFeet = 10.0

    /// What the map does with a new place for the iPad.
    enum Move: Equatable {
        case stay        // nothing
        case first       // the first time it is found: go to him, as close as "back to me" goes
        case slide       // keep the map as it is and bring him to the middle
    }

    /// following: he has not dragged the map away (or has tapped "back to me" since).
    /// held: he is placing something, or being shown something: the map is not the truck's to move.
    /// found: the iPad's place was known before this one.
    /// feet: how far this place is from where the map last put him.
    static func move(following: Bool, held: Bool, found: Bool, feet: Double) -> Move {
        guard following, !held else { return .stay }
        if !found { return .first }
        return feet >= leastFeet ? .slide : .stay
    }

    static let onWords = "The map is following you"
    static let offWords = "Back to where I am"
}
