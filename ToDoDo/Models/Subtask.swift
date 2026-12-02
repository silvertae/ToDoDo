import Foundation
import SwiftData

/// 할 일 안의 하위 할 일.
@Model
final class Subtask {
    var title: String = ""
    var isDone: Bool = false
    var order: Int = 0
    var item: TodoItem?

    init() {}
}

extension Subtask: Orderable {}
