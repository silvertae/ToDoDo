import Foundation
import SwiftData

/// 다가오는 일 화면에 표시할 예정일과 마감일을 날짜별로 모은다.
struct UpcomingAgenda {
    struct Entry {
        let item: TodoItem
        let isScheduled: Bool
        let isDeadline: Bool
    }

    struct Day: Identifiable {
        let date: Date
        let entries: [Entry]

        var id: Date { date }
        var items: [TodoItem] { entries.map(\.item) }
    }

    struct Month: Identifiable {
        let date: Date
        let days: [Day]

        var id: Date { date }
    }

    let days: [Day]
    let nearDays: [Day]
    let futureMonths: [Month]
    private let calendar: Calendar

    var countsByDay: [Date: Int] {
        Dictionary(uniqueKeysWithValues: days.map { ($0.date, $0.entries.count) })
    }

    init(items: [TodoItem], today: Date, calendar: Calendar) {
        self.calendar = calendar
        let todayStart = calendar.startOfDay(for: today)
        var byDay: [Date: [TodoItem]] = [:]
        for item in items where item.deletedAt == nil && !item.isCompleted {
            let scheduled = item.isSomeday ? nil : item.whenDate.map { calendar.startOfDay(for: $0) }
            let deadline = item.deadline.map { calendar.startOfDay(for: $0) }
            if let scheduled, scheduled > todayStart {
                byDay[scheduled, default: []].append(item)
            }
            if let deadline, deadline > todayStart, deadline != scheduled {
                byDay[deadline, default: []].append(item)
            }
        }

        days = byDay.keys.sorted().map { date in
            // 기존 정렬에서 순위가 같은 할 일은 입력 순서와 상관없이 같은 위치에 표시한다.
            let byID = byDay[date, default: []].sorted { $0.persistentModelID < $1.persistentModelID }
            let ordered = TodoSort.sorted(byID) { .upcoming(date, pinned: $0.isPinned) }
            return Day(date: date, entries: ordered.map { item in
                Entry(item: item,
                      isScheduled: !item.isSomeday && (item.whenDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false),
                      isDeadline: item.deadline.map { calendar.isDate($0, inSameDayAs: date) } ?? false)
            })
        }

        let nearEnd = calendar.date(byAdding: .day, value: 7, to: todayStart) ?? todayStart
        nearDays = days.filter { $0.date <= nearEnd }
        let byMonth = Dictionary(grouping: days.filter { $0.date > nearEnd }) {
            MonthGrid.startOfMonth($0.date, calendar: calendar)
        }
        futureMonths = byMonth.keys.sorted().map { Month(date: $0, days: byMonth[$0, default: []]) }
    }

    func day(on date: Date) -> Day? {
        let start = calendar.startOfDay(for: date)
        return days.first { $0.date == start }
    }
}
