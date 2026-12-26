import FollowCore
import SwiftUI
import UniformTypeIdentifiers

enum Filter: String, CaseIterable, Identifiable {
    case todo = "À traiter", kept = "Gardés", done = "Unfollow faits"

    var id: Self { self }
    var mark: Mark? {
        switch self {
        case .todo: nil
        case .kept: .kept
        case .done: .done
        }
    }
}

enum SortOrderChoice: String, CaseIterable, Identifiable {
    case name = "Nom", oldest = "Plus anciens", newest = "Plus récents"
    var id: Self { self }

    func sorted(_ accounts: [Account]) -> [Account] {
        switch self {
        case .name: accounts.sorted { $0.username < $1.username }
        case .oldest: accounts.sorted { ($0.followedAt ?? .distantFuture) < ($1.followedAt ?? .distantFuture) }
        case .newest: accounts.sorted { ($0.followedAt ?? .distantPast) > ($1.followedAt ?? .distantPast) }
        }
    }
}

struct SortPicker: View {
    @Binding var sort: SortOrderChoice

    var body: some View {
        Picker("Tri", selection: $sort) {
            ForEach(SortOrderChoice.allCases) { Text($0.rawValue).tag($0) }
        }
        .fixedSize()
    }
}

let accountsCenterURL = URL(string: "https://accountscenter.instagram.com/info_and_permissions/")!

struct ContentView: View {
    @Bindable var model: AppModel
    @Environment(\.undoManager) private var undoManager
    @State private var filter = Filter.todo
    @State private var sort = SortOrderChoice.name
    @State private var search = ""
    @State private var selection = Set<String>()
    @State private var showImporter = false
    @State private var isBannerClosed = false

    private var rows: [Account] {
        sort.sorted(model.state.accounts(marked: filter.mark)
            .filter { search.isEmpty || $0.username.localizedCaseInsensitiveContains(search) })
    }

    var body: some View {
        Group {
            if let snapshot = model.state.snapshot {
                VStack(spacing: 0) {
                    if model.isExportDue && !isBannerClosed {
                        ExportDueBanner(lastExport: snapshot.date) { isBannerClosed = true }
                    }
                    switch model.page {
                    case .accounts: results(snapshot)
                    case .review: ReviewView(model: model, sort: $sort)
                    case .fans: FansView(model: model, sort: $sort)
                    case .history: HistoryView(model: model)
                    }
                }
            } else {
                WelcomeView { showImporter = true }
            }
        }
        .onChange(of: undoManager, initial: true) { model.undoManager = undoManager }
        .overlay { if model.isImporting { ProgressView("Import…").padding().background(.regularMaterial, in: .rect(cornerRadius: 10)) } }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            model.importExport(url)
            return true
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.zip, .folder]) { result in
            switch result {
            case .success(let url): model.importExport(url)
            case .failure(let error): model.message = Message(title: "Import impossible", text: error.localizedDescription)
            }
        }
        .alert(model.message?.title ?? "", isPresented: Binding(
            get: { model.message != nil },
            set: { if !$0 { model.message = nil } }
        )) {} message: { Text(model.message?.text ?? "") }
        .sheet(item: $model.pending) { pending in
            ImportConfirmationView(
                pending: pending,
                onCancel: { model.pending = nil },
                onConfirm: { model.confirm(pending) })
        }
        .toolbar {
            if model.state.snapshot != nil {
                ToolbarItem(placement: .principal) {
                    Picker("Page", selection: $model.page) {
                        ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Importer un export", systemImage: "square.and.arrow.down") { showImporter = true }
                    .disabled(model.isImporting)
            }
        }
    }

    private func results(_ snapshot: Snapshot) -> some View {
        VStack(spacing: 0) {
            HStack {
                Picker("Filtre", selection: $filter) {
                    ForEach(Filter.allCases) { item in
                        Text("\(item.rawValue) (\(model.state.accounts(marked: item.mark).count))").tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                SortPicker(sort: $sort)
            }
            .padding()

            List(rows, selection: $selection) { account in
                AccountRow(account: account, filter: filter, model: model)
            }
            .contextMenu(forSelectionType: String.self) { names in
                if filter != .done { Button("Marquer unfollow fait") { model.mark(names, as: .done) } }
                if filter != .kept { Button("Garder") { model.mark(names, as: .kept) } }
                if filter != .todo { Button("Remettre à traiter") { model.mark(names, as: nil) } }
            }
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView("Aucun compte ici", systemImage: "checkmark.circle")
                }
            }

            Text("\(snapshot.following.count) suivis · \(snapshot.followers.count) followers · importé le \(snapshot.importedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(8)
        }
        .searchable(text: $search, prompt: "Rechercher un compte")
        .onChange(of: filter) { selection = [] }
    }
}

private struct ExportDueBanner: View {
    let lastExport: Date
    let onClose: () -> Void

    var body: some View {
        HStack {
            Label("Ton dernier export date du \(lastExport.formatted(date: .long, time: .omitted)).", systemImage: "calendar.badge.clock")
            Spacer()
            Link("Demander un nouvel export", destination: accountsCenterURL)
            Button("Fermer", systemImage: "xmark", action: onClose)
                .labelStyle(.iconOnly).buttonStyle(.borderless)
        }
        .padding(.horizontal).padding(.vertical, 10)
        .background(.quaternary)
    }
}

private struct AccountRow: View {
    let account: Account
    let filter: Filter
    let model: AppModel

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("@\(account.username)").fontWeight(.medium)
                if let date = account.followedAt {
                    Text("Suivi depuis le \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button("Ouvrir le profil") { model.openProfile(account.username) }
            if filter == .todo {
                Button("Garder") { model.mark([account.username], as: .kept) }
                Button("Fait") { model.mark([account.username], as: .done) }
                    .help("À cliquer après avoir unfollow sur Instagram")
            } else {
                Button("Remettre à traiter") { model.mark([account.username], as: nil) }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct WelcomeView: View {
    let onImport: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.2.slash").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("Qui ne te suit pas en retour ?").font(.title2.bold())
            VStack(alignment: .leading, spacing: 8) {
                Text("1. Ouvre l'Espace Comptes et demande un export de tes informations vers ton appareil.")
                Text("2. Choisis seulement « Followers et suivi(e)s ».")
                Text("3. Format **JSON**, période **Depuis le début** (sinon la liste sera fausse).")
                Text("4. Quand Instagram t'a prévenu, télécharge le ZIP et dépose-le ici.")
            }
            HStack {
                Link("Ouvrir l'Espace Comptes",
                     destination: accountsCenterURL)
                    .buttonStyle(.bordered)
                Button("Importer le ZIP…", action: onImport).buttonStyle(.borderedProminent)
            }
            Text("Tout reste sur ce Mac. Aucune connexion à ton compte.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
