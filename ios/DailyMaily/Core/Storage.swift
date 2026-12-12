import Foundation
#if canImport(Security)
import Security
#endif

// Speicherorte:
// - Token + Gast-Kennung → Keychain (Briefing: Zugangsdaten in der Keychain). Android: EncryptedSharedPreferences/DataStore + Keystore.
// - Gast-Name + Stadt, Server-Adresse → UserDefaults (keine Geheimnisse).

#if canImport(Security)
final class KeychainCredentialStore: CredentialStore {
    private let service: String

    init(service: String = "at.dailymaily.app") { self.service = service }

    var token: String? {
        get { read("token") }
        set { write("token", newValue) }
    }

    var guestId: String? {
        get { read("guestId") }
        set { write("guestId", newValue) }
    }

    private func baseQuery(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    private func read(_ account: String) -> String? {
        var q = baseQuery(account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func write(_ account: String, _ value: String?) {
        let q = baseQuery(account)
        SecItemDelete(q as CFDictionary)
        guard let value, let data = value.data(using: .utf8) else { return }
        var add = q
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}
#endif

/// Gast-Name und Stadt, damit man sie nicht jeden Tag neu eintippen muss.
final class GuestProfileStore {
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var name: String {
        get { defaults.string(forKey: "guestName") ?? "" }
        set { defaults.set(newValue, forKey: "guestName") }
    }

    var city: String {
        get { defaults.string(forKey: "guestCity") ?? "" }
        set { defaults.set(newValue, forKey: "guestCity") }
    }
}

/// Server-Adresse. Reihenfolge: Einstellung in der App (UserDefaults „serverURL“, auch als
/// Startargument `-serverURL https://…` setzbar) → Info.plist „DMServerURL“ → nicht eingerichtet.
final class ServerConfig {
    static let defaultsKey = "serverURL"
    private let defaults: UserDefaults
    private let bundleValue: String?

    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        self.defaults = defaults
        self.bundleValue = bundle.object(forInfoDictionaryKey: "DMServerURL") as? String
    }

    /// In der App eingetragene Adresse (leer = Standard aus der Info.plist).
    var customAddress: String {
        get { defaults.string(forKey: Self.defaultsKey) ?? "" }
        set {
            let v = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if v.isEmpty { defaults.removeObject(forKey: Self.defaultsKey) } else { defaults.set(v, forKey: Self.defaultsKey) }
        }
    }

    var baseURL: URL? {
        for raw in [customAddress, bundleValue ?? ""] {
            if let url = Self.parse(raw) { return url }
        }
        return nil
    }

    /// Nimmt nur http(s)-Adressen mit Host an und entfernt den / am Ende.
    static func parse(_ raw: String) -> URL? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        guard !s.isEmpty, let url = URL(string: s),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }
}
