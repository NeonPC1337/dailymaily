import Foundation

// Datenmodelle 1:1 zur API (worker/worker.js bzw. server.js).
// Android: dieselben Felder als Kotlin-data-classes (kotlinx.serialization).

struct Question: Codable, Equatable, Sendable {
    let text: String
    let emoji: String
    /// "choice" (Vorgaben + eigenes Feld) oder "text" (nur eigenes Feld)
    let type: String
    let options: [String]?

    var isTextOnly: Bool { type == "text" || (options ?? []).isEmpty }
}

struct SameAsMe: Codable, Equatable, Sendable {
    let others: Int
    let total: Int
    let pct: Int
    let rank: Int
}

struct SameCity: Codable, Equatable, Sendable {
    let city: String
    let others: Int
    let total: Int
    let cityTotal: Int
}

struct AnswerStat: Codable, Equatable, Sendable, Identifiable {
    let answer: String
    let count: Int
    let pct: Int
    var id: String { answer.lowercased() }
}

struct CityCount: Codable, Equatable, Sendable, Identifiable {
    let city: String
    let count: Int
    var id: String { city.lowercased() }
}

struct FeedItem: Codable, Equatable, Sendable {
    let name: String
    let city: String
    let answer: String
    let guest: Bool
    /// Zeitpunkt in Millisekunden seit 1970
    let time: Double
}

/// Antwort von `GET /api/today` (und Basis von `POST /api/answer`).
/// Spoilerschutz: `stats`, `feed`, `allCities`, `sameAsMe`, `sameCity` sind `nil`, solange man nicht geantwortet hat.
struct TodayPayload: Codable, Equatable, Sendable {
    let date: String
    let question: Question
    let myAnswer: String?
    let sameCity: SameCity?
    let sameAsMe: SameAsMe?
    let total: Int
    let stats: [AnswerStat]?
    let allCities: [String]?
    let topCities: [CityCount]
    let feed: [FeedItem]?
    /// Millisekunden bis Mitternacht Wiener Zeit
    let nextQuestionIn: Double

    var hasAnswered: Bool { myAnswer != nil }
}

struct NewBadge: Codable, Equatable, Sendable {
    let name: String
    let emoji: String
}

struct Reward: Codable, Equatable, Sendable {
    let points: Int
    let streak: Int
    let newBadges: [NewBadge]
}

/// Antwort von `POST /api/answer`: Today-Felder + `reward`/`user` (Account) bzw. `guestId` (Gast).
struct AnswerResponse: Decodable, Equatable, Sendable {
    let today: TodayPayload
    let reward: Reward?
    let user: User?
    let guestId: String?

    private enum CodingKeys: String, CodingKey { case reward, user, guestId }

    init(today: TodayPayload, reward: Reward?, user: User?, guestId: String?) {
        self.today = today; self.reward = reward; self.user = user; self.guestId = guestId
    }

    init(from decoder: Decoder) throws {
        today = try TodayPayload(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        reward = try c.decodeIfPresent(Reward.self, forKey: .reward)
        user = try c.decodeIfPresent(User.self, forKey: .user)
        guestId = try c.decodeIfPresent(String.self, forKey: .guestId)
    }
}

struct Badge: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let name: String
    let emoji: String
    let earned: Bool
}

struct User: Codable, Equatable, Sendable {
    let username: String
    let city: String
    let points: Int
    let level: Int
    let nextLevelAt: Int
    let streak: Int
    let bestStreak: Int
    let totalAnswers: Int
    let answeredToday: Bool
    let badges: [Badge]
    let createdAt: String?
}

struct MeResponse: Codable, Equatable, Sendable {
    let user: User?
}

struct AuthResponse: Codable, Equatable, Sendable {
    let user: User
    let token: String
}

struct TopAnswer: Codable, Equatable, Sendable {
    let answer: String
    let count: Int
}

/// Antwort von `GET /api/city?name=…`
struct CityResult: Codable, Equatable, Sendable {
    let city: String
    let isOwnCity: Bool
    let myAnswer: String
    let total: Int
    let same: Int
    let top: [TopAnswer]
}

struct LeaderboardEntry: Codable, Equatable, Sendable, Identifiable {
    let username: String
    let city: String
    let streak: Int
    let bestStreak: Int
    let points: Int
    let level: Int
    var id: String { username.lowercased() }
}

struct Leaderboard: Codable, Equatable, Sendable {
    let byStreak: [LeaderboardEntry]
    let byPoints: [LeaderboardEntry]
}

struct HistoryItem: Codable, Equatable, Sendable, Identifiable {
    let date: String
    let question: String
    let emoji: String
    let answer: String
    var id: String { date + answer }
}

struct HistoryResponse: Codable, Equatable, Sendable {
    let items: [HistoryItem]
}
