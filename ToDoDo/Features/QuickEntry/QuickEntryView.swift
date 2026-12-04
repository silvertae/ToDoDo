import SwiftUI
import SwiftData

/// Quick Entry 창의 내용. 다른 앱 위에 뜬 작은 카드에서 할 일 하나를 바로 만든다.
/// 창(NSPanel)은 QuickEntryPanelController가 열고 닫는다. 이 뷰는 열 때마다 새로 만들어져 빈 입력으로 시작한다.
struct QuickEntryView: View {
    /// 저장했거나 Esc를 눌렀을 때 창을 닫아 달라고 부른다.
    let onClose: () -> Void
    /// 창 담당(컨트롤러)이 "이제 닫는다"를 알려 주는 통로. 그때 열린 팝오버를 먼저 닫는다.
    var session = QuickEntrySession()

    // 앱 외관 설정(설정 창·사이드바와 같은 키). 패널 안에서도 같은 모드를 따른다.
    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // @Query: SwiftData에서 그룹 목록을 읽어 온다. 열어 둔 사이 바뀌어도 자동으로 갱신된다.
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query(sort: \TodoProject.name) private var projects: [TodoProject]

    @State private var draft = QuickEntryDraft()
    // 팝오버 세 개의 "열림" 상태. 창을 닫을 때 한꺼번에 내리려고 이 뷰가 쥔다.
    @State private var isWhenPickerPresented = false
    @State private var isDeadlinePickerPresented = false
    @State private var isGroupPickerPresented = false
    /// ↩를 빠르게 두 번 눌러도 한 번만 저장하도록 막는 깃발
    @State private var isSaving = false
    /// 저장이 실패했는지. 실패하면 창을 닫지 않고 안내 줄을 바꾼다.
    @State private var saveFailed: Bool
    /// 등장 모션용 깃발. onAppear에서 켠다.
    @State private var appeared: Bool
    @FocusState private var titleFocused: Bool

    // 창을 연 순간의 오늘·달력 (뷰가 열 때마다 새로 만들어지므로 그 순간 값이 된다)
    @State private var today = Date()
    private let calendar = Calendar.current

    /// initialSaveFailed: 프리뷰 전용. 저장 실패 안내 줄을 바로 보여 줄 때만 true로 준다.
    init(onClose: @escaping () -> Void, session: QuickEntrySession = QuickEntrySession(),
         initialSaveFailed: Bool = false) {
        self.onClose = onClose
        self.session = session
        // _saveFailed: @State 자체(포장)에 첫 값을 넣는 방법
        _saveFailed = State(initialValue: initialSaveFailed)
        // 프리뷰는 정지 화면이라 등장 모션(투명 → 보임)이 돌지 않는다. 이때는 처음부터 보이게 한다.
        _appeared = State(initialValue: initialSaveFailed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.s12) {
            titleField
            notesField
            controls
            hint
        }
        .padding(Metrics.s16)
        .frame(width: 520, alignment: .leading)
        .background(Theme.pop)
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
        // 등장: 살짝 작은 크기·투명에서 제자리로. 동작 줄이기면 투명도만.
        // (뷰를 넣고 빼는 transition 대신 값으로 바꿔, 창 크기가 처음부터 정해지게 한다)
        .scaleEffect(appeared || reduceMotion ? 1 : 0.98, anchor: .top)
        .opacity(appeared ? 1 : 0)
        // 카드 그림자가 창 가장자리에서 잘리지 않도록 둘레에 투명한 여백을 둔다
        .padding(Metrics.s24)
        // .onExitCommand: macOS에서 Esc를 눌렀을 때 불린다. 팝오버가 열려 있으면 팝오버 쪽이 먼저 받는다.
        .preferredColorScheme(appearance.colorScheme)
        .onExitCommand(perform: onClose)
        // 컨트롤러가 닫기 시작하면(단축키 다시 누름 등) 열린 팝오버를 먼저 내린다.
        .onChange(of: session.isClosing) { _, isClosing in
            guard isClosing else { return }
            isWhenPickerPresented = false
            isDeadlinePickerPresented = false
            isGroupPickerPresented = false
        }
        .onAppear {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) { appeared = true }
            titleFocused = true
            // 창이 key가 되기 전에 불리면 포커스가 무시될 수 있어 다음 차례에 한 번 더 준다.
            Task { @MainActor in titleFocused = true }
        }
    }

    // MARK: - 줄들

    private var titleField: some View {
        TextField("새 할 일", text: $draft.title)
            .textFieldStyle(.plain)
            .font(Typography.detailTitle)
            .tracking(Typography.detailTitleTracking)
            .foregroundStyle(Theme.ink)
            .focused($titleFocused)
            .onSubmit(submit)
    }

    private var notesField: some View {
        // axis: .vertical — 여러 줄로 늘어나는 입력칸. ↩는 onSubmit(저장), ⌥↩는 줄바꿈이다.
        TextField("메모", text: $draft.notes, axis: .vertical)
            .textFieldStyle(.plain)
            .lineLimit(1...4)
            .font(Typography.taskTitle)
            .foregroundStyle(Theme.muted)
            .onSubmit(submit)
    }

    /// 날짜·그룹과 태그 입력을 두 줄에 배치한다.
    private var controls: some View {
        VStack(alignment: .leading, spacing: Metrics.s8) {
            HStack(spacing: Metrics.s16) {
                labeled("언제") {
                    DateFieldButton(title: "언제 할지", date: $draft.whenDate,
                                    today: today, calendar: calendar, display: dueText.detailWhen,
                                    isPresented: $isWhenPickerPresented, isSomeday: $draft.isSomeday)
                }
                labeled("마감") {
                    DateFieldButton(title: "마감", date: $draft.deadline,
                                    today: today, calendar: calendar, display: dueText.detailWhen,
                                    isPresented: $isDeadlinePickerPresented)
                }
                Spacer(minLength: 0)
                GroupPickerButton(location: locationBinding, groups: groups, projects: projects,
                                  isPresented: $isGroupPickerPresented)
            }
            TextField("태그, 쉼표로 구분", text: $draft.tagText)
                .textFieldStyle(.plain)
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.ink)
                .onSubmit(submit)
        }
    }

    @ViewBuilder
    private var hint: some View {
        if saveFailed {
            // 빨간색은 그룹 색 전용이라 쓰지 않는다. 기본 글자색으로 눈에 띄게 한다.
            Text("저장하지 못했습니다 · ↩ 다시 시도 · esc 닫기")
                .font(Typography.caption)
                .foregroundStyle(Theme.ink)
        } else {
            Text("↩ 저장 · esc 닫기")
                .font(Typography.mono)
                .foregroundStyle(Theme.subtle)
        }
    }

    /// 작은 회색 라벨 + 값
    private func labeled<Value: View>(_ label: String, @ViewBuilder value: () -> Value) -> some View {
        HStack(spacing: Metrics.s8) {
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(Theme.subtle)
            value()
        }
        .fixedSize()
    }

    // MARK: - 값 연결

    private var dueText: DueText { DueText(today: today, calendar: calendar) }

    private var locationBinding: Binding<TaskLocation> {
        Binding(
            get: {
                if let project = projects.first(where: { $0.persistentModelID == draft.projectID }) {
                    return .project(project)
                }
                if let group = groups.first(where: { $0.persistentModelID == draft.groupID }) {
                    return .group(group)
                }
                return .unclassified
            },
            set: { location in
                draft.projectID = nil
                draft.groupID = nil
                switch location {
                case .unclassified: break
                case .group(let group): draft.groupID = group.persistentModelID
                case .project(let project): draft.projectID = project.persistentModelID
                }
            }
        )
    }

    // MARK: - 저장

    /// ↩: 어느 칸에서 누르든 저장하고 닫는다.
    /// 한글 조합 중에 ↩를 누르면 마지막 음절이 아직 draft에 안 들어왔을 수 있다.
    /// 그래서 한 차례 미뤄(다음 메인 스레드 차례), 조합이 끝난 값을 읽어 저장한다.
    /// isSaving: 미뤄 둔 저장이 끝나기 전에 ↩가 또 오면 무시한다 (두 번 저장 방지).
    private func submit() {
        guard !isSaving else { return }
        isSaving = true
        Task { @MainActor in
            // 제목이 비어 저장하지 않았으면 다시 ↩를 받을 수 있게 깃발을 내린다.
            guard draft.canSave else { isSaving = false; return }
            // do/catch: try가 던진 오류를 catch에서 받는다 (JS의 try/catch와 같다)
            do {
                try draft.save(groups: groups, projects: projects, calendar: calendar, in: modelContext)
                onClose()
            } catch {
                // 저장 실패: 창과 입력값은 그대로 두고, 다시 ↩를 받을 수 있게 한다.
                saveFailed = true
                isSaving = false
            }
        }
    }
}

#Preview("Quick Entry 다크") {
    QuickEntryView(onClose: {})
        .modelContainer(PreviewData.makeContainer())
        .background(Theme.panel)
        .preferredColorScheme(.dark)
}

#Preview("Quick Entry 라이트") {
    QuickEntryView(onClose: {})
        .modelContainer(PreviewData.makeContainer())
        .background(Theme.panel)
        .preferredColorScheme(.light)
}

#Preview("저장 실패 · 다크") {
    QuickEntryView(onClose: {}, initialSaveFailed: true)
        .modelContainer(PreviewData.makeContainer())
        .background(Theme.panel)
        .preferredColorScheme(.dark)
}

#Preview("저장 실패 · 라이트") {
    QuickEntryView(onClose: {}, initialSaveFailed: true)
        .modelContainer(PreviewData.makeContainer())
        .background(Theme.panel)
        .preferredColorScheme(.light)
}
