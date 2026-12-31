// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation

/// Whether the application bundle at `app` draws its text with Chromium.
func isChromium(_ app: URL) -> Bool {
    let contents = app.appendingPathComponent("Contents")
    // A web app installed from a Chromium browser, which has no framework of its own.
    let info = NSDictionary(contentsOf: contents.appendingPathComponent("Info.plist"))
    if info?["CrAppModeShortcutID"] != nil { return true }

    let files = FileManager.default
    let frameworks = contents.appendingPathComponent("Frameworks")
    let names = (try? files.contentsOfDirectory(atPath: frameworks.path)) ?? []
    return names.contains { name in
        if name == "Electron Framework.framework"
            || name == "Chromium Embedded Framework.framework"
        {
            return true
        }
        // Browsers name the framework after themselves, but keep Chromium's data files.
        let resources = frameworks.appendingPathComponent(name)
            .appendingPathComponent("Resources")
        return name.hasSuffix(" Framework.framework")
            && ["resources.pak", "icudtl.dat"].allSatisfy {
                files.fileExists(atPath: resources.appendingPathComponent($0).path)
            }
    }
}
