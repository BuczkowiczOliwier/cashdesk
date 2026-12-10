import AppKit
import SwiftUI

/// Calls `handler` for key presses in the window that hosts this view (return `true` to consume).
///
/// Used for shortcuts that must not steal typing: ⌘V outside text fields in the main window and
/// the 1–4 / ⌘Z keys of the calling mode. A local event monitor sees the key before menus and
/// `keyboardShortcut`, so the handler can check the first responder and pass the key on.
/// The helper view has no size and draws nothing – it never takes part in layout.
struct KeyEventMonitor: ViewModifier {
    let handler: (NSEvent, NSWindow) -> Bool

    func body(content: Content) -> some View {
        content.background(MonitorView(handler: handler))
    }

    /// `true` while the user types in a text field or a text editor of `window`.
    static func isEditingText(in window: NSWindow) -> Bool {
        window.firstResponder is NSText
    }

    static func isPlainKey(_ event: NSEvent) -> Bool {
        event.modifierFlags.intersection([.command, .option, .control]).isEmpty
    }

    static func isCommand(_ event: NSEvent, _ character: String) -> Bool {
        event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .numericPad, .function]) == .command
            && event.charactersIgnoringModifiers?.lowercased() == character
    }
}

extension View {
    func onKeyEvent(_ handler: @escaping (NSEvent, NSWindow) -> Bool) -> some View {
        modifier(KeyEventMonitor(handler: handler))
    }
}

private struct MonitorView: NSViewRepresentable {
    let handler: (NSEvent, NSWindow) -> Bool

    func makeNSView(context: Context) -> MonitorNSView {
        let view = MonitorNSView()
        view.handler = handler
        return view
    }

    func updateNSView(_ view: MonitorNSView, context: Context) {
        view.handler = handler
    }
}

private final class MonitorNSView: NSView {
    var handler: ((NSEvent, NSWindow) -> Bool)?
    private var monitor: Any?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let window = self.window, event.window === window, window.isKeyWindow,
                  window.attachedSheet == nil, let handler = self.handler else { return event }
            return handler(event, window) ? nil : event
        }
    }
}
