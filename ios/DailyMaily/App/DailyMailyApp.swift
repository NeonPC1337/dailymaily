import SwiftUI

@main
struct DailyMailyApp: App {
    @State private var app: AppModel

    @MainActor init() {
        _app = State(initialValue: AppEnvironment.makeAppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView(app: app)
                .tint(Theme.accentText)
        }
    }
}

/// Baut die Abhängigkeiten. Mit dem Startargument `-UITestMock` läuft die App gegen einen
/// eingebauten Test-Server (für XCUITest und Vorschauen), sonst gegen die echte API.
enum AppEnvironment {
    static var isUITestMock: Bool { ProcessInfo.processInfo.arguments.contains("-UITestMock") }

    @MainActor
    static func makeAppModel() -> AppModel {
        if isUITestMock {
            let defaults = UserDefaults(suiteName: "dailymaily.uitest")!
            defaults.removePersistentDomain(forName: "dailymaily.uitest")
            let config = ServerConfig(defaults: defaults)
            let answered = ProcessInfo.processInfo.arguments.contains("-MockAlreadyAnswered")
            let mock = MockServer(answered: answered)
            // „Schon geantwortet“: dieselbe Gast-Kennung wie die vorbereitete Antwort im Mock.
            let creds = InMemoryCredentialStore(guestId: answered ? String(repeating: "f", count: 32) : nil)
            let api = APIClient(baseURL: { URL(string: "https://mock.dailymaily.test")! }, transport: mock, credentials: creds)
            return AppModel(api: api, guestProfile: GuestProfileStore(defaults: defaults), serverConfig: config)
        }
        // Ohne eingetragene Server-Adresse läuft die App im Demo-Modus (Tagesfrage aus fragen.txt, Daten nur auf dem Gerät).
        let config = ServerConfig()
        let transport = RoutingTransport(demo: DemoServer(), live: URLSessionTransport())
        let api = APIClient(baseURL: { config.baseURL ?? DemoServer.baseURL }, transport: transport, credentials: KeychainCredentialStore())
        return AppModel(api: api, guestProfile: GuestProfileStore(), serverConfig: config)
    }
}
