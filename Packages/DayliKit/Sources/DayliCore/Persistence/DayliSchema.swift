import Foundation
import SwiftData

/// Version 1 of the on-device schema.
///
/// Models are nested inside the versioned schema so that a future
/// `DayliSchemaV2` can declare changed copies and `DayliMigrationPlan` can
/// migrate between them. App code uses the typealiases below and never names
/// the version.
///
/// CloudKit compatibility rules: every stored property has a default or is
/// optional, relationships are optional, and there are no `.unique`
/// attributes.
///
/// Personal content is marked `.allowsCloudEncryption`, which CloudKit
/// encrypts end to end with keys in the person's iCloud Keychain. This must be
/// set before the CloudKit schema is first deployed: existing fields can't be
/// converted later. IDs, timestamps, order and colors stay plain.
public enum DayliSchemaV1: VersionedSchema {
    public static var versionIdentifier = Schema.Version(1, 0, 0)

    public static var models: [any PersistentModel.Type] {
        [
            Notebook.self,
            Page.self,
            Mood.self,
            MoodEntry.self,
            Tracker.self,
            TrackerEntry.self,
            CycleDay.self,
            Workout.self,
            FinanceItem.self,
            RecurringBill.self,
            Birthday.self,
            BestOfItem.self,
            GoalItem.self,
            JournalEntry.self,
            AssetBlob.self,
        ]
    }
}

public enum DayliMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [DayliSchemaV1.self] }
    public static var stages: [MigrationStage] { [] }
}

// The current version. Bump these when DayliSchemaV2 lands.
public typealias Notebook = DayliSchemaV1.Notebook
public typealias Page = DayliSchemaV1.Page
public typealias Mood = DayliSchemaV1.Mood
public typealias MoodEntry = DayliSchemaV1.MoodEntry
public typealias Tracker = DayliSchemaV1.Tracker
public typealias TrackerEntry = DayliSchemaV1.TrackerEntry
public typealias CycleDay = DayliSchemaV1.CycleDay
public typealias Workout = DayliSchemaV1.Workout
public typealias FinanceItem = DayliSchemaV1.FinanceItem
public typealias RecurringBill = DayliSchemaV1.RecurringBill
public typealias Birthday = DayliSchemaV1.Birthday
public typealias BestOfItem = DayliSchemaV1.BestOfItem
public typealias GoalItem = DayliSchemaV1.GoalItem
public typealias JournalEntry = DayliSchemaV1.JournalEntry
public typealias AssetBlob = DayliSchemaV1.AssetBlob
