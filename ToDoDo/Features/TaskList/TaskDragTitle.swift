import SwiftUI

struct TaskDragTitle: View {
    static let width: CGFloat = 240

    let title: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.radiusControl)
        Text(title)
            .font(Typography.sidebarItem.weight(.medium))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, Metrics.s12)
            .frame(maxWidth: Self.width, alignment: .leading)
            .frame(height: Metrics.taskDragPreviewHeight)
            .background(Theme.raise, in: shape)
            .overlay { shape.strokeBorder(Theme.focusRing, lineWidth: 1) }
            .shadow(color: .black.opacity(0.35), radius: Metrics.s8, y: Metrics.s4)
    }
}

/// 목록 경계 밖으로 끌어도 포인터 옆의 제목이 사이드바까지 따라간다.
struct LiftedTaskOverlay: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        GeometryReader { geometry in
            if let drag = appState.liftedTask {
                let root = geometry.frame(in: .global)
                let pointerX = drag.pointer.x - root.minX
                let width = min(TaskDragTitle.width, root.width)
                let x = pointerX + width + Metrics.s12 <= root.width
                    ? pointerX + Metrics.s12
                    : max(0, pointerX - width - Metrics.s12)
                let y = min(max(0, drag.pointer.y - root.minY - Metrics.taskDragPreviewHeight / 2),
                            max(0, root.height - Metrics.taskDragPreviewHeight))

                TaskDragTitle(title: drag.title)
                    .frame(width: width, alignment: .leading)
                    .offset(x: x, y: y)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
