import Foundation
import SwiftData

enum ProjectEditing {
    static func update(_ project: TodoProject, name: String, group: TodoGroup?) {
        project.name = name
        guard project.group !== group else { return }
        project.group = group
        for item in project.items ?? [] {
            item.group = group
            item.manualOrder = nil
        }
    }

    static func save(_ existing: TodoProject?, name: String, group: TodoGroup?, in context: ModelContext,
                     commit: Persistence.Commit = Persistence.commit) -> TodoProject? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let project = existing ?? TodoProject()
        if existing == nil { context.insert(project) }
        let previousName = project.name
        let previousGroup = project.group
        let previousOrders = (project.items ?? []).map { ($0, $0.manualOrder) }

        update(project, name: name, group: group)
        if Persistence.save(context, commit: commit) { return project }
        if existing == nil {
            context.delete(project)
        } else {
            update(project, name: previousName, group: previousGroup)
            for (item, order) in previousOrders { item.manualOrder = order }
        }
        return nil
    }

    static func delete(_ project: TodoProject, in context: ModelContext,
                       commit: Persistence.Commit = Persistence.commit) -> Bool {
        // 실패 시 기존 편집까지 되돌리지 않도록 이번 삭제 전에 저장한다.
        if context.hasChanges && !Persistence.save(context, commit: commit) { return false }
        context.delete(project)
        if Persistence.save(context, commit: commit) { return true }
        context.rollback()
        return false
    }
}
