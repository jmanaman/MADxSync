//
//  AnswerScreens.swift
//  MADxSync
//
//  THE SCREENS HE ANSWERS ON (App 6). They open when he taps a line of the count.
//  They never open by themselves.
//
//    1. Sprays that touched one source each: the sources in one list, already
//       ticked. He unticks any he did not treat, and saves with one tap.
//    2. A spray that touched more than one source: asked by itself, Yes or No for
//       every source. A source the swath barely touched starts at No.
//    3. What he has answered and not yet sent, where he can take an answer back.
//
//  The words are the Hub's review's own ("Did you treat these?", "Untick any you
//  did not treat.", "Which did you treat? Tap Yes or No for every one."), so a
//  tech who has done the review on the upload page reads the same thing here.
//
//  "Not now" is on every one. What he says is kept on the iPad (Answers.swift).
//  Nothing is sent to the Hub from these screens.
//
//  Added Dec 23 2026 with App 6.
//

import Foundation
import SwiftUI
import UIKit

/// Which answer screen is open.
enum AnswerSheet: Equatable {
    case clean, mixed, answered
}

/// The frame every answer screen sits in.
struct AnswerFrame<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(16)
            .frame(maxWidth: 560, alignment: .leading)
            .background(FieldLook.back)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
            .padding(.horizontal, 12)
    }
}

private struct QuietButton: View {
    let words: String
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(words).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text).frame(maxWidth: .infinity).padding(.vertical, 10)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
        }
    }
}

// MARK: - 1. Sprays that touched one source each

struct CleanAnswerSheet: View {
    @ObservedObject var store: FieldStore
    let close: () -> Void
    @State private var no: Set<String> = []
    @State private var said = ""

    var body: some View {
        let groups = Answers.groups(store.toAnswer.clean)
        let count = store.toAnswer.clean.count
        AnswerFrame {
            Text("\(count) " + UnitStrip.cleanWords(count) + ". Already ticked for you.").font(.system(size: 14)).foregroundColor(FieldLook.quiet)
            Text(groups.count == 1 ? "Did you treat this?" : "Did you treat these?").font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
            Text("Untick any you did not treat.").font(.system(size: 15)).foregroundColor(FieldLook.text)
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(groups) { group in
                        row(group, on: !no.contains(group.id))
                    }
                }
            }
            .frame(maxHeight: 300)
            if !said.isEmpty { Text(said).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad) }
            Button(action: { save(groups) }) {
                Text(Answers.saveWords(ticked: groups.filter { !no.contains($0.id) }.count, of: groups.count)).modifier(GoButton())
            }
            .accessibilityIdentifier("clean-save")
            QuietButton(words: "Not now", tap: close)
        }
        .accessibilityIdentifier("clean-sheet")
    }

    private func row(_ group: CleanGroup, on: Bool) -> some View {
        Button(action: { if on { no.insert(group.id) } else { no.remove(group.id) }; said = "" }) {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.square.fill" : "square").font(.system(size: 26)).foregroundColor(on ? FieldLook.on : FieldLook.quiet)
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.source.name).font(.system(size: 17, weight: .bold)).foregroundColor(on ? FieldLook.text : FieldLook.quiet)
                    Text(Answers.groupWords(group)).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                }
                Spacer()
                Text(on ? "Yes" : "No").font(.system(size: 15, weight: .bold)).foregroundColor(on ? FieldLook.on : FieldLook.quiet)
            }
            .padding(.horizontal, 10).padding(.vertical, 10)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityLabel((on ? "Treated: " : "Not treated: ") + group.source.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func save(_ groups: [CleanGroup]) {
        if store.say(Answers.said(groups: groups, no: no, now: Date())) { close() }
        else { said = "This iPad would not keep that. Nothing was saved. Try again." }
    }
}

// MARK: - 2. A spray that touched more than one source

struct MixedAnswerSheet: View {
    @ObservedObject var store: FieldStore
    let close: () -> Void
    @State private var said: [String: Bool] = [:]
    @State private var forSpray = ""
    @State private var nudge = false
    @State private var trouble = ""

    var body: some View {
        if let spray = store.toAnswer.mixed.first {
            let now = forSpray == spray.start ? said : Answers.startingSaid(spray)
            let missing = Answers.missing(spray, now)
            AnswerFrame {
                Text(MixedAnswerSheet.leftWords(store.toAnswer.mixed.count) + " Answer Yes or No for each one.").font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                Text("Spray \u{00B7} " + Answers.timeWords(spray.start)).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
                if !Answers.gallonsWords(spray.gallons).isEmpty {
                    Text(Answers.gallonsWords(spray.gallons)).font(.system(size: 15)).foregroundColor(FieldLook.text)
                }
                Text(MixedAnswerSheet.question).foregroundColor(FieldLook.text)
                ForEach(spray.sources, id: \.id) { source in
                    row(source, answer: now[source.id], waiting: nudge && now[source.id] == nil) { value in
                        var next = now
                        next[source.id] = value
                        said = next; forSpray = spray.start; nudge = false; trouble = ""
                    }
                }
                if !trouble.isEmpty { Text(trouble).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad) }
                Button(action: { next(spray, now) }) {
                    Text(Answers.nextWords(missing: missing)).modifier(GoButton()).opacity(missing.isEmpty ? 1 : 0.45)
                }
                .accessibilityIdentifier("mixed-next")
                QuietButton(words: "Not now", tap: close)
            }
            .accessibilityIdentifier("mixed-sheet")
        }
    }

    private func row(_ source: TallySource, answer: Bool?, waiting: Bool, set: @escaping (Bool) -> Void) -> some View {
        let tint = Color(uiColor: HubColor.ui(source.color))
        return HStack(spacing: 10) {
            Text(source.letter).font(.system(size: 15, weight: .bold)).foregroundColor(tint)
                .frame(width: 30, height: 30).overlay(Circle().stroke(tint, lineWidth: 2))
            VStack(alignment: .leading, spacing: 2) {
                Text(source.name).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                if source.barely { Text("barely touched").font(.system(size: 14)).foregroundColor(FieldLook.quiet) }
            }
            Spacer()
            choice("Yes", picked: answer == true, color: FieldLook.on) { set(true) }
            choice("No", picked: answer == false, color: FieldLook.bad) { set(false) }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(waiting ? FieldLook.bad : FieldLook.line, lineWidth: waiting ? 2 : 1))
    }

    private func choice(_ words: String, picked: Bool, color: Color, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 16, weight: .bold)).foregroundColor(picked ? FieldLook.panel : FieldLook.text)
                .frame(minWidth: 52).padding(.vertical, 9)
                .background(picked ? color : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(picked ? color : FieldLook.line, lineWidth: 1))
        }
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private func next(_ spray: TallySpray, _ now: [String: Bool]) {
        guard let answer = Answers.said(spray: spray, said: now, now: Date()) else { nudge = true; return }       // tapped too early: the ones still waiting are ringed
        let last = store.toAnswer.mixed.count <= 1
        if store.say([answer]) {
            said = [:]; forSpray = ""; nudge = false
            if last { close() }
        } else {
            trouble = "This iPad would not keep that. Nothing was saved. Try again."
        }
    }

    /// "Which did you treat? Tap Yes or No for every one.", the first part bold, as on the Hub.
    static var question: AttributedString {
        var ask = AttributedString("Which did you treat?")
        ask.font = .system(size: 15, weight: .bold)
        var how = AttributedString(" Tap Yes or No for every one.")
        how.font = .system(size: 15)
        ask.append(how)
        return ask
    }

    static func leftWords(_ count: Int) -> String { count == 1 ? "1 spray to answer." : "\(count) sprays to answer." }
}

// MARK: - 3. What he has answered and not yet sent

struct AnsweredSheet: View {
    @ObservedObject var store: FieldStore
    let close: () -> Void
    @State private var trouble = ""

    var body: some View {
        AnswerFrame {
            Text(Answers.answeredWords(store.answers.count)).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
            Text("Kept on this iPad. Take one back to answer it again.").font(.system(size: 15)).foregroundColor(FieldLook.quiet)
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(store.answers.sorted { $0.start > $1.start }) { answer in
                        row(answer)
                    }
                }
            }
            .frame(maxHeight: 340)
            if !trouble.isEmpty { Text(trouble).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad) }
            QuietButton(words: "Close", tap: close)
        }
        .accessibilityIdentifier("answered-sheet")
    }

    private func row(_ answer: SprayAnswer) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text([Answers.timeWords(answer.start), Answers.gallonsWords(answer.gallons)].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))
                    .font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                ForEach(answer.said, id: \.id) { s in
                    HStack(spacing: 6) {
                        Text(s.treated ? "Yes" : "No").font(.system(size: 14, weight: .bold)).foregroundColor(s.treated ? FieldLook.on : FieldLook.bad).frame(width: 34, alignment: .leading)
                        Text(s.name).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                    }
                }
            }
            Spacer()
            Button(action: {
                if store.takeBack(answer.start) { trouble = ""; if store.answers.isEmpty { close() } }
                else { trouble = "This iPad would not change that. Try again." }
            }) {
                Text("Take back").font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 12).padding(.vertical, 8).overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
            }
            .accessibilityLabel("Take back the answer for the spray at " + Answers.timeWords(answer.start))
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
    }
}
