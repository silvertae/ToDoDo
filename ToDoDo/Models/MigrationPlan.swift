import SwiftData

/// 버전 간 이동 순서를 적어 두는 계획표(SchemaMigrationPlan).
/// 지금은 버전이 V1 하나뿐이라 stages가 비어 있다. 스키마가 바뀔 때 여기에 단계를 추가한다.
enum AppMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
