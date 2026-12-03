import Foundation
import SwiftData
import UserNotifications

/// 마감 알림 예약 담당. 저장이나 알림 시각 설정이 바뀔 때마다 대기 알림을 새로 짠다.
/// (무엇을 언제 보낼지는 DeadlineReminders.plan이 정하고, 여기서는 시스템에 등록만 한다.)
final class DeadlineNotifier: NSObject, UNUserNotificationCenterDelegate {
    private let container: ModelContainer
    /// 0.5초 기다렸다가 다시 예약하는 작업. 새 변경이 오면 취소하고 새로 건다(디바운스).
    private var pendingReschedule: Task<Void, Never>?
    /// 알림 구독 작업들. 앱이 살아 있는 동안 계속 돈다.
    private var observers: [Task<Void, Never>] = []
    /// 지난번에 본 알림 시각(분). UserDefaults의 다른 키가 바뀐 경우를 걸러내는 데 쓴다.
    private var lastMinutes: Int

    init(container: ModelContainer) {
        self.container = container
        self.lastMinutes = Self.currentMinutes()
        super.init()   // NSObject를 상속하면 자기 속성을 다 채운 뒤 부모 init을 불러야 한다.
    }

    func start() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        // 권한 요청. 이미 허용/거부했으면 시스템이 다시 묻지 않는다. 결과와 상관없이 예약은 해 둔다.
        Task {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        scheduleSoon()

        // notifications(named:): 알림을 비동기 시퀀스로 받는다(JS의 for await...of와 비슷).
        // Task는 이 클래스처럼 MainActor에서 돌므로 scheduleSoon()을 바로 부를 수 있다.
        // ModelContext.didSave: 어느 컨텍스트든 저장하면 온다.
        observers.append(Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: ModelContext.didSave) {
                guard let self else { return }
                self.scheduleSoon()
            }
        })
        // UserDefaults.didChangeNotification: 아무 설정이나 바뀌어도 오므로 알림 시각이 바뀐 때만 다시 짠다.
        observers.append(Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: UserDefaults.didChangeNotification) {
                guard let self else { return }
                let minutes = Self.currentMinutes()
                if minutes != self.lastMinutes {
                    self.lastMinutes = minutes
                    self.scheduleSoon()
                }
            }
        })
    }

    /// 연달아 오는 저장을 한 번으로 묶는다: 기다리던 작업을 취소하고 0.5초 뒤 다시 예약.
    private func scheduleSoon() {
        pendingReschedule?.cancel()
        pendingReschedule = Task { [weak self] in
            // 취소되면 sleep이 에러를 던지므로 try?로 받고 아래에서 취소 여부를 확인한다.
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await self?.reschedule()
        }
    }

    /// 대기 중인 마감 알림을 모두 지우고 계획대로 다시 등록한다.
    private func reschedule() async {
        // #Predicate: 저장소에서 조건에 맞는 것만 가져오는 필터(SQL WHERE와 비슷)
        let descriptor = FetchDescriptor<TodoItem>(
            predicate: #Predicate { $0.deadline != nil && $0.completedAt == nil }
        )
        let items = (try? container.mainContext.fetch(descriptor)) ?? []
        let calendar = Calendar.current
        let reminders = DeadlineReminders.plan(
            items: items, now: .now, minutes: Self.currentMinutes(), calendar: calendar
        )

        let center = UNUserNotificationCenter.current()
        // 이 앱이 예약한 마감 알림(id가 "deadline-"으로 시작)만 지운다.
        let oldIDs = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(DeadlineReminders.idPrefix) }
        // 취소 확인: 이 함수는 scheduleSoon()의 Task 안에서 await되어 취소가 그대로 전달된다.
        // 새 실행이 이미 지우고 다시 등록한 뒤에 옛 계획으로 요청을 덧붙이지 않도록 멈춘다.
        guard !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers: oldIDs)

        for reminder in reminders {
            guard !Task.isCancelled else { return }
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            // 달력 성분(연·월·일·시·분)이 맞는 순간 한 번 울린다.
            let components = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute], from: reminder.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
            // 권한이 없으면 실패할 수 있지만 무시한다(나중에 허용하면 다음 예약부터 동작).
            try? await center.add(request)
        }
    }

    /// 설정의 알림 시각(0시부터의 분). 없으면 기본값(오전 9시).
    private static func currentMinutes() -> Int {
        UserDefaults.standard.object(forKey: DeadlineReminders.minutesKey) as? Int
            ?? DeadlineReminders.defaultMinutes
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// 앱이 앞에 있을 때도 배너와 소리를 보여 준다.
    /// nonisolated: 시스템이 아무 스레드에서나 부르므로 MainActor에 묶지 않는다.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
