import SwiftUI
import SwiftData
import AppKit
import Combine  // .receive(on:) 사용

/// 메뉴 명령(⌘N, ⌘1~4, ⌘⇧L, ⌘T·⌘D·⌘P·⌘⇧M)이 부를 동작 묶음. RootView가 만들어 메뉴 쪽으로 넘긴다.
struct ShellActions {
    let newItem: () -> Void
    let showList: (SmartList) -> Void
    let toggleAppearance: () -> Void
    /// 선택된 할 일이 있는지. 없으면 "할 일" 메뉴 항목이 모두 비활성이다.
    let hasSelection: Bool
    let sendToToday: () -> Void
    let editDeadline: () -> Void
    /// 선택된 할 일이 고정돼 있는지. 메뉴 글자("고정"/"고정 해제")에 쓴다.
    let isPinned: Bool
    let togglePin: () -> Void
    let moveToGroup: () -> Void
    let openSearch: () -> Void
}

extension FocusedValues {
    // @Entry: 포커스된 창(scene)이 메뉴 명령에 값을 건네는 통로를 만든다.
    @Entry var shellActions: ShellActions?
}

/// 사이드바와 할 일 목록. 편집 카드는 목록 안에서 열린다.
struct RootView: View {
    // @State: 이 뷰가 소유하는 상태. AppState 객체를 한 번만 만들고 유지한다.
    @State private var appState: AppState
    @State private var paneLayout: PaneLayout
    @State private var inlineEditor: InlineTaskEditor?
    // @AppStorage: UserDefaults에 저장되는 값 (앱을 껐다 켜도 유지)
    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query private var projects: [TodoProject]
    @Query private var tags: [TodoTag]

    init(appState: AppState = AppState(), paneLayout: PaneLayout = PaneLayout()) {
        // @State의 초기값을 바깥에서 받을 때는 _이름 = State(initialValue:) 형태로 넣는다.
        _appState = State(initialValue: appState)
        _paneLayout = State(initialValue: paneLayout)
    }

    var body: some View {
        MainPaneSplit(layout: $paneLayout, inlineEditor: $inlineEditor, addItem: addItem)
        .overlay { LiftedTaskOverlay() }
        // 검색 창: 메인 화면 위에 띄운다. 바깥은 투명한 클릭 영역(어둡게 덮지 않는다).
        .overlay(alignment: .top) {
            if appState.isSearchPresented {
                SearchPalette(onOpenResult: dismissEditor)
                    // 등장·사라짐: 살짝 작아지며 옅어짐. 동작 줄이기면 투명도만.
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: appState.isSearchPresented)
        .environment(appState)  // 하위 뷰들이 @Environment(AppState.self)로 꺼내 쓴다
        .preferredColorScheme(appearance.colorScheme)
        .focusedSceneValue(\.shellActions, actions)
        .onChange(of: undoManager, initial: true) { _, manager in
            appState.undoManager = manager
        }
        // 그룹·태그가 늘거나 줄면, 선택한 그룹·태그가 사라졌는지 확인한다.
        .onChange(of: groups.count) {
            appState.validateSidebar(groups: groups, tags: tags, projects: projects)
        }
        .onChange(of: tags.map(\.persistentModelID)) {
            appState.validateSidebar(groups: groups, tags: tags, projects: projects)
        }
        .onChange(of: projects.map(\.persistentModelID)) {
            appState.validateSidebar(groups: groups, tags: tags, projects: projects)
        }
        // 자정이 지나거나 앱으로 돌아오면 "오늘"을 다시 계산한다.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            appState.refreshToday()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            appState.refreshToday()
        }
        // 어디서든 저장이 실패하면(Persistence.saveDidFail) 목록 아래에 "저장하지 못했습니다"를 띄운다.
        // receive(on:): 게시한 동작이 끝난 뒤 메인 스레드 차례에 받아, 그 동작이 알림을 지우는 것보다 늦게 띄운다.
        .onReceive(NotificationCenter.default.publisher(for: Persistence.saveDidFail).receive(on: RunLoop.main)) { _ in
            appState.showSaveFailure()
        }
        // 앱이 꺼지기 직전에 한 번 저장한다 (제목·메모·완료 편집이 자동 저장만 믿지 않도록).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            try? modelContext.save()
        }
    }

    /// 선택된 할 일. 지워졌거나 지금 목록에 보이지 않으면 nil (메뉴가 늦게 꺼져도 보이지 않는 할 일을 고치지 않게).
    /// model(for:)는 지워진 객체도 돌려줄 수 있어 fetch로 찾는다 (#Predicate: 조건을 코드로 쓰는 매크로).
    private func selectedItem() -> TodoItem? {
        guard let id = appState.selectedItemID, appState.isSelectionVisible else { return nil }
        var descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.persistentModelID == id && $0.deletedAt == nil })
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first
    }

    private var actions: ShellActions {
        ShellActions(
            newItem: addItem,
            showList: { list in
                appState.isSearchPresented = false
                dismissEditor()
                appState.sidebar = .smart(list)
                appState.requestListFocus()
            },
            toggleAppearance: { appearance = appearance.toggled(current: colorScheme) },
            // 메뉴 활성 여부는 선택 ID만 본다. 실제 동작은 아래에서 fetch로 다시 확인한다.
            // 검색 창이 열려 있는 동안엔 뒤쪽 목록을 건드리지 않도록 비활성.
            // 목록에서 제목을 고치는 중에도 비활성 (⌘T·⌘D·⌘P·⌘⇧M이 글자 칸 대신 할 일을 바꾸지 않게).
            // 선택한 할 일이 지금 목록에 보일 때만 켠다 (다른 목록으로 빠진 할 일을 단축키가 고치지 않게).
            hasSelection: appState.isSelectionVisible && !appState.isSearchPresented
                && !appState.isEditingListTitle,
            sendToToday: {
                guard let item = selectedItem() else { return }
                withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                    appState.sendToToday(item, in: modelContext)
                }
            },
            editDeadline: {
                openEditorPopover(.deadline)
            },
            isPinned: selectedItem()?.isPinned ?? false,
            togglePin: {
                guard let item = selectedItem() else { return }
                withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                    appState.togglePin(item, in: modelContext)
                }
            },
            moveToGroup: {
                openEditorPopover(.group)
            },
            openSearch: { appState.isSearchPresented = true }
        )
    }

    private func addItem() {
        appState.isSearchPresented = false
        dismissEditor()
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            _ = appState.makeNewItem(in: modelContext, groups: groups, tags: tags, projects: projects)
        }
    }

    private func openEditorPopover(_ popover: AppState.DetailPopover) {
        guard let item = selectedItem() else { return }
        let id = item.persistentModelID
        inlineEditor = InlineTaskEditor(itemID: id, list: appState.sidebar, focusesTitle: false, revealsRow: true)
        appState.detailPopover = popover
    }

    private func dismissEditor() {
        inlineEditor = nil
        appState.detailPopover = nil
    }
}

#Preview("다크") {
    let container = PreviewData.makeContainer()
    RootView(appState: PreviewData.sampleState(in: container))
        .modelContainer(container)
        .preferredColorScheme(.dark)
        .frame(width: 1280, height: 800)
}

#Preview("라이트") {
    let container = PreviewData.makeContainer()
    RootView(appState: PreviewData.sampleState(in: container))
        .modelContainer(container)
        .preferredColorScheme(.light)
        .frame(width: 1280, height: 800)
}

#Preview("목록만 보기") {
    let container = PreviewData.makeContainer()
    var layout = PaneLayout()
    layout.toggle(.sidebar)
    return RootView(appState: PreviewData.sampleState(in: container), paneLayout: layout)
        .modelContainer(container)
        .frame(width: 684, height: 640)
}

#Preview("좁은 창") {
    let container = PreviewData.makeContainer()
    RootView(appState: PreviewData.sampleState(in: container))
        .modelContainer(container)
        .preferredColorScheme(.dark)
        .frame(width: PaneLayout().minimumWidth, height: 420)
}
