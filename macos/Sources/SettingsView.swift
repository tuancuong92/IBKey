// SPDX-License-Identifier: GPL-2.0-or-later

import SwiftUI
import UniformTypeIdentifiers

struct SettingsSidebar: View {
    @ObservedObject var navigation: SettingsNavigation

    var body: some View {
        List(selection: selection) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                Label(tab.title, systemImage: tab.symbol)
            }
        }
        .listStyle(.sidebar)
    }

    /// Clicking below the rows deselects, but there is always a tab to show.
    private var selection: Binding<SettingsTab?> {
        Binding(get: { navigation.tab }, set: { if let tab = $0 { navigation.tab = tab } })
    }
}

struct SettingsView: View {
    let settings: Settings
    @ObservedObject var navigation: SettingsNavigation
    let apps: AppList
    let diagnostics: DiagnosticsModel

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .defaultAppStorage(settings.defaults)
    }

    @ViewBuilder
    private var content: some View {
        switch navigation.tab {
        case .typing: TypingTab()
        case .mode: ModeTab(list: apps)
        case .diagnostics: DiagnosticsTab(model: diagnostics)
        case .about: AboutTab()
        }
    }
}

// The values here are never used: `Settings` registers the real defaults.

private struct TypingTab: View {
    @AppStorage(Settings.Key.simpleTelex) private var simpleTelex = false
    @AppStorage(Settings.Key.modernStyle) private var modernStyle = false
    @AppStorage(Settings.Key.freeMarking) private var freeMarking = true
    @AppStorage(Settings.Key.checkSyllable) private var checkSyllable = true

    var body: some View {
        Form {
            Section {
                Picker(selection: $simpleTelex) {
                    Text("Telex").tag(false)
                    Text("Simple Telex").tag(true)
                } label: {
                    Text("Kiểu gõ")
                    Text(
                        simpleTelex
                            ? "w chỉ thêm dấu móc hoặc dấu trăng; [ ] { } là ký tự thường."
                            : "w đứng riêng thành ư; [ và ] thành ơ và ư.")
                }
                .pickerStyle(.radioGroup)
            }
            Section("Bỏ dấu") {
                Picker("Vị trí dấu thanh", selection: $modernStyle) {
                    Text("òa, úy").tag(false)
                    Text("oà, uý").tag(true)
                }
                .pickerStyle(.segmented)
                Toggle(isOn: $freeMarking) {
                    Text("Bỏ dấu tự do")
                    Text("Gõ được dấu mũ, dấu móc và đ sau các chữ khác, ví dụ dad → đa.")
                }
                Toggle(isOn: $checkSyllable) {
                    Text("Kiểm tra âm tiết")
                    Text("Không bỏ dấu vào từ không thể là tiếng Việt.")
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct ModeTab: View {
    @ObservedObject var list: AppList
    @AppStorage(Settings.Key.toggleShortcut) private var shortcut = ToggleShortcut.controlShift
    @AppStorage(Settings.Key.rememberPerApp) private var rememberPerApp = true

    var body: some View {
        Form {
            Section {
                Picker("Phím tắt chuyển VI/EN", selection: $shortcut) {
                    Text("⌃⇧ (Control + Shift)").tag(ToggleShortcut.controlShift)
                    Text("⌥Z (Option + Z)").tag(ToggleShortcut.optionZ)
                    Text("Không dùng").tag(ToggleShortcut.none)
                }
                .pickerStyle(.radioGroup)
            } footer: {
                note(
                    "Phím tắt chỉ hoạt động khi đang chọn IBKey và con trỏ ở trong ô nhập chữ. "
                        + "Nếu chọn ⌥Z, các ứng dụng không còn nhận được phím này (ví dụ bật tắt "
                        + "word wrap trong VS Code).")
            }
            Section {
                Toggle("Nhớ chế độ theo từng ứng dụng", isOn: $rememberPerApp)
            }
            Section {
                if list.excluded.isEmpty {
                    Text("Chưa loại trừ ứng dụng nào")
                        .frame(maxWidth: .infinity)
                } else {
                    ForEach(list.excluded) { excludedRow($0) }
                }
                HStack {
                    AddAppButton(list: list).fixedSize()
                    Spacer()
                }
                if let message = list.message { note(message) }
            } header: {
                Text("Luôn tắt tiếng Việt trong")
            } footer: {
                note(
                    "Các ứng dụng này nhận mọi phím như khi không có bộ gõ; phím tắt và nhãn "
                        + "VI/EN không bật lại được.")
            }
            Section {
                if list.apps.isEmpty {
                    VStack(spacing: 4) {
                        Text("Chưa có ứng dụng nào")
                        note("Ứng dụng hiện ở đây sau khi bạn chuyển VI/EN trong đó.")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                } else {
                    ForEach(list.apps) { row($0) }
                }
            } header: {
                Text("Chế độ của từng ứng dụng")
                // Above the list, which may be too long to see its end.
                if !rememberPerApp {
                    note("Đang tắt nhớ chế độ theo từng ứng dụng nên danh sách không có tác dụng.")
                }
            } footer: {
                if rememberPerApp {
                    note("Ứng dụng không có trong danh sách bắt đầu bằng VI.")
                }
            }
            .disabled(!rememberPerApp)
        }
        .formStyle(.grouped)
    }

    private func row(_ app: AppList.App) -> some View {
        HStack {
            title(app)
            Spacer()
            Picker(
                "Chế độ của \(app.name)",
                selection: Binding(get: { app.vietnamese }, set: { list.set($0, for: app) })
            ) {
                Text("VI").tag(true)
                Text("EN").tag(false)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            removeButton("Xóa khỏi danh sách", label: "Xóa \(app.name) khỏi danh sách") {
                list.remove(app)
            }
        }
    }

    private func excludedRow(_ app: AppList.App) -> some View {
        HStack {
            title(app)
            Spacer()
            removeButton("Bỏ loại trừ", label: "Bỏ loại trừ \(app.name)") {
                list.include(app)
            }
        }
    }

    @ViewBuilder
    private func title(_ app: AppList.App) -> some View {
        Image(nsImage: icon(app.url))
            .resizable()
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
        Text(app.name).lineLimit(1).truncationMode(.middle).help(app.id)
    }

    private func removeButton(
        _ help: String, label: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: "minus.circle")
        }
        .buttonStyle(.borderless)
        .help(help)
        .accessibilityLabel(label)
    }
}

private func icon(_ url: URL?) -> NSImage {
    url.map { NSWorkspace.shared.icon(forFile: $0.path) }
        ?? NSWorkspace.shared.icon(for: .application)
}

/// A pull-down button filled each time it opens, which SwiftUI's `Menu` can't do.
private struct AddAppButton: NSViewRepresentable {
    let list: AppList

    func makeCoordinator() -> Coordinator { Coordinator(list: list) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: true)
        // A pull-down button shows its first item as its title.
        button.addItem(withTitle: "Thêm ứng dụng")
        button.menu?.delegate = context.coordinator
        context.coordinator.button = button
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {}

    final class Coordinator: NSObject, NSMenuDelegate {
        private let list: AppList
        weak var button: NSPopUpButton?

        init(list: AppList) { self.list = list }

        func menuNeedsUpdate(_ menu: NSMenu) {
            while menu.numberOfItems > 1 { menu.removeItem(at: 1) }
            for app in list.candidates() {
                let item = NSMenuItem(title: app.name, action: #selector(add), keyEquivalent: "")
                item.target = self
                item.representedObject = app.id
                // A copy, because the size of the workspace's image is shared.
                let image = icon(app.url).copy() as? NSImage
                image?.size = NSSize(width: 16, height: 16)
                item.image = image
                menu.addItem(item)
            }
            if menu.numberOfItems > 1 { menu.addItem(.separator()) }
            let other = NSMenuItem(
                title: "Chọn ứng dụng khác…", action: #selector(choose), keyEquivalent: "")
            other.target = self
            menu.addItem(other)
        }

        @objc private func add(_ item: NSMenuItem) {
            if let id = item.representedObject as? String { list.exclude(id) }
        }

        @objc private func choose() {
            guard let window = button?.window else { return }
            let panel = NSOpenPanel()
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            panel.allowedContentTypes = [.applicationBundle]
            panel.allowsMultipleSelection = true
            panel.prompt = "Thêm"
            panel.beginSheetModal(for: window) { [list] response in
                if response == .OK { list.exclude(bundlesAt: panel.urls) }
            }
        }
    }
}

private struct DiagnosticsTab: View {
    @ObservedObject var model: DiagnosticsModel

    var body: some View {
        Form {
            Section { ForEach(model.findings) { row($0) } }
        }
        .formStyle(.grouped)
        .modifier(BottomBar { actions })
        .onAppear { model.refresh() }
        // The user may be back from fixing something in System Settings.
        .onReceive(
            NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)
        ) { _ in model.refresh() }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let message = model.message {
                // Its line breaks are meant for the terminal.
                Text(message.replacingOccurrences(of: "\n", with: " "))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Kiểm tra lại") {
                    model.clearMessage()
                    model.refresh()
                }
                Spacer()
                Button("Sao chép báo cáo") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(model.report, forType: .string)
                }
            }
            .modifier(FloatingButtons())
        }
        .padding(12)
    }

    private func row(_ finding: Diagnostics.Finding) -> some View {
        let (symbol, color) = style(finding.severity)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .foregroundColor(color)
                .frame(width: 18)
                .accessibilityLabel(finding.severity.label)
            VStack(alignment: .leading, spacing: 4) {
                Text(finding.title)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if !finding.detail.isEmpty {
                    note(finding.detail).textSelection(.enabled)
                }
                if let action = finding.action {
                    Button(action.title) { model.run(action) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func style(_ severity: Diagnostics.Severity) -> (String, Color) {
        switch severity {
        case .ok: return ("checkmark.circle.fill", .green)
        case .info: return ("info.circle.fill", .blue)
        case .warning: return ("exclamationmark.triangle.fill", .orange)
        case .error: return ("xmark.octagon.fill", .red)
        }
    }
}

/// Keeps `bar` below the content, which scrolls under it.
private struct BottomBar<Bar: View>: ViewModifier {
    @ViewBuilder let bar: Bar

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // The soft edge leaves the content readable behind the bar's text.
            content.safeAreaBar(edge: .bottom) { bar }
                .scrollEdgeEffectStyle(.hard, for: .bottom)
        } else {
            content.safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    Divider()
                    bar
                }
                .background(.bar)
            }
        }
    }
}

/// Glass, where there is any, for buttons over scrolling content.
private struct FloatingButtons: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.buttonStyle(.glass)
        } else {
            content
        }
    }
}

private struct AboutTab: View {
    private let version =
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    private let page = "https://github.com/tuancuong92/IBKey"

    var body: some View {
        VStack(spacing: 10) {
            Text("IBKey").font(.largeTitle.bold())
            Text("Bộ gõ tiếng Việt cho macOS")
            Text("Phiên bản \(version)").foregroundColor(.secondary)
            Text("Phần mềm tự do theo giấy phép GPL-2.0-or-later.\nDựa trên UniKey của Pham Kim Long.")
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            Link(page, destination: URL(string: page)!)
        }
        .textSelection(.enabled)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private func note(_ text: String) -> some View {
    Text(text)
        .font(.callout)
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
}
