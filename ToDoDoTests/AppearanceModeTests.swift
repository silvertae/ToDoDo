import Testing
import SwiftUI
@testable import ToDoDo

@MainActor
struct AppearanceModeTests {
    @Test func 시스템은_색상_모드가_없다() {
        #expect(AppearanceMode.system.colorScheme == nil)
    }

    @Test func 라이트와_다크는_해당_색상_모드() {
        #expect(AppearanceMode.light.colorScheme == .light)
        #expect(AppearanceMode.dark.colorScheme == .dark)
    }

    @Test func 토글은_현재_보이는_모드의_반대() {
        #expect(AppearanceMode.system.toggled(current: .dark) == .light)
        #expect(AppearanceMode.system.toggled(current: .light) == .dark)
        #expect(AppearanceMode.light.toggled(current: .light) == .dark)
        #expect(AppearanceMode.dark.toggled(current: .dark) == .light)
    }

    @Test func 외관_이름() {
        #expect(AppearanceMode.allCases.map(\.title) == ["시스템 설정 따르기", "라이트", "다크"])
    }
}
