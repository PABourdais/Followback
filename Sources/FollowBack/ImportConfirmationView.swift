import FollowCore
import SwiftUI

struct ImportConfirmationView: View {
    let pending: PendingImport
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(pending.isFirst ? "Ces totaux sont-ils corrects ?" : "Cet export semble incomplet ou ancien")
                .font(.title2.bold())
            HStack(spacing: 32) {
                total(pending.snapshot.followers.count, "followers")
                total(pending.snapshot.following.count, "suivis")
            }
            if pending.isFirst {
                Text("Compare avec ton profil Instagram. Un petit écart est normal. S'il manque beaucoup de comptes, l'export ne couvre pas toute la période.")
            }
            ForEach(Array(pending.warnings.enumerated()), id: \.offset) { _, warning in
                Label(text(for: warning), systemImage: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
            }
            if pending.isFirst || pending.warnings.contains(where: { $0 != .olderThanCurrent }) {
                Text("En cas de doute, redemande l'export avec la période **Depuis le début**.")
                    .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Annuler", role: .cancel, action: onCancel).keyboardShortcut(.cancelAction)
                if pending.isFirst {
                    Button("C'est correct, importer", action: onConfirm).keyboardShortcut(.defaultAction)
                } else {
                    Button("Importer quand même", action: onConfirm)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
        .frame(width: 460)
    }

    private func total(_ count: Int, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(count.formatted()).font(.title.bold().monospacedDigit())
            Text(label).foregroundStyle(.secondary)
        }
    }

    private func text(for warning: ImportWarning) -> String {
        switch warning {
        case .followersDropped(let from, let to):
            "Tu passerais de \(from.formatted()) à \(to.formatted()) followers."
        case .oldFollowersMissing(let count, let since):
            "\(count.formatted()) followers d'avant le \(since.formatted(date: .long, time: .omitted)) ont tous disparu : la période de l'export est sans doute limitée."
        case .olderThanCurrent:
            "Cet export est plus ancien que celui déjà importé."
        }
    }
}
