import Foundation
import Observation

/// Tab „Heute“: Frage laden, antworten, Ergebnisse, Stadt-Abfrage, Countdown.
@MainActor
@Observable
final class TodayViewModel {
    enum LoadState: Equatable { case idle, loading, loaded, failed(String) }

    private let app: AppModel
    private var api: APIClient { app.api }

    // Daten
    private(set) var state: LoadState = .idle
    private(set) var payload: TodayPayload?
    private(set) var reward: Reward?

    // Eingabe
    private(set) var selected: String?
    private(set) var typed = ""
    var guestName: String
    var guestCity: String
    private(set) var isSubmitting = false
    private(set) var submitError: String?

    // Stadt-Abfrage
    var cityQuery = ""
    private(set) var cityResult: CityResult?
    private(set) var cityError: String?
    private(set) var isLookingUpCity = false

    // Countdown
    private(set) var countdownTarget: Date?
    private(set) var countdownText = "–:––:––"

    init(app: AppModel) {
        self.app = app
        guestName = app.guestProfile.name
        guestCity = app.guestProfile.city
    }

    // MARK: Ableitungen

    var question: Question? { payload?.question }
    var hasAnswered: Bool { payload?.hasAnswered ?? false }
    var isGuest: Bool { !app.isLoggedIn }
    /// „Wer bist du?“ nur für Gäste, die heute noch nicht geantwortet haben.
    var showsWhoAreYou: Bool { isGuest && !hasAnswered }

    var resolvedAnswer: String? {
        AnswerInput.resolve(selected: selected, typed: typed, options: question?.options)
    }

    var canSubmit: Bool {
        guard !isSubmitting, payload != nil, !hasAnswered, resolvedAnswer != nil else { return false }
        if isGuest { return IdentityRules.isValidName(guestName) && IdentityRules.isValidCity(guestCity) }
        return true
    }

    var remainingCharacters: Int { AnswerInput.remaining(typed) }

    // MARK: Aktionen

    func load() async {
        if payload == nil { state = .loading }
        do {
            let p = try await api.today()
            apply(p)
            state = .loaded
        } catch {
            if payload == nil { state = .failed(error.localizedDescription) }
        }
    }

    func select(_ option: String) {
        selected = (selected == option) ? nil : option
        typed = ""
        submitError = nil
    }

    /// Sobald man selbst tippt, wird die angeklickte Vorgabe abgewählt (wie im Web).
    func updateTyped(_ text: String) {
        typed = AnswerInput.limit(text)
        if !typed.trimmingCharacters(in: .whitespaces).isEmpty { selected = nil }
        submitError = nil
    }

    func submit() async {
        guard canSubmit, let answer = resolvedAnswer else { return }
        isSubmitting = true
        submitError = nil
        defer { isSubmitting = false }

        var name: String?, city: String?
        if isGuest {
            name = guestName.trimmingCharacters(in: .whitespaces)
            city = guestCity.trimmingCharacters(in: .whitespacesAndNewlines)
            app.guestProfile.name = name!
            app.guestProfile.city = city!
        }
        do {
            let r = try await api.answer(answer, guestName: name, guestCity: city)
            reward = r.reward
            app.updateUser(r.user)
            apply(r.today)
            for b in r.reward?.newBadges ?? [] { app.showToast("\(b.emoji) Abzeichen freigeschaltet: \(b.name)") }
        } catch {
            submitError = error.localizedDescription
            // „Du hast heute schon geantwortet“ → aktuellen Stand holen
            if (error as? APIError)?.status == 409 { await load() }
        }
    }

    func lookupCity() async {
        cityError = nil
        let name = cityQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard IdentityRules.isValidCity(name) else { cityResult = nil; cityError = "Bitte gib eine Stadt ein."; return }
        isLookingUpCity = true
        defer { isLookingUpCity = false }
        do { cityResult = try await api.city(name) } catch { cityResult = nil; cityError = error.localizedDescription }
    }

    /// Vorschläge für die Stadt-Abfrage (Städte, aus denen heute schon jemand geantwortet hat).
    var citySuggestions: [String] {
        let all = payload?.allCities ?? []
        let q = cityQuery.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return Array(all.prefix(6)) }
        return Array(all.filter { $0.lowercased().hasPrefix(q) && $0.lowercased() != q }.prefix(6))
    }

    /// Jede Sekunde aufrufen. Gibt `true` zurück, wenn die neue Frage fällig ist.
    @discardableResult
    func tick(now: Date = Date()) -> Bool {
        guard let target = countdownTarget else { return false }
        let left = target.timeIntervalSince(now)
        countdownText = Countdown.format(left)
        return left <= 0
    }

    /// Mitternacht: neue Frage, Eingaben zurücksetzen.
    func rollOver() async {
        countdownTarget = nil
        reward = nil
        cityResult = nil
        payload = nil
        selected = nil
        typed = ""
        await load()
    }

    // MARK: Intern

    private func apply(_ p: TodayPayload, now: Date = Date()) {
        if let old = payload, old.date != p.date { selected = nil; typed = ""; reward = nil; cityResult = nil }
        payload = p
        countdownTarget = Countdown.target(serverMillis: p.nextQuestionIn, now: now)
        tick(now: now)
        if cityQuery.isEmpty, let c = p.sameCity?.city { cityQuery = c }
    }
}
