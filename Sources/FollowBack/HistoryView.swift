import FollowCore
import SwiftUI

struct HistoryView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Toggle("Me rappeler chaque mois de demander un export", isOn: Binding(
                    get: { model.isReminderOn }, set: { model.setReminder($0) }))
                Spacer()
            }
            .padding()
            content
        }
    }

    @ViewBuilder private var content: some View {
        if model.state.history.isEmpty {
            ContentUnavailableView(
                "Pas encore de comparaison", systemImage: "clock.arrow.circlepath",
                description: Text("Importe un nouvel export pour voir qui t'a suivi ou unfollow depuis le dernier."))
        } else {
            let following = Set(model.state.snapshot?.following.map(\.username) ?? [])
            let curve = model.state.followerCurve
            List {
                if curve.count >= 2 {
                    FollowersChart(points: curve)
                } else {
                    Text("La courbe des followers apparaîtra au prochain import.")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(model.state.history.enumerated()), id: \.element.id) { index, record in
                    Section {
                        RecordView(record: record, isLatest: index == 0, following: following, model: model)
                    } header: {
                        Text("Import du \(record.importedAt.formatted(date: .long, time: .shortened)) · \(record.followerCount.formatted()) followers · \(record.followingCount.formatted()) suivis")
                    }
                }
                Text("Un follower perdu a pu t'unfollow, te bloquer ou désactiver son compte : l'export ne fait pas la différence.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct RecordView: View {
    let record: ImportRecord
    let isLatest: Bool
    let following: Set<String>
    let model: AppModel

    private var stillUncertain: [String] {
        isLatest ? record.uncertain.filter { model.state.marks[$0] == .done } : []
    }

    private var hasNoChange: Bool {
        record.lostFollowers.isEmpty && record.newFollowers.isEmpty
            && record.renames.isEmpty && record.reopened.isEmpty
    }

    var body: some View {
        if record.isFirst {
            Text("Premier import : le prochain sera comparé à celui-ci").foregroundStyle(.secondary)
        } else if hasNoChange {
            Text("Aucun changement de followers").foregroundStyle(.secondary)
        }
        group("Followers perdus", "person.badge.minus", record.lostFollowers.map(\.username), expanded: isLatest) { name in
            if isLatest && following.contains(name) {
                Text("Encore dans tes suivis").font(.caption).foregroundStyle(.orange)
            }
        }
        group("Nouveaux followers", "person.badge.plus", record.newFollowers.map(\.username)) { _ in }
        group("Pseudos changés", "pencil", record.renames.map(\.new)) { name in
            if let old = record.renames.first(where: { $0.new == name })?.old {
                Text("avant : @\(old)").font(.caption).foregroundStyle(.secondary)
            }
        }
        group("Marqués « Fait » mais encore suivis, remis à traiter", "arrow.uturn.backward", record.reopened) { _ in }
        if !stillUncertain.isEmpty {
            HStack {
                Label("Marqués « Fait » mais encore suivis (\(stillUncertain.count.formatted())). Cet export date peut-être d'avant ton unfollow.", systemImage: "questionmark.circle")
                Spacer()
                Button("Remettre à traiter") { model.mark(Set(stillUncertain), as: nil) }
            }
        }
    }

    @ViewBuilder
    private func group(
        _ title: String, _ icon: String, _ names: [String], expanded: Bool = false,
        @ViewBuilder detail: @escaping (String) -> some View
    ) -> some View {
        if !names.isEmpty {
            ExpandableGroup(title: "\(title) (\(names.count.formatted()))", icon: icon, isExpanded: expanded) {
                ForEach(names.sorted(), id: \.self) { name in
                    HStack {
                        Text("@\(name)")
                        detail(name)
                        Spacer()
                        Button("Ouvrir le profil") { model.openProfile(name) }
                    }
                }
            }
        }
    }
}

private struct ExpandableGroup<Content: View>: View {
    let title: String
    let icon: String
    @State var isExpanded: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded, content: content) {
            Label(title, systemImage: icon).fontWeight(.medium)
        }
    }
}
