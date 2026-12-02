import SwiftUI

/// 모션 토큰. 튀김 없는 스프링, 0.2초 안팎.
enum Motion {
    /// 뷰에서 `@Environment(\.accessibilityReduceMotion)` 값을 넘긴다.
    /// "동작 줄이기"가 켜져 있으면 nil(애니메이션 없음, 즉시 전환).
    static func standard(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: 0.2)
    }
}
