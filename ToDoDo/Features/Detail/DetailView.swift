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
               !item.isDeleted {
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

/// 선택된 할 일의 내용. 제목·메모·날짜·중요도·고정·그룹은 편집 가능 (태그·하위 할 일은 다음 작업).
private struct DetailContent: View {
    // @Bindable: 모델 속성에 $item.title 같은 바인딩(양방향 연결)을 만들 수 있게 한다.
    @Bindable var item: TodoItem
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // @Query: 저장된 그룹을 order 순으로 읽어 온다 (그룹 고르기 메뉴용)
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    // @FocusState: 어떤 입력창에 커서가 있는지 나타내는 값
    @FocusState private var titleFocused: Bool
    /// 제목을 입력 칸(TextField)으로 보여 줄지. false면 글자(Text)로 보여 주고, 누르면 편집 시작.
    @State private var isEditingTitle = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.s24) {
                titleBlock
                fields
                subtasks
                notes
            }
            .padding(.horizontal, Metrics.s24)
            .padding(.top, Metrics.s32)
            .padding(.bottom, Metrics.s24)
        }
        .onAppear {
            // 방금 만든(제목이 빈) 할 일만 바로 제목 입력 칸을 연다.
            // 기존 할 일은 글자로만 보여 줘서, 창이 열릴 때 제목이 자동으로
            // 포커스·전체 선택되는 일(macOS가 첫 입력 칸에 포커스를 줌)을 막는다.
            isEditingTitle = item.title.isEmpty
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: Metrics.s8) {
            GroupPickerButton(group: $item.group, groups: groups)
            if isEditingTitle {
                // axis: .vertical — 긴 제목은 여러 줄로 늘어난다
                TextField("제목 없음", text: $item.title, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(Typography.detailTitle)
                    .tracking(Typography.detailTitleTracking)
                    .foregroundStyle(Theme.ink)
                    .focused($titleFocused)
                    .onAppear { titleFocused = true }
                    .onSubmit { titleFocused = false }
                    // 포커스가 빠지면 다시 글자로 보여 준다
                    .onChange(of: titleFocused) { _, focused in
                        if !focused { isEditingTitle = false }
                    }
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

    private var fields: some View {
        VStack(spacing: 0) {
            field("언제 할지") {
                DateFieldButton(
                    title: "언제 할지", date: $item.whenDate,
                    today: appState.today, calendar: appState.calendar,
                    display: appState.dueText.detailWhen
                )
            }
            field("마감") {
                DateFieldButton(
                    title: "마감", date: $item.deadline,
                    today: appState.today, calendar: appState.calendar,
                    display: appState.dueText.detailDeadline
                )
                .fontWeight(item.deadline == nil ? .regular : .medium)
            }
            field("중요도") { PriorityPicker(priority: $item.priority) }
            field("태그") {
                let tags = item.sortedTags.map { "#\($0.name)" }.joined(separator: "  ")
                valueText(tags.isEmpty ? "없음" : tags)
            }
            field("상단 고정") { pinIndicator }
        }
    }

    // 라벨 + 값 한 줄 (아래 구분선)
    private func field<Value: View>(_ label: String, @ViewBuilder value: () -> Value) -> some View {
        HStack(spacing: 0) {
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(Theme.subtle)
                .frame(width: 76, alignment: .leading)
            value()
            Spacer(minLength: 0)
        }
        .padding(.vertical, Metrics.s8)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    private func valueText(_ text: String) -> Text {
        Text(text)
            .font(Typography.sidebarItem)
            .foregroundStyle(Theme.ink)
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

    @ViewBuilder
    private var subtasks: some View {
        let list = item.sortedSubtasks
        if !list.isEmpty {
            let progress = item.subtaskProgress
            VStack(alignment: .leading, spacing: Metrics.s8) {
                sectionLabel("하위 할 일 · \(progress.done)/\(progress.total)")
                ForEach(list) { sub in
                    HStack(spacing: Metrics.s8) {
                        ZStack {
                            if sub.isDone {
                                Circle().fill(Theme.accent)
                            } else {
                                Circle().strokeBorder(Theme.subtle, lineWidth: 1.5)
                            }
                        }
                        .frame(width: 13, height: 13)
                        Text(sub.title)
                            .font(Typography.sidebarItem)
                            .foregroundStyle(Theme.muted)
                            .strikethrough(sub.isDone)
                    }
                    .opacity(sub.isDone ? 0.6 : 1)
                }
            }
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: Metrics.s8) {
            sectionLabel("메모")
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

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Typography.caption.weight(.medium))
            .tracking(Typography.sectionLabelTracking)
            .foregroundStyle(Theme.subtle)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    DetailView()
        .environment(PreviewData.sampleState(in: container))
        .modelContainer(container)
        .frame(width: Metrics.detailWidth, height: 800)
}
