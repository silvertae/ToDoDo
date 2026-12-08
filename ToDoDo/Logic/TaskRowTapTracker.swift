import CoreGraphics
import Foundation

/// 목록 줄의 클릭을 즉시 선택으로 처리하고, 더블클릭 간격 안의 연속 클릭은 편집 열기로 판별한다.
struct TaskRowTapTracker {
    enum Action: Equatable {
        case select
        case expand
    }

    static let maxDoubleClickDistance: CGFloat = 10

    private var lastTap: (location: CGPoint, timestamp: TimeInterval)?

    mutating func registerTap(at location: CGPoint, timestamp: TimeInterval,
                              doubleClickInterval: TimeInterval) -> Action {
        if let previous = lastTap {
            let elapsed = timestamp - previous.timestamp
            let distance = hypot(location.x - previous.location.x, location.y - previous.location.y)
            if elapsed >= 0, elapsed <= doubleClickInterval, distance <= Self.maxDoubleClickDistance {
                lastTap = nil
                return .expand
            }
        }
        lastTap = (location, timestamp)
        return .select
    }

    mutating func reset() {
        lastTap = nil
    }
}
