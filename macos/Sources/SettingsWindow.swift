// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import SwiftUI

/// The one settings window. Closing it leaves the input method running.
final class SettingsWindow {
    static let shared = SettingsWindow()

    let navigation = SettingsNavigation()
    private let settings: Settings
    private let diagnostics: DiagnosticsModel
    private let locate: ((String) -> URL?)?

    init(
        settings: Settings = .shared, diagnostics: DiagnosticsModel = DiagnosticsModel(),
        locate: ((String) -> URL?)? = nil
    ) {
        self.settings = settings
        self.diagnostics = diagnostics
        self.locate = locate
    }

    private(set) lazy var window: NSWindow = {
        let apps =
            locate.map { AppList(settings: settings, locate: $0) } ?? AppList(settings: settings)
        let view = SettingsView(
            settings: settings, navigation: navigation, apps: apps, diagnostics: diagnostics)
        let window = Window(contentViewController: NSHostingController(rootView: view))
        window.styleMask = [.titled, .closable]
        window.title = "Cài đặt IBKey"
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()
        return window
    }()

    /// Brings the window to the front, on `tab` if given.
    func show(tab: SettingsTab? = nil) {
        if let tab { navigation.tab = tab }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // An input method is not always allowed to activate itself.
        window.orderFrontRegardless()
    }

    /// There is no main menu to provide the usual shortcuts.
    private final class Window: NSWindow {
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
            if modifiers == .command {
                switch event.charactersIgnoringModifiers?.lowercased() {
                // Quit too only closes: the input method must keep running.
                case "w", "q":
                    close()
                    return true
                case "c":
                    if NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self) {
                        return true
                    }
                case "a":
                    if NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self) {
                        return true
                    }
                default: break
                }
            }
            return super.performKeyEquivalent(with: event)
        }
    }
}
