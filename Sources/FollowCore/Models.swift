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

    public init(followers: [Account], following: [Account], importedAt: Date = .now) {
        self.followers = followers
        self.following = following
        self.importedAt = importedAt
    }

    /// Accounts you follow that do not follow you.
    public var notFollowingBack: [Account] {
        let followerNames = Set(followers.map(\.username))
        return following.filter { !followerNames.contains($0.username) }
    }
}

public enum Mark: String, Codable, Sendable {
    /// Unfollowed by hand on Instagram.
    case done
    /// Kept on purpose (celebrities, brands...).
    case kept
}

public struct AppState: Codable, Equatable, Sendable {
    public var snapshot: Snapshot?
    public var marks: [String: Mark]

    public init(snapshot: Snapshot? = nil, marks: [String: Mark] = [:]) {
        self.snapshot = snapshot
        self.marks = marks
    }

    /// Accounts with the given mark; `nil` means still to review.
    public func accounts(marked mark: Mark?) -> [Account] {
        (snapshot?.notFollowingBack ?? []).filter { marks[$0.username] == mark }
    }
}
