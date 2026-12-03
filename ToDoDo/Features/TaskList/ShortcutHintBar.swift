import KeyboardShortcuts
import SwiftUI

/// 목록 아래 단축키 안내 줄.
struct ShortcutHintBar: View {
    /// 오늘 완료한 개수 (오른쪽 "완료 N개 → Logbook")
    let completedToday: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // (단축키, 설명) 쌍을 시안 순서대로 만든다.
    // Quick Entry 키는 설정 창에서 바꿀 수 있어서 저장된 값을 읽는다. 비어 있으면 그 안내는 뺀다.
    private var hints: [(key: String, label: String)] {
        var list: [(key: String, label: String)] = [
            ("Space", "완료"),
            ("⌘T", "오늘로"),
            ("⌘D", "마감"),
            ("⌘P", "고정"),
        ]
        if let quickEntryKey = KeyboardShortcuts.getShortcut(for: .quickEntry)?.description {
            list.append((quickEntryKey, "Quick Entry"))
        }
        list.append(("⌘⇧L", "테마 전환"))
        list.append(("⌘K", "검색"))
        return list
    }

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
                    // 숫자가 굴러가며 바뀐다 (animation 안에서만 동작)
                    .contentTransition(.numericText())
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: completedToday)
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
