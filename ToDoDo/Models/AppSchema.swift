import Foundation
import SwiftData

/// 앱에서 쓰는 모델 목록과 컨테이너 생성을 한곳에 모은다.
enum AppSchema {
    static var models: [any PersistentModel.Type] { SchemaV1.models }

    /// inMemory가 true면 디스크에 저장하지 않는다(테스트·프리뷰용). false면 기본 경로에 저장한다.
    static func makeContainer(inMemory: Bool) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, migrationPlan: AppMigrationPlan.self, configurations: [config])
    }

    /// 지정한 경로에 디스크 저장소를 만든다(저장소 재오픈 테스트용).
    static func makeContainer(url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let config = ModelConfiguration(schema: schema, url: url)
        return try ModelContainer(for: schema, migrationPlan: AppMigrationPlan.self, configurations: [config])
    }
}
