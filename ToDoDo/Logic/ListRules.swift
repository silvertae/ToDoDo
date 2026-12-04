import Foundation
import SwiftData  // persistentModelID(모델의 고유 식별자)를 쓰기 위해

/// 어떤 할 일이 어느 목록에 속하는지 정하는 규칙. 오늘 날짜는 밖에서 넣어 준다(테스트 가능).
struct ListRules {
    let today: Date
    let calendar: Calendar

    private var startOfToday: Date { calendar.startOfDay(for: today) }

    /// 미완료 && (When의 날 ≤ 오늘 || 마감의 날 ≤ 오늘)
    func isInToday(_ item: TodoItem) -> Bool {
        guard item.deletedAt == nil, !item.isCompleted else { return false }
        return [item.whenDate, item.deadline].contains { date in
            guard let date else { return false }
            return calendar.startOfDay(for: date) <= startOfToday
        }
    }

    /// 미완료 && 오늘 목록이 아님 && 오늘 이후의 When/마감이 있음
    func isUpcoming(_ item: TodoItem) -> Bool {
        item.deletedAt == nil && !item.isCompleted && !isInToday(item) && upcomingDay(item) != nil
    }

    /// 오늘 이후인 When·마감 중 이른 날의 startOfDay
    func upcomingDay(_ item: TodoItem) -> Date? {
        [item.whenDate, item.deadline]
            .compactMap { $0.map { calendar.startOfDay(for: $0) } }
            .filter { $0 > startOfToday }
            .min()
    }

    func items(for list: SmartList, from all: [TodoItem]) -> [TodoItem] {
        switch list {
        case .today:
            return TodoSort.sorted(all.filter(isInToday))
        case .upcoming:
            return upcomingSections(from: all).flatMap(\.items)
        case .pinned:
            return TodoSort.sorted(all.filter { $0.deletedAt == nil && $0.isPinned && !$0.isCompleted })
        case .logbook:
            return all.filter { $0.deletedAt == nil && $0.isCompleted }
                .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        case .trash:
            return all.compactMap { item in item.deletedAt.map { (item, $0) } }
                .sorted { $0.1 > $1.1 }.map { $0.0 }
        }
    }

    /// 날짜별 구역(날짜 오름차순), 구역 안은 TodoSort 규칙
    func upcomingSections(from all: [TodoItem]) -> [(day: Date, items: [TodoItem])] {
        let upcoming = all.filter(isUpcoming)
        let grouped = Dictionary(grouping: upcoming) { upcomingDay($0)! }
        return grouped.keys.sorted().map { day in
            (day: day, items: TodoSort.sorted(grouped[day] ?? []))
        }
    }

    /// 미완료만. group이 nil이면 미분류
    func items(in group: TodoGroup?, from all: [TodoItem]) -> [TodoItem] {
        TodoSort.inGroup(all.filter { matches($0, group: group) })
    }

    /// 미완료만
    func items(tagged tag: TodoTag, from all: [TodoItem]) -> [TodoItem] {
        TodoSort.sorted(all.filter { matches($0, tag: tag) })
    }

    // 개수만 필요할 때는 정렬하지 않고 걸러서 센다 (items(...).count와 같은 값)
    func count(for list: SmartList, from all: [TodoItem]) -> Int {
        switch list {
        case .today: return all.filter(isInToday).count
        case .upcoming: return all.filter(isUpcoming).count
        case .pinned: return all.filter { $0.deletedAt == nil && $0.isPinned && !$0.isCompleted }.count
        case .logbook: return all.filter { $0.deletedAt == nil && $0.isCompleted }.count
        case .trash: return all.filter { $0.deletedAt != nil }.count
        }
    }

    func count(in group: TodoGroup?, from all: [TodoItem]) -> Int {
        all.filter { matches($0, group: group) }.count
    }

    func count(tagged tag: TodoTag, from all: [TodoItem]) -> Int {
        all.filter { matches($0, tag: tag) }.count
    }

    private func matches(_ item: TodoItem, group: TodoGroup?) -> Bool {
        guard item.deletedAt == nil, !item.isCompleted else { return false }
        guard let group else { return item.group == nil }
        return item.group?.persistentModelID == group.persistentModelID
    }

    private func matches(_ item: TodoItem, tag: TodoTag) -> Bool {
        item.deletedAt == nil && !item.isCompleted && (item.tags ?? []).contains { $0.persistentModelID == tag.persistentModelID }
    }
}
