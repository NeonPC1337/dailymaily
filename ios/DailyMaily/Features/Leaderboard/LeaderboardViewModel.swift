import Foundation
import Observation

/// Tab „Rangliste“: Top 20 nach Streak oder Punkten (`GET /api/leaderboard`).
@MainActor
@Observable
final class LeaderboardViewModel {
    enum Mode: String, CaseIterable, Identifiable {
        case streak = "Streak", points = "Punkte"
        var id: String { rawValue }
    }

    private let app: AppModel
    var mode: Mode = .streak
    private(set) var board: Leaderboard?
    private(set) var error: String?
    private(set) var isLoading = false

    init(app: AppModel) { self.app = app }

    var rows: [LeaderboardEntry] {
        guard let board else { return [] }
        return mode == .streak ? board.byStreak : board.byPoints
    }

    func isMe(_ entry: LeaderboardEntry) -> Bool {
        app.user?.username.lowercased() == entry.username.lowercased()
    }

    func value(for entry: LeaderboardEntry) -> String {
        mode == .streak ? "🔥 \(entry.streak)" : "⭐ \(entry.points)"
    }

    static func position(_ index: Int) -> String {
        ["🥇", "🥈", "🥉"].indices.contains(index) ? ["🥇", "🥈", "🥉"][index] : "\(index + 1)"
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do { board = try await app.api.leaderboard(); error = nil } catch { self.error = error.localizedDescription }
    }
}
