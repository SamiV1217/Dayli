import SwiftUI
import SwiftData
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// Draw on a month's cover and pick its paper, lettering and trace guide.
/// Works on a draft: ✓ saves, ✕ discards.
struct CoverEditorSheet: View {
    enum Tab: String, Identifiable, CaseIterable {
        case draw, details
        var id: String { rawValue }
        var title: String { rawValue.capitalized }
    }

    @Environment(\.modelContext) private var context
    @Environment(\.drawingStore) private var drawingStore
    @Environment(\.dismiss) private var dismiss

    let page: Page
    let notebook: Notebook
    let month: MonthKey
    /// The area the cover fills on this screen.
    let coverSize: CGSize
    @State var tab: Tab

    @State private var settings = CoverPageSettings()
    /// In `CoverLayout.designSize` coordinates.
    @State private var drawing = PKDrawing()
    @State private var isLoaded = false
    /// Bumped to rebuild the canvas after clearing.
    @State private var generation = 0

    private var assetID: UUID { AssetIDs.coverDrawingID(forNotebook: notebook.id, month: month) }
    private var paperHex: String { settings.paperHex ?? notebook.paperHex }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Cover settings", selection: $tab) {
                    ForEach(Tab.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                canvas
                if tab == .details {
                    details
                }
            }
            .padding(16)
            // Leaves room for the tool picker.
            .padding(.bottom, tab == .draw ? 150 : 0)
            .dayliBackground()
            .navigationTitle("Edit cover")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard changes", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save cover", systemImage: "checkmark") }
                        .disabled(!isLoaded)
                }
            }
            .task {
                guard !isLoaded else { return }
                settings = page.coverSettings
                drawing = drawingStore?.loadDrawing(assetID) ?? PKDrawing()
                isLoaded = true
            }
        }
    }

    /// The whole cover in the shape it has on screen, a little smaller so the
    /// tool picker doesn't hide the bottom of it.
    private var canvas: some View {
        GeometryReader { geometry in
            let sheet = CoverLayout.fit(coverSize, in: geometry.size)
            let page = CoverLayout.pageRect(in: sheet.size)
            let scale = page.width / CoverLayout.designSize.width
            let toSheet = CGAffineTransform(scaleX: scale, y: scale)
                .concatenating(CGAffineTransform(translationX: page.minX, y: page.minY))
            ZStack {
                Color(hex: paperHex)
                CoverPrint(lettering: settings.lettering,
                           title: settings.title(for: month), guide: settings.guide)
                    .scaleEffect(scale)
                    .frame(width: page.width, height: page.height)
                    .position(x: page.midX, y: page.midY)
                if isLoaded {
                    DrawingCanvas(
                        initialDrawing: drawing.transformed(using: toSheet),
                        showsToolPicker: tab == .draw
                    ) {
                        drawing = $0.transformed(using: toSheet.inverted())
                    }
                    .id("\(generation)-\(sheet.width)")
                    .accessibilityLabel("Cover drawing area")
                }
            }
            .frame(width: sheet.width, height: sheet.height)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .position(x: sheet.midX, y: sheet.midY)
        }
    }

    private var details: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                ForEach(CoverPageSettings.papers, id: \.hex) { paper in
                    Button { settings.paperHex = paper.hex } label: {
                        swatch(isSelected: paperHex == paper.hex, fill: Color(hex: paper.hex))
                    }
                    .accessibilityLabel("\(paper.name) paper")
                    .accessibilityAddTraits(paperHex == paper.hex ? .isSelected : [])
                }
            }
            titleControls
            HStack(spacing: 6) {
                ForEach(CoverGuide.allCases, id: \.self) { guide in
                    Button { settings.guide = guide } label: {
                        swatch(isSelected: settings.guide == guide, fill: DayliColor.paper)
                            .overlay(CoverGuideShape(guide: guide).padding(6))
                    }
                    .accessibilityLabel(guide.title)
                    .accessibilityAddTraits(settings.guide == guide ? .isSelected : [])
                }
            }
            Text("Trace guide: \(settings.guide.title). It never prints.")
                .font(DayliFont.caption())
                .foregroundStyle(DayliColor.mutedInk)
            Button(role: .destructive) {
                drawing = PKDrawing()
                generation += 1
            } label: {
                Label("Clear drawing", systemImage: "trash")
                    .font(DayliFont.button(15))
                    .foregroundStyle(DayliColor.danger)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .buttonStyle(.plain)
    }

    /// Type the title (in a choice of lettering) or draw it by hand.
    @ViewBuilder
    private var titleControls: some View {
        Picker("Title", selection: isDrawnTitle) {
            Text("Type it").tag(false)
            Text("Draw it").tag(true)
        }
        .pickerStyle(.segmented)
        if settings.lettering == .drawn {
            Button { tab = .draw } label: {
                Label("Draw your title", systemImage: "pencil")
                    .font(DayliFont.button(15))
                    .foregroundStyle(DayliColor.teal)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        } else {
            TextField(month.name(), text: typedTitle)
                .font(DayliFont.body())
                .foregroundStyle(DayliColor.ink)
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12).fill(DayliColor.paper))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(DayliColor.border, lineWidth: 1.5))
                .accessibilityLabel("Cover title")
            Picker("Lettering", selection: $settings.lettering) {
                ForEach(CoverLettering.typed, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var isDrawnTitle: Binding<Bool> {
        Binding(get: { settings.lettering == .drawn },
                set: { settings.lettering = $0 ? .drawn : .script })
    }

    private var typedTitle: Binding<String> {
        Binding(get: { settings.customTitle ?? "" },
                set: { settings.customTitle = $0.isEmpty ? nil : $0 })
    }

    private func swatch(isSelected: Bool, fill: Color) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(fill)
            .strokeBorder(isSelected ? DayliColor.ink : DayliColor.border, lineWidth: isSelected ? 3 : 1.5)
            .frame(height: 46)
    }

    private func save() {
        do {
            let thumbnailID = AssetIDs.thumbnailID(forDrawing: assetID)
            if drawing.strokes.isEmpty {
                drawingStore?.delete(drawingID: assetID, thumbnailID: thumbnailID)
            } else {
                _ = try drawingStore?.save(drawing, replacing: (assetID, thumbnailID))
            }
            // Touches the page, which tells the cover to reload its art.
            try page.setPayload(settings)
            try context.save()
            dismiss()
        } catch {
            assertionFailure("Couldn't save the cover: \(error)")
        }
    }
}
