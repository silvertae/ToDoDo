import SwiftUI
import SwiftData

@main
struct ToDoDoApp: App {
    // 앱 전체가 공유하는 저장소. 만들지 못하면 앱을 계속할 수 없으므로 fatalError.
    private let container: ModelContainer = {
        do {
            return try AppSchema.makeContainer(inMemory: false)
        } catch {
            fatalError("ModelContainer 생성 실패: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
        .windowStyle(.hiddenTitleBar)
        // .commands: 메뉴 막대에 명령(단축키 포함)을 추가한다.
        .commands { ShellCommands() }
    }
}

/// 이 계획 범위의 단축키: ⌘N 새 할 일, ⌘1~⌘4 자동 목록, ⌘⇧L 외관 전환.
struct ShellCommands: Commands {
    // @FocusedValue: 지금 앞에 있는 창의 RootView가 건넨 동작을 받는다. 창이 없으면 nil.
    @FocusedValue(\.shellActions) private var actions

    var body: some Commands {
        // 기본 "새로 만들기" 메뉴 항목을 새 할 일로 바꾼다.
        CommandGroup(replacing: .newItem) {
            Button("새 할 일") { actions?.newItem() }
                .keyboardShortcut("n")
                .disabled(actions == nil)
        }
        // 보기 메뉴의 사이드바 항목 앞에 넣는다.
        CommandGroup(before: .sidebar) {
            // zip: 목록과 단축키 숫자를 짝지어 돌린다 (오늘=1 … Logbook=4)
            ForEach(Array(zip(SmartList.allCases, ["1", "2", "3", "4"])), id: \.0) { list, key in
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
    }
}
