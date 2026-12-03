import SwiftUI

struct MainPaneSplit: View {
    @Binding var layout: PaneLayout
    let addItem: () -> Void
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            controls
            GeometryReader { geometry in
                let available = geometry.size.width
                let widths = layout.widths(in: available)
                HStack(spacing: 0) {
                    pane(SidebarView(), width: widths[.sidebar])
                    if let width = widths[.sidebar], layout.visible.count > 1 {
                        divider(for: .sidebar, width: width, in: available)
                    }
                    pane(TaskListView(onAddItem: addItem, isVisible: widths[.list] != nil), width: widths[.list])
                    if widths[.list] != nil, let width = widths[.detail] {
                        divider(for: .detail, width: width, in: available)
                    }
                    pane(DetailView(), width: widths[.detail])
                }
            }
        }
        .frame(minWidth: layout.minimumWidth)
        .background(Theme.bg)
    }

    private var controls: some View {
        HStack(spacing: Metrics.s4) {
            Spacer()
            ForEach(MainPane.allCases, id: \.self) { pane in
                let isVisible = layout.visible.contains(pane)
                let label = "\(pane.title) \(isVisible ? "접기" : "펼치기")"
                Button {
                    layout.toggle(pane)
                    if pane == .detail, isVisible {
                        appState.detailPopover = nil
                        if layout.visible.contains(.list) { appState.requestListFocus() }
                    }
                    if pane == .list, !isVisible { appState.requestListFocus() }
                } label: {
                    Image(systemName: pane.symbol)
                        .foregroundStyle(isVisible ? Theme.ink : Theme.subtle)
                        .frame(width: Metrics.s32, height: Metrics.s24)
                        .background(isVisible ? Theme.sel : .clear,
                                    in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label)
                .help(label)
                .disabled(!layout.canToggle(pane))
            }
        }
        .padding(.horizontal, Metrics.s12)
        .padding(.vertical, Metrics.s4)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    // 접어도 목록 선택·스크롤·편집 상태가 유지되도록 뷰를 계층에 남긴다.
    private func pane(_ content: some View, width: CGFloat?) -> some View {
        content
            .frame(width: width ?? 0)
            .frame(maxHeight: .infinity)
            .clipped()
            .opacity(width == nil ? 0 : 1)
            .disabled(width == nil)
            .allowsHitTesting(width != nil)
            .accessibilityHidden(width == nil)
    }

    private func divider(for pane: MainPane, width: CGFloat, in available: CGFloat) -> some View {
        PaneDivider(pane: pane, width: width) { target in
            layout.resize(pane, width: target, in: available)
        }
    }
}

private struct PaneDivider: View {
    let pane: MainPane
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
                    let delta = pane == .detail ? -drag.translation.width : drag.translation.width
                    resize((startWidth ?? width) + delta)
                }
                .onEnded { _ in startWidth = nil })
            .accessibilityElement()
            .accessibilityLabel("\(pane.title) 너비")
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

private extension MainPane {
    var title: String {
        switch self {
        case .sidebar: "사이드바"
        case .list: "할 일 목록"
        case .detail: "상세 패널"
        }
    }

    var symbol: String {
        switch self {
        case .sidebar: "sidebar.left"
        case .list: "rectangle.split.3x1"
        case .detail: "sidebar.right"
        }
    }
}
