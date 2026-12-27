//
//  DotScreens.swift
//  MADxSync
//
//  THE DOT REVIEW'S SCREENS: what was in each slot, each breadcrumb a source or a
//  route (App 21); then the sources for a breadcrumb he changed to "source", the
//  drains a breadcrumb passed, "what was this for?", the ticked list, and Yes or No
//  for work that touched several sources (App 22). Which screen comes next, and every
//  word on it, is the Hub's own review file's (js/dotReview.js: _ladder and its
//  _show... screens). What is kept is in Field/DotWork.swift.
//
//  Amounts, the last screen and Save came with App 23a; "Fix something", adding a
//  product and what his taps answered with App 23b.
//
//  Added Dec 26 2026 with App 21. The review's own order with App 22.
//

import SwiftUI

/// One thing to pick from a list: what is kept, and what he reads.
struct DotChoice: Identifiable, Equatable {
    let id: String
    let name: String
}

struct DotSheet: View {
    @ObservedObject var store: FieldStore
    let close: () -> Void
    var showMap: (String) -> Void = { _ in }      // "Show me the map" for a piece of work ("": the one on the screen)
    var finish: () -> Void = {}                   // he tapped Finish after a save
    var showAll: () -> Void = {}                  // "Show all on the map": every piece of work on the list, by number

    @State private var nudged = false     // he tapped Next too early: the ones still waiting are marked
    @State private var atTicked: [String] = []    // "What was it at?" for a path: the rows he has ticked
    @State private var atFor = ""                 // ... and the piece of work they are for
    @State private var side = ""                  // a screen beside the last one: "fix", "taps", or "" (none)
    @State private var editing: DotFixRow?        // "Fix something": the piece of work being changed
    @State private var edit = DotFix()            // ... its fields as he has them
    @State private var adding = false             // ... he is adding a product to it
    @State private var add = DotAdded()
    @State private var bad = ""                   // why Done or Add it did nothing

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if store.dotCanBack && side.isEmpty {
                    Button(action: { nudged = false; store.dotBack() }) {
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
            if let result = store.dotResult {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) { saved(result) }
                        .padding(.horizontal, 20).padding(.bottom, 30).frame(maxWidth: 640, alignment: .leading)
                        .frame(maxWidth: .infinity)
                }
            } else if store.dotSaving {
                Spacer()
                HStack(spacing: 12) { ProgressView().tint(FieldLook.text); title(DotWork.savingWords) }
                Spacer()
            } else if let step = store.dotStep {
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) { screen(step) }
                            .padding(.horizontal, 20).padding(.bottom, 30).frame(maxWidth: 640, alignment: .leading)
                            .frame(maxWidth: .infinity)
                    }
                    // He left a row to look at the map: the list comes back to THAT row, never to the top (App 25).
                    .onAppear {
                        guard let row = store.dotCameFrom else { return }
                        DispatchQueue.main.async { reader.scrollTo(DotSheet.rowId(row), anchor: .center) }
                    }
                }
            } else {
                Spacer()
                Text("The DOT's work could not be read.").font(.system(size: 17)).foregroundColor(FieldLook.text)
                Spacer()
            }
        }
        .background(FieldLook.back.ignoresSafeArea())
    }

    /// The screen the review's own ladder says is next.
    @ViewBuilder private func screen(_ step: DotStep) -> some View {
        if step.screen == "slots" { slots(step) }
        else if step.screen == "crumbs" { crumbs(step) }
        else if step.screen == "sources" { sources }
        else if step.screen == "drains", let d = step.drains { drains(d) }
        else if step.screen == "mixed", let m = step.mixed { mixed(m) }
        else if step.screen == "at", let a = step.at { at(a) }
        else if step.screen == "bunch", let b = step.bunch { bunch(b) }
        else if step.screen == "one" { one(step) }
        else if step.screen == "several", let s = step.several { several(s) }
        else if step.screen == "amounts", let a = step.amounts { amounts(a) }
        else if let d = step.done {
            if side == "fix" { fixes(step) } else if side == "taps" { taps } else { done(d) }
        }
    }

    // ---- 1. What was in each slot? ----

    @ViewBuilder private func slots(_ model: DotStep) -> some View {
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
                                    Button(product.name) { store.dot { $0.product[slot.key] = product.id } }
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
        next(s.next, ready: s.ready) { $0.slotsDone = true }
    }

    // ---- 2. Each breadcrumb: a source, or a fog / WALS route? ----

    @ViewBuilder private func crumbs(_ model: DotStep) -> some View {
        let c = model.crumbs
        title(c.title)
        words(c.intro)
        ForEach(c.rows) { row in
            VStack(alignment: .leading, spacing: 6) {
                Text(DotWork.numbered(row.n, row.head)).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                Text(row.line).font(.system(size: 15)).foregroundColor(row.kind.isEmpty ? FieldLook.bad : FieldLook.quiet)
                HStack(spacing: 8) {
                    pick(DotWork.sourceWords, on: row.kind == "source", id: "dot-source-" + row.id) { store.dot { $0.kind[row.id] = "source" } }
                    pick(DotWork.routeWords, on: row.kind == "route", id: "dot-route-" + row.id) { store.dot { $0.kind[row.id] = "route" } }
                }
            }
            .padding(12)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(row.kind.isEmpty && nudged ? FieldLook.bad : FieldLook.line, lineWidth: row.kind.isEmpty && nudged ? 2 : 1))
        }
        next(c.next, ready: c.ready) { $0.kindsDone = true }
    }

    // ---- 3. Work that touched one source: one list, already ticked ----

    @ViewBuilder private func one(_ model: DotStep) -> some View {
        let o = model.one
        let on = o.rows.filter { DotWork.ticked($0, store.dotSaid) }.count
        Text(o.band).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
        title(o.title)
        words(o.intro)
        if o.rows.count > 1 {
            Button(action: showAll) {
                HStack(spacing: 8) {
                    Image(systemName: "map").font(.system(size: 17, weight: .semibold))
                    Text(DotWork.allWords).font(.system(size: 17, weight: .bold))
                }
                .foregroundColor(FieldLook.go).frame(maxWidth: .infinity, minHeight: 50)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.go, lineWidth: 2))
            }
            .accessibilityIdentifier("dot-map-all")
        }
        ForEach(o.rows) { row in
            let ticked = DotWork.ticked(row, store.dotSaid)
            Button(action: { store.dot { $0.ticks[row.id] = !ticked } }) {
                HStack(alignment: .top, spacing: 12) {
                    number(row.n, on: ticked)
                    Image(systemName: ticked ? "checkmark.square.fill" : "square").font(.system(size: 28))
                        .foregroundColor(ticked ? FieldLook.on : FieldLook.quiet)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.source).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text).strikethrough(!ticked)
                        Text(row.line).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                        if !row.note.isEmpty { Text(row.note).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true) }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 8).padding(.horizontal, 6)
                // The row he left to look at the map is outlined, so his eye lands on it.
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.go, lineWidth: store.dotCameFrom == row.id ? 2 : 0))
            }
            .id(DotSheet.rowId(row.id))
            .accessibilityIdentifier("dot-tick-" + row.id)
            Button(action: { showMap(row.id) }) {
                Text(DotWork.mapWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.go).padding(.leading, 88)
            }
            .accessibilityIdentifier("dot-map-" + row.id)
        }
        next(store.dotTickWords(on, of: o.rows.count), ready: true) { said in
            said.yes = DotWork.ticksSaid(o.rows, said)
            said.oneDone = true
        }
    }

    // ---- a breadcrumb he changed to "source": its sources are fetched ----

    @ViewBuilder private var sources: some View {
        if store.dotTrouble.isEmpty {
            HStack(spacing: 12) { ProgressView().tint(FieldLook.text); title(DotWork.gettingWords) }
                .task { await store.dotFetchSources() }
        } else {
            words(store.dotTrouble)
            big(DotWork.againWords, id: "dot-retry", bright: true) { Task { await store.dotFetchSources() } }
        }
    }

    // ---- the drains a breadcrumb passed: asked once ----

    @ViewBuilder private func drains(_ d: DotDrains) -> some View {
        band("\(d.count)", d.band, d.small)
        title(d.title)
        words(d.line)
        mapButton("")
        Text(d.ask).font(.system(size: 19, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 10) {
            pick("No", on: false, id: "dot-drains-no") { store.dot(forward: true) { $0.drains[d.id] = false } }
            pick("Yes", on: false, id: "dot-drains-yes") { store.dot(forward: true) { $0.drains[d.id] = true } }
        }
        Text(d.note).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
    }

    // ---- presses that reached drains and other sources: what were they for? ----

    @ViewBuilder private func mixed(_ m: DotMixed) -> some View {
        band("\(m.count)", m.band, m.small)
        title(m.title)
        words(m.line)
        mapButton("")
        Text(m.ask).font(.system(size: 19, weight: .bold)).foregroundColor(FieldLook.text)
        ForEach(m.options) { option in
            Button(action: { store.dot(forward: true) { said in for id in m.ids { said.spotFor[id] = option.value } } }) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(option.head).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text)
                    Text(option.small).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
            }
            .accessibilityIdentifier("dot-for-" + option.value)
        }
    }

    // ---- "What was it at?" ----

    @ViewBuilder private func at(_ a: DotAt) -> some View {
        let ticked = atFor == a.id ? atTicked : []
        Text(a.fresh).font(.system(size: 15, weight: .heavy)).foregroundColor(FieldLook.onGo)
            .padding(.horizontal, 12).padding(.vertical, 6).background(FieldLook.go).clipShape(Capsule())
        title(DotWork.numbered(a.n, a.title))
        words(a.line)
        Text(a.why).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
        if !a.rows.isEmpty { mapButton("") }
        Text(a.ask + (a.hint.isEmpty ? "" : " " + a.hint)).font(.system(size: 19, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
        ForEach(a.rows) { row in
            let on = ticked.contains(row.id)
            Button(action: {
                if a.several {
                    atTicked = on ? ticked.filter { $0 != row.id } : ticked + [row.id]
                    atFor = a.id
                } else {
                    store.dot(forward: true) { $0.at.append(DotAtSaid(id: a.id, picks: [row.id])) }
                }
            }) {
                HStack(spacing: 12) {
                    Text(row.letter).font(.system(size: 17, weight: .heavy)).foregroundColor(.white)
                        .frame(width: 38, height: 38).background(Color(uiColor: HubColor.ui(row.color))).clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.head).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                        Text(row.small).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                        if !row.tapped.isEmpty { Text(row.tapped).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.on) }
                    }
                    Spacer(minLength: 0)
                    if a.several { Image(systemName: on ? "checkmark.square.fill" : "square").font(.system(size: 26)).foregroundColor(on ? FieldLook.on : FieldLook.quiet) }
                }
                .padding(12)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? FieldLook.on : FieldLook.line, lineWidth: on ? 2 : 1))
            }
            .accessibilityIdentifier("dot-at-" + row.id)
        }
        if a.several && !ticked.isEmpty {
            big(DotWork.putWords(ticked.count), id: "dot-at-put", bright: true) {
                let picks = a.rows.map { $0.id }.filter { ticked.contains($0) }
                atTicked = []
                store.dot(forward: true) { $0.at.append(DotAtSaid(id: a.id, picks: picks)) }
            }
        }
        Button(action: { atTicked = []; store.dot(forward: true) { $0.at.append(DotAtSaid(id: a.id, picks: [])) } }) {
            VStack(alignment: .leading, spacing: 3) {
                Text(a.noneHead).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text)
                Text(a.noneSmall).font(.system(size: 15)).foregroundColor(FieldLook.quiet)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(14)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityIdentifier("dot-at-none")
    }

    // ---- presses beside drains that sit close together: asked once ----

    @ViewBuilder private func bunch(_ b: DotBunch) -> some View {
        band("\(b.count)", b.band, b.small)
        title(b.title)
        words(b.line)
        mapButton("")
        if !b.each {
            Text(b.askAll).font(.system(size: 19, weight: .bold)).foregroundColor(FieldLook.text)
            HStack(spacing: 10) {
                pick(b.notWords, on: false, id: "dot-bunch-not") {
                    if b.count == 1 { store.dotKeep(bunch: b.id, answers: Dictionary(uniqueKeysWithValues: b.drains.map { ($0, false) })) }
                    else { store.dot { $0.bunchEach[b.id] = true } }
                }
                pick(b.allWords, on: false, id: "dot-bunch-all") {
                    store.dotKeep(bunch: b.id, answers: Dictionary(uniqueKeysWithValues: b.drains.map { ($0, true) }))
                }
            }
            if !b.note.isEmpty { Text(b.note).font(.system(size: 15)).foregroundColor(FieldLook.quiet) }
        } else {
            if !b.few.isEmpty { Text(b.few).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true) }
            Text(b.askEach + " " + b.hint).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
            ForEach(b.rows) { row in
                yesNoRow(row, yes: { store.dot { $0.bunch[b.id, default: [:]][row.id] = true } }, no: { store.dot { $0.bunch[b.id, default: [:]][row.id] = false } })
            }
            big(b.next, id: "dot-next", bright: b.ready) {
                if b.ready {
                    nudged = false
                    var answers: [String: Bool] = [:]
                    for row in b.rows { answers[row.id] = row.said == "yes" }
                    store.dotKeep(bunch: b.id, answers: answers)
                } else { nudged = true }
            }
            .padding(.top, 8)
        }
    }

    // ---- one piece of work that touched several sources: Yes or No for every one ----

    @ViewBuilder private func several(_ s: DotSeveral) -> some View {
        band("\(s.count)", s.band, "")
        title(DotWork.numbered(s.n, s.title))
        words(s.line)
        mapButton("")
        Text(s.ask + " " + s.hint).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
        ForEach(s.rows) { row in
            yesNoRow(row, yes: { store.dot { $0.yes[s.id, default: [:]][row.id] = true } }, no: { store.dot { $0.yes[s.id, default: [:]][row.id] = false } })
        }
        next(s.next, ready: s.ready) { $0.severalAt += 1 }
    }

    // ---- amounts the DOT was never given ----

    @ViewBuilder private func amounts(_ a: DotAmounts) -> some View {
        title(a.title)
        ForEach(a.rows) { row in
            VStack(alignment: .leading, spacing: 8) {
                Text(DotWork.numbered(row.n, row.head)).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                if row.mistake {
                    Text(DotWork.mistakeNote).font(.system(size: 15)).foregroundColor(FieldLook.quiet)
                    Button(action: { store.dot { $0.fix[row.id, default: DotFix()].mistake = false; $0.amountsAsked = true } }) {
                        Text(DotWork.undoWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("dot-undo-" + row.id)
                } else {
                    Text(row.small).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        TextField(DotWork.amountHint, text: Binding(get: { row.typed }, set: { now in
                            store.dot { $0.fix[row.id, default: DotFix(unit: row.unit)].typed = now; $0.amountsAsked = true }
                        }))
                        .keyboardType(.decimalPad).font(.system(size: 18, weight: .semibold)).foregroundColor(FieldLook.text)
                        .padding(.horizontal, 12).frame(minHeight: 48)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(row.bad ? FieldLook.bad : FieldLook.line, lineWidth: row.bad ? 2 : 1))
                        .accessibilityIdentifier("dot-amount-" + row.id)
                        Menu {
                            ForEach(Finish.units, id: \.self) { unit in
                                Button(unit) { store.dot { $0.fix[row.id, default: DotFix()].unit = unit; $0.amountsAsked = true } }
                            }
                        } label: {
                            HStack {
                                Text(Finish.units.contains(row.unit) ? row.unit : DotWork.unitHint).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text)
                                Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.quiet)
                            }
                            .padding(.horizontal, 12).frame(minWidth: 110, minHeight: 48)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                        }
                        .accessibilityIdentifier("dot-unit-" + row.id)
                    }
                    if row.bad { Text(DotWork.badAmountWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.bad) }
                    Button(action: { store.dot { $0.fix[row.id, default: DotFix(unit: row.unit)].mistake = true; $0.amountsAsked = true } }) {
                        Text(DotWork.mistakeWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("dot-mistake-" + row.id)
                }
            }
            .padding(12)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(row.missing && nudged ? FieldLook.bad : FieldLook.line, lineWidth: row.missing && nudged ? 2 : 1))
        }
        next(a.next, ready: a.ready) { $0.amountsAsked = true; $0.amountsDone = true }
    }

    // ---- the last screen: check, then save ----

    @ViewBuilder private func done(_ d: DotDone) -> some View {
        title(d.title)
        card {
            Text(d.green).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text)
            Text(d.counts).font(.system(size: 15)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
        }
        ForEach(Array(d.days.enumerated()), id: \.offset) { _, day in
            card {
                Text(day.label).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                ForEach(Array(day.products.enumerated()), id: \.offset) { _, product in
                    HStack {
                        Text(product.name).font(.system(size: 16)).foregroundColor(FieldLook.text)
                        Spacer()
                        Text(product.amount).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
                    }
                }
            }
        }
        if !d.also.isEmpty {
            card {
                Text("Also in this file").font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                ForEach(d.also, id: \.self) { line in
                    Text(line).font(.system(size: 15)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        big(DotWork.saveWords, id: "dot-save", bright: true) { Task { await store.saveDot() } }
        if d.canFix { link(DotWork.fixWords, id: "dot-fix") { editing = nil; adding = false; bad = ""; side = "fix" } }
        if d.taps > 0 { link(DotWork.tapsWords, id: "dot-taps") { side = "taps" } }
    }

    // ---- fix something: change a product, an amount or a method, mark a mistake, add a product ----

    @ViewBuilder private func fixes(_ step: DotStep) -> some View {
        if let all = store.dotFixes() {
            if let row = editing.flatMap({ was in all.rows.first { $0.id == was.id } }) {
                if adding { adder(row, step) } else { changer(row, all, step) }
            } else {
                title(all.title)
                words(all.intro)
                ForEach(all.rows) { row in
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(DotWork.numbered(row.n, row.head)).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text).strikethrough(row.mistake)
                            Text(row.small).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                            if !row.added.isEmpty {
                                Text(row.added.map { $0.name + " " + $0.amount }.joined(separator: ", ") + " " + DotWork.addedNote)
                                    .font(.system(size: 14)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                        if row.mistake {
                            small(DotWork.undoWords, id: "dot-fix-undo-" + row.id) { store.dot { $0.fix[row.id, default: DotFix()].mistake = false } }
                        } else {
                            small(DotWork.changeWords, id: "dot-fix-change-" + row.id) {
                                edit = DotFix(typed: row.amount, unit: row.unit, mistake: false, product: row.product, method: row.method)
                                bad = ""; adding = false; editing = row
                            }
                        }
                    }
                    .padding(12).overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                }
                big("Done", id: "dot-fix-done", bright: true) { side = "" }
            }
        }
    }

    /// One piece of work: its product, amount, unit and method; a mistake; the products added to it.
    @ViewBuilder private func changer(_ row: DotFixRow, _ all: DotFixes, _ step: DotStep) -> some View {
        title(DotWork.numbered(row.n, row.title))
        if !step.products.isEmpty {
            chooser(DotWork.productHint, shown: step.products.first { $0.id == edit.product }?.name ?? DotWork.pickProductWords,
                    options: step.products.map { DotChoice(id: $0.id, name: $0.name) }, id: "dot-c-product") { edit.product = $0 }
        }
        HStack(spacing: 10) {
            field(DotWork.amountHint, text: $edit.typed, id: "dot-c-amount")
            chooser(DotWork.unitHint, shown: edit.unit.isEmpty ? DotWork.unitHint : edit.unit, options: unitOptions(edit.unit), id: "dot-c-unit") { edit.unit = $0 }
        }
        chooser(DotWork.methodHint, shown: all.methods.first { $0.id == edit.method }?.name ?? edit.method.replacingOccurrences(of: "_", with: " "),
                options: all.methods.map { DotChoice(id: $0.id, name: $0.name) }, id: "dot-c-method") { edit.method = $0 }
        if !bad.isEmpty { Text(bad).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad) }
        big("Done", id: "dot-c-done", bright: true) {
            if store.dotAmount(edit.typed).isEmpty { bad = DotWork.badAmountWords; return }
            if edit.unit.isEmpty { bad = DotWork.pickUnitWords; return }
            let now = edit
            store.dot { $0.fix[row.id] = now }
            editing = nil
        }
        // The products he added to this work, and one more.
        ForEach(Array(row.added.enumerated()), id: \.offset) { at, one in
            HStack {
                Text(one.name + " " + one.amount + " \u{00B7} " + DotWork.addedNote).font(.system(size: 15)).foregroundColor(FieldLook.text)
                Spacer()
                small(DotWork.takeOffWords, id: "dot-c-off-\(at)") {
                    store.dot { said in
                        var list = said.added[row.id] ?? []
                        if at < list.count { list.remove(at: at) }
                        said.added[row.id] = list.isEmpty ? nil : list
                    }
                }
            }
        }
        if row.full { Text(DotWork.fullWords).font(.system(size: 14)).foregroundColor(FieldLook.quiet) }
        else if !row.left.isEmpty { link(DotWork.addWords, id: "dot-c-add") { add = DotAdded(method: row.method); bad = ""; adding = true } }
        link(DotWork.mistakeWords, id: "dot-c-wrong") {
            store.dot { $0.fix[row.id, default: DotFix()].mistake = true }
            editing = nil
        }
        link("Cancel", id: "dot-c-cancel") { editing = nil }
    }

    /// Add one product to this work. The amount is what he used IN ALL.
    @ViewBuilder private func adder(_ row: DotFixRow, _ step: DotStep) -> some View {
        let options = step.products.filter { row.left.contains($0.id) }
        title(DotWork.addTitle)
        words(row.title)
        chooser(DotWork.productHint, shown: options.first { $0.id == add.product }?.name ?? DotWork.pickProductWords, options: options.map { DotChoice(id: $0.id, name: $0.name) }, id: "dot-a-product") { add.product = $0 }
        HStack(spacing: 10) {
            field(DotWork.totalHint, text: $add.typed, id: "dot-a-amount")
            chooser(DotWork.unitHint, shown: add.unit.isEmpty ? DotWork.unitHint : add.unit, options: unitOptions(add.unit), id: "dot-a-unit") { add.unit = $0 }
        }
        if !bad.isEmpty { Text(bad).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad) }
        big(DotWork.addItWords, id: "dot-a-done", bright: true) {
            if add.product.isEmpty { bad = DotWork.pickProductWords; return }
            if store.dotAmount(add.typed).isEmpty { bad = DotWork.badAmountWords; return }
            if add.unit.isEmpty { bad = DotWork.pickUnitWords; return }
            let now = add
            store.dot { said in
                let list = (said.added[row.id] ?? []).filter { $0.product != now.product }
                if list.count < DotWork.addMost { said.added[row.id] = list + [now] }
            }
            bad = ""; adding = false
        }
        link("Cancel", id: "dot-a-cancel") { bad = ""; adding = false }
    }

    // ---- what his taps on the map answered ----

    @ViewBuilder private var taps: some View {
        title(DotWork.tapsTitle)
        words(DotWork.tapsIntro)
        ForEach(store.dotTaps()) { item in
            card {
                Text(DotWork.numbered(item.n, item.line)).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                ForEach(item.rows) { row in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.name).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text)
                            Text(row.tapped ? row.kind + " \u{00B7} " + DotWork.tappedNote : row.kind).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                        }
                        Spacer(minLength: 0)
                        pick("Yes", on: row.said, id: "dot-tap-yes-" + row.id) { store.dot { $0.tapYes[item.id, default: [:]][row.id] = true } }.frame(width: 76)
                        pick("No", on: !row.said, id: "dot-tap-no-" + row.id) { store.dot { $0.tapYes[item.id, default: [:]][row.id] = false } }.frame(width: 76)
                    }
                }
            }
        }
        big("Done", id: "dot-taps-done", bright: true) { side = "" }
    }

    /// The units he may pick: the Hub's one list, and the work's own if it is not on it.
    private func unitOptions(_ now: String) -> [DotChoice] {
        (Finish.units.contains(now) || now.isEmpty ? Finish.units : Finish.units + [now]).map { DotChoice(id: $0, name: $0) }
    }
    private func chooser(_ label: String, shown: String, options: [DotChoice], id: String, pick: @escaping (String) -> Void) -> some View {
        Menu {
            ForEach(options) { option in Button(option.name) { pick(option.id) } }
        } label: {
            HStack {
                Text(shown).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text).lineLimit(1)
                Spacer()
                Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.quiet)
            }
            .padding(.horizontal, 12).frame(minHeight: 48)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityLabel(label).accessibilityIdentifier(id)
    }
    private func field(_ hint: String, text: Binding<String>, id: String) -> some View {
        TextField(hint, text: text)
            .keyboardType(.decimalPad).font(.system(size: 18, weight: .semibold)).foregroundColor(FieldLook.text)
            .padding(.horizontal, 12).frame(minHeight: 48)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
            .accessibilityIdentifier(id)
    }
    private func link(_ words: String, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) { Text(words).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44) }
            .accessibilityIdentifier(id)
    }
    private func small(_ words: String, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                .padding(.horizontal, 14).frame(minHeight: 44).overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityIdentifier(id)
    }

    // ---- how the save went ----

    @ViewBuilder private func saved(_ r: DotResult) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: r.good ? "checkmark.circle.fill" : "clock.fill").font(.system(size: 26)).foregroundColor(r.good ? FieldLook.on : FieldLook.text)
            Text(r.words).font(.system(size: 22, weight: .bold)).foregroundColor(r.good ? FieldLook.on : FieldLook.text)
                .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("dot-result")
        }
        if !r.small.isEmpty { words(r.small) }
        if !r.refused.isEmpty { Text(r.refused).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true) }
        if r.more { words(DotWork.moreWords) }
        big(DotWork.finishWords, id: "dot-finish", bright: true, tap: finish)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) { content() }
            .frame(maxWidth: .infinity, alignment: .leading).padding(14)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
    }

    // ---- parts ----

    /// The id a row of the ticked list is found by, to bring the list back to it.
    static func rowId(_ work: String) -> String { "dot-row-" + work }

    /// A piece of work's number, in a circle: the same number as on the map. Green when its row is ticked.
    @ViewBuilder private func number(_ n: Int?, on: Bool) -> some View {
        if let n = n, n > 0 {
            Text("\(n)").font(.system(size: 16, weight: .heavy)).foregroundColor(on ? FieldLook.onGo : FieldLook.text)
                .frame(width: 32, height: 32).background(on ? FieldLook.on : FieldLook.quiet.opacity(0.35)).clipShape(Circle())
                .accessibilityLabel("Number \(n)")
        }
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.system(size: 26, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
    }
    private func words(_ text: String) -> some View {
        Text(text).font(.system(size: 17)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
    }
    /// One source with its letter, and Yes and No.
    private func yesNoRow(_ row: DotYesNo, yes: @escaping () -> Void, no: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Text(row.letter).font(.system(size: 17, weight: .heavy)).foregroundColor(.white)
                .frame(width: 38, height: 38).background(Color(uiColor: HubColor.ui(row.color))).clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(row.name).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                if !row.kind.isEmpty { Text(row.kind).font(.system(size: 14)).foregroundColor(FieldLook.quiet) }
                if !row.note.isEmpty { Text(row.note).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
            pick("Yes", on: row.said == "yes", id: "dot-yes-" + row.id, tap: yes).frame(width: 76)
            pick("No", on: row.said == "no", id: "dot-no-" + row.id, tap: no).frame(width: 76)
        }
        .padding(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(row.said.isEmpty && nudged ? FieldLook.bad : FieldLook.line, lineWidth: row.said.isEmpty && nudged ? 2 : 1))
    }
    /// The screen's own button. Ready: what finishing this screen sets, and on to the next. Not ready: the ones
    /// still waiting are marked.
    private func next(_ words: String, ready: Bool, done: @escaping (inout DotSaid) -> Void) -> some View {
        big(words, id: "dot-next", bright: ready) {
            if ready { nudged = false; store.dot(forward: true, done) } else { nudged = true }
        }
        .padding(.top, 8)
    }
    private func mapButton(_ work: String) -> some View {
        Button(action: { showMap(work) }) {
            HStack(spacing: 8) { Image(systemName: "map"); Text(DotWork.mapWords) }
                .font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text)
                .frame(maxWidth: .infinity, minHeight: 48).overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityIdentifier("dot-map")
    }
    /// The band over a question: a number, what it counts, and a smaller line.
    private func band(_ number: String, _ words: String, _ small: String) -> some View {
        HStack(spacing: 12) {
            Text(number).font(.system(size: 20, weight: .heavy)).foregroundColor(FieldLook.onGo)
                .frame(minWidth: 44, minHeight: 44).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(words).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                if !small.isEmpty { Text(small).font(.system(size: 14)).foregroundColor(FieldLook.quiet) }
            }
            Spacer(minLength: 0)
        }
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
