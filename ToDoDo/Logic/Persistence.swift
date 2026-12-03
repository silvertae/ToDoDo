import Foundation
import SwiftData

/// 저장을 한 통로로 모은다. 실패하면 조용히 넘기지 않고 알림(Notification)을 보내
/// 메인 창이 "저장하지 못했습니다" 토스트를 띄울 수 있게 한다.
enum Persistence {
    /// 저장 동작. 테스트에서 실패를 흉내 내려고 클로저로 바꿔 끼운다.
    /// (ModelContext) throws -> Void: 컨텍스트를 받아 저장하고, 실패하면 오류를 던지는 함수 타입
    typealias Commit = (ModelContext) throws -> Void

    /// 실제 저장 동작 (기본값). $0은 클로저의 첫 번째 인자(여기선 ModelContext)
    static let commit: Commit = { try $0.save() }

    /// 저장 실패를 알리는 이름. NotificationCenter로 게시하면 RootView가 받는다.
    static let saveDidFail = Notification.Name("ToDoDoSaveDidFail")

    /// 저장하고 성공 여부를 돌려준다. 실패하면 saveDidFail을 게시한다.
    /// assertionFailure는 쓰지 않는다 — 디버그 빌드에서 앱이 멈춰 오류 표시를 확인할 수 없으므로.
    @discardableResult
    static func save(_ context: ModelContext, commit: Commit = Persistence.commit) -> Bool {
        do {
            try commit(context)
            return true
        } catch {
            // NotificationCenter.post: 앱 전체에 "이런 일이 있었다"고 방송한다 (JS의 EventEmitter.emit과 비슷)
            NotificationCenter.default.post(name: saveDidFail, object: nil)
            return false
        }
    }
}
