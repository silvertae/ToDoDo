import Foundation

/// 사이드바 위쪽의 자동 목록.
enum SmartList: String, CaseIterable, Identifiable {
    case today, upcoming, someday, pinned, logbook, trash

    // Identifiable: 목록 화면에서 구분용으로 쓰는 id
    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "오늘"
        case .upcoming: "다가오는 일"
        case .someday: "언젠가는"
        case .pinned: "고정됨"
        case .logbook: "Logbook"
        case .trash: "휴지통"
        }
    }

    /// SF Symbol 이름
    var symbol: String {
        switch self {
        case .today: "star"
        case .upcoming: "calendar"
        case .someday: "archivebox"
        case .pinned: "pin"
        case .logbook: "checkmark.square"
        case .trash: "trash"
        }
    }
}
