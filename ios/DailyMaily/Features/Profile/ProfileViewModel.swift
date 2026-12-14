import Foundation
import Observation

/// Tab „Profil“: Login/Registrierung (ohne E-Mail), Werte, Abzeichen, Verlauf, Einstellungen.
@MainActor
@Observable
final class ProfileViewModel {
    enum AuthMode: String, CaseIterable, Identifiable {
        case login = "Einloggen", register = "Account erstellen"
        var id: String { rawValue }
    }

    private let app: AppModel

    var authMode: AuthMode = .login
    var username = ""
    var password = ""
    var city = ""
    private(set) var authError: String?
    private(set) var isWorking = false
    private(set) var history: [HistoryItem] = []
    var serverAddress: String

    init(app: AppModel) {
        self.app = app
        serverAddress = app.serverConfig.customAddress
        city = app.guestProfile.city
        username = app.guestProfile.name
    }

    var user: User? { app.user }

    var canSubmitAuth: Bool {
        guard !isWorking, IdentityRules.isValidName(username), IdentityRules.isValidPassword(password) else { return false }
        return authMode == .login || IdentityRules.isValidCity(city)
    }

    var levelProgress: Double {
        guard let u = user else { return 0 }
        return StreakText.levelProgress(points: u.points, level: u.level, nextLevelAt: u.nextLevelAt)
    }

    var levelHint: String {
        guard let u = user else { return "" }
        return "Noch \(max(0, u.nextLevelAt - u.points)) Punkte bis Level \(u.level + 1). Längere Streaks = mehr Punkte pro Tag!"
    }

    func submitAuth() async {
        guard canSubmitAuth else { return }
        isWorking = true
        authError = nil
        defer { isWorking = false }
        do {
            if authMode == .login {
                try await app.login(username: username, password: password)
            } else {
                try await app.register(username: username, city: city, password: password)
            }
            password = ""
            await loadHistory()
        } catch {
            authError = error.localizedDescription
        }
    }

    func refresh() async {
        await app.refreshUser()
        await loadHistory()
    }

    func loadHistory() async {
        guard app.isLoggedIn else { history = []; return }
        history = (try? await app.api.history()) ?? history
    }

    func logout() async {
        await app.logout()
        history = []
    }

    func saveServerAddress() {
        app.serverConfig.customAddress = serverAddress
        serverAddress = app.serverConfig.customAddress
        app.showToast(app.serverConfig.baseURL == nil ? (serverAddress.isEmpty ? "Demo-Modus aktiv." : "Server-Adresse ungültig.") : "Server-Adresse gespeichert.")
    }

    var activeServer: String { app.serverConfig.baseURL?.absoluteString ?? "Demo-Modus (ohne Server)" }
}
