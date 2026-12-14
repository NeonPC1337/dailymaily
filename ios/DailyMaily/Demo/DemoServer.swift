import Foundation
import CryptoKit
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Demo-Modus: ersetzt Server und Datenbank direkt in der App – solange keine Server-Adresse eingetragen ist.
/// Gleiche Logik wie `docs/demo.js` der Webseite:
/// - Tagesfrage aus `fragen.txt` (Kopie von `shared/fragen.txt`), Auswahl laut Koordination:
///   Liste pro Jahr fest gemischt (Startwert = Jahreszahl), Eintrag = Tag im Jahr. iPhone und Webseite zeigen dieselbe Frage.
/// - Antworten, Accounts und Streaks bleiben nur auf diesem Gerät (UserDefaults).
/// - Beispiel-Antworten (fest pro Tag, wachsen über den Tag), damit die Ergebnisse nicht leer sind.
/// Sobald unter Profil → Einstellungen eine Server-Adresse steht, spricht die App wieder mit der echten API.
actor DemoServer: HTTPTransport {
    static let host = "demo.dailymaily.local"
    static let baseURL = URL(string: "https://\(host)")!
    private static let dbKey = "dmDemoDb"

    // MARK: Gespeicherte Daten

    struct User: Codable {
        var key: String, username: String, city: String, salt: String, pw: String
        var points = 0, streak = 0, bestStreak = 0, totalAnswers = 0
        var lastAnswerDate: String?
        var earlyBird = false
        var createdAt: String
    }
    struct Entry: Codable {
        var date: String, question: String, emoji: String, answer: String
        var user: String?, guestId: String?, name: String, city: String
        var ts: Double
        var example = false
    }
    struct DB: Codable {
        var users: [String: User] = [:]
        var sessions: [String: String] = [:]
        var answers: [Entry] = []
    }

    struct DemoQuestion { let text: String; let emoji: String; let options: [String]? }

    private let defaults: UserDefaults
    private var db: DB
    private let questions: [DemoQuestion]
    private var orderCache: [String: [Int]] = [:]

    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.dbKey), let d = try? JSONDecoder().decode(DB.self, from: data) {
            db = d
        } else {
            db = DB()
        }
        let text = bundle.url(forResource: "fragen", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let parsed = Self.parseQuestions(text)
        questions = parsed.isEmpty
            ? [DemoQuestion(text: "Welche Farbe hat deine Hose heute?", emoji: "👖", options: ["Blau", "Schwarz", "Grau", "Beige", "Weiß", "Bunt"])]
            : parsed
    }

    // MARK: Fragen

    static func parseQuestions(_ text: String) -> [DemoQuestion] {
        var list: [DemoQuestion] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            let emoji = parts.count > 0 && !parts[0].isEmpty ? parts[0] : "❓"
            let question = parts.count > 1 ? parts[1] : ""
            if question.isEmpty { continue }
            let options = (parts.count > 2 ? parts[2] : "").components(separatedBy: ";")
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            list.append(DemoQuestion(text: question, emoji: emoji, options: options.isEmpty ? nil : options))
        }
        return Array(list.prefix(365))
    }

    /// Zufallsgenerator wie `seededRandom` im Worker/Web (mulberry32) – gleiche Zahlenfolge.
    static func seededRandom(_ seed: UInt32) -> () -> Double {
        var s = seed
        return {
            s = s &+ 0x6D2B79F5
            var t = (s ^ (s >> 15)) &* (s | 1)
            t = (t &+ ((t ^ (t >> 7)) &* (t | 61))) ^ t
            return Double(t ^ (t >> 14)) / 4294967296
        }
    }

    /// FNV-1a wie `hashStr` im Web (über Unicode-Codepoints).
    static func hashStr(_ s: String) -> UInt32 {
        var h: UInt32 = 2166136261
        for c in s.unicodeScalars { h = (h ^ c.value) &* 16777619 }
        return h
    }

    /// Tage seit 1970 für „2026-12-14“ (UTC, wie `dayIndex` im Web).
    static func dayIndex(_ d: String) -> Int {
        let p = d.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return 0 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let date = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))!
        return Int((date.timeIntervalSince1970 / 86400).rounded(.down))
    }

    static func addDays(_ d: String, _ n: Int) -> String {
        let date = Date(timeIntervalSince1970: Double(dayIndex(d) + n) * 86400)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    private func questionFor(_ date: String) -> DemoQuestion {
        let year = Int(date.prefix(4)) ?? 2026
        let n = questions.count
        let key = "\(year):\(n)"
        if orderCache[key] == nil {
            var order = Array(0..<n)
            let rnd = Self.seededRandom(UInt32(truncatingIfNeeded: year))
            var i = n - 1
            while i > 0 {
                let j = Int((rnd() * Double(i + 1)).rounded(.down))
                order.swapAt(i, j)
                i -= 1
            }
            orderCache[key] = order
        }
        let dayOfYear = Self.dayIndex(date) - Self.dayIndex("\(year)-01-01") + 1
        return questions[orderCache[key]![(dayOfYear - 1) % n]]
    }

    // MARK: Zeit

    private func today() -> String { ViennaTime.dayString(Date()) }

    /// Sekunden seit Mitternacht in Wien.
    private func viennaClock() -> Int {
        let c = ViennaTime.calendar.dateComponents([.hour, .minute, .second], from: Date())
        return (c.hour ?? 0) * 3600 + (c.minute ?? 0) * 60 + (c.second ?? 0)
    }

    private var nowMs: Double { Date().timeIntervalSince1970 * 1000 }

    // MARK: Belohnungen (wie im Worker)

    private struct Badge { let id: String; let name: String; let emoji: String; let test: (User) -> Bool }
    private let badges: [Badge] = [
        Badge(id: "first", name: "Erste Antwort", emoji: "🌱") { $0.totalAnswers >= 1 },
        Badge(id: "streak3", name: "3-Tage-Streak", emoji: "🔥") { $0.bestStreak >= 3 },
        Badge(id: "streak7", name: "Wochenkrieger", emoji: "⚡") { $0.bestStreak >= 7 },
        Badge(id: "streak14", name: "2 Wochen am Stück", emoji: "💪") { $0.bestStreak >= 14 },
        Badge(id: "streak30", name: "Monatsmonster", emoji: "🏆") { $0.bestStreak >= 30 },
        Badge(id: "streak100", name: "Legende", emoji: "👑") { $0.bestStreak >= 100 },
        Badge(id: "early", name: "Frühaufsteher (5–7 Uhr)", emoji: "🌅") { $0.earlyBird },
        Badge(id: "answers50", name: "50 Antworten", emoji: "🎯") { $0.totalAnswers >= 50 },
    ]
    private func levelFor(_ pts: Int) -> Int { Int((Double(pts) / 50).squareRoot()) + 1 }
    private func currentStreak(_ u: User) -> Int {
        let t = today()
        return (u.lastAnswerDate == t || u.lastAnswerDate == Self.addDays(t, -1)) ? u.streak : 0
    }
    private func publicUser(_ u: User) -> [String: Any] {
        let lv = levelFor(u.points)
        return [
            "username": u.username, "city": u.city, "points": u.points, "level": lv, "nextLevelAt": 50 * lv * lv,
            "streak": currentStreak(u), "bestStreak": u.bestStreak, "totalAnswers": u.totalAnswers,
            "answeredToday": u.lastAnswerDate == today(),
            "badges": badges.map { ["id": $0.id, "name": $0.name, "emoji": $0.emoji, "earned": $0.test(u)] as [String: Any] },
            "createdAt": u.createdAt,
        ]
    }

    // MARK: Beispiel-Antworten

    private static let cities: [(String, Double)] = [("Wien", 30), ("Graz", 9), ("Linz", 7), ("Salzburg", 5), ("Innsbruck", 4), ("Klagenfurt", 3), ("Villach", 2), ("Wels", 2), ("St. Pölten", 2), ("Dornbirn", 1), ("Bregenz", 1), ("Eisenstadt", 1)]
    private static let names = ["Peter87", "lisa.k", "MoMo", "jakob_b", "anna.w", "Sonnenschein", "max_m", "Leni22", "tom.h", "kathi_s", "Flo-W", "sara.p", "DonauKind", "eva_r", "Luki", "nina.b", "Ben_99", "julia.m", "Alpenblick", "Hannes_G", "marie.t", "Kaffeeliebe", "paul.s", "Mia_L", "Stefan_K", "Vroni", "Felix88", "lena.h", "Bergfex", "Tina_S"]

    private static let exampleLeaders: [(String, String, Int, Int, Int)] = [
        ("Peter87", "Wien", 12, 12, 420), ("lisa.k", "Graz", 9, 14, 380), ("DonauKind", "Linz", 7, 7, 210),
        ("Alpenblick", "Innsbruck", 5, 9, 260), ("Kaffeeliebe", "Salzburg", 3, 6, 150), ("Leni22", "Wien", 2, 4, 90),
    ]

    private static func pick(_ list: [(String, Double)], _ rnd: () -> Double) -> String {
        let sum = list.reduce(0) { $0 + $1.1 }
        var r = rnd() * sum
        for (v, w) in list { r -= w; if r < 0 { return v } }
        return list[0].0
    }

    private func exampleAnswers(_ date: String, _ q: DemoQuestion) -> [Entry] {
        guard let options = q.options else { return [] } // Freitext-Fragen: keine erfundenen Texte
        let rnd = Self.seededRandom(Self.hashStr(date + q.text))
        let weights = options.map { ($0, 0.15 + pow(rnd(), 2)) }
        let startOfDay = nowMs - Double(viennaClock()) * 1000
        let n = 70 + Int((rnd() * 90).rounded(.down))
        var list: [Entry] = []
        for _ in 0..<n {
            let ts = startOfDay + ((0.25 + 0.75 * rnd()) * 86_400_000).rounded(.down)
            let answer = Self.pick(weights, rnd)
            let name = Self.names[Int((rnd() * Double(Self.names.count)).rounded(.down))]
            let city = Self.pick(Self.cities, rnd)
            list.append(Entry(date: date, question: q.text, emoji: q.emoji, answer: answer, user: nil, guestId: nil, name: name, city: city, ts: ts, example: true))
        }
        let now = nowMs
        return list.filter { $0.ts <= now }.sorted { $0.ts < $1.ts }
    }

    private func answersOf(_ date: String, _ q: DemoQuestion) -> [Entry] {
        (exampleAnswers(date, q) + db.answers.filter { $0.date == date }).sorted { $0.ts < $1.ts }
    }

    // MARK: Hilfen

    private static func norm(_ s: String) -> String {
        s.lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    private static func clean(_ s: String?, _ max: Int) -> String {
        let filtered = String(String.UnicodeScalarView((s ?? "").unicodeScalars.filter { !($0.value < 0x20 || $0 == "<" || $0 == ">") }))
        var out = filtered.trimmingCharacters(in: .whitespacesAndNewlines)
        while out.utf16.count > max { out.removeLast() }
        return out
    }
    private static func randomHex(_ bytes: Int) -> String {
        (0..<bytes).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    }
    private static func hashPw(_ pw: String, _ salt: String) -> String {
        SHA256.hash(data: Data((salt + ":" + pw).utf8)).map { String(format: "%02x", $0) }.joined()
    }
    private static func isGuestId(_ s: String?) -> Bool {
        guard let s, s.count == 32 else { return false }
        return s.allSatisfy { "0123456789abcdef".contains($0) }
    }

    private func save() {
        let limit = Self.addDays(today(), -400)
        db.answers = db.answers.filter { $0.date >= limit }
        if let data = try? JSONEncoder().encode(db) { defaults.set(data, forKey: Self.dbKey) }
    }

    private struct HTTPError: Error { let status: Int; let message: String }

    // MARK: Antwort für die App bauen (wie todayPayload im Worker)

    private func counts(_ list: [Entry]) -> [(answer: String, count: Int)] {
        var c: [String: (String, Int)] = [:]
        var order: [String] = []
        for a in list {
            let k = Self.norm(a.answer)
            if c[k] == nil { order.append(k); c[k] = (a.answer, 0) }
            c[k]!.1 += 1
        }
        // stabil sortieren (gleiche Reihenfolge wie im Web bei Gleichstand)
        return order.enumerated().map { (i: $0.offset, v: c[$0.element]!) }
            .sorted { $0.v.1 != $1.v.1 ? $0.v.1 > $1.v.1 : $0.i < $1.i }
            .map { (answer: $0.v.0, count: $0.v.1) }
    }

    private func isMine(_ a: Entry, user: User?, guestId: String?) -> Bool {
        if a.example { return false }
        if let user { return a.user == user.key }
        return guestId != nil && a.guestId == guestId
    }

    private func todayPayload(_ answers: [Entry], _ q: DemoQuestion, user: User?, guestId: String?) -> [String: Any] {
        let total = answers.count
        let stats = counts(answers)
        var cityCounts: [String: Int] = [:]
        var cityOrder: [String] = []
        for a in answers {
            if cityCounts[a.city] == nil { cityOrder.append(a.city) }
            cityCounts[a.city, default: 0] += 1
        }
        let topCities = cityOrder.enumerated().sorted { cityCounts[$0.element]! != cityCounts[$1.element]! ? cityCounts[$0.element]! > cityCounts[$1.element]! : $0.offset < $1.offset }
            .prefix(5).map { ["city": $0.element, "count": cityCounts[$0.element]!] as [String: Any] }

        var out: [String: Any] = [
            "date": today(), "demo": true,
            "question": ["text": q.text, "emoji": q.emoji, "type": q.options == nil ? "text" : "choice", "options": q.options ?? []] as [String: Any],
            "total": total, "topCities": topCities,
            "nextQuestionIn": ViennaTime.secondsUntilNextQuestion(from: Date()) * 1000,
            "myAnswer": NSNull(), "sameCity": NSNull(), "sameAsMe": NSNull(), "stats": NSNull(), "allCities": NSNull(), "feed": NSNull(),
        ]
        guard let mine = answers.first(where: { isMine($0, user: user, guestId: guestId) }) else { return out }
        let mk = Self.norm(mine.answer)
        let same = answers.filter { Self.norm($0.answer) == mk }.count
        let inCity = answers.filter { Self.norm($0.city) == Self.norm(mine.city) }
        let sameInCity = inCity.filter { Self.norm($0.answer) == mk }.count
        let rank = (stats.firstIndex { Self.norm($0.answer) == mk } ?? 0) + 1
        let pct: (Int) -> Int = { Int((Double($0) / Double(max(total, 1)) * 100).rounded()) }
        out["myAnswer"] = mine.answer
        out["sameAsMe"] = ["others": same - 1, "total": same, "pct": pct(same), "rank": rank]
        out["sameCity"] = ["city": mine.city, "others": sameInCity - 1, "total": sameInCity, "cityTotal": inCity.count] as [String: Any]
        out["stats"] = stats.map { ["answer": $0.answer, "count": $0.count, "pct": pct($0.count)] as [String: Any] }
        out["allCities"] = Array(Set(answers.map(\.city))).sorted { $0.compare($1, locale: Locale(identifier: "de_AT")) == .orderedAscending }
        out["feed"] = answers.suffix(40).reversed().map {
            ["name": $0.name, "city": $0.city, "answer": $0.answer, "guest": $0.guestId != nil, "example": $0.example, "time": $0.ts] as [String: Any]
        }
        return out
    }

    // MARK: Die „API“

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        let method = request.httpMethod ?? "GET"
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        let token = request.value(forHTTPHeaderField: "Authorization")?.replacingOccurrences(of: "Bearer ", with: "")
        let guestId = request.value(forHTTPHeaderField: "X-Guest-Id")
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        var status = 200
        var json: Any
        do {
            json = try handle(route: "\(method) \(url.path)", body: body ?? [:], query: query, token: token, guestIdIn: guestId)
        } catch let e as HTTPError {
            status = e.status
            json = ["error": e.message]
        }
        let data = try JSONSerialization.data(withJSONObject: json)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        return (data, response)
    }

    private func handle(route: String, body: [String: Any], query: [URLQueryItem], token: String?, guestIdIn: String?) throws -> Any {
        let date = today()
        let q = questionFor(date)
        let userKey = token.flatMap { db.sessions[$0] }
        let user = userKey.flatMap { db.users[$0] }
        let gid = Self.isGuestId(guestIdIn) ? guestIdIn : nil
        let str: (String) -> String? = { body[$0] as? String }

        switch route {
        case "GET /api/me":
            return ["user": user.map(publicUser) ?? NSNull()] as [String: Any]

        case "POST /api/register", "POST /api/login":
            let username = Self.clean(str("username"), 20), password = str("password") ?? "", key = username.lowercased()
            if route.hasSuffix("register") {
                let city = Self.clean(str("city"), 40)
                guard IdentityRules.isValidName(username) else { throw HTTPError(status: 400, message: "Username: \(IdentityRules.nameHint)") }
                guard city.count >= 2 else { throw HTTPError(status: 400, message: "Bitte gib eine Stadt an.") }
                guard password.count >= 6 else { throw HTTPError(status: 400, message: "Passwort muss mindestens 6 Zeichen haben.") }
                guard db.users[key] == nil else { throw HTTPError(status: 409, message: "Dieser Username ist schon vergeben.") }
                let salt = Self.randomHex(16)
                db.users[key] = User(key: key, username: username, city: city, salt: salt, pw: Self.hashPw(password, salt),
                                     createdAt: ISO8601DateFormatter().string(from: Date()))
            } else {
                guard let u = db.users[key], Self.hashPw(password, u.salt) == u.pw else {
                    throw HTTPError(status: 401, message: "Username oder Passwort falsch.")
                }
            }
            let tok = Self.randomHex(32)
            db.sessions[tok] = key
            save()
            return ["user": publicUser(db.users[key]!), "token": tok] as [String: Any]

        case "POST /api/logout":
            if let token { db.sessions[token] = nil }
            save()
            return ["ok": true, "token": NSNull()] as [String: Any]

        case "GET /api/today":
            return todayPayload(answersOf(date, q), q, user: user, guestId: gid)

        case "POST /api/answer":
            var answer = Self.clean(str("answer"), 40)
            guard !answer.isEmpty else { throw HTTPError(status: 400, message: "Bitte wähle eine Antwort.") }
            if let preset = q.options?.first(where: { $0.lowercased() == answer.lowercased() }) {
                answer = preset
            } else {
                answer = answer.prefix(1).uppercased() + answer.dropFirst()
            }
            let ts = nowMs

            if var u = user {
                guard u.lastAnswerDate != date else { throw HTTPError(status: 409, message: "Du hast heute schon geantwortet.") }
                let before = Set(badges.filter { $0.test(u) }.map(\.id))
                u.streak = u.lastAnswerDate == Self.addDays(date, -1) ? u.streak + 1 : 1
                u.bestStreak = max(u.bestStreak, u.streak)
                let gained = StreakText.pointsFor(streak: u.streak)
                u.points += gained; u.totalAnswers += 1; u.lastAnswerDate = date
                let h = viennaClock() / 3600
                if h >= 5 && h < 7 { u.earlyBird = true }
                let newBadges = badges.filter { $0.test(u) && !before.contains($0.id) }.map { ["name": $0.name, "emoji": $0.emoji] }
                db.users[u.key] = u
                db.answers.append(Entry(date: date, question: q.text, emoji: q.emoji, answer: answer, user: u.key, guestId: nil, name: u.username, city: u.city, ts: ts))
                save()
                var r = todayPayload(answersOf(date, q), q, user: u, guestId: nil)
                r["reward"] = ["points": gained, "streak": u.streak, "newBadges": newBadges] as [String: Any]
                r["user"] = publicUser(u)
                return r
            }

            let name = Self.clean(str("guestName"), 20), city = Self.clean(str("guestCity"), 40)
            guard IdentityRules.isValidName(name) else { throw HTTPError(status: 400, message: "Name: \(IdentityRules.nameHint)") }
            guard db.users[name.lowercased()] == nil else {
                throw HTTPError(status: 409, message: "Dieser Name gehört zu einem Account. Bitte einloggen oder anderen Namen wählen.")
            }
            guard city.count >= 2 else { throw HTTPError(status: 400, message: "Bitte gib eine Stadt an.") }
            let g = gid ?? Self.randomHex(16)
            guard !db.answers.contains(where: { $0.date == date && $0.guestId == g }) else {
                throw HTTPError(status: 409, message: "Du hast heute schon geantwortet.")
            }
            db.answers.append(Entry(date: date, question: q.text, emoji: q.emoji, answer: answer, user: nil, guestId: g, name: name, city: city, ts: ts))
            save()
            var r = todayPayload(answersOf(date, q), q, user: nil, guestId: g)
            r["guestId"] = g
            return r

        case "GET /api/city":
            let answers = answersOf(date, q)
            guard let mine = answers.first(where: { isMine($0, user: user, guestId: gid) }) else {
                throw HTTPError(status: 403, message: "Beantworte zuerst die heutige Frage.")
            }
            let name = Self.clean(query.first { $0.name == "name" }?.value, 40)
            guard name.count >= 2 else { throw HTTPError(status: 400, message: "Bitte gib eine Stadt ein.") }
            let inCity = answers.filter { Self.norm($0.city) == Self.norm(name) }
            let same = inCity.filter { Self.norm($0.answer) == Self.norm(mine.answer) && !($0.ts == mine.ts && $0.name == mine.name && !$0.example) }.count
            return [
                "city": inCity.first?.city ?? name, "isOwnCity": Self.norm(name) == Self.norm(mine.city), "myAnswer": mine.answer,
                "total": inCity.count, "same": same,
                "top": counts(inCity).prefix(3).map { ["answer": $0.answer, "count": $0.count] as [String: Any] },
            ] as [String: Any]

        case "GET /api/leaderboard":
            var list: [[String: Any]] = db.users.values.map {
                ["username": $0.username, "city": $0.city, "streak": currentStreak($0), "bestStreak": $0.bestStreak, "points": $0.points, "level": levelFor($0.points)]
            }
            // Beispiel-Spieler, damit die Rangliste beim Vorzeigen nicht leer ist
            for (n, c, s, b, p) in Self.exampleLeaders where db.users[n.lowercased()] == nil {
                list.append(["username": n, "city": c, "streak": s, "bestStreak": b, "points": p, "level": levelFor(p)])
            }
            let byStreak = list.filter { ($0["streak"] as! Int) > 0 }
                .sorted { ($0["streak"] as! Int, $0["points"] as! Int) > ($1["streak"] as! Int, $1["points"] as! Int) }
            let byPoints = list.sorted { ($0["points"] as! Int) > ($1["points"] as! Int) }
            return ["byStreak": Array(byStreak.prefix(20)), "byPoints": Array(byPoints.prefix(20))]

        case "GET /api/history":
            guard let user else { throw HTTPError(status: 401, message: "Nicht eingeloggt.") }
            let items = db.answers.filter { $0.user == user.key }.reversed().prefix(60)
                .map { ["date": $0.date, "question": $0.question, "emoji": $0.emoji, "answer": $0.answer] }
            return ["items": Array(items)]

        default:
            throw HTTPError(status: 404, message: "Nicht gefunden.")
        }
    }
}

/// Schickt Anfragen an den Demo-Server, solange keine Server-Adresse eingetragen ist, sonst ins Internet.
struct RoutingTransport: HTTPTransport {
    let demo: DemoServer
    let live: HTTPTransport

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        if request.url?.host == DemoServer.host { return try await demo.send(request) }
        return try await live.send(request)
    }
}
