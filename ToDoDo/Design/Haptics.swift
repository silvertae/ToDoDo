import AppKit

/// 트랙패드 햅틱. 트랙패드가 없는 기기(외장 마우스만 쓰는 Mac 등)에서는 아무 일도 일어나지 않는다.
/// AppKit이 필요해서 화면(UI) 쪽에서만 부른다. AppState처럼 단위 테스트되는 로직에서는 부르지 않는다.
enum Haptics {
    static func tap() {
        // NSHapticFeedbackManager: macOS의 햅틱 엔진. .alignment는 "딱 맞아 들어가는" 약한 진동.
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}
