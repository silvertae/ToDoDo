import Foundation
import SwiftData

/// 카드 안의 한 구역. title이 nil이면 구역 라벨 없이 줄만 그린다.
struct TaskListSection: Identifiable {
    let id: String
    let title: String?
    let items: [TodoItem]
}

/// 사이드바 선택에 맞는 목록 구역을 만든다. 화면과 키보드 이동이 같은 순서를 쓰도록 한곳에 둔다.
enum TaskListSections {
    /// 빈 구역도 포함한다. 그리기에서 거른다.
    static func make(selection: SidebarSelection, items: [TodoItem], groups: [TodoGroup],
                     tags: [TodoTag], rules: ListRules, dueText: DueText) -> [TaskListSection] {
        switch selection {
        case .smart(.today):
            let all = rules.items(for: .today, from: items)
            return [
                TaskListSection(id: "pinned", title: "고정됨", items: all.filter(\.isPinned)),
                TaskListSection(id: "today", title: "오늘 할 일", items: all.filter { !$0.isPinned }),
            ]
        case .smart(.upcoming):
            return rules.upcomingSections(from: items).map { section in
                TaskListSection(id: "\(section.day.timeIntervalSince1970)",
                                title: dueText.detailWhen(section.day),
                                items: section.items)
            }
        case .smart(let list):
            return [TaskListSection(id: list.rawValue, title: nil, items: rules.items(for: list, from: items))]
        case .group(let id):
            let group = groups.first { $0.persistentModelID == id }
            // 그룹을 못 찾으면(지워진 경우) 빈 목록
            return [TaskListSection(id: "group", title: nil, items: group.map { rules.items(in: $0, from: items) } ?? [])]
        case .project(let id):
            return [TaskListSection(id: "project", title: nil, items: rules.items(inProject: id, from: items))]
        case .unclassified:
            return [TaskListSection(id: "unclassified", title: nil, items: rules.items(in: nil, from: items))]
        case .tag(let id):
            let tag = tags.first { $0.persistentModelID == id }
            return [TaskListSection(id: "tag", title: nil, items: tag.map { rules.items(tagged: $0, from: items) } ?? [])]
        }
    }

    /// 구역 순서대로 펼친 화면상의 줄 ID들
    static func visibleOrder(_ sections: [TaskListSection]) -> [PersistentIdentifier] {
        var seen: Set<PersistentIdentifier> = []
        return sections.flatMap(\.items).map(\.persistentModelID).filter { seen.insert($0).inserted }
    }
}
