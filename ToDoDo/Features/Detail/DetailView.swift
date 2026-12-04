import SwiftUI
import SwiftData

/// 오른쪽 상세 패널. 선택된 할 일이 없으면 빈 상태 문구를 보여 준다.
struct DetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Group {
            // 식별자로 실제 모델을 찾는다 (지워졌으면 nil)
            if let id = appState.selectedItemID,
               let item = modelContext.model(for: id) as? TodoItem,
               !item.isDeleted, item.deletedAt == nil {
                DetailContent(item: item)
                    .id(id)  // 다른 할 일로 바뀌면 화면 상태(포커스 등)를 새로 시작
            } else {
                Text("할 일을 선택하세요")
                    .font(Typography.sidebarItem)
                    .foregroundStyle(Theme.subtle)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.panel)
    }
}

/// 선택된 할 일의 내용. 제목·메모·날짜·태그·고정·그룹·하위 할 일 모두 편집 가능.
private struct DetailContent: View {
    // @Bindable: 모델 속성에 $item.title 같은 바인딩(양방향 연결)을 만들 수 있게 한다.
    @Bindable var item: TodoItem
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // @Query: 저장된 그룹을 order 순으로 읽어 온다 (그룹 고르기 메뉴용)
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query(sort: \TodoProject.name) private var projects: [TodoProject]
    // @FocusState: 어떤 입력창에 커서가 있는지 나타내는 값
    @FocusState private var titleFocused: Bool
    /// 제목을 입력 칸(TextField)으로 보여 줄지. false면 글자(Text)로 보여 주고, 누르면 편집 시작.
    @State private var isEditingTitle = false
    /// 고치는 중인 제목(임시 글자). 확정할 때만 appState.renameItem으로 모델에 넣는다.
    @State private var titleDraft = ""
    /// "언제 할지" 팝오버가 열렸는지. 메뉴 단축키가 없어 이 화면 안에서만 기억한다.
    @State private var isWhenPopoverOpen = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.s24) {
                titleBlock
                fields
                SubtaskEditor(item: item)
                notes
            }
            .padding(.horizontal, Metrics.s24)
            .padding(.top, Metrics.s32)
            .padding(.bottom, Metrics.s24)
        }
        // 고정·마감이 바뀌면 바로 저장한다.
        .onChange(of: item.isPinned) { _, _ in save() }
        .onChange(of: item.deadline) { _, _ in save() }
        // 목록에서 제목을 고치는 등 모델 제목이 바뀌면, 편집 중이 아닐 때 임시 글자도 맞춘다.
        .onChange(of: item.title) { _, newTitle in
            if !isEditingTitle { titleDraft = newTitle }
        }
        .onDisappear {
            // 다른 할 일로 바뀌거나 지워져 이 화면이 사라지면, 열려 있던 팝오버 표시를 지운다
            // (남겨 두면 다음 할 일의 상세에서 팝오버가 저절로 열린다).
            if appState.detailPopover != nil { appState.detailPopover = nil }
        }
        .onAppear {
            // 방금 만든(제목이 빈) 할 일만 바로 제목 입력 칸을 연다.
            // 기존 할 일은 글자로만 보여 줘서, 창이 열릴 때 제목이 자동으로
            // 포커스·전체 선택되는 일(macOS가 첫 입력 칸에 포커스를 줌)을 막는다.
            // ⌘N·새 할 일 버튼으로 막 만든 할 일일 때만 연다 (예전 제목 없는 할 일은 목록 포커스 유지).
            isEditingTitle = (appState.titleEditRequestID == item.persistentModelID)
            appState.titleEditRequestID = nil  // 한 번 쓰면 비워서 다시 선택해도 열리지 않게 한다
        }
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

    /// 제목 편집을 끝내고 고친 제목을 확정한다. 여러 길(↩·Esc·포커스 잃음·사라짐)로 불려도 한 번만 처리한다.
    /// 앞뒤 공백은 잘리고, 비었거나 그대로면 바꾸지 않는다(TitleEditing 규칙).
    /// returnFocus: ↩·Esc일 때만 목록에 키보드 포커스를 돌려 바로 ↑↓·Space를 쓰게 한다.
    private func finishTitleEditing(returnFocus: Bool) {
        guard isEditingTitle else { return }
        isEditingTitle = false
        titleFocused = false
        // 그사이 할 일이 지워졌으면 건드리지 않는다
        if item.modelContext != nil && !item.isDeleted {
            appState.renameItem(item, to: titleDraft, in: modelContext)
            titleDraft = item.title  // 빈 제목이었으면 원래 제목으로 되돌린다
        }
        if returnFocus { appState.requestListFocus() }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: Metrics.s8) {
            GroupPickerButton(location: locationBinding, groups: groups, projects: projects,
                              isPresented: popoverBinding(.group),
                              onDone: { appState.requestListFocus() })
            if isEditingTitle {
                // axis: .vertical — 긴 제목은 여러 줄로 늘어난다
                // 모델 대신 임시 글자에 연결한다. 저장은 finishTitleEditing에서 한 번만.
                TextField("제목 없음", text: $titleDraft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(Typography.detailTitle)
                    .tracking(Typography.detailTitleTracking)
                    .foregroundStyle(Theme.ink)
                    .focused($titleFocused)
                    // 입력 칸이 나타날 때 지금 제목을 채우고 커서를 넣는다.
                    .onAppear {
                        titleDraft = item.title
                        titleFocused = true
                    }
                    // ↩: 확정. 한글 조합 중 ↩는 글자 확정이라 onSubmit이 불리지 않는다.
                    .onSubmit { finishTitleEditing(returnFocus: true) }
                    // .onExitCommand: 입력 중 Esc. ↩와 같이 편집을 끝낸다.
                    .onExitCommand { finishTitleEditing(returnFocus: true) }
                    // 포커스가 빠지면(다른 곳 클릭·Tab) 확정하고 다시 글자로 보여 준다
                    .onChange(of: titleFocused) { _, focused in
                        if !focused { finishTitleEditing(returnFocus: false) }
                    }
                    // 편집 중에 칸이 사라지면 확정한다. 다른 할 일을 고르면 DetailView의 .id(id) 때문에
                    // 이 화면이 통째로 새로 만들어지므로, 이전 할 일의 편집분이 여기서 먼저 저장된다.
                    .onDisappear { finishTitleEditing(returnFocus: false) }
            } else {
                Text(item.displayTitle)
                    .font(Typography.detailTitle)
                    .tracking(Typography.detailTitleTracking)
                    .foregroundStyle(item.hasTitle ? Theme.ink : Theme.subtle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { isEditingTitle = true }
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
        VStack(alignment: .leading, spacing: Metrics.s8) {
            SectionLabel(text: "메모")
            TextEditor(text: $item.notes)
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.muted)
                .lineSpacing(Metrics.s4)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.never)  // TextEditor 기본 바탕을 지우고 아래 상자 색을 쓴다
                .frame(minHeight: 80)
                .padding(Metrics.s8)
                .background(Theme.raise, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
                .overlay(RoundedRectangle(cornerRadius: Metrics.radiusControl).strokeBorder(Theme.line))
        }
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

#Preview("다크") {
    let container = PreviewData.makeContainer()
    DetailView()
        .environment(PreviewData.sampleState(in: container))
        .modelContainer(container)
        .frame(width: Metrics.detailWidth, height: 800)
        .preferredColorScheme(.dark)
}

#Preview("라이트") {
    let container = PreviewData.makeContainer()
    DetailView()
        .environment(PreviewData.sampleState(in: container))
        .modelContainer(container)
        .frame(width: Metrics.detailWidth, height: 800)
        .preferredColorScheme(.light)
}
