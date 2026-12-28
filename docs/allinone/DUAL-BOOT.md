# Dual-boot iPadOS + Android/HyperOS — UKE All-in-One

Mục tiêu: cài iPadOS 27 lên Pad 7 mà **không mất Android/HyperOS**, luôn quay lại Android được
khi iPadOS boot hỏng. Chỉ xoá Android sau khi mọi bài test iPadOS đều đạt.

## 1. Bố cục

| Thành phần | Vị trí | Ghi chú |
|---|---|---|
| Android/HyperOS boot | slot A: `boot_a`, `vendor_boot_a` | Không ghi trong lúc cài iPadOS |
| iPadOS boot | slot B: `boot_b`, `vendor_boot_b` | `fastboot set_active b` để boot iPadOS |
| Android data | `userdata` (đã co lại) | Giữ nguyên dữ liệu; `metadata` không đổi |
| iPadOS root/Data | `unixnu` | Tách từ cuối `userdata` bằng `scripts/dual_sys` của core |

GPT gốc của máy (`256 GB`, userdata `225 GiB`) đọc từ board: `0x2d3000..0x3b147fa` (4096 B LBA).
Với split mặc định **64 GiB**:

| Partition | LBA | Dung lượng |
|---|---|---|
| Android `userdata` | `0x2d3000..0x2b146ff` | ~161 GiB |
| `unixnu` | `0x2b14700..0x3b146ff` | 64 GiB |
| đuôi trống | `0x3b14700..0x3b147fa` | 251 block (~1 MiB) |

`boards/ipados/board.toml [userdata]` đã đặt `partition = "unixnu"` cùng LBA trên. Khi chạy
`partition.py plan/apply`, **đối chiếu LBA thật** trong `plan.json`; nếu khác, cập nhật lại
`[userdata]` (dùng `scripts/dual-boot.sh geometry --plan ...`) trước khi build payload/root image.
Lúc boot, kernel đọc thẳng GPT nên chỉ cần tên `unixnu`; `drivers/ShengUfs/RootLayout.h` ưu tiên
`unixnu` và tự lùi về `userdata` nếu ảnh single-boot không có `unixnu`.

## 2. Trước khi đụng máy

1. Backup GPT, 4 partition boot và `userdata`/`metadata` theo [`RECOVERY.md`](RECOVERY.md).
2. Cài `adb` + `fastboot` (Android platform-tools); bật gỡ lỗi USB.
3. TWRP cho `uke` có root ADB và giải mã `/data` được. Từ Android: `adb reboot recovery`.
4. Kiểm tra nhanh: `scripts/dual-boot.sh status`; trong TWRP `scripts/dual-boot.sh inspect`.

## 3. Bật GPU native (NativeMetal V2) và build ảnh

`boards/ipados/board.toml` đã chọn `sheng-gpu-metal=2` (NativeMetal V2 `0dadc81`,
`NativeAdrenoMetalV2Device`). Bundle build sẵn nằm ở
`repos/UniXNU/out/uke-pad7-20261228/gpu-ipad/` (`NativeAdrenoMetalV2.bundle`, `trust.json`,
`NativeAdrenoShaderCacheWorker`). Fallback khẩn cấp nếu V2 lỗi: đổi lại `sheng-gpu-metal=1` để
dùng AdrenoMetal cũ.

Kernel iPadOS đã build lại cho dual-boot (`unixnu` ưu tiên, `userdata` fallback):
`repos/UniXNU/out/uke-pad7-20261228-dualboot/kernel.macho` — 100,466,688 B, SHA-256
`4f44b15f6e057100739280329fee89027d1811c03c89d643628c90cf7141b623` (kèm `gpu-ipad/`, `iauth/`).

Đóng bundle V2 vào runtime (cần runtime gốc có `gpuaddon.bin` + `owner-trust.bundle`):

```sh
python3 scripts/package-uke-native-metal.py \
  --core ../UniXNU \
  --build ../UniXNU/out/uke-pad7-20261228/gpu-ipad \
  --base /path/to/base-runtime \
  --output build/ipados-runtime
scripts/check-uke-native-metal-image.py ...   # kiểm tra sau khi có đủ release image
```

Sau đó build ảnh bằng pipeline thường (`tools/uke.sh build ipados payload` / `bootimg`; hoặc
`../UniXNU/unixnu build userdata`, `build payload`, `bootimg`) với runtime vừa gói, Data seed và
trust cache. `unixnu build userdata` in ra `flash_command` dạng
`fastboot flash unixnu ...` vì board đã đặt `[userdata] partition = "unixnu"`.

Kiểm tra trước khi flash: `boot.img`/`vendor_boot.img` cùng một build, `vendor_boot.img` < 96 MiB,
root image bắt đầu bằng `SHNGROOT`, và log/args có `sheng-gpu-metal=2`.

## 4. Tách `unixnu` trong TWRP (giữ Android)

```sh
scripts/dual-boot.sh helper                 # tạo build/dual-boot/f2fs-shrink (static aarch64)
adb reboot recovery                          # vào TWRP, giải mã & mount /data
scripts/dual-boot.sh inspect                 # xem layout thật + kiểm tra môi trường
scripts/dual-boot.sh plan --size-gib 64      # -> build/dual-boot/plan/ (chỉ đọc)
```

Xem kỹ output: `userdata` phải là partition cuối, còn trống entry GPT, F2FS đủ chỗ. Nếu LBA khác
bảng trên, cập nhật `boards/ipados/board.toml` theo `scripts/dual-boot.sh geometry --plan
build/dual-boot/plan/plan.json`. Khi đã chắc chắn:

```sh
scripts/dual-boot.sh apply --size-gib 64     # gõ đúng câu xác nhận in ra
# GPT readback xong, restart TWRP để refresh partition table + mapping:
adb reboot recovery
# giải mã /data trong TWRP lần nữa, rồi:
scripts/dual-boot.sh verify --plan build/dual-boot/applied/plan.json
adb reboot system                            # thử boot Android trước khi flash iPadOS
```

Nếu `apply` lỗi giữa chừng: giữ nguyên `build/dual-boot/applied/`, đọc `apply.log` và bảng
[Interrupted operations](../../../UniXNU/docs/porting/dual-system-partition.md#interrupted-operations).

## 5. Flash iPadOS vào slot B + `unixnu`

Máy vào fastboot (từ Android/TWRP: `adb reboot bootloader`, hoặc giữ **Power + Volume Down**):

```sh
scripts/dual-boot.sh flash --images build/dual-boot/images --reboot
```

`flash` chỉ ghi:

1. `fastboot flash boot_b <boot.img>`
2. `fastboot flash vendor_boot_b <vendor_boot.img>`
3. `fastboot flash unixnu <userdata-root.img>`
4. `fastboot set_active b`

Nó **không** ghi `boot_a`, `vendor_boot_a`, `userdata` hay `metadata`. Trước khi ghi, script kiểm
tra product `uke`, kích thước từng partition và magic `SHNGROOT`.

## 6. Test iPadOS và đường lui

Boot iPadOS: `scripts/dual-boot.sh ipados` (hoặc `fastboot set_active b && fastboot reboot`).
Nếu iPadOS không lên UI / panic / treo:

```sh
# Tắt nguồn, giữ Power + Volume Down để vào fastboot, rồi:
scripts/dual-boot.sh android     # = fastboot set_active a && fastboot reboot
```

Android dùng lại đúng `boot_a`/`vendor_boot_a` cũ và `userdata` đã shrink nhưng còn nguyên dữ
liệu. Không cần TWRP để quay lại Android.

Checklist trước khi tuyên bố đạt (ghi log/ảnh + ngày giờ):

- [ ] Boot sạch nhiều lần (cold boot, reboot) vào SpringBoard.
- [ ] GPU native: log có Metal `NativeAdrenoMetalV2`, không rơi về AdrenoMetal; UI/icon/widget,
      Safari, video, app Flutter/WeChat không crash; Geekbench 6 Metal/CPU.
- [ ] Cảm ứng, bút Focus Pen, bàn phím cover/touchpad, xoay màn hình.
- [ ] Wi-Fi/BT, âm thanh/mic, pin/sạc, sleep/wake.
- [ ] USB/DP, camera/ảnh, App Store/iAuth (khi có runtime).
- [ ] `scripts/dual-boot.sh android` vẫn boot lại Android bình thường và dữ liệu còn đủ.
- [ ] Log vòng lưu ở 32 MiB cuối **`unixnu`** (không phải `userdata`): đọc trong TWRP
      `dd if=/dev/block/by-name/unixnu ... skip=$((size_blocks - 8192))`.

## 7. Chỉ xoá Android sau khi test xong

Chưa chạy bước này tự động; chỉ làm khi user xác nhận toàn bộ checklist §6 đạt và đã backup.

- **Cách nhẹ (giữ dual-boot GPT):** trong TWRP/Android, xoá dữ liệu/partition Android
  (`metadata`, `userdata`, `super`, ...) nhưng `unixnu` vẫn chỉ 64 GiB. Không khuyến nghị nếu
  muốn dùng hết dung lượng.
- **Cách sạch (iPadOS single-boot, dùng lại toàn bộ 225 GiB):**
  1. Trong fastboot khôi phục GPT gốc từ bundle `apply` (`gpt-primary.before`,
     `gpt-backup.before`) hoặc dùng `sgdisk` restore; reboot recovery kiểm tra lại
     `userdata` = `0x2d3000..0x3b147fa`.
  2. Đổi `boards/ipados/board.toml [userdata]` về `partition = "userdata"`,
     `first_lba = 0x2d3000`, `last_lba = 0x3b147fa` (hoặc bỏ `partition`), build root image +
     payload/Data và flash `userdata` + cặp boot/vendor_boot.
  3. Xoá/fomat vùng Android cũ; giữ backup gốc để cứu hộ.

Cho tới lúc đó, **không** chạy `fastboot flash boot_a`, `fastboot flash userdata`,
`fastboot -w` hay `fastboot erase userdata` trong quy trình iPadOS dual-boot.
