import Foundation
import SwiftData

public enum CycleFlow: String, Codable, CaseIterable, Sendable {
    case spotting, light, medium, heavy
}

public enum WorkoutStatus: String, Codable, CaseIterable, Sendable {
    case planned, done, partly, skipped, extra
}

public enum FinanceKind: String, Codable, CaseIterable, Sendable {
    case income, bill, savingsGoal, expense
}

public enum BestOfKind: String, Codable, CaseIterable, Sendable {
    case song, photo, place
}

public enum JournalKind: String, Codable, CaseIterable, Sendable {
    case thoughts, gratitude, vacation, note
}

extension DayliSchemaV1 {
    /// A day the person marked on the cycle tracker. Only marked days are
    /// stored; averages and predictions are derived on-device.
    @Model
    public final class CycleDay: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        @Attribute(.allowsCloudEncryption) public var dayRaw: String = ""
        @Attribute(.allowsCloudEncryption) public var flowRaw: String = CycleFlow.medium.rawValue
        @Attribute(.allowsCloudEncryption) public var note: String = ""

        public var notebook: Notebook?

        public init(day: DayKey, flow: CycleFlow, notebook: Notebook?) {
            self.dayRaw = day.rawValue
            self.flowRaw = flow.rawValue
            self.notebook = notebook
        }

        public var day: DayKey? { DayKey(rawValue: dayRaw) }
        public var flow: CycleFlow { CycleFlow(rawValue: flowRaw) ?? .medium }
    }

    /// A planned or done workout on a day.
    @Model
    public final class Workout: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var dayRaw: String = ""
        @Attribute(.allowsCloudEncryption) public var title: String = ""
        public var statusRaw: String = WorkoutStatus.planned.rawValue
        public var order: Int = 0

        public var notebook: Notebook?

        public init(day: DayKey, title: String, status: WorkoutStatus = .planned, order: Int = 0, notebook: Notebook?) {
            self.dayRaw = day.rawValue
            self.title = title
            self.statusRaw = status.rawValue
            self.order = order
            self.notebook = notebook
        }

        public var day: DayKey? { DayKey(rawValue: dayRaw) }
        public var status: WorkoutStatus {
            get { WorkoutStatus(rawValue: statusRaw) ?? .planned }
            set { statusRaw = newValue.rawValue; touch() }
        }
    }

    /// A line on the month's Finances page. Amounts are integer cents.
    /// "Total for the month" is computed, never stored.
    @Model
    public final class FinanceItem: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var monthRaw: String = ""
        public var kindRaw: String = FinanceKind.expense.rawValue
        @Attribute(.allowsCloudEncryption) public var title: String = ""
        /// The amount, or for a savings goal, the target.
        @Attribute(.allowsCloudEncryption) public var amountCents: Int = 0
        /// Savings goals only: the "Amount saved" input. Progress is
        /// `savedCents / amountCents`, computed.
        @Attribute(.allowsCloudEncryption) public var savedCents: Int = 0
        /// Set when this line was carried forward from a `RecurringBill`.
        public var recurringBillID: UUID?
        /// True once the person edits this month's copy of a recurring bill by
        /// hand; `BillEditor` then leaves it alone. Set it from the edit screen.
        public var isEditedLocally: Bool = false
        public var currencyCode: String = Money.defaultCurrencyCode
        public var order: Int = 0

        public var notebook: Notebook?

        public init(month: MonthKey, kind: FinanceKind, title: String, amount: Money, order: Int = 0, notebook: Notebook?) {
            self.monthRaw = month.rawValue
            self.kindRaw = kind.rawValue
            self.title = title
            self.amountCents = amount.cents
            self.currencyCode = amount.currencyCode
            self.order = order
            self.notebook = notebook
        }

        public var kind: FinanceKind { FinanceKind(rawValue: kindRaw) ?? .expense }
        public var amount: Money { Money(cents: amountCents, currencyCode: currencyCode) }
        public var saved: Money { Money(cents: savedCents, currencyCode: currencyCode) }

        /// 0...1 for savings goals; nil for other kinds or a zero target.
        public var savingsProgress: Double? {
            guard kind == .savingsGoal, amountCents > 0 else { return nil }
            return min(max(Double(savedCents) / Double(amountCents), 0), 1)
        }
    }

    /// A birthday. Account-level because birthdays repeat every year.
    @Model
    public final class Birthday: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        @Attribute(.allowsCloudEncryption) public var name: String = ""
        public var month: Int = 1
        public var day: Int = 1
        /// Optional, for the "turning N" label.
        @Attribute(.allowsCloudEncryption) public var birthYear: Int?
        @Attribute(.allowsCloudEncryption) public var note: String = ""
        public var remind: Bool = true

        public init(name: String, month: Int, day: Int, birthYear: Int? = nil) {
            self.name = name
            self.month = month
            self.day = day
            self.birthYear = birthYear
        }

        /// The age they turn on their birthday in `year`, if the birth year is known.
        public func age(turningIn year: Int) -> Int? {
            birthYear.map { year - $0 }
        }
    }

    /// A song, photo or place on a month's Best of page.
    @Model
    public final class BestOfItem: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var monthRaw: String = ""
        public var kindRaw: String = BestOfKind.song.rawValue
        @Attribute(.allowsCloudEncryption) public var title: String = ""
        /// Artist for songs, caption for photos, address for places.
        @Attribute(.allowsCloudEncryption) public var subtitle: String = ""
        @Attribute(.allowsCloudEncryption) public var urlString: String?
        /// Photos are copied into app storage; library asset IDs don't travel
        /// across devices.
        public var photoID: UUID?
        @Attribute(.allowsCloudEncryption) public var latitude: Double?
        @Attribute(.allowsCloudEncryption) public var longitude: Double?
        public var order: Int = 0

        public var notebook: Notebook?

        public init(month: MonthKey, kind: BestOfKind, title: String, order: Int = 0, notebook: Notebook?) {
            self.monthRaw = month.rawValue
            self.kindRaw = kind.rawValue
            self.title = title
            self.order = order
            self.notebook = notebook
        }

        public var kind: BestOfKind { BestOfKind(rawValue: kindRaw) ?? .song }
    }

    /// Free-form writing: Thoughts, Gratitude, Vacation log entries, notes.
    ///
    /// `richText` holds RTF (from `NSAttributedString`) so text colors survive;
    /// `plainText` mirrors it for search.
    @Model
    public final class JournalEntry: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var kindRaw: String = JournalKind.thoughts.rawValue
        public var monthRaw: String = ""
        public var dayRaw: String?
        /// The page this entry sits on, when it belongs to one.
        public var pageID: UUID?
        @Attribute(.allowsCloudEncryption) public var richText: Data?
        @Attribute(.allowsCloudEncryption) public var plainText: String = ""
        public var drawingID: UUID?
        public var order: Int = 0

        public var notebook: Notebook?

        public init(kind: JournalKind, month: MonthKey, day: DayKey? = nil, pageID: UUID? = nil, notebook: Notebook?) {
            self.kindRaw = kind.rawValue
            self.monthRaw = month.rawValue
            self.dayRaw = day?.rawValue
            self.pageID = pageID
            self.notebook = notebook
        }

        public var kind: JournalKind { JournalKind(rawValue: kindRaw) ?? .note }
    }

    /// One goal on a month's Goals page: a line with a done check.
    @Model
    public final class GoalItem: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var monthRaw: String = ""
        /// The Goals page this sits on, so two Goals pages never share lines.
        public var pageID: UUID?
        @Attribute(.allowsCloudEncryption) public var title: String = ""
        public var isDone: Bool = false
        public var order: Int = 0

        public var notebook: Notebook?

        public init(month: MonthKey, pageID: UUID?, title: String, order: Int = 0, notebook: Notebook?) {
            self.monthRaw = month.rawValue
            self.pageID = pageID
            self.title = title
            self.order = order
            self.notebook = notebook
        }

        /// A goal for the whole year (the notebook's Year goals page). It has
        /// no month and no page: the notebook is the year.
        public init(yearGoal title: String, order: Int = 0, notebook: Notebook?) {
            self.title = title
            self.order = order
            self.notebook = notebook
        }

        public var isYearGoal: Bool { pageID == nil && monthRaw.isEmpty }
    }
}
