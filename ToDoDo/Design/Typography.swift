import SwiftUI

/// 글자 토큰. 시스템 글꼴. 자간은 뷰에서 `.tracking(Typography.xxxTracking)`으로 적용한다.
enum Typography {
    static let listTitle = Font.system(size: 28, weight: .semibold)
    static let detailTitle = Font.system(size: 20, weight: .semibold)
    static let taskTitle = Font.system(size: 14, weight: .regular)
    static let sidebarItem = Font.system(size: 13, weight: .regular)
    static let caption = Font.system(size: 12, weight: .regular)
    static let mono = Font.system(size: 12, weight: .regular, design: .monospaced)

    static let listTitleTracking: CGFloat = -0.6
    static let detailTitleTracking: CGFloat = -0.3
    /// 섹션 라벨 자간
    static let sectionLabelTracking: CGFloat = 0.4
}
