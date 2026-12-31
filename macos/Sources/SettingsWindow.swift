// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import Combine
import SwiftUI

/// The one settings window. Closing it leaves the input method running.
final class SettingsWindow {
    static let shared = SettingsWindow()

    let navigation = SettingsNavigation()
    private let settings: Settings
    private let diagnostics: DiagnosticsModel
    private let locate: ((String) -> URL?)?
    private var titleObserver: AnyCancellable?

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
        let sidebar = NSSplitViewItem(
            sidebarWithViewController: host(SettingsSidebar(navigation: navigation)))
        sidebar.minimumThickness = 190
        sidebar.maximumThickness = 190
        sidebar.canCollapse = false
        let content = NSSplitViewItem(
            viewController: host(
                SettingsView(
                    settings: settings, navigation: navigation, apps: apps,
                    diagnostics: diagnostics)))
        let split = NSSplitViewController()
        split.addSplitViewItem(sidebar)
        split.addSplitViewItem(content)
        let window = Window(contentViewController: split)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        // Gives the title bar the height and material which go with a sidebar.
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.setContentSize(NSSize(width: 720, height: 540))
        titleObserver = navigation.$tab.sink { [weak window] in window?.title = $0.title }
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()
        return window
    }()

    /// The content must scroll in the window rather than resize it.
    private func host(_ view: some View) -> NSViewController {
        let controller = NSHostingController(rootView: view)
        controller.sizingOptions = []
        return controller
    }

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
