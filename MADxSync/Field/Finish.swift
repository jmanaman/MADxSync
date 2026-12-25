//
//  Finish.swift
//  MADxSync
//
//  "FINISH MY TAPS", AND THE STORM DRAIN TOOL.
//
//  The field page's list (the Hub's js/fieldPage.js, "finish my taps" and "the storm
//  drain tool"; BUILD_RULES.md, "The field map build", part F). The same rules, the
//  same words, the same doors:
//
//    * The Hub lists the taps of his units that NOTHING has answered: no unit's
//      review used them and he has not taken them back (field_taps_left).
//    * He answers each with one press: "I treated it" (or "I observed it"), or
//      "Mistake". Nothing is typed: no product, no amount.
//    * Only mistakes can be marked in a bunch ("All N were mistakes"). A Yes is one
//      press for one source: a wrong Yes in bulk is the wrong thing to make easy.
//    * Nothing is saved until he taps Save (field_tap_done, field_tap_back).
//
//  THE STORM DRAIN TOOL IS THE ONE PLACE A PRODUCT AND AN AMOUNT ARE TYPED.
//  Storm drains are done by hand, hundreds in a day, every one the same way. The
//  drains he tapped Treated are ONE box for each day, with ONE answer for all of
//  them: what went in EACH, and how much (field_products, field_drains_done).
//  It is fenced to storm drains tapped Treated. What he says is his word, measured
//  by no unit: the Hub marks it PHONE ONLY wherever it shows.
//
//  The Hub is asked for the list when the map opens, when he comes back to the app,
//  after a tap of his reached the Hub, when he opens the list and after he saves.
//  NEVER on the clock by itself (build rule 9).
//
//  A MISTAKE AMONG A DAY'S DRAINS IS FIXED ON THE MAP, where an odd one out is seen
//  at a glance (App 14): "See them on the map" puts the list away and shows that
//  day's drains, bigger, at every zoom. A tap on one takes it out of the answer; a
//  tap again puts it back. "Back to the answer" brings the list back as he left it.
//  Nothing is saved until Save.
//
//  Everything that decides something, and every word, is a plain function here.
//  FinishScreens.swift draws it; FieldStore asks the Hub.
//
//  Added Dec 24 2026 with App 13.
//

import Foundation

/// One tap nothing has answered, as the Hub lists it.
struct LeftTap: Equatable, Identifiable {
    let id: String
    let kind: String          // polygon, polyline, ps or sd
    let source: String
    let tap: String           // treated or observed
    let at: String            // when he tapped
}

/// One of the district's products, as the office listed it.
struct HubProduct: Equatable, Identifiable {
    let id: String
    let label: String
    let unit: String          // the unit the office counts it in
}

/// One product line of a day's box, as he has filled it in so far.
struct DrainRow: Equatable {
    var product = ""          // a product's id
    var amount = ""           // as typed
    var unit = ""
}

/// What he has put in one box: ready for the Hub, or the words for what is still missing.
enum DrainAnswer: Equatable {
    case ready([DrainDose])
    case notYet(String)
}

/// One product and how much of it went in EACH drain.
struct DrainDose: Equatable {
    let product: String
    let amount: Double
    let unit: String
    var wire: [String: Any] { ["product": product, "amount": amount, "unit": unit] }
}

/// The taps of one day, under that day's words ("Today", "Yesterday", "Wed, Dec 23").
struct FinishDay: Equatable, Identifiable {
    let day: String
    var taps: [LeftTap]
    var id: String { day }
}

/// What a Save came to.
struct FinishOutcome: Equatable {
    var gone: [String] = []       // the taps the Hub answered for: finished, or taken back
    var did = 0                   // how many of them were finished (a source changes colour)
    var refused = ""              // the Hub's own words, if it would not take the answer
}

enum Finish {

    // ---- the words (the field page's) ----
    static let title = "Finish my taps"
    static let saidWords: [String: String] = ["treated": "I treated it", "observed": "I observed it"]
    static let mistakeWords = "Mistake"
    static let askingWords = "Asking the Hub..."
    static let noneWords = "Nothing to finish. Every tap of your units has been answered."
    static let noSignalNothing = "No signal. Get signal and open this again."
    static let noSignalOld = "No signal. This list is from the last time the Hub answered."
    static let otherWords = "Your other taps"
    static let staysWords = "What you do not answer stays here."
    static let nothingSavedWords = "Nothing is saved until you tap Save."
    static let savingWords = "Saving..."
    static let askingProducts = "Asking the Hub for the products..."
    static let noProductsSignal = "No signal: the products could not be read. Close this and open it again when you have signal."
    static let noProductsListed = "The office has not listed any products yet. Ask the office to add them on the Hub (Products)."
    static let pickWords = "Pick a product"
    static let howMuchWords = "How much in each one"
    static let moreWords = "+ Add another product"
    static let lessWords = "Take this product off"
    static let undoWords = "Undo"
    static let seeWords = "See them on the map"
    static let backWords = "Back to the answer"
    /// A drain he has taken out, on the map: hollow, ringed dark (the field page's look for it).
    static let outColor = "#14181f"

    /// The units an amount can be given in. THE SAME LIST as the Hub's js/units.js (MadxUnits.LIST), which the
    /// database also holds: a unit that is not on it is refused. Change one, change all.
    static let units = ["fl oz", "oz", "gal", "lb", "grams", "mL", "L", "each", "pouch", "briq", "packet", "tablet"]
    static let drainMost = 4                             // products in one answer (the database takes no more)
    static let sendMost = 200                            // taps in one send (the Hub takes no more at a time)
    static let lateAfter: TimeInterval = 24 * 3600

    // ---- reading the Hub ----

    /// The Hub's list (field_taps_left), newest first as it sent it. Nothing if what came is not a list.
    static func list(_ data: Data) -> [LeftTap]? {
        guard let rows = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else { return nil }
        return rows.compactMap { raw in
            guard let one = raw as? [String: Any], let id = one["id"] as? String, let kind = one["kind"] as? String,
                  let source = one["source"] as? String, let tap = one["tap"] as? String, let at = one["at"] as? String else { return nil }
            return LeftTap(id: id.lowercased(), kind: kind, source: source, tap: tap, at: at)
        }
    }

    /// The district's products (field_products), in the office's order. Nothing if what came is not a list.
    static func products(_ data: Data) -> [HubProduct]? {
        guard let rows = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else { return nil }
        return rows.compactMap { raw in
            guard let one = raw as? [String: Any], let id = one["id"] as? String, let label = one["label"] as? String else { return nil }
            return HubProduct(id: id, label: label, unit: (one["unit"] as? String) ?? "")
        }
    }

    // ---- the button on the map ----

    static func leftWords(_ n: Int) -> String { n == 1 ? "1 tap not finished" : "\(n) taps not finished" }

    /// More than a day old: the button turns red.
    static func isLate(_ t: LeftTap, now: Date) -> Bool {
        guard let at = Answers.ms(t.at) else { return false }
        return now.timeIntervalSince1970 * 1000 - at > lateAfter * 1000
    }

    // ---- the list ----

    /// A storm drain he tapped Treated: answered in a day's box, with a product. Every other tap is a plain row.
    static func isDrain(_ t: LeftTap) -> Bool { t.kind == "sd" && t.tap == "treated" }

    /// "Today", "Yesterday", or "Wed, Dec 23".
    static func dayWords(_ iso: String, now: Date, calendar: Calendar = .current) -> String {
        guard let at = Answers.ms(iso) else { return "" }
        let when = Date(timeIntervalSince1970: at / 1000)
        if calendar.isDate(when, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(when, inSameDayAs: yesterday) { return "Yesterday" }
        return format(when, "EEE, MMM d", calendar)
    }

    /// "9:42 AM"
    static func timeWords(_ iso: String, calendar: Calendar = .current) -> String {
        guard let at = Answers.ms(iso) else { return "" }
        return format(Date(timeIntervalSince1970: at / 1000), "h:mm a", calendar)
    }

    private static func format(_ when: Date, _ pattern: String, _ calendar: Calendar) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = pattern
        return f.string(from: when)
    }

    /// The taps of a list, a day at a time, in the list's own order (newest first).
    static func days(_ taps: [LeftTap], now: Date, calendar: Calendar = .current) -> [FinishDay] {
        var out: [FinishDay] = []
        for t in taps {
            let day = dayWords(t.at, now: now, calendar: calendar)
            if let i = out.firstIndex(where: { $0.day == day }) { out[i].taps.append(t) } else { out.append(FinishDay(day: day, taps: [t])) }
        }
        return out
    }

    /// What stands over the list.
    static func introWords(_ n: Int) -> String {
        (n == 1 ? "1 tap" : "\(n) taps") + " nothing has answered yet. If your unit recorded the work, send its log and answer its sprays first: that finishes those taps for you."
    }
    static func allMistakesWords(_ n: Int) -> String { "All \(n) were mistakes" }

    /// Under a row's name: "Field · tapped Treated · 9:42 AM".
    static func rowWords(one: String, _ t: LeftTap, calendar: Calendar = .current) -> String {
        one + " \u{00B7} tapped " + (Taps.words[t.tap] ?? t.tap) + " \u{00B7} " + timeWords(t.at, calendar: calendar)
    }
    /// The Yes button of a row: what he tapped is what he says.
    static func yesWords(_ t: LeftTap) -> String { saidWords[t.tap] ?? saidWords["treated"] ?? "" }

    /// The Save button under the plain rows, and whether it works yet.
    static func saveWords(_ n: Int) -> (words: String, works: Bool) {
        n == 0 ? ("Answer one to save", false) : ("Save " + (n == 1 ? "1 answer" : "\(n) answers"), true)
    }

    /// After a Save that did not all get through.
    static func notSavedWords(asked: Int, gone: Int) -> String {
        gone < asked ? "No signal: \(asked - gone) not saved. Nothing is lost. Tap Save again." : ""
    }

    // ---- a day's storm drains ----

    /// The head of a day's box: "Storm drains: 14 tapped Treated".
    static func drainHead(many: String, _ n: Int) -> String { many + ": \(n) tapped Treated" }
    /// Its question. With every drain marked a mistake there is nothing to say a product for: only the day.
    static func drainQuestion(day: String, asking: Bool) -> String {
        asking ? day + ". One answer for all of them: what went in EACH one?" : day + "."
    }
    /// "2 removed as mistakes. 12 will be saved as treated." Empty when none is removed.
    static func removedWords(out: Int, keep: Int) -> String {
        out == 0 ? "" : "\(out) removed as " + (out == 1 ? "a mistake" : "mistakes") + ". \(keep) will be saved as treated."
    }
    static func productLabel(_ i: Int) -> String { i == 0 ? "Product" : "Product \(i + 1)" }

    /// What he has put in one box, as the Hub takes it; or, in plain words, why it cannot be saved yet.
    static func drainAnswer(_ rows: [DrainRow]) -> DrainAnswer {
        var out: [DrainDose] = []
        for row in rows {
            if row.product.isEmpty { return .notYet("Pick a product to save") }
            let typed = row.amount.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            guard !typed.isEmpty, let amount = Double(typed), amount.isFinite, amount > 0 else { return .notYet("Say how much to save") }
            if row.unit.isEmpty { return .notYet("Pick the unit to save") }
            if out.contains(where: { $0.product == row.product }) { return .notYet("The same product is there twice") }
            out.append(DrainDose(product: row.product, amount: amount, unit: row.unit))
        }
        return .ready(out)
    }

    /// The Save button of a day's box, and whether it works yet.
    /// keep: the drains that will be saved as treated. out: the ones marked a mistake. products: nil, not known yet.
    static func drainSave(keep: Int, out: Int, answer: DrainAnswer, products: Int?) -> (words: String, works: Bool) {
        let mistakes = out == 0 ? "" : (out == 1 ? "1 mistake" : "\(out) mistakes")
        if keep == 0 { return ("Save " + mistakes, true) }
        if case .notYet(let why) = answer { return (why, false) }
        if (products ?? 0) == 0 { return ("No products to pick from", false) }
        return ("Save \(keep) treated" + (out > 0 ? " and " + mistakes : ""), true)
    }

    /// Picking a product sets the unit the office counts it in (when it is one a tech can pick). He can change it.
    static func picked(_ row: DrainRow, product id: String, from products: [HubProduct]) -> DrainRow {
        var out = row
        out.product = id
        if let found = products.first(where: { $0.id == id }), units.contains(found.unit) { out.unit = found.unit }
        return out
    }

    /// After a box's Save.
    static func drainNote(asked: Int, gone: Int, refused: String) -> String {
        if !refused.isEmpty { return "The Hub would not take that: " + refused }
        return gone < asked ? "No signal: \(asked - gone) not saved. Nothing is lost, and what you typed is still here. Tap Save again." : ""
    }
    static func savingWords(done: Int, of all: Int) -> String { "Saving... \(done) of \(all)" }

    // ---- a day's drains on the map ----

    /// He tapped a drain on the map: every tap of that day on that drain is taken out of the answer, or, if it was
    /// out, put back. `said`: tap id to false for "Mistake". A tap on anything else changes nothing.
    static func flip(_ said: [String: Bool], _ taps: [LeftTap], kind: String, source: String) -> [String: Bool] {
        let mine = taps.filter { $0.kind == kind && Taps.key($0.source) == Taps.key(source) }
        guard kind == "sd", let first = mine.first else { return said }
        var out = said
        let takeOut = said[first.id] != false
        for t in mine { out[t.id] = takeOut ? false : nil }
        return out
    }

    /// The words over the map: "12 of 14 will be saved. 2 removed. Tap one to remove it. Tap it again to undo."
    /// onMap: how many of the day's drains are on this iPad's map. Fewer than there are: he is told.
    static func overWords(_ taps: [LeftTap], _ said: [String: Bool], onMap: Int) -> String {
        let out = taps.filter { said[$0.id] == false }.count
        var words = "\(taps.count - out) of \(taps.count) will be saved." + (out > 0 ? " \(out) removed." : "") + " Tap one to remove it. Tap it again to undo."
        if onMap < Set(taps.map { Taps.key($0.source) }).count { words += " Some are not on this map." }
        return words
    }

    /// The day's drains as the map is to show them: each drain's id (in any letter case) to whether it is taken out.
    static func overList(_ taps: [LeftTap], _ said: [String: Bool]) -> [String: Bool] {
        var out: [String: Bool] = [:]
        for t in taps { out[Taps.key(t.source)] = said[t.id] == false }
        return out
    }

    /// The picture while he looks over a day's drains: each of them in the tapped colour (solid), or hollow and
    /// ringed dark if he has taken it out; and all of them on the map, and open to a tap, at every zoom.
    /// Everything else is as it was. over nil: he is not looking over anything.
    static func dressOver(_ picture: MapPicture, _ over: [String: Bool]?) -> MapPicture {
        guard let over = over, !over.isEmpty else { return picture }
        var out = picture
        for i in out.sources.indices where out.sources[i].kind == "sd" {
            guard let taken = over[Taps.key(out.sources[i].id)] else { continue }
            out.sources[i].color = taken ? TapLook.color(outColor, sent: false) : picture.tappedColor
            out.always.insert(out.sources[i].n)
        }
        return out
    }

    // ---- sending ----

    /// Ids in the bunches the Hub's doors take.
    static func bunches(_ ids: [String], of size: Int = sendMost) -> [[String]] {
        guard size > 0 else { return [] }
        return stride(from: 0, to: ids.count, by: size).map { Array(ids[$0..<min($0 + size, ids.count)]) }
    }
}
