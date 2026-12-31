// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import Combine

enum SettingsTab: Hashable, CaseIterable {
    case typing, mode, diagnostics, about

    var title: String {
        switch self {
        case .typing: return "Gõ"
        case .mode: return "VI/EN"
        case .diagnostics: return "Kiểm tra"
        case .about: return "Giới thiệu"
        }
    }

    /// An SF Symbol.
    var symbol: String {
        switch self {
        case .typing: return "keyboard"
        case .mode: return "character.bubble"
        case .diagnostics: return "stethoscope"
        case .about: return "info.circle"
        }
    }
}

final class SettingsNavigation: ObservableObject {
    @Published var tab = SettingsTab.typing
}

/// The excluded applications and those with a remembered mode, which the menu
/// and the shortcut also change while the lists are shown.
final class AppList: ObservableObject {
    struct App: Identifiable, Equatable {
        /// The bundle identifier.
        let id: String
        let name: String
        /// Nil if the application is gone.
        let url: URL?
        let vietnamese: Bool
    }

    /// Those with a remembered mode, without the excluded ones.
    @Published private(set) var apps: [App] = []
    @Published private(set) var excluded: [App] = []
    /// Why not all of the chosen applications were excluded.
    @Published private(set) var message: String?
    private let settings: Settings
    private let locate: (String) -> URL?
    private let running: () -> [String]
    private var observer: AnyObject?

    init(
        settings: Settings,
        locate: @escaping (String) -> URL? = AppList.locate,
        running: @escaping () -> [String] = AppList.running
    ) {
        self.settings = settings
        self.locate = locate
        self.running = running
        observer = settings.observeAppLists { [weak self] in self?.reload() }
        reload()
    }

    static func locate(_ id: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    }

    /// What the user knows the application as, or `id` if it is gone.
    static func name(of id: String, at url: URL?) -> String {
        guard let url else { return id }
        var name = FileManager.default.displayName(atPath: url.path)
        // Finder may be set to show extensions.
        if name.hasSuffix(".app") { name.removeLast(4) }
        return name
    }

    static func name(of id: String) -> String { name(of: id, at: locate(id)) }

    /// The applications the user sees as running.
    static func running() -> [String] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap(\.bundleIdentifier)
    }

    func set(_ vietnamese: Bool, for app: App) {
        settings.setMode(vietnamese, for: app.id)
        reload()
    }

    func remove(_ app: App) {
        settings.removeMode(for: app.id)
        reload()
    }

    /// The running applications which can be excluded, as of now.
    func candidates() -> [App] {
        let done = settings.excludedApps
        return list(
            Set(running()).filter { settings.canExclude($0) && !done.contains($0) }
                .map { ($0, false) })
    }

    func exclude(_ id: String) {
        message = nil
        settings.setExcluded(true, for: id)
        reload()
    }

    func exclude(bundlesAt urls: [URL]) {
        var unknown: [String] = []
        var refused = false
        for url in urls {
            guard let id = Bundle(url: url)?.bundleIdentifier else {
                unknown.append(Self.name(of: url.lastPathComponent, at: url))
                continue
            }
            refused = refused || !settings.canExclude(id)
            settings.setExcluded(true, for: id)
        }
        var problems: [String] = []
        if !unknown.isEmpty {
            problems.append(
                "Không thêm được \(unknown.joined(separator: ", ")): không có bundle identifier "
                    + "nên IBKey không nhận ra được.")
        }
        if refused { problems.append("Không thể loại trừ chính IBKey.") }
        message = problems.isEmpty ? nil : problems.joined(separator: "\n")
        reload()
    }

    func include(_ app: App) {
        message = nil
        settings.setExcluded(false, for: app.id)
        reload()
    }

    private func reload() {
        let done = settings.excludedApps
        let remembered = list(
            settings.appModes.filter { !done.contains($0.key) }.map { ($0.key, $0.value) })
        if remembered != apps { apps = remembered }
        let new = list(done.map { ($0, false) })
        if new != excluded { excluded = new }
    }

    /// Sorted by name.
    private func list(_ entries: [(id: String, vietnamese: Bool)]) -> [App] {
        entries.map { id, vietnamese -> App in
            let url = locate(id)
            return App(
                id: id, name: Self.name(of: id, at: url), url: url, vietnamese: vietnamese)
        }.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }
}

/// What the diagnostics tab shows. Main thread only, as `Diagnostics` needs.
final class DiagnosticsModel: ObservableObject {
    /// Problems first.
    @Published private(set) var findings: [Diagnostics.Finding] = []
    /// What the last action had to say.
    @Published private(set) var message: String?
    private(set) var report = ""

    private let collect: () -> Diagnostics.Facts
    private let perform: (Diagnostics.Action) -> String?

    init(
        collect: @escaping () -> Diagnostics.Facts = Diagnostics.collect,
        perform: @escaping (Diagnostics.Action) -> String? = { Diagnostics.perform($0) }
    ) {
        self.collect = collect
        self.perform = perform
    }

    func refresh() {
        let facts = collect()
        report = Diagnostics.report(facts)
        findings = Diagnostics.evaluate(facts).enumerated().sorted {
            ($1.element.severity, $0.offset) < ($0.element.severity, $1.offset)
        }.map(\.element)
    }

    func run(_ action: Diagnostics.Action) {
        message = perform(action)
        refresh()
    }

    func clearMessage() { message = nil }
}
