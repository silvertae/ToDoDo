import SwiftUI
import AppKit

/// 색 토큰. 값은 docs/design-tokens.md 그대로 (다크 / 라이트).
enum Theme {
    static let bg = Color(light: 0xFFFFFF, dark: 0x010102)
    static let side = Color(light: 0xF5F6F6, dark: 0x0F1011)
    static let panel = Color(light: 0xF6F7F7, dark: 0x0F1011)
    static let card = Color(light: 0xFFFFFF, dark: 0x0F1011)
    static let editorSurface = Color(light: 0xFFFFFF, dark: 0x252832)
    static let raise = Color(light: 0xF5F6F6, dark: 0x141516)
    static let sel = Color(light: 0xEBECF0, dark: 0x18191A)
    static let pop = Color(light: 0xFFFFFF, dark: 0x18191A)
    static let line = Color(light: 0xE4E5E9, dark: 0x23252A)
    static let line2 = Color(light: 0xD5D7DC, dark: 0x34343A)
    static let ink = Color(light: 0x0B0B0C, dark: 0xF7F8F8)
    static let muted = Color(light: 0x3C3F45, dark: 0xD0D6E0)
    static let subtle = Color(light: 0x6B6F76, dark: 0x8A8F98)
    static let off = Color(light: 0xD5D7DC, dark: 0x34343A)
    static let accent = Color(light: 0x5E6AD2, dark: 0x5E6AD2)
    static let accentHover = Color(light: 0x828FFF, dark: 0x828FFF)
    /// 강조색 위 글자·토글 손잡이
    static let onAccent = Color(light: 0xFFFFFF, dark: 0xFFFFFF)
    /// 선택된 줄 안쪽 테두리 (accent, 불투명도 0.5)
    static let focusRing = Color(light: 0x5E6AD2, dark: 0x5E6AD2, alpha: 0.5)
}

extension Color {
    /// 라이트/다크 값을 각각 받아 화면 모양에 따라 자동으로 바뀌는 색.
    /// NSColor(name:dynamicProvider:)는 그릴 때마다 현재 appearance로 클로저를 부른다.
    init(light: UInt32, dark: UInt32, alpha: Double = 1) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light, alpha: alpha)
        })
    }

    /// 단일 hex 값(0xRRGGBB)의 고정 색.
    init(hex: UInt32, alpha: Double = 1) {
        self.init(nsColor: NSColor(hex: hex, alpha: alpha))
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: Double = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: CGFloat(alpha)
        )
    }
}
