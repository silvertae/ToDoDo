import SwiftData

@Model
final class TodoProject {
    var name: String = ""
    var group: TodoGroup?

    // 프로젝트를 지워도 할 일과 그 그룹은 남는다.
    @Relationship(deleteRule: .nullify, inverse: \TodoItem.project)
    var items: [TodoItem]? = []

    init() {}
}
