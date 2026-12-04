import SwiftUI
import KeyboardShortcuts
import UserNotifications

/// ⌘, 로 여는 설정 창: Quick Entry 단축키와 외관.
struct SettingsView: View {
    // @AppStorage: UserDefaults에 자동 저장. RootView·SidebarView와 같은 키를 쓴다.
    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    // 마감 알림 시각: 0시부터의 분(기본 540 = 오전 9시). 스케줄러도 같은 키를 읽는다.
    @AppStorage(DeadlineReminders.minutesKey) private var reminderMinutes = DeadlineReminders.defaultMinutes
    @AppStorage(AutomationTask.allowedKey) private var allowsExternalTaskCreation = false
    @State private var notificationsDenied = false
    // @Environment(\.openURL): 뷰 안에서 URL을 여는 함수(JS의 window.open 비슷)
    @Environment(\.openURL) private var openURL

    // 분(Int) <-> Date 변환 바인딩. DatePicker는 Date만 다루기 때문이다.
    private var reminderTime: Binding<Date> {
        Binding(
            get: { DeadlineReminders.date(fromMinutes: reminderMinutes, on: .now, calendar: .current) },
            set: { reminderMinutes = DeadlineReminders.minutes(from: $0, calendar: .current) }
        )
    }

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
                DatePicker("마감 알림 시각", selection: reminderTime, displayedComponents: .hourAndMinute)
                Text("마감일에 이 시각, macOS 알림으로 알려 줍니다.")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.subtle)
                if notificationsDenied {
                    Text("알림이 꺼져 있습니다.")
                        .font(Typography.caption)
                        .foregroundStyle(Theme.subtle)
                    Button("시스템 설정 열기") {
                        openURL(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                    }
                }
            } header: {
                Text("알림")
            }

            Section {
                Toggle("외부 할 일 추가 허용", isOn: $allowsExternalTaskCreation)
                Text("이 Mac의 단축어가 받은 편지함에 할 일을 추가할 수 있습니다.")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.subtle)
            } header: {
                Text("자동화")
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
        // .task: 화면이 나타날 때 비동기 작업 실행. 알림 권한이 거부 상태인지 확인한다.
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            notificationsDenied = settings.authorizationStatus == .denied
        }
    }
}

#Preview("다크") { SettingsView().preferredColorScheme(.dark) }
#Preview("라이트") { SettingsView().preferredColorScheme(.light) }
