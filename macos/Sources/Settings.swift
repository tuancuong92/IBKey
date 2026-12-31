// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation

/// Switches between VI and EN from the keyboard.
enum ToggleShortcut: String, CaseIterable {
    case controlShift, optionZ, none

    var symbol: String? {
        switch self {
        case .controlShift: "⌃⇧"
        case .optionZ: "⌥Z"
        case .none: nil
        }
    }
}

/// User settings, shared by all text fields.
final class Settings {
    static let shared = Settings(defaults: .standard)

    /// The `UserDefaults` keys.
    enum Key {
        static let vietnamese = "Vietnamese"
        static let rememberPerApp = "RememberPerApp"
        static let vietnameseByApp = "VietnameseByApp"
        static let simpleTelex = "SimpleTelex"
        static let modernStyle = "ModernStyle"
        static let freeMarking = "FreeMarking"
        static let checkSyllable = "CheckSyllable"
        static let toggleShortcut = "ToggleShortcut"
        static let excludedApps = "ExcludedApps"
    }

    /// Also for the views' `@AppStorage`.
    let defaults: UserDefaults
    private let ownApp: String?

    init(defaults: UserDefaults, bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        self.defaults = defaults
        ownApp = bundleIdentifier
        let config = ibk_default_config()
        defaults.register(defaults: [
            Key.vietnamese: true,
            Key.rememberPerApp: true,
            Key.simpleTelex: config.method == IBK_SIMPLE_TELEX.rawValue,
            Key.modernStyle: config.modern_style,
            Key.freeMarking: config.free_marking,
            Key.checkSyllable: config.check_syllable,
            Key.toggleShortcut: ToggleShortcut.controlShift.rawValue,
        ])
    }

    /// Bundle identifier of the application being typed in.
    var currentApp: String? {
        didSet { if currentApp != oldValue { modeDidChange() } }
    }

    /// Makes `app` the current application, unless it is IBKey itself, whose
    /// windows must not replace the application being set up.
    func activate(app: String?) {
        if let app, app == ownApp { return }
        currentApp = app
    }

    /// The mode for the current application. If off, it gets all keys. Always
    /// off, and can't be set, if the application is excluded.
    var vietnamese: Bool {
        get {
            if currentAppExcluded { return false }
            if rememberPerApp, let currentApp { return modeByApp[currentApp] ?? true }
            return defaults.bool(forKey: Key.vietnamese)
        }
        set {
            if currentAppExcluded { return }
            if rememberPerApp, let currentApp {
                modeByApp[currentApp] = newValue
            } else {
                defaults.set(newValue, forKey: Key.vietnamese)
            }
        }
    }
    /// Whether switching the mode only affects the current application.
    var rememberPerApp: Bool {
        get { defaults.bool(forKey: Key.rememberPerApp) }
        set { defaults.set(newValue, forKey: Key.rememberPerApp) }
    }
    /// Only has applications in which the mode was switched.
    var appModes: [String: Bool] { modeByApp }
    func setMode(_ vietnamese: Bool, for app: String) { modeByApp[app] = vietnamese }
    /// The application goes back to the default, Vietnamese.
    func removeMode(for app: String) { modeByApp[app] = nil }
    /// Calls `handler` on the main queue when `appModes` or `excludedApps` may
    /// have changed, for as long as the returned object is kept.
    func observeAppLists(_ handler: @escaping () -> Void) -> AnyObject {
        DefaultsObserver(
            defaults: defaults, keys: [Key.vietnameseByApp, Key.excludedApps], handler: handler)
    }
    private var modeByApp: [String: Bool] {
        get { defaults.dictionary(forKey: Key.vietnameseByApp) as? [String: Bool] ?? [:] }
        set { defaults.set(newValue, forKey: Key.vietnameseByApp) }
    }

    /// Applications which get all keys, whatever the mode.
    var excludedApps: Set<String> {
        Set(defaults.stringArray(forKey: Key.excludedApps) ?? [])
    }
    /// Not IBKey itself.
    func canExclude(_ app: String) -> Bool { app != ownApp }
    func setExcluded(_ excluded: Bool, for app: String) {
        if excluded && !canExclude(app) { return }
        var apps = excludedApps
        if excluded { apps.insert(app) } else { apps.remove(app) }
        defaults.set(apps.sorted(), forKey: Key.excludedApps)
    }
    var currentAppExcluded: Bool { currentApp.map(excludedApps.contains) ?? false }
    func toggleCurrentAppExcluded() {
        if let currentApp { setExcluded(!currentAppExcluded, for: currentApp) }
    }

    var simpleTelex: Bool {
        get { defaults.bool(forKey: Key.simpleTelex) }
        set { defaults.set(newValue, forKey: Key.simpleTelex) }
    }
    /// oà, uý instead of òa, úy.
    var modernStyle: Bool {
        get { defaults.bool(forKey: Key.modernStyle) }
        set { defaults.set(newValue, forKey: Key.modernStyle) }
    }
    /// Allows marks to be typed after the end of the syllable.
    var freeMarking: Bool {
        get { defaults.bool(forKey: Key.freeMarking) }
        set { defaults.set(newValue, forKey: Key.freeMarking) }
    }
    var checkSyllable: Bool {
        get { defaults.bool(forKey: Key.checkSyllable) }
        set { defaults.set(newValue, forKey: Key.checkSyllable) }
    }

    var toggleShortcut: ToggleShortcut {
        get {
            defaults.string(forKey: Key.toggleShortcut).flatMap(ToggleShortcut.init)
                ?? .controlShift
        }
        set { defaults.set(newValue.rawValue, forKey: Key.toggleShortcut) }
    }

    var config: ibk_config {
        var config = ibk_default_config()
        config.method = (simpleTelex ? IBK_SIMPLE_TELEX : IBK_TELEX).rawValue
        config.modern_style = modernStyle
        config.free_marking = freeMarking
        config.check_syllable = checkSyllable
        return config
    }

    /// Called on the main queue when `vietnamese` may have changed, also by
    /// another process.
    var modeDidChange: () -> Void = {} {
        didSet {
            observer = DefaultsObserver(
                defaults: defaults,
                keys: [
                    Key.vietnamese, Key.rememberPerApp, Key.vietnameseByApp, Key.excludedApps,
                ]
            ) { [weak self] in self?.modeDidChange() }
        }
    }
    private var observer: DefaultsObserver?
}

private final class DefaultsObserver: NSObject {
    private let defaults: UserDefaults
    private let keys: [String]
    private let handler: () -> Void

    init(defaults: UserDefaults, keys: [String], handler: @escaping () -> Void) {
        self.defaults = defaults
        self.keys = keys
        self.handler = handler
        super.init()
        keys.forEach { defaults.addObserver(self, forKeyPath: $0, context: nil) }
    }

    deinit { keys.forEach { defaults.removeObserver(self, forKeyPath: $0) } }

    override func observeValue(
        forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        DispatchQueue.main.async(execute: handler)
    }
}
