# Recovery — UKE All-in-One (Xiaomi Pad 7 / POCO Pad X1, `uke`)

Runbook backup/restore cho thiết bị đã unlock bootloader, dùng chung cho cả hai profile
`ipados` (iPadOS 27.0.1 / 24A446) và `macos` (macOS 27.3 / 26C5035r). Mục tiêu: luôn quay lại
được Android/HyperOS stock và không mất `userdata` ngoài ý muốn.

> **Nguyên tắc vàng**
> - Flash **cặp** `boot.img` (UEFI) + `vendor_boot.img` (payload) lấy từ **cùng một build**.
> - Ghi vào **cả hai slot** `boot_a`/`boot_b` và `vendor_boot_a`/`vendor_boot_b`, rồi
>   `fastboot set_active a`.
> - **Không wipe `userdata`** (`fastboot -w`, `fastboot erase userdata`, `fastboot flash userdata`)
>   trừ khi cố ý cài/khôi phục userdata mới. Log vòng `UkeLastLog` (32 MiB cuối) và Data volume
>   nằm trong `userdata`; flash 4 partition không đụng tới chúng.
> - Trước mỗi lần flash: kiểm tra hash, kích thước partition, slot hiện tại và backup.
>
> - Dual-boot giữ Android: xem [`DUAL-BOOT.md`](DUAL-BOOT.md) — Android ở slot A + `userdata`,
>   iPadOS ở slot B + `unixnu`; rollback bằng `fastboot set_active a` / `scripts/dual-boot.sh android`.

## 1. Chuẩn bị

- `fastboot`/`adb` (Android platform-tools), `sha256sum`/`shasum`.
- TWRP cho `uke` (để đọc/ghi partition và đọc log; TWRP chỉ khởi động được khi
  `boot` + `vendor_boot` là ảnh stock hoặc TWRP tương ứng).
- Dung lượng trống ≥ kích thước `userdata` nếu backup toàn bộ (bản 256 GB → ~225 GiB thực tế;
  đọc `blockdev --getsz` để biết chính xác). Có thể backup tối thiểu GPT + 4 partition boot.
- Bộ Fastboot ROM HyperOS chính thức cho `uke` (đúng bản Global/China) làm đường lùi cuối cùng.
- Thư mục backup ngoài repo, ví dụ `~/uke-backup/$(date +%Y%m%d)/`.

## 2. Backup GPT / partition / userdata

### 2.1 Ghi nhận thông tin thiết bị (trước khi đụng gì)

```sh
mkdir -p ~/uke-backup/pre
fastboot devices
fastboot getvar all > ~/uke-backup/pre/fastboot-getvar.txt 2>&1 || true
```

Trong TWRP (hoặc Android có root):

```sh
adb devices
adb shell 'cat /proc/partitions' > ~/uke-backup/pre/partitions.txt
adb shell 'ls -l /dev/block/by-name/' > ~/uke-backup/pre/by-name.txt
adb shell 'blockdev --getsz /dev/block/by-name/userdata'   # 512B sectors, ghi lại
adb shell 'blockdev --getsz /dev/block/sda'                # tổng sector của LUN 0
```

Đối chiếu `fastboot getvar partition-size:boot_a`, `vendor_boot_a`, `userdata` với layout thật
của máy (trên `uke` `boot_a/b` và `vendor_boot_a/b` là 96 MiB = `0x6000000`).

### 2.2 Backup GPT

Cách ưu tiên (nếu TWRP có `sgdisk`):

```sh
adb shell 'sgdisk --backup=/tmp/uke-gpt.bin /dev/block/sda && sgdisk -v /dev/block/sda'
adb pull /tmp/uke-gpt.bin ~/uke-backup/pre/uke-gpt.bin
```

Trong Android gốc, chạy `python3 scripts/uke-backup.py` để xem model, slot và trạng thái
khóa theo Android. Đối chiếu với fastboot trước khi thao tác. Để sao lưu cấu hình, dùng
TWRP tương thích có ADB root. Chạy từ thư mục UniXNU-uke, lưu ngoài repo trên ổ riêng tư.

```sh
dest="$HOME/uke-backup/$(date +%Y%m%d-%H%M%S)"
python3 scripts/uke-backup.py --twrp-backup "$dest" &&
  (cd "$dest" && test ! -e INCOMPLETE && sha256sum -c SHA256SUMS)
```

Công cụ đọc kích thước sector thực, kiểm tra CRC và cả hai bảng GPT của LUN chứa
`userdata`, lưu `persist`, hai cặp boot/vendor_boot và một số phân vùng tùy máy.
Đối chiếu `inventory.json` với thiết bị. Chỉ dùng bản sao hoàn tất, không chia sẻ thư mục
này. Bản sao không chứa `userdata` hay `metadata` và không đảm bảo khôi phục khóa DRM
gắn với phần cứng. Không ghi bản dump sang máy khác. Hai file GPT raw không dùng với
`sgdisk --restore`. Lệnh sau chỉ áp dụng cho bản sao tạo bằng `sgdisk --backup`.

Không restore GPT nếu không cần; nếu buộc phải restore, chỉ làm khi đúng `uke`, đúng LUN
(`/dev/block/sda`) và đã kiểm tra file backup:

```sh
adb push ~/uke-backup/pre/uke-gpt.bin /tmp/uke-gpt.bin
adb shell 'sgdisk --restore=/tmp/uke-gpt.bin /dev/block/sda && sgdisk -v /dev/block/sda'
# hoặc ghi lại raw đúng vị trí đầu/cuối bằng dd (seek=...), rồi reboot recovery và kiểm tra by-name
```

### 2.3 Backup 4 partition boot

```sh
mkdir -p ~/uke-backup/boot
for p in boot_a boot_b vendor_boot_a vendor_boot_b; do
  adb shell "dd if=/dev/block/by-name/$p of=/tmp/$p.img bs=4M"
  adb pull "/tmp/$p.img" ~/uke-backup/boot/$p.img
  adb shell "rm -f /tmp/$p.img"
done
(cd ~/uke-backup/boot && sha256sum boot_a.img boot_b.img vendor_boot_a.img vendor_boot_b.img \
  > SHA256SUMS)
```

Cũng nên lưu `boot.img`/`vendor_boot.img` stock tách từ Fastboot ROM HyperOS chính thức để
đối chiếu hash.

### 2.4 Backup userdata

Có thể backup toàn bộ raw (chậm, cần đủ chỗ; nên làm khi máy ở TWRP để tránh ghi dữ liệu):

```sh
mkdir -p ~/uke-backup/userdata
adb exec-out 'dd if=/dev/block/by-name/userdata bs=4M' > ~/uke-backup/userdata/userdata.img
sha256sum ~/uke-backup/userdata/userdata.img > ~/uke-backup/userdata/userdata.img.sha256
```

Hoặc dùng tính năng Backup của TWRP (chọn Data) nếu không cần raw image. Ghi lại
`blockdev --getsz /dev/block/by-name/userdata` cùng ngày backup. Tham khảo cách đọc riêng
32 MiB cuối (vòng log) trong [`docs/RECOVERY-LOG.md`](../RECOVERY-LOG.md).

### 2.5 Manifest

```sh
find ~/uke-backup -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum \
  > ~/uke-backup/SHA256SUMS
```

Cất một bản ngoài máy tính đang dùng. Backup là input riêng tư, **không commit** vào repo.

## 3. Restore stock Android / HyperOS

### 3.1 Cách nhanh, giữ nguyên `userdata` (khuyến nghị khi chỉ muốn về Android)

Vào fastboot (từ TWRP: `adb reboot bootloader`; từ máy tắt: giữ **Power + Volume Down**):

```sh
fastboot devices
fastboot flash boot_a         ~/uke-backup/boot/boot_a.img
fastboot flash vendor_boot_a  ~/uke-backup/boot/vendor_boot_a.img
fastboot flash boot_b         ~/uke-backup/boot/boot_b.img
fastboot flash vendor_boot_b  ~/uke-backup/boot/vendor_boot_b.img
fastboot set_active a
fastboot getvar current-slot          # phải trả về: current-slot: a
fastboot reboot
```

- Nếu trước đó chỉ từng ghi `boot_a`/`vendor_boot_a`, vẫn nên khôi phục cả hai slot để không
  vô tình boot nhầm slot B.
- Sau khi về Android, có thể vào lại TWRP (nếu dùng) bằng `adb reboot recovery`; TWRP cần
  stock `boot`/`vendor_boot` như trên.
- Muốn boot XNU trở lại: flash lại cặp `boot` + `vendor_boot` của bản XNU/twrp tương ứng
  (nhớ `fastboot set_active a`).

### 3.2 Cách sạch bằng Fastboot ROM HyperOS chính thức

Dùng khi cần khôi phục toàn bộ hệ thống/đã hỏng cả boot lẫn userdata hoặc muốn về bản stock
mới nhất:

1. Tải đúng Fastboot ROM `uke` (Xiaomi Pad 7 / POCO Pad X1, đúng region Global/China).
2. Giải nén, kiểm tra có `flash_all*.sh`/`.bat` và `images/`.
3. Đưa máy vào fastboot, chạy **một trong** các script tùy nhu cầu:
   - `flash_all_except_storage` — giữ `userdata` (ưu tiên khi chưa muốn mất dữ liệu).
   - `flash_all` — flash đầy đủ, **xóa sạch dữ liệu**.
   - Tránh `flash_all_lock` nếu muốn giữ bootloader unlock.
4. `fastboot set_active a` (nếu ROM/thiết bị hỗ trợ) rồi `fastboot reboot`.
5. Kiểm tra lại `fastboot getvar current-slot` và để máy boot hoàn tất.

Lưu ý: tên script/file có thể khác nhau giữa các gói ROM; luôn đọc script trước khi chạy.
Nếu chỉ cần lấy `boot.img`/`vendor_boot.img`/`vbmeta` để dự phòng, trích từ `images/` của ROM
và đối chiếu hash với backup TWRP.

## 4. Quy trình flash 4 partition an toàn (fastboot)

Áp dụng cho cả `ipados` và `macos` sau khi build xong. Ví dụ đường dẫn ảnh của bản build:

```sh
IMG=~/projects/unixnu-uke-allinone/repos/UniXNU/out/...
BOOT=$IMG/boot.img
VBOOT=$IMG/vendor_boot.img
```

### 4.1 Kiểm tra trước (pre-flight)

```sh
# 1) Đúng thiết bị, đúng slot, đủ pin (khuyến nghị > 50%)
fastboot devices
fastboot getvar product               # phải là uke
fastboot getvar current-slot
fastboot getvar partition-size:boot_a
fastboot getvar partition-size:vendor_boot_a

# 2) Cặp ảnh cùng build + hash khớp manifest/changelog
ls -l "$BOOT" "$VBOOT"
shasum -a 256 "$BOOT" "$VBOOT"
# boot.img và vendor_boot.img phải <= kích thước partition (uke: 96 MiB = 100663296 B)

# 3) Backup boot/vendor_boot stock vẫn còn và đọc được
ls -l ~/uke-backup/boot/
```

Checklist:

- [ ] `product = uke`, không nhầm thiết bị khác.
- [ ] `boot.img` + `vendor_boot.img` là **cặp** xuất cùng lần build; UEFI/payload không lệch.
- [ ] `vendor_boot.img` < 96 MiB (và `boot.img` <= giới hạn partition).
- [ ] Hash hai ảnh đã ghi lại (kèm vào log flash).
- [ ] Backup `boot_a/b`, `vendor_boot_a/b` nguyên vẹn.
- [ ] Không có ý định wipe `userdata`; nếu đây là lần đầu khởi tạo macOS/root/Data hoặc cần
      nạp lại Data seed/userdata thì mới chuẩn bị thêm bước `userdata` riêng.

### 4.2 Flash

```sh
set -e
fastboot flash boot_a        "$BOOT"
fastboot flash vendor_boot_a "$VBOOT"
fastboot flash boot_b        "$BOOT"
fastboot flash vendor_boot_b "$VBOOT"
fastboot set_active a
fastboot getvar current-slot
fastboot reboot
```

- Mỗi lệnh `flash` phải báo `OKAY`/`Finished`; nếu lỗi (kích thước, USB rớt), dừng ngay và kiểm
  tra lại — đừng flash tiếp partition khác.
- `fastboot set_active a` (hoặc `fastboot --set-active=a`) đặt slot A; không đổi slot giữa
  chừng.
- **Không** chạy `fastboot -w`, `fastboot erase userdata`, `fastboot flash userdata` trong quy
  trình bình thường.

### 4.3 Kiểm tra sau (post-flight)

- `fastboot getvar current-slot` trả `a`; nếu bootloader hỗ trợ, đọc thêm
  `fastboot getvar slot-successful:a`.
- Máy reboot vào UniXNU menu → kernel; nếu chỉ sửa kernel/payload và không đổi userdata, dữ liệu
  cũ vẫn còn.
- Ghi lại serial, thời điểm, slot, hash 2 ảnh, kết quả các lệnh flash (log) vào
  `docs/PROGRESS.md`/release receipt nếu cần đối chiếu sau này.
- Nếu cần đọc log từ userdata (ví dụ boot tới panic screen): xem mục 5.3, không ghi userdata
  bằng host.

## 5. Bootloop / panic recovery

### 5.1 Chẩn đoán nhanh

- Máy không lên UI hoặc kẹt panic/màn đen:
  1. Tắt nguồn (giữ Power ~10 s), rồi giữ **Power + Volume Down** để vào fastboot.
  2. Xác nhận `fastboot devices`; ghi lại `fastboot getvar current-slot`.
- Nhớ rằng kernel XNU **không có adb/fastboot**; muốn `adb`/TWRP phải flash stock
  `boot`/`vendor_boot` trước.

### 5.2 Các bước khôi phục theo thứ tự ưu tiên

1. **Flash bản XNU tốt gần nhất (cùng cặp boot/vendor_boot)** cả 4 partition + `set_active a`
   (mục 4). Nếu đã đổi payload/kernel, quay về release trước đó.
2. **Về Android stock** bằng backup 4 partition (mục 3.1), giữ nguyên `userdata`, reboot.
   Đây là cách cứu bootloop an toàn nhất khi không cần chẩn đoán sâu.
3. Nếu cần TWRP để đọc log / backup thêm: flash stock `boot`/`vendor_boot`, `fastboot reboot
   recovery` (hoặc `fastboot boot twrp.img` nếu bản TWRP hỗ trợ), đợi ~10 s, rồi:
   ```sh
   adb kill-server; adb start-server; adb devices -l
   ```
   (Trên `uke`, adb trong TWRP đôi khi chỉ enumerate sau ~10 s hoặc sau khi cắm lại USB.)
4. Nếu cả hai slot đều hỏng hoặc `userdata`/system hỏng: dùng Fastboot ROM HyperOS (mục 3.2),
   ưu tiên `flash_all_except_storage` nếu muốn giữ dữ liệu; chỉ `flash_all` khi chấp nhận xóa.
5. EDL/flash tool chỉ là phương án cuối (cần đúng loader/authorization); ưu tiên fastboot ROM.

### 5.3 Đọc log vòng userdata khi bootloop (không ghi userdata)

Log `UkeLastLog` nằm trong 32 MiB cuối `userdata` (8192 block 4 KiB), cần kernel có
`sheng-log=1`. Các bước chi tiết, đặc biệt cảnh báo `skip=` (đọc) vs `seek=` (ghi), có trong
[`docs/RECOVERY-LOG.md`](../RECOVERY-LOG.md). Tóm tắt:

```sh
# Trong TWRP; tính offset từ live GPT, KHÔNG dùng last_lba trong board.toml
adb shell 'size=$(blockdev --getsz /dev/block/by-name/userdata); skip=$((size/8-8192)); \
           dd if=/dev/block/by-name/userdata bs=4096 skip=$skip count=8192 of=/tmp/ukelog.bin'
adb pull /tmp/ukelog.bin ./ukelog.bin
python3 tools/decode-ukelog.py ./ukelog.bin -o ./boot.log
awk '!seen[$0]++' ./boot.log > ./boot.unique.log
grep -a 'UKE PANIC:' ./boot.unique.log
```

- Không dùng `dd` ghi (kể cả `seek=`/`of=`) vào `userdata` khi chỉ đọc log.
- Nếu cần đọc lại vòng log sạch, có thể chỉ xóa/ghi đè đúng 32 MiB cuối bằng `seek=`; làm
  cẩn thận sau khi đã backup, và không dùng nhầm `skip=` cho output.
- Chỉ decode phần record của lần boot hiện tại (so sánh với dump cũ) để tránh trộn log lần
  trước — xem `RECOVERY-LOG.md`.

### 5.4 Quay lại Android lần nữa

Sau khi đã cứu máy hoặc đọc log xong, luôn có thể về Android bằng mục 3.1 với backup 4
partition. Không cần wipe `userdata`; nếu Android bootloop vì dữ liệu cũ, đối chiếu slot và
ROM version rồi cân nhắc `flash_all_except_storage` trước khi xóa dữ liệu.

## 6. Checklist tổng hợp

| Thời điểm | Việc cần kiểm |
|---|---|
| Trước khi dùng lần đầu | Đã backup GPT + 4 partition boot + (tùy chọn) `userdata`; có SHA256SUMS; có Fastboot ROM dự phòng |
| Trước mỗi lần flash | `fastboot devices`; `product=uke`; `current-slot`; kích thước/hash cặp ảnh; pin; không dự định wipe data |
| Khi flash | Ghi đủ `boot_a`, `vendor_boot_a`, `boot_b`, `vendor_boot_b`; `set_active a`; mọi lệnh báo OKAY |
| Sau flash | `current-slot = a`; reboot lên OS/menu; giữ nguyên userdata; lưu log/hash/receipt |
| Khi bootloop | Về bản tốt gần nhất → stock 4 partition + `set_active a` → TWRP đọc log → Fastboot ROM nếu cần |
