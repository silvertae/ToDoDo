import SwiftUI

struct MainPaneSplit: View {
    @Binding var layout: PaneLayout
    @Binding var inlineEditor: InlineTaskEditor?
    let addItem: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let available = geometry.size.width
            let widths = layout.widths(in: available)
            HStack(spacing: 0) {
                SidebarView()
                    .frame(width: widths[.sidebar] ?? 0)
                    .frame(maxHeight: .infinity)
                    .clipped()
                    .opacity(layout.sidebarIsVisible ? 1 : 0)
                    .disabled(!layout.sidebarIsVisible)
                    .allowsHitTesting(layout.sidebarIsVisible)
                    .accessibilityHidden(!layout.sidebarIsVisible)
                if let width = widths[.sidebar] {
                    PaneDivider(width: width) { target in
                        layout.resize(.sidebar, width: target, in: available)
                    }
                }
                TaskListView(onAddItem: addItem, inlineEditor: $inlineEditor)
                    .frame(width: widths[.list])
            }
        }
        .frame(minWidth: layout.minimumWidth)
        .background(Theme.bg)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.line)
                .frame(height: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .toolbar {
            ToolbarSpacer(.flexible, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                let label = layout.sidebarIsVisible ? "사이드바 접기" : "사이드바 펼치기"
                Button {
                    layout.toggle(.sidebar)
                } label: {
                    Label(label, systemImage: "sidebar.left")
                        .labelStyle(.iconOnly)
                }
                .help(label)
            }
        }
    }
}

private struct PaneDivider: View {
    let width: CGFloat
    let resize: (CGFloat) -> Void
    @State private var startWidth: CGFloat?
    @State private var hovered = false

    var body: some View {
        Rectangle()
            .fill(hovered || startWidth != nil ? Theme.accent : Theme.line)
            .frame(width: 1)
            .frame(width: PaneLayout.dividerWidth)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .pointerStyle(.columnResize)
            .onHover { hovered = $0 }
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { drag in
                    if startWidth == nil { startWidth = width }
                    resize((startWidth ?? width) + drag.translation.width)
                }
                .onEnded { _ in startWidth = nil })
            .accessibilityElement()
            .accessibilityLabel("사이드바 너비")
            .accessibilityValue("\(Int(width.rounded())) 포인트")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: resize(width + Metrics.s16)
                case .decrement: resize(width - Metrics.s16)
                @unknown default: break
                }
            }
    }
}
