#if DEBUG
import AppKit
import ScreenCaptureKit
import SwiftData
import SwiftUI

// Promo screenshot generator – Debug builds only, started with `-CashDeskPromoScreens`
// (see Scripts/make_promo_screens.sh). It runs the real windows on the in-memory demo data
// from `PromoDemoData`, captures them (ScreenCaptureKit, Retina) and composes 2880 × 1800 PNGs
// with SwiftUI + ImageRenderer. Output: ~/Library/Containers/pl.cashdesk.app/Data/Documents/CashDesk-Promo/

/// Shared state between the driver and the calling window scene.
@MainActor
enum PromoMode {
    static var callModel: CallModeModel?
}

/// Attached to the main window in Debug; does nothing unless the app runs in promo mode.
struct PromoDriverModifier: ViewModifier {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var windowBox = WindowBox()

    func body(content: Content) -> some View {
        if AppRuntime.isPromo {
            content
                .background(WindowReader(box: windowBox))
                .task { await run() }
        } else {
            content
        }
    }

    @MainActor
    private func run() async {
        NSApp.appearance = NSAppearance(named: .aqua)
        try? await Task.sleep(for: .seconds(1.5))
        guard let main = windowBox.window else { return }
        main.setFrame(NSRect(x: 80, y: 80, width: 1280, height: 800), display: true)
        main.center()
        let clients = context.fetchAll(Client.self)
        var shots: [PromoScreen: NSImage] = [:]

        // 1 + 2: the calling window at „3 / 12”, then with the „Oddzwonić” popover open.
        let model = PromoDemoData.callModel(for: clients)
        PromoMode.callModel = model
        openWindow(id: SceneID.calling)
        try? await Task.sleep(for: .seconds(2))
        if let calling = NSApp.windows.first(where: { $0.title == "Tryb dzwonienia" && $0.isVisible }) {
            calling.setFrame(NSRect(x: 0, y: 0, width: 1180, height: 820), display: true)
            calling.center()
            calling.makeKeyAndOrderFront(nil)
            try? await Task.sleep(for: .seconds(1.2))
            shots[.calling] = await WindowCapture.capture(calling)
            model.openPanel = .callBack
            try? await Task.sleep(for: .seconds(1.2))
            shots[.outcomes] = await WindowCapture.capture(calling)
            model.openPanel = nil
            try? await Task.sleep(for: .seconds(0.5))
        }
        dismissWindow(id: SceneID.calling)
        main.makeKeyAndOrderFront(nil)

        // 3: the Maps preview sheet over the client list.
        appState.select(.clients)
        try? await Task.sleep(for: .seconds(0.8))
        appState.mapsImportRequest = MapsImportRequest(card: MapsCardParser.parse(PromoDemoData.mapsCardText), looksUpOnline: false)
        try? await Task.sleep(for: .seconds(1.5))
        shots[.maps] = await WindowCapture.capture(main)
        appState.mapsImportRequest = nil
        try? await Task.sleep(for: .seconds(1))

        // 4: Realizacje (and an alternative with Opieka).
        appState.closeInspector()
        appState.select(.realization)
        try? await Task.sleep(for: .seconds(1.2))
        shots[.engagement] = await WindowCapture.capture(main)
        appState.select(.care)
        try? await Task.sleep(for: .seconds(1.2))
        shots[.care] = await WindowCapture.capture(main)

        let directory = PromoRenderer.outputDirectory
        var written: [URL] = []
        for screen in PromoScreen.allCases {
            guard let shot = shots[screen], let url = PromoRenderer.write(screen, screenshot: shot, to: directory) else { continue }
            written.append(url)
        }
        Log.app.info("Promo: wrote \(written.count) images to \(directory.path, privacy: .public)")
        NSWorkspace.shared.activateFileViewerSelecting(written.isEmpty ? [directory] : written)
    }
}

/// Holds the NSWindow without being SwiftUI state (writing it must never trigger a render).
final class WindowBox {
    weak var window: NSWindow?
}

private struct WindowReader: NSViewRepresentable {
    let box: WindowBox

    func makeNSView(context: Context) -> NSView {
        let view = ReaderView()
        view.box = box
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}

    private final class ReaderView: NSView {
        var box: WindowBox?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            box?.window = window
        }
    }
}

// MARK: - Capture

enum WindowCapture {
    /// The window with its sheets and popovers. ScreenCaptureKit (needs Screen Recording permission);
    /// falls back to AppKit drawing when the permission is missing.
    @MainActor
    static func capture(_ window: NSWindow) async -> NSImage? {
        let related = NSApp.windows.filter { other in
            other.isVisible && (other === window || other.sheetParent === window || isPopover(other)) && other.frame.intersects(window.frame.insetBy(dx: -400, dy: -400))
        }
        let frame = related.map(\.frame).reduce(window.frame) { $0.union($1) }
        if let image = await screenCapture(windows: related, frame: frame, screen: window.screen) {
            return image
        }
        return drawnCapture(windows: related, frame: frame)
    }

    private static func isPopover(_ window: NSWindow) -> Bool {
        String(describing: type(of: window)).contains("Popover")
    }

    @MainActor
    private static func screenCapture(windows: [NSWindow], frame: NSRect, screen: NSScreen?) async -> NSImage? {
        guard let screen,
              let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true),
              let display = content.displays.first(where: { $0.displayID == displayID }) else { return nil }
        let numbers = Set(windows.map { CGWindowID($0.windowNumber) })
        let included = content.windows.filter { numbers.contains($0.windowID) }
        guard !included.isEmpty else { return nil }

        let filter = SCContentFilter(display: display, including: included)
        let configuration = SCStreamConfiguration()
        let scale = screen.backingScaleFactor
        // Display coordinates start at the top left of that display.
        configuration.sourceRect = CGRect(
            x: frame.minX - screen.frame.minX,
            y: screen.frame.maxY - frame.maxY,
            width: frame.width,
            height: frame.height
        )
        configuration.width = Int(frame.width * scale)
        configuration.height = Int(frame.height * scale)
        configuration.showsCursor = false
        configuration.ignoreShadowsDisplay = true
        configuration.backgroundColor = CGColor(gray: 0, alpha: 0)
        guard let image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) else { return nil }
        return NSImage(cgImage: image, size: frame.size)
    }

    @MainActor
    private static func drawnCapture(windows: [NSWindow], frame: NSRect) -> NSImage? {
        // Back to front; every window drawn by AppKit into a bitmap first.
        let layers: [(NSBitmapImageRep, NSRect)] = windows
            .sorted { $0.orderedIndex > $1.orderedIndex }
            .compactMap { window in
                guard let view = window.contentView?.superview ?? window.contentView,
                      let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
                view.cacheDisplay(in: view.bounds, to: rep)
                let origin = NSPoint(x: window.frame.minX - frame.minX, y: window.frame.minY - frame.minY)
                return (rep, NSRect(origin: origin, size: window.frame.size))
            }
        guard !layers.isEmpty else { return nil }
        return NSImage(size: frame.size, flipped: false) { _ in
            for (rep, rect) in layers {
                NSColor.windowBackgroundColor.setFill()
                NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10).fill()
                rep.draw(in: rect)
            }
            return true
        }
    }
}

// MARK: - Posters

enum PromoScreen: String, CaseIterable {
    case calling, outcomes, maps, engagement, care

    var fileName: String {
        switch self {
        case .calling: "1-tryb-dzwonienia"
        case .outcomes: "2-wynik-rozmowy"
        case .maps: "3-klient-z-map"
        case .engagement: "4-realizacje-i-opieka"
        case .care: "4b-opieka-alternatywa"
        }
    }

    var headline: String {
        switch self {
        case .calling: "Dzwoń po kolei. Bez szukania."
        case .outcomes: "Jeden klik. Następna firma."
        case .maps: "Skopiuj z Map. Wklej ⌘V. Gotowe."
        case .engagement: "Od umowy do gotowej strony."
        case .care: "Abonamenty pod kontrolą."
        }
    }

    var subtitle: String {
        switch self {
        case .calling:
            "Tryb dzwonienia układa dzisiejszą kolejkę: oddzwonienia, zaległe kontakty i nowe firmy. Numer, notatki i argumenty masz na jednej karcie."
        case .outcomes:
            "Nie odebrał, Oddzwonić, Zainteresowany, Nie zainteresowany – albo klawisze 1–4. CashDesk zapisze historię, ustawi termin i od razu pokaże kolejną firmę."
        case .maps:
            "Skopiuj wizytówkę firmy w Mapach Google lub Apple i naciśnij ⌘V. Nazwa, adres, telefon i strona wypełnią się same."
        case .engagement:
            "Nowe zakładki Realizacje i Opieka. Każda strona ma etap prac, termin oddania, płatność i listę zadań."
        case .care:
            "Klienci w Opiece, łączny przychód miesięczny z abonamentów i przypomnienia o odnowieniu domeny i hostingu."
        }
    }

    /// Bubbles: text and the point they mark, as a fraction of the screenshot (0,0 = top left).
    /// Positions match the window sizes used by the driver; adjust here after layout changes.
    var callouts: [PromoCallout] {
        switch self {
        case .calling: [
            PromoCallout(text: "Duży numer – kliknij, żeby zadzwonić", target: CGPoint(x: 0.24, y: 0.30), side: .leading),
            PromoCallout(text: "Postęp dzisiejszej kolejki", target: CGPoint(x: 0.10, y: 0.06), side: .leading),
            PromoCallout(text: "Twoje argumenty sprzedażowe", target: CGPoint(x: 0.72, y: 0.52), side: .trailing)
        ]
        case .outcomes: [
            PromoCallout(text: "Wybierz godzinę – CashDesk przypomni", target: CGPoint(x: 0.42, y: 0.62), side: .trailing),
            PromoCallout(text: "Klawisze 1–4", target: CGPoint(x: 0.14, y: 0.93), side: .leading)
        ]
        case .maps: [
            PromoCallout(text: "Rozpoznane z wizytówki", target: CGPoint(x: 0.66, y: 0.38), side: .trailing),
            PromoCallout(text: "Brak strony? Świetny powód do telefonu", target: CGPoint(x: 0.42, y: 0.56), side: .leading)
        ]
        case .engagement: [
            PromoCallout(text: "Nowe zakładki z licznikami", target: CGPoint(x: 0.10, y: 0.52), side: .leading),
            PromoCallout(text: "Etap prac jednym kliknięciem", target: CGPoint(x: 0.55, y: 0.22), side: .trailing)
        ]
        case .care: [
            PromoCallout(text: "Łączny przychód z abonamentów", target: CGPoint(x: 0.52, y: 0.17), side: .trailing),
            PromoCallout(text: "Odnowienia domeny i hostingu", target: CGPoint(x: 0.86, y: 0.17), side: .trailing)
        ]
        }
    }
}

struct PromoCallout: Identifiable {
    enum Side { case leading, trailing }
    let text: String
    let target: CGPoint
    let side: Side
    var id: String { text }
}

@MainActor
enum PromoRenderer {
    static let canvas = CGSize(width: 1440, height: 900)   // × 2 = 2880 × 1800 px

    static var outputDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return documents.appendingPathComponent("CashDesk-Promo", isDirectory: true)
    }

    static func write(_ screen: PromoScreen, screenshot: NSImage, to directory: URL) -> URL? {
        let renderer = ImageRenderer(content: PromoPoster(screen: screen, screenshot: screenshot)
            .frame(width: canvas.width, height: canvas.height)
            .environment(\.colorScheme, .light))
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return nil }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(screen.fileName + ".png")
            try png.write(to: url, options: .atomic)
            return url
        } catch {
            Log.app.error("Promo: could not write \(screen.fileName, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}

/// One 1440 × 900 pt poster: gradient in the logo colours, headline, short text, the window.
private struct PromoPoster: View {
    let screen: PromoScreen
    let screenshot: NSImage

    private static let ink = Color(red: 15 / 255, green: 27 / 255, blue: 45 / 255)
    private static let inkLight = Color(red: 28 / 255, green: 52 / 255, blue: 78 / 255)
    private static let mint = Color(red: 46 / 255, green: 211 / 255, blue: 154 / 255)

    /// Room for the window below the text.
    private static let shotArea = CGRect(x: 120, y: 250, width: 1200, height: 620)

    var body: some View {
        let shot = shotRect
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Self.inkLight, Self.ink], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Self.mint.opacity(0.28), .clear], center: .init(x: 0.5, y: 0.78), startRadius: 10, endRadius: 760)

            VStack(spacing: 14) {
                Text("NOWOŚĆ W CASHDESK")
                    .font(.system(size: 15, weight: .bold))
                    .kerning(2.4)
                    .foregroundStyle(Self.mint)
                Text(screen.headline)
                    .font(.system(size: 58, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text(screen.subtitle)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(.white.opacity(0.78))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(width: 980)
            }
            .frame(width: PromoRenderer.canvas.width)
            .padding(.top, 52)

            Image(nsImage: screenshot)
                .resizable()
                .interpolation(.high)
                .frame(width: shot.width, height: shot.height)
                .clipShape(RoundedRectangle(cornerRadius: 11 * shot.width / screenshot.size.width, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11 * shot.width / screenshot.size.width, style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.45), radius: 40, y: 24)
                .offset(x: shot.minX, y: shot.minY)

            ForEach(screen.callouts) { callout in
                CalloutView(callout: callout, shot: shot)
            }
        }
        .frame(width: PromoRenderer.canvas.width, height: PromoRenderer.canvas.height)
        .clipped()
    }

    /// The screenshot fitted into `shotArea`, centred horizontally, top aligned.
    private var shotRect: CGRect {
        let area = Self.shotArea
        let size = screenshot.size
        guard size.width > 0, size.height > 0 else { return area }
        let scale = min(area.width / size.width, area.height / size.height)
        let width = size.width * scale, height = size.height * scale
        return CGRect(x: area.midX - width / 2, y: area.minY, width: width, height: height)
    }
}

private struct CalloutView: View {
    let callout: PromoCallout
    let shot: CGRect

    private static let mint = Color(red: 46 / 255, green: 211 / 255, blue: 154 / 255)
    private static let ink = Color(red: 15 / 255, green: 27 / 255, blue: 45 / 255)

    var body: some View {
        let canvas = PromoRenderer.canvas
        let target = CGPoint(x: shot.minX + callout.target.x * shot.width, y: shot.minY + callout.target.y * shot.height)
        // Estimated bubble width (19 pt semibold ≈ 10.5 pt per character) – keeps it on the canvas.
        let width = CGFloat(callout.text.count) * 10.5 + 34
        let margin: CGFloat = 24
        let rawX = callout.side == .leading ? target.x - 110 - width / 2 : target.x + 110 + width / 2
        let centerX = min(max(rawX, width / 2 + margin), canvas.width - width / 2 - margin)
        let centerY = min(max(target.y - 56, 230), canvas.height - 40)
        let anchor = CGPoint(x: callout.side == .leading ? centerX + width / 2 - 14 : centerX - width / 2 + 14, y: centerY)

        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: anchor)
                path.addLine(to: target)
            }
            .stroke(Color.white.opacity(0.95), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            .shadow(color: .black.opacity(0.35), radius: 3)

            Circle()
                .fill(Self.mint)
                .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                .frame(width: 18, height: 18)
                .shadow(color: .black.opacity(0.3), radius: 4)
                .position(target)

            Text(callout.text)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Self.ink)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.white, in: Capsule())
                .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
                .position(x: centerX, y: centerY)
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
    }
}
#endif
