//
//  UnitStrip.swift
//  MADxSync
//
//  THE STRIP UNDER THE MAP: the unit in reach, "Take the log", the logs waiting
//  to be sent, and the Hub's receipt.
//
//  It says, top to bottom, only the lines that have something to say:
//     - what the Hub made of his answers, the running count, and what is answered and waiting
//     - the last thing that happened (the Hub's own receipt, or what went wrong)
//     - how many logs are waiting on this iPad
//     - the unit in reach and the button, or how to get a unit in reach
//
//  Added Dec 23 2026 with App 4.
//

import Foundation
import SwiftUI

struct UnitStrip: View {
    @ObservedObject var units: UnitStore
    let mine: [String]          // the serials of the units he picked for today
    let tally: SprayTally       // the running count of the watched unit's sprays he has not answered yet
    let answered: Int           // how many sprays he has answered and not yet sent
    let needLog: Int            // how many of those wait for the unit's next log
    let toGo: Int               // how many go to the Hub by themselves, with no new log needed
    let hubSaid: String         // what the last round with the Hub came to
    let open: (AnswerSheet) -> Void      // he tapped a line of the count
    let openPage: () -> Void             // he tapped the flow estimate: the unit's own page

    @State private var resetArmed = false
    @State private var resetArmedAt: Date?

    private let amber = Color(red: 0xf5 / 255, green: 0x9e / 255, blue: 0x0b / 255)
    private let onAmber = Color(red: 0x41 / 255, green: 0x24 / 255, blue: 0x02 / 255)
    private let onGreen = Color(red: 0x04 / 255, green: 0x34 / 255, blue: 0x2c / 255)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if units.taking {
                takingLine
            } else {
                tallyLines
                if !units.said.isEmpty { saidLine }
                if !units.waiting.isEmpty { waitingLine }
                unitLine
                totalsLine
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FieldLook.back.ignoresSafeArea(edges: .bottom))
        .accessibilityIdentifier("unit-strip")
    }

    /// The running count: one line for each kind of spray that has any. It only counts and waits: tapping a
    /// line opens its answer screen (Field/AnswerScreens.swift). It never asks by itself.
    @ViewBuilder
    private var tallyLines: some View {
        if !tally.isEmpty || answered > 0 || !hubSaid.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                if !hubSaid.isEmpty {
                    Text(hubSaid).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.on).accessibilityIdentifier("hub-said")
                }
                if !tally.clean.isEmpty {
                    Button(action: { open(.clean) }) {
                        tallyLine(tally.clean.count, UnitStrip.cleanWords(tally.clean.count), UnitStrip.names(tally.cleanNames), tap: true)
                    }
                    .accessibilityIdentifier("tally-clean")
                }
                if !tally.mixed.isEmpty {
                    Button(action: { open(.mixed) }) {
                        tallyLine(tally.mixed.count, UnitStrip.mixedWords(tally.mixed.count), "", tap: true)
                    }
                    .accessibilityIdentifier("tally-mixed")
                }
                if !tally.none.isEmpty {
                    Button(action: { open(.at) }) {
                        tallyLine(tally.none.count, UnitStrip.atWords(tally.none.count), "What was it at?", tap: true)
                    }
                    .accessibilityIdentifier("tally-at")
                }
                // Sprays that touched no source and are not in a log the Hub holds yet. Which sources count as
                // close by is the district's own distance, and the Hub hands it over with its view of the log.
                if tally.noSource > 0 {
                    tallyLine(tally.noSource, UnitStrip.noSourceWords(tally.noSource), "asked after the next log, if a source is close by", tap: false)
                }
                if answered > 0 {
                    Button(action: { open(.answered) }) {
                        HStack {
                            Text(Answers.answeredWords(answered)).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.on)
                            Spacer(minLength: 8)
                            Text("look, or take one back").font(.system(size: 14)).underline().foregroundColor(FieldLook.quiet)
                        }
                    }
                    .accessibilityIdentifier("tally-answered")
                }
                Text(UnitStrip.watchWords(units.watched, inReach: units.unit != nil, needLog: needLog, toGo: toGo)).font(.system(size: 13))
                    .foregroundColor(needLog > 0 && units.unit != nil ? FieldLook.text : FieldLook.quiet)
            }
            .accessibilityIdentifier("unit-tally")
        }
    }

    private func tallyLine(_ count: Int, _ words: String, _ detail: String, tap: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(count)").font(.system(size: 16, weight: .bold)).foregroundColor(tap ? FieldLook.onGo : FieldLook.text)
                .frame(minWidth: 30).padding(.horizontal, 6).padding(.vertical, 2).background(tap ? FieldLook.go : FieldLook.line).clipShape(RoundedRectangle(cornerRadius: 6))
            Text(words).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
            Spacer(minLength: 8)
            Text(detail).font(.system(size: 14)).foregroundColor(FieldLook.quiet).lineLimit(1)
            if tap { Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.go) }
        }
        .padding(.vertical, tap ? 4 : 0)
    }

    /// The unit's flow estimate, as its own Flow card shows it: gallons, then each product that is set up. He can
    /// reset it here (two taps: a stray thumb must not wipe numbers he has not written down), or open the unit's
    /// own page for everything else.
    @ViewBuilder
    private var totalsLine: some View {
        if units.unit != nil, let totals = units.totals {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Flow estimate").font(.system(size: 13)).foregroundColor(FieldLook.quiet)
                        ForEach(UnitStrip.totalsLines(totals), id: \.self) { line in
                            HStack(spacing: 8) {
                                Text(line.label).font(.system(size: 15)).foregroundColor(FieldLook.quiet)
                                Text(line.amount).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                            }
                        }
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 8) {
                        Button(action: tapReset) {
                            Text(units.resetting ? "Resetting\u{2026}" : resetArmed ? "Tap again to reset" : "Reset").font(.system(size: 15, weight: .bold))
                                .foregroundColor(resetArmed ? FieldLook.panel : FieldLook.text)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(resetArmed ? FieldLook.bad : Color.clear).clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(resetArmed ? FieldLook.bad : FieldLook.line, lineWidth: 1))
                        }
                        .disabled(units.resetting)
                        .accessibilityIdentifier("unit-reset")
                        Button(action: openPage) {
                            HStack(spacing: 6) {
                                Text("Open the unit's page").font(.system(size: 14, weight: .semibold))
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold))
                            }
                            .foregroundColor(FieldLook.go)
                        }
                        .accessibilityIdentifier("unit-totals")
                    }
                }
                if let before = units.beforeReset {
                    Text("Before reset: " + UnitStrip.totalsWords(before)).font(.system(size: 13)).foregroundColor(FieldLook.quiet)
                        .accessibilityIdentifier("unit-before-reset")
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
        }
    }

    /// The first tap arms the reset for a few seconds; the second, inside that time, resets.
    private func tapReset() {
        if resetArmed {
            resetArmed = false
            Task { await units.resetTotals() }
            return
        }
        resetArmed = true
        let armedAt = Date()
        resetArmedAt = armedAt
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if resetArmedAt == armedAt { resetArmed = false }
        }
    }

    private var takingLine: some View {
        HStack(spacing: 10) {
            ProgressView().tint(FieldLook.text)
            Text("Taking the log from " + (units.unit?.name ?? "the unit") + "\u{2026}").font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
            Text("Keep the iPad near the unit.").font(.system(size: 14)).foregroundColor(FieldLook.quiet)
            Spacer()
            TimelineView(.periodic(from: Date(), by: 1)) { clock in
                Text(UnitStrip.seconds(since: units.takingSince, now: clock.date)).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
            }
        }
        .accessibilityIdentifier("unit-taking")
    }

    private var saidLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if units.saidColor == "green" {
                Text("Sent").font(.system(size: 13, weight: .bold)).foregroundColor(onGreen)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(FieldLook.on).clipShape(RoundedRectangle(cornerRadius: 6))
            }
            Text(units.said).font(.system(size: 15, weight: .semibold))
                .foregroundColor(units.saidColor == "red" ? FieldLook.bad : units.saidColor == "amber" ? amber : FieldLook.text)
        }
        .accessibilityIdentifier("unit-said")
    }

    private var waitingLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(UnitStore.waitingWords(units.waiting.count)).font(.system(size: 13, weight: .bold)).foregroundColor(onAmber)
                .padding(.horizontal, 8).padding(.vertical, 3).background(amber).clipShape(RoundedRectangle(cornerRadius: 6))
            Text(UnitStrip.waitingDetail(units.waiting, sending: units.sending)).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
        }
        .accessibilityIdentifier("unit-waiting")
    }

    private var unitLine: some View {
        HStack(spacing: 10) {
            if let unit = units.unit {
                VStack(alignment: .leading, spacing: 2) {
                    Text(unit.name).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
                    Text(UnitStrip.unitDetail(unit, mine: mine, lastTaken: units.lastTaken, now: Date())).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                }
                Spacer()
                // The unit will not hand its log over while a valve is open: said on the button, before he taps.
                Button(action: { Task { await units.takeLog() } }) {
                    Text(UnitStrip.takeWords(valveOpen: units.valveOpen)).font(.system(size: 16, weight: .bold)).foregroundColor(units.valveOpen ? FieldLook.quiet : FieldLook.onGo)
                        .padding(.horizontal, 16).padding(.vertical, 10).background(units.valveOpen ? FieldLook.line : FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .disabled(units.valveOpen)
                .accessibilityIdentifier("unit-take")
            } else {
                Text("No unit in reach. Join your unit's Wi-Fi to take its log.").font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                Spacer()
            }
        }
        .accessibilityIdentifier("unit-line")
    }

    // The words, kept apart from the screen so a test can read them.

    static func cleanWords(_ count: Int) -> String { count == 1 ? "spray touched one source" : "sprays, one source each" }
    static func mixedWords(_ count: Int) -> String { count == 1 ? "spray touched more than one source" : "sprays touched more than one source" }
    static func noSourceWords(_ count: Int) -> String { count == 1 ? "spray touched no source" : "sprays touched no source" }

    /// "Field 11, Field 12, North ditch", or "Field 11, Field 12 and 3 more" when there are more than three.
    static func names(_ all: [String]) -> String {
        if all.count <= 3 { return all.joined(separator: ", ") }
        return all.prefix(2).joined(separator: ", ") + " and \(all.count - 2) more"
    }

    static func atWords(_ count: Int) -> String { count == 1 ? "spray to place" : "sprays to place" }
    struct TotalsLine: Hashable {
        let label: String
        let amount: String
    }

    /// The flow estimate, a line for each number, worded and rounded as on the unit's own Flow card:
    /// "Gallons 12.44", "Chem 1 (BTI) 38.04 oz". A tech copies these numbers down, so they must read the same
    /// in both places.
    static func totalsLines(_ totals: UnitTotals) -> [TotalsLine] {
        [TotalsLine(label: "Gallons", amount: String(format: "%.2f", totals.gallons))]
            + totals.products.map { TotalsLine(label: productLabel($0), amount: String(format: "%.2f oz", $0.ounces)) }
    }

    /// "Chem 1" or "Chem 1 (BTI)", as the unit's own card labels a product.
    static func productLabel(_ product: UnitProduct) -> String {
        "Chem \(product.line)" + (product.name.isEmpty ? "" : " (\(product.name))")
    }

    /// The same on one line: "12.44 gal · Chem 1 (BTI) 38.04 oz · Chem 2 6.20 oz".
    static func totalsWords(_ totals: UnitTotals) -> String {
        ([String(format: "%.2f gal", totals.gallons)] + totals.products.map { productLabel($0) + String(format: " %.2f oz", $0.ounces) }).joined(separator: " \u{00B7} ")
    }

    static func takeWords(valveOpen: Bool) -> String { valveOpen ? "Close the valve first" : "Take the log" }

    /// Under the count: whose sprays these are, whether the app is still reading them, and what sends his answers.
    /// needLog: how many answers wait for the unit's next log. toGo: how many go by themselves (the Hub already
    /// holds those sprays).
    static func watchWords(_ unit: UnitIdentity?, inReach: Bool, needLog: Int, toGo: Int) -> String {
        guard let unit = unit else { return "" }
        let going = toGo > 0 ? " Your answers go to the Hub by themselves, in a moment." : ""
        if inReach { return unit.name + " \u{00B7} counting as you work. " + (needLog > 0 ? "Take the log to send your answers." : toGo > 0 ? going.trimmingCharacters(in: .whitespaces) : "Tap a line to answer.") }
        return unit.name + " \u{00B7} not in reach now. This is the count up to when it last was." + (needLog > 0 ? " Your answers go after its next log." : going)
    }

    static func unitDetail(_ unit: UnitIdentity, mine: [String], lastTaken: Double?, now: Date) -> String {
        var parts = [UnitStore.isMine(unit, mine: mine) ? "one of your units" : "NOT one of your units today"]
        let taken = UnitStore.lastTakenWords(lastTaken, now: now)
        if !taken.isEmpty { parts.append(taken) }
        return parts.joined(separator: " \u{00B7} ")
    }

    static func waitingDetail(_ waiting: [WaitingLog], sending: Bool) -> String {
        if sending { return "Sending\u{2026}" }
        let names = Array(Set(waiting.map { $0.name })).sorted().joined(separator: ", ")
        let why = waiting.first(where: { !$0.said.isEmpty })?.said ?? "It sends by itself when there is signal."
        return names.isEmpty ? why : names + " \u{00B7} " + why
    }

    static func seconds(since start: Date?, now: Date) -> String {
        guard let start = start else { return "" }
        return "\(max(0, Int(now.timeIntervalSince(start)))) s"
    }
}
