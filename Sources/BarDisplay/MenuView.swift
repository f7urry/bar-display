import SwiftUI

private let purple = Color(red: 0.55, green: 0.36, blue: 0.96)
private let orange = Color(red: 0.96, green: 0.62, blue: 0.11)

struct MenuView: View {
    @ObservedObject var manager: DisplayManager
    @StateObject private var clamshell = Clamshell()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(manager.displays) { display in
                DisplayRow(display: display, manager: manager)
            }
            if let error = manager.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            Divider().opacity(0.6)

            HStack(spacing: 12) {
                Image(systemName: "laptopcomputer.and.arrow.down")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Clamshell on battery").font(.system(size: 14, weight: .medium))
                    Text("Keep active when lid is closed")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle("", isOn: Binding(get: { clamshell.isEnabled },
                                         set: { clamshell.setEnabled($0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(orange)
                    .focusable(false)
            }
            .help("Stay awake with the lid closed, even without a charger (pmset disablesleep). Asks for your admin password.")
            .onAppear { clamshell.refresh() }
            if let error = clamshell.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            Divider().opacity(0.6)

            HStack {
                IconButton(systemName: "arrow.clockwise") { manager.refresh() }
                    .help("Refresh displays")
                Spacer()
                Menu {
                    Toggle("Launch at login", isOn: Binding(
                        get: { manager.launchAtLogin },
                        set: { manager.setLaunchAtLogin($0) }))
                    Divider()
                    Button("Quit") { NSApplication.shared.terminate(nil) }
                } label: {
                    IconLabel(systemName: "gearshape")
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .focusable(false)
            }
        }
        .padding(16)
        .frame(width: 330)
        .fixedSize(horizontal: true, vertical: true)
    }
}

private struct IconLabel: View {
    let systemName: String
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.primary.opacity(0.75))
            .frame(width: 38, height: 32)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.background.opacity(0.7)))
            .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
    }
}

private struct IconButton: View {
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { IconLabel(systemName: systemName) }
            .buttonStyle(.plain)
            .focusable(false)
    }
}

private struct DisplayRow: View {
    let display: Display
    @ObservedObject var manager: DisplayManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: display.isBuiltin ? "laptopcomputer" : "display")
                    .font(.system(size: 20))
                    .foregroundStyle(Color(nsColor: .systemBlue))
                    .frame(width: 30)
                Text(display.name)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if display.isMain {
                    Text("MAIN")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(nsColor: .systemBlue)))
                }
                Spacer(minLength: 4)
                Toggle("", isOn: Binding(get: { display.isEnabled },
                                         set: { manager.setEnabled($0, for: display) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(orange)
                    .focusable(false)
                    .disabled(!SkyLight.isAvailable)
            }

            if display.isEnabled, !display.modes.isEmpty {
                let current = display.modes.first { $0.id == display.currentModeID }
                let currentKey = current.map(Self.key) ?? ""
                Menu {
                    ForEach(options, id: \.self) { key in
                        Button {
                            if let mode = bestMode(for: key, refresh: current?.refreshRate) {
                                manager.setMode(mode, for: display.id)
                            }
                        } label: {
                            if key == currentKey {
                                Label(Self.title(key) + (key.hasSuffix("@2x") ? "  HiDPI" : ""), systemImage: "checkmark")
                            } else {
                                Text(Self.title(key) + (key.hasSuffix("@2x") ? "  HiDPI" : ""))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                            .frame(width: 26)
                        Text(currentKey.isEmpty ? "Resolution" : Self.title(currentKey))
                            .font(.system(size: 15))
                        if currentKey.hasSuffix("@2x") {
                            Text("HiDPI")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(purple)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(purple.opacity(0.15)))
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(LinearGradient(colors: [purple, Color(red: 0.43, green: 0.27, blue: 0.9)],
                                                     startPoint: .top, endPoint: .bottom)))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.background.opacity(0.7)))
                    .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
                    .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .focusable(false)
            }
        }
    }

    private static func title(_ key: String) -> String {
        key.replacingOccurrences(of: "@2x", with: "").replacingOccurrences(of: "x", with: " × ")
    }

    /// One entry per point size and density, e.g. "1440x810" and "1440x810@2x".
    private static func key(_ mode: DisplayMode) -> String {
        "\(mode.width)x\(mode.height)\(mode.isHiDPI ? "@2x" : "")"
    }

    /// Unique resolutions, largest first, with the HiDPI version of a size listed before the normal one.
    private var options: [String] {
        var seen = Set<String>()
        return display.modes.map(Self.key).filter { seen.insert($0).inserted }
    }

    /// Prefers the current refresh rate, falling back to the highest one for that resolution.
    private func bestMode(for key: String, refresh: Double?) -> DisplayMode? {
        let candidates = display.modes.filter { Self.key($0) == key }
        return candidates.first { $0.refreshRate == refresh } ?? candidates.first
    }
}
