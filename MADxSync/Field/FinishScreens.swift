//
//  FinishScreens.swift
//  MADxSync
//
//  THE SCREEN FOR "FINISH MY TAPS" AND THE STORM DRAIN TOOL.
//
//  It draws what Finish.swift decides, and decides nothing itself: every word and
//  every "can it be saved yet" comes from there. Laid out as the field page lays
//  it out (the Hub's js/fieldPage.js, showFinish and _drainBox): the storm drains
//  he tapped Treated first, one box for each day, then his other taps, a row each.
//
//  Nothing goes to the Hub until he taps a Save.
//
//  Added Dec 24 2026 with App 13.
//

import SwiftUI

struct FinishSheet: View {
    @ObservedObject var store: FieldStore
    // What he has chosen so far is the map screen's to keep: the list is put away while he looks at a day's drains
    // on the map, and comes back as he left it.
    @Binding var said: [String: Bool]                        // tap id: true "I treated it", false "Mistake". Not there: not answered
    @Binding var boxes: [String: [DrainRow]]                 // what he has put in each day's box so far, by the day's words
    let seeOnMap: ([LeftTap]) -> Void                        // "See them on the map", for one day's drains
    let close: () -> Void

    @State private var note = ""                             // the last thing to tell him, over the list
    @State private var saving = ""                           // which Save is running: "" none, "rows", or a day's words
    @State private var progress = ""
    @State private var productsFailed = false
    @State private var asked = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(Finish.title).font(.system(size: 22, weight: .bold)).foregroundColor(FieldLook.text)
                Spacer()
                Button(action: close) {
                    Text("Close").font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.go).frame(height: 44).padding(.horizontal, 8)
                }
                .accessibilityIdentifier("finish-close")
            }
            .padding(.horizontal, 16).padding(.top, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { list }
                    .frame(maxWidth: 640, alignment: .leading)
                    .padding(16)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(FieldLook.back.ignoresSafeArea())
        .task {
            // What is waiting on this iPad goes first, then the Hub is asked for the list.
            let answered = await store.openFinish()
            asked = true
            if !answered { note = store.left == nil ? Finish.noSignalNothing : Finish.noSignalOld }
        }
    }

    // MARK: - The list

    @ViewBuilder
    private var list: some View {
        if !note.isEmpty {
            Text(note).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.bad)
                .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("finish-note")
        }
        if let all = store.left {
            if all.isEmpty {
                quiet(Finish.noneWords).accessibilityIdentifier("finish-none")
            } else {
                let now = Date()
                let drains = all.filter { Finish.isDrain($0) }
                let rest = all.filter { !Finish.isDrain($0) }
                quiet(Finish.introWords(all.count))
                if all.count > 1 {
                    Button(action: { for t in all { said[t.id] = false } }) {
                        outlined(Finish.allMistakesWords(all.count))
                    }
                    .accessibilityIdentifier("finish-all")
                }
                // THE STORM DRAIN TOOL: the drains he tapped Treated, a day at a time, in boxes of their own.
                ForEach(Finish.days(drains, now: now)) { group in
                    drainBox(day: group.day, taps: group.taps)
                }
                if !drains.isEmpty && !rest.isEmpty { dayHead(Finish.otherWords) }
                ForEach(Finish.days(rest, now: now)) { group in
                    dayHead(group.day)
                    ForEach(group.taps) { t in row(t) }
                }
                if !rest.isEmpty { saveRows(rest) }       // (only drains: each box has its own Save)
            }
        } else if note.isEmpty {
            quiet(asked ? Finish.noSignalNothing : Finish.askingWords)
        }
    }

    private func quiet(_ words: String) -> some View {
        Text(words).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
    }
    private func dayHead(_ words: String) -> some View {
        Text(words).font(.system(size: 15, weight: .bold)).foregroundColor(FieldLook.quiet).padding(.top, 6)
    }
    private func outlined(_ words: String) -> some View {
        Text(words).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
            .padding(.horizontal, 16).frame(minHeight: 44)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
    }
    private func solid(_ words: String, works: Bool) -> some View {
        Text(words).font(.system(size: 18, weight: .bold)).foregroundColor(works ? FieldLook.onGo : FieldLook.quiet)
            .multilineTextAlignment(.center).padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(works ? FieldLook.go : FieldLook.panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - A plain row: one tap, two answers

    private func row(_ t: LeftTap) -> some View {
        let names = store.leftNames[t.id]
        return VStack(alignment: .leading, spacing: 6) {
            Text(names?.name ?? "").font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text)
            Text(Finish.rowWords(one: names?.one ?? "", t)).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
            HStack(spacing: 10) {
                choice(Finish.yesWords(t), on: said[t.id] == true, id: "finish-yes") { said[t.id] = said[t.id] == true ? nil : true }
                choice(Finish.mistakeWords, on: said[t.id] == false, id: "finish-no") { said[t.id] = said[t.id] == false ? nil : false }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FieldLook.panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func choice(_ words: String, on: Bool, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 17, weight: .bold)).foregroundColor(on ? FieldLook.onGo : FieldLook.text)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(on ? FieldLook.on : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? FieldLook.on : FieldLook.line, lineWidth: 1))
        }
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder
    private func saveRows(_ rest: [LeftTap]) -> some View {
        let yes = rest.filter { said[$0.id] == true }.map { $0.id }
        let no = rest.filter { said[$0.id] == false }.map { $0.id }
        let n = yes.count + no.count
        let save = Finish.saveWords(n)
        let busy = saving == "rows"
        Button(action: {
            guard save.works, saving.isEmpty else { return }
            saving = "rows"
            Task {
                let came = await store.finish(yes: yes, no: no)
                for id in came.gone { said[id] = nil }
                note = Finish.notSavedWords(asked: n, gone: came.gone.count)
                saving = ""
            }
        }) {
            solid(busy ? Finish.savingWords : save.words, works: save.works && saving.isEmpty)
        }
        .disabled(!save.works || !saving.isEmpty)
        .accessibilityIdentifier("finish-save")
        quiet(n < rest.count ? Finish.staysWords : Finish.nothingSavedWords)
    }

    // MARK: - A day's storm drains: one answer for all of them

    private func rows(_ day: String) -> [DrainRow] { boxes[day] ?? [DrainRow()] }

    private func change(_ day: String, _ i: Int, _ how: (inout DrainRow) -> Void) {
        var all = rows(day)
        guard i < all.count else { return }
        how(&all[i])
        boxes[day] = all
    }

    @ViewBuilder
    private func drainBox(day: String, taps: [LeftTap]) -> some View {
        let out = taps.filter { said[$0.id] == false }
        let keep = taps.filter { said[$0.id] != false }
        let asking = !keep.isEmpty                   // every drain marked a mistake: there is nothing to say a product for
        let mine = rows(day)
        let answer = Finish.drainAnswer(mine)
        let save = Finish.drainSave(keep: keep.count, out: out.count, answer: answer, products: store.products?.count)
        let busy = saving == day
        VStack(alignment: .leading, spacing: 10) {
            Text(Finish.drainHead(many: store.picture?.many["sd"] ?? "", taps.count)).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text)
            quiet(Finish.drainQuestion(day: day, asking: asking))
            if !out.isEmpty {
                Text(Finish.removedWords(out: out.count, keep: keep.count)).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad)
                    .fixedSize(horizontal: false, vertical: true)
                // One press undoes every mistake mark in this box.
                Button(action: { for t in out { said[t.id] = nil } }) { outlined(Finish.undoWords) }
                    .accessibilityIdentifier("drain-back")
            }
            // A mistake is fixed on the MAP, where an odd one out is seen at a glance.
            Button(action: { if saving.isEmpty { seeOnMap(taps) } }) { outlined(Finish.seeWords) }
                .accessibilityIdentifier("drain-map")
            if asking {
                if let products = store.products {
                    if products.isEmpty {
                        quiet(Finish.noProductsListed)
                    } else {
                        ForEach(mine.indices, id: \.self) { i in productLine(day: day, i: i, row: mine[i], products: products) }
                        if mine.count < Finish.drainMost {
                            Button(action: { boxes[day] = mine + [DrainRow()] }) {
                                Text(Finish.moreWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44)
                            }
                            .accessibilityIdentifier("drain-more")
                        }
                    }
                } else {
                    quiet(productsFailed ? Finish.noProductsSignal : Finish.askingProducts)
                        .task { if !(await store.askProducts()) { productsFailed = true } }
                }
            }
            Button(action: {
                guard save.works, saving.isEmpty else { return }
                var doses: [DrainDose] = []
                if asking, case .ready(let ready) = answer { doses = ready }
                let keepIds = keep.map { $0.id }, outIds = out.map { $0.id }
                saving = day
                progress = Finish.savingWords
                Task {
                    let came = await store.finishDrains(keep: keepIds, out: outIds, doses: doses) { done in
                        progress = Finish.savingWords(done: done, of: keepIds.count)
                    }
                    let askedFor = keepIds.count + outIds.count
                    for id in came.gone { said[id] = nil }
                    // This day is finished: its answer is not kept for another day.
                    if came.gone.count == askedFor { boxes[day] = nil }
                    note = Finish.drainNote(asked: askedFor, gone: came.gone.count, refused: came.refused)
                    saving = ""
                }
            }) {
                solid(busy ? progress : save.words, works: save.works && saving.isEmpty)
            }
            .disabled(!save.works || !saving.isEmpty)
            .accessibilityIdentifier("drain-save")
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FieldLook.panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(FieldLook.line, lineWidth: 1))
    }

    /// One product of a day's answer: which, how much in each drain, and the unit.
    @ViewBuilder
    private func productLine(day: String, i: Int, row: DrainRow, products: [HubProduct]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Finish.productLabel(i)).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.quiet)
            Picker(Finish.productLabel(i), selection: Binding(
                get: { row.product },
                // Picking a product sets the unit the office counts it in. He can change it.
                set: { id in change(day, i) { $0 = Finish.picked($0, product: id, from: products) } })) {
                Text(Finish.pickWords).tag("")
                ForEach(products) { p in Text(p.label).tag(p.id) }
            }
            .pickerStyle(.menu).tint(FieldLook.go)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
            .accessibilityIdentifier("drain-product")
            Text(Finish.howMuchWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.quiet)
            HStack(spacing: 10) {
                TextField("0", text: Binding(get: { row.amount }, set: { typed in change(day, i) { $0.amount = typed } }))
                    .keyboardType(.decimalPad)
                    .font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 12).frame(minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                    .accessibilityLabel(Finish.howMuchWords)
                    .accessibilityIdentifier("drain-amount")
                Picker("Unit", selection: Binding(get: { row.unit }, set: { unit in change(day, i) { $0.unit = unit } })) {
                    Text("unit").tag("")
                    ForEach(Finish.units, id: \.self) { u in Text(u).tag(u) }
                }
                .pickerStyle(.menu).tint(FieldLook.go)
                .frame(minWidth: 110, minHeight: 48)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                .accessibilityIdentifier("drain-unit")
            }
            if i > 0 {
                Button(action: {
                    var all = rows(day)
                    if i < all.count { all.remove(at: i); boxes[day] = all }
                }) {
                    Text(Finish.lessWords).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad).frame(minHeight: 44)
                }
                .accessibilityIdentifier("drain-less")
            }
        }
    }
}

/// The button on the map: how many of his taps are not finished. Red once one of them is more than a day old.
struct FinishButton: View {
    let count: Int
    let late: Bool
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Text(Finish.leftWords(count)).font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                .padding(.horizontal, 16).frame(height: 46)
                .background(late ? FieldLook.practice : FieldLook.back.opacity(0.95))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(late ? FieldLook.bad : FieldLook.go, lineWidth: 2))
        }
        .accessibilityIdentifier("finish")
    }
}
