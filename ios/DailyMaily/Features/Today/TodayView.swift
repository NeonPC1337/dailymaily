import SwiftUI
import Combine

/// Tab „Heute“. Reihenfolge laut UX/Dev:
/// 1. „Wer bist du?“ (nur Gäste vor der Antwort) → 2. Fragekarte mit Countdown → 3. Antworten
/// → nach der Antwort: Belohnung → „Deine Antwort“ (große Zahl + Stadt-Zeile) → Gast-Hinweis
/// → Stadt-Abfrage → Balken → Live-Feed → aktivste Städte.
struct TodayView: View {
    @Bindable var vm: TodayViewModel
    let app: AppModel
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                HeaderView(app: app)

                switch vm.state {
                case .idle, .loading where vm.payload == nil:
                    ProgressView("Frage wird geladen …")
                        .frame(maxWidth: .infinity, minHeight: 200)
                case .failed(let message):
                    MessageCard(title: "Das hat nicht geklappt", message: message) { Task { await vm.load() } }
                default:
                    content
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.bg.ignoresSafeArea())
        .refreshable { await vm.load() }
        .task { if vm.payload == nil { await vm.load() } }
        .onReceive(timer) { now in
            if vm.tick(now: now) { Task { await vm.rollOver() } }
        }
    }

    @ViewBuilder private var content: some View {
        if vm.showsWhoAreYou { WhoAreYouCard(vm: vm, app: app) }
        if let p = vm.payload {
            QuestionCard(payload: p, countdown: vm.countdownText)
            if p.hasAnswered {
                ResultsSection(vm: vm, app: app, payload: p)
            } else {
                AnswerSection(vm: vm)
            }
            TopCitiesCard(cities: p.topCities)
        }
    }
}

// MARK: - Wer bist du?

struct WhoAreYouCard: View {
    @Bindable var vm: TodayViewModel
    let app: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Wer bist du?").font(AppFont.display(20, relativeTo: .title3)).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { nameField; cityField }
                VStack(spacing: 8) { nameField; cityField }
            }
            if !vm.guestName.isEmpty && !IdentityRules.isValidName(vm.guestName) {
                Text("Name: \(IdentityRules.nameHint)").font(AppFont.body(13)).foregroundStyle(Theme.danger)
            }
            Button {
                app.selectedTab = .profile
            } label: {
                Text("Schon einen Account? **Einloggen**").font(AppFont.body(14)).foregroundStyle(Theme.muted)
                    .frame(minHeight: Theme.minTouch)
            }
            .accessibilityIdentifier("whoLogin")
        }
        .card()
    }

    private var nameField: some View {
        AppTextField(placeholder: "Name", text: $vm.guestName, identifier: "guestName")
            .textContentType(.nickname).textInputAutocapitalization(.never).autocorrectionDisabled()
    }

    private var cityField: some View {
        AppTextField(placeholder: "Stadt", text: $vm.guestCity, identifier: "guestCity")
            .textContentType(.addressCity)
    }
}

// MARK: - Fragekarte

struct QuestionCard: View {
    let payload: TodayPayload
    let countdown: String

    var body: some View {
        VStack(spacing: 8) {
            Text(ViennaTime.headline(for: payload.date))
                .font(AppFont.heavy(13, relativeTo: .caption)).textCase(.uppercase).tracking(1)
            Text(payload.question.emoji).font(.system(size: 56)).accessibilityHidden(true)
            Text(payload.question.text)
                .font(AppFont.display(26, relativeTo: .title))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("questionText")
            HStack(spacing: 6) {
                Text(ResultText.answers(payload.total))
                Text("·")
                Image(systemName: "clock").accessibilityHidden(true)
                Text(countdown).monospacedDigit().accessibilityIdentifier("countdown")
            }
            .font(AppFont.bold(14, relativeTo: .subheadline))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(ResultText.answers(payload.total)), nächste Frage in \(countdown)")
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.vertical, 22).padding(.horizontal, 18)
        .frame(maxWidth: .infinity)
        .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.radiusQuestion, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("questionCard")
    }
}

// MARK: - Antworten

struct AnswerSection: View {
    @Bindable var vm: TodayViewModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var typing: Bool
    /// Eigener Zustand fürs Textfeld: Ein Binding, das im Setter kürzt, aktualisiert das
    /// Feld nicht zuverlässig (ab Zeichen 41 bliebe der Wert gleich → keine Änderung → Feld zeigt mehr an).
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let q = vm.question, !q.isTextOnly, let options = q.options {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 8) {
                    ForEach(options, id: \.self) { option in
                        OptionButton(title: option, isSelected: vm.selected == option) {
                            typing = false
                            vm.select(option)
                        }
                    }
                }
            }

            VStack(alignment: .trailing, spacing: 4) {
                AppTextField(placeholder: (vm.question?.isTextOnly ?? false) ? "Deine Antwort…" : "Oder eigene Antwort eintippen…",
                             text: $draft,
                             identifier: "customAnswer")
                    .focused($typing)
                    .onChange(of: draft) { _, new in
                        let limited = AnswerInput.limit(new)
                        if limited != new { draft = limited }
                        vm.updateTyped(limited)
                    }
                    .onChange(of: vm.typed) { _, new in
                        if new != draft { draft = new }
                    }
                    .submitLabel(.send)
                    .onSubmit { Task { await vm.submit() } }
                Text("\(vm.remainingCharacters)")
                    .font(AppFont.body(12, relativeTo: .caption2))
                    .foregroundStyle(vm.remainingCharacters < 6 ? Theme.danger : Theme.muted)
                    .accessibilityLabel("Noch \(vm.remainingCharacters) Zeichen")
            }

            if let err = vm.submitError {
                Text(err).font(AppFont.bold(14)).foregroundStyle(Theme.danger).accessibilityIdentifier("submitError")
            }

            Button {
                typing = false
                Task { await vm.submit() }
            } label: {
                if vm.isSubmitting { ProgressView().tint(Theme.bg) } else { Text("Antwort abschicken") }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!vm.canSubmit)
            .accessibilityIdentifier("submitAnswer")

            Text("Ergebnisse siehst du erst nach deiner Antwort – kein Spoilern 🙈")
                .font(AppFont.body(13)).foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
        .card()
    }
}

struct OptionButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ColorDot(option: title)
                Text(title)
                    .font(AppFont.bold(15))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(isSelected ? Theme.goldSoft : Theme.bg, in: RoundedRectangle(cornerRadius: Theme.radiusInput, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusInput, style: .continuous)
                .stroke(isSelected ? Theme.accent : Theme.line, lineWidth: isSelected ? 2.5 : 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("option_\(title)")
    }
}

/// Farbpunkt bei Farbantworten (Schwarz, Grau, Bunt/gemustert …).
struct ColorDot: View {
    let option: String
    var body: some View {
        if AnswerColors.isMulticolor(option) {
            Circle()
                .fill(AngularGradient(colors: [.red, .yellow, .green, .blue, .purple, .red], center: .center))
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
        } else if let hex = AnswerColors.hex(for: option) {
            Circle().fill(Color(hex: hex))
                .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Ergebnisse (erst nach der eigenen Antwort)

struct ResultsSection: View {
    @Bindable var vm: TodayViewModel
    let app: AppModel
    let payload: TodayPayload

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing) {
            if let reward = vm.reward { RewardBar(reward: reward) }
            MyAnswerCard(payload: payload)
            if vm.isGuest {
                GuestSaveStreakCard { app.selectedTab = .profile }
            }
            CityLookupCard(vm: vm)
            if let stats = payload.stats, let mine = payload.myAnswer {
                StatsCard(stats: stats, myAnswer: mine)
            }
            if let feed = payload.feed { FeedCard(items: feed) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("resultsSection")
    }
}

struct RewardBar: View {
    let reward: Reward
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounced = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("+\(reward.points) Punkte")
                .font(AppFont.display(26, relativeTo: .title))
                .foregroundStyle(Theme.onAccent)
            Text(StreakText.rewardLine(reward.streak))
                .font(AppFont.bold(15)).foregroundStyle(Theme.onAccent)
            ForEach(reward.newBadges, id: \.name) { b in
                Text("Neues Abzeichen: \(b.emoji) \(b.name)").font(AppFont.bold(15)).foregroundStyle(Theme.onAccent)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.gold, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        .scaleEffect(bounced || reduceMotion ? 1 : 0.94)
        .onAppear { withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.5)) { bounced = true } }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("rewardBar")
    }
}

struct MyAnswerCard: View {
    let payload: TodayPayload

    var body: some View {
        VStack(spacing: 6) {
            Text("Deine Antwort").sectionLabel()
            Text(payload.myAnswer ?? "")
                .font(AppFont.display(26, relativeTo: .title)).foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("myAnswer")
            if let s = payload.sameAsMe {
                let t = ResultText.sameAsMe(s, total: payload.total)
                Text(t.big)
                    .font(AppFont.display(52, relativeTo: .largeTitle)).foregroundStyle(Theme.goldText)
                    .padding(.top, 6)
                    .accessibilityIdentifier("sameBig")
                Text(t.sub)
                    .font(AppFont.body(15)).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            if let c = payload.sameCity {
                Divider().overlay(Theme.line).padding(.vertical, 8)
                Text(ResultText.sameCity(c))
                    .font(AppFont.bold(15)).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("sameCity")
            }
        }
        .frame(maxWidth: .infinity)
        .card()
    }
}

struct GuestSaveStreakCard: View {
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sichere deinen Streak – dauert 10 Sekunden")
                .font(AppFont.heavy(16)).foregroundStyle(Theme.ink)
            Text("Als Gast sammelst du keine Streaks, Punkte und Abzeichen. Mit Account schon – ohne E-Mail.")
                .font(AppFont.body(14)).foregroundStyle(Theme.muted)
            Button("Account erstellen", action: action).buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("guestCreateAccount")
        }
        .card(Theme.goldSoft)
    }
}

struct CityLookupCard: View {
    @Bindable var vm: TodayViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Wie tickt eine andere Stadt?").font(AppFont.heavy(16)).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { field; button.fixedSize() }
                VStack(spacing: 8) { field; button }
            }
            if !vm.citySuggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(vm.citySuggestions, id: \.self) { c in
                            Button(c) {
                                vm.cityQuery = c
                                Task { await vm.lookupCity() }
                            }
                            .font(AppFont.bold(14))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: Theme.minTouch)
                            .background(Theme.bg, in: Capsule())
                            .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                        }
                    }
                }
            }
            if let err = vm.cityError {
                Text(err).font(AppFont.bold(14)).foregroundStyle(Theme.danger)
            }
            if let r = vm.cityResult {
                let t = ResultText.cityLookup(r)
                VStack(alignment: .leading, spacing: 4) {
                    if let big = t.big {
                        Text(big).font(AppFont.display(44, relativeTo: .largeTitle)).foregroundStyle(Theme.goldText)
                    }
                    Text(t.sub).font(AppFont.body(15)).foregroundStyle(Theme.muted)
                    if let top = t.top { Text(top).font(AppFont.bold(14)).foregroundStyle(Theme.ink) }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("cityResult")
            }
        }
        .card()
    }

    private var field: some View {
        AppTextField(placeholder: "Stadt eingeben", text: $vm.cityQuery, identifier: "cityQuery")
            .submitLabel(.search)
            .onSubmit { Task { await vm.lookupCity() } }
    }

    private var button: some View {
        Button {
            Task { await vm.lookupCity() }
        } label: {
            if vm.isLookingUpCity { ProgressView() } else { Text("Nachschauen") }
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("cityLookup")
    }
}

struct StatsCard: View {
    let stats: [AnswerStat]
    let myAnswer: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("So hat die Community geantwortet").font(AppFont.heavy(16)).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            ForEach(stats) { s in
                let mine = s.answer.lowercased() == myAnswer.lowercased()
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text((mine ? "👉 " : "") + s.answer)
                            .font(mine ? AppFont.heavy(15) : AppFont.bold(15))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                        Text(ResultText.statLine(s)).font(AppFont.body(13)).foregroundStyle(Theme.muted)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.line)
                            Capsule().fill(mine ? Theme.accent : Theme.gold.opacity(0.7))
                                .frame(width: max(6, geo.size.width * CGFloat(grown ? s.pct : 0) / 100))
                        }
                    }
                    .frame(height: 10)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(s.answer)\(mine ? ", deine Antwort" : ""): \(ResultText.statLine(s))")
            }
        }
        .card()
        .onAppear {
            if reduceMotion { grown = true } else { withAnimation(.easeOut(duration: 0.6)) { grown = true } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("statsCard")
    }
}

struct FeedCard: View {
    let items: [FeedItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Live-Feed").font(AppFont.heavy(16)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            ForEach(Array(items.enumerated()), id: \.offset) { _, f in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    (Text(f.name).font(AppFont.heavy(14)) + Text(" aus \(f.city)").font(AppFont.body(14)))
                        .foregroundStyle(Theme.ink)
                    if f.guest {
                        Text("Gast").font(AppFont.bold(11)).foregroundStyle(Theme.muted)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .overlay(Capsule().stroke(Theme.line))
                    }
                    Spacer(minLength: 8)
                    Text(f.answer).font(AppFont.bold(14)).foregroundStyle(Theme.accentText).multilineTextAlignment(.trailing)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
                Divider().overlay(Theme.line)
            }
        }
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("feedCard")
    }
}

struct TopCitiesCard: View {
    let cities: [CityCount]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Aktivste Städte heute").font(AppFont.heavy(16)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            if cities.isEmpty {
                Text("Noch niemand – sei die/der Erste!").font(AppFont.body(15)).foregroundStyle(Theme.muted)
            }
            ForEach(cities) { c in
                HStack {
                    Text("📍 \(c.city)").font(AppFont.bold(15)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(c.count)").font(AppFont.heavy(15)).foregroundStyle(Theme.goldText)
                }
                .frame(minHeight: 32)
                .accessibilityElement(children: .combine)
            }
        }
        .card()
    }
}
