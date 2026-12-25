//
//  UnitWatch.swift
//  MADxSync
//
//  THE UNIT'S ROWS, READ AS THE TRUCK WORKS, AND KEPT ON THE iPAD.
//
//  A unit hands over the NEW part of today's log from wherever the reader left
//  off (its address /track?from=<how far>, built for the unit's own Spray Map;
//  the HEN repo, src/Web/WebBridge.cpp). After each spray that is a few hundred
//  characters, not the whole day. Nothing was added to the firmware for the app.
//
//  The app keeps what it read, one file for each of the unit's days, so the count
//  of sprays survives closing the app and being out of the unit's reach.
//
//  THIS IS NOT THE LOG THAT IS SENT. What goes to the Hub is the unit's own whole,
//  checked file, taken with "Send to the Hub" (Outbox.swift). These rows are only
//  for counting sprays and drawing them as he works.
//
//  Only whole lines are kept. A line the unit was still writing is left for the
//  next read.
//
//  Added Dec 23 2026 with App 5.
//

import Foundation

/// What a unit says with a piece of today's log.
struct TrackPiece: Equatable {
    let day: String          // the unit's day this piece belongs to ("2026-12-23")
    let size: Int            // how long the unit's file for that day is now
    let reset: Bool          // the reader was past the end of the file: the unit started again from the top
    let data: Data
}

/// How far the iPad has read one unit's day.
struct WatchMark: Codable, Equatable {
    var day: String
    var offset: Int
    var name: String
}

struct UnitWatch {
    let shelf: String
    static let daysKept = 3

    /// The whole lines at the start of a piece: the bytes to keep, which end in a line end. Nothing if no line is whole yet.
    static func wholeLines(_ data: Data) -> Data {
        guard let last = data.lastIndex(of: 0x0A) else { return Data() }
        return data.prefix(through: last)
    }

    /// Read the unit's headers on a piece of today's log. Nothing if they are not a MADx unit's.
    static func piece(headers: [String: String], data: Data) -> TrackPiece? {
        var found: [String: String] = [:]
        for (key, value) in headers { found[key.lowercased()] = value }
        guard let day = found["x-track-day"], day.count == 10, let size = Int(found["x-track-size"] ?? "") else { return nil }
        return TrackPiece(day: day, size: size, reset: found["x-track-reset"] == "1", data: data)
    }

    /// Where the next read starts, and what to keep, given how far the iPad had read and what the unit sent.
    /// fresh: the unit's day is being read from its top (the first read of this unit, a new day, or a unit that
    /// started its file again), so what the iPad kept of that day is replaced.
    static func step(mark: WatchMark?, piece: TrackPiece, asked: Int) -> (fresh: Bool, keep: Data, next: Int) {
        let sameDay = mark != nil && mark?.day == piece.day && !piece.reset
        let from = sameDay ? asked : 0
        let keep = wholeLines(piece.data)
        return (!sameDay, keep, from + keep.count)
    }

    private func folder(_ serial: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let at = base.appendingPathComponent("Watch-" + shelf, isDirectory: true).appendingPathComponent(serial, isDirectory: true)
        try? FileManager.default.createDirectory(at: at, withIntermediateDirectories: true)
        return at
    }

    func mark(_ serial: String) -> WatchMark? {
        guard let at = folder(serial)?.appendingPathComponent("mark.json"), let data = try? Data(contentsOf: at) else { return nil }
        return try? JSONDecoder().decode(WatchMark.self, from: data)
    }

    /// Keep more of a unit's day. fresh: this day is being read from its top, so what was kept of it is replaced.
    /// The rows are written before the mark: if the app is closed between the two, the rows are simply read again
    /// (a row read twice is counted once).
    func keep(_ serial: String, name: String, day: String, lines: Data, fresh: Bool, next: Int) -> Bool {
        guard let dir = folder(serial) else { return false }
        let file = dir.appendingPathComponent(day + ".csv")
        if fresh || !FileManager.default.fileExists(atPath: file.path) {
            guard (try? lines.write(to: file, options: .atomic)) != nil else { return false }
        } else if !lines.isEmpty {
            guard let handle = try? FileHandle(forWritingTo: file) else { return false }
            defer { try? handle.close() }
            do { try handle.seekToEnd(); try handle.write(contentsOf: lines) } catch { return false }
        }
        guard let note = try? JSONEncoder().encode(WatchMark(day: day, offset: next, name: name)) else { return false }
        guard (try? note.write(to: dir.appendingPathComponent("mark.json"), options: .atomic)) != nil else { return false }
        prune(dir)
        return true
    }

    /// The unit's days the iPad holds, oldest first, as text.
    func texts(_ serial: String) -> [String] {
        guard let dir = folder(serial) else { return [] }
        return dayFiles(dir).compactMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    private func dayFiles(_ dir: URL) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        return names.filter { $0.hasSuffix(".csv") }.sorted().map { dir.appendingPathComponent($0) }
    }

    /// Only the newest few days are kept.
    private func prune(_ dir: URL) {
        let files = dayFiles(dir)
        if files.count <= UnitWatch.daysKept { return }
        for old in files.prefix(files.count - UnitWatch.daysKept) { try? FileManager.default.removeItem(at: old) }
    }

    /// Remove everything (for tests).
    func empty() {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        try? FileManager.default.removeItem(at: base.appendingPathComponent("Watch-" + shelf, isDirectory: true))
    }
}
