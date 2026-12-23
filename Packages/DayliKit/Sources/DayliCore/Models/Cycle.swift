import Foundation
import SwiftData

extension CycleFlow {
    /// The next flow when cycling: none, spotting, light, medium, heavy, none.
    public static func next(after flow: CycleFlow?) -> CycleFlow? {
        guard let flow else { return .spotting }
        let all = CycleFlow.allCases
        let index = all.firstIndex(of: flow)! + 1
        return index < all.count ? all[index] : nil
    }

    public var title: String {
        switch self {
        case .spotting: "Spotting"
        case .light: "Light"
        case .medium: "Medium"
        case .heavy: "Heavy"
        }
    }

    /// 1 (spotting) ... 4 (heavy), for ordering and for the digit shown when
    /// "Show numbers on colors" is on.
    public var strength: Int { (CycleFlow.allCases.firstIndex(of: self) ?? 0) + 1 }
}

/// A run of logged days that belong together: one period.
public struct CyclePeriod: Equatable, Sendable, Identifiable {
    public let start: DayKey
    public let end: DayKey
    /// How many days were actually marked inside the run.
    public let loggedDays: Int
    public let peak: CycleFlow

    public var id: String { start.rawValue }

    /// Days from start to end, both included.
    public var length: Int { start.days(until: end) + 1 }
}

/// Averages and the next-period estimate, all derived from logged days.
/// Nothing here is stored (see CLAUDE.md: trends and predictions are derived).
public struct CycleSummary: Equatable, Sendable {
    /// Oldest first.
    public let periods: [CyclePeriod]
    /// Mean days between one period's start and the next. Needs two periods.
    public let averageCycleLength: Int?
    /// Mean length of a period. Needs one period.
    public let averagePeriodLength: Int?
    /// When the next period is expected to begin.
    public let nextStart: DayKey?

    /// A gap of up to this many unmarked days still counts as the same
    /// period, so a skipped tap doesn't split one period in two.
    public static let allowedGap = 1

    public init(days: [(day: DayKey, flow: CycleFlow)]) {
        let sorted = days.sorted { $0.day < $1.day }
        var runs: [[(day: DayKey, flow: CycleFlow)]] = []
        for entry in sorted {
            if let last = runs.last?.last, last.day.days(until: entry.day) <= Self.allowedGap + 1 {
                runs[runs.count - 1].append(entry)
            } else {
                runs.append([entry])
            }
        }
        let periods = runs.map { run in
            CyclePeriod(
                start: run.first!.day,
                end: run.last!.day,
                loggedDays: run.count,
                peak: run.map(\.flow).max { $0.strength < $1.strength } ?? .medium
            )
        }
        self.periods = periods

        let starts = periods.map(\.start)
        let gaps = zip(starts, starts.dropFirst()).map { $0.days(until: $1) }
        let cycle = gaps.isEmpty ? nil : Int((Double(gaps.reduce(0, +)) / Double(gaps.count)).rounded())
        self.averageCycleLength = cycle
        self.averagePeriodLength = periods.isEmpty
            ? nil
            : Int((Double(periods.map(\.length).reduce(0, +)) / Double(periods.count)).rounded())
        self.nextStart = cycle.flatMap { length in periods.last.map { $0.start.adding(days: length) } }
    }

    /// The days the next period is expected to cover.
    public var predictedDays: [DayKey] {
        guard let nextStart, let length = averagePeriodLength else { return [] }
        return (0..<max(length, 1)).map { nextStart.adding(days: $0) }
    }
}

extension Notebook {
    /// Live (not deleted) cycle days, oldest first.
    public var activeCycleDays: [CycleDay] {
        (cycleDays ?? []).filter { $0.deletedAt == nil }.sorted { $0.dayRaw < $1.dayRaw }
    }

    public func cycleDay(on day: DayKey) -> CycleDay? {
        activeCycleDays.first { $0.dayRaw == day.rawValue }
    }

    /// Periods and predictions across the whole notebook.
    public var cycleSummary: CycleSummary {
        CycleSummary(days: activeCycleDays.compactMap { entry in entry.day.map { ($0, entry.flow) } })
    }

    /// Marks, changes or clears a day. Nil flow clears it (a tombstone, so the
    /// clear syncs). Clearing also drops the note.
    @MainActor
    public func setCycle(_ flow: CycleFlow?, note: String = "", on day: DayKey, in context: ModelContext) {
        let existing = (cycleDays ?? []).filter { $0.deletedAt == nil && $0.dayRaw == day.rawValue }
        guard let flow else {
            existing.forEach { $0.markDeleted() }
            return
        }
        if let entry = existing.first {
            entry.flowRaw = flow.rawValue
            entry.note = note
            entry.touch()
        } else {
            let entry = CycleDay(day: day, flow: flow, notebook: self)
            entry.note = note
            context.insert(entry)
        }
    }
}

extension DayKey {
    /// Whole days from `self` to `other` (negative if `other` is earlier).
    public func days(until other: DayKey) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let a = calendar.startOfDay(for: date(calendar: calendar))
        let b = calendar.startOfDay(for: other.date(calendar: calendar))
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }
}
