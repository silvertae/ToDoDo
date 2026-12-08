import SwiftUI
import SwiftData

/// 목록 안에서 제목·메모·날짜·태그·고정·그룹·하위 할 일을 편집한다.
struct DetailView: View {
    @Bindable var item: TodoItem
    let focusTitle: Bool
    let onClose: () -> Void
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // @Query: 저장된 그룹을 order 순으로 읽어 온다 (그룹 고르기 메뉴용)
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query(sort: \TodoProject.name) private var projects: [TodoProject]
    // @FocusState: 어떤 입력창에 커서가 있는지 나타내는 값
    @FocusState private var titleFocused: Bool
    @State private var isEditingTitle = false
    /// 고치는 중인 제목(임시 글자). 확정할 때만 appState.renameItem으로 모델에 넣는다.
    @State private var titleDraft = ""
    /// "언제 할지" 팝오버가 열렸는지. 메뉴 단축키가 없어 이 화면 안에서만 기억한다.
    @State private var isWhenPopoverOpen = false
    @State private var showsDetails: Bool

    init(item: TodoItem, focusTitle: Bool, onClose: @escaping () -> Void) {
        self.item = item
        self.focusTitle = focusTitle
        self.onClose = onClose
        _showsDetails = State(initialValue: InlineTaskEditor.showsDetailsInitially(for: item))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.s12) {
            titleBlock
            notes
            HStack {
                GroupPickerButton(location: locationBinding, groups: groups, projects: projects,
                                  isPresented: popoverBinding(.group),
                                  onDone: { appState.requestListFocus() })
                Spacer()
                Button {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) { showsDetails.toggle() }
                } label: {
                    Label("세부사항", systemImage: showsDetails ? "chevron.up" : "slider.horizontal.3")
                        .font(Typography.caption.weight(.medium))
                }
                .buttonStyle(.borderless)
                .accessibilityValue(showsDetails ? "펼침" : "접힘")
            }
            if showsDetails {
                fields
                SubtaskEditor(item: item)
            }
        }
        // 고정·마감이 바뀌면 바로 저장한다.
        .onChange(of: item.isPinned) { _, _ in save() }
        .onChange(of: item.deadline) { _, _ in save() }
        .onChange(of: item.title) { _, newTitle in
            if !isEditingTitle { titleDraft = newTitle }
        }
        .onAppear { titleDraft = item.title }
        .task {
            guard focusTitle else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            titleFocused = true
        }
        .onChange(of: appState.detailPopover, initial: true) {
            if appState.detailPopover == .deadline { showsDetails = true }
        }
        .onDisappear { finishTitleEditing() }
        .onExitCommand(perform: close)
    }

    /// 실패하면 Persistence가 알림을 보내 메인 창에 "저장하지 못했습니다" 토스트가 뜬다.
    private func save() {
        Persistence.save(modelContext)
    }

    /// 팝오버 하나(마감·그룹)의 열림을 appState.detailPopover와 잇는다. ⌘D·⌘⇧M 메뉴가 이 값을 바꾼다.
    /// Binding(get:set:): 읽을 때·쓸 때 실행할 코드를 직접 정한 연결.
    /// 닫히면(false) nil로 되돌리기만 한다. 목록 포커스는 팝오버 안에서 직접 닫을 때만 가져간다(onDone).
    /// (바깥을 눌러 닫힌 경우 메모·태그 같은 입력칸의 포커스를 빼앗으면 안 되기 때문)
    private func popoverBinding(_ kind: AppState.DetailPopover) -> Binding<Bool> {
        Binding(
            get: { appState.detailPopover == kind },
            set: { isOpen in
                if isOpen {
                    appState.detailPopover = kind
                } else if appState.detailPopover == kind {
                    appState.detailPopover = nil
                }
            }
        )
    }

    /// "언제 할지" 팝오버 열림. 포커스 복귀는 마감·그룹 팝오버처럼 onDone에서만 한다.
    private var whenPopoverBinding: Binding<Bool> {
        Binding(
            get: { isWhenPopoverOpen },
            set: { isOpen in isWhenPopoverOpen = isOpen }
        )
    }

    private func finishTitleEditing() {
        guard isEditingTitle else { return }
        isEditingTitle = false
        if appState.editingTitleItemID == item.persistentModelID {
            appState.editingTitleItemID = nil
        }
        if item.modelContext != nil && !item.isDeleted && item.deletedAt == nil {
            appState.renameItem(item, to: titleDraft, in: modelContext)
            titleDraft = item.title
        }
    }

    private func close() {
        finishTitleEditing()
        onClose()
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: Metrics.s8) {
            HStack(alignment: .top, spacing: Metrics.s12) {
                TextField("제목 없음", text: $titleDraft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(Typography.detailTitle)
                    .tracking(Typography.detailTitleTracking)
                    .foregroundStyle(Theme.ink)
                    .accessibilityLabel("할 일 제목")
                    .focused($titleFocused)
                    .focusedValue(\.isEditingTaskText, true)
                    // 한글 조합 중 ↩는 글자 확정이라 onSubmit이 불리지 않는다.
                    .onSubmit {
                        finishTitleEditing()
                        appState.requestListFocus()
                    }
                    .onChange(of: titleFocused) { _, focused in
                        if focused {
                            isEditingTitle = true
                            appState.editingTitleItemID = item.persistentModelID
                        } else {
                            finishTitleEditing()
                        }
                    }
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(Typography.caption.weight(.semibold))
                        .foregroundStyle(Theme.subtle)
                        .frame(width: Metrics.s24, height: Metrics.s24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("편집 접기 (Esc)")
                .accessibilityLabel("편집 접기")
            }
        }
    }

    private var locationBinding: Binding<TaskLocation> {
        Binding(
            get: { TaskLocation(item: item) },
            set: { appState.moveItem(item, to: $0, in: modelContext, commit: appState.commit) }
        )
    }

    private var fields: some View {
        VStack(spacing: 0) {
            field("언제 할지") {
                DateFieldButton(
                    title: "언제 할지", date: $item.whenDate,
                    today: appState.today, calendar: appState.calendar,
                    display: appState.dueText.detailWhen,
                    isPresented: whenPopoverBinding,
                    isSomeday: $item.isSomeday,
                    onChange: save,
                    onDone: { appState.requestListFocus() }
                )
            }
            field("마감") {
                DateFieldButton(
                    title: "마감", date: $item.deadline,
                    today: appState.today, calendar: appState.calendar,
                    display: appState.dueText.detailDeadline,
                    isPresented: popoverBinding(.deadline),
                    onDone: { appState.requestListFocus() }
                )
                .fontWeight(item.deadline == nil ? .regular : .medium)
            }
            // 칩이 여러 줄로 늘어날 수 있어 라벨을 위쪽에 맞춘다
            field("태그", alignment: .top) {
                TagEditor(item: item)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            field("상단 고정") { pinIndicator }
        }
    }

    // 라벨 + 값 한 줄 (아래 구분선)
    private func field<Value: View>(
        _ label: String,
        alignment: VerticalAlignment = .center,
        @ViewBuilder value: () -> Value
    ) -> some View {
        HStack(alignment: alignment, spacing: 0) {
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(Theme.subtle)
                .frame(width: 76, alignment: .leading)
                // 위쪽 맞춤일 때 칩 안 글자와 같은 높이가 되도록 칩 안쪽 여백만큼 내린다
                .padding(.top, alignment == .top ? Metrics.s4 : 0)
            value()
            Spacer(minLength: 0)
        }
        .padding(.vertical, Metrics.s8)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    // 상단 고정 토글. 누르면 isPinned가 바뀌고 손잡이가 움직인다.
    private var pinIndicator: some View {
        Button {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                item.isPinned.toggle()
            }
        } label: {
            Capsule()
                .fill(item.isPinned ? Theme.accent : Theme.off)
                .frame(width: 28, height: 16)
                .overlay(alignment: item.isPinned ? .trailing : .leading) {
                    Circle().fill(Theme.onAccent).frame(width: 12, height: 12).padding(2)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("상단 고정")
        .accessibilityValue(item.isPinned ? "켜짐" : "꺼짐")
    }

    private var notes: some View {
        TextField("메모", text: $item.notes, axis: .vertical)
            .focusedValue(\.isEditingTaskText, true)
            .textFieldStyle(.plain)
            .font(Typography.sidebarItem)
            .foregroundStyle(Theme.muted)
            .lineLimit(2...8)
            .accessibilityLabel("메모")
    }
}

/// 상세 패널 구역 라벨 ("하위 할 일", "메모")
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Typography.caption.weight(.medium))
            .tracking(Typography.sectionLabelTracking)
            .foregroundStyle(Theme.subtle)
    }
}
