import Foundation

/// Saves the state as JSON on this Mac. Nothing leaves the machine.
public struct StateStore: Sendable {
    public let file: URL
    public var backupFile: URL {
        file.deletingLastPathComponent().appending(path: "state.backup.json")
    }

    public init(file: URL = URL.applicationSupportDirectory.appending(path: "FollowBack/state.json")) {
        self.file = file
    }

    public func load() throws -> AppState {
        guard FileManager.default.fileExists(atPath: file.path) else { return AppState() }
        return try JSONDecoder().decode(AppState.self, from: Data(contentsOf: file))
    }

    public func save(_ state: AppState) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: file, options: .atomic)
    }

    /// Keeps a copy of the saved file, replacing the previous copy.
    public func backUp() throws {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        try Data(contentsOf: file).write(to: backupFile, options: .atomic)
    }
}
