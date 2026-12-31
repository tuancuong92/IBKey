// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import Carbon.HIToolbox

/// Shows VI or EN in the menu bar while IBKey is the selected input source.
/// A click switches the mode, a right click opens the settings. So does a click
/// in an excluded application, where the mode can't be switched.
final class StatusItem: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: 30)
    private let settings = Settings.shared

    override init() {
        super.init()
        item.autosaveName = "IBKeyMode"
        item.button?.target = self
        item.button?.action = #selector(click)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        settings.modeDidChange = { [weak self] in self?.updateMode() }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appActivated),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(updateVisibility),
            name: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, suspensionBehavior: .deliverImmediately)
        updateMode()
        updateVisibility()
    }

    /// Covers applications without a focused text field, which don't tell the
    /// input controller.
    @objc private func appActivated(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
        settings.activate(app: (app as? NSRunningApplication)?.bundleIdentifier)
    }

    private func updateMode() {
        let on = settings.vietnamese
        item.button?.attributedTitle = NSAttributedString(
            string: on ? "VI" : "EN",
            attributes: [.font: NSFont.systemFont(ofSize: 13, weight: on ? .bold : .regular)])
        var description = on ? "IBKey: đang gõ tiếng Việt" : "IBKey: đang tắt gõ tiếng Việt"
        if let app = settings.currentApp, settings.currentAppExcluded {
            description = "IBKey: luôn tắt tiếng Việt trong \(AppList.name(of: app))"
        }
        item.button?.toolTip = description
        item.button?.setAccessibilityLabel(description)
    }

    @objc private func updateVisibility() {
        let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        guard let value = TISGetInputSourceProperty(source, kTISPropertyBundleID) else {
            item.isVisible = false
            return
        }
        let bundle = Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String
        item.isVisible = bundle == Bundle.main.bundleIdentifier
    }

    @objc private func click() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
            || settings.currentAppExcluded
        {
            // Attached only while open, otherwise it would take left clicks too.
            item.menu = settingsMenu(target: self)
            item.button?.performClick(nil)
            item.menu = nil
        } else {
            settings.vietnamese.toggle()
        }
    }
}

extension StatusItem: SettingsActions {
    func toggleVietnamese(_ sender: Any?) { settings.vietnamese.toggle() }
    func toggleRememberPerApp(_ sender: Any?) { settings.rememberPerApp.toggle() }
    func useTelex(_ sender: Any?) { settings.simpleTelex = false }
    func useSimpleTelex(_ sender: Any?) { settings.simpleTelex = true }
    func toggleExcluded(_ sender: Any?) { settings.toggleCurrentAppExcluded() }
    func toggleModernStyle(_ sender: Any?) { settings.modernStyle.toggle() }
    func toggleCheckSyllable(_ sender: Any?) { settings.checkSyllable.toggle() }
    func openSettings(_ sender: Any?) { SettingsWindow.shared.show() }
}
