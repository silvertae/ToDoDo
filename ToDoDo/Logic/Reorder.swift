import Foundation

/// `order` 숫자로 순서를 관리하는 모델 (Subtask, TodoGroup).
/// protocol: 다른 언어의 interface와 비슷. AnyObject는 "클래스만 채택 가능"이라는 뜻.
protocol Orderable: AnyObject {
    var order: Int { get set }
}

enum Reorder {
    /// `Array.move(fromOffsets:toOffset:)`와 같은 의미로 옮긴 뒤 order를 0부터 다시 매긴다.
    /// items는 현재 화면에 보이는 순서(order 오름차순)로 넘겨야 한다.
    static func move<T: Orderable>(_ items: [T], fromOffsets: IndexSet, toOffset: Int) {
        var reordered = items
        // SwiftUI의 .onMove와 같은 규칙. (Array.move는 SwiftUI에 있어서 Logic에서는 직접 구현)
        let moving = fromOffsets.map { reordered[$0] }
        let removedBefore = fromOffsets.filter { $0 < toOffset }.count
        for index in fromOffsets.reversed() {
            reordered.remove(at: index)
        }
        reordered.insert(contentsOf: moving, at: toOffset - removedBefore)
        for (index, item) in reordered.enumerated() {
            item.order = index
        }
    }
}
