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
    @State private var rowHeight: CGFloat = 0
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 제목을 고치는 동안의 글자. 확정할 때만 할 일에 넣는다(Esc면 버린다).
    @State private var draft = ""
    // @FocusState: 제목 글자 칸에 커서가 있는지. true로 바꾸면 커서가 들어간다.
    @FocusState private var titleFieldFocused: Bool

    /// 이 줄의 제목을 그 자리에서 고치는 중인지 (어느 줄인지는 AppState가 하나만 기억한다)
    private var isEditingTitle: Bool {
        appState.editingTitleItemID == item.persistentModelID
    }

    var body: some View {
        HStack(spacing: Metrics.s12) {
            checkCircle
            VStack(alignment: .leading, spacing: Metrics.s4) {
                if isEditingTitle {
                    titleField
                } else {
                    titleText
                }
                metaLine
            }
            Spacer(minLength: Metrics.s8)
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
        .background(isSelected ? Theme.raise : Color.clear, in: selectionShape)
        .overlay {
            // 선택된 줄: 안쪽 2px 테두리 (strokeBorder는 모양 안쪽으로 그린다)
            if isSelected {
                selectionShape.strokeBorder(Theme.focusRing, lineWidth: 2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { select() }
        // 편집 중에는 끌기를 붙이지 않아 글자 칸 안에서 끌어 글자를 고를 수 있게 한다.
        .visualEffect { content, _ in
            content.opacity(reorderOpacity).offset(y: previewShift)
        }
        .draggableUnlessEditing(!isEditingTitle, payload: ItemDrag.payload(for: item)) { dragPreview }
        .onDragSessionUpdated { session in
            switch session.phase {
            case .initial, .active: onReorderDrag?(rowHeight)
            case .ended, .dataTransferCompleted: onReorderDrag?(nil)
            @unknown default: break
            }
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { rowHeight = $0 }
    }

    // MARK: - 제목 (보기·편집)

    private var titleText: some View {
        Text(item.displayTitle)
            .font(Typography.taskTitle)
            .foregroundStyle(item.isCompleted ? Theme.subtle : Theme.ink)
            .lineLimit(1)
            // 선택된 줄의 제목 위에서만 I자 커서 (누르면 편집된다는 표시). nil이면 기본 화살표.
            .pointerStyle(isSelected ? .horizontalText : nil)
            // 제목 글자를 누르면: 선택된 줄이면 편집 시작, 아니면 줄 전체 클릭과 같이 선택만.
            // 안쪽 탭이 바깥(줄 전체) 탭보다 먼저 잡히므로 줄 탭은 함께 불리지 않는다.
            .onTapGesture {
                switch TitleEditing.clickAction(rowIsSelected: isSelected) {
                case .startEditing: startTitleEditing()
                case .select: select()
                }
            }
    }

    // 제목과 같은 글꼴·색·자리의 글자 칸. 배경·테두리 없이 커서만 생긴다.
    private var titleField: some View {
        TextField("제목 없음", text: $draft)
            .textFieldStyle(.plain)
            .font(Typography.taskTitle)
            .foregroundStyle(item.isCompleted ? Theme.subtle : Theme.ink)
            .lineLimit(1)
            .focused($titleFieldFocused)
            // ↩: 저장. 한글 조합 중 ↩는 글자 확정이라 onSubmit이 불리지 않는다.
            .onSubmit { finishTitleEditing(save: true, returnFocus: true) }
            // .onExitCommand: 입력 중 Esc. 원래 제목으로 되돌리고 끝낸다.
            .onExitCommand { finishTitleEditing(save: false, returnFocus: true) }
            // 커서가 빠져나가면(다른 곳 클릭) 저장. 포커스는 사용자가 누른 곳에 그대로 둔다.
            .onChange(of: titleFieldFocused) { _, focused in
                if !focused { finishTitleEditing(save: true, returnFocus: false) }
            }
            // 글자 칸이 나타날 때 지금 제목을 채우고 커서를 넣는다.
            .onAppear {
                draft = item.title
                titleFieldFocused = true
            }
            // 편집 중에 줄이 사라지면(⌘1~4로 목록 전환·스크롤로 화면 밖 등) 고치던 제목을 확정한다.
            // 편집이 정상으로 끝나 사라질 때는 이미 끝난 상태라 아무것도 하지 않는다.
            .onDisappear { finishTitleEditing(save: true, returnFocus: false) }
    }

    private func select() {
        appState.selectedItemID = item.persistentModelID
        appState.requestListFocus()  // 클릭한 뒤 바로 ↑↓·Space를 쓸 수 있게 목록에 포커스
    }

    private func startTitleEditing() {
        appState.editingTitleItemID = item.persistentModelID
    }

    /// 편집을 끝낸다. 여러 길(↩·Esc·포커스 잃음·사라짐)로 불려도 한 번만 처리한다.
    /// returnFocus: ↩·Esc일 때만 목록에 포커스를 돌려 ↑↓가 바로 먹게 한다.
    private func finishTitleEditing(save: Bool, returnFocus: Bool) {
        guard isEditingTitle else { return }
        appState.editingTitleItemID = nil
        // 그사이 할 일이 지워졌으면 건드리지 않는다
        if save && !item.isDeleted {
            appState.renameItem(item, to: draft, in: modelContext)
        }
        if returnFocus { appState.requestListFocus() }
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

private extension View {
    @ViewBuilder
    func draggableUnlessEditing<Preview: View>(_ enabled: Bool, payload: String,
                                               @ViewBuilder preview: () -> Preview) -> some View {
        if enabled {
            draggable(payload, preview: preview)
        } else {
            self
        }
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
