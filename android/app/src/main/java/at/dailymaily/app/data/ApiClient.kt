package at.dailymaily.app.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/** Fehler mit deutscher Meldung vom Server (Feld "error") oder bei fehlender Verbindung. */
class ApiException(message: String, val status: Int = 0) : Exception(message)

/** Schnittstelle zur DailyMaily-API (README → API). Für Tests gibt es eine Fake-Implementierung. */
interface DailyMailyApi {
    suspend fun me(): User?
    suspend fun register(username: String, city: String, password: String): User
    suspend fun login(username: String, password: String): User
    suspend fun logout()
    suspend fun today(): Today
    suspend fun answer(answer: String, guestName: String?, guestCity: String?): Today
    suspend fun city(name: String): CityResult
    suspend fun leaderboard(): Leaderboard
    suspend fun history(): List<HistoryItem>
}

/** Kleiner HTTP-Transport, damit der Client ohne Netz getestet werden kann. */
fun interface HttpTransport {
    /** Liefert Statuscode und Antworttext. Wirft IOException, wenn keine Verbindung möglich ist. */
    fun send(method: String, url: String, headers: Map<String, String>, body: String?): Pair<Int, String>
}

object UrlConnectionTransport : HttpTransport {
    override fun send(method: String, url: String, headers: Map<String, String>, body: String?): Pair<Int, String> {
        val conn = URL(url).openConnection() as HttpURLConnection
        try {
            conn.requestMethod = method
            conn.connectTimeout = 10_000
            conn.readTimeout = 15_000
            headers.forEach { (k, v) -> conn.setRequestProperty(k, v) }
            if (body != null) {
                conn.doOutput = true
                conn.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            }
            val code = conn.responseCode
            val stream = if (code >= 400) conn.errorStream else conn.inputStream
            val text = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
            return code to text
        } finally {
            conn.disconnect()
        }
    }
}

/**
 * API-Client wie `api()` in docs/app.js: Login-Token als `Authorization: Bearer …`,
 * Gast-Kennung als `X-Guest-Id`. Neue Token/Gast-Kennungen aus den Antworten werden im [SessionStore] gespeichert.
 */
class ApiClient(
    private val session: SessionStore,
    private val transport: HttpTransport = UrlConnectionTransport,
) : DailyMailyApi {

    private suspend fun baseUrl(): String {
        val url = session.serverUrl().trim().trimEnd('/')
        if (url.isEmpty()) throw ApiException("Keine Server-Adresse eingestellt (Profil → Server).")
        return url
    }

    private suspend fun request(path: String, body: String? = null): String = withContext(Dispatchers.IO) {
        val headers = buildMap {
            put("Accept", "application/json")
            session.token()?.let { put("Authorization", "Bearer $it") }
            session.guestId()?.let { put("X-Guest-Id", it) }
            if (body != null) put("Content-Type", "application/json")
        }
        val (status, text) = try {
            transport.send(if (body != null) "POST" else "GET", baseUrl() + "/api/" + path, headers, body)
        } catch (e: IOException) {
            throw ApiException("Keine Verbindung zum Server.")
        }
        if (status !in 200..299) {
            val msg = runCatching { json.decodeFromString<ErrorResponse>(text).error }.getOrNull()
            throw ApiException(msg ?: "Fehler", status)
        }
        text
    }

    override suspend fun me(): User? = json.decodeFromString<MeResponse>(request("me")).user

    override suspend fun register(username: String, city: String, password: String): User =
        auth("register", AuthRequest(username, password, city))

    override suspend fun login(username: String, password: String): User =
        auth("login", AuthRequest(username, password))

    private suspend fun auth(path: String, req: AuthRequest): User {
        val r = json.decodeFromString<AuthResponse>(request(path, json.encodeToString(AuthRequest.serializer(), req)))
        session.setToken(r.token)
        return r.user
    }

    override suspend fun logout() {
        try { request("logout", "{}") } finally { session.setToken(null) }
    }

    override suspend fun today(): Today = json.decodeFromString(request("today"))

    override suspend fun answer(answer: String, guestName: String?, guestCity: String?): Today {
        val body = json.encodeToString(AnswerRequest.serializer(), AnswerRequest(answer, guestName, guestCity))
        val r = json.decodeFromString<Today>(request("answer", body))
        r.guestId?.let { session.setGuestId(it) }
        return r
    }

    override suspend fun city(name: String): CityResult =
        json.decodeFromString(request("city?name=" + URLEncoder.encode(name, "UTF-8").replace("+", "%20")))

    override suspend fun leaderboard(): Leaderboard = json.decodeFromString(request("leaderboard"))

    override suspend fun history(): List<HistoryItem> = json.decodeFromString<HistoryResponse>(request("history")).items

    companion object {
        val json = Json { ignoreUnknownKeys = true; explicitNulls = false; encodeDefaults = false }
    }
}
