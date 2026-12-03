import AppKit  // .control·.option(NSEvent.ModifierFlags)이 AppKit에 있다
import KeyboardShortcuts

// extension: 이미 있는 타입(패키지의 KeyboardShortcuts.Name)에 기능을 덧붙인다.
// 다른 앱을 쓰는 중에도 눌리는 전역 단축키의 이름과 처음 값(⌃⌥Space)을 정한다.
// (패키지 3.1.0에서 `default:` 이름표가 `initial:`로 바뀌었다. 뜻은 같다)
extension KeyboardShortcuts.Name {
    static let quickEntry = Self("quickEntry", initial: .init(.space, modifiers: [.control, .option]))
}
