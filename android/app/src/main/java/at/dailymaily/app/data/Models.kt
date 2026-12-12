package at.dailymaily.app.data

import kotlinx.serialization.Serializable

// Datenmodelle 1:1 nach der API (worker/worker.js bzw. server.js). Felder, die nur nach der eigenen
// Antwort kommen (Spoilerschutz), sind nullable.

@Serializable
data class Question(
    val text: String,
    val emoji: String,
    val type: String,
    val options: List<String>? = null,
) {
    val isText: Boolean get() = type == "text"
}

@Serializable
data class SameAsMe(val others: Int, val total: Int, val pct: Int, val rank: Int)

@Serializable
data class SameCity(val city: String, val others: Int, val total: Int, val cityTotal: Int)

@Serializable
data class AnswerStat(val answer: String, val count: Int, val pct: Int)

@Serializable
data class CityCount(val city: String, val count: Int)

@Serializable
data class FeedItem(val name: String, val city: String, val answer: String, val guest: Boolean = false, val time: Long = 0)

@Serializable
data class NewBadge(val name: String, val emoji: String)

@Serializable
data class Reward(val points: Int, val streak: Int, val newBadges: List<NewBadge> = emptyList())

@Serializable
data class Badge(val id: String, val name: String, val emoji: String, val earned: Boolean)

@Serializable
data class User(
    val username: String,
    val city: String,
    val points: Int,
    val level: Int,
    val nextLevelAt: Int,
    val streak: Int,
    val bestStreak: Int,
    val totalAnswers: Int,
    val answeredToday: Boolean = false,
    val badges: List<Badge> = emptyList(),
    val createdAt: String? = null,
)

/** Antwort von GET /api/today und POST /api/answer (dort zusätzlich reward, user, guestId). */
@Serializable
data class Today(
    val date: String,
    val question: Question,
    val myAnswer: String? = null,
    val sameCity: SameCity? = null,
    val sameAsMe: SameAsMe? = null,
    val total: Int = 0,
    val stats: List<AnswerStat>? = null,
    val allCities: List<String>? = null,
    val topCities: List<CityCount> = emptyList(),
    val feed: List<FeedItem>? = null,
    val nextQuestionIn: Long = 0,
    val reward: Reward? = null,
    val user: User? = null,
    val guestId: String? = null,
) {
    val answered: Boolean get() = myAnswer != null
}

@Serializable
data class CityResult(
    val city: String,
    val isOwnCity: Boolean,
    val myAnswer: String,
    val total: Int,
    val same: Int,
    val top: List<AnswerCount> = emptyList(),
)

@Serializable
data class AnswerCount(val answer: String, val count: Int)

@Serializable
data class LeaderboardEntry(
    val username: String,
    val city: String,
    val streak: Int,
    val bestStreak: Int,
    val points: Int,
    val level: Int,
)

@Serializable
data class Leaderboard(
    val byStreak: List<LeaderboardEntry> = emptyList(),
    val byPoints: List<LeaderboardEntry> = emptyList(),
)

@Serializable
data class HistoryItem(val date: String, val question: String, val emoji: String, val answer: String)

@Serializable
internal data class MeResponse(val user: User? = null)

@Serializable
internal data class AuthResponse(val user: User, val token: String)

@Serializable
internal data class HistoryResponse(val items: List<HistoryItem> = emptyList())

@Serializable
internal data class ErrorResponse(val error: String? = null)

@Serializable
internal data class AuthRequest(val username: String, val password: String, val city: String? = null)

@Serializable
internal data class AnswerRequest(val answer: String, val guestName: String? = null, val guestCity: String? = null)
