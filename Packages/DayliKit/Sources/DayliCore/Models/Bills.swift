import Foundation
import SwiftData

/// How often a bill comes due. Every rule is anchored to the bill's start month.
public enum BillRecurrence: Codable, Hashable, Sendable {
    /// Only in the start month; never carried into other months.
    case oneTime
    /// Every month (rent, phone).
    case monthly
    /// Every N months from the start month: 2 for a bimonthly water bill,
    /// 3 for quarterly, 12 for a yearly subscription.
    case everyNMonths(Int)
    /// Only in these calendar months, 1–12 (e.g. property tax in April and October).
    case specificMonths([Int])

    public static let yearly = BillRecurrence.everyNMonths(12)

    /// Whether the bill is due in `month`, given it started in `start`.
    public func isDue(in month: MonthKey, startingFrom start: MonthKey) -> Bool {
        guard month >= start else { return false }
        switch self {
        case .oneTime:
            return month == start
        case .monthly:
            return true
        case .everyNMonths(let n):
            guard n > 0 else { return false }
            let elapsed = (month.year - start.year) * 12 + (month.month - start.month)
            return elapsed % n == 0
        case .specificMonths(let months):
            return months.contains(month.month)
        }
    }

    /// The first due month on or after `month`, looking up to ten years
    /// ahead; nil if it never comes due again (ended, or a past one-time bill).
    public func nextDue(onOrAfter month: MonthKey, startingFrom start: MonthKey, endingAt end: MonthKey? = nil) -> MonthKey? {
        var candidate = max(month, start)
        for _ in 0..<120 {
            if let end, candidate > end { return nil }
            if isDue(in: candidate, startingFrom: start) { return candidate }
            candidate = candidate.next
        }
        return nil
    }

    /// A short description such as "Every month" or "Apr, Oct".
    public var summary: String { summary(locale: .current) }

    /// Month names follow `locale`. A bare `Calendar(identifier:)` has no
    /// locale and falls back to "M04"-style symbols, so always set one.
    public func summary(locale: Locale) -> String {
        switch self {
        case .oneTime: return "One time"
        case .monthly: return "Every month"
        case .everyNMonths(1): return "Every month"
        case .everyNMonths(12): return "Every year"
        case .everyNMonths(let n): return "Every \(n) months"
        case .specificMonths(let months):
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = locale
            let symbols = calendar.shortMonthSymbols
            return months.sorted().compactMap { (1...12).contains($0) ? symbols[$0 - 1] : nil }.joined(separator: ", ")
        }
    }
}

extension DayliSchemaV1 {
    /// A bill set up once, outside any notebook, that carries forward on its
    /// own schedule. Each due month gets its own `FinanceItem` copy in that
    /// month's notebook (see `BillCarryForward`), so one month's line can be
    /// changed or deleted without rewriting the others. Changes to the bill
    /// itself go through `BillEditor`, which asks how far they reach.
    @Model
    public final class RecurringBill: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        @Attribute(.allowsCloudEncryption) public var title: String = ""
        @Attribute(.allowsCloudEncryption) public var amountCents: Int = 0
        public var currencyCode: String = "USD"
        /// JSON-encoded `BillRecurrence`.
        public var recurrenceData: Data?
        public var startMonthRaw: String = ""
        /// Last month it's due, inclusive. Nil means it repeats until stopped.
        public var endMonthRaw: String?
        public var order: Int = 0

        public init(title: String, amount: Money, recurrence: BillRecurrence, start: MonthKey, order: Int = 0) {
            self.title = title
            self.amountCents = amount.cents
            self.currencyCode = amount.currencyCode
            self.startMonthRaw = start.rawValue
            self.order = order
            self.recurrenceData = try? JSONEncoder().encode(recurrence)
        }

        public var recurrence: BillRecurrence {
            get { recurrenceData.flatMap { try? JSONDecoder().decode(BillRecurrence.self, from: $0) } ?? .monthly }
            set { recurrenceData = try? JSONEncoder().encode(newValue); touch() }
        }

        public var amount: Money { Money(cents: amountCents, currencyCode: currencyCode) }
        public var startMonth: MonthKey? { MonthKey(rawValue: startMonthRaw) }
        public var endMonth: MonthKey? { endMonthRaw.flatMap(MonthKey.init(rawValue:)) }

        public func isDue(in month: MonthKey) -> Bool {
            guard deletedAt == nil, let start = startMonth else { return false }
            if let end = endMonth, month > end { return false }
            return recurrence.isDue(in: month, startingFrom: start)
        }

        /// The first month on or after `month` that this bill is due, looking
        /// up to ten years ahead. Nil if it has ended or never comes due.
        public func nextDue(onOrAfter month: MonthKey) -> MonthKey? {
            guard deletedAt == nil, let start = startMonth else { return nil }
            return recurrence.nextDue(onOrAfter: month, startingFrom: start, endingAt: endMonth)
        }

        /// Stop repeating after `month` without touching earlier months.
        public func stop(after month: MonthKey) {
            endMonthRaw = month.rawValue
            touch()
        }
    }
}

/// Copies recurring bills into a month's Finances page.
public enum BillCarryForward {
    /// Adds a bill line to `notebook` for every recurring bill due in `month`
    /// that doesn't already have one. Safe to call every time the Finances
    /// page opens. A line the person deleted for that month is not re-added.
    @MainActor
    @discardableResult
    public static func addDueBills(for month: MonthKey, in notebook: Notebook, context: ModelContext) -> [FinanceItem] {
        let monthItems = (notebook.financeItems ?? []).filter { $0.monthRaw == month.rawValue }
        let alreadyAdded = Set(monthItems.compactMap(\.recurringBillID))
        let nextOrder = (monthItems.map(\.order).max() ?? -1) + 1

        let bills = (try? context.fetch(FetchDescriptor<RecurringBill>(
            predicate: #Predicate<RecurringBill> { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.order), SortDescriptor(\.createdAt)]
        ))) ?? []

        var added: [FinanceItem] = []
        for bill in bills where bill.isDue(in: month) && !alreadyAdded.contains(bill.id) {
            let item = FinanceItem(month: month, kind: .bill, title: bill.title, amount: bill.amount,
                                   order: nextOrder + added.count, notebook: notebook)
            item.recurringBillID = bill.id
            context.insert(item)
            added.append(item)
        }
        if !added.isEmpty { notebook.touch() }
        return added
    }
}

/// How far a change to a recurring bill reaches.
public enum BillChangeScope: Equatable, Sendable {
    /// Months from `month` onward: this month's line, any later lines already
    /// created, and every future copy.
    case fromMonth(MonthKey)
    /// Every month the bill already appears in, plus every future copy.
    case allMonths
}

/// Edits a recurring bill and the monthly lines copied from it.
public enum BillEditor {
    public struct Changes: Sendable {
        public var title: String?
        public var amount: Money?
        public var recurrence: BillRecurrence?
        /// The month a changed schedule counts from (e.g. "every 2 months,
        /// starting March"). Only used with `recurrence`.
        public var scheduleStart: MonthKey?

        public init(title: String? = nil, amount: Money? = nil, recurrence: BillRecurrence? = nil, scheduleStart: MonthKey? = nil) {
            self.title = title
            self.amount = amount
            self.recurrence = recurrence
            self.scheduleStart = scheduleStart
        }
    }

    /// Applies `changes` to `bill` and to its existing lines within `scope`.
    ///
    /// - Lines the person edited by hand (`isEditedLocally`) keep their edits.
    /// - A schedule change always applies from the scope's first month on (or
    ///   from `today` for `.allMonths`), never to past months: already-created
    ///   future lines that are no longer due are removed. It also restarts a
    ///   stopped bill.
    @MainActor
    public static func apply(_ changes: Changes, to bill: RecurringBill, scope: BillChangeScope,
                             today: MonthKey = MonthKey(.now), context: ModelContext) {
        if let title = changes.title { bill.title = title }
        if let amount = changes.amount {
            bill.amountCents = amount.cents
            bill.currencyCode = amount.currencyCode
        }
        if let recurrence = changes.recurrence {
            bill.recurrence = recurrence
            if let start = changes.scheduleStart { bill.startMonthRaw = start.rawValue }
            bill.endMonthRaw = nil
        }
        bill.touch()

        let billID: UUID? = bill.id
        let lines = (try? context.fetch(FetchDescriptor<FinanceItem>(
            predicate: #Predicate<FinanceItem> { $0.recurringBillID == billID && $0.deletedAt == nil }
        ))) ?? []

        let firstMonth: MonthKey? = {
            switch scope {
            case .fromMonth(let month): return month
            case .allMonths: return nil
            }
        }()
        let scheduleFrom = firstMonth ?? today

        for line in lines {
            guard let month = MonthKey(rawValue: line.monthRaw) else { continue }
            if let firstMonth, month < firstMonth { continue }
            if line.isEditedLocally { continue }

            if changes.recurrence != nil, month >= scheduleFrom, !bill.isDue(in: month) {
                removeCopy(line)
                continue
            }
            if let title = changes.title { line.title = title }
            if let amount = changes.amount {
                line.amountCents = amount.cents
                line.currencyCode = amount.currencyCode
            }
            line.touch()
        }
    }
}

extension BillEditor {
    /// "Stop this bill after <month>": ends the schedule and removes lines
    /// already created for later months (unless edited by hand). Earlier
    /// months are untouched.
    @MainActor
    public static func stop(_ bill: RecurringBill, after month: MonthKey, context: ModelContext) {
        bill.stop(after: month)
        let billID: UUID? = bill.id
        let lines = (try? context.fetch(FetchDescriptor<FinanceItem>(
            predicate: #Predicate<FinanceItem> { $0.recurringBillID == billID && $0.deletedAt == nil }
        ))) ?? []
        for line in lines where !line.isEditedLocally {
            if let lineMonth = MonthKey(rawValue: line.monthRaw), lineMonth > month {
                removeCopy(line)
            }
        }
    }

    /// Removes a line because its bill isn't due that month. Unlinking it from
    /// the bill lets `BillCarryForward` add the bill again if it comes due
    /// later; a line the person deleted keeps its link and stays away.
    private static func removeCopy(_ line: FinanceItem) {
        line.recurringBillID = nil
        line.markDeleted()
    }
}

