import SwiftUI

/// 그룹 색 팔레트 (docs/design-tokens.md). 모델 파일은 건드리지 않고 여기서 확장한다.
extension GroupColor {
    var color: Color {
        switch self {
        case .lavender: return Color(hex: 0x5E6AD2)
        case .blue: return Color(hex: 0x4C8DFF)
        case .teal: return Color(hex: 0x2FB5C9)
        case .green: return Color(hex: 0x3FB97A)
        case .yellow: return Color(hex: 0xE0B23A)
        case .orange: return Color(hex: 0xF2A33A)
        case .red: return Color(hex: 0xE5534B)
        case .purple: return Color(hex: 0xC266D9)
        }
    }

    var label: String {
        switch self {
        case .lavender: return "라벤더"
        case .blue: return "파랑"
        case .teal: return "청록"
        case .green: return "초록"
        case .yellow: return "노랑"
        case .orange: return "주황"
        case .red: return "빨강"
        case .purple: return "보라"
        }
    }
}
