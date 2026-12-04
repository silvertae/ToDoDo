import Foundation
import SwiftData

enum SchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(4, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [TodoGroup.self, TodoItem.self, Subtask.self, TodoTag.self]
    }
}

// V4 저장소를 읽기 위한 모델 정의.
extension SchemaV4 {
    @Model
    final class TodoGroup {
        var name: String = ""
        var colorRaw: String = GroupColor.lavender.rawValue
        var order: Int = 0

        // 그룹을 지우면 할 일은 남고 group만 nil(미분류)이 된다.
        // 역관계(inverse)는 한쪽(여기)에서만 선언한다.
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
        var deletedAt: Date?
        var completedAt: Date?
        var manualOrder: Int?
        var listOrders: Data?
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
