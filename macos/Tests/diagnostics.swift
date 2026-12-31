// SPDX-License-Identifier: GPL-2.0-or-later

// Judges made-up facts, never reads or changes the system. See test.sh.

import Foundation

@main
enum DiagnosticsTests {
    typealias Finding = Diagnostics.Finding

    static var failures = 0

    static func check<T: Equatable>(_ actual: T, _ expected: T, line: Int = #line) {
        if actual != expected {
            failures += 1
            print("line \(line): \(actual), expected \(expected)")
        }
    }

    static let home = URL(fileURLWithPath: "/Users/someone")
    static let good = Diagnostics.Facts(
        version: "1.0", system: "13.0.0", architecture: "arm64",
        app: home.appendingPathComponent("Library/Input Methods/IBKey.app"), home: home,
        copies: [], registered: true, enabled: true, selected: true, secureInput: nil,
        otherInputApps: [], signatureValid: true, quarantined: false)

    static func judge(_ change: (inout Diagnostics.Facts) -> Void) -> [String: Finding] {
        var facts = good
        change(&facts)
        return Dictionary(uniqueKeysWithValues: Diagnostics.evaluate(facts).map { ($0.id, $0) })
    }

    static func main() {
        do {  // Nothing wrong
            let all = judge { _ in }
            check(all.count, 10)
            check(all.values.allSatisfy { $0.severity == .ok && $0.action == nil }, true)
            check(all["permissions"] != nil, true)
        }
        do {  // Location
            let system = judge {
                $0.app = URL(fileURLWithPath: "/Library/Input Methods/IBKey.app")
            }
            check(system["location"]?.severity, .ok)
            let app = home.appendingPathComponent("Downloads/IBKey.app")
            let wrong = judge { $0.app = app }["location"]
            check(wrong?.severity, .error)
            check(wrong?.action, .reveal(app))
        }
        do {  // Another copy
            let copy = home.appendingPathComponent("Desktop/IBKey.app")
            let found = judge { $0.copies = [copy] }["copies"]
            check(found?.severity, .warning)
            check(found?.action, .reveal(copy))
        }
        do {  // Not registered hides what follows from it
            let all = judge { ($0.registered, $0.enabled, $0.selected) = (false, false, false) }
            check(all["registered"]?.severity, .error)
            check(all["registered"]?.action, .register)
            check(all["enabled"], nil)
            check(all["selected"], nil)
        }
        do {  // A misplaced copy is not offered for registration
            let all = judge {
                $0.registered = false
                $0.app = home.appendingPathComponent("IBKey.app")
            }
            check(all["registered"]?.action, nil)
        }
        do {  // Not enabled
            let all = judge { ($0.enabled, $0.selected) = (false, false) }
            check(all["enabled"]?.severity, .error)
            check(all["enabled"]?.action, .openKeyboardSettings)
            check(all["selected"], nil)
        }
        do {  // Not selected
            let found = judge { $0.selected = false }["selected"]
            check(found?.severity, .info)
            check(found?.action, .selectIBKey)
        }
        do {  // Secure input, with and without a name
            let named = judge { $0.secureInput = .init(pid: 1, name: "Terminal") }["secureInput"]
            check(named?.severity, .warning)
            check(named?.title.hasPrefix("Terminal "), true)
            let unnamed = judge { $0.secureInput = .init(pid: 1, name: nil) }["secureInput"]
            check(unnamed?.severity, .warning)
            check(unnamed?.title.hasPrefix("Một ứng dụng "), true)
        }
        do {  // Other input apps
            let found = judge { $0.otherInputApps = ["EVKey", "OpenKey"] }["otherInputApps"]
            check(found?.severity, .warning)
            check(found?.title.hasSuffix("EVKey, OpenKey"), true)
        }
        check(judge { $0.signatureValid = false }["signature"]?.severity, .error)
        do {  // Quarantine
            let found = judge { $0.quarantined = true }["quarantine"]
            check(found?.severity, .warning)
            check(found?.action, .openPrivacySettings)
        }
        do {  // The report names no user
            var facts = good
            facts.app = home.appendingPathComponent("someone/IBKey.app")
            facts.copies = [good.app]
            let report = Diagnostics.report(facts)
            check(report.contains("someone"), false)
            check(report.hasPrefix("IBKey 1.0\nmacOS 13.0.0, arm64\n"), true)
            check(report.contains("[Lỗi] "), true)
        }

        print(failures == 0 ? "ok" : "\(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }
}
