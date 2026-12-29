# UKE All-in-One (RuriMeiko) — Kế hoạch hợp nhất iPadOS + macOS + iDroid + iAuth

> Máy Pad 7 Global đang thử theo [kế hoạch kiểm thử và phục hồi](PAD7-TEST-PLAN.md). GPT đã dùng 32/32 mục. Chưa chạy apply hoặc flash.

> Thiết bị mục tiêu: **Xiaomi Pad 7 / POCO Pad X1** (`uke`, Qualcomm SM7675 "Cliffs",
> Adreno 732 `0x43030b00`, 8 GB / 12 GB RAM, 256 GB UFS, panel 3200×2136, bàn phím cover,
> Focus Pen Pro).
>
> Mục tiêu: **một dự án của tôi** (fork `RuriMeiko/UniXNU-uke`) dùng chung tầng thiết bị,
> phát hành được cả **iPadOS 27.0.1** và **macOS 27.3**, đồng thời thêm các tính hay của
> **iDroid** (IPA, no-flash/app mode, installer/UX) và **iAuth** (Apple Account, iCloud,
> App Store). Cập nhật lần đầu: 2026-12-28.

## 0. Trạng thái hiện tại (M0 — xong)

| Việc | Trạng thái |
|---|---|
| Fork `Allenwdk/UniXNU-uke` → `RuriMeiko/UniXNU-uke` | ✅ |
| Fork `TongHuaQWQ/UniXNU-uke-macOS` → `RuriMeiko/UniXNU-uke-macOS` | ✅ |
| Fork `UniXNU/UniXNU` → `RuriMeiko/UniXNU` | ✅ |
| Fork `tiann/iDroid` → `RuriMeiko/iDroid` | ✅ (đã có sẵn) |
| Fork `tiann/iauth` → `RuriMeiko/iauth` | ✅ |
| Nhánh tích hợp `ruri/allinone` trong `UniXNU-uke` (đi từ `feat/macOS27`) | ✅ |
| Tách `boards/ipados/board.toml` và `boards/macos/board.toml` + `scripts/use-board.sh` | ✅ |
| Tài liệu: PLAN, FEATURE-MATRIX, UPSTREAM, BACKLOG | ✅ |

### M1 — nền tảng (2026-12-28, đã tích hợp; chờ CI/hardware test)

| Hạng mục | Trạng thái | Bằng chứng |
|---|---|---|
| CI matrix dual-profile | 🟡 đã thêm, chưa chạy xanh trên GitHub | `.github/workflows/allinone.yml` (validate + kernel ipados/macos trên `ubuntu-latest` bằng `scripts/linux`, output format-2); xem `LINUX-RUNNER.md` |
| `tools/uke.sh` | ✅ | `status`, `board`, `list`, `check`, `build`, `all`; check 5 bước |
| Recovery / setup inputs | ✅ | `RECOVERY.md`, `SETUP-INPUTS.md` |
| Sync shared fixes macOS | 🟡 code đã port, chờ test máy | `SHARED-SYNC.md`; 5 commit (GPU ZAP, UFS 16K, audio 24-bit, sleep weak symbol) |
| 26C5035r policy headers | ✅ | `scripts/policies/26C5035r/{OS,SystemOS,App}` |
| Core fork profile `macos-27.3-uke` | ✅ | `RuriMeiko/UniXNU@ruri/allinone` (nền `Allenwdk/UniXNU@main` + profile THQ) |
| `porting-record.py check` | ✅ | 21 structured areas checked |
| Hardware test 2 profile | ⏳ | cần máy thật + private inputs |

Tài liệu M2–M6 đã có: `PORT-NATIVE.md`, `IPADOS-16K.md`, `IAUTH-PORT.md`,
`IDROID-PORT.md`, `SHARED-SYNC.md`.

Baseline hiện tại của nhánh `ruri/allinone`:

- Nền iPadOS: `UniXNU-uke` `main` (`84197ad`, 2026-12-06) — iPadOS 27.0.1 / 24A446, 4 KiB page.
- Nền macOS: `UniXNU-uke-macOS` `main` (`9947ab2`, 2026-12-27) — macOS 27.3 / 26C5035r,
  native 16 KiB page, NativeMetal V2 A732, DPU9, UFS MCQ, audio/mic, deep sleep…
- Nhánh `feat/macOS27` (24 commit trên `main` của UniXNU-uke) đã có `configs/uke_macos27_defconfig`
  và các fix Wi-Fi/sleep/UFS/USB3/display dùng được cho cả hai OS.

## 1. Sản phẩm cuối cùng

**UKE All-in-One** gồm:

1. **Một device repo duy nhất** (`RuriMeiko/UniXNU-uke`) với 2 profile build:
   - `boards/ipados` → iPadOS 27.0.1, ưu tiên cảm ứng / bút / tablet UX.
   - `boards/macos` → macOS 27.3, ưu tiên desktop / hiệu năng / terminal / IDE.
   - Cùng chung driver, kit, DTS, firmware list, script CI; khác `board.toml`, `configs/`, policy root, userdata/IPSW.
2. **Một lệnh build** cho mỗi target (và tiến tới một lệnh build both), chạy bằng GitHub Actions
   Linux runner (`ubuntu-latest`, toolchain nhẹ `scripts/linux`) cho kernel + bước package/payload
   trên Linux/macOS.
3. **Gói tính năng Apple Services** (từ iAuth): đăng nhập Apple Account + 2FA, iCloud,
   App Store, cài IPA, FairPlay import; nhúng thẳng vào image thay vì cần Sileo/`/var/jb`.
4. **Lớp tiện ích kiểu iDroid**: cài IPA bằng share-sheet/Files, thư mục chia sẻ Android↔iOS,
   công cụ tải/chuẩn bị IPSW ngay trên máy, và một **app mode / Docker harness** để test nhanh
   không cần flash (tùy chọn, không thay bản bare-metal).
5. **Bản phát hành có version, changelog, script backup/flash/restore** cho cả 8 GB và 12 GB,
   Global và China.

## 2. "Ăn đủ hết tính hay" — bảng nguồn

| Nguồn | Tính hay phải hấp thụ | Đích |
|---|---|---|
| **iPadOS-uke** | iPadOS 27.0.1 userland, SpringBoard/apps/icon/widget, cảm ứng + Focus Pen Pro, keyboard cover WN8030 (touchpad, backlight, lid sleep/wake), USB-C DP extended desktop XR10 HiDPI, WeChat/Flutter compat, AppsSync, IconServices, Files + USB host storage | Profile `ipados`, giữ nguyên UX tablet |
| **macOS-uke** | 16 KiB page base + 3-cluster AMP + ARMv8 crypto; **NativeMetal V2 A732** + Adreno740 + LLCC + DCVS 500↔950 MHz; **DPU 9.x 3-layer** + HW VSync + VRR 30–144 Hz + True Tone/auto-brightness + hardware cursor; **UFS MCQ 8-queue** (3.2 GB/s); QcomIris 444 MHz; 4 loa FS19xx + mic WCD939x; WCN6750 Wi-Fi + AWDL; BT 3 Mbaud; keyboard cover + QTEE devauth + trackpad 120 Hz; deep sleep / clean reboot / power-off; SEP/AppleKeyStoreState + ACM sync; Gunyah EL2 VMM | Cả `ipados` và `macos` (shared driver layer) |
| **iDroid** | `ikernel`-style compatibility (CE/PAuth rewrite, IOKit registry từ DT), Metal→Vulkan qua `reims-vgpu`/`metal2vulkan`, IPA installer + share-sheet, shared Android folder, `fwprep` tải/giải nén IPSW trên thiết bị, multi-guest / app mode, Docker arm64 host, setup UX không cần Mac | IPA + installer UX + optional Android app mode + test harness |
| **iAuth** | Apple Account + iCloud sign-in có 2FA, sign-out sạch, App Store browse/search/mua/cài, FairPlay decrypt app mã hóa khi import `.fpauth`/16-byte credential, `idroid-anisetted`/`idroid-nacd`/`idroid-fairplayd`, hook `TweakInject`/`AuthCompat`, zero Apple binary trong source (tải ~55 MB AppleAccount từ Apple CDN, verify SHA-256), privacy | Cả `ipados` và `macos`, đóng gói trong image |

Chi tiết từng tính năng xem [FEATURE-MATRIX.md](FEATURE-MATRIX.md).

## 3. Kiến trúc đề xuất

### 3.1 Device repo (monorepo 2 profile)

```
UniXNU-uke/
├── boards/
│   ├── ipados/board.toml          # profile iPadOS 27.0.1 (os_profile ipados-27.0.1-24A446)
│   └── macos/board.toml           # profile macOS 27.3 (os_profile macos-27.3-uke)
├── configs/                       # uke_ipados27_defconfig | uke_macos27_defconfig
├── drivers/                       # dùng chung: Adreno740, NativeMetal pins, GopFramebuffer, ShengUfs, QcomIris...
├── package/                       # driver-side probes + launchd/userland glue (chung + ifdef OS)
├── patches/                       # patch series tách theo arch/soc/os/device; không trộn patch macOS vào iPadOS
├── scripts/                       # build, package, policy, use-board.sh
├── dts/uke.dts                    # memory map, CPU, panel, peripheral
├── docs/allinone/                 # PLAN, FEATURE-MATRIX, UPSTREAM, BACKLOG
└── board.toml                     # bản active (copy từ boards/<profile>, do use-board.sh chọn)
```

Quy tắc:

- **Không sửa `main` trực tiếp**: làm trên `ruri/allinone` (hoặc nhánh con `ruri/<feature>`),
  rebase/merge upstream định kỳ. `main` giữ đúng upstream để dễ cherry-pick.
- Driver dùng chung phải **tương thích ABI cả hai OS** hoặc có `#if`/biến config theo OS profile;
  mọi thay đổi ghi vào `porting.toml` và chạy `python3 scripts/porting-record.py check --device .`.
- Mỗi profile giữ `local.toml` riêng (không commit) cho IPSW/firmware/identity/seed.

### 3.2 Kernel / boot

- Nền chung: **XNU arm64e + 16 KiB page**, 3-cluster AMP, `UniXNU` core + `UniXNU-sm7675-common`.
- Giữ hai OS profile:
  - `ipados-27.0.1-24A446` (iPad17,3, XNU 12377.121.6) — trước mắt 4 KiB, sau M3 thử 16 KiB.
  - `macos-27.3-uke` (26C5035r) — 16 KiB như bản hiện tại.
- Boot chain dùng chung: `uefi-uke` (Mu-Silicium) + `DarwinBoot` → payload FAT → XNU.
- Partition layout động theo SKU 8 GB/12 GB (`userdata` last_lba lấy từ máy). Bản dual-boot
  Android/iPadOS dùng `scripts/dual-boot.sh`: Android giữ slot A + `userdata`, iPadOS vào slot B +
  partition `unixnu` tách từ cuối `userdata` (`[DUAL-BOOT.md](DUAL-BOOT.md)`).
- Dual-boot (M4+): ưu tiên boot menu UEFI chọn `iPadOS` hoặc `macOS`; nếu 96 MiB boot/vendor_boot
  không chứa đủ 2 payload cùng lúc thì dùng A/B slot (slot A iPadOS, slot B macOS) + script
  `fastboot set_active` hoặc DarwinBoot menu.

### 3.3 Build & CI

- Một entrypoint `tools/uke.sh build [ipados|macos|all]`; trên Linux dùng thêm wrapper
  `tools/linux-runner.sh install|check|build <profile>` (xem `docs/allinone/LINUX-RUNNER.md`):
  1. `scripts/use-board.sh <profile>`
  2. `./unixnu defconfig ...` / `fetch` / `build kernel` / `build payload` / `package`
  3. Xuất `boot.img`, `vendor_boot.img`, userdata/root image, manifest SHA-256, changelog.
- CI GitHub Actions (`.github/workflows/allinone.yml`):
  - `validate` trên Ubuntu: syntax shell, board/defconfig, `tools/uke.sh check`;
  - matrix `ipados`, `macos` trên `ubuntu-latest`: cài toolchain Linux nhẹ (`scripts/linux/setup-toolchain.py`),
    bootstrap/prelink rồi build kernel bằng `./unixnu build kernel`;
  - cache toolchain theo hash `UniXNU/scripts/linux/**`, cache `out/` + `.cache/` theo sha core và file device;
  - artifact: `ipados-kernel`, `macos-kernel` kèm logs/SHA-256; `porting.toml` check.
- Inputs riêng không commit: IPSW 27.0.1 24A446 + 27.3 26C5035r, trust cache, Data seed,
  unique chip ID, gen71100/modem/ADSP/WCN6750/ODM firmware, root policy tables.

### 3.4 Lớp Apple Services (iAuth)

- Mục tiêu: user ngồi trên iPadOS/macOS của Pad 7 vẫn **đăng nhập Apple Account + 2FA, iCloud,
  App Store, cài app** mà không cần Mac relay hay `dpkg`/Sileo.
- Cách nhúng:
  1. Build `idroid-anisetted` (arm64e), `idroid-nacd` (arm64 non-PAC), `idroid-fairplayd`
     (arm64), `TweakInject`/`AuthCompat` từ repo `RuriMeiko/iauth`.
  2. Đặt vào image dưới đường dẫn cố định của UniXNU (ví dụ `/usr/libexec/uke-auth/`, `/Library/LaunchDaemons/uke-auth-*.plist`);
     giữ `/var/jb` như symlink/prefix nếu muốn tái dùng nguyên binary/state-dir.
  3. Thay cơ chế Sileo tweak-injection: hoặc dùng `DYLD_INSERT_LIBRARIES` trong launchd job,
     hoặc preload bằng launchd plist/entitlements, hoặc patch `dyld` shared cache hook — chọn
     cách ít xâm lấn nhất sau khi thử trên 27.0.1 (24A446) và 27.3 (26C5035r).
  4. Kiểm tra ABI: iAuth viết cho iOS 27.2.1 (iPhone14,7); cần verify/port các selector/hook
     cho iPadOS 27.0.1 & macOS 27.3 (`AppleAccount_26A434` pin hiện tại có thể giữ hoặc bump).
  5. Kèm app importer `iAuth` + hướng dẫn `.fpauth`; không commit binary Apple, không log PII.
- Chấp nhận giới hạn giống iAuth: app FairPlay `cryptid=1` chỉ chạy khi có authorization của
  đúng Apple Account (từ Mac Apple Silicon hoặc iPhone jailbreak); app universal/không mã hóa chạy ngay.

### 3.5 Lớp iDroid (tiện ích & dự phòng)

- **IPA install**: tích hợp đường cài IPA (share-sheet / Files / importer) vào image, dùng
  `installd`/chữ ký ad-hoc như iDroid; thử cả IPA không mã hóa và IPA FairPlay đã giải mã.
- **IBridge**: thư mục chia sẻ giữa Android và iOS (nếu sau này dual-boot/giữ Android).
- **Installer UX**: mượn `fwprep` ý tưởng để làm tool tải/verify/giải nén IPSW + tạo root
  ngay trên Linux/Mac hoặc trên máy (giảm thao tác tay).
- **Optional app mode**: build iDroid APK cho `uke` (Adreno 732 + reims-vgpu) như bản **no-flash**
  để thử iPadOS/macOS hoặc dùng hàng ngày mà không mất Android; không thay bản bare-metal.
- **Test harness**: dùng iDroid Docker arm64 + host-side tooling để chạy thử nhanh logic
  userspace trước khi flash.

## 4. Milestones

### M0 — Khởi tạo (xong 2026-12-28)
- Fork đủ 5 repo; workspace local; tài liệu plan/matrix/upstream/backlog; nhánh `ruri/allinone`.
- `boards/ipados`, `boards/macos`, `scripts/use-board.sh`.

### M1 — Nền tảng 2 profile + CI (ưu tiên ngay)
- [x] Giữ `ruri/allinone` xanh local cho cả 2 profile: `scripts/use-board.sh ipados` và `macos`.
- [x] Đồng bộ các commit dùng chung mới từ `UniXNU-uke-macOS` (Wi-Fi sleep/scan, UFS coherent/sleep,
      USB3, display stubs, Adreno740/GopFramebuffer pins) vào nhánh tích hợp **mà không làm gãy iPadOS**.
  → chi tiết trong `SHARED-SYNC.md`.
- [x] Thêm workflow CI matrix `ipados` + `macos` (kernel trên Linux runner `ubuntu-latest` qua `scripts/linux`, validate trên Ubuntu).
  🟡 chờ run xanh đầu tiên trên GitHub; chi tiết `docs/allinone/LINUX-RUNNER.md`.
- [x] Viết `tools/uke.sh` cho build/package/profile switch.
- [x] Tạo backup/restore runbook (`docs/allinone/RECOVERY.md`) + `SETUP-INPUTS.md`.
- [x] `python3 scripts/porting-record.py check --device .` pass (21 areas).
- **Đạt**: CI build ra kernel cho cả 2 profile; `porting-record.py check` pass; không đổi hành vi
  bản nào so với baseline.

### M2 — Đem "native" macOS sang iPadOS (giá trị lớn nhất)
- [x] NativeMetal V2 A732 (`0dadc81` cho iPadOS) + Adreno740 + LLCC + DCVS vào cấu hình iPadOS
      (`sheng-gpu-metal=2`); đóng bundle bằng `package-uke-native-metal.py`, chờ máy thật.
- [ ] DPU 9.x 3-layer + HW VSync + VRR 30–144 Hz + True Tone/auto-brightness + hardware cursor.
- [ ] UFS MCQ 8-queue + 16 KiB alignment.
- [ ] Merge/port các PR đang mở: mic WCD939x (#9), sạc MiPPS/UCSI (#10), battery health (#11),
      GPU macOS (#12), UFS MCQ (#13).
- [ ] Deep sleep / clean reboot / power-off từ macOS line.
- **Đạt**: iPadOS boots, icon/widget/WeChat/Safari/video OK; đo frame-time, thời lượng pin,
  Geekbench/Metal tương đương; không hỏng touch/pen/keyboard/USB-DP.

### M3 — iPadOS 16 KiB pages (rủi ro cao, lợi lớn)
- [ ] Thử profile iPadOS với `arch.page_size = 16384`, cập nhật patch series/prelink/DarwinBoot
      32 MiB/Data seed/signed root.
- [ ] Bỏ các hack 4 KiB: WeChat trampoline patch, giả định page size trong test/app.
- [ ] So sánh trước/sau (perf, app compat, độ ổn định); giữ fallback 4 KiB nếu hồi quy.
- **Đạt**: iPadOS 27.0.1 chạy 16 KiB ổn định ≥ các test M2, không regression WeChat/Flutter.

### M4 — Đồng bộ 2 chiều + dual-boot
- [ ] Đem tính tablet của iPadOS sang macOS nếu hữu ích (Focus Pen pressure, gesture/rotation,
      keyboard cover, USB-C DP, hướng dẫn bàn phím tiếng Việt).
- [ ] Thống nhất sleep/auto-rotation/brightness/keyboard auth giữa hai profile.
- [x] Dual-boot Android/iPadOS: slot A Android, slot B iPadOS, `unixnu` tách từ cuối `userdata`;
      script `scripts/dual-boot.sh`, runbook [`DUAL-BOOT.md`](DUAL-BOOT.md), kernel ưu tiên
      `unixnu`; test máy thật chờ flash.
- [ ] Bổ sung 8 GB/12 GB, Global/China vào ma trận test.
- **Đạt**: cả hai OS dùng chung driver không regression; có thể chọn OS khi flash/boot.

### M5 — iAuth trong image
- [ ] Port ABI iAuth cho 27.0.1 + 27.3; tích hợp 3 daemon + hooks + importer app vào image.
- [ ] Bỏ phụ thuộc Sileo/rootless `/var/jb` (hoặc giữ tương thích).
- [ ] Test: Apple Account + 2FA, iCloud, App Store tìm/mua/cài app universal, cài IPA,
      sign-out sạch, FairPlay import (tùy chọn), không log PII.
- **Đạt**: sign-in và tải/cài app từ App Store trên Pad 7 không cần Mac; self-test pass.

### M6 — iDroid UX + app mode
- [ ] IPA installer/share-sheet + shared folder.
- [ ] On-device/PC installer hấp thụ `fwprep` workflow (kể cả tải IPSW ~11 GB có resume).
- [ ] Thử build iDroid APK cho uke (Adreno 732) như bản no-flash; ghi rõ giới hạn.
- [ ] Docker test harness cho userspace/firmware prep.
- **Đạt**: cài IPA trực tiếp trên máy; có bản Android-app dùng thử; tài liệu rõ.

### M7 — Phát hành "1 bản của tôi"
- [ ] `tools/uke.sh build all`; version + `ota-changelog.json` (hoặc CHANGELOG.md).
- [ ] Release assets: iPadOS image, macOS image, iAuth bundle, checksum, recovery zip.
- [ ] `docs/INSTALL.md` + `docs/RECOVERY.md` + `docs/TEST-MATRIX.md`.
- [ ] Stress test: cold boot lặp, sleep nhiều ngày, Wi-Fi/BT/audio/pen/keyboard/USB, thermal.
- **Đạt**: người khác clone fork, build/flash theo docs, dùng được cả 2 OS + Apple Account.

## 5. Rủi ro & cách giảm

| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| 16 KiB pages làm gãy iPadOS (WeChat/Flutter, root policy, prelink) | Cao | Làm sau M2; giữ nhánh fallback 4 KiB; test lại app compat; so sánh từng bước |
| ABI XNU/framework lệch 27.0.1 (24A446) vs 27.3 (26C5035r) | Cao | Tách patch series/os profile; pin feed rõ ràng; test riêng từng OS |
| Inputs riêng tư (IPSW, firmware, owner seed, chip ID) | Trung bình | `local.toml.example` + `docs/SETUP-INPUTS.md`; CI secrets; không commit |
| iAuth dùng tweak injection/`/var/jb`, không có Sileo trên bare-metal | Trung bình | Thử 3 phương án injection; ưu tiên `DYLD_INSERT_LIBRARIES`/launchd; giữ `/var/jb` compat |
| FairPlay cần authorization của tài khoản (không tự sinh) | Thấp | Ghi rõ giới hạn; importer `.fpauth`; test app universal trước |
| Dữ liệu bị mất khi đổi OS/dual-boot | Cao | Backup GPT/partition; tách container; `RECOVERY.md`; mặc định không wipe userdata |
| Fork drift (nhiều fork, tác giả đơn lẻ) | Trung bình | `UPSTREAM.md` + sync script; ghi pin commit trong FEEDS/UPSTREAM |
| Cần macOS/Xcode runner cho kernel | Thấp | Kernel đã build trên Linux bằng `scripts/linux` + `tools/linux-runner.sh` (CI `ubuntu-latest`, matrix 2 profile); macOS chỉ còn cho `hdiutil`/package/seed-data-grow |

## 6. Việc làm ngay (M1 batch 1)

1. [x] Tạo branch `ruri/allinone` từ `origin/feat/macOS27`.
2. [x] Tạo `boards/ipados`, `boards/macos`, `scripts/use-board.sh`.
3. [x] Viết PLAN/FEATURE-MATRIX/UPSTREAM/BACKLOG.
4. [x] Push branch + mở issue checklist trên fork: <https://github.com/RuriMeiko/UniXNU-uke/issues/1>.
5. [ ] Chạy kiểm tra syntax + `porting-record.py check` nếu có core checkout.
6. [ ] Bắt đầu diff `UniXNU-uke-macOS/main` với `ruri/allinone` cho nhóm shared (drivers/package)
       và tạo commit đầu tiên "sync shared macOS fixes" (chưa đụng iPadOS config).

## 7. Tham chiếu

- iPadOS gốc: <https://github.com/Allenwdk/UniXNU-uke> · <https://unixnu.com/devices/uke>
- macOS gốc: <https://github.com/TongHuaQWQ/UniXNU-uke-macOS>
- Core: <https://github.com/UniXNU/UniXNU> · Docs build: <https://unixnu.com/building>
- iDroid: <https://github.com/tiann/iDroid> · docs: `repos/iDroid/docs/architecture.md`
- iAuth: <https://github.com/tiann/iauth> · docs: `repos/iauth/docs/architecture.md`, <https://iauth.cc/>
- Fork của tôi: `RuriMeiko/UniXNU-uke`, `RuriMeiko/UniXNU-uke-macOS`, `RuriMeiko/UniXNU`,
  `RuriMeiko/iDroid`, `RuriMeiko/iauth`
