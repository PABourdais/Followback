import AppKit
import FollowCore
import Observation

@MainActor @Observable
final class AppModel {
    private(set) var state = AppState()
    private(set) var isImporting = false
    var errorMessage: String?

    private let store = StateStore()

    init() {
        do { state = try store.load() } catch {
            errorMessage = "Données enregistrées illisibles : \(error.localizedDescription)"
        }
    }

    func importExport(_ url: URL) {
        guard !isImporting else { return }
        isImporting = true
        Task {
            defer { isImporting = false }
            do {
                state.snapshot = try await Task.detached { try ExportParser.load(url) }.value
                save()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func mark(_ usernames: Set<String>, as mark: Mark?) {
        for name in usernames { state.marks[name] = mark }
        save()
    }

    func openProfile(_ account: Account) {
        NSWorkspace.shared.open(account.profileURL)
    }

    private func save() {
        do { try store.save(state) } catch { errorMessage = error.localizedDescription }
    }
}
