// Drives the composer with key events and a fake text field, see test.sh.

import AppKit
import Carbon.HIToolbox

final class Field: TextTarget {
    var text = ""
    var marked = ""
    var log: [String] = []
    func insert(_ s: String) { text += s; marked = ""; log.append("insert \(s)") }
    func mark(_ s: String) { marked = s; log.append("mark \(s)") }
}

final class Keyboard {
    let field = Field()
    let settings: Settings
    let composer: Composer

    init() {
        let suite = "org.ibkey.tests"
        UserDefaults().removePersistentDomain(forName: suite)
        settings = Settings(defaults: UserDefaults(suiteName: suite)!)
        composer = Composer(settings: settings)
    }

    @discardableResult
    func press(_ characters: String, code: Int = 0, _ flags: NSEvent.ModifierFlags = []) -> Bool {
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: UInt16(code))!
        return composer.keyDown(event, target: field)
    }

    /// `<` is Backspace. Unconsumed keys act on the field.
    func type(_ keys: String) {
        for c in keys {
            if c == "<" {
                if !press("\u{7f}", code: kVK_Delete) { field.text.removeLast() }
            } else if !press(String(c)) {
                field.text.append(c)
            }
        }
    }
}

var failures = 0
func check<T: Equatable>(_ actual: T, _ expected: T, line: Int = #line) {
    if actual != expected {
        failures += 1
        print("Tests/main.swift:\(line): got \(actual), expected \(expected)")
    }
}

do {  // Typing
    let k = Keyboard()
    k.type("Tieengs Vieetj, 12 dduwowngf")
    check(k.field.text, "Tiếng Việt, 12 ")
    check(k.field.marked, "đường")
    k.type("<<")
    check(k.field.marked, "đườ")
    k.type("<<<")
    check(k.field.marked, "")
    check(k.field.text, "Tiếng Việt, 12 ")
}
do {  // Return ends the word first and then reaches the application
    let k = Keyboard()
    k.type("as")
    check(k.press("\r", code: kVK_Return), false)
    check(k.field.log, ["mark a", "mark á", "insert á"])
    check(k.press("\u{F702}", code: kVK_LeftArrow, [.function, .numericPad]), false)
    check(k.field.log.count, 3)
}
do {  // Shortcuts and Option characters
    let k = Keyboard()
    k.type("as")
    check(k.press("s", .command), false)
    check(k.field.text, "á")
    check(k.press("å", .option), false)
    check(k.press("\u{7f}", code: kVK_Delete, .command), false)
}
do {  // Settings apply to existing fields
    let k = Keyboard()
    k.type("w ")
    k.type("hoaf")
    k.settings.simpleTelex = true
    k.settings.modernStyle = true
    k.type(" w hoaf ")
    check(k.field.text, "ư hòa w hoà ")
    k.type("as")
    k.settings.vietnamese = false
    k.type("s aa")
    check(k.field.text, "ư hòa w hoà ás aa")
    check(k.field.marked, "")
}
do {  // Ctrl+Shift alone switches, as part of a shortcut it doesn't
    let k = Keyboard()
    check(k.composer.flagsChanged(.control), false)
    check(k.composer.flagsChanged([.control, .shift]), false)
    check(k.composer.flagsChanged(.shift), false)
    check(k.composer.flagsChanged([]), true)
    check(k.composer.flagsChanged([]), false)
    _ = k.composer.flagsChanged([.control, .shift])
    k.press("a", [.control, .shift])
    check(k.composer.flagsChanged([]), false)
    _ = k.composer.flagsChanged([.control, .shift])
    _ = k.composer.flagsChanged([.control, .shift, .command])
    check(k.composer.flagsChanged([]), false)
    _ = k.composer.flagsChanged(.shift)
    check(k.composer.flagsChanged([]), false)
}

do {  // Each application remembers its mode
    let k = Keyboard()
    k.settings.currentApp = "terminal"
    k.settings.vietnamese = false
    k.type("as ")
    k.settings.currentApp = "chat"
    k.type("as ")
    k.settings.currentApp = "terminal"
    k.type("as ")
    check(k.field.text, "as á as ")
    // One mode for all, and back
    k.settings.rememberPerApp = false
    check(k.settings.vietnamese, true)
    k.settings.vietnamese = false
    k.settings.currentApp = "chat"
    check(k.settings.vietnamese, false)
    k.settings.rememberPerApp = true
    check(k.settings.vietnamese, true)
    k.settings.currentApp = "terminal"
    check(k.settings.vietnamese, false)
}
do {  // The status item follows every change of the mode
    let k = Keyboard()
    var modes: [Bool] = []
    k.settings.modeDidChange = { modes.append(k.settings.vietnamese) }
    func wait() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1)) }
    k.settings.currentApp = "a"
    k.settings.vietnamese = false
    wait()
    check(modes.last, false)
    k.settings.currentApp = "b"
    check(modes.last, true)
    k.settings.currentApp = "a"
    check(modes.last, false)
    k.settings.rememberPerApp = false
    wait()
    check(modes.last, true)
}

print(failures == 0 ? "ok" : "\(failures) failures")
exit(failures == 0 ? 0 : 1)
