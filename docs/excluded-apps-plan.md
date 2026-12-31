# Kế hoạch: tắt hẳn tiếng Việt trong ứng dụng chỉ định

Trong ứng dụng bị loại trừ, IBKey luôn để phím đi thẳng tới ứng dụng: phím tắt, nhãn
VI/EN và việc nhớ chế độ đều không bật lại được. Khác với chế độ EN đã nhớ, vốn đổi được
bằng phím tắt.

## Dữ liệu (`Settings.swift`)

- Khóa `ExcludedApps`: mảng bundle ID, mặc định rỗng.
- `excludedApps: Set<String>` chỉ đọc, `setExcluded(_:for:)`, `currentAppExcluded`.
  Không nhận bundle ID của chính IBKey. Ghi mảng đã sắp xếp.
- `vietnamese`: đọc ra `false` khi ứng dụng hiện tại bị loại trừ, kể cả khi tắt nhớ chế
  độ; ghi thì bỏ qua, không đổi `Vietnamese` hay `VietnameseByApp`. Bỏ loại trừ thì chế độ
  cũ trở lại.
- `modeDidChange` cũng theo dõi `ExcludedApps`.

## Gõ (`Composer`, `InputController`)

- Từ đang gõ dở được chốt khi ứng dụng vừa bị loại trừ (`applySettings` đã làm việc này).
- `flagsChanged` và `isToggleKey` trả về `false` trong ứng dụng bị loại trừ: không hiện
  bảng VI/EN, và ⌥Z tới được ứng dụng.

## Menu và nhãn (`SettingsMenu`, `StatusItem`, `InputController`)

- Mục "Luôn tắt trong <tên ứng dụng>" có dấu chọn, ngay dưới "Nhớ chế độ theo từng ứng
  dụng", cho ứng dụng hiện tại; ẩn khi không biết ứng dụng.
- Khi bị loại trừ: "Gõ tiếng Việt" mờ đi; nhãn là EN, tooltip nói rõ lý do; bấm trái vào
  nhãn thì mở menu thay vì im lặng.

## Cửa sổ cài đặt (tab VI/EN)

- Nhóm "Luôn tắt tiếng Việt trong", đứng trước danh sách chế độ đã nhớ: icon, tên, nút
  xóa, trạng thái rỗng. Không phụ thuộc "Nhớ chế độ theo từng ứng dụng".
- Nút "Thêm ứng dụng": các ứng dụng đang chạy chưa có trong danh sách, và "Chọn ứng dụng
  khác…" (`NSOpenPanel` chọn được nhiều `.app`).
- Ứng dụng bị loại trừ không hiện trong danh sách chế độ đã nhớ, nhưng dữ liệu vẫn giữ.
- Cả hai danh sách cập nhật khi thay đổi từ menu.

## Nghiệm thu

Test cho dữ liệu, `Composer` và hai danh sách; `./test.sh`, `macos/package.sh`; ảnh chụp
tab. Thử tay: loại trừ một ứng dụng từ menu khi đang gõ dở, bấm ⌃⇧, ⌥Z và nhãn, rồi bỏ
loại trừ.
