import Foundation

/// What changed between an import and the one before it.
public struct ImportRecord: Codable, Equatable, Identifiable, Sendable {
    public struct Rename: Codable, Hashable, Sendable {
        public let old: String
        public let new: String
    }

    public let id: UUID
    public let importedAt: Date
    public let exportedAt: Date?
    /// Nothing to compare with.
    public let isFirst: Bool
    public let followerCount: Int
    public let followingCount: Int
    public let newFollowers: [Account]
    public let lostFollowers: [Account]
    public let renamedFollowers: [Rename]
    /// Accounts you follow that changed username. `nil` in records saved before this was tracked.
    public let renamedFollowing: [Rename]?
    /// Marked `done` but still followed in a later export: sent back to review.
    public let reopened: [String]
    /// Marked `done` and still followed, but the export may predate the mark.
    public let uncertain: [String]

    /// Every username change, without duplicates.
    public var renames: [Rename] {
        Set(renamedFollowers).union(renamedFollowing ?? []).sorted { $0.new < $1.new }
    }
}

public struct FollowerPoint: Equatable, Identifiable, Sendable {
    public let id: UUID
    public let date: Date
    public let count: Int
}

public enum ImportWarning: Equatable, Sendable {
    case followersDropped(from: Int, to: Int)
    /// Every follower older than `since` vanished: the export covers a limited period.
    case oldFollowersMissing(count: Int, since: Date)
    case olderThanCurrent
}

public enum ImportReview: Equatable, Sendable {
    /// Same accounts as the current data: nothing to import.
    case unchanged
    /// The totals or the warnings must be confirmed by the user.
    case needsConfirmation(isFirst: Bool, warnings: [ImportWarning])
    case ready
}

extension AppState {
    /// Margin for the missing time zone in ZIP dates.
    private static let dateMargin: TimeInterval = 14 * 3600

    public func review(_ new: Snapshot) -> ImportReview {
        guard let current = snapshot else {
            return .needsConfirmation(isFirst: true, warnings: [])
        }
        if new.hasSameAccounts(as: current) { return .unchanged }

        var warnings: [ImportWarning] = []
        let before = current.followers.count, after = new.followers.count
        if before - after >= 10, Double(after) < Double(before) * 0.9 {
            warnings.append(.followersDropped(from: before, to: after))
        }
        if let oldest = new.followers.compactMap(\.followedAt).min() {
            let missing = current.followers.filter { $0.followedAt.map { $0 < oldest } ?? false }.count
            if missing >= 5 { warnings.append(.oldFollowersMissing(count: missing, since: oldest)) }
        }
        if Self.isOlder(new, than: current) { warnings.append(.olderThanCurrent) }
        return warnings.isEmpty ? .ready : .needsConfirmation(isFirst: false, warnings: warnings)
    }

    private static func isOlder(_ new: Snapshot, than current: Snapshot) -> Bool {
        if let newDate = new.exportedAt, let currentDate = current.exportedAt {
            return newDate < currentDate
        }
        // Without dates: several recent follows are unknown to the new export. A single one
        // proves nothing, as that account may simply have left.
        guard let newest = new.newestFollow else { return false }
        return (current.followers + current.following)
            .filter { $0.followedAt.map { $0 > newest } ?? false }.count >= 5
    }

    /// Follower counts of every import, oldest first.
    public var followerCurve: [FollowerPoint] {
        history
            .map { FollowerPoint(id: $0.id, date: $0.exportedAt ?? $0.importedAt, count: $0.followerCount) }
            .sorted { $0.date < $1.date }
    }

    /// Replaces the current data, records what changed and rechecks the `done` marks.
    public mutating func apply(_ new: Snapshot) {
        let previous = snapshot
        let followers = Self.changes(from: previous?.followers ?? new.followers, to: new.followers)
        let following = Self.changes(from: previous?.following ?? new.following, to: new.following)
        for rename in following.renamed { moveMark(from: rename.old, to: rename.new) }

        var reopened: [String] = [], uncertain: [String] = []
        for account in new.notFollowingBack where marks[account.username] == .done {
            guard let done = doneAt[account.username] else { continue }
            let followedAgain = account.followedAt.map { $0 > done } ?? false
            let exportedLater = new.exportedAt.map { $0 - Self.dateMargin > done } ?? false
            let activityLater = new.newestFollow.map { $0 > done } ?? false
            if followedAgain || exportedLater || activityLater {
                reopened.append(account.username)
            } else {
                uncertain.append(account.username)
            }
        }
        setMark(nil, for: reopened)

        history.insert(ImportRecord(
            id: UUID(), importedAt: new.importedAt, exportedAt: new.exportedAt,
            isFirst: previous == nil,
            followerCount: new.followers.count, followingCount: new.following.count,
            newFollowers: followers.gained, lostFollowers: followers.lost,
            renamedFollowers: followers.renamed, renamedFollowing: following.renamed,
            reopened: reopened, uncertain: uncertain
        ), at: 0)
        snapshot = new
    }

    private static func changes(
        from old: [Account], to new: [Account]
    ) -> (gained: [Account], lost: [Account], renamed: [ImportRecord.Rename]) {
        let before = Set(old.map(\.username)), after = Set(new.map(\.username))
        var gained = new.filter { !before.contains($0.username) }
        var lost = old.filter { !after.contains($0.username) }
        let renamed = extractRenames(lost: &lost, gained: &gained)
        return (gained, lost, renamed)
    }

    /// A renamed account keeps its follow date, so a lost and a new follower sharing
    /// a date that nobody else has are the same person.
    private static func extractRenames(
        lost: inout [Account], gained: inout [Account]
    ) -> [ImportRecord.Rename] {
        func uniqueByDate(_ accounts: [Account]) -> [Date: Account] {
            Dictionary(grouping: accounts.filter { $0.followedAt != nil }, by: { $0.followedAt! })
                .compactMapValues { $0.count == 1 ? $0[0] : nil }
        }
        let gainedByDate = uniqueByDate(gained)
        let renames = uniqueByDate(lost).compactMap { date, old in
            gainedByDate[date].map { ImportRecord.Rename(old: old.username, new: $0.username) }
        }.sorted { $0.old < $1.old }
        let oldNames = Set(renames.map(\.old)), newNames = Set(renames.map(\.new))
        lost.removeAll { oldNames.contains($0.username) }
        gained.removeAll { newNames.contains($0.username) }
        return renames
    }
}
