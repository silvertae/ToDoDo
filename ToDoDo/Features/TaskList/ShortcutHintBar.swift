import KeyboardShortcuts
import SwiftUI

/// 목록 아래 단축키 안내 줄.
struct ShortcutHintBar: View {
    /// 오늘 완료한 개수 (오른쪽 "완료 N개 → Logbook")
    let completedToday: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Quick Entry 단축키가 설정에서 바뀌면 올려서 안내를 다시 계산하게 한다.
    @State private var shortcutRevision = 0

    private typealias Hint = (key: String, label: String)

    /// 좁아질 때 빼는 안내들 (⌘⇧L 테마 전환 -> Quick Entry -> ⌘P 고정 순서로 뺀다).
    private enum Droppable { case theme, quickEntry, pin }

    /// 시안 순서대로 만들되, dropped에 든 안내는 뺀다.
    /// Quick Entry 키는 설정 창에서 바꿀 수 있어서 저장된 값을 읽는다. 비어 있으면 그 안내는 뺀다.
    private func hints(dropping dropped: Set<Droppable>) -> [Hint] {
        _ = shortcutRevision  // 이 값을 읽어 두면 값이 바뀔 때 body가 다시 계산된다
        var list: [Hint] = [("Space", "완료"), ("⌘T", "오늘로"), ("⌘D", "마감")]
        if !dropped.contains(.pin) { list.append(("⌘P", "고정")) }
        if !dropped.contains(.quickEntry),
           let key = KeyboardShortcuts.getShortcut(for: .quickEntry)?.description {
            list.append((key, "Quick Entry"))
        }
        if !dropped.contains(.theme) { list.append(("⌘⇧L", "테마 전환")) }
        list.append(("⌘K", "검색"))
        return list
    }

    var body: some View {
        // ViewThatFits: 위에서부터 차례로, 가로에 들어가는 첫 번째 버전을 보여 준다.
        ViewThatFits(in: .horizontal) {
            row(dropping: [])
            row(dropping: [.theme])
            row(dropping: [.theme, .quickEntry])
            row(dropping: [.theme, .quickEntry, .pin])
            row(dropping: [.theme, .quickEntry, .pin], compact: true)
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: completedToday)
        .foregroundStyle(Theme.subtle)
        .padding(.horizontal, Metrics.s24)
        .padding(.vertical, Metrics.s12)
        // KeyboardShortcuts가 단축키가 바뀔 때 보내는 알림. 이름이 공개 API가 아니라 문자열로 받는다 (3.1.0 기준).
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name("KeyboardShortcuts_shortcutByNameDidChange"))) { _ in
            shortcutRevision += 1
        }
    }

    private func row(dropping dropped: Set<Droppable>, compact: Bool = false) -> some View {
        HStack(spacing: compact ? Metrics.s8 : Metrics.s16) {
            ForEach(hints(dropping: dropped), id: \.key) { hint in
                HStack(spacing: Metrics.s4) {
                    Text(hint.key).font(Typography.mono)
                    Text(hint.label).font(Typography.caption)
                }
                .fixedSize()  // 글자를 줄이거나 줄바꿈하지 않는다
            }
            Spacer(minLength: 0)
            if completedToday > 0 {
                Text("완료 \(completedToday)개 → Logbook")
                    .font(Typography.caption)
                    // 숫자가 굴러가며 바뀐다 (animation 안에서만 동작)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .fixedSize(horizontal: !compact, vertical: true)
            }
        }
    }
}

#Preview {
    ShortcutHintBar(completedToday: 3)
        .frame(width: 680)
        .background(Theme.bg)
}

#Preview("좁은 너비 420") {
    ShortcutHintBar(completedToday: 3)
        .frame(width: 420)
        .background(Theme.bg)
}
