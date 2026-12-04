import Foundation
import SwiftData

/// 할 일 하나.
@Model
final class TodoItem {
    var title: String = ""
    var notes: String = ""
    var whenDate: Date?
    var isSomeday: Bool = false
    var deadline: Date?
    var priorityRaw: Int = 0
    var isPinned: Bool = false
    var group: TodoGroup?
    var project: TodoProject?
    // 태그를 지워도 할 일은 남는다. 역관계는 이쪽에서만 선언한다.
    @Relationship(deleteRule: .nullify, inverse: \TodoTag.items)
    var tags: [TodoTag]? = []
    // 할 일을 지우면 하위 할 일도 같이 지운다.
    @Relationship(deleteRule: .cascade, inverse: \Subtask.item)
    var subtasks: [Subtask]? = []
    var deletedAt: Date?
    var completedAt: Date?
    var manualOrder: Int?
    var listOrders: Data?
    var createdAt: Date = Date()

    init() {}

    /// enum <-> 저장용 Int 변환
    var priority: Priority {
        get { Priority(rawValue: priorityRaw) ?? .none }
        set { priorityRaw = newValue.rawValue }
    }

    var isCompleted: Bool { completedAt != nil }

    var effectiveGroup: TodoGroup? {
        if let project { return project.group }
        return group
    }

    /// 제목이 비었거나 공백뿐이면 "제목 없음"
    var hasTitle: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var displayTitle: String {
        hasTitle ? title : "제목 없음"
    }

    var sortedSubtasks: [Subtask] {
        (subtasks ?? []).sorted { $0.order < $1.order }
    }

    /// 튜플 반환: (완료 개수, 전체 개수)
    var subtaskProgress: (done: Int, total: Int) {
        let all = subtasks ?? []
        return (all.filter(\.isDone).count, all.count)
    }

    var sortedTags: [TodoTag] {
        (tags ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
