//
//  Day.swift
//  MADxSync
//
//  A NEW DAY IS A CLEAN MAP.
//
//  His words (Dec 26 2026): "It should start a new clean map every day where the only
//  thing you see is the spatial data according to its rotations of red green yellow
//  orange... The only thing you should see with a new day is the sources and their
//  appropriate colors and the flags if there is one."
//
//  So what he DID is drawn for the day he did it, and no longer:
//    * a spray's swath                the day it was sprayed
//    * a larvae or pupae letter       the day it was marked (Field/Spots.swift)
//    * a source he tapped             the day he tapped it (Field/Taps.swift, as before)
//  What is still OPEN stays, whatever day it is from:
//    * a flag, a source waiting for the office, a chat bubble
//
//  "Day" is the iPad's own day: the map is clean after midnight where he stands.
//
//  NOTHING IS LOST BY THIS. It decides what is DRAWN. A mark or an answer not yet
//  at the Hub is still kept and still sent, and a spray from an earlier day that he
//  never answered is still counted on the strip. Its swath comes back onto the map
//  while he is answering, so he can see what he is asked about.
//
//  Added Dec 26 2026 with App 20b.
//

import Foundation

enum Day {

    /// Is this moment (as a unit, the Hub or the app writes it) on the iPad's own day of `now`?
    /// A moment that cannot be read is on no day.
    static func isToday(_ iso: String, now: Date, calendar: Calendar = .current) -> Bool {
        guard let ms = Answers.ms(iso) else { return false }
        return calendar.isDate(Date(timeIntervalSince1970: ms / 1000), inSameDayAs: now)
    }

    /// The swaths the map draws: today's. And, while he is answering (`asking`: the sprays he can be asked about
    /// or can change, by when each began), those too, whatever day they are from.
    static func swaths(_ all: [MapSwath], now: Date, asking: Set<String> = [], calendar: Calendar = .current) -> [MapSwath] {
        all.filter { isToday($0.start, now: now, calendar: calendar) || asking.contains($0.start) }
    }
}
