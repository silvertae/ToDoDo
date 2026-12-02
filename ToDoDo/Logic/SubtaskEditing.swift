import Foundation
import SwiftData

enum SubtaskEditing {
    /// 공백뿐이면 nil. 아니면 맨 뒤 순서로 추가한다.
    @discardableResult
    static func add(title raw: String, to item: TodoItem, in context: ModelContext) -> Subtask? {
        let title = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let maxOrder = (item.subtasks ?? []).map(\.order).max()
        let sub = Subtask()
        sub.title = title
        sub.order = (maxOrder ?? -1) + 1
        context.insert(sub)
        sub.item = item
        return sub
    }

    /// 이름을 비우면 삭제, 아니면 앞뒤 공백을 뺀 이름으로 바꾼다.
    static func rename(_ subtask: Subtask, to raw: String, in context: ModelContext) {
        let title = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty {
            context.delete(subtask)
        } else {
            subtask.title = title
        }
    }
}
