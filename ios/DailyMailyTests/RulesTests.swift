import XCTest
@testable import DailyMaily

final class CountdownTests: XCTestCase {
    private func vienna(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0, _ s: Int = 0) -> Date {
        var c = DateComponents(); c.year = y; c.month = mo; c.day = d; c.hour = h; c.minute = mi; c.second = s
        return ViennaTime.calendar.date(from: c)!
    }

    func testFormat() {
        XCTAssertEqual(Countdown.format(0), "0:00:00")
        XCTAssertEqual(Countdown.format(59.9), "0:00:59")
        XCTAssertEqual(Countdown.format(3661), "1:01:01")
        XCTAssertEqual(Countdown.format(23 * 3600 + 59 * 60 + 59), "23:59:59")
        XCTAssertEqual(Countdown.format(-5), "0:00:00")
    }

    func testNextMidnightNormalDay() {
        let d = vienna(2026, 12, 12, 11, 30)
        XCTAssertEqual(ViennaTime.secondsUntilNextQuestion(from: d), 12.5 * 3600, accuracy: 0.5)
        XCTAssertEqual(ViennaTime.dayString(d), "2026-12-12")
    }

    func testJustBeforeAndAfterMidnight() {
        XCTAssertEqual(ViennaTime.secondsUntilNextQuestion(from: vienna(2026, 12, 12, 23, 59, 59)), 1, accuracy: 0.5)
        XCTAssertEqual(ViennaTime.secondsUntilNextQuestion(from: vienna(2026, 12, 13, 0, 0, 0)), 24 * 3600, accuracy: 0.5)
    }

    /// Umstellung auf Sommerzeit (29.03.2026): Der Tag hat nur 23 Stunden.
    func testDaylightSavingStart() {
        let d = vienna(2026, 3, 29, 0, 30)
        XCTAssertEqual(ViennaTime.secondsUntilNextQuestion(from: d), 22.5 * 3600, accuracy: 0.5)
    }

    /// Umstellung auf Winterzeit (25.10.2026): Der Tag hat 25 Stunden.
    func testDaylightSavingEnd() {
        let d = vienna(2026, 10, 25, 0, 30)
        XCTAssertEqual(ViennaTime.secondsUntilNextQuestion(from: d), 24.5 * 3600, accuracy: 0.5)
    }

    /// Ein Gerät in New York zählt trotzdem bis Mitternacht Wien.
    func testIndependentOfDeviceTimeZone() {
        let utc = ISO8601DateFormatter().date(from: "2026-12-12T22:00:00Z")! // 23:00 in Wien
        XCTAssertEqual(ViennaTime.secondsUntilNextQuestion(from: utc), 3600, accuracy: 0.5)
        XCTAssertEqual(ViennaTime.dayString(utc), "2026-12-12")
    }

    func testServerValueWins() {
        let now = Date(timeIntervalSince1970: 1_000)
        XCTAssertEqual(Countdown.target(serverMillis: 5_000, now: now), Date(timeIntervalSince1970: 1_005))
        XCTAssertEqual(Countdown.target(serverMillis: nil, now: now), ViennaTime.nextMidnight(after: now))
    }

    func testHeadline() {
        XCTAssertEqual(ViennaTime.headline(for: "2026-12-12"), "Samstag, 12. Dezember")
        XCTAssertEqual(ViennaTime.headline(for: "kaputt"), "kaputt")
        XCTAssertEqual(ViennaTime.shortDate("2026-01-05"), "5.1.2026")
    }
}

final class StreakTests: XCTestCase {
    func testDays() {
        XCTAssertEqual(StreakText.days(0), "0 Tage")
        XCTAssertEqual(StreakText.days(1), "1 Tag")
        XCTAssertEqual(StreakText.days(12), "12 Tage")
        XCTAssertEqual(StreakText.pill(12), "🔥 12")
        XCTAssertEqual(StreakText.rewardLine(1), "🔥 1 Tag Streak – komm morgen wieder!")
        XCTAssertEqual(StreakText.accessibility(2), "Streak: 2 Tage")
    }

    func testPointsMatchServer() {
        XCTAssertEqual(StreakText.pointsFor(streak: 1), 10)
        XCTAssertEqual(StreakText.pointsFor(streak: 2), 12)
        XCTAssertEqual(StreakText.pointsFor(streak: 21), 50)
        XCTAssertEqual(StreakText.pointsFor(streak: 100), 50)
    }

    func testLevelProgress() {
        // Level 2: 50 … 200 Punkte
        XCTAssertEqual(StreakText.levelProgress(points: 50, level: 2, nextLevelAt: 200), 0, accuracy: 0.001)
        XCTAssertEqual(StreakText.levelProgress(points: 125, level: 2, nextLevelAt: 200), 0.5, accuracy: 0.001)
        XCTAssertEqual(StreakText.levelProgress(points: 0, level: 1, nextLevelAt: 50), 0, accuracy: 0.001)
        XCTAssertEqual(StreakText.levelProgress(points: 999, level: 1, nextLevelAt: 50), 1, accuracy: 0.001)
    }
}

final class AnswerInputTests: XCTestCase {
    let options = ["Schwarz", "Grau", "Bunt/gemustert"]

    func testLimitTo40() {
        let long = String(repeating: "a", count: 55)
        XCTAssertEqual(AnswerInput.limit(long).count, 40)
        XCTAssertEqual(AnswerInput.remaining("abc"), 37)
    }

    func testLimitCountsLikeServerWithEmoji() {
        // 🦄 sind 2 UTF-16-Einheiten wie in JavaScript
        let s = String(repeating: "🦄", count: 25)
        XCTAssertEqual(AnswerInput.limit(s).utf16.count, 40)
        XCTAssertEqual(AnswerInput.limit(s).count, 20)
    }

    func testSanitize() {
        XCTAssertEqual(AnswerInput.sanitize("  <b>Hallo</b>\n "), "bHallo/b")
        XCTAssertEqual(AnswerInput.sanitize("   "), "")
    }

    func testTypedWinsOverSelection() {
        XCTAssertEqual(AnswerInput.resolve(selected: "Schwarz", typed: "Pink", options: options), "Pink")
        XCTAssertEqual(AnswerInput.resolve(selected: "Schwarz", typed: "  ", options: options), "Schwarz")
        XCTAssertNil(AnswerInput.resolve(selected: nil, typed: "", options: options))
    }

    func testTypedPresetBecomesPreset() {
        XCTAssertEqual(AnswerInput.resolve(selected: nil, typed: "grau", options: options), "Grau")
        XCTAssertEqual(AnswerInput.resolve(selected: nil, typed: "BUNT/GEMUSTERT", options: options), "Bunt/gemustert")
    }

    func testTextOnlyQuestion() {
        XCTAssertEqual(AnswerInput.resolve(selected: nil, typed: "Breaking Bad", options: nil), "Breaking Bad")
    }

    func testIdentityRules() {
        XCTAssertTrue(IdentityRules.isValidName("Peter87"))
        XCTAssertTrue(IdentityRules.isValidName("a.b-c_d"))
        XCTAssertFalse(IdentityRules.isValidName("ab"))
        XCTAssertFalse(IdentityRules.isValidName("Jörg"))
        XCTAssertFalse(IdentityRules.isValidName("mit leer"))
        XCTAssertFalse(IdentityRules.isValidName(String(repeating: "x", count: 21)))
        XCTAssertTrue(IdentityRules.isValidCity("Wien"))
        XCTAssertFalse(IdentityRules.isValidCity(" W "))
        XCTAssertTrue(IdentityRules.isValidPassword("geheim"))
        XCTAssertFalse(IdentityRules.isValidPassword("kurz"))
    }
}

final class ResultTextTests: XCTestCase {
    func testSameAsMe() {
        let t = ResultText.sameAsMe(SameAsMe(others: 2, total: 3, pct: 60, rank: 1), total: 5)
        XCTAssertEqual(t.big, "2")
        XCTAssertEqual(t.sub, "andere Leute haben dasselbe geantwortet wie du · 60 % aller Antworten · Platz 1 der beliebtesten")
        XCTAssertEqual(ResultText.sameAsMe(SameAsMe(others: 0, total: 1, pct: 100, rank: 1), total: 1).sub,
                       "Du bist heute die/der Erste – noch niemand sonst hat geantwortet.")
        XCTAssertEqual(ResultText.sameAsMe(SameAsMe(others: 0, total: 1, pct: 20, rank: 4), total: 5).big, "🦄")
    }

    func testSameCity() {
        XCTAssertEqual(ResultText.sameCity(SameCity(city: "Wien", others: 1, total: 2, cityTotal: 3)),
                       "📍 In Wien: 1 andere Person hat dasselbe geantwortet · 2 von 3 Antworten aus Wien")
        XCTAssertEqual(ResultText.sameCity(SameCity(city: "Linz", others: 0, total: 1, cityTotal: 1)),
                       "📍 In Linz hat sonst noch niemand dasselbe geantwortet.")
    }

    func testCityLookup() {
        let empty = ResultText.cityLookup(CityResult(city: "Linz", isOwnCity: false, myAnswer: "Grau", total: 0, same: 0, top: []))
        XCTAssertNil(empty.big)
        XCTAssertEqual(empty.sub, "Aus Linz hat heute noch niemand geantwortet.")
        let r = ResultText.cityLookup(CityResult(city: "Wien", isOwnCity: true, myAnswer: "Grau", total: 3, same: 1,
                                                 top: [TopAnswer(answer: "Grau", count: 2), TopAnswer(answer: "Schwarz", count: 1)]))
        XCTAssertEqual(r.big, "1")
        XCTAssertEqual(r.sub, "andere Person hat in Wien ebenfalls „Grau“ geantwortet · 3 Antworten aus Wien insgesamt")
        XCTAssertEqual(r.top, "Top in Wien: Grau (2) · Schwarz (1)")
    }
}
