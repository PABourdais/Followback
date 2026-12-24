import Foundation

public enum ImportError: LocalizedError, Equatable {
    case htmlExport
    case missingFollowing
    case missingFollowers
    case unreadable(String)
    case unzipFailed

    public var errorDescription: String? {
        switch self {
        case .htmlExport:
            "Cet export est au format HTML. Redemande-le à Instagram au format JSON."
        case .missingFollowing:
            "following.json est introuvable. Vérifie que l'export contient « Followers et suivi(e)s »."
        case .missingFollowers:
            "followers_1.json est introuvable. Vérifie que l'export contient « Followers et suivi(e)s »."
        case .unreadable(let file):
            "Le format de \(file) n'est pas reconnu. Instagram l'a peut-être modifié."
        case .unzipFailed:
            "Impossible de décompresser ce fichier ZIP."
        }
    }
}

public enum ExportParser {
    private struct Entry: Decodable {
        struct Item: Decodable {
            let href: String?
            let value: String?
            let timestamp: TimeInterval?
        }

        let title: String?
        let string_list_data: [Item]?

        /// The username is in `value`, `title` or only in `href`, depending on the export's age.
        var account: Account? {
            let item = string_list_data?.first
            let fromLink = item?.href.flatMap(URL.init(string:))?.lastPathComponent
            guard let name = [item?.value, title, fromLink]
                .compactMap({ $0?.trimmingCharacters(in: .whitespacesAndNewlines) })
                .first(where: { !$0.isEmpty && $0 != "/" })
            else { return nil }
            let date = item?.timestamp.flatMap { $0 > 0 ? Date(timeIntervalSince1970: $0) : nil }
            return Account(username: name, followedAt: date)
        }
    }

    /// Accepts a bare array, or an object wrapping it such as `{"relationships_following": [...]}`.
    public static func accounts(from data: Data, file: String) throws -> [Account] {
        let decoder = JSONDecoder()
        let entries: [Entry]
        if let list = try? decoder.decode([Entry].self, from: data) {
            entries = list
        } else if let wrapped = try? decoder.decode([String: [Entry]].self, from: data),
                  let list = wrapped.first(where: { $0.key.hasPrefix("relationships_") })?.value {
            entries = list
        } else {
            throw ImportError.unreadable(file)
        }
        let accounts = entries.compactMap(\.account)
        // Dropping entries silently would produce a wrong list.
        guard accounts.count == entries.count else { throw ImportError.unreadable(file) }
        return accounts
    }

    /// Imports a ZIP export or an already extracted folder.
    public static func load(_ url: URL) throws -> Snapshot {
        var isDirectory: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        if isDirectory.boolValue { return try loadFolder(url) }

        let temp = FileManager.default.temporaryDirectory
            .appending(path: "followback-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        try unzip(url, to: temp)
        return try loadFolder(temp)
    }

    static func loadFolder(_ folder: URL) throws -> Snapshot {
        var followers: [URL] = [], following: [URL] = [], foundHTML = false
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        while let file = files?.nextObject() as? URL {
            let name = file.lastPathComponent
            if name.wholeMatch(of: /followers(_\d+)?\.json/) != nil {
                followers.append(file)
            } else if name.wholeMatch(of: /following(_\d+)?\.json/) != nil {
                following.append(file)
            } else if name.wholeMatch(of: /(followers|following)(_\d+)?\.html/) != nil {
                foundHTML = true
            }
        }
        if foundHTML && (followers.isEmpty || following.isEmpty) { throw ImportError.htmlExport }
        guard !following.isEmpty else { throw ImportError.missingFollowing }
        guard !followers.isEmpty else { throw ImportError.missingFollowers }
        let snapshot = Snapshot(followers: try merge(followers), following: try merge(following))
        return Snapshot(
            followers: snapshot.followers, following: snapshot.following,
            importedAt: snapshot.importedAt,
            exportedAt: exportDate(of: followers + following, newestFollow: snapshot.newestFollow))
    }

    /// The files' modification date, unless it contradicts their content or is a placeholder.
    private static func exportDate(of files: [URL], newestFollow: Date?) -> Date? {
        let dates = files.compactMap {
            try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        }
        let day: TimeInterval = 86_400
        guard let date = dates.max(), date < Date.now + day,
              date > (newestFollow ?? Date(timeIntervalSince1970: 1_300_000_000)) - day
        else { return nil }
        return date
    }

    private static func merge(_ files: [URL]) throws -> [Account] {
        var seen = Set<String>()
        return try files
            .flatMap { try accounts(from: Data(contentsOf: $0), file: $0.lastPathComponent) }
            .filter { seen.insert($0.username).inserted }
    }

    private static func unzip(_ zip: URL, to folder: URL) throws {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/unzip")
        // Only the relevant files: a full export can hold gigabytes of media.
        process.arguments = ["-q", "-o", zip.path, "*followers*", "*following*", "-d", folder.path]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        // 1: warnings only. 11: a pattern matched nothing, reported later as a missing file.
        guard [0, 1, 11].contains(process.terminationStatus) else { throw ImportError.unzipFailed }
    }
}
