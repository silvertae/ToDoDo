import SwiftData

enum SchemaV5: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(5, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [TodoGroup.self, TodoItem.self, Subtask.self, TodoTag.self, TodoProject.self]
    }
}
