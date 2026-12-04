import Foundation
import SwiftData

enum SchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(4, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [TodoGroup.self, TodoItem.self, Subtask.self, TodoTag.self]
    }
}
