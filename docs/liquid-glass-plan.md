# Kế hoạch: cửa sổ cài đặt và bảng VI/EN theo Liquid Glass của macOS 27

Mục tiêu: cửa sổ cài đặt trông như System Settings của macOS 27, vẫn chạy từ macOS 13.
Chỉ đổi cách trình bày; giữ nguyên mọi tùy chọn, câu chữ giải thích và `SettingsModel`.

## Nguyên tắc

- Để hệ thống vẽ kính: sidebar, toolbar và điều khiển chuẩn tự có vật liệu mới khi build
  bằng SDK 27, và tự theo Reduce Transparency, Increase Contrast, sáng/tối và mức kính
  người dùng chọn. Không tự pha màu, độ mờ hay viền.
- Kính chỉ dành cho lớp điều hướng và nút nổi trên nội dung. Không đặt `glassEffect` lên
  từng hàng hay nhóm của `Form`, không làm trong suốt cả cửa sổ: chữ sẽ khó đọc.
- API mới nằm sau `#available(macOS 26.0, *)`. Phần này không cần API riêng của macOS 27.

## 1. Khung cửa sổ (`SettingsWindow.swift`)

- Thay `TabView` bằng `NSSplitViewController`: sidebar 190 pt không thu gọn được
  (`NSSplitViewItem(sidebarWithViewController:)`) và phần nội dung, mỗi bên một
  `NSHostingController`. Chọn AppKit thay vì `NavigationSplitView` để tiêu đề và toolbar
  do `NSWindow` giữ, không phụ thuộc việc SwiftUI nối chúng ra cửa sổ, vốn chỉ có từ
  macOS 14 (`sceneBridgingOptions`).
- `styleMask` thêm `.fullSizeContentView`; `NSToolbar` rỗng, `toolbarStyle = .unified`.
  Cỡ cố định 720 × 540 (nay là 520 × 540).
- `sizingOptions = []` cho cả hai bên: nếu không, cửa sổ phình ra theo nội dung khi mục
  Kiểm tra hiện thông báo.
- Tiêu đề cửa sổ là tên mục đang chọn, đổi theo `navigation.tab`.
- Giữ nguyên lớp `Window` (⌘W, ⌘Q, ⌘C, ⌘A), `show(tab:)`, `collectionBehavior`.

## 2. Sidebar (`SettingsView.swift`, `SettingsModel.swift`)

- `SettingsTab` thêm `CaseIterable`, `title` và `symbol`: Gõ (`keyboard`), VI/EN
  (`character.bubble`), Kiểm tra (`stethoscope`), Giới thiệu (`info.circle`).
- `List(selection:)` kiểu `.sidebar`. Bỏ chọn (nil) thì giữ mục cũ.
- `.defaultAppStorage(settings.defaults)` chuyển sang gốc của phần nội dung.

## 3. Nội dung từng mục (`SettingsView.swift`)

- Gõ, VI/EN: giữ `Form` `.grouped`; bỏ khoảng đệm và khung cỡ của `TabView`.
- Kiểm tra: bỏ `Divider` và `VStack` bao ngoài. Thanh hai nút nằm trong `safeAreaBar`
  từ macOS 26, với `scrollEdgeEffectStyle(.hard)` để chữ cuộn phía sau không lẫn vào
  nút; bản cũ dùng `safeAreaInset` với nền `.bar`. Hai nút này dùng
  `.buttonStyle(.glass)` từ macOS 26. Nút trong từng hàng giữ kiểu thường.
- Giới thiệu: chỉ canh lại theo khung mới.

## 4. Bảng VI/EN cạnh con trỏ (`ModeIndicator.swift`)

- Từ macOS 26 nền là `NSGlassEffectView`, chữ là `contentView` của nó; bản cũ giữ
  `NSVisualEffectView` `.hudWindow`. Cỡ, vị trí và thời gian hiện không đổi.

## 5. CI (`.github/workflows`)

Kiểu dáng phụ thuộc SDK lúc build. `macos-26` mặc định dùng Xcode 26.6, nên `.pkg` phát
hành sẽ không giống bản build bằng Xcode 27 trên máy. Đổi cả `test.yml` lẫn `release.yml`
sang `runs-on: xcode-27` (macOS 27, mặc định Xcode 27.1), và cho bước build in
`xcrun --show-sdk-version`.
`release.yml` dừng nếu SDK cũ hơn 27.

## Ngoài phạm vi

Menu, icon ứng dụng.

## Nghiệm thu

- Test: mỗi `SettingsTab` có tên riêng và ký hiệu tồn tại trên hệ thống. `./test.sh`,
  `macos/package.sh`.
- Ảnh chụp bốn mục, sáng và tối, cửa sổ đang chọn và không chọn; thêm Reduce Transparency
  và Increase Contrast.
- Thử tay: phím mũi tên trong sidebar, VoiceOver, ⌘W/⌘Q chỉ đóng cửa sổ, mở thẳng mục
  Kiểm tra từ menu, "Chọn ứng dụng khác…", danh sách ứng dụng dài.
- Bảng VI/EN trên nền sáng và nền tối.
- macOS 13 (máy hoặc máy ảo): sidebar, tiêu đề, thanh nút của mục Kiểm tra, bảng VI/EN.
- Cập nhật dòng `SettingsWindow.swift`, `SettingsView.swift` trong `CLAUDE.md`.
