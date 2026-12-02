import Foundation

/// 목록 안의 기본 정렬: 고정 먼저 → 마감 이른 순(없으면 뒤) → 중요도 높은 순 → 만든 시각 이른 순
enum TodoSort {
    static func sorted(_ items: [TodoItem]) -> [TodoItem] {
        // sorted(by:)에 "a가 b보다 앞인가?"를 알려 주는 클로저를 넘긴다.
        items.sorted { a, b in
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
}
