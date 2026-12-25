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
//     /get_totals  /get_flow_ext   your flow estimate: gallons, and each product
//
//  A DOT TOO (App 19, Dec 24 2026). A DOT's Wi-Fi is at the same address and
//  answers under other names (the madx-pager repo, src/main.cpp and
//  docs/DOT_LOG_CONTRACT.md). Nothing was added to its firmware either.
//     /api/config     who are you, is a breadcrumb running, when was your log
//                     last taken, your battery
//     /api/logs/all   your whole log, as one checked file
//  The app asks a DOT nothing else and tells it nothing at all.
//
//  IT READS, WITH ONE EXCEPTION (Dec 24 2026). resetTotals() tells the unit to set
//  its flow estimate back to zero: the one command its own "Reset Totals" button
//  sends. A tech reads those numbers off the app during the day and must be able
//  to zero them there. Nothing else here changes, marks or removes anything on a
//  unit, and nothing here can drive a valve or a nozzle.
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
    var dot = false           // it is a DOT (not a truck unit)
    /// The serial's last four, as on the unit's own pages.
    var lastFour: String { String(serial.suffix(4)) }
}

/// One product line of the unit's flow estimate.
struct UnitProduct: Equatable {
    let line: Int            // 1, 2 or 3
    let name: String         // the name typed on the unit, or empty
    let ounces: Double
}

/// The unit's flow estimate: what it reckons has gone out since it was last reset. Gallons of water, and the
/// ounces of each product that is set up on the unit (the first always; the second and third when they have a mix).
struct UnitTotals: Equatable {
    let gallons: Double
    let products: [UnitProduct]
}

/// What a DOT in reach says about itself.
struct DotState: Equatable {
    let identity: UnitIdentity
    let busy: Bool            // a breadcrumb is running (or its amount is being asked): it will not hand its log over
    let lastTaken: Double?    // when its log was last taken (seconds since 1970; nothing if never or not known)
    let battery: Int?         // percent
}

/// What answered at the unit's address.
enum UnitReach: Equatable {
    case none                 // nothing answered
    case truck(UnitIdentity)
    case other                // something answered that is not a truck unit: it may be a DOT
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

    /// Read a DOT's /api/config. Nothing unless it is a DOT's answer (a serial of 12 hex digits, and its firmware).
    /// It names itself as its own log file does: "DOT-" and the serial's last four.
    static func dot(from data: Data) -> DotState? {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let version = top["firmware"] as? String else { return nil }
        let serial = ((top["device_id"] as? String) ?? "").trimmingCharacters(in: .whitespaces).uppercased()
        let hex = Set("0123456789ABCDEF")
        if serial.count != 12 || !serial.allSatisfy({ hex.contains($0) }) { return nil }
        let last = (top["log_last"] as? NSNumber)?.doubleValue ?? 0
        var battery = (top["battery_pct"] as? NSNumber)?.intValue
        if let b = battery, b < 0 || b > 100 { battery = nil }
        return DotState(identity: UnitIdentity(serial: serial, name: "DOT-" + String(serial.suffix(4)), version: version, dot: true),
                        busy: (top["busy"] as? NSNumber)?.boolValue ?? false,
                        lastTaken: last > 1_000_000_000 ? last : nil, battery: battery)
    }

    /// Is a unit in reach? A truck unit says who it is at once. Anything else that answers may be a DOT: it is
    /// asked with dot(). (When nothing answers at all, nothing more is asked.)
    func reach() async -> UnitReach {
        guard let got = await get("/identity", on: quick) else { return .none }
        if got.status == 200, let unit = UnitLink.identity(from: got.data) { return .truck(unit) }
        return .other
    }

    func dot() async -> DotState? {
        guard let got = await get("/api/config", on: quick), got.status == 200 else { return nil }
        return UnitLink.dot(from: got.data)
    }

    /// Read /logs/info: is a valve open (or a flow test running)? While it is, the unit will not hand its log over.
    static func valveOpen(from data: Data) -> Bool {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return false }
        return ((top["busy"] as? NSNumber)?.intValue ?? 0) != 0
    }

    /// Read the unit's flow estimate, from the two pages its own Flow card reads:
    ///   /get_totals     "gallons=12.34&chemical=5.60" (gallons of water, ounces of the first product)
    ///   /get_flow_ext   { mix2, mix3, oz2, oz3, n1, n2, n3, ... } (the second and third product, and the names)
    /// The second and third product are shown only when a mix is set for them, as on the unit's own card.
    /// Nothing when the first page is not what it should be. With no second page: gallons and the first product.
    static func totals(from data: Data, ext: Data?) -> UnitTotals? {
        guard let text = String(data: data, encoding: .utf8) else { return nil }
        var found: [String: Double] = [:]
        for part in text.split(separator: "&") {
            let pair = part.split(separator: "=", maxSplits: 1)
            guard pair.count == 2, let value = Double(pair[1].trimmingCharacters(in: .whitespacesAndNewlines)), value.isFinite, value >= 0 else { continue }
            found[String(pair[0]).trimmingCharacters(in: .whitespacesAndNewlines)] = value
        }
        guard let gallons = found["gallons"], let first = found["chemical"] else { return nil }
        let more = ext.flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] } ?? [:]
        func name(_ n: Int) -> String { ((more["n\(n)"] as? String) ?? "").trimmingCharacters(in: .whitespaces) }
        var products = [UnitProduct(line: 1, name: name(1), ounces: first)]
        for n in [2, 3] {
            guard let mix = (more["mix\(n)"] as? NSNumber)?.doubleValue, mix > 0 else { continue }
            let ounces = (more["oz\(n)"] as? NSNumber)?.doubleValue ?? 0
            products.append(UnitProduct(line: n, name: name(n), ounces: ounces.isFinite && ounces >= 0 ? ounces : 0))
        }
        return UnitTotals(gallons: gallons, products: products)
    }

    func totals() async -> UnitTotals? {
        guard let got = await get("/get_totals", on: quick), got.status == 200 else { return nil }
        let ext = await get("/get_flow_ext", on: quick)
        return UnitLink.totals(from: got.data, ext: ext?.status == 200 ? ext?.data : nil)
    }

    /// Set the unit's flow estimate back to zero: the one command the unit's own "Reset Totals" button sends.
    /// THE ONLY THING THIS APP EVER TELLS A UNIT TO DO. It is a counter: nothing here can open or close a valve.
    static let resetCommand = "RESET_TOTALS"

    func resetTotals() async -> Bool {
        guard let got = await get("/cmd?data=" + UnitLink.resetCommand, on: quick) else { return false }
        return got.status == 200
    }

    func info() async -> (lastTaken: Double?, valveOpen: Bool)? {
        guard let got = await get("/logs/info", on: quick), got.status == 200 else { return nil }
        return (UnitLink.lastTaken(from: got.data), UnitLink.valveOpen(from: got.data))
    }

    /// Ask the unit for its whole log. (409: a truck's valve is open, or a DOT's breadcrumb is running.)
    func takeLog(dot: Bool = false) async -> LogTake {
        guard let got = await get(dot ? "/api/logs/all" : "/logs/all", on: patient) else { return .noAnswer }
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
