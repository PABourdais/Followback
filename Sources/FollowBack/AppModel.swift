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
    case accounts = "Comptes", review = "Tri rapide", fans = "Fans", history = "Historique"
    var id: Self { self }
}

@MainActor @Observable
final class AppModel {
    private(set) var state = AppState()
    private(set) var isImporting = false
    var page = Page.accounts
    var pending: PendingImport?
    var message: Message?

    /// The window's undo manager, behind the Edit menu and ⌘Z.
    @ObservationIgnored weak var undoManager: UndoManager?

    private static let reminderKey = "monthlyReminder"
    private(set) var isReminderOn = UserDefaults.standard.bool(forKey: AppModel.reminderKey)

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

    var isExportDue: Bool {
        state.snapshot.map { ExportSchedule.isDue(lastExport: $0.date) } ?? false
    }

    func setReminder(_ isOn: Bool) {
        isReminderOn = isOn
        Task {
            if isOn, await !ExportReminder.requestPermission() {
                isReminderOn = false
                message = Message(
                    title: "Notifications refusées",
                    text: "Autorise FollowBack dans Réglages Système › Notifications, puis réactive le rappel.")
            }
            UserDefaults.standard.set(isReminderOn, forKey: Self.reminderKey)
            await updateReminder()
        }
    }

    private func updateReminder() async {
        guard isReminderOn, let snapshot = state.snapshot else {
            ExportReminder.cancel()
            return
        }
        do { try await ExportReminder.schedule(ExportSchedule.reminders(after: snapshot.date)) } catch {
            message = Message(title: "Rappel impossible", text: error.localizedDescription)
        }
    }

    func confirm(_ pending: PendingImport) {
        self.pending = nil
        apply(pending.snapshot)
    }

    func mark(_ usernames: Set<String>, as mark: Mark?) {
        let backup = state.markBackup(for: usernames)
        state.setMark(mark, for: usernames)
        registerUndo(backup)
        let actionName = switch mark {
        case .done: "« Fait »"
        case .kept: "« Garder »"
        case nil: "« Remettre à traiter »"
        }
        undoManager?.setActionName(actionName)
        save()
    }

    /// Restoring registers the opposite change, which gives redo.
    private func registerUndo(_ backup: MarkBackup) {
        undoManager?.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated {
                let current = model.state.markBackup(for: backup.usernames)
                model.state.restore(backup)
                model.registerUndo(current)
                model.save()
            }
        }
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
        // The import may have changed the marks: older undo steps no longer apply.
        undoManager?.removeAllActions(withTarget: self)
        save()
        page = isFirst ? .accounts : .history
        if isReminderOn { Task { await updateReminder() } }
    }

    private func save() {
        guard !isReadOnly else { return }
        do { try store.save(state) } catch {
            message = Message(title: "Enregistrement impossible", text: error.localizedDescription)
        }
    }
}
