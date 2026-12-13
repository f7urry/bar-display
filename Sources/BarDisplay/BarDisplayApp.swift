import SwiftUI

@main
struct BarDisplayApp: App {
    @StateObject private var manager = DisplayManager()

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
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

    var body: some Scene {
        MenuBarExtra {
            MenuView(manager: manager)
        } label: {
            Image(nsImage: Self.menuBarImage)
        }
        .menuBarExtraStyle(.window)
    }
}
