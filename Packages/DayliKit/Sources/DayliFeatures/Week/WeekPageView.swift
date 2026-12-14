import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// A Week page: the seven days of the page's chosen week, each with its iOS
/// calendar events (tick them off) and a note to write or draw.
///
/// The pencil switches to editing, where each day offers "Write or draw" and
/// the page's week can be changed. The week change is a draft: ✓ keeps it,
/// ✕ drops it. Ticks and day notes save as they're made.
struct WeekPageView: View {
    @Environment(\.modelContext) private var context
    @StateObject private var events = CalendarEventSource()

    let page: Page
    let notebook: Notebook
    let month: MonthKey

    @State private var isEditing = false
    @State private var draftWeekStart: DayKey?
    @State private var editingDay: DayKey?
    @State private var saveError: String?

    private var savedWeekStart: DayKey { page.weekSettings.resolvedWeekStart(in: month) }
    private var weekStart: DayKey { (isEditing ? draftWeekStart : nil) ?? savedWeekStart }

    var body: some View {
        let days = weekStart.weekDays
        // Reading `revision` reloads events when the calendar changes.
        let byDay = events.revision >= 0 ? events.events(on: days, hiding: notebook) : [:]
        let settings = page.weekSettings

        ScrollView {
            VStack(spacing: 8) {
                accessBanner
                if isEditing {
                    weekPicker
                }
                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.danger)
                }
                ForEach(days.indices, id: \.self) { index in
                    let day = days[index]
                    WeekDayRow(
                        day: day,
                        color: DayliColor.weekdays[index % DayliColor.weekdays.count],
                        events: byDay[day] ?? [],
                        notes: [notebook.dayNote(for: day)].compactMap { $0 },
                        isDone: { settings.isDone($0.doneKey) },
                        toggle: toggle,
                        isEditing: isEditing,
                        writeOrDraw: { _ in editingDay = day }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 20) // room between the month-colored bar and the first day
            .padding(.bottom, 20)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeaderBar(hex: notebook.colorHex(for: month))
        .preference(key: BlocksBackKey.self, value: isCurrentPage && isEditing)
        .toolbar { toolbar }
        .sheet(item: $editingDay) { day in
            DayNoteEditor(day: day, pageID: page.id, notebook: notebook, existing: notebook.dayNote(for: day))
        }
    }

    private var title: String {
        "Week of " + weekStart.date().formatted(.dateTime.month(.wide).day())
    }

    @Environment(\.isCurrentPage) private var isCurrentPage

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if isCurrentPage { pageToolbar }
    }

    @ToolbarContentBuilder
    private var pageToolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            MonthHeaderTitle(text: title, hex: notebook.colorHex(for: month), size: 28)
        }
        if isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    draftWeekStart = nil
                    isEditing = false
                } label: { Label("Discard changes", systemImage: "xmark") }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: saveWeek) { Label("Save week", systemImage: "checkmark") }
                    .buttonStyle(.borderedProminent)
                    .tint(DayliColor.teal)
                    .buttonBorderShape(.circle)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    draftWeekStart = savedWeekStart
                    saveError = nil
                    isEditing = true
                } label: { Label("Edit week", systemImage: "pencil") }
            }
        }
    }

    /// Picks which of this month's weeks the page shows.
    private var weekPicker: some View {
        Picker("Week", selection: Binding(
            get: { draftWeekStart ?? savedWeekStart },
            set: { draftWeekStart = $0 }
        )) {
            ForEach(month.weekStarts(), id: \.self) { start in
                Text("Week of " + start.date().formatted(.dateTime.month(.abbreviated).day()))
                    .tag(start)
            }
        }
        .pickerStyle(.menu)
        .tint(DayliColor.ink)
        .font(DayliFont.body(15, weight: .semibold))
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard(cornerRadius: 16, padding: 8)
    }

    @ViewBuilder
    private var accessBanner: some View {
        switch events.access {
        case .granted:
            EmptyView()
        case .notAsked:
            VStack(alignment: .leading, spacing: 10) {
                Text("See your calendar events on this week. Dayli only reads them and never changes your calendars.")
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

    private func toggle(_ event: CalendarEvent) {
        var settings = page.weekSettings
        settings.setDone(event.doneKey, !settings.isDone(event.doneKey))
        do {
            try page.setPayload(settings)
            try context.save()
            saveError = nil
        } catch {
            saveError = "Couldn't save that tick. Try again."
        }
    }

    private func saveWeek() {
        guard let draftWeekStart, draftWeekStart != savedWeekStart else {
            isEditing = false
            return
        }
        var settings = page.weekSettings
        settings.weekStart = draftWeekStart
        do {
            try page.setPayload(settings)
            try context.save()
            saveError = nil
            isEditing = false
        } catch {
            saveError = "Couldn't change the week. Try again."
        }
    }
}

struct WeekDayRow: View {
    @Environment(\.drawingStore) private var drawingStore

    let day: DayKey
    let color: Color
    let events: [CalendarEvent]
    let notes: [JournalEntry]
    let isDone: (CalendarEvent) -> Bool
    let toggle: (CalendarEvent) -> Void
    let isEditing: Bool
    /// The Vacation page: entries can be added or changed without the page's
    /// edit mode, and a day can hold several. Called with the entry to
    /// change, or nil for a new one.
    var alwaysEditable = false
    let writeOrDraw: (JournalEntry?) -> Void

    private var showsPrompt: Bool { isEditing || alwaysEditable }
    private var shownNotes: [JournalEntry] { notes.filter { !$0.plainText.isEmpty || $0.drawingID != nil } }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(spacing: 2) {
                Text(day.date().formatted(.dateTime.weekday(.abbreviated)))
                    .font(DayliFont.body(17, weight: .bold))
                Text(String(day.day))
                    .font(DayliFont.caption(14, weight: .semibold))
            }
            .foregroundStyle(DayliColor.ink)
            .frame(width: 64)
            .frame(minHeight: 64, maxHeight: .infinity)
            .background(color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(day.date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
            .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(events) { event in
                    EventLine(event: event, done: isDone(event)) { toggle(event) }
                }
                ForEach(shownNotes) { note in
                    noteView(note)
                        .contentShape(Rectangle())
                        .onTapGesture { if alwaysEditable || isEditing { writeOrDraw(note) } }
                        .accessibilityAddTraits(alwaysEditable ? .isButton : [])
                        .accessibilityHint(alwaysEditable ? "Double-tap to change this entry" : "")
                    if note.id != shownNotes.last?.id {
                        Divider().padding(.leading, 8)
                    }
                }
                if events.isEmpty && !hasNote && !showsPrompt {
                    Text("Nothing scheduled")
                        .font(DayliFont.caption(14, weight: .medium))
                        .foregroundStyle(DayliColor.mutedInk)
                        .frame(minHeight: 44)
                        .padding(.leading, 8)
                }
                if showsPrompt {
                    Button { writeOrDraw(alwaysEditable ? nil : notes.first) } label: {
                        Label(promptTitle, systemImage: "pencil.tip")
                            .font(DayliFont.caption(13, weight: .semibold))
                            .foregroundStyle(DayliColor.mutedInk)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(DayliColor.border, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 4)
                    .padding(.leading, 8)
                }
            }
            .padding(EdgeInsets(top: 6, leading: 4, bottom: 6, trailing: 12))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Lets the colored day column stretch to the row's full height.
        .fixedSize(horizontal: false, vertical: true)
        .background(DayliColor.paper)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: DayliColor.sand, radius: 0, x: 0, y: 1)
    }

    private func coloredText(_ note: JournalEntry) -> AttributedString? {
        guard let data = note.richText else { return nil }
        let text = JournalRichText.styled(JournalRichText.decode(data, fallback: note.plainText))
        return try? AttributedString(text, including: \.uiKit)
    }

    private var hasNote: Bool { !shownNotes.isEmpty }

    private var promptTitle: String {
        if alwaysEditable { return hasNote ? "Add another entry" : "Write or draw" }
        return hasNote ? "Edit note" : "Write or draw"
    }

    private func noteView(_ note: JournalEntry) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if !note.plainText.isEmpty {
                if let colored = coloredText(note) {
                    // Trip entries keep the pen color of each run.
                    Text(colored)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(note.plainText)
                        .font(DayliFont.handwriting(24))
                        .foregroundStyle(DayliColor.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let image = drawingStore?.loadThumbnail(note.thumbnailID) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: note.plainText.isEmpty ? .infinity : 80, maxHeight: 80, alignment: .leading)
                    .accessibilityLabel("Drawing")
            }
        }
        .padding(.leading, 8)
        .padding(.vertical, 4)
    }
}

struct EventLine: View {
    let event: CalendarEvent
    let done: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(DayliColor.ink, lineWidth: 2)
                    .background(RoundedRectangle(cornerRadius: 7).fill(done ? DayliColor.teal : .clear))
                    .overlay {
                        if done {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 24, height: 24)
                    .frame(width: 44, height: 44)
                Text(event.isAllDay ? "All day" : event.start.formatted(date: .omitted, time: .shortened))
                    .font(DayliFont.caption(13, weight: .bold))
                    .foregroundStyle(DayliColor.mutedInk)
                    .frame(minWidth: 44, alignment: .leading)
                Text(event.title)
                    .font(DayliFont.body(15, weight: .semibold))
                    .foregroundStyle(done ? DayliColor.mutedInk : DayliColor.ink)
                    .strikethrough(done)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(event.title), \(event.isAllDay ? "all day" : event.start.formatted(date: .omitted, time: .shortened))")
        .accessibilityValue(done ? "Done" : "Not done")
        .accessibilityHint("Double-tap to mark it \(done ? "not done" : "done")")
    }
}
