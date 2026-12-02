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
    }
}
