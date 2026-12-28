# iAuth trên iPadOS 27.0.1

iAuth cho phép đăng nhập Apple Account, iCloud và App Store. Mã nguồn ở `RuriMeiko/iauth`, nhánh
`ruri/uke`, thư mục `uke/`. Trạng thái: build được, **chưa chạy trên máy**.

## Các phần

| Phần | Vị trí trong addon | Vai trò |
|---|---|---|
| `libiauth_compat.dylib` | `iauth/lib` → `/usr/lib` | Hook trong 25 tiến trình tài khoản và App Store |
| `idroid-anisetted` | `iauth/libexec` → `/usr/libexec` | Dịch vụ ký đăng nhập, cổng 6969 |
| `idroid-nacd` | như trên | Dịch vụ xác nhận iCloud, cổng 19836 |
| `idroid-fairplayd` | như trên | Giải mã app App Store, cổng 6968 |
| `iAuth.ipa` | cài qua AppSync | Nhập file quyền FairPlay |

`patches/xnu-12377/uke-iauth.patch` gắn hai thư mục và chèn thư viện. Chỉ chèn khi cả hai thư mục
đều gắn được; `iauth=0` trong kernel args tắt toàn bộ. Log boot: `UKE IAUTH: lib=5/0 daemons=5/0`.

## Khác với iDroid

- iPadOS không có `/bin/sh` (ảnh 24A446 chỉ có `/bin/df` và `/bin/ps`), nên job launchd gọi thẳng
  dịch vụ và dịch vụ tự tạo `/var/jb`.
- Không có ElleKit. Thư viện được chèn lúc exec nên dùng `__interpose` của dyld.
- `installd` không bị chèn vì AppSync đã thay phần kiểm chữ ký ở đó.
- CSID trong patch đọc từ chữ ký thật của ảnh 24A446.
- Ba hàm đổi tên ở 24A446 đã có hook riêng: `ak_addDeviceSerialNumberHeader`,
  `ACDKeychainManager _setItem:…`, `ams_addCookiesForAccount:…excludeAccountIdentifierCookies:`.
  Lớp `BRAccountNotificationPlugin` (iCloud Drive) không thấy trong shared cache, chưa xác minh.

## Build

```sh
# macOS có Xcode, cần cmake, ninja, pkg-config
./uke/build-uke.sh                      # trong repo iauth, ra out/uke
# Linux
python3 scripts/build-iauth-runtime.py --stage OUT_UKE --addon gpuaddon.bin \
  --trust owner-trust.bundle --output DIR
```

Sau đó thêm `DIR/daemons` vào launchd cache bằng `scripts/build-icon-service-cache.py --daemons`.

## Giới hạn

App tải từ App Store đều mã hóa FairPlay. Muốn mở được phải nhập file `.fpauth` lấy từ máy Mac
Apple Silicon đăng nhập cùng Apple Account và đã cài ít nhất một app iPhone/iPad. Không có file này
thì đăng nhập, tìm và tải vẫn dùng, nhưng app mã hóa không chạy.

## Cần đo trên máy

- [ ] Log boot có `UKE IAUTH: lib=5/0 daemons=5/0`, ba dịch vụ không khởi động lại liên tục
- [ ] Đăng nhập và mã 2FA
- [ ] App Store: tìm, tải, mở app sau khi nhập `.fpauth`
- [ ] Đăng xuất
