import AppKit
import SwiftUI
import SwiftData

/// 목록의 할 일 한 줄: 체크 원 · 제목/그룹·태그 · 고정 아이콘 · 하위 진행률 · 마감 문구.
struct TaskRowView: View {
    let item: TodoItem
    /// 부모가 계산해 넘긴다 (줄이 selectedItemID를 직접 읽으면 클릭마다 모든 줄이 다시 그려진다)
    let isSelected: Bool
    /// 지금 목록에 보이는 줄 순서. 완료로 줄이 빠질 때 다음 선택을 고르는 데 쓴다.
    let order: [PersistentIdentifier]
    /// 카드의 맨 위 줄이면 true: 선택 모양의 위쪽 두 모서리를 카드처럼 둥글게 한다
    var roundsTop = false
    /// 카드의 맨 아래 줄이면 true: 선택 모양의 아래쪽 두 모서리를 둥글게 한다
    var roundsBottom = false
    var previewShift: CGFloat = 0
    var showsReorderHandle = false
    var reorderOpacity = 1.0
    var onReorderDrag: ((CGFloat?) -> Void)?
    var editor: InlineTaskEditor? = nil
    var agendaLabel: String? = nil
    var onSelect: () -> Void = {}
    var onExpand: () -> Void = {}
    var onCollapse: () -> Void = {}
    @State private var rowHeight: CGFloat = 0
    @State private var tapTracker = TaskRowTapTracker()
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let editor {
                HStack(alignment: .top, spacing: Metrics.s12) {
                    checkCircle.padding(.top, Metrics.s4)
                    DetailView(item: item, focusTitle: editor.focusesTitle, onClose: onCollapse)
                }
                .padding(Metrics.s16)
                .background {
                    RoundedRectangle(cornerRadius: Metrics.radiusCard)
                        .fill(LinearGradient(colors: [Theme.editorSurface, Theme.raise],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .shadow(color: .black.opacity(0.32), radius: 9, x: 0, y: 4)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.radiusCard)
                        .strokeBorder(Theme.line2, lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .padding(.horizontal, Metrics.s8)
                .padding(.vertical, Metrics.s12)
                .transition(reduceMotion ? .identity : .opacity)
            } else {
                summary
                    .contentShape(Rectangle())
                    // 단일 탭 제스처로 첫 클릭은 지연 없이 바로 선택하고, 더블클릭 간격 안의 두 번째 클릭만 편집을 연다.
                    .gesture(SpatialTapGesture().onEnded { value in
                        switch tapTracker.registerTap(
                            at: value.location,
                            timestamp: ProcessInfo.processInfo.systemUptime,
                            doubleClickInterval: NSEvent.doubleClickInterval
                        ) {
                        case .select: onSelect()
                        case .expand: onExpand()
                        }
                    })
                    .accessibilityAction(named: Text("할 일 편집"), onExpand)
                    .draggable(ItemDrag.payload(for: item)) { dragPreview }
                    .onDragSessionUpdated { session in
                        switch session.phase {
                        case .initial, .active: onReorderDrag?(rowHeight)
                        case .ended, .dataTransferCompleted: onReorderDrag?(nil)
                        @unknown default: break
                        }
                    }
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .background(isSelected && editor == nil ? Theme.raise : Color.clear, in: selectionShape)
        .overlay {
            if isSelected && editor == nil {
                selectionShape.strokeBorder(Theme.focusRing, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .visualEffect { content, _ in
            content.opacity(reorderOpacity).offset(y: previewShift)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { rowHeight = $0 }
        .onChange(of: isSelected) { _, selected in
            if !selected { tapTracker.reset() }
        }
        .onChange(of: editor != nil) { _, isEditing in
            if isEditing { tapTracker.reset() }
        }
    }

    private var summary: some View {
        HStack(spacing: Metrics.s12) {
            checkCircle
            VStack(alignment: .leading, spacing: Metrics.s4) {
                Text(item.displayTitle)
                    .font(Typography.taskTitle)
                    .foregroundStyle(item.isCompleted ? Theme.subtle : Theme.ink)
                    .lineLimit(1)
                metaLine
            }
            Spacer(minLength: Metrics.s8)
            if let agendaLabel {
                Text(agendaLabel)
                    .font(Typography.caption)
                    .foregroundStyle(Theme.muted)
            }
            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.subtle)
                    .accessibilityLabel("상단 고정됨")
            }
            let progress = item.subtaskProgress
            if progress.total > 0 {
                Text("\(progress.done)/\(progress.total)")
                    .font(Typography.mono)
                    .foregroundStyle(Theme.subtle)
                    // contentTransition(.numericText()): 숫자가 바뀔 때 자리에서 굴러가듯 바뀐다.
                    // 애니메이션 안에서만 보이므로 값(done)이 바뀔 때 animation을 함께 건다.
                    .contentTransition(.numericText())
                    .animation(Motion.standard(reduceMotion: reduceMotion), value: progress.done)
            }
            if let deadline = item.deadline {
                let imminent = appState.dueText.isImminent(deadline)
                Text(appState.dueText.rowDeadline(deadline))
                    .font(Typography.caption.weight(imminent ? .semibold : .regular))
                    .foregroundStyle(imminent ? Theme.ink : Theme.subtle)
            }
        }
        .padding(.horizontal, Metrics.s16)
        .padding(.leading, showsReorderHandle ? Metrics.s12 : 0)
        .padding(.vertical, Metrics.s12)
    }

    // 선택 배경·테두리 모양. 카드 맨 위/아래 줄은 카드의 둥근 모서리를 따라가고, 가운데 줄은 각지다.
    // UnevenRoundedRectangle: 네 모서리의 둥글기를 따로 정할 수 있는 사각형.
    // 줄은 카드 가장자리까지 닿으므로 반지름은 카드와 같다 (라벤더 테두리가 카드 바깥 모서리에 딱 맞는다).
    private var selectionShape: UnevenRoundedRectangle {
        let top = roundsTop ? Metrics.radiusCard : 0
        let bottom = roundsBottom ? Metrics.radiusCard : 0
        return UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                      bottomTrailingRadius: bottom, topTrailingRadius: top)
    }

    // 끄는 동안 마우스 옆에 보이는 모양 (그룹 줄 끌기 미리보기와 같은 칩)
    private var dragPreview: some View {
        TaskDragTitle(title: item.displayTitle)
    }

    // 체크 원: 누르면 완료(완료된 할 일은 다시 미완료로). Space·메뉴와 같은 길(되돌리기 알림·선택 이동)을 쓴다.
    private var checkCircle: some View {
        Button {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                appState.toggleComplete(item, order: order, in: modelContext)
            }
            if item.isCompleted { Haptics.tap() }  // 완료가 된 순간에만(되돌릴 때는 없음)
            appState.requestListFocus()  // 마우스로 완료한 뒤에도 ↑↓가 바로 동작하게
        } label: {
            ZStack {
                if item.isCompleted {
                    Circle().fill(Theme.accent)
                    // 체크 표시: 동작 줄이기에서는 크기 변화 없이 opacity만
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .scale(scale: 0.8)))
                } else {
                    Circle().strokeBorder(Theme.subtle, lineWidth: 1.5)
                }
            }
            .frame(width: 14, height: 14)
            .contentShape(Rectangle().inset(by: -Metrics.s4))  // 누를 수 있는 영역을 조금 넓힌다
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.isCompleted ? "완료 취소" : "완료")
    }

    // 둘째 줄: 그룹 색 점 · 그룹명 · #태그
    @ViewBuilder
    private var metaLine: some View {
        let tagText = item.sortedTags.map { "#\($0.name)" }.joined(separator: " ")
        let group = item.effectiveGroup
        let project = item.project
        if project != nil || group != nil || !tagText.isEmpty {
            HStack(spacing: Metrics.s8) {
                if project != nil {
                    Image(systemName: "folder")
                        .foregroundStyle(group?.color.color ?? Theme.subtle)
                } else if let group {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(group.color.color)
                        .frame(width: 8, height: 8)
                }
                Text(metaText(groupName: project?.name ?? group?.name, tagText: tagText))
                    .lineLimit(1)
            }
            .font(Typography.caption)
            .foregroundStyle(Theme.subtle)
        }
    }

    private func metaText(groupName: String?, tagText: String) -> String {
        [groupName, tagText.isEmpty ? nil : tagText]
            .compactMap { $0 }  // nil은 빼고
            .joined(separator: " · ")
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let items = (try? container.mainContext.fetch(FetchDescriptor<TodoItem>())) ?? []
    VStack(spacing: 0) {
        let order = items.map(\.persistentModelID)
        ForEach(items) { TaskRowView(item: $0, isSelected: false, order: order) }
    }
    .environment(PreviewData.sampleState(in: container))
    .modelContainer(container)
    .frame(width: 680)
    .background(Theme.card)
}
