import Foundation
import SwiftData

/// 하위 할 일 하나의 값.
struct SubtaskSnapshot: Equatable {
    var title: String
    var isDone: Bool
    var order: Int
}

/// 지운 할 일을 되살리기 위해 값만 떠 둔 것. 모델 객체는 담지 않는다(지워지면 쓸 수 없으므로).
/// Equatable: 되돌리기 알림(UndoToast)끼리 == 로 비교할 수 있게 한다.
struct ItemSnapshot: Equatable {
    var title: String
    var notes: String
    var whenDate: Date?
    var deadline: Date?
    var priorityRaw: Int
    var isPinned: Bool
    var createdAt: Date
    var completedAt: Date?
    var groupID: PersistentIdentifier?
    var tagNames: [String]
    var subtasks: [SubtaskSnapshot]

    init(of item: TodoItem) {
        title = item.title
        notes = item.notes
        whenDate = item.whenDate
        deadline = item.deadline
        priorityRaw = item.priorityRaw
        isPinned = item.isPinned
        createdAt = item.createdAt
        completedAt = item.completedAt
        groupID = item.group?.persistentModelID
        tagNames = item.sortedTags.map(\.name)
        subtasks = item.sortedSubtasks.map {
            SubtaskSnapshot(title: $0.title, isDone: $0.isDone, order: $0.order)
        }
    }
}

/// 할 일 삭제와 되살리기.
enum ItemDeletion {
    /// 스냅숏을 뜬 뒤 할 일을 지우고 저장한다.
    /// 하위 할 일은 cascade로 함께 지워지고, 이 할 일만 쓰던 태그도 지운다.
    /// 저장이 실패하면 nil(이때도 컨텍스트에서는 지워진 상태 — 다음 저장이 성공하면 함께 저장된다).
    /// commit: 저장 동작. 테스트에서 실패를 흉내 내려고 바꿔 끼운다.
    @discardableResult
    static func delete(_ item: TodoItem, in context: ModelContext,
                       commit: Persistence.Commit = Persistence.commit) -> ItemSnapshot? {
        let snapshot = ItemSnapshot(of: item)
        // 역관계 배열(tag.items)은 갱신 전일 수 있어 믿지 않고, 할 일 전체를 읽어 이 할 일을 뺀 채 센다.
        let others = ((try? context.fetch(FetchDescriptor<TodoItem>())) ?? []).filter { $0 !== item }
        let orphanTags = (item.tags ?? []).filter { tag in
            !others.contains { ($0.tags ?? []).contains { $0 === tag } }
        }
        context.delete(item)
        for tag in orphanTags {
            context.delete(tag)
        }
        guard Persistence.save(context, commit: commit) else { return nil }
        return snapshot
    }

    /// 스냅숏으로 새 할 일을 만들고 저장한 뒤 돌려준다.
    /// 그룹은 `groups`에서 ID로 찾고, 없으면(그새 지워졌으면) 미분류다.
    @discardableResult
    static func restore(_ snapshot: ItemSnapshot, groups: [TodoGroup], in context: ModelContext,
                        commit: Persistence.Commit = Persistence.commit) -> TodoItem {
        let item = TodoItem()
        context.insert(item)
        item.title = snapshot.title
        item.notes = snapshot.notes
        item.whenDate = snapshot.whenDate
        item.deadline = snapshot.deadline
        item.priorityRaw = snapshot.priorityRaw
        item.isPinned = snapshot.isPinned
        item.createdAt = snapshot.createdAt
        item.completedAt = snapshot.completedAt
        if let groupID = snapshot.groupID {
            item.group = groups.first { $0.persistentModelID == groupID }
        }
        for name in snapshot.tagNames {
            // 매번 저장소에서 새로 읽는다. 앞에서 새로 만든 태그도 목록에 들어와 중복을 막는다.
            let existing = (try? context.fetch(FetchDescriptor<TodoTag>())) ?? []
            TagEditing.addTag(named: name, to: item, existing: existing, in: context)
        }
        // SubtaskEditing.add는 순서를 새로 매기므로, 같은 순서·완료를 그대로 넣으려고 직접 만든다.
        for sub in snapshot.subtasks {
            let subtask = Subtask()
            subtask.title = sub.title
            subtask.isDone = sub.isDone
            subtask.order = sub.order
            context.insert(subtask)
            subtask.item = item
        }
        // 실패하면 Persistence가 알림을 보내 토스트가 뜬다. 되살린 할 일은 컨텍스트에 남는다.
        Persistence.save(context, commit: commit)
        return item
    }
}
