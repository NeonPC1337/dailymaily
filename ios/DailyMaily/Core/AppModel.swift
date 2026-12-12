import Foundation
import Observation

/// Gemeinsamer Zustand der App: API, eingeloggter Nutzer, aktiver Tab.
/// Android: entspricht einem `AppViewModel`/`SessionRepository` mit StateFlow.
@MainActor
@Observable
final class AppModel {
    enum Tab: Hashable { case today, leaderboard, profile }

    let api: APIClient
    let guestProfile: GuestProfileStore
    let serverConfig: ServerConfig

    var user: User?
    var selectedTab: Tab = .today
    /// Kurze Meldung unten (z.B. neues Abzeichen).
    var toast: String?
    /// Zählt hoch, wenn sich Login/Logout ändert → „Heute“ lädt neu.
    private(set) var sessionVersion = 0

    init(api: APIClient, guestProfile: GuestProfileStore, serverConfig: ServerConfig) {
        self.api = api
        self.guestProfile = guestProfile
        self.serverConfig = serverConfig
    }

    var isLoggedIn: Bool { user != nil }

    func refreshUser() async {
        guard api.credentials.token != nil else { user = nil; return }
        do { user = try await api.me() } catch let e as APIError where e.status == nil {
            // Netzwerkfehler: alten Stand behalten
        } catch { user = nil }
    }

    func login(username: String, password: String) async throws {
        user = try await api.login(username: username.trimmingCharacters(in: .whitespaces), password: password)
        sessionVersion += 1
    }

    func register(username: String, city: String, password: String) async throws {
        user = try await api.register(username: username.trimmingCharacters(in: .whitespaces),
                                      city: city.trimmingCharacters(in: .whitespacesAndNewlines),
                                      password: password)
        sessionVersion += 1
    }

    func logout() async {
        try? await api.logout()
        api.credentials.token = nil
        user = nil
        sessionVersion += 1
        showToast("Ausgeloggt.")
    }

    func updateUser(_ u: User?) { if let u { user = u } }

    func showToast(_ text: String) {
        toast = text
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if self?.toast == text { self?.toast = nil }
        }
    }
}
