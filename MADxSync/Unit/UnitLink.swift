//
//  UnitLink.swift
//  MADxSync
//
//  THE APP'S LINK TO A TRUCK UNIT (HEN or FLO), over the unit's own Wi-Fi.
//
//  It asks the unit two things, both of which the unit already answers for its
//  own pages (the HEN repo, src/Web/WebBridge.cpp). Nothing was added to the
//  firmware for the app.
//     /identity    who are you: serial, name, firmware
//     /logs/info   when was your log last taken, and is the valve open
//     /logs/all    your whole log, as one checked file (the Download logs file)
//     /track       the new part of today's log, from wherever the reader left off
//                  (UnitWatch.swift; built for the unit's own Spray Map)
//
//  It only reads. Nothing here changes, marks or removes anything on a unit,
//  and nothing here drives a valve or a nozzle.
//
//  THE WI-FI PIN. An iPad on a unit's Wi-Fi has no internet through it, so iPadOS
//  sends ordinary traffic over cellular, where the unit cannot be reached. These
//  requests are therefore held to Wi-Fi (allowsCellularAccess = false), the way
//  the old app's link to the unit was. The Hub is asked through a different
//  link (Outbox.swift), which may use cellular.
//
//  Added Dec 23 2026 with App 4.
//

import Foundation

/// Who a unit says it is.
struct UnitIdentity: Equatable {
    let serial: String        // 12 hex digits, capitals
    let name: String
    let version: String
    /// The serial's last four, as on the unit's own pages.
    var lastFour: String { String(serial.suffix(4)) }
}

/// What came of asking a unit for its log.
enum LogTake: Equatable {
    case file(Data)           // it sent something (not yet checked)
    case valveOpen            // "Close the valve first."
    case noAnswer             // the unit could not be reached, or stopped partway
}

final class UnitLink {

    static let address = "http://192.168.4.1"

    private let quick: URLSession      // "are you there?": gives up fast
    private let patient: URLSession    // the whole log: a full unit takes about half a minute

    init() {
        let a = URLSessionConfiguration.ephemeral
        a.allowsCellularAccess = false
        a.waitsForConnectivity = false
        a.timeoutIntervalForRequest = 3
        a.timeoutIntervalForResource = 4
        quick = URLSession(configuration: a)
        let b = URLSessionConfiguration.ephemeral
        b.allowsCellularAccess = false
        b.waitsForConnectivity = false
        b.timeoutIntervalForRequest = 20
        b.timeoutIntervalForResource = 120
        patient = URLSession(configuration: b)
    }

    /// Read /identity. Nothing unless it is a MADx unit's answer (a serial of 12 hex digits).
    static func identity(from data: Data) -> UnitIdentity? {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let serial = ((top["serial"] as? String) ?? "").trimmingCharacters(in: .whitespaces).uppercased()
        let hex = Set("0123456789ABCDEF")
        if serial.count != 12 || !serial.allSatisfy({ hex.contains($0) }) { return nil }
        let name = ((top["ssid"] as? String) ?? "").trimmingCharacters(in: .whitespaces)
        return UnitIdentity(serial: serial, name: name.isEmpty ? "Unit " + String(serial.suffix(4)) : name, version: (top["version"] as? String) ?? "")
    }

    /// Read /logs/info: when the log was last taken (seconds since 1970; nothing if never or not known).
    static func lastTaken(from data: Data) -> Double? {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let last = (top["last"] as? NSNumber)?.doubleValue else { return nil }
        // (0: never. 1: taken, but the unit had no clock then.)
        return last > 1_000_000_000 ? last : nil
    }

    /// Is a unit in reach? Nothing when there is none.
    func identity() async -> UnitIdentity? {
        guard let got = await get("/identity", on: quick), got.status == 200 else { return nil }
        return UnitLink.identity(from: got.data)
    }

    /// Read /logs/info: is a valve open (or a flow test running)? While it is, the unit will not hand its log over.
    static func valveOpen(from data: Data) -> Bool {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return false }
        return ((top["busy"] as? NSNumber)?.intValue ?? 0) != 0
    }

    func info() async -> (lastTaken: Double?, valveOpen: Bool)? {
        guard let got = await get("/logs/info", on: quick), got.status == 200 else { return nil }
        return (UnitLink.lastTaken(from: got.data), UnitLink.valveOpen(from: got.data))
    }

    /// Ask the unit for its whole log.
    func takeLog() async -> LogTake {
        guard let got = await get("/logs/all", on: patient) else { return .noAnswer }
        if got.status == 409 { return .valveOpen }
        if got.status != 200 { return .noAnswer }
        return .file(got.data)
    }

    /// The new part of today's log, from `from` characters in. The unit sends at most 8 KB at a time.
    func track(from: Int) async -> TrackPiece? {
        guard let url = URL(string: UnitLink.address + "/track?from=" + String(max(0, from))) else { return nil }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        do {
            let (data, response) = try await quick.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            var headers: [String: String] = [:]
            for (key, value) in http.allHeaderFields { headers[String(describing: key)] = String(describing: value) }
            return UnitWatch.piece(headers: headers, data: data)
        } catch {
            return nil
        }
    }

    private func get(_ path: String, on web: URLSession) async -> (status: Int, data: Data)? {
        guard let url = URL(string: UnitLink.address + path) else { return nil }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        do {
            let (data, response) = try await web.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            return (http.statusCode, data)
        } catch {
            return nil
        }
    }
}
