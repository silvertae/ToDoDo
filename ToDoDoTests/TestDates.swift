import Foundation

// 테스트 공용 날짜 도우미: 서울 시간대의 그레고리력
let testCalendar: Calendar = {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return cal
}()

func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) -> Date {
    testCalendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
}

// 서머타임 테스트용: 뉴욕 시간대의 그레고리력 (한국은 서머타임이 없어 서울로는 재현이 안 된다)
let nyCalendar: Calendar = {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/New_York")!
    return cal
}()
