# Setup inputs riêng tư — UKE All-in-One

Tài liệu liệt kê các input **không được commit** cho hai profile `ipados` và `macos`, mẫu
`local.toml` / `unixnu.local.toml`, và cách cấu hình CI secrets.

Quy tắc:
- Không commit IPSW, `kernelcache`, trust cache, Data seed, `unique_chip_id`, firmware Apple/Qualcomm,
  bảng hash root policy hay `local.toml`/`unixnu.local.toml`. Chỉ commit config, script, patch,
  hash pin và (khi cần) header policy đã ký.
- `.gitignore` của device repo đã bỏ qua `*.ipsw`, `*.dmg`, `*.im4p`, `*.img`, `*.bin`, `*.mbn`,
  `*.fw`, `*.macho`, `*.dtb`, `.cache/`, `local.toml`, và phần lớn `scripts/policies/26C5035r/`
  cùng `scripts/policies/macos-27.3-uke/`; riêng 9 header đã ký (`manifest.header.bin`,
  `trusted-key.bin`, `verification.json`) của cả hai thư mục được đưa vào Git qua ngoại lệ trong
  `.gitignore` (các `hashes.bin` vẫn là input local).
- Thiết bị thật nằm trong workspace `~/projects/unixnu-uke-allinone`; đường dẫn dưới đây chỉ là ví dụ.

## 1. Phân biệt hai file cấu hình local

| File (đều bị Git bỏ qua) | Nơi đặt | Dùng cho |
|---|---|---|
| `local.toml` | Device repo (`UniXNU-uke/`) | Override nguồn module (`drivers/`, `kits/`, `patches/`, `scripts/`, `package/`, hoặc `[[source]]` local trong schema 2) |
| `unixnu.local.toml` | Core checkout (`UniXNU/`) | Đường dẫn input build: IPSW, kernelcache, trust cache, Data seed, `unique_chip_id`, UEFI, DTB, `kernel_args`… |

Mỗi profile dùng cùng tên file nhưng nội dung/đường dẫn khác nhau; có thể giữ các bản riêng ngoài
repo (ví dụ `inputs/ipados.unixnu.local.toml`, `inputs/macos.unixnu.local.toml`) rồi chép sang
`UniXNU-uke/local.toml` và `UniXNU/unixnu.local.toml` trước khi build, hoặc với core dùng
`./unixnu --config /path/to/profile.unixnu.local.toml ...`.

## 2. Inputs riêng tư theo profile

### 2.1 Chung cho cả hai profile

| Input | Nơi dùng / đường dẫn | Ghi chú |
|---|---|---|
| `unique_chip_id` (8 chữ số hex, khác 0) | `unixnu.local.toml` `[build] unique_chip_id`, `--unique-chip-id`, hoặc env `UNIXNU_UNIQUE_CHIP_ID` | Board đặt `unique_chip_id = "required"`; không lưu trong repo. Mỗi thiết bị phải dùng **một giá trị cố định** (IOPlatformUUID ổn định); backup cẩn thận |
| Firmware GPU `gen71100` | `.cache/firmware/uke-gpu/gen71100_{gmu.bin,sqe.fw,zap.mbn}` | Pin SHA-256 trong `proprietary-files.txt` và `board.toml [gpu.firmware_pins]`; nguồn `/vendor/firmware` + `/odm/firmware` hoặc giải nén từ ROM/backup |
| Modem / WPSS / WCN6750 | `.cache/firmware/uke-wifi/qca6750/wpss.*`, các file BDF/`Data.msc`/`regdb*.bin`/`bd*.elf`/`bdwlan.*` | Nguồn `modem_a:/image/qca6750` (fallback `modem_b`); runtime đọc trực tiếp modem. Pin các part `wpss.*` trong `proprietary-files.txt`; danh sách đầy đủ + hash ở `firmware/wcn6750/manifest.json` |
| ADSP / ADSP DTB | `adsp.b*`, `adsp.mdt`, `adsp_dtb.b*`, `adsp_dtb.mdt`, `adspr.jsn`, `adsps.jsn`, `adspua.jsn` | Nguồn `modem_a:/image/adsp`; runtime `modem:adsp`; metadata + hash trong `firmware/uke-adsp/manifest.json` |
| Bluetooth firmware | `msbtfw12.mbn`, `msbtfw12.tlv`, `msnv12.bin` (trích từ `BTFM.bin`) | Pin/hash trong `firmware/bluetooth/manifest.json`; lấy từ `/vendor/firmware_mnt` hoặc ROM |
| Touch / bút / bàn phím / ODM | `.cache/firmware/novatek/novatek_nt36532_o82_fw_{csot,tm}.bin`; tùy chọn `nanosic/MCU_Upgrade.bin`, `uke-audio/fs19xx.fsm` | Pin trong `proprietary-files.txt`; nguồn `/vendor/firmware`, `/odm/firmware` hoặc ROM/backup |
| Video/VPU + SSC + audio calibration | `.cache/firmware/uke-video-4.0.4/vpu30_2v.mbn`; `.cache/firmware/uke-ssc-oem-bundle-4.0.4/uke-ssc-oem.bin`; `Forte_acdb_cal.acdb` | Hash pin trong `boards/ipados/board.toml` (`[video.firmware]`, `[payload] ssc_assets_sha256`) và `firmware/uke-adsp/manifest.json`; lấy từ ROM/ODM nếu cần cho package/runtime |
| `local.toml` + `unixnu.local.toml` | Như mục 1 | Không commit |

Có thể kiểm tra nhanh firmware GPU/Wi-Fi/touch bằng các script trong `scripts/`:
`check-uke-gpu.py --firmware-dir .cache/firmware/uke-gpu`, `check-uke-wifi-firmware.py`,
`check-touch-host.py`, `check-uke-wifi-assets.py`. Xem `proprietary-files.txt` để biết danh sách
file bắt buộc/tùy chọn và hash chính xác.

### 2.2 Profile `ipados` — iPadOS 27.0.1 (24A446, iPad17,3 / J820AP)

| Input | Chi tiết |
|---|---|
| IPSW | `iPad17,1,iPad17,2,iPad17,3,iPad17,4_27.0.1_24A446_Restore.ipsw` (URL trong core `profiles/os/ipados-27.0.1-24A446/profile.toml`); dùng `--ipsw PATH` để chỉ vào file local hoặc để trống để fetch từ Apple CDN |
| Thành phần IPSW cần | `KernelCache`, `DeviceTree`, `StaticTrustCache`, `Cryptex1,SystemTrustCache`, thêm `OS`/`Cryptex1,AppOS` khi dựng userdata |
| Kernelcache | `kernelcache.decompressed` (iPad7 / `j820ap`); pin `kernelcache_sha256` trong profile (`38e6d9fa…`) |
| Trust cache | StaticTrustCache + Cryptex1,SystemTrustCache từ IPSW; `proprietary-files.txt` cũng pin `target-volumes/static-trustcache.bin`; board `[payload] trust_cache_sha256` |
| Data seed | Packed Data seed (`.dbr`, `DBRDISK1`), ví dụ `owner-data-*.dbr`; **UUID phải khớp** `CONFIG_XNU_OWNER_DATA_VOLUME_UUID` trong `configs/uke_ipados27_defconfig` (`292E72B9-7594-431D-ADBC-2D354CC918DD`) nếu dùng seed tương ứng. Tham khảo core `UniXNU/scripts/seed-data-grow.py`, `UniXNU/scripts/prepare-owner-data-fixture.py` và workflows `build-data-seed.yml`/`grow-data-seed.yml` |
| Root policies + hash tables | Thư mục local `scripts/policies/ipados-27.0.1-24A446/{OS,SystemOS}/` (bị Git ignore): `manifest.bin`, `trusted-key.bin`, `verification.json`, `header.bin`, `signature.bin` theo `scripts/policies/README.md`. Giữ nguyên chữ ký/anchor gốc; không tự sinh khóa mới hay nới verification. Có thể dựng lại policy bằng `scripts/make-root-policy-27.py` / workflow `ipados27-root-policy.yml`. Hash tables của OS/SystemOS đi kèm userdata (`.vroot`; xem chú thích `[userdata]` trong `boards/ipados/board.toml`: `--object OS.vroot=<OS>/manifest.bin:544`, `SystemOS.vroot=<SystemOS>/manifest.bin:544`; header 544 B đi trong `kernel.macho.vroot`/`root-policies.bin`) |
| Data/OS images | OS và Cryptex1,SystemOS `.dmg`/giải nén từ IPSW để tạo root image. Board iPadOS mặc định dual-boot: `[userdata] partition="unixnu"`, `first_lba=0x2b14700`, `last_lba=0x3b146ff` (64 GiB tách từ cuối `userdata` gốc `0x2d3000..0x3b147fa`); single-boot đổi về `partition="userdata"` + LBA gốc. Chi tiết [`DUAL-BOOT.md`](DUAL-BOOT.md) |

### 2.3 Profile `macos` — macOS 27.3 (26C5035r, UniversalMac / Mac17,11 / k114cap)

| Input | Chi tiết |
|---|---|
| IPSW | `UniversalMac_27.3_26C5035r_Restore.ipsw` (URL + `[ipsw.sha256]` pin trong `boards/macos/board.toml`); có thể trỏ file local bằng `--ipsw PATH` |
| Thành phần IPSW cần | `KernelCache`, `DeviceTree`, `StaticTrustCache`, `Cryptex1,SystemTrustCache`, `Cryptex1,AppTrustCache`; thêm `OS`, `Cryptex1,SystemOS`, `Cryptex1,AppOS` khi dựng userdata |
| Kernelcache | `kernelcache.decompressed` (mac17j, 124,518,400 B); pin `kernelcache_sha256` = `d1003b5143ffd88439b4d45b6017f587171cfe6855660bed05370a2ea5db9fe9` trong `boards/macos/board.toml` |
| Trust cache | 3 trust cache trong IPSW (`StaticTrustCache`, `Cryptex1,SystemTrustCache`, `Cryptex1,AppTrustCache`) + owner trust bundle (`owner-trust.bundle`, dựng từ runtime) |
| Data seed | Packed Data seed cho macOS (`.dbr`), tạo bằng core `UniXNU/scripts/make-macos-data-seed.py` hoặc runtime builder; **UUID phải khớp** `CONFIG_XNU_OWNER_DATA_VOLUME_UUID` của defconfig đang dùng. Cả `configs/uke_macos27_defconfig` và `configs/uke-macos_defconfig` dùng UUID `BB2462E2-040E-4F82-9C69-CACB7A872551` (board `[payload.runtime]` mô tả seed 210 GiB/UUID `BB2462E2…`); kiểm tra `CONFIG_XNU_OWNER_DATA_VOLUME_UUID` trước khi `build payload`. UUID `292E72B9-7594-431D-ADBC-2D354CC918DD` chỉ còn dùng cho profile iPadOS/24A446 |
| Root policies + hash tables | Hai thư mục: `scripts/policies/26C5035r/{OS,SystemOS,App}/` (board dùng cho `--policy-dir` và `.vroot` userdata) và bản mirror `scripts/policies/macos-27.3-uke/{OS,SystemOS,App}/` (core resolve root policy theo tên `os_profile` khi preflight). Cả hai chứa 9 file header đã ký giống nhau (`manifest.header.bin`, `trusted-key.bin`, `verification.json`) và **đã được track** trong Git nhờ ngoại lệ `.gitignore`; riêng 3 bảng hash `hashes.bin` bị Git ignore (OS ~108.0 MiB, SystemOS ~21.7 MiB, App ~0.4 MiB) dùng làm `.vroot` trong `userdata` (`boards/macos/board.toml [userdata.objects]`). Không bịa lại chữ ký; bảng `hashes.bin` luôn là input local |
| Root metadata | `[root]` trong `boards/macos/board.toml`: UUID + sha256 của OS/SystemOS/App images; `[ipsw.sha256]` pin từng member IPSW |

## 3. Mẫu `local.toml` (device repo, module overrides)

`UniXNU-uke/local.toml` (copy từ `local.toml.example`, ignore bởi Git):

```toml
# Module source overrides. Mỗi subdirectory là một module (cùng layout với repo).
# Đường dẫn tương đối tính từ file này.
[local]
drivers = "/home/rurimeiko/projects/unixnu-uke-allinone/repos/UniXNU-sm7675-common/drivers"
kits = "/home/rurimeiko/projects/unixnu-uke-allinone/repos/UniXNU-uke/kits"
# Có thể khai báo riêng từng loại khác nếu cần:
# patches = "/path/to/patches"
# scripts = "/path/to/scripts"
# package = "/path/to/package"

# Schema 2 cũng cho phép override [[source]] local (cùng cú pháp feeds.toml),
# ví dụ trỏ driver đang phát triển:
# [[source]]
# name = "ShengUfs"
# kind = "driver"
# local = "/path/to/ShengUfs"
```

Thông thường với clone sạch chỉ cần copy `local.toml.example` (hoặc không cần `local.toml` nếu
muốn dùng feed pin trong `feeds.toml`); `local.toml` chỉ dùng khi làm việc với checkout driver/kit local.

## 4. Mẫu `unixnu.local.toml` (core checkout, input build)

Tạo `UniXNU/unixnu.local.toml` (không commit) theo `unixnu.example.toml`; đường dẫn tương đối
tính từ thư mục chứa file này. Dưới đây là mẫu cho từng profile (đổi tên file/tách hai bản khi
chuyển profile; hoặc truyền `./unixnu --config inputs/<profile>.unixnu.local.toml ...`).

```toml
# ---- Mẫu iPadOS (24A446) ----
[build]
device = "../UniXNU-uke"
uefi = "../uefi-uke"
ipsw = "/path/to/private/ipsw/iPad17,1,iPad17,2,iPad17,3,iPad17,4_27.0.1_24A446_Restore.ipsw"
# Các đường dẫn dưới đây có thể để trống/không đặt nếu dùng mặc định trong out/ sau khi fetch:
kernelcache = "/path/to/private/kernelcache.release.ipad7"
trust_cache = "/path/to/private/static-trustcache.bin"
owner_trust_cache = "/path/to/private/owner-trust-24A446.bundle"
data_ramdisk = "/path/to/private/data-seed-24A446.dbr"
gpu_addon = "/path/to/private/gpu-addon-24A446.z"
unique_chip_id = "0123abcd"   # 8 chữ số hex, cố định cho thiết bị; KHÔNG commit
jobs = 8
target = "DEBUG"
# kernel_args = ["-v", "serial=3"]   # tùy chọn, ghi đè kernel_args của board theo tên
```

```toml
# ---- Mẫu macOS (26C5035r) ----
[build]
device = "../UniXNU-uke"
uefi = "../uefi-uke"
ipsw = "/path/to/private/ipsw/UniversalMac_27.3_26C5035r_Restore.ipsw"
kernelcache = "/path/to/private/kernelcache.release.mac17j"
trust_cache = "/path/to/private/static-trustcache-macos.bin"
owner_trust_cache = "/path/to/private/owner-trust-26C5035r.bundle"
data_ramdisk = "/path/to/private/data-seed-macos.dbr"
gpu_addon = "/path/to/private/gpu-addon-26C5035r.z"
unique_chip_id = "0123abcd"
jobs = 8
target = "DEBUG"
```

Ghi chú:
- `local.toml` của device và `unixnu.local.toml` của core độc lập; không trộn khóa `[local]`
  vào `unixnu.local.toml` (core chỉ nhận `[build]`) và ngược lại.
- Luôn kiểm tra sau khi đặt input: chọn board (`tools/uke.sh board ipados|macos`), chạy
  `./unixnu status --json` trong `UniXNU` để xem `device`, `os_profile`, `build_config` và các
  đường dẫn input đã nhận.
- Nếu đổi `unique_chip_id`, Data seed hoặc root policy giữa hai profile, build lại payload/boot
  tương ứng và kiểm tra UUID seed khớp defconfig trước khi flash.

## 5. Kiểm tra không vô tình commit input

```sh
cd ~/projects/unixnu-uke-allinone/worktrees/m1-ci
git status --short --ignored | grep -E 'local\.toml|\.ipsw|\.dmg|\.img|\.macho|\.dbr|policies/' || true
git ls-files | grep -E '\.(ipsw|dmg|img|dbr|macho)$|(^|/)local\.toml$' && echo 'PRIVATE INPUT TRACKED' || true
```

- `git add -f` chỉ dùng cho các **header policy đã ký** cần đưa vào repo (như 9 file
  `manifest.header.bin`, `trusted-key.bin`, `verification.json` của 26C5035r) — không force-add
  IPSW/binary/firmware hay `local.toml`.
- Không commit output build (`out/`, `.cache/`, `build/`). Nếu cần chia sẻ artifact, dùng GitHub
  Actions artifact/release kèm SHA-256; nhớ artifact chứa `unique_chip_id` phục vụ riêng một máy.

## 6. CI secrets

### 6.1 Workflow `allinone.yml` (kernel matrix + validate Linux)

**Không cần secret nào.** Workflow dùng runner public (`ubuntu-latest`) để build kernel cả hai
profile bằng lớp Linux nhẹ của core (`scripts/linux`), fetch Apple references/IPSW công khai qua
`./unixnu` và checkout core `RuriMeiko/UniXNU` (cần repo đọc được bởi Actions; nếu private thì dùng
token mặc định của Actions). Chi tiết toolchain, cache và giới hạn xem
[`LINUX-RUNNER.md`](LINUX-RUNNER.md). Không có đường dẫn secret nào được bịa trong workflow.

### 6.2 Secrets đang được các workflow khác trong repo dùng

| Secret | Workflow / nơi đọc | Định dạng / cách tạo |
|---|---|---|
| `UKE_GPU_FIRMWARE_B64_1`, `_2`, `_3` (hoặc `UKE_GPU_FIRMWARE_B64` nếu đủ nhỏ) | `.github/workflows/seed-gpu-firmware.yml`; cache `uke-gpu-firmware-*` sau đó được `build-kernel.yml` restore | Base64 của `tar.gz` chứa `gen71100_sqe.fw`, `gen71100_gmu.bin`, `gen71100_zap.mbn` trong `.cache/firmware/uke-gpu/`. GitHub giới hạn 48 KB/secret nên chia 3 mảnh ~40 KB như workflow mô tả |
| `UNIXNU_UNIQUE_CHIP_ID` | `UniXNU-uke-macOS/.github/workflows/package.yml` (và `./unixnu build payload` qua env `UNIXNU_UNIQUE_CHIP_ID`) | Đúng 8 chữ số hex (`^[0-9a-fA-F]{8}$`), giá trị cố định của thiết bị |
| `GITHUB_TOKEN` | `.github/workflows/grow-data-seed.yml` (`github-token` để tải artifact) | Token do Actions cấp sẵn, không cần tạo |

Tạo/cập nhật GPU firmware secret (chạy từ device repo nơi có `.cache/firmware/uke-gpu/`):

```sh
tar -czf /tmp/uke-gpu-firmware.tar.gz -C .cache/firmware/uke-gpu \
    gen71100_sqe.fw gen71100_gmu.bin gen71100_zap.mbn
# macOS: base64 không có -w0
base64 < /tmp/uke-gpu-firmware.tar.gz | tr -d '\n' > /tmp/uke-gpu-firmware.b64
split -b 40143 -d -a 1 /tmp/uke-gpu-firmware.b64 /tmp/uke-gpu-firmware.b64.
gh secret set UKE_GPU_FIRMWARE_B64_1 < /tmp/uke-gpu-firmware.b64.0
gh secret set UKE_GPU_FIRMWARE_B64_2 < /tmp/uke-gpu-firmware.b64.1
gh secret set UKE_GPU_FIRMWARE_B64_3 < /tmp/uke-gpu-firmware.b64.2
```

Sau đó chạy workflow `seed-uke-gpu-firmware` (dispatch, `key=v1`; tăng key khi đổi firmware vì
cache bất biến), rồi kiểm tra `seed-gpu-firmware.yml` xác nhận pin bằng
`scripts/check-uke-gpu.py --firmware-dir .cache/firmware/uke-gpu`.

Đặt platform seed:

```sh
printf '%s' '<8-hex-digits>' | gh secret set UNIXNU_UNIQUE_CHIP_ID
gh secret list
```

Lưu ý bảo mật: `UNIXNU_UNIQUE_CHIP_ID` được nhúng vào ADT/image; artifact/package dành riêng cho
một máy. Nếu dùng `package.yml`, tải artifact xong có thể xóa run theo ghi chú trong workflow.
Không in giá trị secret ra log.

### 6.3 Nếu mở rộng CI sang payload/package (input riêng tư khác)

Hiện chưa có workflow `allinone.yml` nào đọc các secret dưới đây — chỉ là quy ước gợi ý khi thêm
job payload/package về sau (phải cập nhật workflow tương ứng để đọc đúng tên/định dạng):

- Input nhỏ (≤ vài chục KB): có thể để base64 trong secret, chia mảnh như GPU firmware, ví dụ
  owner trust bundle/header policy nhỏ; Data seed/root policy hash tables thường lớn hơn 48 KB
  nên dùng GitHub Actions Cache/artifact (như `uke-data-seed*`, `uke-gpu-firmware-*`) hoặc tải
  từ release riêng tư, rồi giải nén về đúng `.cache/`/`out/` trước khi build.
- IPSW (hàng GB): ưu tiên URL Apple CDN + SHA-256 pin đã có trong profile/board (không nhét vào
  secret); nếu cần URL nội bộ, dùng repo variable/secret URL và truyền `--ipsw`/`UNIXNU_IPSW`.
- Data seed: có thể tái dùng artifact từ `build-data-seed.yml`/`grow-data-seed.yml`; nhớ khớp
  `CONFIG_XNU_OWNER_DATA_VOLUME_UUID` của defconfig.
- Firmware Qualcomm/ODM còn lại (touch, WCN6750 BDF/Data.msc, ADSP, BT, VPU/ODM): hoặc cache
  theo cùng mẫu `seed-*-firmware` (tar.gz + split secret/cache), hoặc tải từ release private;
  kiểm tra SHA-256 theo `proprietary-files.txt` và các `firmware/*/manifest.json`.
- Không dùng secret cho PR từ fork (GitHub không truyền secrets); job cần input riêng tư nên
  chạy trên `push`/`workflow_dispatch` hoặc dùng cache/artifact đã seed trước.
