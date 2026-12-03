import SwiftUI

/// 목록 아래에 잠깐 뜨는 "완료함 / 삭제함 · 되돌리기" 알림.
/// 언제 뜨고 사라질지는 부모(TaskListView)가 정한다. 이 뷰는 모양만 그린다.
struct UndoToastView: View {
    /// "완료함" 또는 "삭제함"
    let message: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: Metrics.s16) {
            Text(message)
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.ink)
            Button("되돌리기", action: onUndo)
                .buttonStyle(.plain)
                .font(Typography.sidebarItem.weight(.medium))
                .foregroundStyle(Theme.accent)
                // 알림이 키보드 포커스를 가져가지 않게 한다 (목록의 ↑↓·Space가 계속 동작하도록)
                .focusable(false)
        }
        .padding(.horizontal, Metrics.s16)
        .padding(.vertical, Metrics.s8)
        .background(Theme.pop, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusControl).strokeBorder(Theme.line))
        // 팝오버 그림자와 같은 값 (DateFieldButton.swift 참고)
        .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
    }
}

#Preview("완료함 · 다크") {
    UndoToastView(message: "완료함", onUndo: {})
        .padding(Metrics.s32)
        .background(Theme.bg)
        .preferredColorScheme(.dark)
}

#Preview("삭제함 · 다크") {
    UndoToastView(message: "삭제함", onUndo: {})
        .padding(Metrics.s32)
        .background(Theme.bg)
        .preferredColorScheme(.dark)
}

#Preview("완료함 · 라이트") {
    UndoToastView(message: "완료함", onUndo: {})
        .padding(Metrics.s32)
        .background(Theme.bg)
        .preferredColorScheme(.light)
}

#Preview("삭제함 · 라이트") {
    UndoToastView(message: "삭제함", onUndo: {})
        .padding(Metrics.s32)
        .background(Theme.bg)
        .preferredColorScheme(.light)
}
