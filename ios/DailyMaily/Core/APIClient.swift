import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// API-Client für den DailyMaily-Server (Cloudflare Worker oder `node server.js`).
// Anmeldung wie im Web: `Authorization: Bearer <token>` und `X-Guest-Id: <id>` als Header, keine Cookies.
// Android: gleiche Struktur mit Ktor/OkHttp – Pfade, Header und Fehlertexte identisch.

/// Abstraktion über das Netzwerk, damit Tests und der UI-Test-Modus ohne echten Server laufen.
protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

struct URLSessionTransport: HTTPTransport {
    var session: URLSession = .shared

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.network }
        return (data, http)
    }
}

enum APIError: Error, Equatable, LocalizedError {
    case notConfigured
    case network
    case server(status: Int, message: String)
    case decoding

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Server-Adresse fehlt. Bitte im Profil unter „Einstellungen“ eintragen."
        case .network: return "Keine Verbindung zum Server."
        case .server(_, let message): return message
        case .decoding: return "Unerwartete Antwort vom Server."
        }
    }

    var status: Int? {
        if case .server(let status, _) = self { return status }
        return nil
    }
}

/// Wo Token und Gast-Kennung liegen (App: Keychain, Tests: Speicher).
protocol CredentialStore: AnyObject {
    var token: String? { get set }
    var guestId: String? { get set }
}

final class InMemoryCredentialStore: CredentialStore {
    var token: String?
    var guestId: String?
    init(token: String? = nil, guestId: String? = nil) { self.token = token; self.guestId = guestId }
}

final class APIClient {
    private let baseURL: () -> URL?
    private let transport: HTTPTransport
    let credentials: CredentialStore
    private let decoder = JSONDecoder()

    init(baseURL: @escaping () -> URL?, transport: HTTPTransport, credentials: CredentialStore) {
        self.baseURL = baseURL
        self.transport = transport
        self.credentials = credentials
    }

    // MARK: Endpunkte

    func me() async throws -> User? {
        let r: MeResponse = try await call("GET", "me")
        return r.user
    }

    func register(username: String, city: String, password: String) async throws -> User {
        let r: AuthResponse = try await call("POST", "register", body: ["username": username, "city": city, "password": password])
        return r.user
    }

    func login(username: String, password: String) async throws -> User {
        let r: AuthResponse = try await call("POST", "login", body: ["username": username, "password": password])
        return r.user
    }

    func logout() async throws {
        struct OK: Decodable {}
        let _: OK = try await call("POST", "logout", body: [:])
        credentials.token = nil
    }

    func today() async throws -> TodayPayload {
        try await call("GET", "today")
    }

    /// Antwort abschicken. Gäste schicken zusätzlich Name und Stadt mit.
    func answer(_ answer: String, guestName: String? = nil, guestCity: String? = nil) async throws -> AnswerResponse {
        var body = ["answer": answer]
        if let guestName { body["guestName"] = guestName }
        if let guestCity { body["guestCity"] = guestCity }
        return try await call("POST", "answer", body: body)
    }

    func city(_ name: String) async throws -> CityResult {
        try await call("GET", "city", query: [URLQueryItem(name: "name", value: name)])
    }

    func leaderboard() async throws -> Leaderboard {
        try await call("GET", "leaderboard")
    }

    func history() async throws -> [HistoryItem] {
        let r: HistoryResponse = try await call("GET", "history")
        return r.items
    }

    // MARK: Gemeinsamer Ablauf

    func makeRequest(_ method: String, _ path: String, query: [URLQueryItem] = [], body: [String: String]? = nil) throws -> URLRequest {
        guard let base = baseURL() else { throw APIError.notConfigured }
        let url = base.appendingPathComponent("api").appendingPathComponent(path)
        guard var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw APIError.notConfigured }
        if !query.isEmpty { comps.queryItems = query }
        guard let finalURL = comps.url else { throw APIError.notConfigured }

        var req = URLRequest(url: finalURL)
        req.httpMethod = method
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = credentials.token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let gid = credentials.guestId { req.setValue(gid, forHTTPHeaderField: "X-Guest-Id") }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        }
        return req
    }

    private func call<T: Decodable>(_ method: String, _ path: String, query: [URLQueryItem] = [], body: [String: String]? = nil) async throws -> T {
        let req = try makeRequest(method, path, query: query, body: body)
        let data: Data
        let http: HTTPURLResponse
        do {
            (data, http) = try await transport.send(req)
        } catch let e as APIError {
            throw e
        } catch {
            throw APIError.network
        }

        // Wie im Web: `token` (auch null) und `guestId` aus jeder Antwort übernehmen.
        if let env = try? decoder.decode(CredentialEnvelope.self, from: data) {
            if env.hasToken { credentials.token = env.token }
            if let gid = env.guestId { credentials.guestId = gid }
        }

        guard (200..<300).contains(http.statusCode) else {
            let message = (try? decoder.decode(ErrorBody.self, from: data))?.error ?? "Fehler (\(http.statusCode))"
            throw APIError.server(status: http.statusCode, message: message)
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }
}

private struct ErrorBody: Decodable { let error: String }

/// Liest `token` (auch explizit `null` = ausgeloggt) und `guestId`.
struct CredentialEnvelope: Decodable {
    let hasToken: Bool
    let token: String?
    let guestId: String?

    private enum CodingKeys: String, CodingKey { case token, guestId }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hasToken = c.contains(.token)
        token = try c.decodeIfPresent(String.self, forKey: .token)
        guestId = try c.decodeIfPresent(String.self, forKey: .guestId)
    }
}
