// SPDX-License-Identifier: GPL-2.0-or-later

import InputMethodKit

if CommandLine.arguments.contains("--register") {
    let result = Diagnostics.register()
    print(result.message)
    exit(result.status)
}
if CommandLine.arguments.contains("--check") {
    let facts = Diagnostics.collect()
    print(Diagnostics.report(facts))
    exit(Diagnostics.evaluate(facts).contains { $0.severity == .error } ? 1 : 0)
}

guard let name = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String,
    let server = IMKServer(name: name, bundleIdentifier: Bundle.main.bundleIdentifier)
else {
    fatalError("Cannot start the input method server")
}
/// Opens the settings when the user opens IBKey, and on a first run.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // macOS launches input methods by itself, which must show nothing.
        if !Diagnostics.isEnabled { SettingsWindow.shared.show(tab: .diagnostics) }
    }

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        SettingsWindow.shared.show(tab: Diagnostics.isEnabled ? nil : .diagnostics)
        return false
    }
}

let application = NSApplication.shared
// The application only keeps a weak reference.
let delegate = AppDelegate()
application.delegate = delegate
let statusItem = StatusItem()
withExtendedLifetime((server, statusItem)) { application.run() }
