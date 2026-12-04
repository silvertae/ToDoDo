import Foundation

/// 예약할 알림 하나 (날짜별로 하나).
struct DeadlineReminder: Equatable {
    let id: String        // "deadline-2026-12-04"
    let fireDate: Date    // 마감일의 설정 시각(시·분)
    let title: String     // "오늘 마감"
    let body: String      // "A" / "A, B" / "A, B 외 N개"
}

/// 마감 알림 계획: 어떤 알림을 언제 보낼지만 계산한다. (실제 예약은 다른 곳에서)
enum DeadlineReminders {
    static let idPrefix = "deadline-"
    static let minutesKey = "deadlineReminderMinutes"
    static let defaultMinutes = 540   // 오전 9시
    static let maxCount = 60          // 가까운 날짜부터 이만큼만

    static func plan(items: [TodoItem], now: Date, minutes: Int, calendar: Calendar) -> [DeadlineReminder] {
        // 미완료·마감 있는 것만 날짜(0시)별로 묶는다. Dictionary(grouping:)은 JS의 groupBy와 비슷하다.
        let pending = items.filter { $0.deletedAt == nil && !$0.isCompleted && $0.deadline != nil }
        let byDay = Dictionary(grouping: pending) { calendar.startOfDay(for: $0.deadline!) }

        var reminders: [DeadlineReminder] = []
        for (dayStart, group) in byDay {
            guard let fireDate = time(minutes, on: dayStart, calendar: calendar),
                  fireDate > now else { continue }
            reminders.append(DeadlineReminder(
                id: idPrefix + dateString(dayStart, calendar: calendar),
                fireDate: fireDate,
                title: "오늘 마감",
                body: body(for: group)
            ))
        }
        reminders.sort { $0.fireDate < $1.fireDate }
        return Array(reminders.prefix(maxCount))
    }

    /// 설정 화면 DatePicker용: 분 → 그날의 시각
    static func date(fromMinutes minutes: Int, on day: Date, calendar: Calendar) -> Date {
        time(minutes, on: day, calendar: calendar) ?? day
    }

    /// 그날의 "minutes분 = 시·분" 시각. 0시에 분을 더하지 않는 이유: 서머타임 전환일은 하루가 23·25시간이라
    /// 9시(540분)가 8시나 10시가 된다. bySettingHour는 그날의 시계 시각을 맞춘다.
    /// 그 시각이 없는 날(봄 전환일 2:30)은 다음에 있는 시각(3:00)을 준다.
    private static func time(_ minutes: Int, on day: Date, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0,
                      of: calendar.startOfDay(for: day))
    }

    /// 설정 화면 DatePicker용: 시각 → 0시부터의 분
    static func minutes(from date: Date, calendar: Calendar) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private static func body(for group: [TodoItem]) -> String {
        let titles = TodoSort.sorted(group).map(\.displayTitle)
        if titles.count <= 2 { return titles.joined(separator: ", ") }
        return titles.prefix(2).joined(separator: ", ") + " 외 \(titles.count - 2)개"
    }

    private static func dateString(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
