import Foundation

/// The writing prompts offered on the Gratitude page.
public enum GratitudePrompts {
    public static let all: [String] = [
        "Who made today a little easier?",
        "What small thing went right this week?",
        "What is something you can see or hear right now that you like?",
        "What did your body let you do today?",
        "Who are you glad you talked to lately?",
    ]

    /// A prompt that is the same for the same day, so the page doesn't change
    /// every time it opens. `offset` steps through the others ("Another
    /// prompt") and wraps around.
    public static func prompt(for day: DayKey, offset: Int = 0) -> String {
        let count = all.count
        let base = day.year * 372 + day.month * 31 + day.day
        let index = ((base + offset) % count + count) % count
        return all[index]
    }
}

extension Notebook {
    /// The month's live gratitude entries, newest day first. Several entries
    /// on one day stay in the order they were written. Entries with no valid
    /// day are left out.
    public func gratitudeEntries(for month: MonthKey) -> [JournalEntry] {
        (journalEntries ?? [])
            .filter {
                $0.deletedAt == nil && $0.kind == .gratitude && $0.monthRaw == month.rawValue
                    && $0.dayRaw.flatMap(DayKey.init(rawValue:)) != nil
            }
            .sorted { a, b in
                let dayA = a.dayRaw ?? "", dayB = b.dayRaw ?? ""
                if dayA != dayB { return dayA > dayB }
                return (a.createdAt, a.id.uuidString) < (b.createdAt, b.id.uuidString)
            }
    }

    /// Day-of-month numbers that have at least one gratitude entry.
    public func gratitudeDays(for month: MonthKey) -> Set<Int> {
        Set(gratitudeEntries(for: month).compactMap { $0.dayRaw.flatMap(DayKey.init(rawValue:))?.day })
    }
}
