import SwiftUI
import KeyboardShortcuts

/// ⌘, 로 여는 설정 창: Quick Entry 단축키와 외관.
struct SettingsView: View {
    // @AppStorage: UserDefaults에 자동 저장. RootView·SidebarView와 같은 키를 쓴다.
    @AppStorage("appearance") private var appearance: AppearanceMode = .system

    var body: some View {
        // Form + .grouped: macOS 설정 창의 표준 모양(줄마다 라벨과 값)
        Form {
            Section {
                KeyboardShortcuts.Recorder("단축키", name: .quickEntry)
                Text("어떤 앱을 쓰고 있든 이 키로 할 일 입력 창을 엽니다.")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.subtle)
            } header: {
                Text("Quick Entry")
            }

            Section {
                // 기본 스타일(팝업 메뉴). tag로 각 선택지가 어떤 값인지 알려 준다.
                Picker("외관", selection: $appearance) {
                    ForEach(AppearanceMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .preferredColorScheme(appearance.colorScheme)
    }
}

#Preview("다크") { SettingsView().preferredColorScheme(.dark) }
#Preview("라이트") { SettingsView().preferredColorScheme(.light) }
