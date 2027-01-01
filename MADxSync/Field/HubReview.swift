//
//  HubReview.swift
//  MADxSync
//
//  WHAT HE SAID GOES TO THE HUB, AND THE HUB DECIDES (App 7).
//
//  The answers he gives on the iPad (Answers.swift) are worth nothing to the Hub
//  until the unit's log is there: the Hub checks every answer against its own
//  rows of that spray. So the order is always:
//
//     1. He taps "Pull your work". The log goes to the Hub's upload door (Outbox.swift).
//     2. The Hub's green receipt carries a pass for that upload: the same pass the
//        upload page is handed to open its review. The app keeps it (PassBook).
//     3. The app asks the Hub what the upload page asks it ("review_data"): the
//        unit's rows and the sources near them, as the HUB holds them.
//     4. The Hub's own review file, run on the iPad, sorts that (FieldBook.hubPlan).
//        Where the Hub's view of a spray shows the very same sources he answered
//        for, his answers are sent through the review's own door ("review_answers").
//        The upload function then checks each one again, as it does for the page.
//     5. The app asks once more, and keeps what the Hub is STILL asking about
//        (HubView). That, not the iPad's own count, is what the strip shows for
//        every spray the Hub holds. So a spray the Hub did not take an answer for
//        comes back into the count by itself, the way the Hub sees it.
//
//  THE WHOLE REVIEW IS IN THE APP (App 8). Everything the Hub asks about a truck's
//  sprays is asked on the iPad: one source each, more than one, and "What was it
//  at?" for a spray that touched nothing or where he said No to all it touched. A
//  tech on the app is never sent to the upload page or the field page.
//
//  THE APP CAN ONLY EVER SAY LESS THAN THE HUB WOULD ACCEPT, NEVER MORE. It uses
//  the doors the upload page uses, with the pass the upload page would be handed.
//  It has no door of its own into the Hub.
//
//  Nothing here needs the tech. It runs after a log is delivered, and a few
//  seconds after he answers a spray the Hub already holds.
//
//  HOW OFTEN (HubRound.due). The Hub has a brake on how much one upload may be
//  asked in an hour. A round goes about 20 seconds after his last answer, so a
//  run of answers goes together; after six rounds in an hour they are spaced ten
//  minutes apart, which keeps a whole hour under the brake. A new log is a new
//  upload, with a brake of its own, and is always asked about at once.
//
//  Added Dec 23 2026 with App 7.
//

import Foundation

/// The pass on a green receipt: which upload, and its key.
struct ReviewPass: Codable, Equatable {
    let upload: String
    let key: String
}

/// A pass as kept on the iPad, with when it was handed over. The Hub keeps a review open for 14 days.
struct KeptPass: Codable, Equatable {
    let upload: String
    let key: String
    let at: Double

    static let openFor: TimeInterval = 13 * 86400        // a day inside the Hub's 14, so the app stops asking first

    func open(now: Date) -> Bool { now.timeIntervalSince1970 - at < KeptPass.openFor }
}

/// Why answers kept on this device have not gone to the Hub yet (HubRound.wait).
enum SendWait: Equatable {
    case none                               // nothing is waiting
    case soon                               // it goes within seconds, by itself
    case needUnit                           // the Hub will not take them until the unit's log is sent again
    case until(Date, hubAsked: Bool)        // it goes by itself at that time (hubAsked: the Hub told the app to wait)
}

/// What the Hub is still asking about for one unit, as of the last time the app asked.
struct HubView: Codable, Equatable {
    let upload: String           // the pass this view was asked with
    let toMs: Double             // every spray that began at or before this moment is the Hub's to count, not the iPad's
    let clean: [TallySpray]      // the Hub's own view of them: its rows, its sources
    let mixed: [TallySpray]
    var none: [TallySpray]? = nil    // touched nothing, with sources close by: "What was it at?"
    let more: Bool               // the Hub handed over only the oldest part of a long history
    let at: Double               // when the app asked
    /// (App 45) The sprays the Hub holds a MISTAKE mark for, by the moment each began (thousandths of a second).
    /// nil: a view kept by an older app, or a Hub older than 459.
    var mistakes: [Double]? = nil
}

/// One small file for each unit, on the shelf of the Hub it belongs to.
struct UnitShelf<Kept: Codable> {
    let folder: String
    let shelf: String

    private func file(_ serial: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent(folder + "-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(serial + ".json")
    }

    func load(_ serial: String) -> Kept? {
        guard let at = file(serial), let data = try? Data(contentsOf: at) else { return nil }
        return try? JSONDecoder().decode(Kept.self, from: data)
    }

    func save(_ serial: String, _ kept: Kept) -> Bool {
        guard let at = file(serial), let data = try? JSONEncoder().encode(kept) else { return false }
        return (try? data.write(to: at, options: .atomic)) != nil
    }

    func remove(_ serial: String) {
        if let at = file(serial) { try? FileManager.default.removeItem(at: at) }
    }

    /// Remove everything (for tests).
    func empty() {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: base.appendingPathComponent(folder + "-" + shelf, isDirectory: true))
    }
}

enum HubShelves {
    static func passes(_ shelf: String) -> UnitShelf<KeptPass> { UnitShelf(folder: "Passes", shelf: shelf) }
    /// A DOT's pass to its own review (the upload door hands it over under other names than a truck's).
    static func dotPasses(_ shelf: String) -> UnitShelf<KeptPass> { UnitShelf(folder: "DotPasses", shelf: shelf) }
    /// The day page as he left it, for each DOT (Field/DotWork.swift, DayKept).
    static func daySaid(_ shelf: String) -> UnitShelf<DayKept> { UnitShelf(folder: "DaySaid", shelf: shelf) }
    static func views(_ shelf: String) -> UnitShelf<HubView> { UnitShelf(folder: "HubViews", shelf: shelf) }
}

/// What the review's door answered.
enum HubSaid {
    case yes(Data, [String: Any])      // ok: true. The answer as it came, and read.
    case closed                        // this pass does not open a review (any more)
    case tooMany                       // the Hub's brake: wait an hour
    case noSignal                      // not reached, or not an answer: try again later
}

/// The review's door: the same address as the upload door, spoken to in JSON, as the upload page does.
final class HubReview {

    private let address: String
    private let web: URLSession

    init(hub: String = HubChoice.address) {
        address = hub + "/functions/v1/unit-upload"
        let setup = URLSessionConfiguration.ephemeral
        setup.waitsForConnectivity = false
        setup.timeoutIntervalForRequest = 45
        setup.timeoutIntervalForResource = 90
        web = URLSession(configuration: setup)
    }

    /// What the door's answer means.
    static func read(_ data: Data) -> HubSaid {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return .noSignal }
        if (top["ok"] as? Bool) == true { return .yes(data, top) }
        let code = (top["code"] as? String) ?? ""
        if code == "no_review" { return .closed }
        if code == "too_many" { return .tooMany }
        return .noSignal
    }

    func ask(_ action: String, _ pass: KeptPass, _ more: [String: Any] = [:]) async -> HubSaid {
        guard let url = URL(string: address) else { return .noSignal }
        var body: [String: Any] = more
        body["action"] = action; body["upload"] = pass.upload; body["key"] = pass.key
        guard let sent = try? JSONSerialization.data(withJSONObject: body) else { return .noSignal }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        do {
            let (data, response) = try await web.upload(for: request, from: sent)
            guard response is HTTPURLResponse else { return .noSignal }
            return HubReview.read(data)
        } catch {
            return .noSignal
        }
    }
}

/// The parts of a round that decide something, kept apart from the network so a test can read them.
enum HubRound {

    static let sprayLimit = 150          // the Hub takes 200 sprays and 600 answers in one request
    static let answerLimit = 500
    static let afterNewLog: TimeInterval = 60          // a failed try after a new log waits this long
    static let settle: TimeInterval = 20               // answers go this long after his last one, so a run of them goes together
    static let quickRounds = 6                         // this many rounds in an hour go that quickly ...
    static let between: TimeInterval = 600             // ... and after that they are this far apart (the Hub's brake: 300 an hour, a round costs about 22)
    static let afterTooMany: TimeInterval = 3600

    /// Should the app ask the Hub now? `answers`: the ones ready to go (not one still waiting on "What was it at?").
    /// `recent`: when the app asked for this upload before.
    ///   - a log was delivered since the view was made: yes (a failed try waits a minute)
    ///   - he has answered sprays the Hub holds: yes, 20 seconds after his last answer; once six rounds have gone
    ///     in the past hour, ten minutes apart
    ///   - the Hub handed over only part of a long history, with nothing left to ask in that part: yes, ten minutes apart
    static func due(pass: KeptPass?, view: HubView?, answers: [SprayAnswer], recent: [Date] = [], lastTry: Date?, holdUntil: Date?, now: Date) -> Bool {
        guard let pass = pass, pass.open(now: now) else { return false }
        if let hold = holdUntil, now < hold { return false }
        let waited = lastTry.map { now.timeIntervalSince($0) } ?? .infinity
        guard let view = view, view.upload == pass.upload else { return waited >= afterNewLog }
        let nextPart = view.more && view.clean.isEmpty && view.mixed.isEmpty && (view.none ?? []).isEmpty
        if nextPart && waited >= between { return true }
        let toSend = within(answers, toMs: view.toMs)
        guard let last = toSend.map({ $0.at }).max() else { return false }
        let quiet = now.timeIntervalSince1970 - last >= settle
        let inHour = recent.filter { now.timeIntervalSince($0) < 3600 }.count
        return quiet && waited >= (inHour < quickRounds ? settle : between)
    }

    /// WHY ANSWERS KEPT HERE HAVE NOT GONE YET (App 35), for the strip to say. It reads the same things `due` reads,
    /// and must be kept in step with it: whenever `due` will not send for more than a moment, this says why and
    /// until when. Before this, the strip showed "Sending to the Hub..." with a wheel turning for as long as it took,
    /// which after six rounds in an hour is ten minutes, after the Hub's own brake an hour, and with no pass for ever.
    static func wait(pass: KeptPass?, view: HubView?, answers: [SprayAnswer], recent: [Date] = [], lastTry: Date?, holdUntil: Date?, now: Date) -> SendWait {
        guard let view = view else { return .none }
        let toSend = within(answers, toMs: view.toMs)
        guard let last = toSend.map({ $0.at }).max() else { return .none }
        // No pass, or one the Hub has closed by now: nothing goes until the unit's log is sent again.
        guard let pass = pass, pass.open(now: now) else { return .needUnit }
        if let hold = holdUntil, now < hold { return .until(hold, hubAsked: true) }
        guard view.upload == pass.upload else { return .soon }       // a new log: the view is asked for within a minute
        guard let tried = lastTry else { return .soon }
        let inHour = recent.filter { now.timeIntervalSince($0) < 3600 }.count
        let next = max(tried.addingTimeInterval(inHour < quickRounds ? settle : between), Date(timeIntervalSince1970: last + settle))
        return next.timeIntervalSince(now) > soonWithin ? .until(next, hubAsked: false) : .soon
    }
    static let soonWithin: TimeInterval = 45           // going within this long is "sending", not "waiting"

    /// The answers the Hub's view is to be asked about: every one for a spray that began at or before the
    /// moment that view reaches. Later sprays are not in a log the Hub holds yet: their answers wait.
    static func within(_ answers: [SprayAnswer], toMs: Double?) -> [SprayAnswer] {
        guard let to = toMs else { return [] }
        return answers.filter { answer in Answers.ms(answer.start).map { $0 <= to } ?? false }
    }

    /// Split the answers into requests the Hub will take. A spray's answers are never split across two.
    static func requests(_ groups: [[[String: Any]]]) -> [[[String: Any]]] {
        var out: [[[String: Any]]] = [], now: [[String: Any]] = [], sprays = 0
        for group in groups where !group.isEmpty {
            if sprays >= sprayLimit || now.count + group.count > answerLimit {
                if !now.isEmpty { out.append(now) }
                now = []; sprays = 0
            }
            now.append(contentsOf: group); sprays += 1
        }
        if !now.isEmpty { out.append(now) }
        return out
    }

    /// What became of the answers the Hub was asked about.
    ///   took:     the Hub holds his answer for that spray now
    ///   again:    the Hub is still asking about that spray (it sees other sources than he answered for, or it
    ///             would not take the answer): it is back in the count, as the Hub sees it
    ///   notAsked: the Hub was not asking about that spray at all (already answered there, or by the Hub's
    ///             rows and sources it touched nothing): his answer was not sent
    static func outcome(asked: [SprayAnswer], sent: [String], stillAsked: [TallySpray]) -> (took: Int, again: Int, notAsked: Int) {
        let waiting = Set(stillAsked.compactMap { Answers.ms($0.start) }), went = Set(sent.compactMap { Answers.ms($0) })
        var took = 0, again = 0, notAsked = 0
        for answer in asked {
            guard let at = Answers.ms(answer.start) else { notAsked += 1; continue }
            if waiting.contains(at) { again += 1 } else if went.contains(at) { took += 1 } else { notAsked += 1 }
        }
        return (took, again, notAsked)
    }

    /// What to tell him after a round.
    static func words(took: Int, again: Int, notAsked: Int) -> String {
        var parts: [String] = []
        if took > 0 { parts.append(took == 1 ? "The Hub took your answer for 1 spray." : "The Hub took your answers for \(took) sprays.") }
        if again > 0 { parts.append(again == 1 ? "1 spray to answer again: the Hub sees it differently." : "\(again) sprays to answer again: the Hub sees them differently.") }
        if notAsked > 0 { parts.append(notAsked == 1 ? "1 answer was not needed: the Hub is not asking about that spray." : "\(notAsked) answers were not needed: the Hub is not asking about those sprays.") }
        return parts.joined(separator: " ")
    }
}
