import Foundation
import SwiftData

/// 할 일을 묶는 그룹(리스트). @Model: SwiftData가 저장하는 클래스라는 표시.
@Model
final class TodoGroup {
    var name: String = ""
    var colorRaw: String = GroupColor.lavender.rawValue
    var order: Int = 0

    // 그룹을 지우면 할 일은 남고 group만 nil(미분류)이 된다.
    // 역관계(inverse)는 한쪽(여기)에서만 선언한다.
    @Relationship(deleteRule: .nullify, inverse: \TodoItem.group)
    var items: [TodoItem]? = []
    @Relationship(deleteRule: .nullify, inverse: \TodoProject.group)
    var projects: [TodoProject]? = []

    init() {}

    /// enum <-> 저장용 문자열 변환 (알 수 없는 값이면 라벤더)
    var color: GroupColor {
        get { GroupColor(rawValue: colorRaw) ?? .lavender }
        set { colorRaw = newValue.rawValue }
    }
}

extension TodoGroup: Orderable {}
