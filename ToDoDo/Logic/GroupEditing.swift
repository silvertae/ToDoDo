import Foundation
import SwiftData

/// 그룹 만들기·이름 바꾸기·삭제 규칙.
enum GroupEditing {
    /// 새 그룹: 맨 뒤 순서, 안 쓰는 첫 색(다 쓰면 돌아가며).
    @discardableResult
    static func makeGroup(existing: [TodoGroup], in context: ModelContext) -> TodoGroup {
        let group = TodoGroup()
        group.name = "새 그룹"
        group.order = (existing.map(\.order).max() ?? -1) + 1
        let used = Set(existing.map(\.color))
        let all = GroupColor.allCases
        group.color = all.first { !used.contains($0) } ?? all[existing.count % all.count]
        context.insert(group)
        return group
    }

    /// 공백뿐인 이름은 무시하고, 아니면 앞뒤 공백을 뺀 이름으로 바꾼다.
    static func rename(_ group: TodoGroup, to raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        group.name = trimmed
    }

    /// 그룹만 지운다. 할 일은 남고 미분류가 된다(.nullify).
    static func delete(_ group: TodoGroup, in context: ModelContext) {
        for item in group.items ?? [] { item.manualOrder = nil }
        context.delete(group)
    }
}
