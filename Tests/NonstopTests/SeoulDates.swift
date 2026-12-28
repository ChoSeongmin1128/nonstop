import Foundation

let seoul: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    calendar.locale = Locale(identifier: "ko_KR")
    return calendar
}()
let koreanLocale = Locale(identifier: "ko_KR")
func december2026(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    seoul.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}
