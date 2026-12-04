import SwiftUI
import SwiftData

struct TaskListInsertion: Equatable {
    let targetID: PersistentIdentifier
    let placement: TaskReorder.Placement
}

/// 행 높이를 바꾸지 않고 포인터가 있는 쪽 가장자리에 삽입선을 그린다.
struct TaskRowDropTarget: ViewModifier {
    private static let dragType = "com.tododo.task-row-reorder"

    let enabled: Bool
    let targetID: PersistentIdentifier
    @Binding var insertion: TaskListInsertion?
    let canDrop: () -> Bool
    let move: (TaskReorder.Placement) -> Bool
    @State private var rowHeight: CGFloat = 0

    static func provider(for item: TodoItem) -> NSItemProvider {
        // 기존 문자열도 함께 제공해 사이드바 그룹에서 동일한 할 일 드래그를 받게 한다.
        let provider = NSItemProvider(object: ItemDrag.payload(for: item) as NSString)
        provider.registerDataRepresentation(forTypeIdentifier: dragType, visibility: .ownProcess) { complete in
            complete(Data(), nil)
            return nil
        }
        return provider
    }

    func body(content: Content) -> some View {
        if enabled {
            content
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { rowHeight = $0 }
                .onDrop(of: [Self.dragType], delegate: Target(
                    id: targetID, height: rowHeight, insertion: $insertion,
                    canDrop: canDrop, move: move
                ))
                .overlay(alignment: insertion?.placement == .before ? .top : .bottom) {
                    if insertion?.targetID == targetID {
                        Rectangle()
                            .fill(Theme.accent)
                            .frame(height: 2)
                            .padding(.horizontal, Metrics.s16)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .onDisappear {
                    if insertion?.targetID == targetID { insertion = nil }
                }
        } else {
            content
        }
    }

    private struct Target: DropDelegate {
        let id: PersistentIdentifier
        let height: CGFloat
        @Binding var insertion: TaskListInsertion?
        let canDrop: () -> Bool
        let move: (TaskReorder.Placement) -> Bool

        func validateDrop(info: DropInfo) -> Bool { canDrop() }

        func dropEntered(info: DropInfo) {
            _ = dropUpdated(info: info)
        }

        func dropUpdated(info: DropInfo) -> DropProposal? {
            guard canDrop() else {
                dropExited(info: info)
                return DropProposal(operation: .forbidden)
            }
            let position = TaskListInsertion(targetID: id, placement: placement(at: info.location))
            if insertion != position { insertion = position }
            return DropProposal(operation: .move)
        }

        func dropExited(info: DropInfo) {
            if insertion?.targetID == id { insertion = nil }
        }

        func performDrop(info: DropInfo) -> Bool {
            guard canDrop() else { return false }
            return move(placement(at: info.location))
        }

        private func placement(at point: CGPoint) -> TaskReorder.Placement {
            point.y < height / 2 ? .before : .after
        }
    }
}
