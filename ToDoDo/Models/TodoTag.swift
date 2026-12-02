import Foundation
import SwiftData

/// 태그. (Swift 표준 이름과 겹치지 않도록 TodoTag)
@Model
final class TodoTag {
    var name: String = ""
    var items: [TodoItem]? = []

    init() {}
}
