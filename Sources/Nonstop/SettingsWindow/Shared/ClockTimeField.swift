import NonstopCore
import SwiftUI

struct ClockTimeField: View {
    let title: String
    @Binding var time: ClockTime

    var body: some View {
        DatePicker(title, selection: dateBinding, displayedComponents: .hourAndMinute)
            .datePickerStyle(.stepperField)
            .labelsHidden()
            .fixedSize()
    }

    private var dateBinding: Binding<Date> {
        Binding {
            // 서머타임 때문에 없는 시각이 생기지 않도록 고정된 날을 씀
            Calendar.current.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: time.hour, minute: time.minute)) ?? .now
        } set: {
            time = ClockTime(timeOfDayIn: $0)
        }
    }
}

extension ClockTime {
    init(timeOfDayIn date: Date, calendar: Calendar = .current) {
        self.init(hour: calendar.component(.hour, from: date), minute: calendar.component(.minute, from: date))
    }
}
