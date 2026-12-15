import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// The year's Trackers landing page: one banner per tracker. Tap a banner to
/// open that tracker's year grid. A notebook can hold as many trackers as the
/// person likes.
struct TrackersPageView: View {
    let notebook: Notebook

    @State private var editing: Editing?

    /// The editor sheet's subject; `tracker` is nil when adding.
    private struct Editing: Identifiable {
        let id = UUID()
        let tracker: Tracker?
    }

    private var trackers: [Tracker] { notebook.activeTrackers }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PageTitle("Trackers", size: 34)
                if trackers.isEmpty {
                    Text("No trackers yet. Add one, like Water or Reading, then open it to log your days.")
                        .font(DayliFont.body())
                        .foregroundStyle(DayliColor.mutedInk)
                } else {
                    ForEach(trackers) { tracker in
                        NavigationLink {
                            TrackerYearView(notebook: notebook, tracker: tracker)
                        } label: {
                            TrackerRow(tracker: tracker, year: notebook.year)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button("Add a tracker") { editing = Editing(tracker: nil) }
                    .buttonStyle(.dayliPrimary)
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backLabel(notebook.title)
        .sheet(item: $editing) { subject in
            TrackerEditorSheet(notebook: notebook, tracker: subject.tracker)
        }
    }
}

/// A tracker on the landing page: its banner and how much of the year is logged.
private struct TrackerRow: View {
    let tracker: Tracker
    let year: Int

    var body: some View {
        VStack(spacing: 6) {
            TrackerBanner(
                name: tracker.name,
                seed: tracker.id.wobbleSeed,
                fill: Color(hex: tracker.levelColorHexes[1])
            )
            let days = tracker.daysLogged(inYear: year)
            Text(days == 1 ? "1 day logged in \(String(year))" : "\(days) days logged in \(String(year))")
                .font(DayliFont.caption())
                .foregroundStyle(DayliColor.mutedInk)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this tracker's year")
    }
}
