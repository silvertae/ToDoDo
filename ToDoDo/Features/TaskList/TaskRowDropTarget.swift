import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct TaskListInsertion: Equatable {
    let targetID: PersistentIdentifier
    let placement: TaskReorder.Placement
}

/// 행 높이를 바꾸지 않고 포인터가 있는 쪽 가장자리에 삽입선을 그린다.
struct TaskRowDropTarget: ViewModifier {
    let enabled: Bool
    let targetID: PersistentIdentifier
    @Binding var insertion: TaskListInsertion?
    let move: @MainActor (PersistentIdentifier, TaskReorder.Placement) -> Void
    @State private var rowHeight: CGFloat = 0

    func body(content: Content) -> some View {
        if enabled {
            content
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { rowHeight = $0 }
                .onDrop(of: [.plainText], delegate: Target(
                    id: targetID, height: rowHeight, insertion: $insertion, move: move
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
        let move: @MainActor (PersistentIdentifier, TaskReorder.Placement) -> Void

        func dropEntered(info: DropInfo) {
            _ = dropUpdated(info: info)
        }

        func dropUpdated(info: DropInfo) -> DropProposal? {
            let position = TaskListInsertion(targetID: id, placement: placement(at: info.location))
            if insertion != position { insertion = position }
            return DropProposal(operation: .move)
        }

        func dropExited(info: DropInfo) {
            if insertion?.targetID == id { insertion = nil }
        }

        func performDrop(info: DropInfo) -> Bool {
            dropExited(info: info)
            guard let provider = info.itemProviders(for: [.plainText]).first else { return false }
            let destination = placement(at: info.location)
            let move = self.move
            // 사이드바와 같은 할 일 문자열을 읽고 실제 드롭 시점의 모델 상태로 이동을 검증한다.
            _ = provider.loadObject(ofClass: String.self) { payload, _ in
                guard let payload else { return }
                Task { @MainActor in
                    guard let source = ItemDrag.id(from: payload) else { return }
                    move(source, destination)
                }
            }
            return true
        }

        private func placement(at point: CGPoint) -> TaskReorder.Placement {
            point.y < height / 2 ? .before : .after
        }
    }
}
