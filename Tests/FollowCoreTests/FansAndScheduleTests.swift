import Foundation
import Testing
@testable import FollowCore

// All usernames are fictional.
private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

@Test func listsFans() {
    let snapshot = Snapshot(
        followers: [Account(username: "both_test"), Account(username: "fan_test")],
        following: [Account(username: "both_test"), Account(username: "other_test")])
    #expect(snapshot.fans.map(\.username) == ["fan_test"])
}

@Test func followerCurveIsSortedByExportDate() {
    var state = AppState()
    let people = ["a_test", "b_test", "c_test"].map { Account(username: $0) }
    state.apply(Snapshot(followers: Array(people.prefix(2)), following: [], exportedAt: date(2026, 2, 1)))
    // An older export imported afterwards goes first.
    state.apply(Snapshot(followers: Array(people.prefix(1)), following: [], exportedAt: date(2026, 1, 1)))
    state.apply(Snapshot(followers: people, following: [], importedAt: date(2026, 3, 1)))
    #expect(state.followerCurve.map(\.count) == [1, 2, 3])
}

@Test func schedulesMonthlyReminders() {
    // End of month: no drift, and the hour stays the same across the clock change.
    let dates = ExportSchedule.reminders(
        after: date(2026, 1, 31), now: date(2026, 1, 31), count: 3, calendar: calendar)
    #expect(dates == [date(2026, 2, 28, 10), date(2026, 3, 31, 10), date(2026, 4, 30, 10)])
    // Old export: past dates are skipped.
    let late = ExportSchedule.reminders(
        after: date(2026, 1, 15), now: date(2026, 6, 20), count: 2, calendar: calendar)
    #expect(late == [date(2026, 7, 15, 10), date(2026, 8, 15, 10)])
}

@Test func exportIsDueAfterAMonth() {
    #expect(!ExportSchedule.isDue(lastExport: date(2026, 1, 15), now: date(2026, 2, 14), calendar: calendar))
    #expect(ExportSchedule.isDue(lastExport: date(2026, 1, 15), now: date(2026, 2, 15), calendar: calendar))
}
