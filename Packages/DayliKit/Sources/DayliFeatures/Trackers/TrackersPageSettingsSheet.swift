import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// Colors and key for one tracker on one month Trackers page. They belong to
/// this page only: the tracker and other months keep theirs. Edits a draft;
/// writes on the checkmark.
struct TrackersPageSettingsSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let page: Page
    let tracker: Tracker

    /// Nil follows the tracker's own colors.
    @State private var paletteName: String?
    @State private var labels: [String]
    @State private var saveFailed = false

    init(page: Page, tracker: Tracker) {
        self.page = page
        self.tracker = tracker
        let look = page.trackersSettings.look(for: tracker)
        _paletteName = State(initialValue: look.levelColorHexes.flatMap { TrackerPalette.named(for: $0)?.name })
        _labels = State(initialValue: look.labels)
    }

    private var chosenHexes: [String] {
        paletteName.flatMap { name in TrackerPalette.all.first { $0.name == name }?.hexes } ?? tracker.levelColorHexes
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    colorRow(name: "Same as \(tracker.name)", hexes: tracker.levelColorHexes, isSelected: paletteName == nil) {
                        paletteName = nil
                    }
                    ForEach(TrackerPalette.all) { palette in
                        colorRow(name: palette.name, hexes: palette.hexes, isSelected: paletteName == palette.name) {
                            paletteName = palette.name
                        }
                    }
                } header: {
                    Text("Colors")
                } footer: {
                    Text("Only for this page. \(tracker.name) keeps its own colors everywhere else.")
                }
                Section {
                    ForEach(0..<3, id: \.self) { index in
                        HStack(spacing: 12) {
                            swatch(hex: chosenHexes[index], level: index + 1)
                            TextField(tracker.keyLabel(for: index + 1), text: $labels[index])
                        }
                    }
                } header: {
                    Text("Key")
                } footer: {
                    Text("Leave one blank to use \(tracker.name)'s own wording.")
                }
                if saveFailed {
                    Label("Couldn't save these settings. Try again.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .font(DayliFont.body())
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .navigationTitle(tracker.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard changes", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save settings", systemImage: "checkmark") }
                }
            }
        }
    }

    private func colorRow(name: String, hexes: [String], isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    ForEach(hexes, id: \.self) { hex in
                        Circle()
                            .fill(Color(hex: hex))
                            .overlay(Circle().strokeBorder(DayliColor.sand))
                            .frame(width: 26, height: 26)
                    }
                }
                Text(name).foregroundStyle(DayliColor.ink)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark").foregroundStyle(DayliColor.teal)
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func swatch(hex: String, level: Int) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color(hex: hex))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 0.5))
            .frame(width: 34, height: 25)
            .accessibilityHidden(true)
    }

    private func save() {
        var settings = page.trackersSettings
        settings.setLook(TrackerLook(levelColorHexes: paletteName == nil ? nil : chosenHexes, labels: labels), for: tracker)
        do {
            try page.setPayload(settings)
            page.touch()
            try context.save()
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}
