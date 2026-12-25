//
//  FieldDoor.swift
//  MADxSync
//
//  THE APP'S WAY IN TO THE HUB.
//
//  It signs in with the district's field login (an office login works too), keeps
//  that sign-in on this iPad, and asks the Hub's doors: the same doors the field
//  page asks (field_status, field_units, field_sources, and since App 12 field_tap and
//  field_tap_back). It asks; it never decides.
//
//  It signs in the way the Hub's website does. It does NOT use the old app's
//  sign-in (Services/Authservice.swift), which looked the user up in a table of
//  office users.
//
//  Signing out here signs out THIS iPad only. Every tech in a district shares one
//  field login, and nothing here ever signs the others out.
//
//  Added Dec 23 2026 with App 3.
//

import Foundation
import Security

/// A sign-in kept on this iPad.
struct FieldSession: Codable, Equatable {
    var access: String
    var refresh: String
    var expires: Double      // seconds since 1970
    var userId: String
}

/// What came back from asking one of the Hub's doors.
enum DoorAnswer {
    case ok(Data)            // the Hub answered: its answer, as it sent it
    case signInAgain         // the sign-in ran out and could not be renewed
    case notSetUp            // this login is in no district's list
    case noSignal            // nothing came back
    case hubRefused          // the Hub answered, with a refusal
    case hubSaidNo(String)   // the Hub answered and refused by a rule of its own (its words): asking again will not change it
}

final class FieldDoor {

    private(set) var session: FieldSession?
    private let address: String
    private let key: String
    private let shelf: String
    private let web: URLSession

    init(address: String = HubChoice.address, key: String = HubChoice.key, shelf: String = HubChoice.shelf) {
        self.address = address
        self.key = key
        self.shelf = shelf
        let setup = URLSessionConfiguration.ephemeral
        setup.timeoutIntervalForRequest = 20
        setup.timeoutIntervalForResource = 60
        setup.waitsForConnectivity = false
        web = URLSession(configuration: setup)
        session = FieldDoor.readKept(shelf: shelf)
    }

    // MARK: - Signing in and out

    /// The words for a sign-in that did not work, as the field page says them.
    static func signInWords(status: Int, errorCode: String, message: String) -> String {
        if errorCode == "invalid_credentials" { return "Wrong email or password." }
        if errorCode == "email_not_confirmed" { return "This login was never confirmed. Tell the office." }
        if status == 0 { return "Could not sign in. Check the signal and try again." }
        return "Could not sign in: " + (message.isEmpty ? "the sign-in service refused." : message)
    }

    /// Read a sign-in (or a renewed one) out of what the sign-in service sent. Nothing if it is not one.
    static func sessionFrom(_ data: Data, now: Double) -> FieldSession? {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let access = top["access_token"] as? String, !access.isEmpty,
              let refresh = top["refresh_token"] as? String, !refresh.isEmpty else { return nil }
        let lasts = (top["expires_in"] as? NSNumber)?.doubleValue ?? 3600
        let user = (top["user"] as? [String: Any])?["id"] as? String ?? ""
        return FieldSession(access: access, refresh: refresh, expires: now + lasts, userId: user)
    }

    /// Sign in. Returns nothing when it worked, or the words to show when it did not.
    func signIn(email: String, password: String) async -> String? {
        let sent = await post(path: "/auth/v1/token?grant_type=password", body: ["email": email, "password": password], bearer: nil)
        guard let got = sent else { return FieldDoor.signInWords(status: 0, errorCode: "", message: "") }
        if got.status == 200, let made = FieldDoor.sessionFrom(got.data, now: Date().timeIntervalSince1970) {
            session = made
            FieldDoor.keep(made, shelf: shelf)
            return nil
        }
        let top = (try? JSONSerialization.jsonObject(with: got.data)) as? [String: Any] ?? [:]
        let code = (top["error_code"] as? String) ?? (top["error"] as? String) ?? ""
        let message = (top["msg"] as? String) ?? (top["error_description"] as? String) ?? (top["message"] as? String) ?? ""
        return FieldDoor.signInWords(status: got.status, errorCode: code, message: message)
    }

    /// Sign out of this iPad only.
    func signOut() {
        session = nil
        FieldDoor.forget(shelf: shelf)
    }

    // MARK: - Asking a door

    /// Ask one of the Hub's doors. `with` is what the door is handed (nothing, for most).
    func ask(_ door: String, with: [String: Any] = [:]) async -> DoorAnswer {
        guard session != nil else { return .signInAgain }
        // Renew a sign-in that has run out, or is about to.
        if let s = session, s.expires - Date().timeIntervalSince1970 < 60 {
            switch await renew() {
            case .renewed: break
            case .dead: return .signInAgain
            case .noAnswer: return .noSignal
            }
        }
        var first = await post(path: "/rest/v1/rpc/" + door, body: with, bearer: session?.access)
        if let got = first, got.status == 401 {
            // The Hub says the sign-in is no good. Renew it once and ask again.
            switch await renew() {
            case .renewed: first = await post(path: "/rest/v1/rpc/" + door, body: with, bearer: session?.access)
            case .dead: return .signInAgain
            case .noAnswer: return .noSignal
            }
        }
        guard let got = first else { return .noSignal }
        return FieldDoor.read(status: got.status, data: got.data)
    }

    /// What an answer from a door means.
    static func read(status: Int, data: Data) -> DoorAnswer {
        if status >= 200 && status < 300 { return .ok(data) }
        if status == 401 { return .signInAgain }
        let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let message = (top["message"] as? String) ?? ""
        // A login that is in no district's list: the database says so in these words.
        if message.contains("Sign in first.") { return .notSetUp }
        // A refusal by one of the Hub's own rules carries one of these codes (as the field page reads them: _refusal).
        // Anything else (a fault, a door that is not there) may be different the next time it is asked.
        let code = (top["code"] as? String) ?? ""
        if code.hasPrefix("P0001") || code.hasPrefix("22") || code.hasPrefix("23") { return .hubSaidNo(message) }
        return .hubRefused
    }

    private enum Renewed { case renewed, dead, noAnswer }

    private func renew() async -> Renewed {
        guard let s = session else { return .dead }
        guard let got = await post(path: "/auth/v1/token?grant_type=refresh_token", body: ["refresh_token": s.refresh], bearer: nil) else { return .noAnswer }
        if got.status == 200, var made = FieldDoor.sessionFrom(got.data, now: Date().timeIntervalSince1970) {
            if made.userId.isEmpty { made.userId = s.userId }
            session = made
            FieldDoor.keep(made, shelf: shelf)
            return .renewed
        }
        // The sign-in service answered and said no: this sign-in is finished.
        if got.status >= 400 && got.status < 500 {
            signOut()
            return .dead
        }
        return .noAnswer
    }

    private func post(path: String, body: [String: Any], bearer: String?) async -> (status: Int, data: Data)? {
        guard let url = URL(string: address + path), let sending = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = sending
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("Bearer " + (bearer ?? key), forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await web.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            return (http.statusCode, data)
        } catch {
            return nil
        }
    }

    // MARK: - The sign-in, kept in the iPad's keychain (one for each Hub)

    private static func query(shelf: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.madx.MADxSync.field." + shelf,
         kSecAttrAccount as String: "session"]
    }

    private static func keep(_ session: FieldSession, shelf: String) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        SecItemDelete(query(shelf: shelf) as CFDictionary)
        var adding = query(shelf: shelf)
        adding[kSecValueData as String] = data
        adding[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(adding as CFDictionary, nil)
    }

    private static func readKept(shelf: String) -> FieldSession? {
        var asking = query(shelf: shelf)
        asking[kSecReturnData as String] = true
        asking[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(asking as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(FieldSession.self, from: data)
    }

    private static func forget(shelf: String) {
        SecItemDelete(query(shelf: shelf) as CFDictionary)
    }
}
