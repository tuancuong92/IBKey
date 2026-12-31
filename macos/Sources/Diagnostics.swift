// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit
import Carbon.HIToolbox

/// Finds out why typing may not work. `collect` reads the system without
/// changing anything, `evaluate` judges what it found.
enum Diagnostics {
    struct Facts {
        var version: String
        var system: String
        var architecture: String
        var app: URL
        var home: URL
        /// Other bundles with IBKey's identifier.
        var copies: [URL]
        var registered: Bool
        var enabled: Bool
        var selected: Bool
        var secureInput: SecureInput?
        /// Names of other running Vietnamese input apps.
        var otherInputApps: [String]
        var signatureValid: Bool
        var quarantined: Bool
    }

    /// Who holds secure input; `name` is nil if it can't be told.
    struct SecureInput: Equatable {
        var pid: pid_t
        var name: String?
    }

    enum Severity: Int, Comparable {
        case ok, info, warning, error
        static func < (a: Severity, b: Severity) -> Bool { a.rawValue < b.rawValue }

        var label: String {
            switch self {
            case .ok: return "OK"
            case .info: return "Thông tin"
            case .warning: return "Cảnh báo"
            case .error: return "Lỗi"
            }
        }
    }

    enum Action: Equatable {
        case register, openKeyboardSettings, openPrivacySettings, selectIBKey
        case reveal(URL)

        var title: String {
            switch self {
            case .register: return "Đăng ký bộ gõ"
            case .openKeyboardSettings: return "Mở cài đặt Bàn phím"
            case .openPrivacySettings: return "Mở Quyền riêng tư & Bảo mật"
            case .selectIBKey: return "Chuyển sang IBKey"
            case .reveal: return "Hiện trong Finder"
            }
        }
    }

    /// `title` says what was found, `detail` how to fix it (empty if fine).
    /// Neither contains a path with the user's name.
    struct Finding: Identifiable, Equatable {
        let id: String
        let severity: Severity
        let title: String
        var detail = ""
        var action: Action? = nil
    }

    // MARK: - Judging

    static func evaluate(_ facts: Facts) -> [Finding] {
        var findings: [Finding] = []
        func add(
            _ id: String, _ severity: Severity, _ title: String, _ detail: String = "",
            _ action: Action? = nil
        ) {
            findings.append(
                Finding(id: id, severity: severity, title: title, detail: detail, action: action))
        }

        let folder = facts.app.resolvingSymlinksInPath().deletingLastPathComponent().path
        let installed = [facts.home, URL(fileURLWithPath: "/")].contains {
            $0.appendingPathComponent("Library/Input Methods").resolvingSymlinksInPath().path
                == folder
        }
        if installed {
            add("location", .ok, "IBKey nằm đúng thư mục")
        } else {
            add(
                "location", .error, "IBKey đang nằm sai thư mục",
                "Hãy cài lại IBKey bằng tệp cài đặt (.pkg). IBKey phải nằm trong thư mục "
                    + "Library/Input Methods thì macOS mới dùng được.",
                .reveal(facts.app))
        }
        if let copy = facts.copies.first {
            add(
                "copies", .warning, "Máy có thêm \(facts.copies.count) bản IBKey khác",
                "macOS có thể chạy nhầm bản cũ. Chỉ giữ một bản trong Library/Input Methods, "
                    + "bỏ các bản còn lại vào Thùng rác rồi đăng xuất và đăng nhập lại.",
                .reveal(copy))
        } else {
            add("copies", .ok, "Không có bản IBKey trùng")
        }

        if !facts.registered {
            // Registering a misplaced copy would only make things worse.
            add(
                "registered", .error, "macOS chưa nhận bộ gõ IBKey",
                installed
                    ? "Bấm Đăng ký bộ gõ. Nếu vẫn chưa được, hãy đăng xuất rồi đăng nhập lại."
                    : "Hãy cài lại IBKey bằng tệp cài đặt (.pkg), rồi đăng xuất và đăng nhập lại.",
                installed ? .register : nil)
        } else {
            add("registered", .ok, "macOS đã nhận bộ gõ IBKey")
            if !facts.enabled {
                add(
                    "enabled", .error, "IBKey chưa được bật",
                    "Mở System Settings > Keyboard > Input Sources > Edit, bấm +, "
                        + "chọn Vietnamese > IBKey rồi bấm Add.",
                    .openKeyboardSettings)
            } else {
                add("enabled", .ok, "IBKey đã được bật")
                if facts.selected {
                    add("selected", .ok, "IBKey đang được chọn")
                } else {
                    add(
                        "selected", .info, "Bạn đang dùng nguồn nhập khác",
                        "Muốn gõ bằng IBKey, hãy chọn IBKey trong menu bàn phím.", .selectIBKey)
                }
            }
        }

        if let holder = facts.secureInput {
            let name = holder.name ?? "Một ứng dụng"
            add(
                "secureInput", .warning, "\(name) đang bật chế độ nhập mật khẩu (Secure Input)",
                "Trong lúc này IBKey không gõ được tiếng Việt. Hãy đóng ô mật khẩu hoặc thoát "
                    + "hẳn ứng dụng đó. Nếu vẫn bị, khóa màn hình rồi mở lại, hoặc khởi động lại "
                    + "máy.")
        } else {
            add("secureInput", .ok, "Không có ứng dụng nào chặn bàn phím (Secure Input)")
        }
        if facts.otherInputApps.isEmpty {
            add("otherInputApps", .ok, "Không có bộ gõ tiếng Việt khác đang chạy")
        } else {
            let names = facts.otherInputApps.joined(separator: ", ")
            add(
                "otherInputApps", .warning, "Đang chạy bộ gõ khác: \(names)",
                "Hai bộ gõ cùng chạy dễ làm chữ bị lặp hoặc sai dấu. Hãy thoát \(names) và tắt "
                    + "tùy chọn khởi động cùng máy của nó.")
        }

        if facts.signatureValid {
            add("signature", .ok, "Chữ ký của ứng dụng hợp lệ")
        } else {
            add(
                "signature", .error, "Ứng dụng IBKey bị hỏng hoặc đã bị sửa",
                "Hãy tải lại tệp cài đặt từ trang chính thức của IBKey rồi cài lại.")
        }
        if facts.quarantined {
            add(
                "quarantine", .warning, "macOS đang đánh dấu IBKey là tệp tải từ mạng",
                "Nếu macOS chặn IBKey, mở System Settings > Privacy & Security, kéo xuống và "
                    + "bấm Open Anyway.",
                .openPrivacySettings)
        } else {
            add("quarantine", .ok, "macOS không cách ly IBKey")
        }
        add("permissions", .ok, "IBKey không cần quyền Accessibility hay Input Monitoring")
        return findings
    }

    static func report(_ facts: Facts) -> String {
        var lines = [
            "IBKey \(facts.version)", "macOS \(facts.system), \(facts.architecture)", "",
        ]
        for finding in evaluate(facts) {
            lines.append("[\(finding.severity.label)] \(finding.title)")
            if !finding.detail.isEmpty { lines.append("    \(finding.detail)") }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Reading the system

    private static var identifier: String {
        Bundle.main.bundleIdentifier ?? "org.ibkey.inputmethod.IBKey"
    }

    static func collect() -> Facts {
        let sources = inputSources()
        let info = Bundle.main.infoDictionary
        let system = ProcessInfo.processInfo.operatingSystemVersion
        #if arch(arm64)
            let architecture = "arm64"
        #else
            let architecture = "x86_64"
        #endif
        let app = Bundle.main.bundleURL
        return Facts(
            version: info?["CFBundleShortVersionString"] as? String ?? "?",
            system: "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)",
            architecture: architecture,
            app: app,
            home: FileManager.default.homeDirectoryForCurrentUser,
            copies: copies(of: app),
            registered: !sources.isEmpty,
            enabled: isEnabled(sources),
            selected: sources.contains { flag($0, kTISPropertyInputSourceIsSelected) },
            secureInput: secureInput(),
            otherInputApps: otherInputApps(),
            signatureValid: signatureValid(app),
            quarantined: getxattr(app.path, "com.apple.quarantine", nil, 0, 0, 0) >= 0)
    }

    /// Whether the user can select IBKey. Main thread only.
    static var isEnabled: Bool { isEnabled(inputSources()) }

    private static func isEnabled(_ sources: [TISInputSource]) -> Bool {
        sources.contains { flag($0, kTISPropertyInputSourceIsEnabled) }
    }

    private static func inputSources() -> [TISInputSource] {
        let filter = [kTISPropertyBundleID as String: identifier] as CFDictionary
        return TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]
            ?? []
    }

    private static func flag(_ source: TISInputSource, _ key: CFString) -> Bool {
        guard let value = TISGetInputSourceProperty(source, key) else { return false }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(value).takeUnretainedValue())
    }

    /// What Launch Services knows, and whatever is in the input method folders.
    private static func copies(of app: URL) -> [URL] {
        let files = FileManager.default
        var found = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: identifier)
        for library in files.urls(for: .libraryDirectory, in: [.userDomainMask, .localDomainMask]) {
            let folder = library.appendingPathComponent("Input Methods")
            let bundles =
                (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            found += bundles.filter { Bundle(url: $0)?.bundleIdentifier == identifier }
        }
        var seen: Set = [app.resolvingSymlinksInPath().path]
        return found.filter {
            let path = $0.resolvingSymlinksInPath().path
            return files.fileExists(atPath: path) && !path.contains("/.Trash/")
                && seen.insert(path).inserted
        }
    }

    private static func secureInput() -> SecureInput? {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard let pid = (session?["kCGSSessionSecureInputPID"] as? NSNumber)?.int32Value else {
            return nil
        }
        return SecureInput(
            pid: pid, name: NSRunningApplication(processIdentifier: pid)?.localizedName)
    }

    private static func otherInputApps() -> [String] {
        // Identifiers from the projects' Xcode files (EVKey: its Info.plist).
        // Input method bundles stay running when unused, so are not listed.
        let identifiers: Set = [
            "com.tuyenmai.openkey", "com.lamquangminh.evkey", "org.gonhanh.GoNhanh",
            "com.codetay.XKey", "com.phamhungtien.phtv",
        ]
        // Closed source, no identifier to rely on.
        let names: Set = ["gotiengviet", "unikey"]
        let found = NSWorkspace.shared.runningApplications.compactMap { app -> String? in
            let name = app.localizedName ?? ""
            let known =
                identifiers.contains(app.bundleIdentifier ?? "")
                || names.contains(name.lowercased().replacingOccurrences(of: " ", with: ""))
            return known ? (name.isEmpty ? app.bundleIdentifier : name) : nil
        }
        return Set(found).sorted()
    }

    private static func signatureValid(_ app: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code
        else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures)
        return SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
    }

    // MARK: - Fixing, only when the user asks

    /// Returns a message to show, if there is something to say. Main thread only.
    @discardableResult
    static func perform(_ action: Action) -> String? {
        switch action {
        case .register:
            return register().message
        case .openKeyboardSettings:
            open("com.apple.Keyboard-Settings.extension")
        case .openPrivacySettings:
            open("com.apple.settings.PrivacySecurity.extension")
        case .selectIBKey:
            let selected = inputSources().contains { TISSelectInputSource($0) == noErr }
            if !selected { return "Không chuyển được. Hãy chọn IBKey trong menu bàn phím." }
        case .reveal(let url):
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
        return nil
    }

    private static func open(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:\(pane)")!)
    }

    /// Makes macOS notice the installed bundle and adds it to the input menu.
    static func register() -> (status: Int32, message: String) {
        let status = TISRegisterInputSource(Bundle.main.bundleURL as CFURL)
        guard status == noErr else { return (1, "Không đăng ký được bộ gõ (lỗi \(status))") }
        let sources = inputSources()
        guard !sources.isEmpty else {
            return (1, "macOS chưa nhận bộ gõ. Hãy đăng xuất rồi đăng nhập lại.")
        }
        // macOS may report success and still leave this to the user.
        sources.forEach { TISEnableInputSource($0) }
        if isEnabled(sources) {
            return (0, "IBKey đã được bật. Chọn IBKey trong menu bàn phím để gõ.")
        }
        return (
            0,
            """
            Đã cài IBKey. Còn một bước: mở System Settings > Keyboard > Input Sources > Edit,
            bấm +, chọn Vietnamese > IBKey rồi bấm Add.
            """
        )
    }
}
