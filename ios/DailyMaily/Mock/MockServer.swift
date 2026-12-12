import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Eingebauter Test-Server für UI-Tests (`-UITestMock`) und Vorschauen.
/// Bildet die Logik von worker/worker.js vereinfacht nach – inklusive Spoilerschutz.
actor MockServer: HTTPTransport {
    private struct Answer { let name: String; let city: String; let answer: String; let userKey: String?; let guestId: String?; let ts: Double }
    private struct MockUser { var username: String; var city: String; var password: String; var points: Int; var streak: Int; var best: Int; var total: Int; var answeredToday: Bool }

    private let question = Question(text: "Welche Farbe hat deine Hose heute?", emoji: "👖", type: "choice",
                                    options: ["Schwarz", "Weiß", "Grau", "Blau", "Rot", "Grün", "Gelb", "Braun", "Beige", "Bunt/gemustert", "Keine Hose 👀"])
    private var answers: [Answer]
    private var users: [String: MockUser] = [
        "demo": MockUser(username: "demo", city: "Wien", password: "geheim1", points: 64, streak: 3, best: 5, total: 6, answeredToday: false),
        "peter87": MockUser(username: "Peter87", city: "Wien", password: "x", points: 420, streak: 12, best: 12, total: 30, answeredToday: true),
    ]
    private var sessions: [String: String] = [:]
    private let now = Date()

    init(answered: Bool = false) {
        let t = Date().timeIntervalSince1970 * 1000
        answers = [
            Answer(name: "Peter87", city: "Wien", answer: "Grau", userKey: "peter87", guestId: nil, ts: t - 50_000),
            Answer(name: "Anna_W", city: "Wien", answer: "Schwarz", userKey: nil, guestId: String(repeating: "1", count: 32), ts: t - 40_000),
            Answer(name: "Lisi", city: "Graz", answer: "Grau", userKey: nil, guestId: String(repeating: "2", count: 32), ts: t - 30_000),
            Answer(name: "MaxM", city: "Linz", answer: "Blau", userKey: nil, guestId: String(repeating: "3", count: 32), ts: t - 20_000),
        ]
        if answered {
            answers.append(Answer(name: "Testgast", city: "Wien", answer: "Grau", userKey: nil, guestId: String(repeating: "f", count: 32), ts: t - 10_000))
        }
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        let route = "\(request.httpMethod ?? "GET") \(url.path)"
        let body = (request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] }) ?? [:]
        let token = request.value(forHTTPHeaderField: "Authorization")?.replacingOccurrences(of: "Bearer ", with: "")
        let userKey = token.flatMap { sessions[$0] }
        let guestId = request.value(forHTTPHeaderField: "X-Guest-Id")

        let (status, json): (Int, Any) = handle(route: route, url: url, body: body, userKey: userKey, guestId: guestId)
        let data = try JSONSerialization.data(withJSONObject: json)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        return (data, response)
    }

    private func handle(route: String, url: URL, body: [String: String], userKey: String?, guestId: String?) -> (Int, Any) {
        switch route {
        case "GET /api/me":
            if let k = userKey, let u = publicUser(k) { return (200, ["user": u] as [String: Any]) }
            return (200, ["user": NSNull()] as [String: Any])
        case "POST /api/login", "POST /api/register":
            let name = body["username"] ?? "", key = name.lowercased()
            if route.hasSuffix("register") {
                guard IdentityRules.isValidName(name) else { return (400, ["error": "Username: \(IdentityRules.nameHint)"]) }
                guard users[key] == nil else { return (409, ["error": "Dieser Username ist schon vergeben."]) }
                users[key] = MockUser(username: name, city: body["city"] ?? "", password: body["password"] ?? "", points: 0, streak: 0, best: 0, total: 0, answeredToday: false)
            } else if users[key]?.password != body["password"] {
                return (401, ["error": "Username oder Passwort falsch."])
            }
            let tok = String(repeating: "a", count: 63) + String(sessions.count % 10)
            sessions[tok] = key
            return (200, ["user": publicUser(key)!, "token": tok] as [String: Any])
        case "POST /api/logout":
            return (200, ["ok": true, "token": NSNull()] as [String: Any])
        case "GET /api/today":
            return (200, today(userKey: userKey, guestId: guestId))
        case "POST /api/answer":
            let raw = AnswerInput.sanitize(body["answer"] ?? "")
            guard !raw.isEmpty else { return (400, ["error": "Bitte wähle eine Antwort."]) }
            let capitalized: String = raw.prefix(1).uppercased() + String(raw.dropFirst())
            let preset: String? = question.options?.first(where: { $0.lowercased() == raw.lowercased() })
            let answer: String = preset ?? capitalized
            let ts = Date().timeIntervalSince1970 * 1000
            if let key = userKey, var u = users[key] {
                if u.answeredToday { return (409, ["error": "Du hast heute schon geantwortet."]) }
                u.streak += 1; u.best = max(u.best, u.streak); u.total += 1
                let gained = StreakText.pointsFor(streak: u.streak)
                u.points += gained; u.answeredToday = true; users[key] = u
                answers.append(Answer(name: u.username, city: u.city, answer: answer, userKey: key, guestId: nil, ts: ts))
                var r = today(userKey: key, guestId: nil)
                r["reward"] = ["points": gained, "streak": u.streak, "newBadges": u.streak == 3 ? [["name": "3-Tage-Streak", "emoji": "🔥"]] : []] as [String: Any]
                r["user"] = publicUser(key)!
                return (200, r)
            }
            let name = body["guestName"] ?? "", city = body["guestCity"] ?? ""
            guard IdentityRules.isValidName(name) else { return (400, ["error": "Name: \(IdentityRules.nameHint)"]) }
            guard IdentityRules.isValidCity(city) else { return (400, ["error": "Bitte gib eine Stadt an."]) }
            let gid = guestId ?? String(repeating: "e", count: 32)
            if answers.contains(where: { $0.guestId == gid }) { return (409, ["error": "Du hast heute schon geantwortet."]) }
            answers.append(Answer(name: name, city: city, answer: answer, userKey: nil, guestId: gid, ts: ts))
            var r = today(userKey: nil, guestId: gid)
            r["guestId"] = gid
            return (200, r)
        case "GET /api/city":
            guard let mine = mine(userKey: userKey, guestId: guestId) else { return (403, ["error": "Beantworte zuerst die heutige Frage."]) }
            let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "name" }?.value ?? ""
            let inCity = answers.filter { $0.city.lowercased() == name.lowercased() }
            let same = inCity.filter { $0.answer.lowercased() == mine.answer.lowercased() && $0.ts != mine.ts }.count
            return (200, ["city": inCity.first?.city ?? name, "isOwnCity": name.lowercased() == mine.city.lowercased(), "myAnswer": mine.answer,
                          "total": inCity.count, "same": same, "top": counts(inCity).prefix(3).map { ["answer": $0.0, "count": $0.1] as [String: Any] }] as [String: Any])
        case "GET /api/leaderboard":
            let list = users.values.map { ["username": $0.username, "city": $0.city, "streak": $0.streak, "bestStreak": $0.best, "points": $0.points, "level": level($0.points)] as [String: Any] }
            return (200, ["byStreak": list.sorted { ($0["streak"] as! Int) > ($1["streak"] as! Int) },
                          "byPoints": list.sorted { ($0["points"] as! Int) > ($1["points"] as! Int) }])
        case "GET /api/history":
            guard userKey != nil else { return (401, ["error": "Nicht eingeloggt."]) }
            return (200, ["items": [["date": "2026-12-11", "question": "Was war dein erstes Getränk heute?", "emoji": "☕", "answer": "Kaffee"]]])
        default:
            return (404, ["error": "Nicht gefunden."])
        }
    }

    private func mine(userKey: String?, guestId: String?) -> Answer? {
        answers.first { (userKey != nil && $0.userKey == userKey) || (userKey == nil && guestId != nil && $0.guestId == guestId) }
    }

    private func counts(_ list: [Answer]) -> [(String, Int)] {
        var c: [String: (String, Int)] = [:]
        for a in list { let k = a.answer.lowercased(); c[k] = (c[k]?.0 ?? a.answer, (c[k]?.1 ?? 0) + 1) }
        return c.values.sorted { $0.1 > $1.1 }
    }

    private func level(_ points: Int) -> Int { Int((Double(points) / 50).squareRoot()) + 1 }

    private func publicUser(_ key: String) -> [String: Any]? {
        guard let u = users[key] else { return nil }
        let lv = level(u.points)
        let badges: [[String: Any]] = [
            ["id": "first", "name": "Erste Antwort", "emoji": "🌱", "earned": u.total >= 1],
            ["id": "streak3", "name": "3-Tage-Streak", "emoji": "🔥", "earned": u.best >= 3],
            ["id": "streak7", "name": "Wochenkrieger", "emoji": "⚡", "earned": u.best >= 7],
            ["id": "streak14", "name": "2 Wochen am Stück", "emoji": "💪", "earned": u.best >= 14],
            ["id": "streak30", "name": "Monatsmonster", "emoji": "🏆", "earned": u.best >= 30],
            ["id": "streak100", "name": "Legende", "emoji": "👑", "earned": u.best >= 100],
            ["id": "early", "name": "Frühaufsteher (5–7 Uhr)", "emoji": "🌅", "earned": false],
            ["id": "answers50", "name": "50 Antworten", "emoji": "🎯", "earned": u.total >= 50],
        ]
        return ["username": u.username, "city": u.city, "points": u.points, "level": lv, "nextLevelAt": 50 * lv * lv,
                "streak": u.streak, "bestStreak": u.best, "totalAnswers": u.total, "answeredToday": u.answeredToday,
                "badges": badges, "createdAt": "2026-12-01T10:00:00.000Z"]
    }

    private func today(userKey: String?, guestId: String?) -> [String: Any] {
        let date = ViennaTime.dayString(now)
        let total = answers.count
        let stats = counts(answers).map { ["answer": $0.0, "count": $0.1, "pct": Int((Double($0.1) / Double(max(total, 1)) * 100).rounded())] as [String: Any] }
        var cityCounts: [String: Int] = [:]
        for a in answers { cityCounts[a.city, default: 0] += 1 }
        let top = cityCounts.sorted { $0.value > $1.value }.prefix(5).map { ["city": $0.key, "count": $0.value] as [String: Any] }
        var out: [String: Any] = [
            "date": date,
            "question": ["text": question.text, "emoji": question.emoji, "type": question.type, "options": question.options ?? []] as [String: Any],
            "total": total, "topCities": top,
            "nextQuestionIn": ViennaTime.secondsUntilNextQuestion(from: Date()) * 1000,
            "myAnswer": NSNull(), "sameCity": NSNull(), "sameAsMe": NSNull(), "stats": NSNull(), "allCities": NSNull(), "feed": NSNull(),
        ]
        guard let m = mine(userKey: userKey, guestId: guestId) else { return out }
        let sameCount = answers.filter { $0.answer.lowercased() == m.answer.lowercased() }.count
        let inCity = answers.filter { $0.city.lowercased() == m.city.lowercased() }
        let sameInCity = inCity.filter { $0.answer.lowercased() == m.answer.lowercased() }.count
        let rank = (counts(answers).firstIndex { $0.0.lowercased() == m.answer.lowercased() } ?? 0) + 1
        out["myAnswer"] = m.answer
        out["sameAsMe"] = ["others": sameCount - 1, "total": sameCount, "pct": Int((Double(sameCount) / Double(total) * 100).rounded()), "rank": rank]
        out["sameCity"] = ["city": m.city, "others": sameInCity - 1, "total": sameInCity, "cityTotal": inCity.count] as [String: Any]
        out["stats"] = stats
        out["allCities"] = Array(Set(answers.map(\.city))).sorted()
        out["feed"] = answers.reversed().map { ["name": $0.name, "city": $0.city, "answer": $0.answer, "guest": $0.guestId != nil, "time": $0.ts] as [String: Any] }
        return out
    }
}
