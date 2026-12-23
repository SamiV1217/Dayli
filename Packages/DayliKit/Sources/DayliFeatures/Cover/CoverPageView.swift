import SwiftUI
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// A month's cover: its name on colored paper, with the person's own drawing.
struct CoverPageView: View {
    @Environment(\.drawingStore) private var drawingStore
    @Environment(\.isCurrentPage) private var isCurrentPage
    let page: Page
    let notebook: Notebook
    let month: MonthKey

    /// The drawing's own bounds, which may reach past the design page.
    @State private var art: (image: UIImage, bounds: CGRect)?
    /// The area the cover fills, so the editor can show the same shape.
    @State private var coverSize = CoverLayout.designSize
    @State private var editing: CoverEditorSheet.Tab?

    private var settings: CoverPageSettings { page.coverSettings }

    var body: some View {
        GeometryReader { geometry in
            let rect = CoverLayout.pageRect(in: geometry.size)
            ZStack(alignment: .topLeading) {
                CoverPrint(lettering: settings.lettering, title: settings.title(for: month))
                if let art {
                    Image(uiImage: art.image)
                        .resizable()
                        .frame(width: art.bounds.width, height: art.bounds.height)
                        .offset(x: art.bounds.minX, y: art.bounds.minY)
                }
            }
            .frame(width: CoverLayout.designSize.width, height: CoverLayout.designSize.height,
                   alignment: .topLeading)
            .scaleEffect(rect.width / CoverLayout.designSize.width)
            .position(x: rect.midX, y: rect.midY)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { coverSize = $0 }
        .clipped()
        .background(Color(hex: settings.paperHex ?? notebook.paperHex).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .task(id: page.updatedAt) { loadArt() }
        .fullScreenCover(item: $editing, onDismiss: loadArt) { tab in
            CoverEditorSheet(page: page, notebook: notebook, month: month,
                             coverSize: coverSize, tab: tab)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if isCurrentPage {
            ToolbarItem(placement: .primaryAction) {
                Button { editing = .draw } label: { Label("Edit cover", systemImage: "pencil") }
            }
        }
    }

    private var accessibilityText: String {
        var text = "Cover for \(month.name()) \(String(month.year))"
        if settings.lettering != .drawn, settings.title(for: month) != month.name() {
            text += ", titled \(settings.title(for: month))"
        }
        return art == nil ? text : text + ", with your drawing"
    }

    private func loadArt() {
        let id = AssetIDs.coverDrawingID(forNotebook: notebook.id, month: month)
        guard let drawing = drawingStore?.loadDrawing(id), !drawing.strokes.isEmpty else {
            art = nil
            return
        }
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            art = (drawing.image(from: drawing.bounds, scale: 3), drawing.bounds)
        }
    }
}
