import Foundation

/// 목록의 기본 정렬: 고정 먼저 → 마감 이른 순(없으면 뒤) → 중요도 높은 순 → 만든 시각 이른 순
enum TodoSort {
    static func sorted(_ items: [TodoItem]) -> [TodoItem] {
        items.sorted { precedes($0, $1) }
    }

    static func inGroup(_ items: [TodoItem]) -> [TodoItem] {
        items.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            switch (a.manualOrder, b.manualOrder) {
            case let (x?, y?) where x != y: return x < y
            case (.some, .none): return true
            case (.none, .some): return false
            default: return precedes(a, b)
            }
        }
    }

    private static func precedes(_ a: TodoItem, _ b: TodoItem) -> Bool {
        if a.isPinned != b.isPinned { return a.isPinned }
        switch (a.deadline, b.deadline) {
        case let (x?, y?) where x != y: return x < y
        case (.some, .none): return true
        case (.none, .some): return false
        default: break
        }
        if a.priorityRaw != b.priorityRaw { return a.priorityRaw > b.priorityRaw }
        return a.createdAt < b.createdAt
    }
}
