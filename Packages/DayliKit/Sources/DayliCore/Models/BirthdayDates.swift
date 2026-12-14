/// Birthday dates are derived from the stored month and day, never saved.
public extension Birthday {
    /// The first day on or after `today` that this birthday is celebrated.
    /// A birthday that is today returns `today`.
    func nextOccurrence(onOrAfter today: DayKey) -> DayKey {
        // This year's date first, then next year's. 29 February is kept on
        // the 28th in years without one, so it is never skipped.
        for year in today.year...(today.year + 1) {
            let candidate = DayKey(year: year, month: month, day: day)
                ?? DayKey(year: year, month: month, day: day - 1)
            if let candidate, candidate >= today { return candidate }
        }
        return today // unreachable for a valid month and day
    }

    /// Whole days from `today` to the next celebration; 0 means today.
    func daysUntilNext(from today: DayKey) -> Int {
        let next = nextOccurrence(onOrAfter: today)
        let seconds = next.date().timeIntervalSince(today.date())
        return Int((seconds / 86_400).rounded())
    }
}
