import SwiftUI

/// 외관 모드: 시스템 / 라이트 / 다크. rawValue(String)로 저장해도 된다.
enum AppearanceMode: String, CaseIterable {
    case system, light, dark

    /// `.preferredColorScheme`에 넘길 값. nil이면 시스템을 따른다.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// 지금 보이는 모드의 반대로 바꾼다 (⌘⇧L용).
    func toggled(current: ColorScheme) -> AppearanceMode {
        current == .dark ? .light : .dark
    }
}
