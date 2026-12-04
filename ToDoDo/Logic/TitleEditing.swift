import Foundation

/// 할 일 제목을 그 자리에서 고치는 규칙. 저장은 부르는 쪽(AppState)이 한다.
enum TitleEditing {
    /// 앞뒤 공백을 자른 제목으로 바꾼다. 비었거나 그대로면 바꾸지 않고 false.
    @discardableResult
    static func rename(_ item: TodoItem, to raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != item.title else { return false }
        item.title = trimmed
        return true
    }
}
