import Foundation
import SwiftData

/// 할 일 끌어다 놓기에서 주고받는 문자열. 영구 식별자를 JSON으로 바꿔 담는다. (GroupDrag와 같은 방식)
enum ItemDrag {
    private static let prefix = "todo-item:"

    static func payload(for item: TodoItem) -> String {
        guard let data = try? JSONEncoder().encode(item.persistentModelID),
              let json = String(data: data, encoding: .utf8)
        else { return "" }
        return prefix + json
    }

    /// 문자열을 다시 식별자로 푼다. 우리 앱의 할 일 끌기가 아니면 nil.
    static func id(from payload: String) -> PersistentIdentifier? {
        guard payload.hasPrefix(prefix) else { return nil }
        let data = Data(payload.dropFirst(prefix.count).utf8)
        return try? JSONDecoder().decode(PersistentIdentifier.self, from: data)
    }
}
