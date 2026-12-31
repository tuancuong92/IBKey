# IBKey

Bộ gõ tiếng Việt cho macOS (Apple silicon, macOS 13 trở lên). Hỗ trợ Telex và
Simple Telex, dùng InputMethodKit nên không cần quyền Accessibility.

## Cài đặt

Cần Xcode và Rust.

```sh
macos/install.sh
```

Lần đầu, mở System Settings > Keyboard > Input Sources > Edit, bấm +, chọn
Vietnamese > IBKey. Bản build chỉ được ký cho máy này; đặt biến
`CODESIGN_IDENTITY` để dùng chứng chỉ riêng.

Để gỡ, xóa IBKey khỏi Input Sources rồi xóa `~/Library/Input Methods/IBKey.app`.

## Sử dụng

- **Ctrl+Shift** hoặc bấm nhãn **VI/EN** trên menu bar để chuyển chế độ.
- Mỗi ứng dụng nhớ chế độ riêng, bắt đầu bằng VI.
- Bấm phải vào nhãn để chọn Telex/Simple Telex, kiểu bỏ dấu (òa/oà) và bật tắt
  kiểm tra âm tiết.

Simple Telex: `w` chỉ thêm dấu móc hoặc dấu trăng, `[ ] { }` là ký tự thường.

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
