import Foundation
import SwiftData

/// 앱에서 쓰는 모델 목록과 컨테이너 생성을 한곳에 모은다.
enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        TodoGroup.self, TodoItem.self, Subtask.self, TodoTag.self,
    ]

    /// inMemory가 true면 디스크에 저장하지 않는다(테스트·프리뷰용).
    static func makeContainer(inMemory: Bool) throws -> ModelContainer {
        let schema = Schema(models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
