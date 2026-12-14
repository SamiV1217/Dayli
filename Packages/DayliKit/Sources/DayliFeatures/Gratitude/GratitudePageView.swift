import SwiftUI
import DayliCore
import DayliDesignSystem

/// The month's Gratitude page: a summary card with a dot for every day that
/// has an entry, today's prompt, and the entries, newest day first.
///
/// Reading is the default. Writing and editing happen in
/// `GratitudeEntryEditor`, which works on a draft (see `MoodDayEditor`).
struct GratitudePageView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass

    let page: Page
    let notebook: Notebook
    let month: MonthKey

    @State private var target: EditTarget?
    @State private var promptOffset = 0

    struct EditTarget: Identifiable {
        let id = UUID()
        let entry: JournalEntry?
        let day: DayKey
        let prompt: String?
    }

    private var today: DayKey { DayKey.today() }

    /// The day a new entry starts on: today in the current month, otherwise
    /// the last day of a past month or the first day of a future one.
    private var newEntryDay: DayKey {
        if today.monthKey == month { return today }
        return month < today.monthKey ? (month.days.last ?? month.firstDay) : month.firstDay
    }

    private var isWide: Bool { sizeClass == .regular }

    var body: some View {
        let entries = notebook.gratitudeEntries(for: month)
        Group {
            if isWide {
                HStack(alignment: .top, spacing: 32) {
                    VStack(spacing: 16) {
                        summaryCard(entries: entries)
                        promptCard
                        Spacer(minLength: 0)
                    }
                    .frame(width: 400)
                    entryList(entries)
                }
            } else {
                VStack(spacing: 12) {
                    summaryCard(entries: entries)
                    promptCard
                    entryList(entries)
                }
            }
        }
        .padding(.horizontal, isWide ? 48 : 16)
        .padding(.bottom, 12)
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                PageTitle("Gratitude", size: isWide ? 40 : 30)
            }
        }
        .sheet(item: $target) { target in
            GratitudeEntryEditor(
                page: page,
                notebook: notebook,
                month: month,
                existing: target.entry,
                day: target.day,
                prompt: target.prompt
            )
        }
    }

    // MARK: Summary

    private func summaryCard(entries: [JournalEntry]) -> some View {
        let marked = notebook.gratitudeDays(for: month)
        let elapsed = today.monthKey == month ? today.day : month.numberOfDays
        let countText = entries.count == 1 ? "1 entry" : "\(entries.count) entries"
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(month.name()) gratitude")
                .font(DayliFont.caption(13, weight: .bold))
                .textCase(.uppercase)
                .tracking(0.5)
                .foregroundStyle(DayliColor.ink)
            Text(countText)
                .font(DayliFont.title(isWide ? 60 : 40))
                .foregroundStyle(DayliColor.ink)
            FlowRow(spacing: isWide ? 8 : 6) {
                ForEach(month.days) { day in
                    dot(for: day, hasEntry: marked.contains(day.day))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "Entries on \(marked.count) of the \(elapsed) days so far in \(month.name())"
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: isWide ? 22 : 14, leading: isWide ? 24 : 18, bottom: isWide ? 24 : 16, trailing: isWide ? 24 : 18))
        .background(
            RoundedRectangle(cornerRadius: isWide ? 24 : 20, style: .continuous).fill(DayliColor.butter)
        )
    }

    private func dot(for day: DayKey, hasEntry: Bool) -> some View {
        let isToday = day == today
        let size: CGFloat = isWide ? 18 : 14
        return Circle()
            .fill(hasEntry ? DayliColor.teal : Color.clear)
            .overlay(
                Circle().strokeBorder(
                    isToday ? DayliColor.ink : (hasEntry ? DayliColor.teal : DayliColor.border),
                    lineWidth: isToday ? 2.5 : 2
                )
            )
            .frame(width: size, height: size)
    }

    // MARK: Prompt

    private var promptCard: some View {
        let day = newEntryDay
        let prompt = GratitudePrompts.prompt(for: day, offset: promptOffset)
        let heading = day == today
            ? "Today, \(day.date().formatted(.dateTime.weekday(.wide).day()))"
            : "Add an entry for \(day.date().formatted(.dateTime.month(.wide).day()))"
        return VStack(alignment: .leading, spacing: 8) {
            Text(heading)
                .font(DayliFont.caption(13, weight: .bold))
                .textCase(.uppercase)
                .tracking(0.5)
                .foregroundStyle(DayliColor.mutedInk)
            Text(prompt)
                .font(DayliFont.handwriting(isWide ? 30 : 24, weight: .semibold))
                .foregroundStyle(DayliColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button {
                    target = EditTarget(entry: nil, day: day, prompt: prompt)
                } label: {
                    Label("Write", systemImage: "pencil")
                        .font(DayliFont.body(isWide ? 16 : 14, weight: .bold))
                        .foregroundStyle(DayliColor.teal)
                        .frame(minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 8)
                Button("Another prompt") { promptOffset += 1 }
                    .buttonStyle(.plain)
                    .font(DayliFont.body(isWide ? 15 : 13, weight: .bold))
                    .foregroundStyle(DayliColor.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Capsule().strokeBorder(DayliColor.border, lineWidth: 1.5))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, isWide ? 22 : 14)
        .padding(.vertical, isWide ? 18 : 12)
        .overlay(
            RoundedRectangle(cornerRadius: isWide ? 20 : 16, style: .continuous)
                .strokeBorder(DayliColor.border, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        )
    }

    // MARK: Entries

    @ViewBuilder
    private func entryList(_ entries: [JournalEntry]) -> some View {
        if entries.isEmpty {
            Text("Nothing here yet. Tap Write to add your first line.")
                .font(DayliFont.body())
                .foregroundStyle(DayliColor.mutedInk)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 12)
        } else {
            ScrollView {
                LazyVStack(spacing: isWide ? 10 : 8) {
                    ForEach(entries) { entry in
                        if let day = entry.dayRaw.flatMap(DayKey.init(rawValue:)) {
                            Button {
                                target = EditTarget(entry: entry, day: day, prompt: nil)
                            } label: {
                                entryRow(entry, day: day)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .accessibilityLabel("Gratitude entries")
        }
    }

    private func entryRow(_ entry: JournalEntry, day: DayKey) -> some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(day.date().formatted(.dateTime.weekday(.abbreviated)))
                    .font(DayliFont.body(isWide ? 18 : 16, weight: .bold))
                Text(String(day.day))
                    .font(DayliFont.body(isWide ? 16 : 14, weight: .semibold))
            }
            .foregroundStyle(DayliColor.ink)
            .frame(width: isWide ? 84 : 60)
            .frame(maxHeight: .infinity)
            .background(DayliColor.weekdays[day.weekdayIndex])

            Text(entry.plainText)
                .font(DayliFont.handwriting(isWide ? 28 : 22, weight: .semibold))
                .foregroundStyle(DayliColor.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, isWide ? 22 : 14)
                .padding(.vertical, isWide ? 14 : 10)
        }
        .background(DayliColor.paper)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: DayliColor.sand, radius: 0, x: 0, y: 1)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit this entry")
        .accessibilityAddTraits(.isButton)
    }
}
