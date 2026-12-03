import Foundation
@testable import ToDoDo

// 테스트 공용 실패 도우미: 저장·조회를 일부러 실패시킬 때 쓴다.
struct TestSaveError: Error {}

/// 늘 실패하는 저장 동작 (Persistence.Commit 자리에 끼운다)
let failingCommit: Persistence.Commit = { _ in throw TestSaveError() }
