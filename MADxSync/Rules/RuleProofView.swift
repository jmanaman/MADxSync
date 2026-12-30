//
//  RuleProofView.swift
//  MADxSync
//
//  THE RULE CHECK. One screen, one button.
//
//  It shows, on the iPad in your hand: the Hub's own rule file runs here, gives
//  the right answers, and how long it takes. The cases it runs and their right
//  answers are in RuleProof.swift, which the tests use too.
//
//  HOW TO OPEN IT: in Xcode, Edit Scheme > Run > Arguments, tick -ruleCheck, and
//  run. A tech never sees this screen.
//
//  Added Dec 22 2026.
//

import SwiftUI
import UIKit

struct RuleProofLine: Identifiable {
    let id = UUID()
    let mark: String      // "PASS", "FAIL" or "" for a plain line
    let words: String
}

struct RuleProofView: View {
    @State private var lines: [RuleProofLine] = []
    @State private var working = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Rule file check")
                    .font(.largeTitle.bold())
                Text("This runs the Hub's own rule file on \(Phone.here), on made-up ground. Nothing is sent anywhere.")
                    .font(.body)
                    .foregroundColor(.secondary)
                Button(action: start) {
                    Text(working ? "Working..." : "Run the check")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(working ? Color.gray : Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .disabled(working)
                ForEach(lines) { line in
                    HStack(alignment: .top, spacing: 10) {
                        if !line.mark.isEmpty {
                            Text(line.mark)
                                .font(.body.bold())
                                .foregroundColor(line.mark == "PASS" ? .green : .red)
                                .frame(width: 52, alignment: .leading)
                        }
                        Text(line.words)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(24)
        }
    }

    private func start() {
        working = true
        lines = []
        Task { @MainActor in
            // A short wait first, so "Working..." shows before the iPad gets busy.
            try? await Task.sleep(nanoseconds: 150_000_000)
            lines = RuleProofView.runCheck()
            working = false
        }
    }

    private static func runCheck() -> [RuleProofLine] {
        var out: [RuleProofLine] = []
        func say(_ words: String) { out.append(RuleProofLine(mark: "", words: words)) }
        func mark(_ ok: Bool, _ words: String) { out.append(RuleProofLine(mark: ok ? "PASS" : "FAIL", words: words)) }
        var allGood = true

        say("\(Phone.hereCap): \(machineName()), \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")

        // 1. Start the engine and read the files.
        let book: RuleBook
        var clock = CFAbsoluteTimeGetCurrent()
        do {
            book = try RuleBook()
        } catch let failure as RuleBook.Failure {
            mark(false, failure.words)
            return out
        } catch {
            mark(false, "The rule file could not be started: \(error.localizedDescription)")
            return out
        }
        mark(true, "The engine started and read the three files in \(milliseconds(since: clock)) ms.")
        for file in book.filesRead { say("   " + file) }

        // 2. Are the Hub's two files the ones this app was given?
        for name in RuleBook.hubFingerprints.keys.sorted() {
            let same = RuleBook.fingerprint(ofFile: name) == RuleBook.hubFingerprints[name]
            allGood = allGood && same
            mark(same, same ? "\(name) is the Hub's file, exactly." : "\(name) is NOT the file the Hub holds. The app's copy has been changed.")
        }

        // 3. The small case, handed across as text the way real rows will be.
        do {
            clock = CFAbsoluteTimeGetCurrent()
            let answer = try RuleProof.small(with: book)
            let took = milliseconds(since: clock)
            let right = RuleProof.isRight(answer)
            allGood = allGood && right
            mark(right, "One spray, \(answer.gallons) gallons, to the left. It touched: \(answer.touched.isEmpty ? "nothing" : answer.touched.joined(separator: ", ")). (\(took) ms)")
            say("   Right answer: \(RuleProof.smallRight.joined(separator: ", ")). Not the south field, the south ditch, the south site or the far field.")
        } catch let failure as RuleBook.Failure {
            allGood = false
            mark(false, failure.words)
        } catch {
            allGood = false
            mark(false, "The small case could not be run: \(error.localizedDescription)")
        }

        // 4. The big case, three times, timed.
        do {
            try RuleProof.prepareBig(with: book)
            var times: [Int] = []
            var answer = RuleProof.bigRight
            for _ in 0..<3 {
                clock = CFAbsoluteTimeGetCurrent()
                answer = try RuleProof.big(with: book)
                times.append(milliseconds(since: clock))
            }
            let right = RuleProof.isRight(answer)
            let want = RuleProof.bigRight
            allGood = allGood && right
            mark(right, "\(answer.sprays) sprays against \(answer.sources) sources: \(answer.asked) had something to ask, \(answer.parts) parts of sources touched, \(answer.sqFt) sq ft and \(answer.feet) ft covered.")
            say("   Right answer: \(want.sprays) sprays, \(want.sources) sources, \(want.asked) to ask, \(want.parts) parts, \(want.sqFt) sq ft, \(want.feet) ft.")
            say("   Time for all \(want.sprays) sprays, three runs: \(times.map { String($0) + " ms" }.joined(separator: ", ")).")
        } catch let failure as RuleBook.Failure {
            allGood = false
            mark(false, failure.words)
        } catch {
            allGood = false
            mark(false, "The big case could not be run: \(error.localizedDescription)")
        }

        mark(allGood, allGood ? "The Hub's rule file runs on \(Phone.here) and gives the right answers." : "Something is wrong. Send a screenshot of this screen.")
        return out
    }

    private static func milliseconds(since start: CFAbsoluteTime) -> Int {
        Int(((CFAbsoluteTimeGetCurrent() - start) * 1000).rounded())
    }

    /// The model of this iPad as Apple numbers it, such as "iPad13,18".
    private static func machineName() -> String {
        var info = utsname()
        uname(&info)
        return withUnsafePointer(to: &info.machine) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }
}
