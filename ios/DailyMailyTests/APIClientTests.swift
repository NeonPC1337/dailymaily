import XCTest
@testable import DailyMaily

/// Gibt vorbereitete Antworten zurück und merkt sich die Anfragen.
final class StubTransport: HTTPTransport, @unchecked Sendable {
    var responses: [(Int, String)] = []
    private(set) var requests: [URLRequest] = []
    var error: Error?

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        if let error { throw error }
        let (status, body) = responses.isEmpty ? (200, "{}") : responses.removeFirst()
        let resp = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), resp)
    }
}

enum SampleJSON {
    /// `GET /api/today` vor der eigenen Antwort (Spoilerschutz: alles null).
    static let todayUnanswered = """
    {"date":"2026-12-12","question":{"text":"Welche Farbe hat deine Hose heute?","emoji":"👖","type":"choice","options":["Schwarz","Grau","Blau"]},
     "myAnswer":null,"sameCity":null,"sameAsMe":null,"total":4,"stats":null,"allCities":null,
     "topCities":[{"city":"Wien","count":2},{"city":"Graz","count":1}],"feed":null,"nextQuestionIn":45296000}
    """

    /// `POST /api/answer` als Gast.
    static let answerGuest = """
    {"date":"2026-12-12","question":{"text":"Welche Farbe hat deine Hose heute?","emoji":"👖","type":"choice","options":["Schwarz","Grau","Blau"]},
     "myAnswer":"Grau","sameCity":{"city":"Wien","others":1,"total":2,"cityTotal":3},
     "sameAsMe":{"others":2,"total":3,"pct":60,"rank":1},"total":5,
     "stats":[{"answer":"Grau","count":3,"pct":60},{"answer":"Schwarz","count":1,"pct":20},{"answer":"Blau","count":1,"pct":20}],
     "allCities":["Graz","Linz","Wien"],"topCities":[{"city":"Wien","count":3}],
     "feed":[{"name":"Testgast","city":"Wien","answer":"Grau","guest":true,"time":1765530000000}],
     "nextQuestionIn":1000,"guestId":"0123456789abcdef0123456789abcdef"}
    """

    static let user = """
    {"username":"demo","city":"Wien","points":64,"level":2,"nextLevelAt":200,"streak":3,"bestStreak":5,"totalAnswers":6,
     "answeredToday":false,"badges":[{"id":"first","name":"Erste Antwort","emoji":"🌱","earned":true}],"createdAt":"2026-12-01T10:00:00.000Z"}
    """

    static let token = String(repeating: "ab", count: 32)
    static var auth: String { #"{"user":\#(user),"token":"\#(token)"}"# }
}

final class APIClientTests: XCTestCase {
    var transport: StubTransport!
    var creds: InMemoryCredentialStore!
    var api: APIClient!

    override func setUp() {
        transport = StubTransport()
        creds = InMemoryCredentialStore()
        api = APIClient(baseURL: { URL(string: "https://example.workers.dev")! }, transport: transport, credentials: creds)
    }

    func testTodayDecodesUnansweredWithoutSpoilers() async throws {
        transport.responses = [(200, SampleJSON.todayUnanswered)]
        let t = try await api.today()
        XCTAssertEqual(t.question.emoji, "👖")
        XCTAssertEqual(t.question.options?.count, 3)
        XCTAssertFalse(t.hasAnswered)
        XCTAssertNil(t.stats)
        XCTAssertNil(t.feed)
        XCTAssertNil(t.sameAsMe)
        XCTAssertEqual(t.topCities.first?.city, "Wien")
        XCTAssertEqual(t.nextQuestionIn, 45_296_000)
        XCTAssertEqual(transport.requests.first?.url?.absoluteString, "https://example.workers.dev/api/today")
        XCTAssertEqual(transport.requests.first?.httpMethod, "GET")
    }

    func testGuestAnswerSendsBodyAndStoresGuestId() async throws {
        transport.responses = [(200, SampleJSON.answerGuest)]
        let r = try await api.answer("grau", guestName: "Testgast", guestCity: "Wien")
        XCTAssertEqual(r.today.myAnswer, "Grau")
        XCTAssertEqual(r.today.sameAsMe?.others, 2)
        XCTAssertEqual(r.today.sameCity?.cityTotal, 3)
        XCTAssertEqual(r.today.stats?.count, 3)
        XCTAssertNil(r.reward)
        XCTAssertEqual(creds.guestId, "0123456789abcdef0123456789abcdef")

        let req = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(req.httpMethod, "POST")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try JSONSerialization.jsonObject(with: try XCTUnwrap(req.httpBody)) as? [String: String]
        XCTAssertEqual(body, ["answer": "grau", "guestName": "Testgast", "guestCity": "Wien"])
    }

    func testGuestIdIsSentAsHeader() async throws {
        creds.guestId = "0123456789abcdef0123456789abcdef"
        transport.responses = [(200, SampleJSON.todayUnanswered)]
        _ = try await api.today()
        XCTAssertEqual(transport.requests.first?.value(forHTTPHeaderField: "X-Guest-Id"), "0123456789abcdef0123456789abcdef")
        XCTAssertNil(transport.requests.first?.value(forHTTPHeaderField: "Authorization"))
    }

    func testLoginStoresTokenAndSendsBearerAfterwards() async throws {
        transport.responses = [(200, SampleJSON.auth), (200, SampleJSON.todayUnanswered)]
        let user = try await api.login(username: "demo", password: "geheim1")
        XCTAssertEqual(user.username, "demo")
        XCTAssertEqual(user.streak, 3)
        XCTAssertEqual(creds.token, SampleJSON.token)
        _ = try await api.today()
        XCTAssertEqual(transport.requests.last?.value(forHTTPHeaderField: "Authorization"), "Bearer \(SampleJSON.token)")
    }

    func testLogoutClearsToken() async throws {
        creds.token = SampleJSON.token
        transport.responses = [(200, #"{"ok":true,"token":null}"#)]
        try await api.logout()
        XCTAssertNil(creds.token)
    }

    func testServerErrorMessageIsPassedThrough() async {
        transport.responses = [(409, #"{"error":"Du hast heute schon geantwortet."}"#)]
        do {
            _ = try await api.answer("Grau")
            XCTFail("Fehler erwartet")
        } catch let e as APIError {
            XCTAssertEqual(e, .server(status: 409, message: "Du hast heute schon geantwortet."))
            XCTAssertEqual(e.localizedDescription, "Du hast heute schon geantwortet.")
        } catch { XCTFail("Falscher Fehler: \(error)") }
    }

    func testNetworkFailureBecomesFriendlyError() async {
        transport.error = URLError(.notConnectedToInternet)
        do { _ = try await api.today(); XCTFail() } catch { XCTAssertEqual(error as? APIError, .network) }
    }

    func testMissingServerAddress() async {
        let unconfigured = APIClient(baseURL: { nil }, transport: transport, credentials: creds)
        do { _ = try await unconfigured.today(); XCTFail() } catch { XCTAssertEqual(error as? APIError, .notConfigured) }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testCityQueryIsEncoded() async throws {
        transport.responses = [(200, #"{"city":"St. Pölten","isOwnCity":false,"myAnswer":"Grau","total":0,"same":0,"top":[]}"#)]
        let r = try await api.city("St. Pölten")
        XCTAssertEqual(r.total, 0)
        let url = try XCTUnwrap(transport.requests.first?.url)
        XCTAssertEqual(url.path, "/api/city")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "St. Pölten")
    }

    func testLeaderboardAndHistoryDecode() async throws {
        transport.responses = [
            (200, #"{"byStreak":[{"username":"Peter87","city":"Wien","streak":12,"bestStreak":12,"points":420,"level":3}],"byPoints":[]}"#),
            (200, #"{"items":[{"date":"2026-12-11","question":"Was war dein erstes Getränk heute?","emoji":"☕","answer":"Kaffee"}]}"#),
        ]
        let board = try await api.leaderboard()
        XCTAssertEqual(board.byStreak.first?.streak, 12)
        let history = try await api.history()
        XCTAssertEqual(history.first?.answer, "Kaffee")
    }

    func testServerConfigParsing() {
        XCTAssertEqual(ServerConfig.parse(" https://dailymaily.x.workers.dev/ ")?.absoluteString, "https://dailymaily.x.workers.dev")
        XCTAssertEqual(ServerConfig.parse("http://localhost:3000")?.absoluteString, "http://localhost:3000")
        XCTAssertNil(ServerConfig.parse(""))
        XCTAssertNil(ServerConfig.parse("ftp://foo"))
        XCTAssertNil(ServerConfig.parse("dailymaily"))
    }
}
