// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit

/// InputMethodKit sends these to the input controller itself, so the
/// controller and the status item each implement them.
@objc protocol SettingsActions {
    func toggleVietnamese(_ sender: Any?)
    func toggleRememberPerApp(_ sender: Any?)
    func toggleExcluded(_ sender: Any?)
    func useTelex(_ sender: Any?)
    func useSimpleTelex(_ sender: Any?)
    func toggleModernStyle(_ sender: Any?)
    func toggleCheckSyllable(_ sender: Any?)
    func openSettings(_ sender: Any?)
}

/// The menu shared by the input menu and the status item.
func settingsMenu(target: SettingsActions, settings: Settings = .shared) -> NSMenu {
    let menu = NSMenu()
    func add(_ title: String, _ action: Selector?, _ on: Bool) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = target
        item.state = on ? .on : .off
        menu.addItem(item)
    }
    let excluded = settings.currentAppExcluded
    let shortcut = settings.toggleShortcut.symbol.map { " (\($0))" } ?? ""
    // Only an item without an action is greyed out in the input menu too: InputMethodKit
    // ignores `isEnabled`.
    add(
        "Gõ tiếng Việt" + shortcut,
        excluded ? nil : #selector(SettingsActions.toggleVietnamese), settings.vietnamese)
    add(
        "Nhớ chế độ theo từng ứng dụng", #selector(SettingsActions.toggleRememberPerApp),
        settings.rememberPerApp)
    if let app = settings.currentApp {
        add(
            "Luôn tắt trong \(AppList.name(of: app))", #selector(SettingsActions.toggleExcluded),
            excluded)
    }
    menu.addItem(.separator())
    add("Telex", #selector(SettingsActions.useTelex), !settings.simpleTelex)
    add("Simple Telex", #selector(SettingsActions.useSimpleTelex), settings.simpleTelex)
    menu.addItem(.separator())
    add(
        "Bỏ dấu kiểu oà, uý", #selector(SettingsActions.toggleModernStyle), settings.modernStyle)
    add(
        "Kiểm tra âm tiết", #selector(SettingsActions.toggleCheckSyllable),
        settings.checkSyllable)
    menu.addItem(.separator())
    add("Cài đặt…", #selector(SettingsActions.openSettings), false)
    return menu
}
