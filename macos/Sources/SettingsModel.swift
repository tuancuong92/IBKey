// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import Combine

enum SettingsTab: Hashable {
    case typing, mode, diagnostics, about
}

final class SettingsNavigation: ObservableObject {
    @Published var tab = SettingsTab.typing
}

/// The applications with a remembered mode, which the menu and the shortcut
/// also change while the list is shown.
final class AppList: ObservableObject {
    struct App: Identifiable, Equatable {
        /// The bundle identifier.
        let id: String
        let name: String
        /// Nil if the application is gone.
        let url: URL?
        let vietnamese: Bool
    }

    @Published private(set) var apps: [App] = []
    private let settings: Settings
    private let locate: (String) -> URL?
    private var observer: AnyObject?

    init(
        settings: Settings,
        locate: @escaping (String) -> URL? = {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)
        }
    ) {
        self.settings = settings
        self.locate = locate
        observer = settings.observeAppModes { [weak self] in self?.reload() }
        reload()
    }

    func set(_ vietnamese: Bool, for app: App) {
        settings.setMode(vietnamese, for: app.id)
        reload()
    }

    func remove(_ app: App) {
        settings.removeMode(for: app.id)
        reload()
    }

    private func reload() {
        let new = settings.appModes.map { id, vietnamese -> App in
            let url = locate(id)
            var name = url.map { FileManager.default.displayName(atPath: $0.path) } ?? id
            // Finder may be set to show extensions.
            if url != nil, name.hasSuffix(".app") { name.removeLast(4) }
            return App(id: id, name: name, url: url, vietnamese: vietnamese)
        }.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
        if new != apps { apps = new }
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
