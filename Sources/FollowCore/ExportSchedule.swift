import Foundation

/// When to ask Instagram for a new export: once a month, in the morning.
public enum ExportSchedule {
    static let hour = 10

    /// The next `count` monthly dates after the last export, skipping those already past.
    public static func reminders(
        after lastExport: Date, now: Date = .now, count: Int = 12, calendar: Calendar = .current
    ) -> [Date] {
        var dates: [Date] = []
        var month = 1
        // Counted from the last export each time, so that the 31st does not drift to the 28th.
        while dates.count < count,
              let day = calendar.date(byAdding: .month, value: month, to: lastExport),
              let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) {
            if date > now { dates.append(date) }
            month += 1
        }
        return dates
    }

    public static func isDue(
        lastExport: Date, now: Date = .now, calendar: Calendar = .current
    ) -> Bool {
        calendar.date(byAdding: .month, value: 1, to: lastExport).map { $0 <= now } ?? false
    }
}
