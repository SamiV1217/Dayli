import SwiftUI
import PencilKit
import DayliDesignSystem

/// The one PencilKit canvas used everywhere Dayli lets people draw: mood
/// shapes, covers, gratitude, thoughts, drawing setup.
///
/// It uses the standard `PKToolPicker` so people get the iOS drawing tools
/// they already know. The canvas owns its drawing while it's on screen and
/// reports changes through `onChange`; callers keep the latest value in a
/// draft and save it on Done (✓) or drop it on ✕.
public struct DrawingCanvas: UIViewRepresentable {
    private let initialDrawing: PKDrawing
    private let showsToolPicker: Bool
    private let drawingPolicy: PKCanvasViewDrawingPolicy
    private let onChange: (PKDrawing) -> Void

    /// - Parameters:
    ///   - drawingPolicy: `.default` follows the system's "Only Draw with
    ///     Apple Pencil" setting on iPad and allows finger drawing on iPhone.
    public init(
        initialDrawing: PKDrawing = PKDrawing(),
        showsToolPicker: Bool = true,
        drawingPolicy: PKCanvasViewDrawingPolicy = .default,
        onChange: @escaping (PKDrawing) -> Void
    ) {
        self.initialDrawing = initialDrawing
        self.showsToolPicker = showsToolPicker
        self.drawingPolicy = drawingPolicy
        self.onChange = onChange
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(onChange: onChange)
    }

    public func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.drawing = initialDrawing
        canvas.delegate = context.coordinator
        canvas.drawingPolicy = drawingPolicy
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.tool = PKInkingTool(.pen, color: UIColor(DayliColor.ink), width: 4)
        context.coordinator.toolPicker.addObserver(canvas)
        return canvas
    }

    public func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.onChange = onChange
        canvas.drawingPolicy = drawingPolicy
        let toolPicker = context.coordinator.toolPicker
        // The canvas must be in a window before it can become first responder.
        DispatchQueue.main.async {
            guard canvas.window != nil else { return }
            toolPicker.setVisible(showsToolPicker, forFirstResponder: canvas)
            if showsToolPicker {
                canvas.becomeFirstResponder()
            } else {
                canvas.resignFirstResponder()
            }
        }
    }

    public static func dismantleUIView(_ canvas: PKCanvasView, coordinator: Coordinator) {
        coordinator.toolPicker.setVisible(false, forFirstResponder: canvas)
        coordinator.toolPicker.removeObserver(canvas)
        canvas.resignFirstResponder()
    }

    public final class Coordinator: NSObject, PKCanvasViewDelegate {
        let toolPicker = PKToolPicker()
        var onChange: (PKDrawing) -> Void

        init(onChange: @escaping (PKDrawing) -> Void) {
            self.onChange = onChange
        }

        public func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            onChange(canvasView.drawing)
        }
    }
}
