import AppKit
import FollowCore
import Observation

struct Message {
    let title: String
    let text: String
}

/// An import waiting for the user's confirmation.
struct PendingImport: Identifiable {
    let id = UUID()
    let snapshot: Snapshot
    let isFirst: Bool
    let warnings: [ImportWarning]
}

enum Page: String, CaseIterable, Identifiable {
    case accounts = "Comptes", history = "Historique"
    var id: Self { self }
}

@MainActor @Observable
final class AppModel {
    private(set) var state = AppState()
    private(set) var isImporting = false
    var page = Page.accounts
    var pending: PendingImport?
    var message: Message?

    private let store: StateStore
    /// Set when the saved file could not be read, so that it is never overwritten.
    private var isReadOnly = false

    init(store: StateStore = StateStore()) {
        self.store = store
        do { state = try store.load() } catch {
            isReadOnly = true
            message = Message(
                title: "Données enregistrées illisibles",
                text: "Rien ne sera enregistré pour ne pas les écraser. Fichier : \(store.file.path)")
        }
    }

    func importExport(_ url: URL) {
        guard !isImporting else { return }
        isImporting = true
        Task {
            defer { isImporting = false }
            do {
                let snapshot = try await Task.detached { try ExportParser.load(url) }.value
                switch state.review(snapshot) {
                case .unchanged:
                    message = Message(
                        title: "Aucun changement",
                        text: "Cet export contient exactement les mêmes comptes que le précédent.")
                case .needsConfirmation(let isFirst, let warnings):
                    pending = PendingImport(snapshot: snapshot, isFirst: isFirst, warnings: warnings)
                case .ready:
                    apply(snapshot)
                }
            } catch {
                message = Message(title: "Import impossible", text: error.localizedDescription)
            }
        }
    }

    func confirm(_ pending: PendingImport) {
        self.pending = nil
        apply(pending.snapshot)
    }

    func mark(_ usernames: Set<String>, as mark: Mark?) {
        state.setMark(mark, for: usernames)
        save()
    }

    func openProfile(_ username: String) {
        NSWorkspace.shared.open(Account(username: username).profileURL)
    }

    private func apply(_ snapshot: Snapshot) {
        let isFirst = state.snapshot == nil
        do { try store.backUp() } catch {
            message = Message(title: "Import annulé", text: "Copie de sauvegarde impossible : \(error.localizedDescription)")
            return
        }
        state.apply(snapshot)
        save()
        page = isFirst ? .accounts : .history
    }

    private func save() {
        guard !isReadOnly else { return }
        do { try store.save(state) } catch {
            message = Message(title: "Enregistrement impossible", text: error.localizedDescription)
        }
    }
}
