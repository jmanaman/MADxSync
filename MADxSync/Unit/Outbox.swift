//
//  Outbox.swift
//  MADxSync
//
//  LOGS WAITING TO BE SENT, AND SENDING THEM. Store and forward.
//
//  A log taken from a unit is kept on this iPad, untouched, until the Hub says it
//  has it. Then, and only then, the iPad's copy is removed. The unit still holds
//  everything, and sending a log twice never hurts: the Hub counts rows it
//  already has as "already in".
//
//  The file goes to the Hub's upload door (the function "unit-upload"), the same
//  door the upload page uses, as the same plain bytes. No sign-in, as there. The
//  app puts nothing in the Hub any other way (the Hub's BUILD_RULES.md, rule 3).
//
//  What the Hub's answer means for the iPad's copy:
//     green                          the rows are in. Copy removed.
//     amber (a new unit, or a file   the Hub SAVED the file and is holding it for
//       the Hub cannot read yet)     the office. Copy removed.
//     "not a MADx log" /             the Hub will never take this file. Copy removed;
//       "not complete"               the tech is told to send again.
//     anything else, or no answer    kept, and tried again later.
//
//  Kept on this iPad, one shelf for each Hub (practice and real never mix): each
//  log as the unit sent it, with a small note beside it (which unit, when).
//
//  Added Dec 23 2026 with App 4.
//

import Foundation

/// One log waiting on this iPad.
struct WaitingLog: Identifiable, Codable, Equatable {
    let id: String
    let serial: String
    let name: String
    let takenAt: Double       // seconds since 1970
    let bytes: Int
    let rows: Int
    var tries: Int
    var said: String          // what the Hub (or the app) last said about it; empty before the first try
    var dot: Bool?            // it is a DOT's log (nothing: a truck's, or kept before the app took DOT logs)
}

/// What came of sending one log.
enum SendResult: Equatable {
    case delivered(color: String, words: String, pass: ReviewPass?, dot: ReviewPass?)     // the Hub has it: green, or amber (held for the office). pass: a truck's green receipt opens its review. dot: a DOT's opens the DOT review
    case refused(words: String)                      // the Hub will never take this file
    case later(words: String)                        // try again later
}

/// The folder of waiting logs.
struct Outbox {
    let shelf: String

    private var folder: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let at = base.appendingPathComponent("Outbox-" + shelf, isDirectory: true)
        try? FileManager.default.createDirectory(at: at, withIntermediateDirectories: true)
        return at
    }
    private func fileURL(_ id: String) -> URL? { folder?.appendingPathComponent(id + ".csv") }
    private func noteURL(_ id: String) -> URL? { folder?.appendingPathComponent(id + ".json") }

    /// Keep a log. The file is written first and its note last, so a log is only ever listed once it is all there.
    /// Returns nothing if this iPad would not keep it.
    func add(file: Data, head: LogFile.Head, rows: Int, now: Date) -> WaitingLog? {
        let log = WaitingLog(id: UUID().uuidString, serial: head.serial, name: head.name, takenAt: now.timeIntervalSince1970, bytes: file.count, rows: rows, tries: 0, said: "", dot: head.type == "DOT" ? true : nil)
        guard let at = fileURL(log.id), (try? file.write(to: at, options: .atomic)) != nil else { return nil }
        guard save(log) else { try? FileManager.default.removeItem(at: at); return nil }
        return log
    }

    func save(_ log: WaitingLog) -> Bool {
        guard let at = noteURL(log.id), let note = try? JSONEncoder().encode(log) else { return false }
        return (try? note.write(to: at, options: .atomic)) != nil
    }

    /// Every log waiting, oldest first.
    func list() -> [WaitingLog] {
        guard let folder = folder, let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }
        var out: [WaitingLog] = []
        for name in names where name.hasSuffix(".json") {
            let at = folder.appendingPathComponent(name)
            guard let note = try? Data(contentsOf: at), let log = try? JSONDecoder().decode(WaitingLog.self, from: note) else { continue }
            if let file = fileURL(log.id), FileManager.default.fileExists(atPath: file.path) { out.append(log) }
        }
        return out.sorted { $0.takenAt < $1.takenAt }
    }

    func file(_ id: String) -> Data? {
        guard let at = fileURL(id) else { return nil }
        return try? Data(contentsOf: at)
    }

    /// Remove a log from this iPad. The note goes first, so a half-removed log is never listed.
    func remove(_ id: String) {
        if let at = noteURL(id) { try? FileManager.default.removeItem(at: at) }
        if let at = fileURL(id) { try? FileManager.default.removeItem(at: at) }
    }

    /// Remove everything (for tests).
    func empty() {
        if let folder = folder { try? FileManager.default.removeItem(at: folder) }
    }
}

/// The Hub's upload door.
final class HubUpload {

    private let address: String
    private let web: URLSession

    init(hub: String = HubChoice.address) {
        address = hub + "/functions/v1/unit-upload"
        let setup = URLSessionConfiguration.ephemeral
        setup.waitsForConnectivity = false
        setup.timeoutIntervalForRequest = 60
        setup.timeoutIntervalForResource = 90      // the upload page gives up after a minute and a half too
        web = URLSession(configuration: setup)
    }

    /// What the upload door's answer means.
    static func read(status: Int, data: Data) -> SendResult {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return .later(words: "Hub is not answering. It will try again.")
        }
        let words = (top["message"] as? String) ?? ""
        let code = (top["code"] as? String) ?? ""
        if (top["ok"] as? Bool) == true && code == "done" {
            // The pass the upload page is handed to open the spray review. (A DOT's receipt carries its own, under
            // other names: the truck's review is never opened for a DOT.)
            var pass: ReviewPass?
            if let upload = top["upload_id"] as? String, let key = top["review_key"] as? String, !upload.isEmpty, !key.isEmpty { pass = ReviewPass(upload: upload, key: key) }
            var dot: ReviewPass?
            if let upload = top["dot_upload_id"] as? String, let key = top["dot_review_key"] as? String, !upload.isEmpty, !key.isEmpty { dot = ReviewPass(upload: upload, key: key) }
            return .delivered(color: "green", words: words, pass: pass, dot: dot)
        }
        if code == "held_new_unit" || code == "held_cannot_read" { return .delivered(color: "amber", words: words, pass: nil, dot: nil) }
        if code == "not_madx" || code == "not_complete" { return .refused(words: words) }
        return .later(words: words.isEmpty ? "Hub is not answering. It will try again." : words)
    }

    /// Hand one log to the Hub, as the bytes the unit sent.
    func send(_ file: Data) async -> SendResult {
        guard let url = URL(string: address) else { return .later(words: "No signal. It will send when there is signal.") }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        do {
            let (data, response) = try await web.upload(for: request, from: file)
            guard let http = response as? HTTPURLResponse else { return .later(words: "No signal. It will send when there is signal.") }
            return HubUpload.read(status: http.statusCode, data: data)
        } catch {
            return .later(words: "No signal. It will send when there is signal.")
        }
    }
}
