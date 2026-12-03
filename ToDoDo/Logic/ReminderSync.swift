import Foundation

/// 이미 예약된 알림을 비교용 값으로 옮긴 것.
/// (UserNotifications 타입을 Logic에 들이지 않으려고 필요한 값만 담는다)
struct ScheduledReminder: Equatable {
    let id: String
    let title: String
    let body: String
    let fire: DateComponents   // [.year, .month, .day, .hour, .minute]
}

/// 마감 알림 동기화 규칙: 지금 예약된 것과 계획을 비교해 바뀐 것만 고른다.
/// 전부 지우고 다시 등록하면 중간에 끊겼을 때 알림 일부가 사라지므로 차이만 반영한다.
enum ReminderSync {
    /// remove: 지울 id(우리 접두어이고 계획에 없는 것). add: 새로 넣거나 내용·시각이 바뀐 것.
    /// 바뀐 것은 같은 id로 add하면 시스템이 바꿔 끼우므로 remove에 넣지 않는다.
    static func diff(planned: [DeadlineReminder], scheduled: [ScheduledReminder],
                     calendar: Calendar) -> (remove: [String], add: [DeadlineReminder]) {
        let ours = scheduled.filter { $0.id.hasPrefix(DeadlineReminders.idPrefix) }
        let plannedIDs = Set(planned.map(\.id))
        let remove = ours.map(\.id).filter { !plannedIDs.contains($0) }

        // id → 예약된 알림. uniquingKeysWith: 같은 id가 둘이면 앞의 것을 쓴다(실제로는 id가 겹치지 않는다).
        let current = Dictionary(ours.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let add = planned.filter { reminder in
            guard let old = current[reminder.id] else { return true }
            return old.title != reminder.title
                || old.body != reminder.body
                || trimmed(old.fire) != fireComponents(for: reminder, calendar: calendar)
        }
        return (remove, add)
    }

    /// 알림을 울릴 달력 성분(연·월·일·시·분). 예약할 때와 비교할 때 같은 값을 쓴다.
    static func fireComponents(for reminder: DeadlineReminder, calendar: Calendar) -> DateComponents {
        trimmed(calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate))
    }

    /// 다섯 성분만 남긴다. 시스템이 달력·시간대 같은 값을 덧붙여 돌려줘도 비교가 어긋나지 않게.
    private static func trimmed(_ c: DateComponents) -> DateComponents {
        DateComponents(year: c.year, month: c.month, day: c.day, hour: c.hour, minute: c.minute)
    }
}
