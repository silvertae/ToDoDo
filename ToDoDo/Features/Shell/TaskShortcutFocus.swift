import AppKit

enum TaskShortcutFocus {
    // SwiftUI 목록 포커스는 하위 입력칸에서도 true일 수 있어 실제 텍스트 편집기를 확인한다.
    @MainActor static var isEditingText: Bool {
        (NSApp.keyWindow?.firstResponder as? NSTextView)?.isEditable == true
    }
}
