// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import Carbon.HIToolbox

/// The text field, as far as the composer needs it.
protocol TextTarget {
    /// Inserts text for good, replacing the marked text.
    func insert(_ text: String)
    /// Shows the unfinished word.
    func mark(_ text: String)
}

/// How the unfinished word is underlined.
enum Underline {
    /// As the input method style says.
    case shown
    /// Without the attributes, for clients that then draw no underline.
    case omitted
    /// One too transparent to see, for Chromium.
    case faint
}

/// The unfinished word as the client gets it.
func markedText(
    _ text: String, style: [NSAttributedString.Key: Any]?, underline: Underline
) -> NSAttributedString {
    var attributes = style ?? [:]
    switch underline {
    case .shown: break
    case .omitted:
        attributes[.underlineStyle] = nil
        attributes[.underlineColor] = nil
    case .faint:
        // Chromium adds its own underline if there is none, or if the colour is fully
        // transparent. WebKit would draw this one black, so it is for Chromium only.
        // The alpha is a bit over 1/255, to still be 1 in 8 bits.
        attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        attributes[.underlineColor] = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.005)
    }
    return NSAttributedString(string: text, attributes: attributes)
}

/// Turns the key events of one text field into edits.
final class Composer {
    private let session: OpaquePointer
    private let settings: Settings
    private var config: ibk_config
    private var preedit = ""
    /// Ctrl+Shift was pressed and nothing else since.
    private var toggleArmed = false

    init(settings: Settings = .shared) {
        self.settings = settings
        config = settings.config
        session = ibk_session_new(config)
    }

    deinit { ibk_session_free(session) }

    /// Returns whether the event was consumed.
    func keyDown(_ event: NSEvent, target: TextTarget) -> Bool {
        toggleArmed = false
        applySettings(target)
        guard settings.vietnamese else { return false }

        let shortcut: NSEvent.ModifierFlags = [.command, .control, .option]
        if !event.modifierFlags.isDisjoint(with: shortcut) {
            finish(target)
            return false
        }
        if Int(event.keyCode) == kVK_Delete {
            return apply(ibk_session_backspace(session), target)
        }
        guard let characters = event.characters?.unicodeScalars, characters.count == 1,
            let character = characters.first
        else {
            finish(target)
            return false
        }
        // Return, Tab, arrows and so on are not printable, which ends the word.
        let capsLock = event.modifierFlags.contains(.capsLock)
        return apply(ibk_session_key(session, character.value, capsLock), target)
    }

    /// Returns true if Ctrl+Shift was pressed and released on its own and is
    /// the chosen shortcut.
    func flagsChanged(_ flags: NSEvent.ModifierFlags) -> Bool {
        let pressed = flags.intersection([.command, .control, .option, .shift])
        if pressed == [.control, .shift] {
            toggleArmed = true
        } else if pressed.isEmpty {
            defer { toggleArmed = false }
            return toggleArmed && settings.toggleShortcut == .controlShift
        } else if !pressed.isSubset(of: [.control, .shift]) {
            toggleArmed = false
        }
        return false
    }

    /// Returns true if the key is Option+Z and that is the chosen shortcut.
    func isToggleKey(_ event: NSEvent) -> Bool {
        settings.toggleShortcut == .optionZ && Int(event.keyCode) == kVK_ANSI_Z
            && event.modifierFlags.intersection([.command, .control, .option, .shift]) == .option
    }

    /// Commits the unfinished word.
    func finish(_ target: TextTarget) {
        _ = apply(ibk_session_finish(session), target)
    }

    private func applySettings(_ target: TextTarget) {
        let new = settings.config
        if new.method != config.method || new.modern_style != config.modern_style
            || new.free_marking != config.free_marking
            || new.check_syllable != config.check_syllable
        {
            config = new
            _ = apply(ibk_session_set_config(session, new), target)
        }
        if !settings.vietnamese { finish(target) }
    }

    private func apply(_ response: ibk_response, _ target: TextTarget) -> Bool {
        let commit = String(response.commit)
        let marked = String(response.preedit)
        if !commit.isEmpty {
            target.insert(commit)
            preedit = ""
        }
        if marked != preedit {
            target.mark(marked)
            preedit = marked
        }
        return response.consumed
    }
}

extension String {
    fileprivate init(_ text: ibk_text) {
        self.init(
            decoding: UnsafeBufferPointer(start: text.data, count: text.len), as: UTF8.self)
    }
}
