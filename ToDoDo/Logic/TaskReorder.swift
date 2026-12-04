import Foundation
import SwiftData

enum TaskReorder {
    enum Placement: Hashable {
        case before, after
    }

    static func supports(_ selection: SidebarSelection) -> Bool {
        switch selection {
        case .smart(.logbook), .smart(.trash): return false
        default: return true
        }
    }

    static func active(_ item: TodoItem) -> Bool {
        !item.isCompleted && item.deletedAt == nil && !item.isDeleted
    }

    @discardableResult
    static func move(_ sourceID: PersistentIdentifier, relativeTo targetID: PersistentIdentifier,
                     placement: Placement, in selection: SidebarSelection, upcomingDay: Date? = nil,
                     rules: ListRules = ListRules(today: .now, calendar: .current), context: ModelContext,
                     commit: Persistence.Commit = Persistence.commit) -> Bool {
        guard sourceID != targetID else { return false }

        func scope(for item: TodoItem) -> TaskListOrder? {
            rules.reorderScope(for: item, in: selection, upcomingDay: upcomingDay)
        }

        guard let items = try? context.fetch(FetchDescriptor<TodoItem>()),
              let source = items.first(where: { $0.persistentModelID == sourceID }),
              let target = items.first(where: { $0.persistentModelID == targetID }),
              active(source), active(target), source.isPinned == target.isPinned,
              let order = scope(for: source), scope(for: target) == order else { return false }

        let matching = items.filter {
            !$0.isDeleted && $0.isPinned == source.isPinned && scope(for: $0) == order
        }
        // 달력은 기본 순서가 같은 할 일을 식별자 순서로 표시한다.
        let partitionInput = upcomingDay != nil && selection == .smart(.upcoming)
            ? matching.sorted { $0.persistentModelID < $1.persistentModelID }
            : matching
        let partition = TodoSort.sorted(partitionInput) { _ in order }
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
        var previousOrders: [(TodoItem, Int?, Data?)] = []
        do {
            for (rank, item) in newPartition.enumerated() where order.rank(item) != rank {
                previousOrders.append((item, item.manualOrder, item.listOrders))
                try order.setRank(rank, on: item)
            }
            if Persistence.save(context, commit: commit) { return true }
        } catch {
            NotificationCenter.default.post(name: Persistence.saveDidFail, object: nil)
        }
        for (item, previousGroupOrder, previousListOrders) in previousOrders {
            item.manualOrder = previousGroupOrder
            item.listOrders = previousListOrders
        }
        return false
    }
}
