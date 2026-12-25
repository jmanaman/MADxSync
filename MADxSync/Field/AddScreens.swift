//
//  AddScreens.swift
//  MADxSync
//
//  ADDING A SOURCE, AND THE CARD OF ONE THAT IS WAITING.
//
//  Two short steps, as on the field page (the Hub's js/fieldPage.js, showAdd), so the
//  map is his while he is placing it:
//    1. WHERE: a low strip: the kinds, and for a shape its corners. Nothing to type.
//    2. WHAT: its name, a note, Send. The place is already fixed and drawn on the map.
//  Every word and rule is in AddSource.swift. With no signal it is kept on this iPad
//  and sent by itself: he is never told to tap again.
//
//  Added Dec 24 2026 with App 18.
//

import SwiftUI
import CoreLocation

/// Which step of adding a source he is on.
enum AddStep: Equatable {
    case place            // moving the map under the pin
    case words            // the place is fixed: naming it
}

/// What he has put on the map so far, for the map to draw: a point, or a shape's corners.
struct AddDraft: Equatable {
    var points: [[Double]] = []       // each lat then lon
    var closed = false                // a field: the last corner joins the first
}

struct AddFlow: View {
    @ObservedObject var store: FieldStore
    @Binding var step: AddStep?
    @Binding var draft: AddDraft

    @State private var id = UUID().uuidString     // the same id if it is sent again: one line in the office, not two
    @State private var kind: String?
    @State private var corners: [[Double]] = []
    @State private var at: [Double]?
    @State private var name = ""
    @State private var note = ""
    @State private var said = ""
    @State private var sending = false
    @State private var done = ""                  // what he is told once it is sent or kept

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !done.isEmpty {
                Text(done).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.on)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("add-sent")
                big("Done", id: "add-done", on: true) { close() }
            } else if step == .place {
                placing
            } else {
                naming
            }
        }
        .padding(14).frame(maxWidth: 560, alignment: .leading)
        .background(FieldLook.back).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
        .padding(.horizontal, 12)
    }

    // ---- step 1: where ----

    @ViewBuilder private var placing: some View {
        HStack(alignment: .top) {
            Text(Adds.howWords(kind)).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text)
                .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("add-how")
            Spacer()
            plain("Cancel", id: "add-cancel") { close() }
        }
        HStack(spacing: 8) {
            ForEach(Adds.kinds) { one in
                let on = kind == one.kind
                Button(action: { kind = one.kind; if !Adds.isShape(one.kind) { corners = [] }; draw() }) {
                    Text(Adds.word(one.kind, store.kindWords)).font(.system(size: 16, weight: .bold))
                        .foregroundColor(on ? FieldLook.onGo : FieldLook.text).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(on ? FieldLook.go : Color.clear).clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                }
                .accessibilityIdentifier("add-kind-" + one.kind)
            }
        }
        if Adds.isShape(kind) {
            Text(Adds.countWords(kind, corners: corners.count)).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.text)
                .accessibilityIdentifier("add-count")
            HStack(spacing: 10) {
                big(Adds.cornerWords, id: "add-corner", on: corners.count < Adds.most) {
                    guard corners.count < Adds.most, let middle = store.middle else { return }
                    corners.append([middle.latitude, middle.longitude])
                    draw()
                }
                Button(action: { if !corners.isEmpty { corners.removeLast(); draw() } }) {
                    Text(Adds.undoWords).font(.system(size: 16, weight: .semibold)).foregroundColor(corners.isEmpty ? FieldLook.quiet : FieldLook.text)
                        .padding(.horizontal, 14).frame(minHeight: 52)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                }
                .disabled(corners.isEmpty).accessibilityIdentifier("add-undo")
            }
        }
        big(Adds.nextWords, id: "add-next", on: Adds.placed(kind, corners: corners.count)) {
            guard Adds.placed(kind, corners: corners.count) else { return }
            if !Adds.isShape(kind) {
                guard let middle = store.middle else { return }
                at = [middle.latitude, middle.longitude]
            }
            step = .words
            draw()
        }
    }

    // ---- step 2: what ----

    @ViewBuilder private var naming: some View {
        Text(Adds.titleWords(Adds.word(kind ?? "", store.kindWords))).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
            .accessibilityIdentifier("add-title")
        box(Adds.nameHint, text: $name, most: Adds.nameMost, id: "add-name")
        box(Adds.noteHint, text: $note, most: Adds.noteMost, id: "add-note")
        if !said.isEmpty {
            Text(said).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad)
                .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("add-said")
        }
        big(sending ? Adds.sendingWords : Adds.sendWords, id: "add-send", on: !sending) { send() }
        HStack(spacing: 16) {
            plain(Adds.backWords, id: "add-back") { if !sending { at = nil; step = .place; draw() } }
            plain("Cancel", id: "add-cancel") { if !sending { close() } }
        }
    }

    /// Tell the map what to draw of it: a shape's corners so far, or (once fixed) the point.
    private func draw() {
        if Adds.isShape(kind) { draft = AddDraft(points: corners, closed: kind == "polygon") }
        else if step == .words, let at = at { draft = AddDraft(points: [at]) }
        else { draft = AddDraft() }
    }

    private func close() {
        draft = AddDraft()
        step = nil
    }

    private func send() {
        guard !sending, let kind = kind else { return }
        sending = true
        said = ""
        Task {
            let came = await store.addSource(id: id, kind: kind, at: at, corners: corners, name: name, note: note)
            sending = false
            switch came {
            case .sent: draft = AddDraft(); done = Adds.sentWords
            case .kept: draft = AddDraft(); done = Adds.keptWords
            case .refused: said = Adds.refusedWords
            case .notKept: said = Adds.notKeptWords
            }
        }
    }

    private func box(_ hint: String, text: Binding<String>, most: Int, id: String) -> some View {
        TextField(hint, text: text)
            .font(.system(size: 17)).foregroundColor(FieldLook.text)
            .padding(.horizontal, 10).frame(minHeight: 48)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
            .onChange(of: text.wrappedValue) { _, now in if now.count > most { text.wrappedValue = String(now.prefix(most)) } }
            .accessibilityIdentifier(id)
    }

    private func big(_ words: String, id: String, on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                .frame(maxWidth: .infinity, minHeight: 52).background(FieldLook.go.opacity(on ? 1 : 0.35)).clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .disabled(!on).accessibilityIdentifier(id)
    }

    private func plain(_ words: String, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44)
        }
        .accessibilityIdentifier(id)
    }
}

/// A source waiting for the office that he tapped: its name, its kind, and where it stands.
struct PendingCard: View {
    let source: HubPending
    let word: String              // the district's word for one of its kind
    let mine: Bool                // one of his own, still on this iPad
    let refused: Bool             // ... that the Hub will not take
    let remove: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                Text(source.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Adds.noNameWords : source.name)
                    .font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text).accessibilityIdentifier("pending-name")
                if !word.isEmpty { Text(word).font(.system(size: 15)).foregroundColor(FieldLook.text) }
                Text(refused ? Adds.refusedWords : mine ? Adds.signalWords : Adds.officeWords).font(.system(size: 15, weight: .semibold))
                    .foregroundColor(refused ? FieldLook.bad : FieldLook.text).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pending-state")
                if mine {
                    // Only what is still on this iPad can be removed here. Once the office has it, it is the office's.
                    Button(action: remove) {
                        Text(Adds.removeWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                            .padding(.horizontal, 18).frame(minHeight: 44)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                    }
                    .accessibilityIdentifier("pending-remove")
                }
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
