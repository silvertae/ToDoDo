import Foundation
import SwiftData

enum AutomationTask {
    static let allowedKey = "allowsExternalTaskCreation"

    enum Failure: LocalizedError {
        case disabled, unavailable, invalidInput, invalidTitle, invalidDeadline

        var errorDescription: String? {
            switch self {
            case .disabled: "ToDoDo 설정에서 외부 할 일 추가를 허용해 주세요."
            case .unavailable: "ToDoDo 앱을 열고 다시 시도해 주세요."
            case .invalidInput: "할 일 입력은 JSON 텍스트여야 합니다."
            case .invalidTitle: "할 일 제목을 입력해 주세요."
            case .invalidDeadline: "마감일은 YYYY-MM-DD 형식의 유효한 날짜여야 합니다."
            }
        }
    }

    private struct Input: Decodable {
        let title: String
        let notes: String?
        let deadline: String?
    }

    static func create(_ json: String, allowed: Bool, in context: ModelContext,
                       calendar: Calendar = .current) throws -> PersistentIdentifier {
        guard allowed else { throw Failure.disabled }
        guard let input = try? JSONDecoder().decode(Input.self, from: Data(json.utf8)) else {
            throw Failure.invalidInput
        }
        var draft = QuickEntryDraft(title: input.title, notes: input.notes ?? "")
        guard draft.canSave else { throw Failure.invalidTitle }
        if let deadline = input.deadline {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "yyyy-MM-dd"
            guard let date = formatter.date(from: deadline), formatter.string(from: date) == deadline else {
                throw Failure.invalidDeadline
            }
            draft.deadline = date
        }
        guard let item = try draft.save(groups: [], calendar: calendar, in: context) else {
            throw Failure.invalidTitle
        }
        return item.persistentModelID
    }
}
