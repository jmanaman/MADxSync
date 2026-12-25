//
//  FlagScreens.swift
//  MADxSync
//
//  DROPPING A FLAG, AND A FLAG'S CARD.
//
//  Two short steps, as on the field page (the Hub's js/fieldPage.js, showFlag):
//  WHERE (a low strip; the pin stands still and he moves the map), then a few WORDS.
//  Every word and rule is in Flags.swift. With no signal the flag is kept on this iPad
//  and sent by itself: he is never told to tap again.
//
//  Added Dec 24 2026 with App 17.
//

import SwiftUI
import CoreLocation

/// Which step of dropping a flag he is on.
enum FlagStep: Equatable {
    case place            // moving the map under the pin
    case words            // the place is fixed: saying what it is
}

struct FlagFlow: View {
    @ObservedObject var store: FieldStore
    @Binding var step: FlagStep?
    @Binding var at: [Double]?                    // where the flag is put, once he has tapped Next: lat, lon

    @State private var id = UUID().uuidString     // the same id if he has to send it again: one flag, not two
    @State private var note = ""
    @State private var said = ""
    @State private var sending = false
    @State private var sent = ""                  // what he is told once it is dropped or kept

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !sent.isEmpty {
                Text(sent).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.on)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("flag-sent")
                big("Done", id: "flag-done") { close() }
            } else if step == .place {
                HStack(alignment: .top) {
                    Text(Flags.whereWords).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("flag-how")
                    Spacer()
                    plain("Cancel", id: "flag-cancel") { close() }
                }
                big(Flags.nextWords, id: "flag-next") {
                    guard let middle = store.middle else { return }
                    at = [middle.latitude, middle.longitude]
                    step = .words
                }
            } else {
                Text(Flags.titleWords).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text).accessibilityIdentifier("flag-title")
                TextField(Flags.noteHint, text: $note)
                    .font(.system(size: 17)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 10).frame(minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                    .onChange(of: note) { _, now in if now.count > Flags.noteMost { note = String(now.prefix(Flags.noteMost)) } }
                    .accessibilityIdentifier("flag-note")
                Text(Flags.everyoneWords).font(.system(size: 13)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                if !said.isEmpty {
                    Text(said).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad).accessibilityIdentifier("flag-said")
                }
                big(sending ? Flags.sendingWords : Flags.dropWords, id: "flag-send") { drop() }
                HStack(spacing: 16) {
                    plain(Flags.backWords, id: "flag-back") { if !sending { at = nil; step = .place } }
                    plain("Cancel", id: "flag-cancel") { if !sending { close() } }
                }
            }
        }
        .padding(14).frame(maxWidth: 520, alignment: .leading)
        .background(FieldLook.back).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
        .padding(.horizontal, 12)
    }

    private func close() {
        at = nil
        step = nil
    }

    private func drop() {
        guard !sending, let place = at, place.count == 2 else { return }
        sending = true
        said = ""
        Task {
            let came = await store.dropFlag(id: id, lat: place[0], lon: place[1], note: note)
            sending = false
            switch came {
            case .dropped:
                at = nil          // the flag itself is on the map now: the one being placed comes off
                sent = Flags.sentWords
            case .kept:
                at = nil
                sent = Flags.keptWords
            case .refused: said = Flags.refusedWords
            case .notKept: said = Flags.notKeptWords
            }
        }
    }

    private func big(_ words: String, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                .frame(maxWidth: .infinity, minHeight: 52).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityIdentifier(id)
    }

    private func plain(_ words: String, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44)
        }
        .accessibilityIdentifier(id)
    }
}

/// A flag he tapped: what it says, who dropped it and when, and the one thing anyone can do with it.
struct FlagCard: View {
    let flag: HubFlag
    let waiting: Bool             // one of his own, still on this iPad
    let refused: Bool             // ... that the Hub will not take
    let remove: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Flags.cardName).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
                if !flag.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(flag.note).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("flag-words")
                }
                Text(Flags.whoWords(flag, now: Date())).font(.system(size: 15)).foregroundColor(FieldLook.text)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("flag-who")
                if waiting {
                    Text(refused ? Flags.refusedWords : Flags.waitingWords).font(.system(size: 15, weight: .semibold))
                        .foregroundColor(refused ? FieldLook.bad : FieldLook.text).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("flag-state")
                }
                Text(Flags.cardNote).font(.system(size: 13)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                Button(action: remove) {
                    Text(Flags.removeWords)
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                        .padding(.horizontal, 18).frame(minHeight: 44)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                }
                .accessibilityIdentifier("flag-remove")
            }
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text).frame(width: 40, height: 40)
            }
            .accessibilityLabel("Close")
        }
        .padding(14).frame(maxWidth: 520, alignment: .leading)
        .background(FieldLook.back).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
        .padding(.horizontal, 12)
    }
}
