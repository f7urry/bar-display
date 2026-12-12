import Foundation

/// Keeps the Mac awake with the lid closed, even on battery, via `pmset disablesleep`.
/// Changing the setting needs admin rights, so macOS asks for the password each time.
final class Clamshell: ObservableObject {
    @Published private(set) var isEnabled = Clamshell.readState()
    @Published var lastError: String?

    func refresh() { isEnabled = Self.readState() }

    func setEnabled(_ enabled: Bool) {
        let cmd = "/usr/bin/pmset -a disablesleep \(enabled ? 1 : 0)"
        let source = "do shell script \"\(cmd)\" with administrator privileges"
        var err: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&err)
        if let err, (err[NSAppleScript.errorNumber] as? Int) != -128 { // -128: user cancelled
            lastError = "Clamshell: \(err[NSAppleScript.errorMessage] ?? "failed")"
        } else {
            lastError = nil
        }
        refresh()
    }

    /// `pmset -g` prints a "SleepDisabled 1" line while sleep is disabled.
    private static func readState() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        p.arguments = ["-g"]
        let pipe = Pipe()
        p.standardOutput = pipe
        guard (try? p.run()) != nil else { return false }
        let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        return out.split(separator: "\n").contains {
            let parts = $0.split(separator: " ", omittingEmptySubsequences: true)
            return parts.first == "SleepDisabled" && parts.last == "1"
        }
    }
}
