# Kế hoạch: cửa sổ cài đặt, chẩn đoán, đóng gói

Đã chốt: hỗ trợ macOS 13 trở lên trên Apple silicon và Intel (universal);
phát hành `.pkg` cài cho người dùng hiện tại, ký ad-hoc, chấp nhận cảnh báo
Gatekeeper; cửa sổ SwiftUI chạy trong chính tiến trình IBKey.

| Task | Nội dung | Phụ thuộc | File sở hữu |
|---|---|---|---|
| A | Cài đặt, phím tắt, gạch chân | – | `Settings`, `Composer`, `InputController`, `SettingsMenu`, `StatusItem`, `Tests/main.swift` |
| B | Universal, `.pkg`, CI | – | `*.sh`, `.github/`, `macos/Installer/` |
| C | Chẩn đoán, `--check` | – | `Diagnostics.swift`, `main.swift`, `Tests/diagnostics.swift`, dòng danh sách file trong `macos/test.sh` |
| D | Cửa sổ SwiftUI, menu, README, CLAUDE.md | A, C | `SettingsView`, `SettingsWindow` và phần nối |

Không task nào được cài đè IBKey đang dùng (`install.sh`, mở `.pkg`), đổi nguồn
nhập của máy, hay push.

## A. Cài đặt và gõ

- `Settings.Key`: hằng chuỗi cho mọi khóa `UserDefaults`; giữ nguyên tên khóa cũ.
- `freeMarking` (khóa `FreeMarking`, mặc định từ `ibk_default_config()`), đưa vào
  `config` và vào phép so sánh trong `Composer.applySettings`.
- `underline` (khóa `Underline`, mặc định bật). Khi tắt, `ClientTarget.mark` vẫn gửi
  `NSAttributedString` nhưng bỏ hẳn `.underlineStyle` và `.underlineColor`. Riêng ứng
  dụng dùng Chromium (nhận ra qua bundle, `Chromium.swift`) tự gạch chân khi thiếu
  thuộc tính hoặc khi màu trong suốt hoàn toàn, nên nhận `.underlineStyle = 1` với màu
  gần trong suốt. Không gửi màu này cho ứng dụng khác: WebKit sẽ vẽ nó thành màu đen.
- `enum ToggleShortcut: String, CaseIterable { controlShift, optionZ, none }`,
  `Settings.toggleShortcut` (khóa `ToggleShortcut`, mặc định `controlShift`, giá trị lạ
  cũng là `controlShift`). Có `symbol`: `⌃⇧`, `⌥Z`, nil. Menu hiện đúng ký hiệu.
- `Composer.flagsChanged` chỉ báo chuyển khi chọn `controlShift`.
  `Composer.isToggleKey(_:)` nhận `kVK_ANSI_Z` với đúng một phím bổ trợ Option (Caps Lock
  không tính) khi chọn `optionZ`. `InputController` gọi nó sau kiểm tra Secure Input và
  trước `keyDown`, ở cả VI lẫn EN; phím lặp thì nuốt nhưng không chuyển.
- `appModes: [String: Bool]` chỉ đọc, `setMode(_:for:)`, `removeMode(for:)`.
- `activate(app:)`: đặt `currentApp`, bỏ qua bundle ID của chính IBKey. Dùng ở
  `StatusItem.appActivated` và `InputController.useMode`. Bundle ID của mình truyền qua
  `init` với giá trị mặc định để test được.

## B. Đóng gói

- `common.sh`: `compile` cho kiến trúc của máy (test chạy được trên máy Intel);
  `build.sh` tạo bản universal bằng `lipo`. `swift-smoke.sh` cũng theo kiến trúc máy.
  Báo lỗi rõ ràng nếu thiếu Rust target.
- `macos/package.sh` tạo `macos/build/IBKey-<phiên bản>.pkg` (phiên bản lấy từ
  Info.plist) và file `.sha256`. Chỉ miền `enable_currentUserHome`, đích
  `~/Library/Input Methods`, `BundleIsRelocatable` là false (nếu không Installer có thể
  ghi vào bản IBKey khác), `hostArchitectures` cả hai, tối thiểu macOS 13.
- Script cài: dừng IBKey đang chạy của người dùng, thay bản cũ, chạy `--register`.
  Đăng ký thất bại không được làm hỏng việc cài.
- `.github/workflows`: chạy test khi push và pull request; khi có tag `v*`, kiểm tra
  tag khớp phiên bản, build, tạo release kèm `.pkg` và `.sha256`. Quyền tối thiểu.

## C. Chẩn đoán

- `Diagnostics.Facts` (dữ liệu thuần), `Diagnostics.collect() -> Facts` (đọc hệ thống,
  chỉ đọc), `Diagnostics.evaluate(_:) -> [Finding]` (hàm thuần, có test từng trường hợp).
- `Finding`: `id`, `severity` (`ok`, `info`, `warning`, `error`), `title`, `detail` (cách
  sửa), `action: Action?`. `Diagnostics.perform(_:)` chạy khi người dùng bấm.
- Kiểm tra: vị trí app và bản trùng; đã đăng ký; đã bật; đang được chọn; Secure Input và
  tên ứng dụng chịu trách nhiệm (`CGSessionCopyCurrentDictionary`,
  `kCGSSessionSecureInputPID`); bộ gõ tiếng Việt khác đang chạy; chữ ký; quarantine.
  Luôn có mục "không cần quyền Accessibility hay Input Monitoring".
- `Action`: `register`, `openKeyboardSettings`
  (`x-apple.systempreferences:com.apple.Keyboard-Settings.extension`),
  `openPrivacySettings`, `selectIBKey`, `reveal(URL)`; mỗi cái có `title`.
- `report(_:) -> String`: phiên bản IBKey, macOS, kiến trúc và kết quả; không có đường
  dẫn chứa tên người dùng, không có danh sách ứng dụng đã nhớ.
- `IBKey --check` in báo cáo, thoát 1 nếu có `error`.

## D. Giao diện

- Bốn tab: Gõ, VI/EN, Kiểm tra, Giới thiệu. Dùng `@AppStorage` với `Settings.Key` cho
  tùy chọn đơn. Danh sách ứng dụng có observer riêng, không gán `modeDidChange` (thuộc
  về `StatusItem`); hiện tên, icon, VI/EN, xóa; app đã gỡ thì hiện bundle ID.
- Một cửa sổ `NSWindow` + `NSHostingController`; mở lại thì đưa lên trước, ở Space hiện
  tại. ⌘W và ⌘Q chỉ đóng cửa sổ, không tắt bộ gõ.
- Mục "Cài đặt…" trong cả hai menu. Mở lại IBKey.app thì mở cửa sổ; khởi động khi chưa
  được bật thì mở thẳng tab Kiểm tra.
- Chỉ dùng API có ở macOS 13.

## Nghiệm thu

`./test.sh`, `macos/build.sh`, `macos/package.sh`. Thử tay: Ventura, máy Intel, macOS
27; gạch chân ở Safari, Chrome, Firefox, Terminal; cài `.pkg` tải từ mạng.
