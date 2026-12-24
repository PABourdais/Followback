import Foundation
import Testing
@testable import FollowCore

// All usernames are fictional.
private let start = Date(timeIntervalSince1970: 1_700_000_000)
private let day: TimeInterval = 86_400

private func people(_ range: Range<Int>) -> [Account] {
    range.map { Account(username: "user\($0)_test", followedAt: start + Double($0) * day) }
}

@Test func firstImportAsksToConfirmTotals() {
    var state = AppState()
    let snapshot = Snapshot(followers: people(0..<3), following: [])
    #expect(state.review(snapshot) == .needsConfirmation(isFirst: true, warnings: []))
    state.apply(snapshot)
    #expect(state.history.count == 1)
    #expect(state.history[0].isFirst)
    #expect(state.history[0].newFollowers.isEmpty)
    #expect(state.review(snapshot) == .unchanged)
}

@Test func recordsLostNewAndRenamedFollowers() {
    var state = AppState()
    state.apply(Snapshot(followers: people(0..<5), following: []))
    // user1 leaves, user2 changes name, user50 arrives.
    let renamed = Account(username: "renamed_test", followedAt: start + 2 * day)
    let next = Snapshot(
        followers: people(0..<1) + [renamed] + people(3..<5) + people(50..<51), following: [])
    #expect(state.review(next) == .ready)
    state.apply(next)
    let record = state.history[0]
    #expect(record.lostFollowers.map(\.username) == ["user1_test"])
    #expect(record.newFollowers.map(\.username) == ["user50_test"])
    #expect(record.renamedFollowers == [.init(old: "user2_test", new: "renamed_test")])
    #expect(state.history.count == 2)
}

@Test func warnsAboutIncompleteOrOldExports() {
    let state = AppState(snapshot: Snapshot(followers: people(0..<100), following: [], exportedAt: start + 200 * day))
    // Only recent followers: both the drop and the cut-off date show it.
    #expect(state.review(Snapshot(followers: people(60..<100), following: []))
        == .needsConfirmation(isFirst: false, warnings: [
            .followersDropped(from: 100, to: 40),
            .oldFollowersMissing(count: 60, since: start + 60 * day),
        ]))
    // A small cut stays under the drop threshold but is still detected.
    #expect(state.review(Snapshot(followers: people(6..<100), following: []))
        == .needsConfirmation(isFirst: false, warnings: [.oldFollowersMissing(count: 6, since: start + 6 * day)]))
    #expect(state.review(Snapshot(followers: people(0..<99), following: [], exportedAt: start + 150 * day))
        == .needsConfirmation(isFirst: false, warnings: [.olderThanCurrent]))
    // Without export dates, it takes several missing recent follows.
    let undated = AppState(snapshot: Snapshot(followers: people(0..<100), following: []))
    #expect(undated.review(Snapshot(followers: people(0..<97), following: [])) == .ready)
    #expect(undated.review(Snapshot(followers: people(0..<95), following: []))
        == .needsConfirmation(isFirst: false, warnings: [.olderThanCurrent]))
    // Ordinary losses do not warn.
    #expect(state.review(Snapshot(followers: people(0..<95), following: [], exportedAt: start + 201 * day)) == .ready)
}

@Test func rechecksDoneMarks() {
    let followed = people(0..<3)
    let doneDate = start + 100 * day
    func state() -> AppState {
        var state = AppState(snapshot: Snapshot(followers: [], following: followed))
        state.setMark(.done, for: ["user0_test", "user1_test"], at: doneDate)
        state.setMark(.kept, for: ["user2_test"])
        return state
    }
    // user1 is really gone; user0 is still followed.
    let still = [followed[0], followed[2]]

    var later = state()
    later.apply(Snapshot(followers: [], following: still, exportedAt: doneDate + 2 * day))
    #expect(later.history[0].reopened == ["user0_test"])
    #expect(later.accounts(marked: nil).map(\.username) == ["user0_test"])
    #expect(later.marks == ["user1_test": .done, "user2_test": .kept])

    // Exported around the time of the mark, or at an unknown time: left to the user.
    for date in [doneDate + day / 4, doneDate - day, nil] {
        var unsure = state()
        unsure.apply(Snapshot(followers: [], following: still, exportedAt: date))
        #expect(unsure.history[0].reopened.isEmpty)
        #expect(unsure.history[0].uncertain == ["user0_test"])
        #expect(unsure.marks["user0_test"] == .done)
    }

    // Without an export date, a follow later than the mark proves the order.
    var again = state()
    again.apply(Snapshot(followers: people(150..<151), following: still))
    #expect(again.history[0].reopened == ["user0_test"])
}

@Test func readsStateSavedByFirstVersion() throws {
    let json = #"{"snapshot":{"followers":[],"following":[{"username":"a_test"},{"username":"b_test"}],"importedAt":750000000},"marks":{"a_test":"done","b_test":"kept"}}"#
    let state = try JSONDecoder().decode(AppState.self, from: Data(json.utf8))
    #expect(state.marks == ["a_test": .done, "b_test": .kept])
    #expect(state.doneAt.keys.sorted() == ["a_test"])
    #expect(state.history.isEmpty)
    #expect(state.snapshot?.following.count == 2)
}

@Test func backsUpTheSavedFile() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "fb-test-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = StateStore(file: folder.appending(path: "state.json"))
    try store.backUp() // Nothing to copy yet.
    try store.save(AppState())
    try store.backUp()
    #expect(try Data(contentsOf: store.backupFile) == Data(contentsOf: store.file))
}
