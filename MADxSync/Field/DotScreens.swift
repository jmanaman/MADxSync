//
//  DotScreens.swift
//  MADxSync
//
//  THE DOT REVIEW'S FIRST SCREENS (App 21): what was in each slot, each breadcrumb a
//  source or a route, and the ticked list of work that touched one source. In the
//  review's own order and words (the Hub's js/dotReview.js: _showSlots, _showKinds,
//  _showOne). What is shown and what is kept is in Field/DotWork.swift.
//
//  Added Dec 26 2026 with App 21.
//

import SwiftUI

struct DotSheet: View {
    @ObservedObject var store: FieldStore
    let close: () -> Void

    @State private var at = 0             // which of the screens he is on
    @State private var nudged = false     // he tapped Next too early: the ones still waiting are marked

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if at > 0 {
                    Button(action: { nudged = false; at -= 1 }) {
                        HStack(spacing: 6) { Image(systemName: "chevron.left"); Text("Back") }
                            .font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.go)
                    }
                    .accessibilityIdentifier("dot-back")
                }
                Spacer()
                Button(action: close) { Text("Close").font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.go) }
                    .accessibilityIdentifier("dot-close")
            }
            .padding(.horizontal, 18).frame(height: 52)
            if let model = store.dotModel {
                let steps = DotWork.steps(model)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if at >= steps.count { end }
                        else if steps[at] == "slots" { slots(model) }
                        else if steps[at] == "crumbs" { crumbs(model) }
                        else { one(model) }
                    }
                    .padding(.horizontal, 20).padding(.bottom, 30).frame(maxWidth: 640, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
            } else {
                Spacer()
                Text("The DOT's work could not be read.").font(.system(size: 17)).foregroundColor(FieldLook.text)
                Spacer()
            }
        }
        .background(FieldLook.back.ignoresSafeArea())
    }

    // ---- 1. What was in each slot? ----

    @ViewBuilder private func slots(_ model: DotModel) -> some View {
        let s = model.slots
        title(s.title)
        words(s.intro + " " + (s.filled > 0 ? DotWork.lastTimeWords : DotWork.pickWords))
        if !s.who.isEmpty { Text(s.who).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.quiet) }
        if s.noProducts { Text(DotWork.noProductsWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true) }
        ForEach(Array(s.days.enumerated()), id: \.offset) { _, day in
            if !day.label.isEmpty { Text(day.label).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text).padding(.top, 4) }
            ForEach(day.slots) { slot in
                HStack(alignment: .center, spacing: 12) {
                    Text(slot.name).font(.system(size: 17, weight: .heavy)).foregroundColor(FieldLook.onGo)
                        .frame(width: 44, height: 44).background(FieldLook.go).clipShape(Circle())
                    VStack(alignment: .leading, spacing: 6) {
                        Text(slot.line).font(.system(size: 15)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                        if !s.noProducts {
                            Menu {
                                ForEach(model.products) { product in
                                    Button(product.name) { store.setDot(product: product.id, slot: slot.key) }
                                }
                            } label: {
                                HStack {
                                    Text(model.products.first(where: { $0.id == slot.product })?.name ?? DotWork.slotHint)
                                        .font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text).lineLimit(1)
                                    Spacer()
                                    Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.quiet)
                                }
                                .padding(.horizontal, 12).frame(minHeight: 48)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(slot.product.isEmpty && nudged ? FieldLook.bad : FieldLook.line, lineWidth: slot.product.isEmpty && nudged ? 2 : 1))
                            }
                            .accessibilityIdentifier("dot-slot-" + slot.key)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        next(s.next, ready: s.ready)
    }

    // ---- 2. Each breadcrumb: a source, or a fog / WALS route? ----

    @ViewBuilder private func crumbs(_ model: DotModel) -> some View {
        let c = model.crumbs
        title(c.title)
        words(c.intro)
        ForEach(c.rows) { row in
            VStack(alignment: .leading, spacing: 6) {
                Text(row.head).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                Text(row.line).font(.system(size: 15)).foregroundColor(row.kind.isEmpty ? FieldLook.bad : FieldLook.quiet)
                HStack(spacing: 8) {
                    pick(DotWork.sourceWords, on: row.kind == "source", id: "dot-source-" + row.id) { store.setDot(kind: "source", crumb: row.id) }
                    pick(DotWork.routeWords, on: row.kind == "route", id: "dot-route-" + row.id) { store.setDot(kind: "route", crumb: row.id) }
                }
            }
            .padding(12)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(row.kind.isEmpty && nudged ? FieldLook.bad : FieldLook.line, lineWidth: row.kind.isEmpty && nudged ? 2 : 1))
        }
        next(c.next, ready: c.ready)
    }

    // ---- 3. Work that touched one source: one list, already ticked ----

    @ViewBuilder private func one(_ model: DotModel) -> some View {
        let o = model.one
        let on = o.rows.filter { DotWork.ticked($0, store.dotSaid) }.count
        Text(o.band).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
        title(o.title)
        words(o.intro)
        ForEach(o.rows) { row in
            let ticked = DotWork.ticked(row, store.dotSaid)
            Button(action: { store.setDot(tick: !ticked, work: row.id) }) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: ticked ? "checkmark.square.fill" : "square").font(.system(size: 28))
                        .foregroundColor(ticked ? FieldLook.on : FieldLook.quiet)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.source).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text).strikethrough(!ticked)
                        Text(row.line).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                        if !row.note.isEmpty { Text(row.note).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true) }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 8)
            }
            .accessibilityIdentifier("dot-tick-" + row.id)
        }
        next(store.dotTickWords(on, of: o.rows.count), ready: true)
    }

    // ---- as far as this build goes ----

    @ViewBuilder private var end: some View {
        title(DotWork.endTitle)
        words(DotWork.endWords)
        big("Close", id: "dot-end", bright: true, tap: close)
    }

    // ---- parts ----

    private func title(_ text: String) -> some View {
        Text(text).font(.system(size: 26, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
    }
    private func words(_ text: String) -> some View {
        Text(text).font(.system(size: 17)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
    }
    private func next(_ words: String, ready: Bool) -> some View {
        big(words, id: "dot-next", bright: ready) {
            if ready { nudged = false; at += 1 } else { nudged = true }
        }
        .padding(.top, 8)
    }
    private func big(_ words: String, id: String, bright: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo).multilineTextAlignment(.center)
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 54)
                .background(FieldLook.go.opacity(bright ? 1 : 0.4)).clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityIdentifier(id)
    }
    private func pick(_ words: String, on: Bool, id: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 17, weight: .bold)).foregroundColor(on ? FieldLook.onGo : FieldLook.text)
                .frame(maxWidth: .infinity, minHeight: 48).background(on ? FieldLook.go : Color.clear).clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityIdentifier(id)
    }
}
