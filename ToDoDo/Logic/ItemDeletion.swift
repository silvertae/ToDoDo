import Foundation
import SwiftData

/// 삭제 날짜만 기록해 휴지통으로 옮긴다. 휴지통 비우기에서만 저장소에서 제거한다.
enum ItemDeletion {
    static func moveToTrash(_ item: TodoItem, at date: Date = .now, in context: ModelContext,
                            commit: Persistence.Commit = Persistence.commit) -> Bool {
        guard item.deletedAt == nil else { return false }
        item.deletedAt = date
        if Persistence.save(context, commit: commit) { return true }
        item.deletedAt = nil
        return false
    }

    static func restore(_ items: [TodoItem], in context: ModelContext,
                        commit: Persistence.Commit = Persistence.commit) -> Bool {
        let previous = items.compactMap { item in item.deletedAt.map { (item: item, date: $0) } }
        guard !previous.isEmpty else { return false }
        for (item, _) in previous { item.deletedAt = nil }
        if Persistence.save(context, commit: commit) { return true }
        for (item, date) in previous { item.deletedAt = date }
        return false
    }

    static func emptyTrash(in context: ModelContext,
                           commit: Persistence.Commit = Persistence.commit) -> Bool {
        let all: [TodoItem]
        do {
            all = try context.fetch(FetchDescriptor<TodoItem>())
        } catch {
            NotificationCenter.default.post(name: Persistence.saveDidFail, object: nil)
            return false
        }
        let trashed = all.filter { $0.deletedAt != nil }
        guard !trashed.isEmpty else { return true }
        // 먼저 기존 편집을 저장해 비우기 실패 시 rollback의 범위를 이 작업으로 한정한다.
        if context.hasChanges && !Persistence.save(context, commit: commit) { return false }

        let retainedTagIDs = Set(all.lazy.filter { $0.deletedAt == nil }
            .flatMap { $0.tags ?? [] }.map(\.persistentModelID))
        let orphanTags = Set(trashed.flatMap { $0.tags ?? [] })
            .filter { !retainedTagIDs.contains($0.persistentModelID) }

        for item in trashed { context.delete(item) }
        for tag in orphanTags { context.delete(tag) }

        if Persistence.save(context, commit: commit) { return true }
        context.rollback()
        return false
    }
}
