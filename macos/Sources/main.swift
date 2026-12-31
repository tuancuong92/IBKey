// SPDX-License-Identifier: GPL-2.0-or-later

import Carbon.HIToolbox
import InputMethodKit

/// Makes macOS notice the installed bundle and adds it to the input menu.
func register() -> Int32 {
    let status = TISRegisterInputSource(Bundle.main.bundleURL as CFURL)
    guard status == noErr else {
        print("Không đăng ký được bộ gõ (lỗi \(status))")
        return 1
    }
    let filter = [kTISPropertyBundleID as String: Bundle.main.bundleIdentifier!] as CFDictionary
    let sources =
        TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] ?? []
    guard !sources.isEmpty else {
        print("macOS chưa nhận bộ gõ. Hãy đăng xuất rồi đăng nhập lại.")
        return 1
    }
    // macOS may report success and still leave this to the user.
    sources.forEach { TISEnableInputSource($0) }
    let enabled = sources.contains { source in
        guard let value = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsEnabled)
        else { return false }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(value).takeUnretainedValue())
    }
    if enabled {
        print("IBKey đã được bật. Chọn IBKey trong menu bàn phím để gõ.")
    } else {
        print(
            """
            Đã cài IBKey. Còn một bước: mở System Settings > Keyboard > Input Sources > Edit,
            bấm +, chọn Vietnamese > IBKey rồi bấm Add.
            """)
    }
    return 0
}

if CommandLine.arguments.contains("--register") {
    exit(register())
}

guard let name = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String,
    let server = IMKServer(name: name, bundleIdentifier: Bundle.main.bundleIdentifier)
else {
    fatalError("Cannot start the input method server")
}
let application = NSApplication.shared
let statusItem = StatusItem()
withExtendedLifetime((server, statusItem)) { application.run() }
