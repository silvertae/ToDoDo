import SwiftData

/// 스키마 버전 1. 지금의 모델 4개를 그대로 가리킨다.
/// (VersionedSchema: SwiftData가 "이 저장소는 몇 번째 모델 구조인가"를 알 수 있게 붙이는 버전표.)
/// 나중에 모델을 바꿀 때 SchemaV2를 추가하고 마이그레이션 단계를 이어 붙이려고 미리 둔다.
///
/// 주의: 모델을 바꾸기 "전에" 지금의 모델 클래스 4개를 `extension SchemaV1` 안의 중첩 타입으로
/// 먼저 얼려 두어야 한다. 그러지 않으면 V1과 V2가 같은 구조(체크섬)로 보여서
/// 실제 저장소의 마이그레이션이 실패한다. 얼린 다음에야 SchemaV2와 이행 단계를 추가한다.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [TodoGroup.self, TodoItem.self, Subtask.self, TodoTag.self]
    }
}
