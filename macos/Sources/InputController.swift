// SPDX-License-Identifier: GPL-2.0-or-later

import Carbon.HIToolbox
import InputMethodKit

/// InputMethodKit creates one for each text input client.
@objc(IBKeyInputController)
final class InputController: IMKInputController {
    private let composer = Composer()
    /// The application of this controller's client, which never changes.
    private var app: String?
    /// Looked up on first use, which is only with the underline turned off.
    private lazy var chromiumClient: Bool = {
        guard let app else { return false }
        // The running copy, which may not be the one Launch Services knows.
        let url =
            NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.bundleURL
            ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: app)
        return url.map(isChromium) ?? false
    }()

    fileprivate var underline: Underline {
        if Settings.shared.underline { return .shown }
        return chromiumClient ? .faint : .omitted
    }

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask([.keyDown, .flagsChanged]).rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, let client = sender as? IMKTextInput else { return false }
        let target = ClientTarget(client: client, controller: self)
        // Not every application activates the controller before typing.
        useMode(of: client)
        switch event.type {
        case .keyDown:
            // Never show or keep a password.
            if IsSecureEventInputEnabled() {
                composer.finish(target)
                return false
            }
            // Before the composer, which ignores everything in EN mode.
            if composer.isToggleKey(event) {
                if !event.isARepeat { toggle(target) }
                return true
            }
            return composer.keyDown(event, target: target)
        case .flagsChanged:
            if composer.flagsChanged(event.modifierFlags) { toggle(target) }
            return false
        default:
            return false
        }
    }

    override func activateServer(_ sender: Any!) {
        if let client = sender as? IMKTextInput { useMode(of: client) }
        // Telex needs a Latin layout, whatever was used before.
        (sender as? IMKTextInput)?.overrideKeyboard(withKeyboardNamed: "com.apple.keylayout.ABC")
    }

    override func deactivateServer(_ sender: Any!) {
        commitComposition(sender)
    }

    override func commitComposition(_ sender: Any!) {
        guard let client = sender as? IMKTextInput ?? client() else { return }
        composer.finish(ClientTarget(client: client, controller: self))
    }

    private func useMode(of client: IMKTextInput) {
        app = app ?? client.bundleIdentifier()
        Settings.shared.activate(app: app)
    }

    private func toggle(_ target: ClientTarget) {
        composer.finish(target)
        Settings.shared.vietnamese.toggle()
        ModeIndicator.shared.show(
            vietnamese: Settings.shared.vietnamese, near: target.caretRect)
    }

    override func menu() -> NSMenu! { settingsMenu(target: self) }
}

extension InputController: SettingsActions {
    func toggleVietnamese(_ sender: Any?) { Settings.shared.vietnamese.toggle() }
    func toggleRememberPerApp(_ sender: Any?) { Settings.shared.rememberPerApp.toggle() }
    func useTelex(_ sender: Any?) { Settings.shared.simpleTelex = false }
    func useSimpleTelex(_ sender: Any?) { Settings.shared.simpleTelex = true }
    func toggleModernStyle(_ sender: Any?) { Settings.shared.modernStyle.toggle() }
    func toggleCheckSyllable(_ sender: Any?) { Settings.shared.checkSyllable.toggle() }
    func openSettings(_ sender: Any?) { SettingsWindow.shared.show() }
}

private struct ClientTarget: TextTarget {
    let client: IMKTextInput
    let controller: InputController

    private static let noReplacement = NSRange(location: NSNotFound, length: NSNotFound)

    func insert(_ text: String) {
        client.insertText(text, replacementRange: Self.noReplacement)
    }

    func mark(_ text: String) {
        // The thin underline of the system input methods.
        let style = controller.mark(
            forStyle: kTSMHiliteConvertedText, at: NSRange(location: NSNotFound, length: 0))
        let marked = markedText(
            text, style: style as? [NSAttributedString.Key: Any],
            underline: controller.underline)
        client.setMarkedText(
            marked, selectionRange: NSRange(location: marked.length, length: 0),
            replacementRange: Self.noReplacement)
    }

    var caretRect: NSRect {
        var rect = NSRect.zero
        client.attributes(forCharacterIndex: 0, lineHeightRectangle: &rect)
        return rect
    }
}
