import FollowCore
import SwiftUI

/// Accounts that follow you and that you do not follow.
struct FansView: View {
    let model: AppModel
    @Binding var sort: SortOrderChoice
    @State private var search = ""

    var body: some View {
        let fans = model.state.snapshot?.fans ?? []
        let rows = sort.sorted(fans.filter {
            search.isEmpty || $0.username.localizedCaseInsensitiveContains(search)
        })
        VStack(spacing: 0) {
            HStack {
                Text("\(fans.count.formatted()) comptes te suivent sans que tu les suives")
                    .foregroundStyle(.secondary)
                Spacer()
                SortPicker(sort: $sort)
            }
            .padding()
            List(rows) { account in
                HStack {
                    VStack(alignment: .leading) {
                        Text("@\(account.username)").fontWeight(.medium)
                        if let date = account.followedAt {
                            Text("Te suit depuis le \(date.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Ouvrir le profil") { model.openProfile(account.username) }
                }
                .padding(.vertical, 4)
            }
            .overlay {
                if rows.isEmpty { ContentUnavailableView("Aucun compte ici", systemImage: "person.2") }
            }
        }
        .searchable(text: $search, prompt: "Rechercher un compte")
    }
}
