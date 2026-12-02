import SwiftUI
import SwiftData
import AppKit
import Combine  // .receive(on:) 사용

/// 메뉴 명령(⌘N, ⌘1~4, ⌘⇧L)이 부를 동작 묶음. RootView가 만들어 메뉴 쪽으로 넘긴다.
struct ShellActions {
    let newItem: () -> Void
    let showList: (SmartList) -> Void
    let toggleAppearance: () -> Void
}

extension FocusedValues {
    // @Entry: 포커스된 창(scene)이 메뉴 명령에 값을 건네는 통로를 만든다.
    @Entry var shellActions: ShellActions?
}

/// 3단 화면: 사이드바 → 할 일 목록 → 상세.
struct RootView: View {
    // @State: 이 뷰가 소유하는 상태. AppState 객체를 한 번만 만들고 유지한다.
    @State private var appState: AppState
    // @AppStorage: UserDefaults에 저장되는 값 (앱을 껐다 켜도 유지)
    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query private var tags: [TodoTag]

    init(appState: AppState = AppState()) {
        // @State의 초기값을 바깥에서 받을 때는 _이름 = State(initialValue:) 형태로 넣는다.
        _appState = State(initialValue: appState)
    }

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .toolbar(removing: .sidebarToggle)  // 사이드바 접기 버튼을 숨긴다 (사이드바 쪽에 붙여야 적용됨)
                .navigationSplitViewColumnWidth(Metrics.sidebarWidth)
        } content: {
            TaskListView()
                .navigationSplitViewColumnWidth(min: 420, ideal: 684)
        } detail: {
            DetailView()
                .navigationSplitViewColumnWidth(Metrics.detailWidth)
        }
        .environment(appState)  // 하위 뷰들이 @Environment(AppState.self)로 꺼내 쓴다
        .preferredColorScheme(appearance.colorScheme)
        .focusedSceneValue(\.shellActions, actions)
        // 그룹·태그가 늘거나 줄면, 선택한 그룹·태그가 사라졌는지 확인한다.
        .onChange(of: groups.count) {
            appState.validateSidebar(groups: groups, tags: tags)
        }
        .onChange(of: tags.count) {
            appState.validateSidebar(groups: groups, tags: tags)
        }
        // 자정이 지나거나 앱으로 돌아오면 "오늘"을 다시 계산한다.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            appState.refreshToday()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            appState.refreshToday()
        }
        // 앱이 꺼지기 직전에 한 번 저장한다 (제목·메모·완료 편집이 자동 저장만 믿지 않도록).
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            try? modelContext.save()
        }
    }

    private var actions: ShellActions {
        ShellActions(
            newItem: {
                withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                    _ = appState.makeNewItem(in: modelContext, groups: groups, tags: tags)
                }
            },
            showList: { list in appState.sidebar = .smart(list) },
            toggleAppearance: { appearance = appearance.toggled(current: colorScheme) }
        )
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
