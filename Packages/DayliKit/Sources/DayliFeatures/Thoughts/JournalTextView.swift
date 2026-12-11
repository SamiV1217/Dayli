import SwiftUI
import UIKit
import DayliDesignSystem

/// Typed journal text in Caveat, where each run keeps the ink it was written
/// in. Used read-only to show a page and editable on the page's edit screen.
///
/// Stored as RTF in `JournalEntry.richText` (see `JournalRichText`) so colors
/// survive sync; the font is reapplied on load so it always matches the brand
/// type and the person's Dynamic Type size.
struct JournalTextView: UIViewRepresentable {
    @Binding var text: NSAttributedString
    /// The ink new typing uses, and the ink applied to selected text when it
    /// changes.
    var inkHex: String
    var isEditable: Bool
    var placeholder: String = "Write here…"

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.isScrollEnabled = true
        view.alwaysBounceVertical = true
        view.keyboardDismissMode = .interactive
        view.delegate = context.coordinator
        view.attributedText = JournalRichText.styled(text)
        view.isEditable = isEditable
        view.isSelectable = isEditable
        view.typingAttributes = JournalRichText.attributes(inkHex: inkHex)
        view.accessibilityLabel = "Thoughts"
        context.coordinator.inkHex = inkHex
        context.coordinator.updatePlaceholder(in: view)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if view.isEditable != isEditable {
            // Changing focus during a SwiftUI update loops forever (dismissing
            // the keyboard asks SwiftUI to update again), so do it afterwards.
            DispatchQueue.main.async { [weak view] in
                let editable = coordinator.parent.isEditable
                guard let view, view.isEditable != editable else { return }
                view.isEditable = editable
                view.isSelectable = editable
                if editable { view.becomeFirstResponder() } else { view.resignFirstResponder() }
            }
        }
        // Replace the text only when it changed from outside (a discard or a
        // sync), never while echoing the person's own typing back.
        if !view.attributedText.isEqual(to: JournalRichText.styled(text)), !coordinator.isTyping {
            view.attributedText = JournalRichText.styled(text)
        }
        if coordinator.inkHex != inkHex {
            coordinator.inkHex = inkHex
            coordinator.applyInk(inkHex, to: view)
        }
        coordinator.updatePlaceholder(in: view)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: JournalTextView
        var inkHex: String = ""
        var isTyping = false
        private let placeholderLabel = UILabel()

        init(_ parent: JournalTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ view: UITextView) {
            isTyping = true
            parent.text = view.attributedText
            isTyping = false
            updatePlaceholder(in: view)
        }

        /// Moving the cursor makes UIKit take the typing color from the text
        /// before it. The pen picked in the strip should win.
        func textViewDidChangeSelection(_ view: UITextView) {
            guard parent.isEditable, view.selectedRange.length == 0 else { return }
            view.typingAttributes = JournalRichText.attributes(inkHex: parent.inkHex)
        }

        /// Colors the selection, if any, and sets the ink for new typing.
        func applyInk(_ hex: String, to view: UITextView) {
            let range = view.selectedRange
            if range.length > 0 {
                let updated = NSMutableAttributedString(attributedString: view.attributedText)
                updated.addAttribute(.foregroundColor, value: UIColor(hex: hex), range: range)
                view.attributedText = updated
                view.selectedRange = range
                isTyping = true
                parent.text = updated
                isTyping = false
            }
            view.typingAttributes = JournalRichText.attributes(inkHex: hex)
        }

        func updatePlaceholder(in view: UITextView) {
            if placeholderLabel.superview == nil {
                placeholderLabel.font = JournalRichText.font
                placeholderLabel.adjustsFontForContentSizeCategory = true
                placeholderLabel.textColor = UIColor(DayliColor.mutedInk)
                placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
                placeholderLabel.isAccessibilityElement = false
                view.addSubview(placeholderLabel)
                NSLayoutConstraint.activate([
                    placeholderLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                    placeholderLabel.topAnchor.constraint(equalTo: view.topAnchor),
                ])
            }
            placeholderLabel.text = parent.placeholder
            placeholderLabel.isHidden = !(parent.isEditable && view.attributedText.length == 0)
        }
    }
}

/// Converts journal text to and from the RTF stored on `JournalEntry`.
enum JournalRichText {
    /// Caveat Medium at 24pt (a little under the design's 25), scaled with Dynamic Type.
    static var font: UIFont {
        let base = UIFont(name: "Caveat-Medium", size: 24) ?? .systemFont(ofSize: 24)
        return UIFontMetrics(forTextStyle: .body).scaledFont(for: base)
    }

    static func attributes(inkHex: String) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.paragraphSpacing = 4
        return [
            .font: font,
            .foregroundColor: UIColor(hex: inkHex),
            .paragraphStyle: paragraph,
        ]
    }

    /// Keeps each run's color and sets the brand font and spacing on all of it.
    static func styled(_ text: NSAttributedString) -> NSAttributedString {
        let styled = NSMutableAttributedString(attributedString: text)
        let whole = NSRange(location: 0, length: styled.length)
        let base = attributes(inkHex: DayliColor.inks[0].hex)
        styled.addAttribute(.font, value: base[.font]!, range: whole)
        styled.addAttribute(.paragraphStyle, value: base[.paragraphStyle]!, range: whole)
        // Text with no color of its own (pasted, or plain) gets ink.
        styled.enumerateAttribute(.foregroundColor, in: whole) { value, range, _ in
            if value == nil { styled.addAttribute(.foregroundColor, value: base[.foregroundColor]!, range: range) }
        }
        return styled
    }

    static func decode(_ data: Data?, fallback: String) -> NSAttributedString {
        if let data, let text = try? NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        ) {
            return text
        }
        return NSAttributedString(string: fallback)
    }

    static func encode(_ text: NSAttributedString) throws -> Data {
        try text.data(
            from: NSRange(location: 0, length: text.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
    }
}

private extension UIColor {
    convenience init(hex: String) {
        self.init(Color(hex: hex))
    }
}
