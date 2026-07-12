//
//  TokenStore.swift
//  MADxSync
//
//  CREATED: 2026-06 — Keychain-backed storage for Supabase auth tokens.
//
//  WHY: access/refresh tokens previously lived in UserDefaults, which is
//  unencrypted on-device and included in local backups. The Keychain is the
//  professional home for credentials on iOS.
//
//  SAFETY-FIRST DESIGN (no tech gets signed out by this change):
//  - get() reads the Keychain first; if the item isn't there yet it falls
//    back to the legacy UserDefaults key and migrates it lazily.
//  - set() writes to the Keychain; if the Keychain write fails for any
//    reason it falls back to UserDefaults — worst case behaves exactly like
//    the old code.
//  - remove() scrubs BOTH locations, so sign-out clears every place a token
//    could exist.
//
//  Accessibility is AfterFirstUnlock: tokens are readable any time after the
//  first device unlock following a reboot, which matches how the app's
//  foreground refresh cycle actually runs.
//

import Foundation
import Security

enum TokenStore {

    /// Keychain service namespace for this app's tokens.
    private static let service = "com.justinmanning.madxsync.tokens"

    // MARK: - Write

    static func set(_ value: String, forKey key: String) {
        let data = Data(value.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]

        // Try update first (item may already exist).
        let attrs: [String: Any] = [kSecValueData as String: data]
        var status = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)

        if status == errSecItemNotFound {
            // Not there yet — add it.
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            status = SecItemAdd(addQuery as CFDictionary, nil)
        }

        if status == errSecSuccess {
            // Keychain holds the value — clean up any legacy UserDefaults copy
            // so the token exists in exactly one place.
            UserDefaults.standard.removeObject(forKey: key)
        } else {
            // Keychain write failed (rare). Fall back to the legacy location
            // rather than losing the token — worst case behaves like the old
            // UserDefaults-only code.
            print("[TokenStore] ⚠️ Keychain write failed (\(status)) for \(key) — using UserDefaults fallback")
            UserDefaults.standard.set(value, forKey: key)
        }
    }

    // MARK: - Read

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecSuccess,
           let data = item as? Data,
           let value = String(data: data, encoding: .utf8) {
            return value
        }

        // Lazy migration: token may still live in the legacy UserDefaults key
        // (first run after this change, or a prior Keychain-write fallback).
        if let legacy = UserDefaults.standard.string(forKey: key) {
            set(legacy, forKey: key)   // promote to Keychain (removes UD copy on success)
            return legacy
        }

        return nil
    }

    // MARK: - Remove

    static func remove(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        UserDefaults.standard.removeObject(forKey: key)
    }
}
