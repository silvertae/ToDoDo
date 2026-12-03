import Foundation

/// 할 일 제목을 그 자리에서 고치는 규칙. 저장은 부르는 쪽(AppState)이 한다.
enum TitleEditing {
    /// 목록 줄의 제목을 눌렀을 때 할 일
    enum ClickAction: Equatable {
        case select        // 선택만 (지금까지처럼)
        case startEditing  // 그 자리에서 제목 편집 시작
    }

    /// Finder 이름 바꾸기처럼: 이미 선택된 줄의 제목을 한 번 더 누를 때만 편집을 시작한다.
    static func clickAction(rowIsSelected: Bool) -> ClickAction {
        rowIsSelected ? .startEditing : .select
    }

    /// 앞뒤 공백을 자른 제목으로 바꾼다. 비었거나 그대로면 바꾸지 않고 false.
    @discardableResult
    static func rename(_ item: TodoItem, to raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != item.title else { return false }
        item.title = trimmed
        return true
    }
}
