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
        return isDueToday(item)
    }

    private func isDueToday(_ item: TodoItem) -> Bool {
        scheduleDates(for: item).contains { date in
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
        scheduleDates(for: item)
            .compactMap { $0.map { calendar.startOfDay(for: $0) } }
            .filter { $0 > startOfToday }
            .min()
    }

    private func scheduleDates(for item: TodoItem) -> [Date?] {
        [item.isSomeday ? nil : item.whenDate, item.deadline]
    }

    func items(for list: SmartList, from all: [TodoItem]) -> [TodoItem] {
        switch list {
        case .today:
            return TodoSort.sorted(all.filter(isInToday)) { .today(pinned: $0.isPinned) }
        case .upcoming:
            return upcomingSections(from: all).flatMap(\.items)
        case .someday:
            return TodoSort.sorted(all.filter { isActive($0) && $0.isSomeday }) { .someday(pinned: $0.isPinned) }
        case .pinned:
            return TodoSort.sorted(all.filter { $0.deletedAt == nil && $0.isPinned && !$0.isCompleted }) { _ in .pinned }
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
            (day: day, items: TodoSort.sorted(grouped[day] ?? []) { .upcoming(day, pinned: $0.isPinned) })
        }
    }

    /// 미완료만. group이 nil이면 미분류
    func items(in group: TodoGroup?, from all: [TodoItem]) -> [TodoItem] {
        TodoSort.inGroup(all.filter { matches($0, group: group) })
    }

    func items(inProject id: PersistentIdentifier, from all: [TodoItem]) -> [TodoItem] {
        TodoSort.sorted(all.filter { isActive($0) && $0.project?.persistentModelID == id }) {
            .project(id, pinned: $0.isPinned)
        }
    }

    func count(inProject id: PersistentIdentifier, from all: [TodoItem]) -> Int {
        all.filter { isActive($0) && $0.project?.persistentModelID == id }.count
    }

    /// 미완료만
    func items(tagged tag: TodoTag, from all: [TodoItem]) -> [TodoItem] {
        TodoSort.sorted(all.filter { matches($0, tag: tag) }) { .tag(tag.persistentModelID, pinned: $0.isPinned) }
    }

    /// 완료하거나 휴지통에 넣은 행도 목록으로 돌아올 때 기존 순서를 사용할 수 있게 같은 구역으로 분류한다.
    func reorderScope(for item: TodoItem, in selection: SidebarSelection, upcomingDay: Date? = nil) -> TaskListOrder? {
        switch selection {
        case .group(let id):
            return item.effectiveGroup?.persistentModelID == id ? .group : nil
        case .project(let id):
            return item.project?.persistentModelID == id ? .project(id, pinned: item.isPinned) : nil
        case .unclassified:
            return item.project == nil && item.group == nil ? .group : nil
        case .smart(.today):
            return isDueToday(item) ? .today(pinned: item.isPinned) : nil
        case .smart(.upcoming):
            if let upcomingDay {
                let day = calendar.startOfDay(for: upcomingDay)
                guard day > startOfToday, scheduleDates(for: item).contains(where: { date in
                    date.map { calendar.isDate($0, inSameDayAs: day) } ?? false
                }) else { return nil }
                return .upcoming(day, pinned: item.isPinned)
            }
            guard !isDueToday(item), let day = self.upcomingDay(item) else { return nil }
            return .upcoming(day, pinned: item.isPinned)
        case .smart(.someday):
            return item.isSomeday ? .someday(pinned: item.isPinned) : nil
        case .smart(.pinned):
            return item.isPinned ? .pinned : nil
        case .tag(let id):
            return (item.tags ?? []).contains { $0.persistentModelID == id } ? .tag(id, pinned: item.isPinned) : nil
        case .smart(.logbook), .smart(.trash):
            return nil
        }
    }

    // 다가오는 일 달력에 여러 번 나오는 할 일도 사이드바에서는 한 번만 센다.
    func count(for list: SmartList, from all: [TodoItem]) -> Int {
        switch list {
        case .today: return all.filter(isInToday).count
        case .upcoming: return all.filter { isActive($0) && upcomingDay($0) != nil }.count
        case .someday: return all.filter { isActive($0) && $0.isSomeday }.count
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
        guard isActive(item) else { return false }
        guard let group else { return item.project == nil && item.group == nil }
        return item.effectiveGroup?.persistentModelID == group.persistentModelID
    }

    private func matches(_ item: TodoItem, tag: TodoTag) -> Bool {
        item.deletedAt == nil && !item.isCompleted && (item.tags ?? []).contains { $0.persistentModelID == tag.persistentModelID }
    }

    private func isActive(_ item: TodoItem) -> Bool {
        item.deletedAt == nil && !item.isCompleted
    }
}
