import Foundation
import SwiftData

/// 초기 출시 저장소의 모델 구조. 이후 버전의 모델과 함께 바꾸지 않는다.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [TodoGroup.self, TodoItem.self, Subtask.self, TodoTag.self]
    }
}

extension SchemaV1 {
    @Model
    final class TodoGroup {
        var name: String = ""
        var colorRaw: String = GroupColor.lavender.rawValue
        var order: Int = 0
        @Relationship(deleteRule: .nullify, inverse: \TodoItem.group)
        var items: [TodoItem]? = []

        init() {}
    }

    @Model
    final class TodoItem {
        var title: String = ""
        var notes: String = ""
        var whenDate: Date?
        var deadline: Date?
        var priorityRaw: Int = 0
        var isPinned: Bool = false
        var group: TodoGroup?   // nil이면 미분류
        // 태그를 지워도 할 일은 남는다. 역관계는 이쪽에서만 선언한다.
        @Relationship(deleteRule: .nullify, inverse: \TodoTag.items)
        var tags: [TodoTag]? = []
        // 할 일을 지우면 하위 할 일도 같이 지운다.
        @Relationship(deleteRule: .cascade, inverse: \Subtask.item)
        var subtasks: [Subtask]? = []
        var completedAt: Date?
        var createdAt: Date = Date()

        init() {}
    }

    @Model
    final class Subtask {
        var title: String = ""
        var isDone: Bool = false
        var order: Int = 0
        var item: TodoItem?

        init() {}
    }

    @Model
    final class TodoTag {
        var name: String = ""
        var items: [TodoItem]? = []

        init() {}
    }
}
