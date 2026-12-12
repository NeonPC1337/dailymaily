import Foundation

// Reine Logik ohne UI – genau so in Android übernehmen (gleiche Regeln wie der Server).

/// Eingabe der eigenen Antwort.
enum AnswerInput {
    /// Server: `clean(answer, 40)` – JavaScript zählt UTF-16-Einheiten, daher hier ebenso.
    static let maxLength = 40

    /// Kürzt beim Tippen auf 40 Zeichen (UTF-16 wie der Server, damit nichts stillschweigend abgeschnitten wird).
    static func limit(_ s: String) -> String {
        var out = s
        while out.utf16.count > maxLength { out.removeLast() }
        return out
    }

    /// Entfernt Steuerzeichen und `< >`, trimmt und kürzt – wie `clean()` im Server.
    static func sanitize(_ s: String) -> String {
        let filtered = String(String.UnicodeScalarView(s.unicodeScalars.filter { scalar in
            !(scalar.value < 0x20 || scalar == "<" || scalar == ">")
        }))
        return limit(filtered.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Was abgeschickt wird: Eigene Eingabe hat Vorrang vor der angeklickten Vorgabe.
    /// Eine abgetippte Vorgabe („grau“) wird zur Vorgabe („Grau“). Leer → `nil`.
    static func resolve(selected: String?, typed: String, options: [String]?) -> String? {
        let own = sanitize(typed)
        if !own.isEmpty {
            if let preset = options?.first(where: { $0.lowercased() == own.lowercased() }) { return preset }
            return own
        }
        if let selected, !selected.isEmpty { return selected }
        return nil
    }

    static func remaining(_ typed: String) -> Int { maxLength - typed.utf16.count }
}

/// Name, Stadt, Passwort – gleiche Grenzen wie `USER_RE` & Co. im Server.
enum IdentityRules {
    static func isValidName(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard (3...20).contains(t.count) else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-")
        return t.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    static func isValidCity(_ s: String) -> Bool {
        s.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    static func isValidPassword(_ s: String) -> Bool { s.count >= 6 }

    static let nameHint = "3–20 Zeichen, nur Buchstaben, Zahlen, _ . -"
}

/// Zeit rund um die Tagesfrage. Wechsel immer um Mitternacht Wiener Zeit.
enum ViennaTime {
    static let timeZone = TimeZone(identifier: "Europe/Vienna")!

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        return c
    }

    /// Nächste Mitternacht in Wien nach `date` (berücksichtigt Sommer-/Winterzeit).
    static func nextMidnight(after date: Date) -> Date {
        let cal = calendar
        let start = cal.startOfDay(for: date)
        return cal.date(byAdding: .day, value: 1, to: start)!
    }

    static func secondsUntilNextQuestion(from date: Date) -> TimeInterval {
        nextMidnight(after: date).timeIntervalSince(date)
    }

    /// „2026-12-12“ für einen Zeitpunkt (Wiener Datum).
    static func dayString(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// „Samstag, 12. Dezember“ aus dem Server-Datum „2026-12-12“.
    static func headline(for serverDate: String) -> String {
        let parts = serverDate.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return serverDate }
        var comps = DateComponents()
        comps.year = parts[0]; comps.month = parts[1]; comps.day = parts[2]; comps.hour = 12
        guard let d = calendar.date(from: comps) else { return serverDate }
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_AT")
        f.timeZone = timeZone
        f.dateFormat = "EEEE, d. MMMM"
        return f.string(from: d)
    }

    /// „12.12.2026“ für Verlaufseinträge.
    static func shortDate(_ serverDate: String) -> String {
        let p = serverDate.split(separator: "-")
        guard p.count == 3 else { return serverDate }
        return "\(Int(p[2]) ?? 0).\(Int(p[1]) ?? 0).\(p[0])"
    }
}

/// Countdown-Anzeige „H:MM:SS“.
enum Countdown {
    static func format(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let h = total / 3600, m = (total / 60) % 60, s = total % 60
        return String(format: "%d:%02d:%02d", h, m, s)
    }

    /// Ziel aus der Server-Angabe (`nextQuestionIn`, ms). Der Server ist maßgeblich,
    /// fehlt die Angabe, rechnet die App selbst bis Mitternacht Wien.
    static func target(serverMillis: Double?, now: Date) -> Date {
        if let ms = serverMillis, ms > 0 { return now.addingTimeInterval(ms / 1000) }
        return ViennaTime.nextMidnight(after: now)
    }
}

/// Streak, Punkte, Level.
enum StreakText {
    static func days(_ n: Int) -> String { n == 1 ? "1 Tag" : "\(n) Tage" }

    /// Kleines Abzeichen oben rechts: „🔥 12“
    static func pill(_ streak: Int) -> String { "🔥 \(streak)" }

    /// Belohnungszeile nach der Antwort.
    static func rewardLine(_ streak: Int) -> String { "🔥 \(days(streak)) Streak – komm morgen wieder!" }

    /// Barrierefreiheit: „Streak: 12 Tage“
    static func accessibility(_ streak: Int) -> String { "Streak: \(days(streak))" }

    /// Punkte pro Antwort wie im Server: 10 + 2 je weiterem Streak-Tag, max. 50.
    static func pointsFor(streak: Int) -> Int { 10 + min(max(streak - 1, 0), 20) * 2 }

    /// Fortschritt zum nächsten Level (0…1). Level n beginnt bei 50·(n−1)² Punkten.
    static func levelProgress(points: Int, level: Int, nextLevelAt: Int) -> Double {
        let prev = 50 * (level - 1) * (level - 1)
        let span = nextLevelAt - prev
        guard span > 0 else { return 0 }
        return min(1, max(0, Double(points - prev) / Double(span)))
    }
}

/// Texte der Ergebnis-Karten – identisch zur Web-App (docs/app.js).
enum ResultText {
    static func people(_ n: Int) -> String { n == 1 ? "andere Person hat" : "andere Leute haben" }
    static func answers(_ n: Int) -> String { n == 1 ? "\(n) Antwort" : "\(n) Antworten" }

    /// Große Zahl + Untertitel der Karte „Deine Antwort“.
    static func sameAsMe(_ s: SameAsMe, total: Int) -> (big: String, sub: String) {
        if s.others == 0 {
            return ("🦄", total == 1
                ? "Du bist heute die/der Erste – noch niemand sonst hat geantwortet."
                : "Niemand sonst hat das geantwortet – du bist ein Unikat!")
        }
        return ("\(s.others)", "\(people(s.others)) dasselbe geantwortet wie du · \(s.pct) % aller Antworten · Platz \(s.rank) der beliebtesten")
    }

    /// Stadt-Zeile unter der großen Zahl.
    static func sameCity(_ c: SameCity) -> String {
        if c.others <= 0 {
            return "📍 In \(c.city) hat sonst noch niemand dasselbe geantwortet"
                + (c.cityTotal > 1 ? " (\(c.cityTotal) Antworten aus \(c.city))." : ".")
        }
        return "📍 In \(c.city): \(c.others) \(people(c.others)) dasselbe geantwortet · \(c.total) von \(c.cityTotal) Antworten aus \(c.city)"
    }

    /// Ergebnis der Stadt-Abfrage. `big == nil` → niemand aus der Stadt.
    static func cityLookup(_ r: CityResult) -> (big: String?, sub: String, top: String?) {
        if r.total == 0 { return (nil, "Aus \(r.city) hat heute noch niemand geantwortet.", nil) }
        let who = r.same == 1 ? "Person hat" : "Leute haben"
        let sub = "\(r.isOwnCity ? "andere " : "")\(who) in \(r.city) ebenfalls „\(r.myAnswer)“ geantwortet · \(answers(r.total)) aus \(r.city) insgesamt"
        let top = "Top in \(r.city): " + r.top.map { "\($0.answer) (\($0.count))" }.joined(separator: " · ")
        return ("\(r.same)", sub, top)
    }

    static func statLine(_ s: AnswerStat) -> String {
        "\(s.count) \(s.count == 1 ? "Person" : "Leute") · \(s.pct) %"
    }
}

/// Farbpunkte bei Farbfragen (UX: „Antworten mit Farbpunkten“). Hex-Werte für iOS und Android.
enum AnswerColors {
    static let map: [String: String] = [
        "schwarz": "#1F1A17", "weiß": "#FFFFFF", "grau": "#9A9A9A", "blau": "#2F6FDE",
        "rot": "#E0412E", "grün": "#3BA55C", "gelb": "#F5C518", "braun": "#8B5A2B", "beige": "#E8D5B0",
    ]
    static let multicolor = "bunt/gemustert"

    static func hex(for option: String) -> String? { map[option.lowercased()] }
    static func isMulticolor(_ option: String) -> Bool { option.lowercased() == multicolor }
}
