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
let application = NSApplication.shared
let statusItem = StatusItem()
withExtendedLifetime((server, statusItem)) { application.run() }
