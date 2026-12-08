import SwiftUI
import SwiftData
import KeyboardShortcuts

@main
struct ToDoDoApp: App {
    // 앱 전체가 공유하는 저장소. 메인 창과 Quick Entry 창이 같은 것을 쓴다.
    private let container: ModelContainer
    /// 전역 단축키(⌃⌥Space)로 여는 Quick Entry 창 담당
    private let quickEntry: QuickEntryPanelController
    /// 마감 알림 예약 담당. 저장·설정 변경을 지켜보며 알림을 다시 짠다.
    private let notifier: DeadlineNotifier

    // init: 앱이 시작될 때 한 번 불린다. 저장소와 Quick Entry 창 담당을 만들고 단축키를 등록한다.
    init() {
        let container: ModelContainer
        // 샘플 저장소와 테스트에서는 알림과 외부 자동화를 끈다.
        // (샘플 마감이 실제 알림을 덮어쓰거나, 테스트가 알림 권한을 묻지 않게)
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        var shouldStartIntegrations = !isTesting
        do {
            if isTesting {
                container = try AppSchema.makeContainer(inMemory: true)
            } else {
                #if DEBUG
                if UserDefaults.standard.bool(forKey: "sampleStore") {
                    let url = URL.applicationSupportDirectory.appending(path: "ToDoDo-sample.store")
                    container = try AppSchema.makeContainer(url: url)
                    _ = try SampleData.seedIfEmpty(count: 1000, in: container.mainContext, now: Date(), calendar: .current)
                    shouldStartIntegrations = false
                } else {
                    container = try AppSchema.makeContainer(inMemory: false)
                }
                #else
                container = try AppSchema.makeContainer(inMemory: false)
                #endif
            }
        } catch {
            // 만들지 못하면 앱을 계속할 수 없으므로 fatalError.
            fatalError("ModelContainer 생성 실패: \(error)")
        }
        let controller = QuickEntryPanelController(container: container)
        self.container = container
        self.quickEntry = controller
        let notifier = DeadlineNotifier(container: container)
        self.notifier = notifier
        if shouldStartIntegrations {
            CreateAutomationTaskIntent.context = container.mainContext
            notifier.start()
        }
        // 다른 앱을 쓰는 중에도 단축키를 떼는 순간 불린다.
        KeyboardShortcuts.onKeyUp(for: .quickEntry) { controller.toggle() }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
        .windowToolbarStyle(.unifiedCompact(showsTitle: false))
        // .commands: 메뉴 막대에 명령(단축키 포함)을 추가한다.
        .commands { ShellCommands() }

        // Settings: ⌘, 로 열리는 설정 창. 메뉴의 "설정…" 항목은 시스템이 만들어 준다.
        Settings { SettingsView() }
    }
}

/// 단축키: ⌘N 새 할 일, ⌘1~⌘4 자동 목록, ⌘⇧L 외관 전환,
/// "할 일" 메뉴의 ⌘T 오늘로·⌘D 마감 정하기·⌘P 고정·⌘⇧M 그룹 이동.
struct ShellCommands: Commands {
    // @FocusedValue: 지금 앞에 있는 창의 RootView가 건넨 동작을 받는다. 창이 없으면 nil.
    @FocusedValue(\.shellActions) private var actions
    @FocusedValue(\.isEditingTaskText) private var isEditingTaskText

    var body: some Commands {
        // 기본 "새로 만들기" 메뉴 항목을 새 할 일로 바꾼다.
        CommandGroup(replacing: .newItem) {
            Button("새 할 일") { actions?.newItem() }
                .keyboardShortcut("n")
                .disabled(actions == nil)
        }
        // 보기 메뉴의 사이드바 항목 앞에 넣는다.
        CommandGroup(before: .sidebar) {
            Button("찾기") { actions?.openSearch() }
                .keyboardShortcut("k")
                .disabled(actions == nil)
            Button("찾기") { actions?.openSearch() }
                .keyboardShortcut("f")
                .disabled(actions == nil)
            Divider()
            // zip: 목록과 단축키 숫자를 짝지어 돌린다 (오늘=1 … Logbook=4)
            ForEach(Array(zip([SmartList.today, .upcoming, .pinned, .logbook], ["1", "2", "3", "4"])), id: \.0) { list, key in
                Button(list.title) { actions?.showList(list) }
                    .keyboardShortcut(KeyEquivalent(Character(key)))
                    .disabled(actions == nil)
            }
            Divider()
            Button("외관 전환") { actions?.toggleAppearance() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                .disabled(actions == nil)
            Divider()
        }
        // 기본 "페이지 설정…(⌘⇧P)"·"프린트…(⌘P)"를 비운다. ⌘P를 고정에 쓰기 때문.
        // (⌘T "서체 보기"는 TextFormattingCommands를 넣어야 생기는 항목이라 이 앱에는 없어 그대로 둔다.)
        CommandGroup(replacing: .printItem) {}
        // CommandMenu: 메뉴 막대에 새 메뉴("할 일")를 하나 더 만든다.
        CommandMenu("할 일") {
            Button("오늘로") { performTaskCommand(actions?.sendToToday) }
                .keyboardShortcut("t")
                .disabled(!canPerformTaskCommand)
            Button("마감 정하기") { performTaskCommand(actions?.editDeadline) }
                .keyboardShortcut("d")
                .disabled(!canPerformTaskCommand)
            Button(actions?.isPinned == true ? "고정 해제" : "고정") { performTaskCommand(actions?.togglePin) }
                .keyboardShortcut("p")
                .disabled(!canPerformTaskCommand)
            Button("그룹 또는 프로젝트로 이동") { performTaskCommand(actions?.moveToGroup) }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                .disabled(!canPerformTaskCommand)
        }
    }

    private var canPerformTaskCommand: Bool {
        actions?.hasSelection == true && isEditingTaskText != true
    }

    private func performTaskCommand(_ action: (() -> Void)?) {
        guard canPerformTaskCommand, !TaskShortcutFocus.isEditingText else { return }
        action?()
    }
}
