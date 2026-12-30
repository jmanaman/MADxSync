//
//  UnitStrip.swift
//  MADxSync
//
//  THE STRIP UNDER THE MAP.
//
//  A tech has ONE job here: say what he treated. So the strip has one bright
//  button at a time, and the bright button is always the next thing to do:
//
//      [ Check 3 sprays ]             one button: the truck's day page opens.
//                                     Saving that page sends, log and all.
//      [ Send to the Hub ]            (a DOT: [ Pull your work ]) for when Save
//                                     could not send: he was away from the truck,
//                                     its valve was open, or the truck sprayed
//                                     with nothing to check. A line under it says
//                                     what it is for right now. (No "1" and "2"
//                                     since App 31d: sending is not a second step.)
//
//  and ONE line above them that says where things stand, in his words:
//  "Sending to the Hub…", "All done. Everything is at the Hub.", "Saved on this
//  iPad. It sends by itself when there is signal."
//
//  WHAT IT NEVER SHOWS: logs, rows, receipts, "sent" badges, how many of anything
//  are queued. That is the app's work, not his. (Redesigned Dec 24 2026: the
//  strip before this showed all of it, with the send button as the biggest thing
//  before anything was answered, and nobody could tell what to do first.)
//
//  WHAT IT ALWAYS SHOWS: anything that needs a person. A unit the office has to
//  add, a file the Hub would not take, a valve that has to be closed.
//
//  All of that is decided in one place, UnitStrip.plan(), which draws nothing, so
//  a test can read every line of it.
//
//  Under them: the unit's flow estimate (App 9).
//
//  Added Dec 23 2026 with App 4. Redesigned Dec 24 2026 (App 10).
//

import Foundation
import SwiftUI

/// Everything the strip is told.
struct StripFacts {
    var toAnswer = 0                // sprays waiting for his answer, of every kind
    var names = ""                  // the sources they touched, for beside the button
    var answered = 0                // sprays he has answered that the Hub does not hold yet
    var needLog = 0                 // how many of those go only with the unit's log
    var toGo = 0                    // how many are going by themselves (the Hub already holds those sprays)
    var noSource = 0                // sprays that touched no source and are not in a log the Hub holds
    var asksNow = false             // the district's "close by" distance is known here: "What was it at?" is asked before the send
    var unitName = ""               // the unit whose sprays these are ("" when none has been seen)
    var inReach = false             // that unit is in reach now
    var dot = false                 // what is in reach is a DOT: its log can be sent, and nothing of it is counted here
    var reachName = ""              // the name of whatever is in reach (the truck unit, or the DOT)
    var valveOpen = false
    var taking = false              // the unit's log is being read now
    var sending = false             // a log is on its way to the Hub now
    var waitingLogs = 0             // logs read off a unit and not yet at the Hub
    var waitingWhy = ""             // why the oldest of them has not gone, if the Hub said
    var hasNew = false              // the unit has sprayed since its log was last read
    var anySprays = false           // the app has seen at least one spray of this unit
    var hubSaid = ""                // what the Hub made of his answers
    var sendWait = SendWait.none    // why answers kept here have not gone yet (HubRound.wait)
    var sendAt = ""                 // ... and, when they go by themselves at a set time, that time: "1:36 PM"
    var trouble = ""                // something a person has to deal with
    var troubleIsBad = false        // ... red (not taken) rather than amber (held for the office)
    var troubleIsGood = false       // ... not trouble at all: good news he is to know ("DOT-0824 is at the Hub.")
}

/// What the strip shows.
struct StripPlan: Equatable {
    enum Kind: Equatable { case nothing, busy, good, warn, bad }
    var status = ""
    var kind = Kind.nothing
    var answer: String?             // the Answer button's words; nil: nothing to answer
    var answeredLine: String?       // "3 sprays answered", when there is nothing left to answer
    var send: String?               // the Send button's words; nil: no unit in reach to send from
    var sendBright = false          // it is the next thing to do
    var sendWorks = false
    var sendHint: String?           // (App 31d) under a truck's Send button: what the button is for, right now
    var note: String?
}

struct UnitStrip: View {
    @ObservedObject var units: UnitStore
    let mine: [String]              // the serials of the units he picked for today
    let facts: StripFacts
    var dotWork = ""                // a DOT's work waiting for his answers, in one line (Field/DotWork.swift); empty: none
    var dotCheck = ""               // the button that opens that DOT's review ("Check DOT-4A08 work")
    var checkDot: () -> Void = {}
    var truckNote = ""              // beside the Check button: "Your day page is not saved yet."
    let answer: () -> Void          // he tapped "Check 3 sprays": the truck's day page opens (App 31c)
    let change: () -> Void          // he tapped "Change an answer"
    let openPage: () -> Void        // he tapped "Open the unit's page"
    var phone = false               // laid out for a phone (Field/Phone.swift): folded until he opens it
    var dayOpen = false             // ... and the Day Page is open: only what is wrong is shown

    @State private var open = false                 // a phone: he opened all of the strip
    @State private var resetArmed = false
    @State private var resetArmedAt: Date?

    private let amber = Color(red: 0xf5 / 255, green: 0x9e / 255, blue: 0x0b / 255)

    var body: some View {
        let plan = UnitStrip.plan(facts)
        if phone && dayOpen {
            // The Day Page has the screen. The strip says only what a person has to deal with.
            if !plan.status.isEmpty && (plan.kind == .bad || plan.kind == .warn || plan.kind == .busy) {
                statusLine(plan)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FieldLook.back.ignoresSafeArea(edges: .bottom))
                    .accessibilityIdentifier("unit-strip")
            }
        } else if phone && !open {
            folded(plan)
        } else {
            whole(plan)
        }
    }

    /// A PHONE'S STRIP, FOLDED (App 34): where things stand, the one thing to do next, and the unit with its flow
    /// estimate on one line. A tap on that line opens all of the strip. Nothing he must know is left off it.
    private func folded(_ plan: StripPlan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !plan.status.isEmpty { statusLine(plan) }
            if let words = plan.answer {
                nextButton(words, id: "strip-answer", tap: answer)
                if !truckNote.isEmpty { Text(truckNote).font(.system(size: 14)).foregroundColor(FieldLook.quiet).accessibilityIdentifier("strip-note-1") }
            } else if !dotWork.isEmpty && !dotCheck.isEmpty {
                nextButton(dotCheck, id: "dot-check", tap: checkDot)
            } else if let words = plan.send, plan.sendBright {
                nextButton(words, id: "strip-send", tap: { Task { await units.takeLog() } }).disabled(!plan.sendWorks)
            }
            if !dotWork.isEmpty {
                Text(dotWork).font(.system(size: 14)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("dot-work")
            }
            Button(action: { open = true }) {
                HStack(spacing: 8) {
                    Text(Phone.stripLine(name: units.unit?.name, totals: units.totals)).font(.system(size: 14, weight: .semibold))
                        .foregroundColor(units.unit == nil ? FieldLook.quiet : FieldLook.text).lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.up").font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.go)
                }
                .frame(minHeight: 36).contentShape(Rectangle())
            }
            .accessibilityLabel(Phone.stripOpenWords)
            .accessibilityIdentifier("strip-open")
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FieldLook.back.ignoresSafeArea(edges: .bottom))
        .accessibilityIdentifier("unit-strip")
    }

    private func nextButton(_ words: String, id: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.onGo).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 48).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityIdentifier(id)
    }

    /// All of the strip: an iPad's, and a phone's once he has opened it (with a line to fold it again).
    private func whole(_ plan: StripPlan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if phone {
                Button(action: { open = false }) {
                    HStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.go)
                    }
                    .frame(minHeight: 28).contentShape(Rectangle())
                }
                .accessibilityLabel(Phone.stripFoldWords)
                .accessibilityIdentifier("strip-fold")
            }
            if !plan.status.isEmpty { statusLine(plan) }
            if plan.answer != nil || plan.answeredLine != nil { answerRow(plan) }
            unitRow(plan)
            if !dotWork.isEmpty {
                HStack(spacing: 12) {
                    // (No button while his answers wait on this iPad: the review opens again once they have gone.)
                    if !dotCheck.isEmpty {
                        Button(action: checkDot) {
                            Text(dotCheck).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.onGo)
                                .padding(.horizontal, 18).padding(.vertical, 11).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .accessibilityIdentifier("dot-check")
                    }
                    Text(dotWork).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("dot-work")
                    Spacer(minLength: 0)
                }
            }
            if let note = plan.note { Text(note).font(.system(size: 13)).foregroundColor(FieldLook.quiet).accessibilityIdentifier("strip-note") }
            totalsLine
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FieldLook.back.ignoresSafeArea(edges: .bottom))
        .accessibilityIdentifier("unit-strip")
    }

    /// Where things stand, in one line.
    private func statusLine(_ plan: StripPlan) -> some View {
        HStack(spacing: 10) {
            if plan.kind == .busy { ProgressView().tint(FieldLook.text) }
            if plan.kind == .good { Image(systemName: "checkmark.circle.fill").font(.system(size: 18)).foregroundColor(FieldLook.on) }
            Text(plan.status).font(.system(size: 16, weight: .bold))
                .foregroundColor(plan.kind == .good ? FieldLook.on : plan.kind == .bad ? FieldLook.bad : plan.kind == .warn ? amber : FieldLook.text)
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("strip-status")
    }

    /// His sprays to check: one button, the truck's day page. (No "1" and "2" since App 31d: Save on the day page
    /// sends, so sending is no longer a second step he has to do.)
    private func answerRow(_ plan: StripPlan) -> some View {
        HStack(spacing: 10) {
            if let words = plan.answer {
                Button(action: answer) {
                    Text(words).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                        .padding(.horizontal, 22).padding(.vertical, 12).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityIdentifier("strip-answer")
                // (His day page is not saved yet: that is said here, in place of the sources' names.)
                Text(truckNote.isEmpty ? facts.names : truckNote).font(.system(size: 14)).foregroundColor(FieldLook.quiet).lineLimit(1)
                    .accessibilityIdentifier("strip-note-1")
                Spacer(minLength: 0)
            } else if let words = plan.answeredLine {
                Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundColor(FieldLook.on)
                Text(words).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                Spacer(minLength: 8)
            }
            if facts.answered > 0 {
                Button(action: change) {
                    Text("Change an answer").font(.system(size: 14)).underline().foregroundColor(FieldLook.quiet)
                }
                .accessibilityIdentifier("strip-change")
            }
        }
    }

    /// The unit in reach, and the one button that reads its log and sends everything. Under a truck's, a line
    /// says what the button is for right now.
    private func unitRow(_ plan: StripPlan) -> some View {
        HStack(spacing: 10) {
            if let unit = units.unit {
                VStack(alignment: .leading, spacing: 2) {
                    Text(unit.name).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
                    if unit.dot {
                        HStack(spacing: 12) {
                            Text(UnitStrip.dotDetail(battery: units.battery)).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                            Button(action: openPage) {
                                Text(UnitStrip.dotPageWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.go)
                            }
                            .accessibilityIdentifier("dot-page")
                        }
                    } else {
                        Text(UnitStrip.unitDetail(unit, mine: mine)).font(.system(size: 14))
                            .foregroundColor(UnitStore.isMine(unit, mine: mine) ? FieldLook.quiet : amber)
                    }
                }
                Spacer()
                if let words = plan.send {
                  VStack(alignment: .trailing, spacing: 4) {
                    Button(action: { Task { await units.takeLog() } }) {
                        Text(words).font(.system(size: plan.sendBright ? 18 : 16, weight: .bold))
                            .foregroundColor(plan.sendBright ? FieldLook.onGo : plan.sendWorks ? FieldLook.text : FieldLook.quiet)
                            .padding(.horizontal, plan.sendBright ? 22 : 16).padding(.vertical, plan.sendBright ? 12 : 9)
                            .background(plan.sendBright ? FieldLook.go : Color.clear).clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(plan.sendBright ? FieldLook.go : FieldLook.line, lineWidth: 1))
                    }
                    .disabled(!plan.sendWorks)
                    .accessibilityIdentifier("strip-send")
                    if let hint = plan.sendHint {
                        Text(hint).font(.system(size: 13, weight: plan.sendBright ? .semibold : .regular))
                            .foregroundColor(plan.sendBright ? FieldLook.text : FieldLook.quiet)
                            .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("strip-send-hint")
                    }
                  }
                }
            } else {
                Text(UnitStrip.noUnitWords).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                Spacer()
            }
        }
        .accessibilityIdentifier("unit-line")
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

    // MARK: - What the strip shows, decided here and drawn above

    static let noUnitWords = "No unit in reach. Join your unit's Wi-Fi to see its sprays, or your DOT's to send its log."
    static let dotBusyWords = "Stop the breadcrumb first"
    static let dotPageWords = "Open the DOT's page"
    /// Under a DOT's name: "DOT · battery 82%".
    static func dotDetail(battery: Int?) -> String { battery.map { "DOT \u{00B7} battery \($0)%" } ?? "DOT" }
    static let sendingWords = "Pulling your work\u{2026}"
    // (App 31b) A TRUCK'S BUTTON SAYS WHAT HE SEES. A truck's sprays are on the screen before anything is sent, so
    // "pull" means nothing to him there: what the button does is send them to the Hub. A DOT's work is not on the
    // iPad until it is pulled, so its button keeps its words.
    static let truckSendWords = "Send to the Hub"
    static let truckSendingWords = "Sending to the Hub\u{2026}"
    static let notSentWords = "Saved, not sent yet."
    static let sendHintLit = "Not at the Hub yet. Tap to send."
    static let sendHintSave = "Save does this for you."
    static let sendHintNothing = "Nothing new to send."
    static func sendWords(dot: Bool) -> String { dot ? "Pull your work" : truckSendWords }
    static let savedWords = "Saved on \(Phone.here). It sends by itself when there is signal."
    static let doneWords = "All done. Everything is at the Hub."

    static func plan(_ f: StripFacts) -> StripPlan {
        var plan = StripPlan()

        // His sprays to check.
        if f.toAnswer > 0 { plan.answer = f.toAnswer == 1 ? "Check 1 spray" : "Check \(f.toAnswer) sprays" }
        else if f.answered > 0 { plan.answeredLine = f.answered == 1 ? "1 spray answered" : "\(f.answered) sprays answered" }

        // Sending. It is worth it when the unit has sprayed since its log was last read, or he has answers
        // that go only with that log. It is the NEXT thing to do when nothing is left to answer. It still works
        // with sprays unanswered: a tech who is unsure of one spray must not be kept from sending the rest.
        let worth = f.hasNew || f.needLog > 0
        if f.dot {
            // A DOT in reach: he joined its Wi-Fi to send its log, so that is the thing to do. The app counts
            // nothing of a DOT, so it cannot say whether there is anything new: the button is simply there.
            plan.send = f.valveOpen ? dotBusyWords : "Pull your work"
            plan.sendWorks = !f.valveOpen && !f.taking
            plan.sendBright = plan.sendWorks
        } else if f.inReach {
            plan.send = f.valveOpen ? "Close the valve first" : truckSendWords
            plan.sendWorks = !f.valveOpen && !f.taking
            plan.sendBright = plan.sendWorks && worth && f.toAnswer == 0
            // WHAT THE BUTTON IS FOR, RIGHT NOW (App 31d). Save on the day page sends, so most days he never taps this.
            // Lit: something of his is not at the Hub, and this sends it. Not lit: he is told why he can leave it alone.
            if !f.valveOpen && !f.taking {
                plan.sendHint = plan.sendBright ? sendHintLit : f.toAnswer > 0 ? sendHintSave : sendHintNothing
            }
        }

        // The one line. The first of these that is true.
        if f.taking {
            let name = !f.reachName.isEmpty ? f.reachName : f.unitName
            plan.status = "Reading " + (name.isEmpty ? "the unit" : name) + "\u{2026} Stay near it."; plan.kind = .busy
        } else if !f.trouble.isEmpty {
            plan.status = f.trouble; plan.kind = f.troubleIsGood ? .good : f.troubleIsBad ? .bad : .warn
        } else if f.waitingLogs > 0 && f.sending {
            plan.status = f.dot ? sendingWords : truckSendingWords; plan.kind = .busy
        } else if f.waitingLogs > 0 {
            plan.status = f.waitingWhy.isEmpty ? savedWords : "Saved on \(Phone.here). " + f.waitingWhy; plan.kind = .warn
        } else if f.toGo > 0 {
            // A truck's answers on their way. IT NEVER JUST SPINS (App 35): when they are not going now, it says why
            // and when they will.
            switch f.sendWait {
            case .needUnit:
                // (He must be ON the unit's own Wi-Fi for the button to work: said, because it is the step that gets missed.)
                plan.status = notSentWords + " Join " + (f.unitName.isEmpty ? "your unit" : f.unitName) + "'s Wi-Fi, then tap " + truckSendWords + "."; plan.kind = .warn
            case .until(_, let hubAsked):
                plan.status = notSentWords + (hubAsked ? " The Hub asked the app to wait." : "") + (f.sendAt.isEmpty ? " It sends by itself soon." : " It sends by itself at " + f.sendAt + "."); plan.kind = .warn
            case .none, .soon:
                plan.status = truckSendingWords; plan.kind = .busy
            }
        } else if !f.hubSaid.isEmpty {
            plan.status = f.hubSaid; plan.kind = .good
        } else if f.needLog > 0 && !f.inReach {
            plan.status = "Saved on \(Phone.here). Join " + (f.unitName.isEmpty ? "your unit" : f.unitName) + "'s Wi-Fi, then tap " + truckSendWords + "."; plan.kind = .warn
        } else if f.anySprays && f.toAnswer == 0 && f.answered == 0 && !worth {
            plan.status = doneWords; plan.kind = .good
        }

        // Sprays that touched nothing: which of them he is asked about depends on how far "close by" reaches for
        // his district. Since Hub 429 the app is told that distance with the map and asks at once (those sprays are
        // among what is to answer; the rest have nothing close by, and there is nothing to say about them).
        // With an older Hub the app only learns it with the Hub's view of the log: then he is told he may be asked.
        if f.noSource > 0 && !f.asksNow {
            plan.note = (f.noSource == 1 ? "1 spray touched no source." : "\(f.noSource) sprays touched no source.") + " You may be asked what it was at after you send."
        }
        return plan
    }

    /// Has the unit sprayed since its log was last read? newestSprayMs: when its newest spray began.
    /// lastTaken: what the unit says (seconds since 1970; 0: never; 1: it did not know the time).
    static func hasNew(newestSprayMs: Double?, lastTaken: Double?) -> Bool {
        guard let newest = newestSprayMs else { return false }
        guard let taken = lastTaken, taken > 1 else { return true }
        return newest / 1000 > taken
    }

    // The words, kept apart from the screen so a test can read them.

    /// "Field 11, Field 12, North ditch", or "Field 11, Field 12 and 3 more" when there are more than three.
    static func names(_ all: [String]) -> String {
        if all.count <= 3 { return all.joined(separator: ", ") }
        return all.prefix(2).joined(separator: ", ") + " and \(all.count - 2) more"
    }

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

    static func unitDetail(_ unit: UnitIdentity, mine: [String]) -> String {
        UnitStore.isMine(unit, mine: mine) ? "one of your units" : "NOT one of your units today"
    }
}
