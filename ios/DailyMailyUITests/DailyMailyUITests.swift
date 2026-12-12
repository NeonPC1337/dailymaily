import XCTest

/// UI-Tests gegen den eingebauten Mock-Server (`-UITestMock`), damit sie ohne Internet laufen.
final class DailyMailyUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestMock", "-AppleLanguages", "(de)", "-AppleLocale", "de_AT"] + extra
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func type(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Feld fehlt: \(field)")
        field.tap()
        field.typeText(text)
    }

    /// Ergebnisse dürfen vor der eigenen Antwort nicht sichtbar sein.
    func testSpoilerProtectionBeforeAnswer() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["questionText"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["submitAnswer"].exists)
        XCTAssertFalse(app.buttons["submitAnswer"].isEnabled, "Ohne Antwort darf man nicht abschicken können")
        XCTAssertFalse(app.descendants(matching: .any)["resultsSection"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["statsCard"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["feedCard"].exists)
        XCTAssertFalse(app.staticTexts["sameBig"].exists)
        screenshot(app, "01-heute-vor-antwort")
    }

    /// Gast anlegen → antworten → Ergebnisse sichtbar.
    func testGuestAnswersAndSeesResults() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["questionText"].waitForExistence(timeout: 10))

        type("Testgast", into: app.textFields["guestName"])
        type("Wien", into: app.textFields["guestCity"])

        let option = app.buttons["option_Grau"]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()

        let submit = app.buttons["submitAnswer"]
        if !submit.isHittable { app.swipeUp() }
        XCTAssertTrue(submit.isEnabled)
        submit.tap()

        XCTAssertTrue(app.staticTexts["sameBig"].waitForExistence(timeout: 10), "Große Zahl fehlt")
        XCTAssertEqual(app.staticTexts["myAnswer"].label, "Grau")
        XCTAssertEqual(app.staticTexts["sameBig"].label, "2")
        XCTAssertTrue(app.staticTexts["sameCity"].exists)
        XCTAssertFalse(app.textFields["guestName"].exists, "„Wer bist du?“ muss nach der Antwort verschwinden")
        screenshot(app, "02-heute-nach-antwort")

        // Stadt-Abfrage
        let lookup = app.buttons["cityLookup"]
        for _ in 0..<3 where !lookup.isHittable { app.swipeUp() }
        lookup.tap()
        XCTAssertTrue(app.descendants(matching: .any)["cityResult"].firstMatch.waitForExistence(timeout: 5))

        // Balken und Feed
        for _ in 0..<4 where !app.descendants(matching: .any)["feedCard"].exists { app.swipeUp() }
        XCTAssertTrue(app.descendants(matching: .any)["statsCard"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["feedCard"].exists)
        screenshot(app, "03-heute-ergebnisse-unten")
    }

    /// Wer heute schon geantwortet hat, sieht direkt die Ergebnisse.
    func testAlreadyAnsweredShowsResultsDirectly() {
        let app = launch(["-MockAlreadyAnswered"])
        XCTAssertTrue(app.staticTexts["sameBig"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["submitAnswer"].exists)
    }

    /// Eigene Antwort: maximal 40 Zeichen.
    func testCustomAnswerIsLimitedTo40Characters() {
        let app = launch()
        let field = app.textFields["customAnswer"]
        type(String(repeating: "a", count: 50), into: field)
        XCTAssertEqual((field.value as? String)?.count, 40)
    }

    /// Login mit Account → Streak/Punkte oben, Rangliste und Profil erreichbar.
    func testLoginShowsProfileAndLeaderboard() {
        let app = launch()
        app.tabBars.buttons["Profil"].tap()
        type("demo", into: app.textFields["authUsername"])
        type("geheim1", into: app.secureTextFields["authPassword"])
        app.buttons["authSubmit"].tap()
        XCTAssertTrue(app.staticTexts["profileName"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["headerStats"].firstMatch.exists, "Streak/Punkte oben fehlen")
        screenshot(app, "04-profil")

        app.tabBars.buttons["Rangliste"].tap()
        XCTAssertTrue(app.staticTexts["Peter87"].waitForExistence(timeout: 10))
        screenshot(app, "05-rangliste")
    }

    /// Dunkles Theme + große Schrift: Ablauf funktioniert, Screenshots zur Sichtprüfung.
    func testDarkModeAndLargeText() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        XCTAssertTrue(app.staticTexts["questionText"].waitForExistence(timeout: 10))
        screenshot(app, "06-dunkel-grosse-schrift")
        let option = app.buttons["option_Grau"]
        for _ in 0..<4 where !option.isHittable { app.swipeUp() }
        XCTAssertTrue(option.isHittable)
    }
}
