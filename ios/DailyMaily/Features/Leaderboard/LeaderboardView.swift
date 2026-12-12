import SwiftUI

/// Tab „Rangliste“: Umschalter Streak/Punkte, Top 20, eigene Zeile gold hervorgehoben.
struct LeaderboardView: View {
    @Bindable var vm: LeaderboardViewModel
    let app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                HeaderView(app: app)
                Text("Rangliste").font(AppFont.display(28, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)

                Picker("Sortieren nach", selection: $vm.mode) {
                    ForEach(LeaderboardViewModel.Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("boardMode")

                if let err = vm.error, vm.board == nil {
                    MessageCard(title: "Rangliste nicht verfügbar", message: err) { Task { await vm.load() } }
                } else if vm.board == nil {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 160)
                } else {
                    list
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.bg.ignoresSafeArea())
        .refreshable { await vm.load() }
        .task { await vm.load() }
    }

    private var list: some View {
        VStack(spacing: 0) {
            if vm.rows.isEmpty {
                Text("Noch keine Einträge.").font(AppFont.body(15)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
            ForEach(Array(vm.rows.enumerated()), id: \.element.id) { index, entry in
                let me = vm.isMe(entry)
                HStack(spacing: 12) {
                    Text(LeaderboardViewModel.position(index))
                        .font(AppFont.heavy(17)).frame(minWidth: 32)
                        .foregroundStyle(Theme.ink)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.username).font(AppFont.heavy(16)).foregroundStyle(Theme.ink)
                        Text("\(entry.city) · Level \(entry.level)").font(AppFont.body(13)).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 8)
                    Text(vm.value(for: entry)).font(AppFont.display(18, relativeTo: .headline)).foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 56)
                .background(me ? Theme.goldSoft : Color.clear)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Platz \(index + 1): \(entry.username) aus \(entry.city), Level \(entry.level), \(vm.mode == .streak ? StreakText.accessibility(entry.streak) : "\(entry.points) Punkte")\(me ? ", das bist du" : "")")
                if index < vm.rows.count - 1 { Divider().overlay(Theme.line) }
            }
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}
