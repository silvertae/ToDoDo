import AppIntents
import Foundation
import SwiftData

struct CreateAutomationTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "외부 할 일 추가"
    static let description = IntentDescription("JSON으로 전달받은 할 일을 ToDoDo 받은 편지함에 추가합니다.")
    static let supportedModes: IntentModes = .background

    @MainActor static var context: ModelContext?

    @Parameter(title: "할 일 JSON")
    var payload: String

    static var parameterSummary: some ParameterSummary {
        Summary("할 일 추가: \(\.$payload)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        guard let context = Self.context else { throw AutomationTask.Failure.unavailable }
        let allowed = UserDefaults.standard.bool(forKey: AutomationTask.allowedKey)
        let id = try AutomationTask.create(payload, allowed: allowed, in: context)
        let encodedID = try JSONEncoder().encode(id).base64EncodedString()
        return .result(value: "tododo-task:\(encodedID)")
    }
}
