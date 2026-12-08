import SwiftUI
import SwiftData

/// 상세 패널의 하위 할 일 구역. 하위 할 일이 없어도 라벨과 추가 칸은 항상 보인다.
/// 체크 원으로 완료, 제목을 눌러 그 자리에서 이름 변경, 줄을 끌어 순서 변경.
struct SubtaskEditor: View {
    let item: TodoItem

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 이름을 편집 중인 하위 할 일 (한 번에 하나만)
    @State private var editingID: PersistentIdentifier?
    /// 끌어다 놓기 중 위에 올라와 있는 줄
    @State private var dropTargetID: PersistentIdentifier?
    @State private var newTitle = ""
    @FocusState private var addFocused: Bool

    var body: some View {
        let list = item.sortedSubtasks
        let progress = item.subtaskProgress
        VStack(alignment: .leading, spacing: Metrics.s8) {
            SectionLabel(text: list.isEmpty ? "하위 할 일" : "하위 할 일 · \(progress.done)/\(progress.total)")
                // 진행률 숫자가 굴러가며 바뀐다 (animation 안에서만 동작)
                .contentTransition(.numericText())
                .animation(Motion.standard(reduceMotion: reduceMotion), value: progress.done)
            ForEach(list) { sub in
                row(sub, in: list)
            }
            addField
        }
    }

    private func row(_ sub: Subtask, in list: [Subtask]) -> some View {
        let id = sub.persistentModelID
        return SubtaskRow(
            subtask: sub,
            // "이 줄이 편집 중인가"를 Bool 바인딩으로 바꿔 넘긴다 (사이드바 그룹과 같은 방식).
            isEditing: Binding(
                get: { editingID == id },
                set: { editing in
                    if editing {
                        editingID = id
                    } else if editingID == id {
                        editingID = nil
                    }
                }
            )
        )
        .overlay {
            // 끌어다 놓을 자리 표시
            if dropTargetID == id {
                RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                    .strokeBorder(Theme.focusRing, lineWidth: 2)
                    .padding(-Metrics.s4)  // 줄보다 조금 크게
            }
        }
        // .dropDestination: 다른 하위 할 일 줄을 이 줄 위에 놓으면 그 자리로 옮긴다.
        .dropDestination(for: String.self) { payloads, _ in
            guard let payload = payloads.first else { return false }
            return move(payload: payload, onto: sub, in: list)
        } isTargeted: { targeted in
            if targeted {
                dropTargetID = id
            } else if dropTargetID == id {
                dropTargetID = nil
            }
        }
    }

    // 맨 아래 "+ 하위 할 일 추가" 칸. ↩ 하면 추가하고 커서를 그대로 둬서 연달아 입력할 수 있다.
    private var addField: some View {
        HStack(spacing: Metrics.s8) {
            Text("+")
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.subtle)
                .frame(width: 13)  // 체크 원과 같은 너비라 제목과 줄이 맞는다
                .accessibilityHidden(true)
            TextField("하위 할 일 추가", text: $newTitle)
                .textFieldStyle(.plain)
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.ink)
                .focused($addFocused)
                .focusedValue(\.isEditingTaskText, true)
                .onSubmit { addSubtask() }
                // 쓰던 글이 있는데 화면이 사라지면(다른 할 일 선택 등) 잃지 않게 추가한다.
                // 커서만 빠져나갔을 때는 글을 그대로 둔다.
                .onDisappear {
                    if !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        addSubtask(refocus: false)
                    }
                }
        }
    }

    private func addSubtask(refocus: Bool = true) {
        var added = false
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            added = SubtaskEditing.add(title: newTitle, to: item, in: modelContext) != nil
        }
        guard added else { return }  // 공백뿐이면 아무것도 안 한다
        // 한글 조합 중에 바로 비우면 음절이 남거나 사라질 수 있어 다음 차례에 비운다.
        Task { @MainActor in newTitle = "" }
        save()
        if refocus { addFocused = true }
    }

    /// 끌어 온 하위 할 일을 target 자리로 옮긴다. 아래로 옮기면 target 뒤, 위로 옮기면 target 앞.
    private func move(payload: String, onto target: Subtask, in list: [Subtask]) -> Bool {
        dropTargetID = nil
        guard let draggedID = SubtaskDrag.id(from: payload),
              let from = list.firstIndex(where: { $0.persistentModelID == draggedID }),
              let to = list.firstIndex(where: { $0.persistentModelID == target.persistentModelID }),
              from != to
        else { return false }  // 다른 할 일의 하위 할 일이거나 제자리면 무시
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            // Array.move 규칙: toOffset은 "옮기기 전 배열에서 끼워 넣을 위치"
            Reorder.move(list, fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        }
        save()
        Haptics.tap()  // 순서가 바뀐 순간
        return true
    }

    /// 실패하면 Persistence가 알림을 보내 메인 창에 "저장하지 못했습니다" 토스트가 뜬다.
    private func save() {
        Persistence.save(modelContext)
    }
}

/// 하위 할 일 한 줄: 체크 원 · 제목(누르면 편집) · 마우스를 올리면 끌기 손잡이.
private struct SubtaskRow: View {
    // @Bindable: @Model 객체의 속성을 바인딩으로 쓸 수 있게 한다.
    @Bindable var subtask: Subtask
    @Binding var isEditing: Bool

    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft = ""
    @State private var isHovering = false
    @FocusState private var titleFocused: Bool

    var body: some View {
        HStack(spacing: Metrics.s8) {
            checkButton
            if isEditing {
                // 편집 중에는 끌기·탭 제스처를 붙이지 않아 입력창 안 글자 선택이 그대로 된다.
                titleField
            } else {
                HStack(spacing: Metrics.s8) {
                    Text(subtask.title)
                        .font(Typography.sidebarItem)
                        .foregroundStyle(Theme.muted)
                        .strikethrough(subtask.isDone)
                    Spacer(minLength: Metrics.s4)
                    Image(systemName: "line.3.horizontal")
                        .font(Typography.caption)
                        .foregroundStyle(Theme.subtle)
                        .opacity(isHovering ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())  // 빈 곳을 눌러도 반응하게
                .onTapGesture { isEditing = true }
                // .draggable: 이 줄을 끌 수 있게 한다. 끄는 동안 건네는 값은 하위 할 일 식별자 문자열.
                .draggable(SubtaskDrag.payload(for: subtask)) { dragPreview }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("이름 변경")
            }
        }
        .opacity(subtask.isDone ? 0.6 : 1)
        .onHover { hovering in
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                isHovering = hovering
            }
        }
        // 편집이 끝나면(↩, 포커스 해제, 다른 줄 편집 등 어떤 이유든) 입력한 이름을 확정한다.
        .onChange(of: isEditing) { wasEditing, editing in
            if wasEditing && !editing { applyDraft() }
        }
        // 편집 중에 화면이 사라져도(다른 할 일 선택 등) 입력한 이름을 잃지 않게
        .onDisappear {
            if isEditing { applyDraft() }
        }
    }

    // 체크 원. 누르면 완료/미완료가 바뀐다.
    private var checkButton: some View {
        Button {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                appState.toggleChecklist(subtask, in: modelContext)
            }
            appState.requestListFocus()
        } label: {
            ZStack {
                if subtask.isDone {
                    Circle().fill(Theme.accent)
                } else {
                    Circle().strokeBorder(Theme.subtle, lineWidth: 1.5)
                }
            }
            .frame(width: 13, height: 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(subtask.title)
        .accessibilityValue(subtask.isDone ? "완료" : "미완료")
    }

    private var titleField: some View {
        TextField("하위 할 일", text: $draft)
            .textFieldStyle(.plain)
            .font(Typography.sidebarItem)
            .foregroundStyle(Theme.ink)
            .focused($titleFocused)
            .focusedValue(\.isEditingTaskText, true)
            .onSubmit { isEditing = false }  // ↩ → 편집 끝 → onChange(of: isEditing)에서 확정
            // 커서가 빠져나가면(다른 곳 클릭) 편집 끝
            .onChange(of: titleFocused) { _, focused in
                if !focused { isEditing = false }
            }
            // .task: 뷰가 나타난 직후 한 번 실행. 지금 제목을 채우고 커서를 넣는다.
            .task {
                draft = subtask.title
                titleFocused = true
            }
    }

    // 끄는 동안 마우스 옆에 보이는 모양
    private var dragPreview: some View {
        Text(subtask.title)
            .font(Typography.sidebarItem)
            .foregroundStyle(Theme.ink)
            .padding(Metrics.s8)
            .background(Theme.sel, in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
    }

    /// 입력한 이름을 확정한다. 비우면 하위 할 일이 지워진다.
    private func applyDraft() {
        // 이미 지워졌으면 건드리지 않는다.
        guard subtask.modelContext != nil, !subtask.isDeleted else { return }
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            SubtaskEditing.rename(subtask, to: draft, in: modelContext)
        }
        save()
    }

    /// 실패하면 Persistence가 알림을 보내 메인 창에 "저장하지 못했습니다" 토스트가 뜬다.
    private func save() {
        Persistence.save(modelContext)
    }
}

/// 하위 할 일 끌어다 놓기에서 주고받는 문자열. 영구 식별자를 JSON으로 바꿔 담는다.
/// (그룹 끌기와 머리말이 달라서 서로 섞이지 않는다)
enum SubtaskDrag {
    private static let prefix = "todo-subtask:"

    static func payload(for subtask: Subtask) -> String {
        guard let data = try? JSONEncoder().encode(subtask.persistentModelID),
              let json = String(data: data, encoding: .utf8)
        else { return "" }
        return prefix + json
    }

    /// 문자열을 다시 식별자로 푼다. 우리 앱의 하위 할 일 끌기가 아니면 nil.
    static func id(from payload: String) -> PersistentIdentifier? {
        guard payload.hasPrefix(prefix) else { return nil }
        let data = Data(payload.dropFirst(prefix.count).utf8)
        return try? JSONDecoder().decode(PersistentIdentifier.self, from: data)
    }
}

#Preview("하위 할 일") {
    let container = PreviewData.makeContainer()
    let descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.title == "고객사A 운영 패치 배포" })
    let item = try? container.mainContext.fetch(descriptor).first
    VStack(alignment: .leading) {
        if let item {
            SubtaskEditor(item: item)
        }
    }
    .padding(Metrics.s24)
    .frame(width: Metrics.detailWidth, alignment: .leading)
    .background(Theme.panel)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}

#Preview("하위 할 일 없음") {
    let container = PreviewData.makeContainer()
    let descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.title == "로그인 세션 만료 오류 원인 확인" })
    let item = try? container.mainContext.fetch(descriptor).first
    VStack(alignment: .leading) {
        if let item {
            SubtaskEditor(item: item)
        }
    }
    .padding(Metrics.s24)
    .frame(width: Metrics.detailWidth, alignment: .leading)
    .background(Theme.panel)
    .modelContainer(container)
    .preferredColorScheme(.light)
}
