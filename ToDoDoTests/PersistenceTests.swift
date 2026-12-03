import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct PersistenceTests {
    /// 저장하는 동안 saveDidFail 알림을 몇 번 받았는지 센다.
    private func countFailures(_ body: () -> Void) -> Int {
        var count = 0
        // queue: nil → 게시한 자리에서 바로(동기로) 불린다
        let token = NotificationCenter.default.addObserver(
            forName: Persistence.saveDidFail, object: nil, queue: nil) { _ in count += 1 }
        body()
        NotificationCenter.default.removeObserver(token)
        return count
    }

    @Test func 실패하면_false와_알림() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        var result = true
        let count = countFailures { result = Persistence.save(context, commit: failingCommit) }
        #expect(result == false)
        #expect(count == 1)
    }

    @Test func 성공하면_true와_알림_없음() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        context.insert(TodoItem())
        var result = false
        let count = countFailures { result = Persistence.save(context) }
        #expect(result == true)
        #expect(count == 0)
        #expect(!context.hasChanges)
    }
}
