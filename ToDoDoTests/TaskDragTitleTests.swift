import SwiftUI
import Testing
@testable import ToDoDo

@MainActor
struct TaskDragTitleTests {
    @Test func 짧은_제목과_여러_줄_제목의_블록_높이는_같다() {
        let short = NSHostingView(rootView: TaskDragTitle(title: "할 일"))
        let long = NSHostingView(rootView: TaskDragTitle(title: String(repeating: "긴 제목\n", count: 40)))

        #expect(short.fittingSize.height == 32)
        #expect(long.fittingSize.height == short.fittingSize.height)
    }
}
