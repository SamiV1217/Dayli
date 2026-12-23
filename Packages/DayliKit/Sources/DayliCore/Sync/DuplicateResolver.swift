import Foundation
import SwiftData

/// Cleans up duplicates that iCloud sync can produce.
///
/// CloudKit doesn't enforce uniqueness, so if two devices both create the
/// "same" record while one is offline (both open November and get default
/// pages, both log the 12th), sync delivers both. This keeps one and
/// tombstones the rest. Run it after imports and when the app becomes active;
/// it's cheap and idempotent.
public enum DuplicateResolver {
    /// - Returns: How many duplicates were tombstoned.
    @MainActor
    @discardableResult
    public static func resolve(in context: ModelContext) -> Int {
        let notebooks = (try? context.fetch(FetchDescriptor<Notebook>(
            predicate: #Predicate<Notebook> { $0.deletedAt == nil }
        ))) ?? []
        var removed = 0
        for notebook in notebooks {
            removed += resolvePages(in: notebook)
            removed += resolveMoodEntries(in: notebook)
            removed += resolveBillLines(in: notebook)
            removed += resolveThoughts(in: notebook)
            removed += resolveDayNotes(in: notebook)
            removed += resolveTrips(in: notebook)
            removed += resolveTrackerEntries(in: notebook)
            removed += resolveCycleDays(in: notebook)
        }
        if removed > 0 { try? context.save() }
        return removed
    }

    /// One page per kind per month, except Week pages: a month can hold one
    /// per week, so those are duplicates only when they show the same week.
    /// Keeps the earliest-created page, which is the one either device saw
    /// first.
    @MainActor
    static func resolvePages(in notebook: Notebook) -> Int {
        let live = (notebook.pages ?? []).filter { $0.deletedAt == nil }
        return tombstoneDuplicates(Dictionary(grouping: live) { page in
            let week = page.weekStart.map { "|\($0.rawValue)" } ?? ""
            return "\(page.monthRaw)|\(page.kindRaw)\(week)"
        }) { a, b in
            (a.createdAt, a.id.uuidString) < (b.createdAt, b.id.uuidString)
        }
    }

    /// One mood entry per day. Keeps the most recently edited one
    /// (last writer wins, as everywhere else).
    @MainActor
    static func resolveMoodEntries(in notebook: Notebook) -> Int {
        let live = (notebook.moodEntries ?? []).filter { $0.deletedAt == nil }
        return tombstoneDuplicates(Dictionary(grouping: live, by: \.dayRaw)) { a, b in
            (a.updatedAt, a.id.uuidString) > (b.updatedAt, b.id.uuidString)
        }
    }

    /// One line per recurring bill per month. Prefers a hand-edited line,
    /// then the oldest.
    @MainActor
    static func resolveBillLines(in notebook: Notebook) -> Int {
        let live = (notebook.financeItems ?? []).filter { $0.deletedAt == nil && $0.recurringBillID != nil }
        return tombstoneDuplicates(Dictionary(grouping: live) { "\($0.monthRaw)|\($0.recurringBillID!.uuidString)" }) { a, b in
            if a.isEditedLocally != b.isEditedLocally { return a.isEditedLocally }
            return (a.createdAt, a.id.uuidString) < (b.createdAt, b.id.uuidString)
        }
    }

    /// One Thoughts entry per month, matching the one Thoughts page per
    /// month. Keeps the most recently edited one (last writer wins).
    @MainActor
    static func resolveThoughts(in notebook: Notebook) -> Int {
        let live = (notebook.journalEntries ?? []).filter { $0.deletedAt == nil && $0.kind == .thoughts }
        return tombstoneDuplicates(Dictionary(grouping: live, by: \.monthRaw)) { a, b in
            (a.updatedAt, a.id.uuidString) > (b.updatedAt, b.id.uuidString)
        }
    }

    /// One Week page note per day. Keeps the most recently edited one.
    @MainActor
    static func resolveDayNotes(in notebook: Notebook) -> Int {
        let live = (notebook.journalEntries ?? []).filter { $0.deletedAt == nil && $0.kind == .note && $0.dayRaw != nil }
        return tombstoneDuplicates(Dictionary(grouping: live) { $0.dayRaw! }) { a, b in
            (a.updatedAt, a.id.uuidString) > (b.updatedAt, b.id.uuidString)
        }
    }

    /// One trip journal per Vacation page. Day entries are left alone: a day
    /// can hold several, so two with the same day are not duplicates.
    @MainActor
    static func resolveTrips(in notebook: Notebook) -> Int {
        let live = (notebook.journalEntries ?? []).filter {
            $0.deletedAt == nil && $0.kind == .vacation && $0.dayRaw == nil && $0.pageID != nil
        }
        return tombstoneDuplicates(Dictionary(grouping: live) { $0.pageID!.uuidString }) { a, b in
            (a.updatedAt, a.id.uuidString) > (b.updatedAt, b.id.uuidString)
        }
    }

    /// One entry per tracker per day. Keeps the most recently edited one.
    @MainActor
    static func resolveTrackerEntries(in notebook: Notebook) -> Int {
        let live = (notebook.trackers ?? []).flatMap { tracker in
            (tracker.entries ?? []).filter { $0.deletedAt == nil }
        }
        return tombstoneDuplicates(Dictionary(grouping: live) { "\($0.tracker?.id.uuidString ?? "")|\($0.pageID?.uuidString ?? "")|\($0.dayRaw)" }) { a, b in
            (a.updatedAt, a.id.uuidString) > (b.updatedAt, b.id.uuidString)
        }
    }

    /// One cycle mark per day. Keeps the most recently edited one.
    @MainActor
    static func resolveCycleDays(in notebook: Notebook) -> Int {
        let live = (notebook.cycleDays ?? []).filter { $0.deletedAt == nil }
        return tombstoneDuplicates(Dictionary(grouping: live, by: \.dayRaw)) { a, b in
            (a.updatedAt, a.id.uuidString) > (b.updatedAt, b.id.uuidString)
        }
    }

    /// In each group, keeps the record that sorts first by `keepFirst` and
    /// tombstones the others.
    @MainActor
    private static func tombstoneDuplicates<Record: SyncableRecord>(
        _ groups: [String: [Record]],
        keepFirst: (Record, Record) -> Bool
    ) -> Int {
        var removed = 0
        for (_, records) in groups where records.count > 1 {
            for duplicate in records.sorted(by: keepFirst).dropFirst() {
                duplicate.markDeleted()
                removed += 1
            }
        }
        return removed
    }
}
