import Foundation

/// 중요도. rawValue(Int)로 저장되므로 숫자 순서를 바꾸지 않는다.
enum Priority: Int, CaseIterable {
    case none = 0, low, medium, high

    var label: String {
        switch self {
        case .none: "없음"
        case .low: "낮음"
        case .medium: "보통"
        case .high: "높음"
        }
    }
}
