//
//  DayEdit.swift
//  MADxSync
//
//  THE DAY PAGE'S CARD, OPENED TO CHANGE A PIECE OF WORK (App 29, Dec 27 2026).
//
//  One piece of work: its product, how much, the unit and the method, or "This was a
//  mistake". The same things the review's "Fix something" changes, with the same rules
//  (the bridge takes them as the review takes a fix: only what he really changed is one,
//  and the DOT's own row is never written over).
//
//  A sheet, so the keyboard never covers what he is typing. It keeps nothing: Done hands
//  what he set back to the page.
//
//  (App 42, Dec 31 2026) FOUR TAPS, NOT SEVEN. His words: "I have at least 7 taps to select
//  the 'no amount' card. It should be half that. It's clunky." So the units are buttons in
//  plain sight, one tap each, and the amount, the units and Done are at the top, above the
//  product and the method he seldom changes.
//
//  (App 43) THE iPad's OWN KEYBOARD IS NEVER ASKED FOR. His words: "It open the keyboard
//  for no reason. There is no place that needs the keyboard. That's the issue." The iPad's
//  small number pad shuts on the first tap outside it, eats that tap, and puts the big
//  keyboard up in its place. So the amount is not a text box: the sheet has its own number
//  buttons, which are always there and never take a tap meant for something else.
//

import SwiftUI

/// One thing to pick from a list: what is kept, and what he reads.
struct DotChoice: Identifiable, Equatable {
    let id: String
    let name: String
}

struct DayEditSheet: View {
    let item: DotDayItem
    let products: [DotDayPick]
    let methods: [DotMethod]
    let amount: (String) -> String            // a typed amount as the review takes it ("": not an amount)
    let done: (DotFix) -> Void
    let mistake: () -> Void
    let cancel: () -> Void

    @State var fix: DotFix
    @State private var bad = ""
    @Environment(\.horizontalSizeClass) private var wide

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(DotWork.numbered(item.n, item.line)).font(.system(size: 19, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                // What he has typed so far, and its unit: "5 gal". Not a text box: nothing here asks for a keyboard.
                Text(fix.typed.isEmpty ? DotWork.amountHint : fix.typed + (fix.unit.isEmpty ? "" : " " + fix.unit))
                    .font(.system(size: 24, weight: .bold)).foregroundColor(fix.typed.isEmpty ? FieldLook.quiet : FieldLook.text).lineLimit(1).minimumScaleFactor(0.6)
                    .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                    .accessibilityIdentifier("day-e-amount")
                // The number buttons and the units, side by side where there is room (an iPad), one over the other on a phone.
                if wide == .regular {
                    HStack(alignment: .top, spacing: 14) { numberPad.frame(maxWidth: 240); unitGrid }
                } else {
                    numberPad
                    unitGrid
                }
                if !bad.isEmpty { Text(bad).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad) }
                Button(action: save) {
                    Text("Done").font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                        .frame(maxWidth: .infinity, minHeight: 54).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityIdentifier("day-e-done")
                if !products.isEmpty {
                    chooser(DotWork.productHint, shown: products.first { $0.id == fix.product }?.name ?? DotWork.pickProductWords,
                            options: products.map { DotChoice(id: $0.id, name: $0.name) }, id: "day-e-product") { fix.product = $0 }
                }
                chooser(DotWork.methodHint, shown: methods.first { $0.id == fix.method }?.name ?? fix.method.replacingOccurrences(of: "_", with: " "),
                        options: methods.map { DotChoice(id: $0.id, name: $0.name) }, id: "day-e-method") { fix.method = $0 }
                HStack {
                    Button(action: mistake) {
                        Text(DotWork.mistakeWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.bad).frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("day-e-mistake")
                    Spacer()
                    Button(action: cancel) {
                        Text("Cancel").font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("day-e-cancel")
                }
            }
            .padding(20).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity)
        }
        .background(FieldLook.back.ignoresSafeArea())
    }

    /// THE SHEET'S OWN NUMBER BUTTONS: 1 to 9, the point, 0 and "take one back".
    private var numberPad: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(DayEdit.keys, id: \.self) { key in
                Button(action: { fix.typed = DayEdit.press(fix.typed, key); if bad == DotWork.badAmountWords { bad = "" } }) {
                    Group {
                        if key == DayEdit.backKey { Image(systemName: "delete.left").font(.system(size: 20, weight: .bold)) }
                        else { Text(key).font(.system(size: 22, weight: .bold)) }
                    }
                    .foregroundColor(FieldLook.text).frame(maxWidth: .infinity, minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(key == DayEdit.backKey ? DayEdit.backWords : key)
                .accessibilityIdentifier("day-e-key-" + (key == DayEdit.backKey ? "back" : key == "." ? "point" : key))
            }
        }
    }

    /// THE UNITS, IN PLAIN SIGHT: one tap each.
    private var unitGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(units) { unit in unitButton(unit) }
        }
        .accessibilityIdentifier("day-e-unit")
    }

    /// One unit: a button. The one picked is filled.
    private func unitButton(_ unit: DotChoice) -> some View {
        let on = fix.unit == unit.id
        return Button(action: { fix.unit = unit.id; if bad == DotWork.pickUnitWords { bad = "" } }) {
            Text(unit.name).font(.system(size: 16, weight: .bold)).foregroundColor(on ? FieldLook.onGo : FieldLook.text).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 46)
                .background(on ? FieldLook.go : Color.clear).clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? FieldLook.go : FieldLook.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("day-e-unit-" + unit.id)
    }

    /// Done: an amount that is an amount, with its unit (or none of either: it had none and he gave none).
    private func save() {
        let typed = fix.typed.trimmingCharacters(in: .whitespaces)
        switch DayEdit.check(typed: typed, unit: fix.unit, amount: amount) {
        case .badAmount: bad = DotWork.badAmountWords
        case .noUnit: bad = DotWork.pickUnitWords
        case .good: done(fix)
        case .noProduct: break          // (never from check: a product is not required to change an amount)
        }
    }

    /// The Hub's one list of units, and the work's own if it is not on it.
    private var units: [DotChoice] {
        (Finish.units.contains(fix.unit) || fix.unit.isEmpty ? Finish.units : Finish.units + [fix.unit]).map { DotChoice(id: $0, name: $0) }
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
            .padding(.horizontal, 12).frame(minHeight: 50)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityLabel(label).accessibilityIdentifier(id)
    }
}

/// ADD A PRODUCT to one piece of work, beside its own (App 29b): an oil with a larvicide. The amount is what he used
/// IN ALL. As the review's "Add a product": up to DotWork.addMost of them, never the work's own product twice.
struct DayAddSheet: View {
    let item: DotDayItem
    let products: [DotDayPick]                // the ones he may still add
    let amount: (String) -> String
    let done: (DotAdded) -> Void
    let cancel: () -> Void

    @State var add: DotAdded
    @State private var bad = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(DotWork.addTitle).font(.system(size: 21, weight: .bold)).foregroundColor(FieldLook.text)
                Text(DotWork.numbered(item.n, item.line)).font(.system(size: 15)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                Menu {
                    ForEach(products) { p in Button(p.name) { add.product = p.id } }
                } label: { box(products.first { $0.id == add.product }?.name ?? DotWork.pickProductWords) }
                .accessibilityIdentifier("day-a-product")
                HStack(spacing: 10) {
                    TextField(DotWork.totalHint, text: $add.typed)
                        .keyboardType(.decimalPad).font(.system(size: 18, weight: .semibold)).foregroundColor(FieldLook.text)
                        .padding(.horizontal, 12).frame(minHeight: 50)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                        .accessibilityIdentifier("day-a-amount")
                    Menu {
                        ForEach(Finish.units, id: \.self) { u in Button(u) { add.unit = u } }
                    } label: { box(add.unit.isEmpty ? DotWork.unitHint : add.unit) }
                    .accessibilityIdentifier("day-a-unit")
                }
                if !bad.isEmpty { Text(bad).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad) }
                Button(action: save) {
                    Text(DotWork.addItWords).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                        .frame(maxWidth: .infinity, minHeight: 54).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityIdentifier("day-a-done")
                Button(action: cancel) {
                    Text("Cancel").font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.go).frame(minHeight: 44)
                }
                .accessibilityIdentifier("day-a-cancel")
            }
            .padding(20).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity)
        }
        .background(FieldLook.back.ignoresSafeArea())
    }

    private func save() {
        switch DayEdit.checkAdd(add, amount: amount) {
        case .noProduct: bad = DotWork.pickProductWords
        case .badAmount: bad = DotWork.badAmountWords
        case .noUnit: bad = DotWork.pickUnitWords
        case .good: done(add)
        }
    }

    private func box(_ words: String) -> some View {
        HStack {
            Text(words).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text).lineLimit(1)
            Spacer()
            Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.quiet)
        }
        .padding(.horizontal, 12).frame(minHeight: 50)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
    }
}

/// What Done may take, as plain code a test can read.
enum DayEdit {
    enum Check: Equatable { case good, badAmount, noUnit, noProduct }

    /// (App 43) THE SHEET'S OWN NUMBER BUTTONS, in the order they are drawn, three to a row.
    static let backKey = "<"
    static let backWords = "Take one back"
    static let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", backKey]
    static let typedMost = 8
    /// What is typed after one more button. One point at most ("." first gives "0."), "take one back" drops the
    /// last, and it never grows past typedMost. Anything that is not one of the buttons changes nothing.
    static func press(_ typed: String, _ key: String) -> String {
        if key == backKey { return String(typed.dropLast()) }
        guard keys.contains(key), typed.count < typedMost else { return typed }
        if key == "." { return typed.contains(".") ? typed : (typed.isEmpty ? "0." : typed + ".") }
        return typed == "0" ? key : typed + key
    }

    /// An added product needs all three: which product, how much in all, and the unit.
    static func checkAdd(_ add: DotAdded, amount: (String) -> String) -> Check {
        if add.product.isEmpty { return .noProduct }
        if amount(add.typed.trimmingCharacters(in: .whitespaces)).isEmpty { return .badAmount }
        return add.unit.isEmpty ? .noUnit : .good
    }

    /// Nothing typed: good (he changed something else, and the amount is left as it was).
    /// Something typed: it must be an amount the review takes, and it must have a unit.
    static func check(typed: String, unit: String, amount: (String) -> String) -> Check {
        if typed.isEmpty { return .good }
        if amount(typed).isEmpty { return .badAmount }
        return unit.isEmpty ? .noUnit : .good
    }
}

/// THE SAVE SCREEN (App 29f): what the day adds up to, said before it is saved, and anything he is warned of.
/// A treatment with no amount is warned of loudly and NEVER blocks the save: a tech who is stopped closes the app,
/// and the map stays empty. So the big button goes to the fix, and "Save anyway" is the plain one beside it.
struct DaySaveSheet: View {
    let day: DaySave
    let name: String                          // the DOT's name
    let saving: Bool
    let save: () -> Void
    let fix: (DaySaveGap) -> Void             // he tapped a treatment with no amount: its card opens to type it
    let back: () -> Void

    private var amber: Color { Color(uiColor: HubColor.ui(DotWork.DayState.pick.color)) }
    private var green: Color { Color(uiColor: HubColor.ui(DotWork.DayState.on.color)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(DotWork.daySheetTitle(day)).font(.system(size: 21, weight: .bold)).foregroundColor(FieldLook.text)
                    Text(DotWork.daySheetSmall(day, name: name)).font(.system(size: 14)).foregroundColor(FieldLook.quiet)
                }
                HStack(spacing: 10) {
                    tile(DotWork.dayOnWords, day.on, green, id: "day-s-on")
                    tile(DotWork.dayOffWords, day.off, FieldLook.quiet, id: "day-s-off")
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(DotWork.dayOutWords).font(.system(size: 14)).foregroundColor(FieldLook.quiet).padding(.bottom, 4)
                    if day.products.isEmpty {
                        Text(DotWork.dayNothingOutWords).font(.system(size: 16)).foregroundColor(FieldLook.text)
                    }
                    ForEach(day.products) { line in
                        HStack {
                            Text(line.name).font(.system(size: 16)).foregroundColor(FieldLook.text)
                            Spacer(minLength: 12)
                            Text(line.amount).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                        }
                        .padding(.vertical, 7)
                        .overlay(Rectangle().fill(FieldLook.line).frame(height: 1), alignment: .top)
                    }
                }
                .accessibilityIdentifier("day-s-products")
                ForEach(day.also, id: \.self) { line in
                    Text(line).font(.system(size: 14)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                }
                if day.warns {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(DotWork.dayWarnTitle(day)).font(.system(size: 17, weight: .bold)).foregroundColor(amber).fixedSize(horizontal: false, vertical: true)
                        ForEach(day.missing) { gap in
                            Button(action: { fix(gap) }) {
                                Text(DotWork.dayGapWords(gap)).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                                    .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(amber, lineWidth: 1.5))
                            }
                            .accessibilityIdentifier("day-s-gap-\(gap.n)")
                        }
                        Text(DotWork.dayWarnHint(day)).font(.system(size: 14)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(amber, lineWidth: 1.5))
                    .accessibilityIdentifier("day-s-warn")
                }
                if day.warns {
                    // Something is missing: the big button goes to the fix. Saving is the plain one, and is never taken away.
                    HStack(spacing: 10) {
                        Button(action: save) { plain(saving ? DotWork.savingWords : DotWork.dayAnywayWords) }
                            .disabled(saving).accessibilityIdentifier("day-s-anyway")
                        Button(action: { if let first = day.missing.first { fix(first) } else { back() } }) { big(DotWork.dayFixWords(day)) }
                            .accessibilityIdentifier("day-s-fix")
                    }
                } else {
                    HStack(spacing: 10) {
                        Button(action: back) { plain(DotWork.dayGoBackWords) }.accessibilityIdentifier("day-s-back")
                        Button(action: save) { big(saving ? DotWork.savingWords : DotWork.daySaveNowWords) }
                            .disabled(saving).accessibilityIdentifier("day-s-save")
                    }
                }
            }
            .padding(20).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity)
        }
        .background(FieldLook.back.ignoresSafeArea())
    }

    private func tile(_ words: String, _ n: Int, _ color: Color, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(words).font(.system(size: 14)).foregroundColor(color)
            Text(String(n)).font(.system(size: 28, weight: .bold)).foregroundColor(color)
        }
        .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(color, lineWidth: 1))
        .accessibilityIdentifier(id)
    }
    private func big(_ words: String) -> some View {
        Text(words).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.onGo).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
            .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 52).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
    }
    private func plain(_ words: String) -> some View {
        Text(words).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text).lineLimit(2).minimumScaleFactor(0.75)
            .padding(.horizontal, 16).frame(minHeight: 52).overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
    }
}
