// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation

/// User settings, shared by all text fields.
final class Settings {
    static let shared = Settings(defaults: .standard)

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        let config = ibk_default_config()
        defaults.register(defaults: [
            "Vietnamese": true,
            "RememberPerApp": true,
            "SimpleTelex": config.method == IBK_SIMPLE_TELEX.rawValue,
            "ModernStyle": config.modern_style,
            "CheckSyllable": config.check_syllable,
        ])
    }

    /// Bundle identifier of the application being typed in.
    var currentApp: String? {
        didSet { if currentApp != oldValue { modeDidChange() } }
    }

    /// The mode for the current application. If off, it gets all keys.
    var vietnamese: Bool {
        get {
            if rememberPerApp, let currentApp { return modeByApp[currentApp] ?? true }
            return defaults.bool(forKey: "Vietnamese")
        }
        set {
            if rememberPerApp, let currentApp {
                modeByApp[currentApp] = newValue
            } else {
                defaults.set(newValue, forKey: "Vietnamese")
            }
        }
    }
    /// Whether switching the mode only affects the current application.
    var rememberPerApp: Bool {
        get { defaults.bool(forKey: "RememberPerApp") }
        set { defaults.set(newValue, forKey: "RememberPerApp") }
    }
    /// Only has applications in which the mode was switched.
    private var modeByApp: [String: Bool] {
        get { defaults.dictionary(forKey: "VietnameseByApp") as? [String: Bool] ?? [:] }
        set { defaults.set(newValue, forKey: "VietnameseByApp") }
    }

    var simpleTelex: Bool {
        get { defaults.bool(forKey: "SimpleTelex") }
        set { defaults.set(newValue, forKey: "SimpleTelex") }
    }
    /// oà, uý instead of òa, úy.
    var modernStyle: Bool {
        get { defaults.bool(forKey: "ModernStyle") }
        set { defaults.set(newValue, forKey: "ModernStyle") }
    }
    var checkSyllable: Bool {
        get { defaults.bool(forKey: "CheckSyllable") }
        set { defaults.set(newValue, forKey: "CheckSyllable") }
    }

    var config: ibk_config {
        var config = ibk_default_config()
        config.method = (simpleTelex ? IBK_SIMPLE_TELEX : IBK_TELEX).rawValue
        config.modern_style = modernStyle
        config.check_syllable = checkSyllable
        return config
    }

    /// Called on the main queue when `vietnamese` may have changed, also by
    /// another process.
    var modeDidChange: () -> Void = {} {
        didSet {
            observer = DefaultsObserver(
                defaults: defaults, keys: ["Vietnamese", "RememberPerApp", "VietnameseByApp"]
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
