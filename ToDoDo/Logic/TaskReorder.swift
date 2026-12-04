import Foundation
import SwiftData

enum TaskReorder {
    enum Placement: Hashable {
        case before, after
    }

    static func supports(_ selection: SidebarSelection) -> Bool {
        switch selection {
        case .group, .unclassified: return true
        default: return false
        }
    }

    static func active(_ item: TodoItem) -> Bool {
        !item.isCompleted && item.deletedAt == nil && !item.isDeleted
    }

    @discardableResult
    static func move(_ sourceID: PersistentIdentifier, relativeTo targetID: PersistentIdentifier,
                     placement: Placement, in selection: SidebarSelection, context: ModelContext,
                     commit: Persistence.Commit = Persistence.commit) -> Bool {
        guard sourceID != targetID else { return false }

        let groupID: PersistentIdentifier?
        switch selection {
        case .group(let id): groupID = id
        case .unclassified: groupID = nil
        default: return false
        }

        let descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.group?.persistentModelID == groupID })
        guard let items = try? context.fetch(descriptor),
              let source = items.first(where: { $0.persistentModelID == sourceID }),
              let target = items.first(where: { $0.persistentModelID == targetID }),
              active(source), active(target), source.isPinned == target.isPinned else { return false }

        let partition = TodoSort.inGroup(items.filter { !$0.isDeleted && $0.isPinned == source.isPinned })
        let activeItems = partition.filter { active($0) }
        var reordered = activeItems.filter { $0 !== source }
        guard let targetIndex = reordered.firstIndex(where: { $0 === target }) else { return false }
        reordered.insert(source, at: placement == .before ? targetIndex : targetIndex + 1)
        guard reordered.map(\.persistentModelID) != activeItems.map(\.persistentModelID) else { return false }

        // 완료·삭제 행이 차지하던 위치를 남겨 두어 복원 시 같은 구간으로 돌아오게 한다.
        let activePositions = partition.indices.filter { active(partition[$0]) }
        var newPartition = partition
        for (position, item) in zip(activePositions, reordered) {
            newPartition[position] = item
        }
        var previousOrders: [(TodoItem, Int?)] = []
        for (order, item) in newPartition.enumerated() where item.manualOrder != order {
            previousOrders.append((item, item.manualOrder))
            item.manualOrder = order
        }
        guard Persistence.save(context, commit: commit) else {
            for (item, previous) in previousOrders { item.manualOrder = previous }
            return false
        }
        return true
    }
}
