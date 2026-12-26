import Foundation

public struct Account: Codable, Hashable, Identifiable, Sendable {
    public let username: String
    /// When the follow happened, if the export says so.
    public let followedAt: Date?

    public var id: String { username }

    public init(username: String, followedAt: Date? = nil) {
        self.username = username.lowercased()
        self.followedAt = followedAt
    }

    public var profileURL: URL {
        URL(string: "https://www.instagram.com")!.appending(path: username)
    }
}

public struct Snapshot: Codable, Equatable, Sendable {
    public let followers: [Account]
    public let following: [Account]
    public let importedAt: Date
    /// When Instagram generated the export, read from its files. `nil` if unknown.
    /// ZIP dates carry no time zone, so this can be off by several hours.
    public let exportedAt: Date?

    public init(
        followers: [Account], following: [Account],
        importedAt: Date = .now, exportedAt: Date? = nil
    ) {
        self.followers = followers
        self.following = following
        self.importedAt = importedAt
        self.exportedAt = exportedAt
    }

    /// Accounts you follow that do not follow you.
    public var notFollowingBack: [Account] {
        let followerNames = Set(followers.map(\.username))
        return following.filter { !followerNames.contains($0.username) }
    }

    /// Accounts that follow you and that you do not follow.
    public var fans: [Account] {
        let followingNames = Set(following.map(\.username))
        return followers.filter { !followingNames.contains($0.username) }
    }

    /// When the data was true, as far as we know.
    public var date: Date { exportedAt ?? importedAt }

    /// The most recent follow: the export cannot be older than this.
    var newestFollow: Date? {
        (followers + following).compactMap(\.followedAt).max()
    }

    func hasSameAccounts(as other: Snapshot) -> Bool {
        Set(followers) == Set(other.followers) && Set(following) == Set(other.following)
    }
}

public enum Mark: String, Codable, Sendable {
    /// Unfollowed by hand on Instagram.
    case done
    /// Kept on purpose (celebrities, brands...).
    case kept
}

public struct ReviewProgress: Equatable, Sendable {
    public let reviewed: Int
    public let total: Int
    public var remaining: Int { total - reviewed }
}

/// The marks of some accounts at a given time, to undo a change.
public struct MarkBackup: Equatable, Sendable {
    public let usernames: Set<String>
    let marks: [String: Mark]
    let doneAt: [String: Date]
}

public struct AppState: Codable, Equatable, Sendable {
    public internal(set) var snapshot: Snapshot?
    public private(set) var marks: [String: Mark]
    /// When each `done` mark was set, to compare it with later exports.
    public private(set) var doneAt: [String: Date]
    /// One record per import, newest first.
    public internal(set) var history: [ImportRecord]

    public init(snapshot: Snapshot? = nil) {
        self.snapshot = snapshot
        marks = [:]
        doneAt = [:]
        history = []
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        snapshot = try values.decodeIfPresent(Snapshot.self, forKey: .snapshot)
        marks = try values.decode([String: Mark].self, forKey: .marks)
        history = try values.decodeIfPresent([ImportRecord].self, forKey: .history) ?? []
        doneAt = try values.decodeIfPresent([String: Date].self, forKey: .doneAt) ?? [:]
        // Files saved before `doneAt` existed: the real date is unknown but not later than now.
        for (name, mark) in marks where mark == .done && doneAt[name] == nil {
            doneAt[name] = .now
        }
    }

    public mutating func setMark(_ mark: Mark?, for usernames: some Sequence<String>, at date: Date = .now) {
        for name in usernames {
            marks[name] = mark
            doneAt[name] = mark == .done ? date : nil
        }
    }

    public func markBackup(for usernames: Set<String>) -> MarkBackup {
        MarkBackup(
            usernames: usernames,
            marks: marks.filter { usernames.contains($0.key) },
            doneAt: doneAt.filter { usernames.contains($0.key) })
    }

    public mutating func restore(_ backup: MarkBackup) {
        for name in backup.usernames {
            marks[name] = backup.marks[name]
            doneAt[name] = backup.doneAt[name]
        }
    }

    /// Moves a mark to the account's new username, unless that one is already marked.
    mutating func moveMark(from old: String, to new: String) {
        guard let mark = marks[old], marks[new] == nil else { return }
        marks[new] = mark
        doneAt[new] = doneAt[old]
        marks[old] = nil
        doneAt[old] = nil
    }

    /// Progress over the accounts of the current export.
    public var progress: ReviewProgress {
        let accounts = snapshot?.notFollowingBack ?? []
        return ReviewProgress(
            reviewed: accounts.filter { marks[$0.username] != nil }.count, total: accounts.count)
    }

    public func doneCount(on day: Date, calendar: Calendar = .current) -> Int {
        doneAt.values.filter { calendar.isDate($0, inSameDayAs: day) }.count
    }

    /// Accounts with the given mark; `nil` means still to review.
    public func accounts(marked mark: Mark?) -> [Account] {
        (snapshot?.notFollowingBack ?? []).filter { marks[$0.username] == mark }
    }
}
