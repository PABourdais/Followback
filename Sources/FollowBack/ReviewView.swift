import FollowCore
import SwiftUI

/// Shows one account at a time, driven by the keyboard.
struct ReviewView: View {
    let model: AppModel
    @Binding var sort: SortOrderChoice
    /// Accounts put off until the end, for this session only.
    @State private var skipped = Set<String>()
    @State private var keyRepeat = KeyRepeatFilter()

    private var todo: [Account] { sort.sorted(model.state.accounts(marked: nil)) }
    private var current: Account? { todo.first { !skipped.contains($0.username) } }

    var body: some View {
        VStack(spacing: 0) {
            ProgressHeader(progress: model.state.progress, doneToday: model.state.doneCount(on: .now))
            Spacer()
            if let current {
                card(current)
            } else if todo.isEmpty {
                ContentUnavailableView("Tout est traité", systemImage: "checkmark.circle")
            } else {
                ContentUnavailableView {
                    Label("Il ne reste que les comptes passés", systemImage: "arrow.uturn.forward")
                } actions: {
                    Button("Les revoir (\(todo.count.formatted()))") { skipped = [] }
                        .keyboardShortcut(.defaultAction)
                }
            }
            Spacer()
            HStack {
                Picker("Ordre", selection: $sort) {
                    ForEach(SortOrderChoice.allCases) { Text($0.rawValue).tag($0) }
                }
                .fixedSize()
                Spacer()
                Text("⌘Z pour annuler").font(.caption).foregroundStyle(.secondary)
            }
            .padding()
        }
    }

    private func card(_ account: Account) -> some View {
        VStack(spacing: 28) {
            VStack(spacing: 6) {
                Text("@\(account.username)")
                    .font(.largeTitle.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .textSelection(.enabled)
                if let date = account.followedAt {
                    Text("Suivi depuis le \(date.formatted(date: .long, time: .omitted))")
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 12) {
                action("Ouvrir le profil", "O") { model.openProfile($0) }
                action("Fait", "F") { model.mark([$0], as: .done) }
                    .help("À utiliser après avoir unfollow sur Instagram")
                action("Garder", "G") { model.mark([$0], as: .kept) }
                action("Passer", "P") { skipped.insert($0) }
            }
        }
        .padding(.horizontal, 24)
    }

    /// Reads the account when the key is pressed: SwiftUI can keep running the action of an
    /// earlier render for a keyboard shortcut, which would mark the previous account.
    private func action(_ title: String, _ key: Character, perform: @escaping (String) -> Void) -> some View {
        Button {
            guard keyRepeat.accepts(), let current else { return }
            perform(current.username)
        } label: {
            VStack(spacing: 4) {
                Text(title)
                Text(String(key)).font(.caption.monospaced()).foregroundStyle(.secondary)
            }
            .frame(minWidth: 96)
            .padding(.vertical, 4)
        }
        .controlSize(.large)
        .keyboardShortcut(KeyEquivalent(Character(key.lowercased())), modifiers: [])
    }
}

/// Ignores the repeated presses sent while a key is held down.
@MainActor
final class KeyRepeatFilter {
    private var last = Date.distantPast

    func accepts(at date: Date = .now) -> Bool {
        defer { last = date }
        return date.timeIntervalSince(last) > 0.2
    }
}

private struct ProgressHeader: View {
    let progress: ReviewProgress
    let doneToday: Int

    /// Instagram does not publish its limit: this is only a cautious reminder.
    private static let pauseReminder = 100

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: Double(progress.reviewed), total: Double(max(progress.total, 1)))
            HStack {
                Text("\(progress.reviewed.formatted()) traités · \(progress.remaining.formatted()) restants")
                Spacer()
                Text("Marqués « Fait » aujourd'hui : \(doneToday.formatted())")
            }
            .font(.callout.monospacedDigit())
            .foregroundStyle(.secondary)
            if doneToday >= Self.pauseReminder {
                Label("Fais une pause : Instagram peut ignorer ou bloquer des unfollows trop nombreux.", systemImage: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
                    .font(.callout)
            }
        }
        .padding()
    }
}
