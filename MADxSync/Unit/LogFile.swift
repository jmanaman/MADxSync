//
//  LogFile.swift
//  MADxSync
//
//  IS THIS A WHOLE MADx LOG FILE?
//
//  A unit hands over one file with everything it holds (the HEN repo's
//  docs/LOG_FILE_CONTRACT.md). Before the app keeps a file to send, it checks
//  the file arrived whole, with the same four checks the Hub's upload function
//  makes (supabase/functions/unit-upload in the Hub's repo):
//     1. the first line starts "#MADX," and carries a serial of 12 hex digits
//     2. the last line starts "#END,"
//     3. the row count on that line is the number of rows in the file
//     4. the checksum on that line (CRC-32) is the checksum of every byte before it
//
//  THE APP DOES NOT READ THE ROWS. It checks the envelope and carries the file to
//  the Hub's upload door untouched. Only the Hub's upload function reads a log
//  into the Hub (the Hub's BUILD_RULES.md, rule 3).
//
//  TWIN (the Hub's "Code that exists twice"): asUnitWroteIt, the "#END," search,
//  the first line and the CRC-32 here follow the functions of the same names in
//  the Hub's unit-upload function. The Hub is the judge: if the two ever
//  disagreed, the Hub would refuse a file the app kept ("File is not complete"),
//  and the app says so and stops sending that file.
//
//  Added Dec 23 2026 with App 4.
//

import Foundation

enum LogFile {

    /// What the first line says.
    struct Head: Equatable {
        let type: String          // HEN, FLO or DOT
        let serial: String        // 12 hex digits, capitals
        let name: String
        let firmware: String
    }

    /// What the check found.
    struct Verdict: Equatable {
        let whole: Bool
        let head: Head?
        let rows: Int             // the number of rows, when whole
    }

    private static let table: [UInt32] = {
        var made = [UInt32](repeating: 0, count: 256)
        for n in 0..<256 {
            var c = UInt32(n)
            for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1) }
            made[n] = c
        }
        return made
    }()

    /// CRC-32 (the zip and PNG one) of the first `end` bytes.
    static func crc32(_ bytes: [UInt8], upTo end: Int) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        var i = 0
        let stop = min(max(end, 0), bytes.count)
        while i < stop {
            c = table[Int((c ^ UInt32(bytes[i])) & 0xFF)] ^ (c >> 8)
            i += 1
        }
        return c ^ 0xFFFFFFFF
    }

    /// Phones and file tools sometimes rewrite line ends, or put an invisible mark at the very start.
    /// Neither touches the data. Both are undone: every line ends CR LF again, as the unit wrote it.
    static func asUnitWroteIt(_ raw: [UInt8]) -> [UInt8] {
        var start = 0
        if raw.count >= 3 && raw[0] == 0xEF && raw[1] == 0xBB && raw[2] == 0xBF { start = 3 }
        var out: [UInt8] = []
        out.reserveCapacity(raw.count + 64)
        var i = start
        while i < raw.count {
            if raw[i] == 0x0A && (i == start || raw[i - 1] != 0x0D) { out.append(0x0D) }
            out.append(raw[i])
            i += 1
        }
        return out
    }

    private static func starts(_ bytes: [UInt8], with text: String, at: Int) -> Bool {
        let want = Array(text.utf8)
        if at < 0 || at + want.count > bytes.count { return false }
        var i = 0
        while i < want.count {
            if bytes[at + i] != want[i] { return false }
            i += 1
        }
        return true
    }

    /// Where the "#END," line starts (it must begin a line), or nothing.
    private static func endLine(_ bytes: [UInt8]) -> Int? {
        var i = bytes.count - 5
        while i >= 2 {
            if bytes[i] == 0x23 && bytes[i - 1] == 0x0A && bytes[i - 2] == 0x0D && starts(bytes, with: "#END,", at: i) { return i }
            i -= 1
        }
        return nil
    }

    /// "#MADX,1,<type>,<serial>,<name>,<firmware>,<power-up number>,<made at UTC>"
    static func head(_ bytes: [UInt8]) -> Head? {
        guard starts(bytes, with: "#MADX,", at: 0) else { return nil }
        let end = bytes.firstIndex(of: 0x0A) ?? bytes.count
        if end > 400 { return nil }
        guard var line = String(bytes: bytes[0..<end], encoding: .utf8) else { return nil }
        if line.hasSuffix("\r") { line.removeLast() }
        let f = line.components(separatedBy: ",")
        if f.count < 8 || f[0] != "#MADX" { return nil }
        let serial = f[3].trimmingCharacters(in: .whitespaces).uppercased()
        let hex = Set("0123456789ABCDEF")
        if serial.count != 12 || !serial.allSatisfy({ hex.contains($0) }) { return nil }
        return Head(type: f[2].trimmingCharacters(in: .whitespaces), serial: serial,
                    name: String(f[4].trimmingCharacters(in: .whitespaces).prefix(80)),
                    firmware: String(f[5].trimmingCharacters(in: .whitespaces).prefix(80)))
    }

    /// The whole check, on a file exactly as it arrived.
    static func check(_ file: Data) -> Verdict {
        let bytes = asUnitWroteIt([UInt8](file))
        guard let top = head(bytes) else { return Verdict(whole: false, head: nil, rows: 0) }
        let bad = Verdict(whole: false, head: top, rows: 0)
        guard let at = endLine(bytes), let tail = String(bytes: bytes[at...], encoding: .utf8) else { return bad }
        // "#END,<row count>,<checksum>" and nothing after it but line ends or spaces.
        let parts = tail.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: ",")
        guard parts.count == 3, parts[0] == "#END", !parts[1].isEmpty, parts[1].count <= 9, parts[1].allSatisfy({ $0.isASCII && $0.isNumber }),
              let said = Int(parts[1]), parts[2].count == 8, let sum = UInt32(parts[2], radix: 16) else { return bad }
        if crc32(bytes, upTo: at) != sum { return bad }
        // Every line before "#END," ends CR LF. The rows are all of them but line 1 and line 2.
        var lines = 0
        var i = 1
        while i < at {
            if bytes[i] == 0x0A && bytes[i - 1] == 0x0D { lines += 1 }
            i += 1
        }
        let rows = lines - 2
        if rows < 0 || rows != said { return bad }
        return Verdict(whole: true, head: top, rows: rows)
    }
}
