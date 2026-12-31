# IBKey

Bộ gõ tiếng Việt cho macOS 13 trở lên, chạy trên máy Intel và Apple silicon. Hỗ
trợ Telex và Simple Telex, dùng InputMethodKit nên không cần quyền
Accessibility hay Input Monitoring.

## Cài đặt

1. Tải `IBKey-<phiên bản>.pkg` từ
   [trang Releases](https://github.com/tuancuong92/IBKey/releases) rồi mở tệp.
2. Bộ cài chưa được Apple công chứng nên macOS chặn lần mở đầu. Vào System
   Settings > Privacy & Security, kéo xuống, bấm **Open Anyway** rồi làm tiếp.
3. IBKey được cài cho người dùng hiện tại, vào `~/Library/Input Methods`.
4. Bật bộ gõ: System Settings > Keyboard > Input Sources > Edit, bấm +, chọn
   Vietnamese > IBKey rồi bấm Add. Nếu IBKey chưa được bật, cửa sổ cài đặt tự
   mở ở tab Kiểm tra để hướng dẫn.

Để gỡ, xóa IBKey khỏi Input Sources rồi xóa `~/Library/Input Methods/IBKey.app`.

## Sử dụng

- Bấm **Ctrl+Shift** hoặc bấm nhãn **VI/EN** trên menu bar để chuyển chế độ.
  Có thể đổi phím tắt thành **⌥Z** hoặc không dùng. Phím tắt chỉ hoạt động khi
  đang chọn IBKey và con trỏ ở trong ô nhập chữ. Khi dùng ⌥Z, ứng dụng không
  còn nhận được phím này (ví dụ bật tắt word wrap trong VS Code).
- Mỗi ứng dụng nhớ chế độ riêng, bắt đầu bằng VI.
- Muốn tắt hẳn tiếng Việt trong một ứng dụng (terminal, game…), chọn **Luôn tắt
  trong …** trong menu, hoặc thêm ở tab VI/EN. Ứng dụng đó nhận mọi phím như
  khi không có bộ gõ; phím tắt và nhãn VI/EN không bật lại được (bấm nhãn sẽ mở
  menu). Bỏ loại trừ thì chế độ cũ trở lại.
- Bấm phải vào nhãn, hoặc mở menu bàn phím, để đổi nhanh kiểu gõ, kiểu bỏ dấu
  (òa/oà) và kiểm tra âm tiết.

Simple Telex: `w` chỉ thêm dấu móc hoặc dấu trăng, `[ ] { }` là ký tự thường.

### Cửa sổ cài đặt

Chọn **Cài đặt…** trong một trong hai menu trên, hoặc mở lại `IBKey.app`.

| Tab | Nội dung |
|---|---|
| Gõ | Kiểu gõ, vị trí dấu, bỏ dấu tự do, kiểm tra âm tiết |
| VI/EN | Phím tắt, nhớ chế độ theo ứng dụng, các ứng dụng luôn tắt và đã nhớ |
| Kiểm tra | Tìm nguyên nhân khi không gõ được và nút sửa |
| Giới thiệu | Phiên bản, giấy phép |

### Khi không gõ được

Tab **Kiểm tra** cho biết IBKey đã được cài và bật đúng chưa, có ứng dụng nào
đang chặn bàn phím (Secure Input) hay bộ gõ khác đang chạy không. **Sao chép
báo cáo** để gửi kèm khi báo lỗi. Cũng có thể chạy trong Terminal:

```sh
~/Library/Input\ Methods/IBKey.app/Contents/MacOS/IBKey --check
```

Lệnh thoát với mã 1 nếu có lỗi.

## Build từ mã nguồn

Cần Xcode và Rust với cả hai target:

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
macos/install.sh    # build rồi cài vào ~/Library/Input Methods
macos/package.sh    # tạo macos/build/IBKey-<phiên bản>.pkg và .sha256
```

Bản build chỉ được ký cho máy này; đặt biến `CODESIGN_IDENTITY` để dùng chứng
chỉ riêng.

Để phát hành, sửa phiên bản trong `macos/Resources/Info.plist` rồi đẩy tag
`v<phiên bản>`; GitHub Actions sẽ test, build và tạo release kèm `.pkg`.

## Cấu trúc

| Thư mục | Nội dung |
|---|---|
| `core/ibkey-core` | Engine và quản lý từ đang gõ (Rust, không phụ thuộc thư viện ngoài) |
| `core/ibkey-ffi` | Giao diện C cho Swift, xem `include/ibkey.h` |
| `macos` | Ứng dụng bộ gõ (Swift) |

```sh
./test.sh                                              # mọi bài test
cd core && cargo run --example type -- "tieengs Vieetj"   # thử nhanh engine
```

`tests/behaviour.rs` giữ hành vi của engine đúng như UniKey. Khi cố ý thay đổi
cách gõ, thêm ví dụ vào `tests/typing.rs` rồi cập nhật mã băm.

Hạn chế đã biết: khi bật kiểm tra âm tiết, vần *oóc*, *oòng* (soóc) không bỏ
dấu được.

## Giấy phép

GPL-2.0-or-later, xem `LICENSE` và `NOTICE`.
