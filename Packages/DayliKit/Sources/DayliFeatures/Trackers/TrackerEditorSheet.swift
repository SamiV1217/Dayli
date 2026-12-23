import SwiftUI
import SwiftData
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// Add or edit a tracker: a name and a named color set. Edits a draft;
/// writes on the checkmark.
struct TrackerEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.drawingStore) private var drawingStore

    let notebook: Notebook
    let tracker: Tracker?

    @State private var name: String
    @State private var paletteName: String
    @State private var labels: [String]
    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false
    @State private var bannerStyle: TrackerBannerStyle
    /// A banner drawn in this session, not saved yet. Nil means it is unchanged.
    @State private var bannerDrawing: PKDrawing?
    @State private var drawingBanner = false
    @State private var saveFailed = false
    @State private var confirmingDelete = false

    init(notebook: Notebook, tracker: Tracker?) {
        self.notebook = notebook
        self.tracker = tracker
        _name = State(initialValue: tracker?.name ?? "")
        _bannerStyle = State(initialValue: tracker?.bannerStyle ?? .swallowtail)
        _labels = State(initialValue: [tracker?.level1Label ?? "", tracker?.level2Label ?? "", tracker?.level3Label ?? ""])
        let current = tracker.flatMap { TrackerPalette.named(for: $0.levelColorHexes) }
        _paletteName = State(initialValue: (current ?? TrackerPalette.all[0]).name)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, like Water or Reading", text: $name)
                Section("Colors") {
                    ForEach(TrackerPalette.all) { palette in
                        Button {
                            paletteName = palette.name
                        } label: {
                            HStack(spacing: 12) {
                                HStack(spacing: 4) {
                                    ForEach(palette.hexes, id: \.self) { hex in
                                        Circle()
                                            .fill(Color(hex: hex))
                                            .overlay(Circle().strokeBorder(DayliColor.sand))
                                            .frame(width: 26, height: 26)
                                    }
                                }
                                Text(palette.name).foregroundStyle(DayliColor.ink)
                                Spacer()
                                if palette.name == paletteName {
                                    Image(systemName: "checkmark").foregroundStyle(DayliColor.teal)
                                }
                            }
                        }
                        .accessibilityAddTraits(palette.name == paletteName ? .isSelected : [])
                    }
                }
                Section("Banner") {
                    bannerChoices
                }
                Section("Key") {
                    ForEach(0..<3, id: \.self) { index in
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color(hex: chosenHexes[index]))
                                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 0.5))
                                .overlay {
                                    if showNumbers {
                                        Text("\(index + 1)")
                                            .font(DayliFont.caption(10))
                                            .foregroundStyle(index == 2 ? DayliColor.creamLight : DayliColor.ink)
                                    }
                                }
                                .frame(width: 34, height: 25)
                                .accessibilityHidden(true)
                            TextField("Level \(index + 1)", text: $labels[index])
                        }
                    }
                }
                if tracker != nil {
                    Button("Delete tracker", role: .destructive) { confirmingDelete = true }
                        .foregroundStyle(DayliColor.danger)
                }
                if saveFailed {
                    Label("Couldn't save this tracker. Try again.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .font(DayliFont.body())
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .navigationTitle(tracker == nil ? "New tracker" : "Edit tracker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard changes", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save tracker", systemImage: "checkmark") }
                        .disabled(trimmedName.isEmpty)
                }
            }
            .sheet(isPresented: $drawingBanner) {
                TrackerBannerDrawingSheet(name: trimmedName, trackerID: tracker?.id, initial: bannerDrawing) { drawing in
                    bannerDrawing = drawing
                    bannerStyle = drawing.strokes.isEmpty ? .swallowtail : .drawn
                }
            }
            .confirmationDialog("Delete this tracker and everything logged on it?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete tracker", role: .destructive, action: delete)
            }
        }
    }

    /// The ready-made banners to pick from, and a tile to draw your own.
    private var bannerChoices: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(TrackerBannerStyle.templates) { style in
                    Button { bannerStyle = style } label: {
                        TrackerBanner(
                            name: trimmedName.isEmpty ? "Name" : trimmedName,
                            seed: tracker?.id.wobbleSeed ?? 1,
                            fill: Color(hex: chosenHexes[1]),
                            style: style,
                            compact: true
                        )
                        .frame(width: 170, height: 64)
                        .bannerChoiceFrame(isSelected: bannerStyle == style)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(style.title) banner")
                    .accessibilityAddTraits(bannerStyle == style ? .isSelected : [])
                }
                Button { drawingBanner = true } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "pencil.tip")
                        Text(bannerStyle == .drawn ? "Edit your drawing" : "Draw your own")
                            .font(DayliFont.caption(13, weight: .bold))
                    }
                    .foregroundStyle(DayliColor.ink)
                    .frame(width: 170, height: 64)
                    .bannerChoiceFrame(isSelected: bannerStyle == .drawn, dashed: bannerStyle != .drawn)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(bannerStyle == .drawn ? "Edit your drawn banner" : "Draw your own banner")
                .accessibilityAddTraits(bannerStyle == .drawn ? .isSelected : [])
            }
            .padding(.vertical, 6)
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
    }

    private var chosenHexes: [String] {
        (TrackerPalette.all.first { $0.name == paletteName } ?? TrackerPalette.all[0]).hexes
    }

    private func save() {
        // Check before touching any model, so a failed save leaves nothing half-written.
        if bannerDrawing != nil && drawingStore == nil {
            saveFailed = true
            return
        }
        let target: Tracker
        if let tracker {
            tracker.name = trimmedName
            tracker.levelColorHexes = chosenHexes
            tracker.setKeyLabels(labels)
            target = tracker
        } else {
            let order = (notebook.activeTrackers.last?.order ?? -1) + 1
            target = Tracker(name: trimmedName, levelColorHexes: chosenHexes, order: order, notebook: notebook)
            target.setKeyLabels(labels)
            context.insert(target)
        }
        target.bannerStyle = bannerStyle
        if let bannerDrawing, let drawingStore {
            let drawingID = AssetIDs.trackerBannerDrawingID(forTracker: target.id)
            let thumbnailID = AssetIDs.thumbnailID(forDrawing: drawingID)
            do {
                if bannerDrawing.strokes.isEmpty {
                    drawingStore.delete(drawingID: drawingID, thumbnailID: thumbnailID)
                } else {
                    _ = try drawingStore.save(bannerDrawing, replacing: (drawingID, thumbnailID),
                                              thumbnailSize: CGSize(width: 900, height: 300))
                }
            } catch {
                saveFailed = true
                return
            }
        }
        target.touch()
        finish()
    }

    private func delete() {
        guard let tracker else { return }
        tracker.markDeleted()
        (tracker.entries ?? []).forEach { $0.markDeleted() }
        let drawingID = AssetIDs.trackerBannerDrawingID(forTracker: tracker.id)
        drawingStore?.delete(drawingID: drawingID, thumbnailID: AssetIDs.thumbnailID(forDrawing: drawingID))
        finish()
    }

    private func finish() {
        do {
            try context.save()
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

private extension View {
    /// The frame around a banner choice: teal when chosen, dashed when it is
    /// an invitation to draw.
    func bannerChoiceFrame(isSelected: Bool, dashed: Bool = false) -> some View {
        self
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DayliColor.paper))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isSelected ? DayliColor.teal : DayliColor.border,
                        style: StrokeStyle(lineWidth: isSelected ? 3 : 1, dash: dashed ? [5, 4] : [])
                    )
            )
    }
}
