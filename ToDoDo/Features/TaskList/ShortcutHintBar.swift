import SwiftUI

/// 목록 아래 단축키 안내 줄. 이 계획에서 동작하는 단축키만 보여 준다.
struct ShortcutHintBar: View {
    /// 오늘 완료한 개수 (오른쪽 "완료 N개 → Logbook")
    let completedToday: Int

    // (단축키, 설명) 쌍
    private let hints: [(key: String, label: String)] = [
        ("⌘N", "새 할 일"),
        ("⌘1~4", "목록 전환"),
        ("⌘⇧L", "테마 전환"),
    ]

    var body: some View {
        HStack(spacing: Metrics.s16) {
            ForEach(hints, id: \.key) { hint in
                HStack(spacing: Metrics.s4) {
                    Text(hint.key).font(Typography.mono)
                    Text(hint.label).font(Typography.caption)
                }
            }
            Spacer()
            if completedToday > 0 {
                Text("완료 \(completedToday)개 → Logbook")
                    .font(Typography.caption)
            }
        }
        .foregroundStyle(Theme.subtle)
        .padding(.horizontal, Metrics.s24)
        .padding(.vertical, Metrics.s12)
    }
}

#Preview {
    ShortcutHintBar(completedToday: 3)
        .frame(width: 680)
        .background(Theme.bg)
}
