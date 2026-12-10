import AppKit
import SwiftUI

/// Rich text (formatting, links, pictures) shown on white "paper", like an e-mail.
/// Editable for the signature editor, read-only for message previews.
struct RichTextView: NSViewRepresentable {
    var text: NSAttributedString
    var isEditable = false
    var onChange: ((NSAttributedString) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.isRichText = true
        textView.importsGraphics = true
        textView.allowsImageEditing = isEditable
        textView.isEditable = isEditable
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.drawsBackground = true
        textView.backgroundColor = .white
        textView.insertionPointColor = .black
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.typingAttributes = [.font: MailComposer.bodyFont, .foregroundColor: NSColor.black]
        textView.textStorage?.setAttributedString(text)
        textView.delegate = context.coordinator
        context.coordinator.lastText = text
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? NSTextView else { return }
        textView.isEditable = isEditable
        // Only push text that changed outside the view (typing is already in the text view).
        if !text.isEqual(to: context.coordinator.lastText) {
            textView.textStorage?.setAttributedString(text)
            context.coordinator.lastText = text
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: RichTextView
        var lastText = NSAttributedString()

        init(parent: RichTextView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            let value = NSAttributedString(attributedString: textView.attributedString())
            lastText = value
            parent.onChange?(value)
        }
    }
}
