package at.dailymaily.app

import at.dailymaily.app.data.ApiClient
import at.dailymaily.app.data.ApiException
import at.dailymaily.app.data.CityResult
import at.dailymaily.app.data.DailyMailyApi
import at.dailymaily.app.data.HistoryItem
import at.dailymaily.app.data.Leaderboard
import at.dailymaily.app.data.Today
import at.dailymaily.app.data.User

/** Fake-Server für ViewModel- und UI-Tests: spielt die Antworten aus [Samples] ab. */
class FakeApi(
    var user: User? = null,
    var today: Today = ApiClient.json.decodeFromString(Samples.TODAY_BEFORE),
    var afterAnswer: Today = ApiClient.json.decodeFromString(Samples.ANSWER_GUEST),
) : DailyMailyApi {
    val answers = mutableListOf<Triple<String, String?, String?>>()
    var todayCalls = 0

    override suspend fun me() = user
    override suspend fun register(username: String, city: String, password: String): User = throw ApiException("nicht im Test")
    override suspend fun login(username: String, password: String): User = throw ApiException("Username oder Passwort falsch.", 401)
    override suspend fun logout() { user = null }
    override suspend fun today(): Today { todayCalls++; return today }
    override suspend fun answer(answer: String, guestName: String?, guestCity: String?): Today {
        answers += Triple(answer, guestName, guestCity)
        today = afterAnswer
        return afterAnswer
    }
    override suspend fun city(name: String): CityResult = ApiClient.json.decodeFromString(Samples.CITY)
    override suspend fun leaderboard(): Leaderboard = ApiClient.json.decodeFromString(Samples.LEADERBOARD)
    override suspend fun history(): List<HistoryItem> = emptyList()
}
