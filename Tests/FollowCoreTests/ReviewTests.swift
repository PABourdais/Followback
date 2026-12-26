import Foundation
import Testing
@testable import FollowCore

// All usernames are fictional.
private let now = Date(timeIntervalSince1970: 1_700_000_000)

private func account(_ name: String, _ day: Double) -> Account {
    Account(username: name, followedAt: now + day * 86_400)
}

@Test func undoRestoresMarksAndDates() {
    var state = AppState(snapshot: Snapshot(followers: [], following: [account("a_test", 0), account("b_test", 1)]))
    state.setMark(.done, for: ["a_test"], at: now)
    let before = state
    let backup = state.markBackup(for: ["a_test", "b_test"])
    state.setMark(.kept, for: ["a_test", "b_test"])
    #expect(state != before)
    state.restore(backup)
    #expect(state == before)
}

@Test func countsProgressAndDailyRhythm() {
    var state = AppState(snapshot: Snapshot(
        followers: [account("friend_test", 0)],
        following: ["friend_test", "a_test", "b_test", "c_test"].map { account($0, 0) }))
    state.setMark(.done, for: ["a_test"], at: now)
    // No longer in the export: counts for its day, not for the progress.
    state.setMark(.done, for: ["gone_test"], at: now - 3 * 86_400)
    state.setMark(.kept, for: ["b_test"])
    #expect(state.progress == ReviewProgress(reviewed: 2, total: 3))
    #expect(state.progress.remaining == 1)
    #expect(state.doneCount(on: now) == 1)
    #expect(state.doneCount(on: now - 3 * 86_400) == 1)
}

@Test func marksFollowRenamedAccounts() {
    var state = AppState(snapshot: Snapshot(
        followers: [], following: [account("kept_old_test", 0), account("done_old_test", 1), account("same_test", 2)]))
    state.setMark(.kept, for: ["kept_old_test"])
    state.setMark(.done, for: ["done_old_test"], at: now + 50 * 86_400)
    state.apply(Snapshot(
        followers: [], following: [account("kept_new_test", 0), account("done_new_test", 1), account("same_test", 2)]))
    #expect(state.marks == ["kept_new_test": .kept, "done_new_test": .done])
    #expect(state.doneAt == ["done_new_test": now + 50 * 86_400])
    #expect(state.history[0].renames.map(\.new) == ["done_new_test", "kept_new_test"])
    // Renamed, but still followed: the check on done marks applies to the new name.
    #expect(state.history[0].uncertain == ["done_new_test"])
}

@Test func readsHistorySavedBeforeFollowingRenames() throws {
    var state = AppState()
    state.apply(Snapshot(followers: [], following: [account("a_test", 0)]))
    var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
    var history = try #require(json["history"] as? [[String: Any]])
    #expect(history[0].removeValue(forKey: "renamedFollowing") != nil)
    json["history"] = history
    let loaded = try JSONDecoder().decode(AppState.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(loaded.history[0].renamedFollowing == nil)
    #expect(loaded.history[0].renames.isEmpty)
}
