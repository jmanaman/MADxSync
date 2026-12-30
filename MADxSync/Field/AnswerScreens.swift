//
//  AnswerScreens.swift
//  MADxSync
//
//  WHAT HE HAS ANSWERED AND NOT YET SENT, where he can take an answer back.
//
//  A truck's sprays are checked on its day page (Field/TruckDay.swift; since App 31c it is the only way). Saving a
//  day writes an answer for every spray on it. This screen lists the answers still on this iPad. "Take back" puts a
//  spray back among those to check: it is on its day page again.
//
//  Nothing is sent to the Hub from this screen: that happens by itself once the Hub holds the unit's log
//  (HubReview.swift).
//
//  Added Dec 23 2026 with App 6. The list review's three question screens were taken out Dec 28 2026 (App 31c).
//

import Foundation
import SwiftUI
import UIKit

/// Which answer screen is open.
enum AnswerSheet: Equatable {
    case answered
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

// MARK: - What he has answered and not yet sent

struct AnsweredSheet: View {
    @ObservedObject var store: FieldStore
    let close: () -> Void
    @State private var trouble = ""

    var body: some View {
        AnswerFrame {
            Text(Answers.answeredWords(store.answers.count)).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
            Text("Kept on \(Phone.here) until the Hub has the unit's log. Take one back to check it again on its day page.").font(.system(size: 15)).foregroundColor(FieldLook.quiet)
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

    struct Line: Hashable {
        let yes: Bool
        let words: String
    }

    /// What he said about one spray, a line for each source: what it touched, then what he put it on himself.
    static func lines(_ answer: SprayAnswer) -> [Line] {
        var out = answer.said.map { Line(yes: $0.treated, words: $0.name) }
        if let picks = answer.picks {
            if picks.isEmpty { out.append(Line(yes: false, words: "Not at a source")) }
            for p in picks { out.append(Line(yes: true, words: p.name + " \u{00B7} you put it there")) }
        }
        return out
    }

    private func row(_ answer: SprayAnswer) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text([Answers.timeWords(answer.start), Answers.gallonsWords(answer.gallons)].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "))
                    .font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                ForEach(AnsweredSheet.lines(answer), id: \.self) { line in
                    HStack(spacing: 6) {
                        Text(line.yes ? "Yes" : "No").font(.system(size: 14, weight: .bold)).foregroundColor(line.yes ? FieldLook.on : FieldLook.bad).frame(width: 34, alignment: .leading)
                        Text(line.words).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                    }
                }
            }
            Spacer()
            Button(action: {
                if store.takeBack(answer.start) { trouble = ""; if store.answers.isEmpty { close() } }
                else { trouble = "\(Phone.hereCap) would not change that. Try again." }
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
