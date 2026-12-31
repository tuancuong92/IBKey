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
    let defaults: UserDefaults
    let settings: Settings
    let composer: Composer

    init() {
        let suite = "org.ibkey.tests"
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)!
        settings = Settings(defaults: defaults)
        composer = Composer(settings: settings)
    }

    @discardableResult
    func press(_ characters: String, code: Int = 0, _ flags: NSEvent.ModifierFlags = []) -> Bool {
        composer.keyDown(event(characters, code: code, flags), target: field)
    }

    func event(_ characters: String, code: Int, _ flags: NSEvent.ModifierFlags) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: UInt16(code))!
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

do {  // Free marking applies to existing fields
    let k = Keyboard()
    check(k.settings.freeMarking, true)
    k.type("dungd ")
    k.settings.freeMarking = false
    k.type("dungd ")
    k.settings.freeMarking = true
    k.type("dungd ")
    check(k.field.text, "đung dungd đung ")
}
do {  // Each choice of shortcut
    let k = Keyboard()
    func ctrlShift() -> Bool {
        _ = k.composer.flagsChanged([.control, .shift])
        return k.composer.flagsChanged([])
    }
    func isToggle(_ flags: NSEvent.ModifierFlags, code: Int = kVK_ANSI_Z) -> Bool {
        k.composer.isToggleKey(k.event("Ω", code: code, flags))
    }
    check(k.settings.toggleShortcut, .controlShift)
    check(ctrlShift(), true)
    check(isToggle(.option), false)

    k.settings.toggleShortcut = .optionZ
    check(ctrlShift(), false)
    check(isToggle(.option), true)
    check(isToggle([.option, .capsLock]), true)
    check(isToggle([.option, .shift]), false)
    check(isToggle([.option, .command]), false)
    check(isToggle([.option, .control]), false)
    check(isToggle([]), false)
    check(isToggle(.option, code: kVK_ANSI_X), false)
    k.settings.vietnamese = false
    check(isToggle(.option), true)

    k.settings.toggleShortcut = ToggleShortcut.none
    check(ctrlShift(), false)
    check(isToggle(.option), false)

    k.defaults.set("bogus", forKey: Settings.Key.toggleShortcut)
    check(k.settings.toggleShortcut, .controlShift)
    check(ctrlShift(), true)
    check(isToggle(.option), false)

    check(ToggleShortcut.allCases.map { $0.symbol ?? "-" }, ["⌃⇧", "⌥Z", "-"])
}
do {  // The remembered applications can be listed and changed
    let k = Keyboard()
    check(k.settings.appModes, [:])
    k.settings.setMode(false, for: "terminal")
    k.settings.setMode(true, for: "chat")
    check(k.settings.appModes, ["terminal": false, "chat": true])
    k.settings.currentApp = "terminal"
    check(k.settings.vietnamese, false)
    k.settings.removeMode(for: "terminal")
    check(k.settings.appModes, ["chat": true])
    check(k.settings.vietnamese, true)
}
do {  // IBKey's own windows don't become the current application
    let k = Keyboard()
    let settings = Settings(defaults: k.defaults, bundleIdentifier: "ibkey")
    settings.activate(app: "terminal")
    settings.activate(app: "ibkey")
    check(settings.currentApp, "terminal")
    settings.activate(app: nil)
    check(settings.currentApp, nil)
}
do {  // Hiding the underline keeps the other attributes
    let k = Keyboard()
    check(k.settings.underline, true)
    let style: [NSAttributedString.Key: Any] = [
        .underlineStyle: 2, .underlineColor: NSColor.red, .markedClauseSegment: 0,
    ]
    func attributes(_ underline: Underline) -> [NSAttributedString.Key: Any] {
        markedText("a", style: style, underline: underline).attributes(at: 0, effectiveRange: nil)
    }
    func keys(_ underline: Underline) -> [String] { attributes(underline).keys.map(\.rawValue).sorted() }
    let all = style.keys.map(\.rawValue).sorted()
    check(keys(.shown), all)
    check(attributes(.shown)[.underlineStyle] as? Int, 2)
    check(keys(.omitted), [NSAttributedString.Key.markedClauseSegment.rawValue])
    check(keys(.faint), all)
    check(attributes(.faint)[.underlineStyle] as? Int, 1)
    // Chromium reads the colour as 8-bit device RGB: nearly, but not fully, transparent.
    let color = (attributes(.faint)[.underlineColor] as? NSColor)?.usingColorSpace(.deviceRGB)
    check(color.map { Int($0.alphaComponent * 255) }, 1)
    // Also without a style from InputMethodKit
    check(
        markedText("a", style: nil, underline: .faint).attributes(at: 0, effectiveRange: nil).count,
        2)
    k.settings.underline = false
    check(k.settings.underline, false)
}

do {  // Chromium is told apart by what is in the application bundle
    let files = FileManager.default
    let temp = files.temporaryDirectory.appendingPathComponent("ibkey-\(UUID().uuidString)")
    defer { try? files.removeItem(at: temp) }
    func app(_ paths: [String], info: [String: String] = [:]) -> Bool {
        let app = temp.appendingPathComponent("\(UUID().uuidString).app")
        for path in ["Contents/Info.plist"] + paths.map({ "Contents/Frameworks/\($0)" }) {
            let file = app.appendingPathComponent(path)
            try! files.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            _ = files.createFile(atPath: file.path, contents: nil)
        }
        try! (info as NSDictionary).write(to: app.appendingPathComponent("Contents/Info.plist"))
        return isChromium(app)
    }
    check(app(["Electron Framework.framework/x"]), true)
    check(app(["Chromium Embedded Framework.framework/x"]), true)
    let browser = "Some Browser Framework.framework/Resources/"
    check(app([browser + "resources.pak", browser + "icudtl.dat"]), true)
    check(app([browser + "resources.pak"]), false)
    check(app([], info: ["CrAppModeShortcutID": "abc"]), true)
    check(app([], info: ["CFBundleIdentifier": "a"]), false)
    check(app(["Mantle.framework/x", "QtWebEngineCore.framework/Resources/icudtl.dat"]), false)
    check(isChromium(temp.appendingPathComponent("missing.app")), false)
}

func spin(until done: () -> Bool) {
    let limit = Date(timeIntervalSinceNow: 2)
    while !done(), Date() < limit { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
}

do {  // The application list follows changes made elsewhere
    let k = Keyboard()
    k.settings.setMode(false, for: "z.gone")
    let list = AppList(settings: k.settings) {
        $0 == "a.editor" ? URL(fileURLWithPath: "/nowhere/Editor.app") : nil
    }
    check(list.apps.map(\.name), ["z.gone"])
    check(list.apps.map(\.vietnamese), [false])

    k.defaults.set(["z.gone": true, "a.editor": false], forKey: Settings.Key.vietnameseByApp)
    spin { list.apps.count == 2 }
    check(list.apps.map(\.name), ["Editor", "z.gone"])
    check(list.apps.map(\.vietnamese), [false, true])

    list.set(true, for: list.apps[0])
    check(k.settings.appModes, ["z.gone": true, "a.editor": true])
    list.remove(list.apps[1])
    check(k.settings.appModes, ["a.editor": true])
    check(list.apps.map(\.id), ["a.editor"])
}
do {  // Diagnostics: problems first, actions report and check again
    var facts = Diagnostics.Facts(
        version: "1", system: "13.0", architecture: "arm64",
        app: URL(fileURLWithPath: "/Users/a/Library/Input Methods/IBKey.app"),
        home: URL(fileURLWithPath: "/Users/a"), copies: [], registered: true, enabled: true,
        selected: false, secureInput: nil, otherInputApps: ["OpenKey"], signatureValid: false,
        quarantined: false)
    var actions: [Diagnostics.Action] = []
    let model = DiagnosticsModel(collect: { facts }) {
        actions.append($0)
        facts.selected = true
        return "done"
    }
    model.refresh()
    check(model.findings.prefix(3).map(\.id), ["signature", "otherInputApps", "selected"])
    check(model.findings.dropFirst(3).map(\.id), [
        "location", "copies", "registered", "enabled", "secureInput", "quarantine", "permissions",
    ])
    check(model.report, Diagnostics.report(facts))

    model.run(.selectIBKey)
    check(actions, [.selectIBKey])
    check(model.message, "done")
    check(model.findings.contains { $0.severity == .info }, false)
    model.clearMessage()
    check(model.message, nil)
}

print(failures == 0 ? "ok" : "\(failures) failures")
exit(failures == 0 ? 0 : 1)
