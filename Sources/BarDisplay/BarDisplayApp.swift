import SwiftUI
import Combine

@main
enum BarDisplayApp {
    static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let manager = DisplayManager()
    private var statusItem: NSStatusItem!
    private var panel: MenuPanel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = Self.menuBarImage
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
        panel = MenuPanel(root: MenuView(manager: manager))
    }

    @objc private func toggle() {
        if panel.isVisible { panel.dismiss() } else if let button = statusItem.button { panel.show(below: button) }
    }

    private static let menuBarImage: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18))
        for name in ["MenuBarIcon", "MenuBarIcon@2x"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "png"),
               let data = try? Data(contentsOf: url),
               let rep = NSBitmapImageRep(data: data) {
                rep.size = NSSize(width: 18, height: 18)
                image.addRepresentation(rep)
            }
        }
        if image.representations.isEmpty {
            return NSImage(systemSymbolName: "display.2", accessibilityDescription: "BarDisplay") ?? image
        }
        image.isTemplate = true
        return image
    }()
}

/// Our own borderless panel instead of MenuBarExtra's window: MenuBarExtra keeps a stale frame,
/// corner mask and backdrop when displays are added or removed. Here the SwiftUI content draws its
/// own rounded background, so the panel can be resized freely without glitches.
final class MenuPanel: NSPanel {
    private let hosting: NSHostingView<AnyView>
    private weak var anchor: NSStatusBarButton?
    private var clickMonitor: Any?
    private var observers: [NSObjectProtocol] = []

    init<V: View>(root: V) {
        hosting = NSHostingView(rootView: AnyView(root.background(PanelBackground())))
        hosting.sizingOptions = [.intrinsicContentSize]   // report size only; letting SwiftUI resize the window too re-enters layout and aborts
        super.init(contentRect: NSRect(x: 0, y: 0, width: 330, height: 300), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        contentView = hosting

        hosting.postsFrameChangedNotifications = true
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSView.frameDidChangeNotification, object: hosting, queue: .main) { [weak self] _ in
            self?.scheduleFit()
        })
        observers.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            for delay in [0.1, 0.5, 1.2] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { self?.reposition() }
            }
        })
    }

    override var canBecomeKey: Bool { true }

    func show(below button: NSStatusBarButton) {
        anchor = button
        button.highlight(true)
        reposition()
        makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dismiss()
        }
    }

    func dismiss() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        anchor?.highlight(false)
        orderOut(nil)
    }

    private var fitScheduled = false

    /// Never resize from inside SwiftUI's layout pass (that aborts); do it on the next runloop turn.
    private func scheduleFit() {
        guard !fitScheduled else { return }
        fitScheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.fitScheduled = false
            self?.fit()
        }
    }

    /// Size the panel to its SwiftUI content.
    private func fit() {
        guard isVisible else { return }
        let size = hosting.fittingSize
        guard size.width > 0, size.height > 0, size != frame.size else { return }
        var f = frame
        f.origin.y += f.height - size.height   // keep the top edge pinned under the menu bar
        f.size = size
        setFrame(f, display: true)
        invalidateShadow()
    }

    /// Place the panel under the status item, clamped to that item's screen.
    private func reposition() {
        guard let button = anchor, let buttonWindow = button.window else { return }
        let size = hosting.fittingSize
        let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let visible = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame ?? .zero
        var x = buttonRect.midX - size.width / 2
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        let y = buttonRect.minY - 6 - size.height
        setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        invalidateShadow()
    }
}

private struct PanelBackground: View {
    var body: some View {
        VisualEffect()
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
    }
}

private struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
