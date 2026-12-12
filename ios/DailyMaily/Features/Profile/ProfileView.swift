import SwiftUI

/// Tab „Profil“. Gast: Login/Registrierung. Account: Level, Kacheln, Abzeichen, Verlauf, Logout.
struct ProfileView: View {
    @Bindable var vm: ProfileViewModel
    let app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                HeaderView(app: app)
                if let user = app.user {
                    UserProfileSection(vm: vm, user: user)
                } else {
                    AuthCard(vm: vm)
                }
                SettingsCard(vm: vm)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.bg.ignoresSafeArea())
        .refreshable { await vm.refresh() }
        .task { await vm.refresh() }
    }
}

// MARK: - Login / Registrierung

struct AuthCard: View {
    @Bindable var vm: ProfileViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(vm.authMode == .login ? "Einloggen" : "Account erstellen")
                .font(AppFont.display(24, relativeTo: .title2)).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Mit Account sammelst du Streaks, Punkte und Abzeichen. Keine E-Mail nötig.")
                .font(AppFont.body(15)).foregroundStyle(Theme.muted)

            Picker("Modus", selection: $vm.authMode) {
                ForEach(ProfileViewModel.AuthMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("authMode")

            AppTextField(placeholder: "Username", text: $vm.username, identifier: "authUsername")
                .textContentType(.username).textInputAutocapitalization(.never).autocorrectionDisabled()
            if vm.authMode == .register {
                AppTextField(placeholder: "Stadt", text: $vm.city, identifier: "authCity")
                    .textContentType(.addressCity)
                Text("Username: \(IdentityRules.nameHint). Passwort: mindestens 6 Zeichen.")
                    .font(AppFont.body(13)).foregroundStyle(Theme.muted)
            }
            AppTextField(placeholder: "Passwort", text: $vm.password, isSecure: true, identifier: "authPassword")
                .textContentType(vm.authMode == .login ? .password : .newPassword)

            if let err = vm.authError {
                Text(err).font(AppFont.bold(14)).foregroundStyle(Theme.danger).accessibilityIdentifier("authError")
            }

            Button {
                Task { await vm.submitAuth() }
            } label: {
                if vm.isWorking { ProgressView().tint(Theme.bg) } else { Text(vm.authMode == .login ? "Einloggen" : "Los geht’s 🔥") }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!vm.canSubmitAuth)
            .accessibilityIdentifier("authSubmit")
        }
        .card()
    }
}

// MARK: - Profil mit Account

struct UserProfileSection: View {
    @Bindable var vm: ProfileViewModel
    let user: User
    private let badgeColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
    private let tileColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing) {
            // Kopf
            HStack(spacing: 14) {
                Text(String(user.username.prefix(1)).uppercased())
                    .font(AppFont.display(28, relativeTo: .title))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 60, height: 60)
                    .background(Theme.accent, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.username).font(AppFont.display(24, relativeTo: .title2)).foregroundStyle(Theme.ink)
                        .accessibilityIdentifier("profileName")
                    Text("📍 \(user.city)").font(AppFont.body(15)).foregroundStyle(Theme.muted)
                }
            }

            // Level
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Level \(user.level)").font(AppFont.heavy(17)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(user.points) / \(user.nextLevelAt)").font(AppFont.body(14)).foregroundStyle(Theme.muted)
                }
                ProgressView(value: vm.levelProgress).tint(Theme.accent)
                    .accessibilityLabel("Fortschritt zu Level \(user.level + 1)")
                Text(vm.levelHint).font(AppFont.body(13)).foregroundStyle(Theme.muted)
            }
            .card()

            // Kacheln
            LazyVGrid(columns: tileColumns, spacing: 8) {
                StatTile(title: "Streak", value: "🔥 \(user.streak)", background: Theme.goldSoft)
                StatTile(title: "Bester Streak", value: "\(user.bestStreak)", background: Theme.surface)
                StatTile(title: "Punkte", value: "⭐ \(user.points)", background: Theme.surface)
                StatTile(title: "Antworten", value: "\(user.totalAnswers)", background: Theme.surface)
            }

            // Abzeichen
            VStack(alignment: .leading, spacing: 10) {
                Text("Abzeichen").font(AppFont.heavy(16)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: badgeColumns, spacing: 8) {
                    ForEach(user.badges) { BadgeView(badge: $0) }
                }
            }
            .card()

            // Verlauf
            VStack(alignment: .leading, spacing: 8) {
                Text("Deine letzten Antworten").font(AppFont.heavy(16)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                if vm.history.isEmpty {
                    Text("Noch keine Antworten.").font(AppFont.body(15)).foregroundStyle(Theme.muted)
                }
                ForEach(vm.history.prefix(30)) { h in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(h.emoji) \(ViennaTime.shortDate(h.date)) – \(h.question)")
                            .font(AppFont.body(14)).foregroundStyle(Theme.muted)
                        Spacer(minLength: 8)
                        Text(h.answer).font(AppFont.bold(14)).foregroundStyle(Theme.ink).multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            }
            .card()

            Button("Ausloggen") { Task { await vm.logout() } }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("logout")
        }
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let background: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).sectionLabel()
            Text(value).font(AppFont.display(24, relativeTo: .title2)).foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6).lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

struct BadgeView: View {
    let badge: Badge

    var body: some View {
        VStack(spacing: 4) {
            Text(badge.emoji).font(.system(size: 28)).grayscale(badge.earned ? 0 : 1).opacity(badge.earned ? 1 : 0.45)
            Text(badge.name)
                .font(AppFont.bold(11, relativeTo: .caption2))
                .foregroundStyle(badge.earned ? Theme.ink : Theme.muted)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
        }
        .padding(6)
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(badge.earned ? Theme.goldSoft : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: badge.earned ? [] : [4, 3]))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badge.name), \(badge.earned ? "freigeschaltet" : "noch gesperrt")")
    }
}

// MARK: - Einstellungen

struct SettingsCard: View {
    @Bindable var vm: ProfileViewModel

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                Text("Aktiv: \(vm.activeServer)").font(AppFont.body(13)).foregroundStyle(Theme.muted)
                    .textSelection(.enabled)
                AppTextField(placeholder: "https://dailymaily.….workers.dev", text: $vm.serverAddress, identifier: "serverAddress")
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Speichern") { vm.saveServerAddress() }.buttonStyle(SecondaryButtonStyle())
                Text("Leer lassen = Standard-Server der App.").font(AppFont.body(12)).foregroundStyle(Theme.muted)
            }
            .padding(.top, 8)
        } label: {
            Text("Einstellungen").font(AppFont.heavy(16)).foregroundStyle(Theme.ink)
        }
        .card()
    }
}
