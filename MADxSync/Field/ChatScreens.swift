//
//  ChatScreens.swift
//  MADxSync
//
//  THE CHAT ON A SOURCE'S CARD.
//
//  It draws what Chat.swift decides: the lines (his own still on this iPad first,
//  then the Hub's, newest on top), the newest three and "Show older", one box and
//  Send, and "Clear" on each line, which asks once. Laid out as the field page lays
//  it out (the Hub's js/fieldPage.js, _chatBox). It is the LAST thing on the card,
//  after "Mark it", so marking never moves.
//
//  Added Dec 24 2026 with App 16.
//

import SwiftUI

struct ChatBox: View {
    let lines: [ShownChat]
    let note: String                              // what stands in place of the lines when there are none to show (yet)
    let say: (String) -> Bool                     // he tapped Send. False: this iPad would not keep it
    let clear: (ShownChat) async -> Bool          // he cleared a line. False: no signal, not cleared

    @State private var typed = ""
    @State private var older = false              // he asked for the older lines
    @State private var asking: String?            // the line he is being asked about: "Clear this line?"
    @State private var askWords = Chat.askWords
    @State private var clearing = false
    @State private var said = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Chat.headWords).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text).accessibilityIdentifier("chat-head")
            if !note.isEmpty {
                Text(note).font(.system(size: 14)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("chat-note")
            }
            if older {
                // Every line: in a box of its own that scrolls, so the card does not grow off the screen.
                ScrollView { rows(lines) }.frame(maxHeight: 230)
            } else {
                rows(Array(lines.prefix(Chat.shown)))
                if lines.count > Chat.shown {
                    Button(action: { older = true }) {
                        Text(Chat.olderWords(lines.count - Chat.shown)).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.go)
                            .frame(minHeight: 40)
                    }
                    .accessibilityIdentifier("chat-older")
                }
            }
            HStack(spacing: 8) {
                TextField(Chat.writeWords, text: $typed)
                    .font(.system(size: 16)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 10).frame(minHeight: 44)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                    .submitLabel(.send)
                    .onSubmit(send)
                    .onChange(of: typed) { _, now in if now.count > Chat.most { typed = String(now.prefix(Chat.most)) } }
                    .accessibilityIdentifier("chat-words")
                Button(action: send) {
                    Text(Chat.sendWords).font(.system(size: 16, weight: .bold)).foregroundColor(ready ? FieldLook.onGo : FieldLook.quiet)
                        .padding(.horizontal, 16).frame(height: 44)
                        .background(ready ? FieldLook.go : FieldLook.panel).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .disabled(!ready)
                .accessibilityIdentifier("chat-send")
            }
            if !said.isEmpty {
                Text(said).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.bad).accessibilityIdentifier("chat-said")
            }
        }
        .padding(.top, 10)
        .accessibilityIdentifier("chat")
    }

    private var ready: Bool { !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func send() {
        guard ready else { return }
        if say(typed) { typed = ""; said = "" } else { said = Chat.notKeptWords }
    }

    private func rows(_ shown: [ShownChat]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(shown) { line in row(line) }
        }
    }

    /// One line: its words, who and when, and "Clear", which asks once on the line itself.
    private func row(_ line: ShownChat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(line.words).font(.system(size: 16)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline) {
                Text(Chat.footWords(line, now: Date())).font(.system(size: 13)).foregroundColor(line.refused ? FieldLook.bad : FieldLook.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Button(action: { asking = line.id; askWords = Chat.askWords }) {
                    Text(Chat.clearWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.go).frame(minWidth: 44, minHeight: 32)
                }
                .accessibilityIdentifier("chat-clear")
            }
            if asking == line.id {
                HStack(spacing: 10) {
                    Text(askWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.text)
                    Button(action: {
                        guard !clearing else { return }
                        clearing = true
                        Task {
                            let cleared = await clear(line)
                            clearing = false
                            if cleared { asking = nil } else { askWords = Chat.notClearedWords }
                        }
                    }) {
                        Text(clearing ? Chat.clearingWords : Chat.clearWords).font(.system(size: 14, weight: .bold)).foregroundColor(.white)
                            .padding(.horizontal, 12).frame(height: 36).background(FieldLook.practice).clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .accessibilityIdentifier("chat-yes")
                    Button(action: { if !clearing { asking = nil } }) {
                        Text(Chat.keepWords).font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.text)
                            .padding(.horizontal, 12).frame(height: 36)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
                    }
                    .accessibilityIdentifier("chat-no")
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FieldLook.panel)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        // (Still on this iPad: a dashed edge, as a mark that has not gone is dashed.)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(line.refused ? FieldLook.bad : FieldLook.line,
                                                         style: StrokeStyle(lineWidth: 1, dash: line.waiting ? [5, 4] : [])))
    }
}
