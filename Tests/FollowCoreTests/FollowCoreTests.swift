import Foundation
import Testing
@testable import FollowCore

// All usernames are fictional.
private let followers1 = #"[{"title":"","media_list_data":[],"string_list_data":[{"href":"https://www.instagram.com/alice_test","value":"alice_test","timestamp":1700000000}]}]"#
private let followers2 = #"[{"title":"","string_list_data":[{"href":"https://www.instagram.com/bob_test","value":"Bob_Test","timestamp":1700000001}]}]"#
// One entry per known username location: value, title, href only.
private let following = #"{"relationships_following":[{"title":"","string_list_data":[{"value":"alice_test","timestamp":1700000000}]},{"title":"bob_test","string_list_data":[{"href":"https://www.instagram.com/_u/bob_test","timestamp":1700000000}]},{"title":"carol_test","string_list_data":[{"timestamp":1700000002}]},{"title":"","string_list_data":[{"href":"https://www.instagram.com/_u/dave_test","timestamp":0}]}]}"#

private func withExport(_ files: [String: String], _ body: (URL) throws -> Void) throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "fb-test-\(UUID().uuidString)")
    let dir = root.appending(path: "export/connections/followers_and_following")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    for (name, content) in files {
        try Data(content.utf8).write(to: dir.appending(path: name))
    }
    try body(root.appending(path: "export"))
}

private func zip(_ folder: URL) throws -> URL {
    let output = folder.deletingLastPathComponent().appending(path: "export.zip")
    let process = Process()
    process.executableURL = URL(filePath: "/usr/bin/ditto")
    process.arguments = ["-c", "-k", folder.path, output.path]
    try process.run()
    process.waitUntilExit()
    return output
}

private let valid = [
    "followers_1.json": followers1, "followers_2.json": followers2, "following.json": following,
    "following_hashtags.json": "{}", "recently_unfollowed_profiles.json": "{}",
]

@Test func findsAccountsFromFolderAndZip() throws {
    try withExport(valid) { folder in
        for url in [folder, try zip(folder)] {
            let snapshot = try ExportParser.load(url)
            #expect(snapshot.followers.count == 2)
            #expect(snapshot.notFollowingBack.map(\.username) == ["carol_test", "dave_test"])
            #expect(snapshot.notFollowingBack[0].followedAt == Date(timeIntervalSince1970: 1_700_000_002))
            #expect(snapshot.notFollowingBack[1].followedAt == nil)
        }
    }
}

@Test func reportsBadExports() throws {
    try withExport(["following.html": "", "followers_1.html": ""]) { folder in
        #expect(throws: ImportError.htmlExport) { try ExportParser.load(folder) }
    }
    try withExport(["following.json": following]) { folder in
        #expect(throws: ImportError.missingFollowers) { try ExportParser.load(folder) }
        #expect(throws: ImportError.missingFollowers) { try ExportParser.load(zip(folder)) }
    }
    try withExport(["followers_1.json": followers1]) { folder in
        #expect(throws: ImportError.missingFollowing) { try ExportParser.load(folder) }
    }
    try withExport(["followers_1.json": #"{"other":1}"#, "following.json": following]) { folder in
        #expect(throws: ImportError.unreadable("followers_1.json")) { try ExportParser.load(folder) }
    }
    try withExport(["fake.zip": "not a zip"]) { folder in
        let file = folder.appending(path: "connections/followers_and_following/fake.zip")
        #expect(throws: ImportError.unzipFailed) { try ExportParser.load(file) }
    }
}

@Test func marksSplitTheListAndPersist() throws {
    try withExport(valid) { folder in
        var state = AppState(snapshot: try ExportParser.load(folder))
        state.setMark(.kept, for: ["carol_test"])
        #expect(state.accounts(marked: nil).map(\.username) == ["dave_test"])
        #expect(state.accounts(marked: .kept).map(\.username) == ["carol_test"])

        let store = StateStore(file: folder.appending(path: "sub/state.json"))
        #expect(try store.load() == AppState())
        try store.save(state)
        #expect(try store.load() == state)
    }
}
