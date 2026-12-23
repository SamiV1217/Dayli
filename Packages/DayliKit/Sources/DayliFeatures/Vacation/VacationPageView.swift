import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// A month's Vacation page: where and when, a day-by-day list like the Week
/// page (calendar events to tick off, a note or drawing per day), and a
/// trip journal written in pen colors like the Thoughts page.
///
/// Reading is the default. The pencil switches to editing, which works on a
/// draft of the trip details and journal: ✓ writes it, ✕ drops it. Ticks and
/// day notes save as they're made, as on the Week page.
struct VacationPageView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.isCurrentPage) private var isCurrentPage
    @StateObject private var events = CalendarEventSource()

    let page: Page
    let notebook: Notebook
    let month: MonthKey

    @State private var isEditing = false
    @State private var draft = Draft()
    @State private var editing: NoteTarget?
    @State private var saveError: String?

    /// A day's entry being written: an existing one, or nil for a new one.
    struct NoteTarget: Identifiable {
        let day: DayKey
        let entry: JournalEntry?
        var id: String { day.rawValue + "|" + (entry?.id.uuidString ?? "new") }
    }

    struct Draft {
        var place = ""
        var start = DayKey.today()
        var end = DayKey.today()
        var text = NSAttributedString()
        var inkHex = DayliColor.inks[0].hex
    }

    private var settings: VacationPageSettings { page.vacationSettings }
    private var journal: JournalEntry? { notebook.tripJournal(on: page.id) }

    private var savedText: NSAttributedString {
        guard let journal else { return NSAttributedString() }
        return JournalRichText.decode(journal.richText, fallback: journal.plainText)
    }

    /// Days shown: the draft's while editing, so changing a date reshapes
    /// the list at once.
    private var shownDays: [DayKey] {
        isEditing ? VacationPageSettings(start: draft.start, end: draft.end).days : settings.days
    }

    private var hex: String { notebook.colorHex(for: month) }

    var body: some View {
        let days = shownDays
        // Reading `revision` reloads events when the calendar changes.
        let byDay = events.revision >= 0 ? events.events(on: days, hiding: notebook) : [:]
        let saved = settings

        VStack(spacing: 12) {
            ScrollView {
                VStack(spacing: 12) {
                    tripCard
                    if !days.isEmpty { accessBanner }
                    if let saveError {
                        Label(saveError, systemImage: "exclamationmark.triangle")
                            .font(DayliFont.caption())
                            .foregroundStyle(DayliColor.danger)
                    }
                    journalCard
                    ForEach(days, id: \.self) { day in
                        WeekDayRow(
                            day: day,
                            color: DayliColor.weekdays[(day.weekday - 2 + 7) % 7 % DayliColor.weekdays.count],
                            events: byDay[day] ?? [],
                            notes: notebook.tripDayNotes(for: day, on: page.id),
                            isDone: { saved.isDone($0.doneKey) },
                            toggle: toggle,
                            isEditing: isEditing,
                            alwaysEditable: true,
                            writeOrDraw: { editing = NoteTarget(day: day, entry: $0) }
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 20)
                .padding(.bottom, 12)
            }
            if isEditing {
                InkPicker(inks: DayliColor.inks, selectedHex: $draft.inkHex)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeaderBar(hex: hex)
        .preference(key: BlocksBackKey.self, value: isCurrentPage && isEditing)
        .toolbar { toolbar }
        .sheet(item: $editing) { target in
            DayNoteEditor(
                day: target.day, pageID: page.id, notebook: notebook,
                existing: target.entry, kind: .vacation
            )
        }
    }

    // MARK: Trip details

    private var tripCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isEditing {
                TextField("Where are you going?", text: $draft.place)
                    .font(DayliFont.body(20, weight: .semibold))
                    .foregroundStyle(DayliColor.ink)
                    .textInputAutocapitalization(.words)
                DatePicker("From", selection: dateBinding(\.start), displayedComponents: .date)
                DatePicker("To", selection: dateBinding(\.end), in: draft.start.date()..., displayedComponents: .date)
            } else if settings.isPlanned {
                Text(settings.place.isEmpty ? "Trip" : settings.place)
                    .font(DayliFont.body(20, weight: .semibold))
                Text(rangeText(settings))
                    .font(DayliFont.body(15))
                    .foregroundStyle(DayliColor.mutedInk)
            } else {
                Text("Plan your trip")
                    .font(DayliFont.body(20, weight: .semibold))
                Text("Tap the pencil to add where you're going and when.")
                    .font(DayliFont.body(15))
                    .foregroundStyle(DayliColor.mutedInk)
            }
        }
        .font(DayliFont.body(16))
        .foregroundStyle(DayliColor.ink)
        .tint(DayliColor.teal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(cornerRadius: 16, padding: 16)
    }

    private func rangeText(_ settings: VacationPageSettings) -> String {
        guard let start = settings.start, let end = settings.end else { return "" }
        let first = start.date().formatted(.dateTime.month(.abbreviated).day())
        let last = end.date().formatted(.dateTime.month(.abbreviated).day().year())
        let count = settings.days.count
        return "\(first) to \(last) · \(count) \(count == 1 ? "day" : "days")"
    }

    private func dateBinding(_ keyPath: WritableKeyPath<Draft, DayKey>) -> Binding<Date> {
        Binding(
            get: { draft[keyPath: keyPath].date() },
            set: { newValue in
                draft[keyPath: keyPath] = DayKey(newValue)
                if draft.end < draft.start { draft.end = draft.start }
            }
        )
    }

    // MARK: Journal

    private var journalCard: some View {
        let showsEmptyMessage = !isEditing && savedText.length == 0
        return ZStack(alignment: .topLeading) {
            JournalTextView(
                text: isEditing ? $draft.text : .constant(savedText),
                inkHex: draft.inkHex,
                isEditable: isEditing,
                placeholder: "Write about the trip…"
            )
            .accessibilityHidden(showsEmptyMessage)
            if showsEmptyMessage {
                Text("Your trip journal. Tap the pencil to write.")
                    .font(DayliFont.body())
                    .foregroundStyle(DayliColor.mutedInk)
            }
        }
        .padding(EdgeInsets(top: 20, leading: 28, bottom: 20, trailing: 20))
        .frame(maxWidth: .infinity, minHeight: 200, maxHeight: 320, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(hex: notebook.paperHex))
                .shadow(color: DayliColor.sand, radius: 0, x: 0, y: 1)
                .shadow(color: DayliColor.ink.opacity(0.08), radius: 12, x: 0, y: 8)
        )
    }

    // MARK: Calendar access

    @ViewBuilder
    private var accessBanner: some View {
        switch events.access {
        case .granted:
            EmptyView()
        case .notAsked:
            VStack(alignment: .leading, spacing: 10) {
                Text("See your calendar events on these days. Dayli only reads them and never changes your calendars.")
                    .font(DayliFont.body(15))
                    .foregroundStyle(DayliColor.ink)
                Button("Show my calendar") { Task { await events.requestAccess() } }
                    .buttonStyle(.dayliPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .paperCard(cornerRadius: 16, padding: 16)
        case .denied:
            VStack(alignment: .leading, spacing: 10) {
                Text("Calendar access is off, so events don't show here. You can turn it on in Settings.")
                    .font(DayliFont.body(15))
                    .foregroundStyle(DayliColor.ink)
                Button("Open Settings") { events.openSettings() }
                    .buttonStyle(.dayliSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .paperCard(cornerRadius: 16, padding: 16)
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if isCurrentPage { pageToolbar }
    }

    @ToolbarContentBuilder
    private var pageToolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            let place = settings.place.trimmingCharacters(in: .whitespaces)
            MonthHeaderTitle(text: place.isEmpty || isEditing ? "Vacation" : place, hex: hex)
        }
        if isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: discard) { Label("Discard changes", systemImage: "xmark") }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) { Label("Save trip", systemImage: "checkmark") }
                    .buttonStyle(.borderedProminent)
                    .tint(DayliColor.teal)
                    .buttonBorderShape(.circle)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button(action: startEditing) { Label("Edit trip", systemImage: "pencil") }
            }
        }
    }

    // MARK: Actions

    private func startEditing() {
        let saved = settings
        let first = saved.start ?? month.firstDay
        draft = Draft(
            place: saved.place,
            start: first,
            end: saved.end ?? first.adding(days: 6),
            text: savedText,
            inkHex: draft.inkHex
        )
        saveError = nil
        isEditing = true
    }

    private func discard() {
        draft.text = NSAttributedString()
        saveError = nil
        isEditing = false
    }

    private func toggle(_ event: CalendarEvent) {
        var updated = settings
        updated.setDone(event.doneKey, !updated.isDone(event.doneKey))
        do {
            try page.setPayload(updated)
            try context.save()
            saveError = nil
        } catch {
            saveError = "Couldn't save that tick. Try again."
        }
    }

    private func save() {
        do {
            var updated = settings
            updated.place = draft.place.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.start = draft.start
            updated.end = max(draft.start, draft.end)
            try page.setPayload(updated)

            let plain = draft.text.string
            // Nothing written and nothing to change: leave no empty record behind.
            if journal != nil || !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let target: JournalEntry
                if let journal {
                    target = journal
                } else {
                    target = JournalEntry(kind: .vacation, month: month, pageID: page.id, notebook: notebook)
                    context.insert(target)
                }
                target.richText = try JournalRichText.encode(draft.text)
                target.plainText = plain
                target.touch()
            }
            try context.save()
            saveError = nil
            isEditing = false
        } catch {
            saveError = "Couldn't save your trip. Try again."
        }
    }
}
