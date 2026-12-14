import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

enum BirthdayText {
    static func countdown(_ days: Int) -> String {
        switch days {
        case 0: "Today"
        case 1: "Tomorrow"
        default: "In \(days) days"
        }
    }

    static func date(month: Int, day: Int) -> String {
        // 2024 is a leap year, so 29 February formats correctly.
        (DayKey(year: 2024, month: month, day: day) ?? DayKey.today())
            .date().formatted(.dateTime.month(.wide).day())
    }
}

/// Birthdays, upcoming or by month (designs: BirthdaysPhone, BirthdaysMonthsPhone).
struct BirthdaysPageView: View {
    private enum Mode: Hashable { case all, upcoming, byMonth }

    /// The editor sheet's subject; `birthday` is nil when adding.
    private struct Editing: Identifiable {
        let id = UUID()
        let birthday: Birthday?
    }

    let notebook: Notebook

    @Query(filter: #Predicate<Birthday> { $0.deletedAt == nil })
    private var birthdays: [Birthday]

    @State private var mode = Mode.all
    @State private var month = DayKey.today().month
    @State private var editing: Editing?

    private let today = DayKey.today()

    private var upcoming: [Birthday] {
        birthdays.sorted { ($0.daysUntilNext(from: today), $0.name) < ($1.daysUntilNext(from: today), $1.name) }
    }

    private var inMonth: [Birthday] {
        birthdays.filter { $0.month == month }.sorted { ($0.day, $0.name) < ($1.day, $1.name) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageTitle("Birthdays", size: 34)
                Picker("View", selection: $mode) {
                    Text("All").tag(Mode.all)
                    Text("Upcoming").tag(Mode.upcoming)
                    Text("By month").tag(Mode.byMonth)
                }
                .pickerStyle(.segmented)

                switch mode {
                case .all:
                    BirthdayPanel(notebook: notebook) { editing = Editing(birthday: $0) }
                case .upcoming: upcomingList
                case .byMonth: monthList
                }

                Button("Add a birthday") { editing = Editing(birthday: nil) }
                    .buttonStyle(.dayliPrimary)
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backLabel(notebook.title)
        .sheet(item: $editing) { BirthdayEditorSheet(birthday: $0.birthday, month: month) }
    }

    @ViewBuilder private var upcomingList: some View {
        if let next = upcoming.first {
            VStack(alignment: .leading, spacing: 4) {
                Text("Next up").font(DayliFont.caption(14, weight: .bold))
                Text(next.name).font(DayliFont.title(40))
                Text(detail(next)).font(DayliFont.body(16))
                Text(BirthdayText.countdown(next.daysUntilNext(from: today)))
                    .font(DayliFont.body(20, weight: .bold))
            }
            .foregroundStyle(DayliColor.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(DayliColor.butter))
            .contentShape(Rectangle())
            .onTapGesture { editing = Editing(birthday: next) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)

            ForEach(upcoming.dropFirst()) { row($0, trailing: BirthdayText.countdown($0.daysUntilNext(from: today))) }
        } else {
            empty("No birthdays yet.")
        }
    }

    @ViewBuilder private var monthList: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(1...12, id: \.self) { chip($0) }
        }
        if inMonth.isEmpty {
            empty("No birthdays in \(MonthKey(year: notebook.year, month: month)?.name() ?? "this month") yet.")
        } else {
            ForEach(inMonth) { row($0, trailing: BirthdayText.date(month: $0.month, day: $0.day)) }
        }
    }

    /// A month button with a dot when that month has birthdays.
    private func chip(_ number: Int) -> some View {
        let selected = number == month
        let has = birthdays.contains { $0.month == number }
        return Button { month = number } label: {
            VStack(spacing: 3) {
                Text(Calendar.current.shortStandaloneMonthSymbols[number - 1])
                    .font(DayliFont.body(15, weight: .semibold))
                Circle()
                    .fill(has ? (selected ? DayliColor.orange : DayliColor.burntOrange) : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .foregroundStyle(selected ? DayliColor.creamLight : DayliColor.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 12).fill(selected ? DayliColor.ink : DayliColor.paper))
        }
        .buttonStyle(.plain)
        .accessibilityValue(has ? "Has birthdays" : "No birthdays")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func row(_ birthday: Birthday, trailing: String) -> some View {
        Button { editing = Editing(birthday: birthday) } label: {
            HStack(spacing: 12) {
                Text(birthday.name.prefix(1).uppercased())
                    .font(DayliFont.body(18, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(DayliColor.weekdays[(birthday.month - 1) % DayliColor.weekdays.count]))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(birthday.name).font(DayliFont.body(17, weight: .bold))
                    Text(birthday.note.isEmpty ? detail(birthday) : birthday.note)
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.mutedInk)
                }
                Spacer(minLength: 8)
                Text(trailing).font(DayliFont.caption(14, weight: .bold))
            }
            .foregroundStyle(DayliColor.ink)
            .paperCard(cornerRadius: 16, padding: 14)
        }
        .buttonStyle(.plain)
    }

    private func detail(_ birthday: Birthday) -> String {
        let date = BirthdayText.date(month: birthday.month, day: birthday.day)
        let year = birthday.nextOccurrence(onOrAfter: today).year
        guard let age = birthday.age(turningIn: year) else { return date }
        return "\(date), turning \(age)"
    }

    private func empty(_ message: String) -> some View {
        Text(message)
            .font(DayliFont.body())
            .foregroundStyle(DayliColor.mutedInk)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
