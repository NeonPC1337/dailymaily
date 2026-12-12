import SwiftUI

/// Navigation unten (UX: dunkle Leiste) mit Heute / Rangliste / Profil.
struct RootView: View {
    @Bindable var app: AppModel
    @State private var today: TodayViewModel
    @State private var leaderboard: LeaderboardViewModel
    @State private var profile: ProfileViewModel

    @MainActor init(app: AppModel) {
        self.app = app
        _today = State(initialValue: TodayViewModel(app: app))
        _leaderboard = State(initialValue: LeaderboardViewModel(app: app))
        _profile = State(initialValue: ProfileViewModel(app: app))
    }

    var body: some View {
        TabView(selection: $app.selectedTab) {
            TodayView(vm: today, app: app)
                .tabItem { Label("Heute", systemImage: "sun.max") }
                .tag(AppModel.Tab.today)
            LeaderboardView(vm: leaderboard, app: app)
                .tabItem { Label("Rangliste", systemImage: "trophy") }
                .tag(AppModel.Tab.leaderboard)
            ProfileView(vm: profile, app: app)
                .tabItem { Label("Profil", systemImage: "person.crop.circle") }
                .tag(AppModel.Tab.profile)
        }
        .overlay(alignment: .bottom) { ToastView(text: app.toast).padding(.bottom, 64) }
        .task {
            configureTabBar()
            await app.refreshUser()
        }
        .onChange(of: app.sessionVersion) {
            Task { await today.load() }
        }
    }

    /// Dunkle Leiste, aktiver Tab in Orange, inaktive hell.
    private func configureTabBar() {
        let a = UITabBarAppearance()
        a.configureWithOpaqueBackground()
        a.backgroundColor = UIColor(Theme.navBar)
        let normal = UIColor(white: 1, alpha: 0.7)
        let selected = UIColor(Theme.accent)
        for item in [a.stackedLayoutAppearance, a.inlineLayoutAppearance, a.compactInlineLayoutAppearance] {
            item.normal.iconColor = normal
            item.normal.titleTextAttributes = [.foregroundColor: normal]
            item.selected.iconColor = selected
            item.selected.titleTextAttributes = [.foregroundColor: selected]
        }
        UITabBar.appearance().standardAppearance = a
        UITabBar.appearance().scrollEdgeAppearance = a
    }
}

/// Kopfzeile: Logo, „DailyMaily“, Untertitel, rechts Streak/Punkte oder „Einloggen“.
struct HeaderView: View {
    let app: AppModel

    var body: some View {
        HStack(spacing: 10) {
            Image("Logo")
                .resizable()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                (Text("Daily").foregroundStyle(Theme.ink) + Text("Maily").foregroundStyle(Theme.accentText))
                    .font(AppFont.display(22, relativeTo: .title2))
                Text("deine Tagesfrage")
                    .font(AppFont.body(12, relativeTo: .caption))
                    .foregroundStyle(Theme.muted)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("DailyMaily – deine Tagesfrage")
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let u = app.user {
                HStack(spacing: 6) {
                    Pill(text: StreakText.pill(u.streak)).accessibilityLabel(StreakText.accessibility(u.streak))
                    Pill(text: "⭐ \(u.points)").accessibilityLabel("\(u.points) Punkte")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("headerStats")
            } else {
                Button("Einloggen") { app.selectedTab = .profile }
                    .font(AppFont.bold(15))
                    .frame(minHeight: Theme.minTouch)
                    .accessibilityIdentifier("headerLogin")
            }
        }
        .padding(.top, 8)
    }
}

struct ToastView: View {
    let text: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let text {
                Text(text)
                    .font(AppFont.bold(15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Theme.navBar, in: Capsule())
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .accessibilityAddTraits(.updatesFrequently)
                    .onAppear { UIAccessibility.post(notification: .announcement, argument: text) }
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.3), value: text)
    }
}

/// Fehler-/Leerzustand mit „Nochmal“.
struct MessageCard: View {
    let title: String
    let message: String
    var retry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(AppFont.display(20, relativeTo: .title3)).foregroundStyle(Theme.ink)
            Text(message).font(AppFont.body(15)).foregroundStyle(Theme.muted)
            if let retry { Button("Nochmal versuchen", action: retry).buttonStyle(SecondaryButtonStyle()) }
        }
        .card()
    }
}
