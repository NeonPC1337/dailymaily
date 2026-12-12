import XCTest
@testable import DailyMaily

@MainActor
final class TodayViewModelTests: XCTestCase {
    private func makeApp(credentials: InMemoryCredentialStore = InMemoryCredentialStore()) -> AppModel {
        let suite = "dailymaily.unittest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let api = APIClient(baseURL: { URL(string: "https://mock.test")! }, transport: MockServer(), credentials: credentials)
        return AppModel(api: api, guestProfile: GuestProfileStore(defaults: defaults), serverConfig: ServerConfig(defaults: defaults))
    }

    func testSpoilerProtectionBeforeAnswer() async {
        let vm = TodayViewModel(app: makeApp())
        await vm.load()
        XCTAssertEqual(vm.state, .loaded)
        XCTAssertFalse(vm.hasAnswered)
        XCTAssertNil(vm.payload?.stats)
        XCTAssertNil(vm.payload?.feed)
        XCTAssertTrue(vm.showsWhoAreYou)
        XCTAssertNotEqual(vm.countdownText, "–:––:––")
    }

    func testTypingDeselectsOption() async {
        let vm = TodayViewModel(app: makeApp())
        await vm.load()
        vm.select("Grau")
        XCTAssertEqual(vm.selected, "Grau")
        vm.updateTyped("Pink")
        XCTAssertNil(vm.selected)
        XCTAssertEqual(vm.resolvedAnswer, "Pink")
        vm.select("Blau")
        XCTAssertEqual(vm.typed, "")
        XCTAssertEqual(vm.resolvedAnswer, "Blau")
        vm.updateTyped(String(repeating: "x", count: 60))
        XCTAssertEqual(vm.typed.count, 40)
    }

    func testGuestNeedsValidNameAndCity() async {
        let vm = TodayViewModel(app: makeApp())
        await vm.load()
        vm.select("Grau")
        vm.guestName = "ab"; vm.guestCity = "Wien"
        XCTAssertFalse(vm.canSubmit)
        vm.guestName = "Testgast"; vm.guestCity = "W"
        XCTAssertFalse(vm.canSubmit)
        vm.guestCity = "Wien"
        XCTAssertTrue(vm.canSubmit)
    }

    func testGuestAnswerShowsResults() async {
        let creds = InMemoryCredentialStore()
        let app = makeApp(credentials: creds)
        let vm = TodayViewModel(app: app)
        await vm.load()
        vm.guestName = "Testgast"; vm.guestCity = "Wien"
        vm.updateTyped("grau")
        await vm.submit()
        XCTAssertNil(vm.submitError)
        XCTAssertTrue(vm.hasAnswered)
        XCTAssertEqual(vm.payload?.myAnswer, "Grau")
        XCTAssertNotNil(vm.payload?.stats)
        XCTAssertEqual(vm.payload?.sameAsMe?.others, 2) // Peter87 und Lisi
        XCTAssertNotNil(creds.guestId)
        XCTAssertFalse(vm.showsWhoAreYou)
        XCTAssertEqual(app.guestProfile.name, "Testgast")
        XCTAssertEqual(vm.cityQuery, "Wien")

        await vm.lookupCity()
        XCTAssertEqual(vm.cityResult?.same, 1)
        XCTAssertTrue(vm.cityResult?.isOwnCity ?? false)
    }

    func testLoggedInAnswerGivesReward() async throws {
        let app = makeApp()
        try await app.login(username: "demo", password: "geheim1")
        let vm = TodayViewModel(app: app)
        await vm.load()
        XCTAssertFalse(vm.showsWhoAreYou)
        vm.select("Schwarz")
        await vm.submit()
        XCTAssertEqual(vm.reward?.streak, 4)
        XCTAssertEqual(vm.reward?.points, 16)
        XCTAssertEqual(app.user?.streak, 4)
    }

    func testCountdownTickReportsRollover() async {
        let vm = TodayViewModel(app: makeApp())
        await vm.load()
        XCTAssertFalse(vm.tick(now: Date()))
        XCTAssertTrue(vm.tick(now: Date().addingTimeInterval(25 * 3600)))
        XCTAssertEqual(vm.countdownText, "0:00:00")
    }
}
