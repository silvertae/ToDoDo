enum TaskLocation: Hashable {
    case unclassified
    case group(TodoGroup)
    case project(TodoProject)

    init(item: TodoItem) {
        if let project = item.project {
            self = .project(project)
        } else if let group = item.group {
            self = .group(group)
        } else {
            self = .unclassified
        }
    }
}
