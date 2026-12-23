//
//  RuleBook.swift
//  MADxSync
//
//  THE HUB'S OWN RULE FILE, RUN ON THE iPAD.
//
//  What a truck's spray touched is worked out in ONE place: the Hub's file
//  truckBand.js. The Hub runs it on its map, and the upload page runs it on the
//  phone at the review. This class runs that SAME file here, inside the app,
//  with no internet, using the JavaScript engine every iPad already has.
//
//  So there is one rulebook. This app has no copy of the rules written a second
//  time in its own language, and nothing in this file decides anything.
//
//  The files it runs (in MADxSync/Rules, each ending in .txt so Xcode copies
//  it into the app exactly as it is, instead of trying to compile it):
//     unitLines.js.txt    the Hub's file, an exact copy (product names by line)
//     truckBand.js.txt    the Hub's file, an exact copy (the rules)
//     ruleBridge.js.txt   the app's own: carries the question in and the answer out
//
//  Added Dec 22 2026 with the rule check (RuleProofView.swift).
//

import Foundation
import JavaScriptCore

final class RuleBook {

    /// What went wrong, in words that can be shown on the screen.
    struct Failure: Error {
        let words: String
    }

    /// The files, in the order they are run.
    static let fileNames = ["unitLines.js", "truckBand.js", "ruleBridge.js"]

    private let context: JSContext

    /// Each file that was read, and how many characters it holds.
    private(set) var filesRead: [String] = []

    /// Starts the engine and runs the three files. Throws if a file is missing or will not run.
    init() throws {
        guard let made = JSContext() else {
            throw Failure(words: "This iPad could not start its JavaScript engine.")
        }
        context = made
        for name in RuleBook.fileNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "txt") else {
                throw Failure(words: "The file \(name).txt is not inside the app. It should be in the Rules folder.")
            }
            let text: String
            do {
                text = try String(contentsOf: url, encoding: .utf8)
            } catch {
                throw Failure(words: "The file \(name).txt is inside the app but could not be read.")
            }
            context.evaluateScript(text, withSourceURL: URL(string: "madx-rules://" + name))
            try stopIfBroken(doing: "reading " + name)
            filesRead.append("\(name): \(text.count) characters")
        }
    }

    /// The unit's rows in, each spray and what it touched out.
    ///   rowsText   the unit's rows as the upload page reads them (a JSON list)
    ///   mapText    the sources on the iPad: { fields, polylines, pointSites } (JSON)
    ///   reachFeet  the reach to use for a row that logged none
    /// Returns JSON text: one entry for each spray, with the parts of sources it touched.
    func touched(rowsText: String, mapText: String, reachFeet: Double) throws -> String {
        guard let rules = context.objectForKeyedSubscript("MADxRules"), !rules.isUndefined else {
            throw Failure(words: "The bridge file did not load: MADxRules is missing.")
        }
        let answer: JSValue? = rules.invokeMethod("touched", withArguments: [rowsText, mapText, reachFeet])
        try stopIfBroken(doing: "working out what the sprays touched")
        guard let got = answer, got.isString, let text = got.toString() else {
            throw Failure(words: "The rule file gave no answer.")
        }
        return text
    }

    /// Runs one line of JavaScript and returns what it gives back, as text.
    /// Used by the rule check to run its made-up big case. Not for anything a tech does.
    func ask(_ script: String, doing what: String) throws -> String {
        let answer: JSValue? = context.evaluateScript(script)
        try stopIfBroken(doing: what)
        guard let got = answer, !got.isUndefined, !got.isNull, let text = got.toString() else {
            return ""
        }
        return text
    }

    /// If the last thing run threw an error inside the engine, turn it into a Failure with the line it happened on.
    private func stopIfBroken(doing what: String) throws {
        guard let problem = context.exception else { return }
        context.exception = nil
        let reason: String = problem.toString() ?? "no reason given"
        let line: String = problem.objectForKeyedSubscript("line")?.toString() ?? "?"
        throw Failure(words: "The rule file failed while \(what): \(reason) (line \(line))")
    }
}
