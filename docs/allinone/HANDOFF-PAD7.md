# Bàn giao Xiaomi Pad 7 Global · 01/01/2027 23:45 · `daily62-apple` (Apple Clang 17 + LTO) + `mac-builder` 16-core/Xcode 26.3 + Focus Pen `M80p` BLE OK + `OPDTouchControl` v7 + Ultra-Smooth + Blueprint Dual Camera

## 01/01/2027 23:45 — `daily62-apple` sống trên Pad 7 + `mac-builder` 16 core + `OPDTouchControl` v7 + Ultra-Smooth + Kế hoạch Dual Camera (`OV13B10`/`OV08D10`)

- **Commit đã push lên GitHub:**
  - `RuriMeiko/UniXNU-uke-macOS` (`ruri/pad7-dual`): **`cd0a986`** (và fix test `pad7_perf_host_test.c` mới nhất).
  - `RuriMeiko/UniXNU-uke` (`ruri/allinone`): tài liệu này (`docs/allinone/HANDOFF-PAD7.md`).
- **Ảnh đang chạy sống trên `vendor_boot_b`:**
  - `/home/ruri-meiko/pad7-flash/vendor_boot-macos-daily62-apple.img` (`100,663,296 B`, SHA-256 `f798d37b3d622c97389ffa6bc7aca4d4d24176d2d40e71cff3baa3d640a0be6a`, kernel `kernel.macho` Apple Clang 17 + `BUILD_LTO=YES` SHA-256 `d3d612894cb0994c89f0a50d885e01cb3bd1a7da7445e3e3a52d46403ddae705`, TrustCache 7 module gồm đủ CDHash `bluetoothd` `0a15e3a7...` / `Pad7PenRadio` / `uke-screend`, `bluetooth=1`, `awdl=0`, `vsync=144`, `keyboard=1`, `acm=3 sep=3`, **tuyệt đối không chạm slot A / `userdata`**).
  - **Đường lui:** `vendor_boot-macos-daily61-apple.img`, `vendor_boot-macos-daily46.img` trong `/home/ruri-meiko/pad7-flash/`.
- **1. Máy build macOS 15.8.5 KVM vĩnh viễn (`ssh mac-builder`, ngang Mac Studio):**
  - Chạy trên AI server `100.95.184.91` (`/data/macos-builder/docker-compose.yml`), đã nâng lên **16 core (`CPU_CORES=16`, `JOBS=16`)**, 24 GB RAM, đĩa 140 GB.
  - **Đã khóa cứng bảo mật:** gỡ hoàn toàn cổng noVNC (`8006`) và VNC (`5900`) trên host, chỉ bind duy nhất **`100.95.184.91:2222:22/tcp`** nội bộ Tailscale.
  - **Toolchain đầy đủ:** **Xcode 26.3 (`17C529` + `iig` + `MacOSX26.2.sdk`)**, `llvm-tools 21.1.8` (`/opt/homebrew/opt/llvm` qua `micromamba`), `cmake`, `ninja`, `unifdef`, `dtc`, Python 3.12, toàn bộ 20/20 firmware Xiaomi Pad 7 + IPSW `26C5035r`. Incremental kernel build ~9 phút.
  - **Lưu ý quan trọng:** tuyệt đối KHÔNG dùng Linux LLVM-21 (`xnu-linux-toolchain`) để build `kernel.macho` cho Pad 7 (gây `PAC failure from kernel with IA key` ở `NativeAes`); luôn build bằng Apple Clang trên `mac-builder`.
- **2. Kết quả Auto-Test sống trên Pad 7 (vừa chạy 23:46 — PASS):**
  - Kernel: `Darwin 25.5.0 Fri Jan 1 18:03:33 +07 2027`, uptime > 3h, `kern.unixnu_next_boot: clear`, `kern.qbt_boot: 0`, `kern.unixnu_video_on: 1`, `kern.unixnu_sched_place: 123`, `kern.uke_pen_mode: 1`.
  - Bluetooth WCN6750: `State: On`, `v30619 c0`, `/usr/sbin/bluetoothd` chạy sạch (0 lỗi AMFI), Focus Pen `70:61:EE:B1:DC:B3` paired.
  - GPU: `Qualcomm Adreno 732 / Metal 3`, `NativeAdrenoMetalV2` + shader cache đã đồng bộ (`pad7-shader-sync.sh`), Chrome đang chạy hardware GPU (`enable-gpu-rasterization@1`, `enable-zero-copy@1`, `skia-graphite@2`).
  - Tiến trình cốt lõi đang chạy sạch: `OPDTouchControl` v7 (PID `5032`), `pad7-perfd` Ultra-Smooth (PID `13097`), `uke-screend` (PID `303`), `pad7-pen-hover` (PID `10350`), `bluetoothd` (PID `169`).
  - Host tests: `tools/pad7/run-opt-tests.sh` **7/7 PASS**.
- **3. Danh sách cần User test tay ngày mai (CHƯA TEST TAY):**
  - **[TEST 1] Xiaomi Focus Pen `M80p` (`0022:4d80`):**
    - *Đã xong:* Fix `BluetoothProbe.cpp` mask cả **EDL (bit 5)** + **LE 2M PHY (bit 8)** → `bluetoothd` vào `LE_READY_IDLE` + `enc-state: ON`, nút cuộn trên thân bút bấm ăn, `Pad7PenRadio` hoàn tất 15/15 bước `FE10/FE11/FE12` (pin 100%).
    - *Phát hiện mới từ `UniXNU-xiaomipad8pro` (nơi `M80p` đã viết/hover/lực nhấn ăn 100%):* `M80p` **KHÔNG dùng** gói cấu hình sóng `0x30/0x31/0x32` của `P81c`, mà chỉ cần màn ở **120 Hz** (`kern.unixnu_panel_hz=120`) + `BF 04=1` + `7b 1` (`kern.uke_pen_mode=1`). Mình đã tạm tắt `Pad7PenRadio` và đặt `120 Hz` + `mode=1`.
    - *Cách test ngày mai:* Hít bút `M80p` lên cạnh sạc 3 giây để bút reset khỏi cấu hình `P81c`, nhấc ra chấm/rê lên màn hình khi đang ở 120 Hz, rồi check `cat /var/log/pad7-pen-hover.log` xem có dòng `rawFrame` / `BLE HID rx` không. Nếu vẫn 0 `rawFrame`: kiểm tra `TouchProbe.cpp` SPI clock thực tế (`s->actualHz`, phải đạt **19.2 MHz** — ở 9.6 MHz Novatek không xuất trọn gói type-29!) và in log `type`/`payloadType` khi bút lại gần.
  - **[TEST 2] Độ mượt gói Ultra-Smooth (`pad7-perfd` + dọn daemon AI nền + animation):**
    - *Đã cài sống:* `pad7_perf_policy.h` AUTO nâng `touch_ms=600, frame_pct=82%, hold_ms=220ms` và học OPPO `#499` tự bung `frame_pct=95%, hold_ms=350ms` khi `gpu_busy >= 18%`; đã tắt daemon AI nền nặng (`mediaanalysisd`, `photoanalysisd`, `suggestd`, `parsecd`, `duetexpertd`, `triald`); rút ngắn animation `NSWindowResizeTime=0.08`, `springboard-show/hide=0.12`.
    - *Cách test ngày mai:* Mở System Settings chuyển tab liên tục, mở Launchpad/Spotlight, mở Chrome truy cập `https://rurimeiko.pages.dev` xem độ mượt & FPS (nếu vẫn chậm Spotlight thì bật `mdutil -i on /` index 1 lần cho `/Applications`).
  - **[TEST 3] `OPDTouchControl` v7 (từ OPPO Pad Mini `#444` bàn phím ảo thông minh + `#447` AirPlay Mirror):**
    - Đã build bằng Xcode 26.3 (`MacOSX26.2.sdk`) + cài sống `/Applications/OPDTouchControl.app`, lưu patch tại `tools/pad7/patches/oppo-touchcontrol-v7-pad7.patch`.
    - *Cách test ngày mai:* Chạm ô nhập liệu xem bàn phím ảo thông minh v7 tự bật/tắt, gõ phím (Feature Report 7), chống bật lại sau khi đóng.
  - **[TEST 4] Nút nguồn 1 lần ở màn khóa (`uke-screend` `926cc4e`):** xác nhận bấm 1 lần là hiện màn khóa ngay.
- **4. Kế hoạch & Blueprint kỹ thuật đã khảo sát xong cho Dual Camera Pad 7 (trước `OV08D10` + sau `OV13B10`, chụp ảnh & quay video):**
  - **Không cần đoán thanh ghi — đã tìm thấy 2 nguồn đối chiếu mở 100% khớp phần cứng SM7675 `uke`:**
    1. **Tầng phần cứng SM7675 (MIT, pure-C, đã live-proven 30 fps cả 2 cam trên Pad 7 thật):** `MuxYang/uke-woa-repository` (`drivers/uke-camera/src/{uke_camera_model.h,uke_camera_hw.{h,c},uke_camera_stage1_tables.h}`):
       - **Rear:** `OV13B10` (13 MP, `SENS_ID=0x560D42`, CCI0 `0x0AC15000` M1 Q1 SID `0x10`, CSIPHY1 `0x0ACE6000`, AF actuator `CN3927V` SID `0x0C`, modes `4208x3120@30` / `4208x2352@30` / `2104x1184@30`).
       - **Front:** `OV08D10` (8 MP, QUP1 SE0 I2C `0x00880000` SID `0x423`, CSIPHY4 `0x0ACEC000`, modes `3264x2448@30` / `3264x1836@30`).
       - **Pipeline DMA:** `CSIPHY -> CSID-Lite0 -> IFE-Lite0 (0x0ACCB000)` + `CPAS_TOP (0x0AC13000)` + `CAMCC (0x0ADE0000)` + `CAM_CESTA (0x0ADD7000)` + `GCC (0x00126000)` + `AOP CmdDb (0x81C60000)` + `APPS RSC (0x17A20000)` + `apps_smmu (0x15000000)` IFE SID `0x0800` (mask `0x0020`, bắt buộc khóa bằng `sm8550_apps_smmu_lock()` giống `BluetoothProbe`/`TouchProbe`).
    2. **Tầng macOS IOUserClient + CoreMediaIO Camera Extension (`CMIOExtension`):** `GuangYiDing/OPPO-Pad-Mini-macOS-Release` (`board/opd2515/package/Opd2515CameraService.cpp` + `tools/tablet/OPDCamera/{OPDCameraExtension.mm,OPDRaw10Isp.h,OPDRawHdIsp.h}`) — đã build trực tiếp bằng Xcode 26.3 trên `mac-builder`, xuất camera chuẩn macOS cho Photo Booth, FaceTime, Chrome, QuickTime quay video.
  - **Lộ trình triển khai phiên tiếp theo:**
    - *Chặng 1 (Kernel Read-Only Probe + CCI ID):* bọc `uke_camera_hw.{h,c}` vào `package/UkeCameraProbe.cpp` (chỉ chạy khi có boot-arg `uke-cam=1`, đọc `CCI_VER=0x10070000` + `OV13B10=0x560D42` + `OV08D10` ID, đảm bảo unwind sạch không chạm rail chia sẻ).
    - *Chặng 2 (Streaming IFE-Lite0 RAW10 Ping-Pong + `UkeCameraService` IOUserClient):* tái sử dụng đúng ABI shared-memory ring 16 MiB của `Opd2515CameraService.cpp`.
    - *Chặng 3 (`UkeCamera.app` CMIO Extension + ISP RAW10→NV12/BGRA + AE/AWB/AF):* port `OPDCamera` sang `UkeCamera` bằng Xcode 26.3 trên `mac-builder` → hiện cả 2 cam trước/sau trong mọi app macOS!

---

## 31/12/2026 23:45 — Hotfix `uke-screend` (bấm nguồn 1 lần ở màn khóa) + `Pad7PenRadio.app` (Focus Pen `M80p` BT TCC) + Upstream Sync + 2 PR ngược lên `TongHuaQWQ/UniXNU-uke-macOS`

- **Commit đã push lên GitHub:**
  - `RuriMeiko/UniXNU-uke-macOS` (`ruri/pad7-dual`): **`926cc4e`** (gồm `9b42fe1` Focus Pen `LE 2M PHY` fix, `f3c9c67` Linux CI kernel xanh 100%, `926cc4e` `uke-screend` dùng `powerdDisplayOn()`).
  - `RuriMeiko/UniXNU-uke` (`ruri/allinone`): tài liệu này (`docs/allinone/HANDOFF-PAD7.md`).
- **0. Máy build macOS KVM vĩnh viễn mới (`ssh mac-builder`) & Sản phẩm sẵn sàng:**
  - **Máy build macOS 15.8.5 KVM (`mac-builder`):** chạy trên server AI `100.95.184.91` (`/data/macos-builder/docker-compose.yml`, `dockurr/macos`, 8 core Xeon Gold 5416S, 24 GB RAM, đĩa 140 GB, noVNC `http://100.95.184.91:8006`, SSH `ssh mac-builder` cổng `2222` không cần mật khẩu, đã cài `Command Line Tools for Xcode-16.4` / `Apple clang 17.0.0`, đã tắt sleep).
  - **`uke-screend` bản vá triệt để (`926cc4e`, ĐÃ BUILD & CÀI SỐNG LÊN PAD 7):** SHA-256 `a6f81c335d1464fe2d01f570db5d40e9769d4fb117a6da041cb79f10340011df` (`/usr/local/libexec/uke-screend`), dùng `powerdDisplayOn()` đọc trực tiếp assertion `"display is on"` của `powerd` (chuẩn 100% cả khi ở màn khóa `OPDUnlock`/`loginwindow` `uid=0`) và bỏ gọi thừa `pmset displaysleepnow` sau 15 phút.
  - **Kernel `daily61` (đã build xanh 100% trên `ubuntu-latest` run `53009880787`):** lưu sẵn tại `/home/ruri-meiko/pad7-flash/daily61-linux/uke-kernel-min-linux/kernel.macho` (`139 MB`, SHA-256 `715001a8a1eabcd79fd2b5578a2100b6a5ff8c22dd27075345e30e55b5775a36`, đủ `bt-le2m`, `AppleAuthStore` PR #12, Wi-Fi 11ax, `daily60` Wake Boost). Có thể build thêm bản Full LTO trên `mac-builder` khi cài thêm Homebrew/toolchain, và pack `vendor_boot-macos-daily61.img` khi máy work online.
  - **OPPO Pad Mini `#444` (`OPDTouchControl` v7):** cần Xcode 26 (`macos26.0` Liquid Glass SDK) để rebase `OPDHidBridge.mm` & build lại `OPDTouchControl.app`.
- **1. Sửa dứt điểm lỗi bấm nút nguồn 2 lần ở màn hình khóa (`tools/screend/uke-screend.c`, đã cài sống `/usr/local/libexec/uke-screend`):**
  - **Nguyên nhân gốc:** ở `daily60`, `displayAsleep()` trả `0` khi `!consoleLoggedIn()` (`/dev/console` chuyển về `uid=0` lúc ở màn hình khóa `OPDUnlock` / `loginwindow`). Khi `powerd` tự ngủ màn khóa, `uke-screend` không đồng bộ `kern.unixnu_screen_off=1`, khiến lần bấm nguồn đầu tiên bị hiểu nhầm thành tắt màn (`0 -> 1`).
  - **Bản vá:** thay bằng `windowServerReady()` (chỉ né SkyLight lúc mới boot chưa có `WindowServer` + `loginwindow`, sau đó giữ đọc đúng `CGDisplayIsAsleep()` cả khi ở màn hình khóa `uid=0`). Đã build trên GitHub Actions `macos-15-intel` (`53001210498`, `29s`) và cài sống + restart `org.unixnu.uke-screend`.
- **2. Bọc `Pad7PenRadio.app` qua TCC Bluetooth (`tools/pad7/pen/{Info.plist,pad7-pen-radio.mm,org.unixnu.pad7-pen-radio.plist,build.sh}`):**
  - Đóng gói thành `/Applications/Pad7PenRadio.app` (`LSUIElement=true`, `NSBluetoothAlwaysUsageDescription`, `NSApplicationActivationPolicyAccessory`, chỉ set `CBManagerIsPrivilegedDaemonKey` khi `geteuid()==0`) chạy dưới Aqua LaunchAgent `/Library/LaunchAgents/org.unixnu.pad7-pen-radio.plist` (`gui/501`), gỡ bỏ LaunchDaemon root cũ.
  - **Kiểm chứng sống:** tiến trình `Pad7PenRadio` (uid 501) đã khởi chạy sạch không còn báo `central state=3 (Unauthorized)` — chỉ cần bấm **Allow** 1 lần trên hộp thoại Bluetooth của macOS là hoàn tất bắt tay BLE `FE10/FE11/FE12` cho Focus Pen `M80p`.
- **3. Workflow CI `build-pad7-tools.yml` (`.github/workflows/build-pad7-tools.yml`):**
  - Build `uke-screend`, `Pad7PenRadio.app` và `pad7-pen-hover` (target `-arch arm64`, deployment `14.0`) trên runner miễn phí `macos-15-intel` trong **~29 giây** (không cần đợi Mac Studio).
- **4. Kéo tối ưu từ upstream `TongHuaQWQ/UniXNU-uke-macOS` về `ruri/pad7-dual`:**
  - `1e6e16a`: `AppleAuthStore` PR #12 (`build-apple-auth-store.yml` + `apple-auth-store-inject.patch`, GSA headers `-20970`, `SecPKCS12Import`, 9 daemon XNU).
  - `3d75b53`: Wi-Fi 6 (`802.11ax`) link state từ upstream PR #4 vào `package/WifiNet.cpp` & `drivers/Ath12kWifi/` (giữ nguyên toàn bộ fix IOCTL `387/552/560/563` và kênh 5 GHz DFS).
- **5. Đã mở 2 PR đóng góp ngược lên `TongHuaQWQ/UniXNU-uke-macOS` (`main`, kèm ảnh chụp kiểm chứng sống):**
  - **PR #8 (WCN6750 Bluetooth):** `https://github.com/TongHuaQWQ/UniXNU-uke-macOS/pull/8` (`RuriMeiko:pr/wcn6750-bluetooth-smmu`).
  - **PR #9 (Qualcomm Iris VPU33 HW Video Decode):** `https://github.com/TongHuaQWQ/UniXNU-uke-macOS/pull/9` (`RuriMeiko:pr/iris-vpu33-hw-video`).
- **6. Kết nối USB local (`ruri-meiko-G5-GD`):** đã tạo profile NetworkManager `pad7-usb` (`ipv4.method disabled`, `ipv6.method link-local`) cho `enxacde48001122` và thêm `~/.ssh/id_ed25519.pub` vào Pad 7 → SSH trực tiếp `ruri@fe80::10b3:7383:f2d4:2d81%enxacde48001122`.

---

## 31/12/2026 17:35 — `daily60` (ĐÃ KIỂM CHỨNG COLD BOOT & WAKE TRÊN MÁY THẬT & PUSH SẠCH): Tối ưu cực hạn SM7675 (giữ nguyên TAL & 100% tính năng macOS)

- **Commit đã push lên GitHub:**
  - `RuriMeiko/UniXNU-uke-macOS` (`ruri/pad7-dual`): **`446ba6f`** (`pad7: daily60 SM7675 silicon extreme opt`, trên nền `daily59` `83bc779`, `git status` sạch).
  - `RuriMeiko/UniXNU-uke` (`ruri/allinone`): tài liệu này (`docs/allinone/HANDOFF-PAD7.md`).
- **Ảnh đang chạy (`vendor_boot_b`):** `/work/uke-macos/images/vendor_boot-macos-daily60.img` (`100,663,296 B`, SHA-256 `9c0a1cd936a20ae02009a2f4963e2956ef6fd0d17c00cc994933ce8fa5d52f78`, ramdisk `83,886,080 B`, `awdl=0`, `bluetooth=1`, `vsync=144`, `keyboard=1`, `acm=3 sep=3`, không chạm slot A / `userdata`). Kernel `kernel.macho` SHA-256 `aae9c2faec80cebc9e51f199ba56886d7165d35f2ab5eecbba8411986ea08da3`. Đường lui: `daily59`, `daily58`, `daily46`.
- **6 tối ưu cực hạn tầng silicon SM7675 (giữ nguyên TAL, Liquid Glass, hình nền động 4K, Bluetooth, Wi-Fi, 144 Hz, HW Video, Focus Pen):**
  1. **Instant Mac-like Wake Boost (`UkeSleep.cpp`, `AppleARMBacklight.cpp`, `CpuFreqProbe.cpp`, `GpuPowerProbe.cpp`):** xuất `uke_cpufreq_wake_boost(700)` & `uke_gpu_wake_boost(700)`, kích cả 3 cụm CPU (`1.90/2.61/2.80 GHz` + `L3 1.59 GHz`) lẫn GPU (`950 MHz`) ngay khi nhấn nút nguồn/mở nắp trước khi `WindowServer` vẽ khung đầu tiên.
  2. **Triệt nghẽn đảo ngược ưu tiên 3× A520 (`CpuFreqProbe.cpp`):** nâng `d0` (A520) lên `75%–100%` (`1.5–1.9 GHz`) khi cụm A720/X4 chịu tải nặng (`>=450/700`), hết tắc helper `launchd`/`XPC`/`cfprefsd` lúc TAL mở nhiều app cùng lúc.
  3. **Sửa GPU Adreno 732 ghim `950 MHz` khi rảnh (`GpuPowerProbe.cpp`):** tự hạ sạch về `lvl=3 (500 MHz)` khi tải thực `<4%`, giảm `early_wakes` từ `941 → 23`, giữ trần nhiệt mát để bung app không bị bóp.
  4. **Mở hết UFS 4.0 MCQ 8 hàng đợi (`NativeUfs.cpp`, `org.unixnu.pad7-silicon-tune.plist`):** `kern.unixnu_ufs_pipe=8`, `kern.unixnu_ufs_chunk_kb=512`, `kern.unixnu_ufs_spin=90` (đã cài lên `/Library/LaunchDaemons/org.unixnu.pad7-silicon-tune.plist`).
  5. **Bỏ spam khóa console & quét boot-args trên mọi lookup IOKit (`patches/xnu/uke-aes-stub.patch`, `ShengBattery.cpp`):** `fileset-wait` count = **`0`**, `battery-refresh` spam = **`0`**.
  6. **Đường ngủ/thức sạch `uke-screend` (`tools/screend/uke-screend.c`, đã cài `/usr/local/libexec/uke-screend`):** bỏ hoàn toàn `/usr/bin/sudo` (PAM/`opendirectoryd`) khi khóa màn (tự `setgid`/`setuid`), bỏ gọi SkyLight/TCC khi chưa login, giữ `CGDisplay` ấm 15p pin / 30p sạc (đèn nền `0 mW` tắt cứng, touch `0% CPU`) để bật dậy `<1 ms`.
- **Kiểm chứng sống ngay sau cold boot `daily60`:**
  - `t+0.1s` sau wake: GPU `lvl=3 (500) → lvl=9 (950 MHz)`, CPU `d0=1900 / d1=2611 / d2=2803 MHz`, `L3=1593 MHz`.
  - `t+2s` sau wake: GPU tự hạ sạch về `lvl=3 (500 MHz, 48.7°C)`.
  - `kern.unixnu_next_boot: clear: cell 04 -> 00 rc=0`, `kern.qbt_boot: 0`, `SPBluetoothDataType: State: On`, `SPDisplaysDataType: Qualcomm Adreno 732 / Metal 3`, `fileset-wait=0`, `battery-refresh=0`, 7/7 host tests PASS.

---

## 31/12/2026 16:55 — `daily59` (ĐÃ KIỂM CHỨNG COLD BOOT TRÊN MÁY THẬT & PUSH SẠCH LÊN GITHUB): Bluetooth WCN6750 gốc + Auto-Fastboot Guard + Graphics/Displays + ALS + Focus Pen `M80p`

- **Commit đã push lên GitHub:**
  - `RuriMeiko/UniXNU-uke-macOS` (`ruri/pad7-dual`): **`83bc779`** (`pad7: daily59 native WCN6750 Bluetooth, auto-fastboot guard, Graphics/Displays, ALS & Focus Pen BLE`, `git status` sạch).
  - `RuriMeiko/UniXNU-uke` (`ruri/allinone`): tài liệu này (`docs/allinone/HANDOFF-PAD7.md`).
- **Ảnh đang chạy (`vendor_boot_b`):** `/work/uke-macos/images/vendor_boot-macos-daily59.img` (`100,663,296 B`, SHA-256 `0de25ea4171ea1a38dbdcf50626ea5e862a9f5178b7f89894b9d292228455d57`, ramdisk `83,886,080 B`, `boot-args <1000 B`, `awdl=0`, **`bluetooth=1`**, `vsync=144`, `keyboard=1`, `acm=3 sep=3`, không chạm slot A Android / `userdata`, không `data-reset`). Kernel `kernel.macho` SHA-256 `80254bc23e63d0c37217308bee39744bf04ad3d08da6735ac8bb06c80657b9e2`. Runtime addon sạch: `/work/uke-macos/out/uke/macos-27.3-uke/uke-macos/runtime/template-addon-clean.bin` (`23` mục, `4,163,752 B`, SHA-256 `11214166978da489258e8ace075a1adaf09509b53dbe03f166a7160c34dce91d`). Trust cache: `owner-trust-bt1.bundle` (7 module). Đường lui: `daily58`, `daily56`, `daily46`.
- **Công thức build & đóng gói nhanh (tái tạo `daily59`):**
  - Build kernel trên `mydnc-mac` (~2m30s): `export PATH="$HOME/uke-macos-build/bin:/opt/homebrew/bin:$PATH:/opt/homebrew/opt/llvm/bin"` → `cd ~/uke-macos-build/UniXNU && ./unixnu defconfig uke-macos_defconfig -D ~/uke-macos-build/UniXNU-uke && MAKEFLAGS=-k ./unixnu build kernel -D ~/uke-macos-build/UniXNU-uke`.
  - Đóng gói payload + `vendor_boot_b` trên Linux (chạy tại `/work/uke-macos/core` với `--out /work/uke-macos/out`, `UNIXNU_DTB=~/uke-backup/uefi-stock/live.fdt`, `UNIXNU_UNIQUE_CHIP_ID` từ `~/.config/uke-pad7/chip-id`, `--gpu-addon .../template-addon-clean.bin`, `--owner-trust-cache .../owner-trust-bt1.bundle`, `--kernel-arg=awdl=0 --kernel-arg=bluetooth=1 --kernel-arg=gpu-metal=2 --kernel-arg=native-ufs-mcq=1`).
  - Nạp chỉ `vendor_boot_b`: `fastboot flash vendor_boot_b <img.img> && fastboot set_active b && fastboot reboot` (tuyệt đối không chạm slot A / `userdata`).
- **1. Bluetooth phần cứng WCN6750 gốc (`State: On`, `bluetooth=1` tự bật khi cold boot):**
  - **Nguyên nhân gốc đã giải quyết dứt điểm:**
    1. `scripts/build-qca-bluetooth.py`: builder duy nhất không bỏ `BITCODE_FLAGS` (`-flto=full`) và thiếu `-mno-implicit-float -mgeneral-regs-only` → `libQcaBluetooth.a` bị phát thành LLVM bitcode (và phát lệnh NEON `q0..q1` trong EL1 `CPACR_EL1.FPEN=0`). Đã strip `BITCODE_FLAGS` (xuất Mach-O `arm64e` gốc khớp `kernel_target.py::native_arguments()`) + ép `-mno-implicit-float -mgeneral-regs-only` (0 lệnh FP/NEON).
    2. `package/BluetoothProbe.cpp`: chuyển sang `AppsSmmuLock.h` (`sm8550_apps_smmu_lock()` giống `UkeAudioProbe`/`UkeSensorRpc`/`QcomDwc3`), mở rộng map APPS SMMU lên `0x100000` (chứa đủ context bank 70 tại `0xc6000`), cấp phát DMA qua `IOBufferMemoryDescriptor::inTaskWithPhysicalMask(..., 0xfffffff000ULL)` + `prepare()`, truyền `bt.smmu.va` trực tiếp vào `srd`/`swr`, đợi `native_gpu_addon_stage >= 1` trước `qbt_transport_init`.
    3. `package/UkeUsbBoard.cpp`: dời `AppsSmmuLock` khỏi `voteRails()` lúc boot USB sang chỉ khóa trong `uke_wcn_power_get`/`uke_wcn_power_put` và hỗ trợ opt-out `bt-rails=0`.
  - **Kiểm chứng sống ngay sau cold boot (`daily59`):**
    - `kern.qbt_boot: 0`, `kern.qbt_firmware: BTFW.MOSELLE.1.2.0-00268.2-PATCHZ-1.76686.25 NVM_LABEL:BTFW.MOS` (nạp đủ 118 KB qua QUP1 SE2 DMA 3 Mbaud, 0 lỗi).
    - `system_profiler SPBluetoothDataType`: `Address: 3E:50:5E:BA:52:AF`, **`State: On`**, `Firmware Version: v30619 c0`, `Transport: UART`, đủ `HFP AVRCP A2DP HID LEA AACP GATT SerialPort SCO`.
- **2. Auto-Fastboot Guard chống boot-loop (`BootResetCore.h`, `BootReset.c`, `UkeNextBoot.c`, `UkeSleep.cpp`, `pad7-perfd.c`):**
  - `BootReset.c` cache cố định 4 vùng SPMI (36 KiB) qua `ml_io_map()` với `LCK_MTX_DECLARE`, bỏ hoàn toàn `ml_io_unmap()` (triệt deadlock `kernel_map` cũ).
  - `UkeSleep.cpp::registerPsciHaltRestart()` tự động ghi đồng bộ PMIC SDAM `0x48 = 0x04` (`<1 ms`, opt-out qua `auto-fastboot=0`); nếu boot lỗi sớm, Pad 7 tự rớt thẳng vào Fastboot. Khi vào macOS khỏe, `pad7-perfd` tự gỡ ở giây +15 (`kern.unixnu_next_boot: clear: cell 04 -> 00 rc=0`, hỗ trợ cả `0` và `1`).
- **3. System Report → Graphics/Displays (`package/GpuPowerProbe.cpp`):**
  - Tạo node `IOService` tên `"sgx"` sạch theo upstream `UniXNU-sheng` (không ghi đè `device_type`/`IOClass`, opt-out `sgx-node=0`), gắn `model = "Qualcomm Adreno 732"` và `gpu-core-count = 4`.
  - **Kiểm chứng sống (`system_profiler SPDisplaysDataType`):** `Qualcomm Adreno 732 / Type: GPU / Total Number of Cores: 4 / Metal Support: Metal 3`.
- **4. Dọn sạch script nền tự thêm, hết chớp đen lúc đăng nhập & ALS Auto-Brightness / True Tone:**
  - `template-addon-clean.bin` gỡ bỏ sạch `report.sh`, `usb-net.sh`, `wifi-join.sh`, `wifi-watch.sh`, vòng `ping` vô hạn và `killall Dock` (nguyên nhân chớp đen màn hình sau khi đăng nhập); giữ `setup.sh` chạy 1 lần rồi thoát (SSH + `usbdesc` cho USB NCM `05ac:1905` + mount AppCryptex). Kiểm chứng sống: **0 script nền thừa (`ZERO STRAY SHELL SCRIPTS!`)**, cold boot vào SSH trong **~55 giây**.
  - `pad7-perfd.c` + `Pad7Control.m`: bật **ALS Auto-Brightness** trực tiếp từ cảm biến ánh sáng ADSP + công tắc bật/tắt trên thanh menu + True Tone.
- **5. Xiaomi Focus Pen `M80p` (`ShengBattmgr.c`, `tools/pad7/pen/{UkePenRadioProtocol.{h,c},pad7-pen-radio.mm,calibration-uke.ini}`):**
  - Nới gate đọc MAC sạc bút trong `ShengBattmgr.c` cho `BmPenReverseState` `1..3` (`M80p`); nạp `calibration-uke.ini` OEM và thêm daemon BLE `pad7-pen-radio` cho bắt tay `FE10/FE11/FE12` (`M80p`/`P81c`).
  - **Ghi chú nhỏ kế tiếp cho `pad7-pen-radio`:** trên macOS 27.3, `bluetoothd` yêu cầu TCC (`kTCCServiceBluetoothAlways`) nên CLI binary không có `Info.plist` bị trả `central state=3 (Unauthorized)`; cần bọc `pad7-pen-radio` thành `.app` có `NSBluetoothAlwaysUsageDescription` chạy dưới LaunchAgent user (`gui/501`) để bấm Allow 1 lần trong macOS là hoàn tất tự bắt tay bút `M80p`.
- **6. Kiểm chứng tổng thể sống trên `daily59` (cold boot):**
  - `kern.unixnu_next_boot: clear: cell 04 -> 00 rc=0`, `kern.qbt_boot: 0`, `kern.unixnu_video_on: 1`, `kern.unixnu_panel_hz: 144`, `SPBluetoothDataType: State: On`, `SPDisplaysDataType: Qualcomm Adreno 732 / Metal 3`, `ZERO STRAY SHELL SCRIPTS!`, nhiệt pin `36.0°C`, 7/7 host tests PASS (`tools/pad7/run-opt-tests.sh`).

---

## 31/12/2026 13:40 — `daily46` (ĐÃ KIỂM CHỨNG TRÊN MÁY THẬT & PUSH SẠCH LÊN GITHUB): XNU RELEASE-Parity + Focus Pen `M80p` + HyperOS Dynamic Island (`Pad7Island`)

- **Ảnh đang chạy (`vendor_boot_b`):** `/work/uke-macos/images/vendor_boot-macos-daily46.img` (`100,663,296 B`, SHA-256 `e66790e004f78769506e2e1ef6b21bdc48eef1fa63556cbc074b54ff6891cc35`, `boot-args <1000 B`, `awdl=0`, `vsync=144`, `keyboard=1`, `acm=3 sep=3`, `no unixnu partition`, không `data-reset`). Kernel `kernel.macho` (`136 MB`, giảm 8 MB debug overhead, SHA-256 `3c889f37d2882a3223fb767ac03a17e524e83a9f47e3901a820d23348026d833`). Đường lui: `daily45`, `daily43`, `daily40`.
- **1. Tối ưu XNU RELEASE-parity & triệt điểm nghẽn nền (`worktrees/macos-orig` `1eb5048`, `core` `1a34da9`):**
  - `patches/xnu-12377/macos-perf-strip-dev-overhead.patch`: gỡ `mach_assert`, `proc_ref_debug`, `config_vnguard`, `sched_hygiene_debug`, `config_debug_syscall_rejection` khỏi `MASTER.arm64.bcm2837`; sửa `osfmk/ipc/ipc_port.h:203` (`#if MACH_ASSERT`, thu `struct ipc_port` 160 B → 144 B, bỏ `btref_get` mọi Mach port); thêm `STATIC_IF_KEY_DEFINE_FALSE(mach_assert)` trong `osfmk/kern/debug.c` (NOP 0-chi-phí).
  - `core/scripts/build-libpthread-kernel.py` (đã cập nhật `tools/pad7/patches/core-pad7.patch`): đổi `-DMACH_ASSERT=1 -DDEBUG=1` → `-DMACH_ASSERT=0 -DDEBUG=0`.
  - `package/ShengEthernet.cpp` & `package/WifiNet.cpp`: port fix `<=4B GET len` + IOCTL `387/552/560/563` → **0 lỗi Wi-Fi IOCTL trong `dmesg`**, `configd` = **`0.0% CPU`**, `audiomxd` = **`0.0% CPU`**.
  - `patches/xnu/uke-heartbeat.patch`, `package/GpuPowerProbe.cpp`, `package/CpuFreqProbe.cpp`: giảm spam log 2s → 15s/30s, chặn `panelOff` `rec_chg` đảo xung; lưu bền vững `vm.shared_region_unnest_logging=0` và tắt IPv4 DHCP trên `en1` (giữ IPv6 USB NCM) trong `tools/pad7/tune/`.
  - Giữ nguyên `keyboard=1` trong `board.toml` cho bao phím nam châm Pogo (`nanosic,803`).
- **2. Xiaomi Focus Pen thường (`M80p`, 8192 mức lực) & Pro (`P81c`, 16384 mức lực):**
  - **Kernel:** port PMIC GLINK 9 trường sạc bút không dây (`0x64, 0x48, 0x63, 0x6a, 0x61, 0x62, 0x6b, 0x5f, 0x60`) trong `ShengBattmgr.{h,c}` & `ShengBattery.cpp` → xuất sống `UkePenPower` + `UkePenPowerState` trên IORegistry (`Docked`, `Charging`, `Percent`, `PlacementError`, `TxState`, `TxVoltage`, `TxCurrent`, `Reverse`, `Address`).
  - **Touch/Stylus SPI + macOS HID Pen (`kDevStylus` kiểu OPPO Pad Mini):** `NvtProtocol.{h,c}` (`nvt_set_pen_scan(c, mode)` hỗ trợ `1=M80p`, `2=M81`, `3=P81c`), `NvtTouchCore.{h,c}` (chống tì tay khi bút lại gần), `TouchProbe.cpp` + `UkePenFrameSysctl.c` (`kern.uke_pen_mode` đổi chế độ nóng không cần reboot, `kern.uke_pen_frame`, `kern.uke_pen_hover`), và `NativeHidInput.cpp` + `HidInputProbe.cpp` tạo thiết bị HID Pen chuẩn macOS **`Xiaomi Focus Pen Digitizer` (`05ac:0267`, Report ID 8, `UsagePage 0x0d, Usage 0x02/0x20`, `Built-In`, `DisplayIntegrated`, `displayUUID`)** — đã kiểm chứng sống Apple DriverKit `AppleUserHIDEventDriver` tự match (`SupportedHIDEventMask=2048`, đầy đủ Tip/Barrel/InRange/X/Y/16383 Pressure/±60° Tilt).
  - **Userspace (`tools/pad7/pen/`):** `pad7-pen-hover` (`/usr/local/libexec/pad7-pen-hover` + `/usr/local/share/pad7/calibration-uke.ini`, LaunchDaemon `org.unixnu.pad7-pen-hover`) tích hợp lõi Apache-2.0 `piano-pen-core` (`vendor=1` M80p 8192 mức lực & `vendor=3` P81c 16384 mức lực), có listener BLE Report5 (`0022:4d80` / `0022:5081`) + fallback chạm bảng khi chưa ghép BLE, chạy nền chỉ **`0.2% CPU`**.
- **3. HyperOS-style Liquid Glass Dynamic Island (`tools/pad7/island/`, `Pad7Island.app`):**
  - App AppKit/CoreAnimation thuần native (`126 KB` arm64, `/Applications/Pad7Island.app`, LaunchAgent `org.unixnu.pad7-island`), **100% event-driven (`0.0% CPU` & 0 GPU frame khi ẩn)**.
  - Viên thuốc kính đen obsidian + hiệu ứng lò xo 144 Hz + bút Xiaomi Focus Pen vẽ vector + vòng pin % + tự đóng gói cảnh báo: hít bút vào sạc không dây / đầy pin / tháo bút / lệch vị trí bút (`IONotificationPort` trên `ShengBattery`), cắm/rút sạc nhanh, gắn/tháo bao phím nam châm (`IOHIDManager`), bật/tắt Tiết kiệm pin, và CLI test `--notify pen-charge|pen-detach|pen-error|charger|keyboard|lpm`.
- **4. Kiểm chứng sống sau boot `daily46`:**
  - `configd=0.0%`, `audiomxd=0.0%`, `uke-screend=0.0%`, `Pad7Island=0.0%`, `pad7-pen-hover=0.2%`, nhiệt pin `39.0°C`, `dmesg` lỗi Wi-Fi IOCTL `387/552/563` = `0`, `kern.uke_pen_mode=1`, `UkePenPower` đọc sống từ PMIC GLINK.

---

## 31/12/2026 12:00 — `daily45` (ĐÃ PUSH SẠCH LÊN GITHUB ĐỂ LÀM REMOTE): Bàn phím ảo Kernel HID (`NativeHidInput` Feature Report 7) + Fix nóng 55°C khi rảnh (`GpuPowerProbe` & `CpuFreqProbe`)

### 0. Điểm vào cho máy Remote (Clone & tiếp tục ngay)
- **Repo chính (board + kernel patches + toàn bộ tools/pad7 + patch mọi repo ngoài):**
  - `git clone -b ruri/pad7-dual git@github.com:RuriMeiko/UniXNU-uke-macOS.git`
  - Toàn bộ thay đổi ngoài repo này đã được đóng gói sẵn trong `tools/pad7/patches/` (xem `tools/pad7/patches/README.md`):
    - `core-pad7.patch` (base `TongHuaQWQ/UniXNU@daafee3`)
    - `darwinboot-pad7.patch`, `genispi-dma-irq.patch`, `ramblock-zerocopy-4m.patch`
    - `nativemetal-pad7.patch` (base `UniXNU/NativeMetal@2ff51c4`, gồm 8 commit từ `night/integration` + A732 `tu_autotune` + UBWC-UCHE fix + `com.apple.metalfe`)
    - `oppo-touchcontrol-pad7.patch` (base `GuangYiDing/OPPO-Pad-Mini-macOS-Release@fa619d5`, gồm `OPDTouchControl` v6 + `OPDUnlock` Liquid Glass đa ngôn ngữ)
- **Repo tài liệu & handoff:**
  - `git clone -b ruri/allinone git@github.com:RuriMeiko/UniXNU-uke.git` → đọc `docs/allinone/HANDOFF-PAD7.md`.
- **Nguyên tắc cứng khi làm tiếp:**
  - Tuyệt đối **KHÔNG chạm slot A (Android) hay `userdata`** — chỉ ghi `vendor_boot_b` / phân vùng `unixnu`.
  - Luôn truyền **`awdl=0`** khi `pack.sh` (`awdl=1` gây panic khi boot).
  - Giữ **Liquid Glass (`reduceTransparency=0`) + Hình nền động 4K + 144 Hz + HW Video (`kern.unixnu_video_on=1`) + `AppleAuthStore` + `ShengAudio` + `OPDUnlock` + `OPDTouchControl`** đang bật.
  - Không bao giờ commit secrets, mật khẩu, PIN, Wi-Fi PSK hay firmware độc quyền Apple/Qualcomm.

### 1. Trạng thái máy thật `daily45` (đang chạy trên `vendor_boot_b`)
- **Ảnh đang chạy (`vendor_boot_b`):** `/work/uke-macos/images/vendor_boot-macos-daily45.img` (`100,663,296 B`, SHA-256 `74ef12081a4b9386b9769399f86e578c80c49984e68b22c98d680f61c2d7a762`, `boot-args 995 B`, `awdl=0`, `vsync=144`, `no unixnu partition`, không `data-reset`). Kernel SHA-256 `b407e610f78a29ffa521b2400851ad30b306f33741bb52c34444ccbd61908d08` (`ubsan_minimal=0`). Đường lui: `daily43`, `daily40`, `daily39`, `daily38`.
- **Fix bàn phím ảo nhập mật khẩu hộp thoại Allow Admin (`worktrees/macos-orig` `3bfdb9a`, `oppo-pad-mini` `1921432`):**
  - Thêm Feature Report ID 7 (8 byte `[mods, 0, k0..k5]`) vào `drivers/ShengHidInput/NativeHidInput.cpp` (`setReport()` phát thẳng Boot Keyboard Report 1 vào `IOHIDEventDriver` ngay trong kernel, vượt Secure Keyboard Entry của `SecurityAgent` / Allow Admin / Keychain / `sudo`).
  - Nâng cấp `OPDTouchControl` v6 (`/work/uke-macos/apps/OPDTouchControl-pad7-v6.tgz`, đã cài vào `/Applications/OPDTouchControl.app`) gửi phím ảo trực tiếp qua `IOHIDDeviceSetReport` Feature Report 7 vào `Offline HID input probe` (`05ac:024f`), tự động fallback Quartz nếu chạy trên kernel cũ.
  - **Kiểm chứng sống:** `test_hid7` gọi `IOHIDDeviceSetReport` 9 byte & 8 byte đều trả `0x00000000` (`kIOReturnSuccess`).
- **Fix máy để treo nóng 55°C & khựng (`worktrees/macos-orig` `9611aa7`):**
  - `package/GpuPowerProbe.cpp`: không cho khung vẽ nền nhẹ (`busy=0%`, không chạm màn) kích `displayBound`/`lightActive` ghim Adreno 732 ở `950 MHz (lvl=9)`. Khi chạm màn hoặc tải GPU ≥20% vẫn nhảy thẳng `950 MHz` tức thì (`<4ms`).
  - `package/CpuFreqProbe.cpp`: chặn khung nền nhẹ kích `framing=true` vĩnh viễn ghim `L3=1593 MHz` / `DDR5X tier 2` / `A720 2.61 GHz` / `X4 2.80 GHz`; nâng ngưỡng `highBusy` lên `700` (giữ boost 100% tức thì khi chạm/mở app).
  - **Đo sống trên `daily45` sau boot 2 phút (khi rảnh):** GPU hạ từ `950 MHz (lvl=9)` → **`500 MHz (lvl=3)`**, nhiệt hạ `65.0°C → 55.9°C → 50.7°C → 49.1°C` (`therm_caps=0`), CPU hạ `d0=787 / d1=1401 / d2=1459 MHz` (`d2_busy=0`, `mem_tier=1`), CPU nền ≤ `0.5%`, `Swap = 0.00 MiB`, RAM trống `3.35 GiB`.
- **Chrome Stable `159.0.8154.113`:** đã cài lại bản chính chủ từ kênh Stable của Google; lưu ý Chrome 159 bật Skia Graphite/Dawn mặc định nên cần mở kèm `--disable-skia-graphite --disable-features=SkiaGraphite --use-gl=angle --use-angle=metal` để tránh `GraphiteDawnCache` đốt CPU GPU.
- **Việc kế tiếp trên máy Remote:**
  1. Mở khóa Pad 7 và kiểm chứng trực tiếp **gõ mật khẩu Allow Admin bằng phím ảo** (`OPDTouchControl` v6 → kernel HID Report 1) + đo tốc độ mở app hằng ngày (Settings, Safari, Chrome, Calculator, Calendar, Activity Monitor) và nhiệt độ sau 5–10 phút dùng thực tế.
  2. Nếu Chrome chạy cờ `--disable-skia-graphite` mượt hẳn, đóng gói 1 app launcher gọn (không phá chữ ký `/Applications/Google Chrome.app`) vào `tools/pad7/ux/`.
  3. Khi người dùng xác nhận mọi thứ đạt, build 1 bộ **Master Clean-Install** duy nhất (`vendor_boot-macos-master.img` + `master-userland.tgz` cài 1 phát gồm `uke-screend`, `pad7-perfd`, `Pad7Control.app`, `OPDTouchControl.app` v6, `OPDUnlockPlugin.bundle`, `AppleAuthStore`, `pad7-tune.sh silicon-daemons install` + `lean-8gb apply --deep` + `mode auto`).

---

## 31/12/2026 01:20 — `daily43` + Chốt commit toàn bộ thay nóng (sẵn sàng build Master Clean-Install)

- **Ảnh đang chạy (`vendor_boot_b`):** `/work/uke-macos/images/vendor_boot-macos-daily43.img` (`SHA-256 fd4310f3419b128f7a9b8eff52e680dae74c1b99db0a3139cd73c144f467e88d`, `boot-args 995 B`, tuyệt đối không chạm slot A Android / `userdata`).
  - **Kernel `daily42` (`kernel.macho` SHA-256 `ecb6f67d1a910d0ff362c38f0ecf9e4b61caf805a65facd01e90c158cb1cb41d`):** `BUILD_LTO=YES`, tắt sạch `UBSAN_MINIMAL_RUNTIME` + `lock_stats`/`iokitstats`/`iotracking`/`config_iotrace`/`config_memory_microstackshot`/`importance_trace`, bật `EL1 FEAT_SSBS2` (`S3_3_C4_C2_6`), và port 4 bản vá upstream (`macos-gpu-bundles-sandbox-map`, `macos-locationd-state-deadlock`, `macos-materialize-library-apple`, `opd2404-pmap-batch-wimg-flush`). Kết quả đo thực tế: syscall **`0.44 µs`**, `libsystem_kernel.dylib` trong `WindowServer` giảm **`38.6% → 4.4%`** (**8,8×**).
  - **GPU `daily43` (`NativeAdrenoMetalV2` SHA-256 `520e1da6857458a854e542a152fd6886dc3ac27933b68cf5a5d3e2b3f5482da9`, `CDHash 6af45d6d4463b1e0dc1b629f4fe08ea3e4f0b278`, qua kiểm PAC `513 blr / 58 br / 47 jt`):** sửa lỗi Mesa NIR/IR3 trước đây bị build `-O0` debug → `--buildtype=release -Doptimization=3` + SM7675 ISA (`armv8.5-a+fp16+dotprod+rcpc+lse+flagm`) + ThinLTO + 8 commit tối ưu từ `origin/night/integration` (kể cả `tu_autotune` mở rộng sang Adreno 732 và constant-memory shader specialization). Kết quả đo thực tế: CPU `NativeAdrenoMetalV2` trong `WindowServer` giảm **`15.4% → 6.8%`** (**~3×**).
- **Bảng chốt Commit toàn bộ thay nóng trên mọi repo (0 thay nóng bị bỏ sót):**
  - `worktrees/macos-orig` (nhánh `ruri/pad7-dual`, sạch `git status`):
    - `aad6771` — `daily42` XNU kernel (no-UBSAN, LTO, EL1 `FEAT_SSBS2`, 4 patch upstream).
    - `b01dba2` — `daily43` `build-nativemetal-v2.py` (Mesa `-O3` + SM7675 ISA + ThinLTO).
    - `3aab829` & `56eb293` — `uke-screend` sửa kẹt 8.9s/self-wake/double-wake + cửa sổ bật lại tức thì 0.6ms trong 2s; `pad7-perfd` hạ sàn frame `AUTO` (`55ms/55%/75ms`) cho mát máy với hình nền động 4K.
    - `d8a32ec` — gộp toàn bộ thay nóng live vào bộ cài tái tạo được: `tools/pad7/tune/pad7-tune.sh` (`silicon-daemons install|uninstall|status`, mở rộng `lean-8gb` có thể hoàn tác), `org.unixnu.pad7-silicon-tune.plist` (`kern.unixnu_ufs_spin=35`, giảm 82–94% lần ngủ IRQ UFS 4.0), `org.unixnu.shader-cache-sync.plist` + `pad7-shader-sync.sh` (đồng bộ 2 chiều ~2.900 IR3 shader giữa `/private/var/ngpu` ↔ `/private/var/tmp`), `tools/pad7/boot/wifi-watch.sh` (ngủ 60s khi `en0` đã có IPv4), cập nhật `core-pad7.patch` & `oppo-touchcontrol-pad7.patch`. Đã chạy `tools/pad7/run-opt-tests.sh`: **7/7 PASS**.
    - `daa097e` — lưu đầy đủ `genispi-dma-irq.patch`, `ramblock-zerocopy-4m.patch`, và công cụ đo `diskbench.c`/`diskdog.c`/`wakebench.c`.
  - `/work/uke-macos/nm/NativeMetal` (nhánh `ruri/uke-merge`, sạch `git status`):
    - `8fa434c` — 8 commit tối ưu từ `origin/night/integration` + Adreno 732 `tu_autotune` + `com.apple.metalfe` probe.
  - `/work/uke-macos/core` (nhánh `ruri/pad7-core`):
    - `ac23f61` — truyền `XNU_UBSAN_MINIMAL_RUNTIME` trong `scripts/build-xnu-4k-baseline.sh`, hỗ trợ cụm `M` trong `devicetree.py` và include `kits/uke` trong `build-arm-driver.py`.
  - `/work/uke-macos/ref/oppo-pad-mini` (nhánh `ruri/pad7-fixes`, sạch `git status`):
    - `6d00090` — `OPDHidBridge.mm` (cảm ứng Pad 7 + Quartz keyboard), `build_uke.sh` (ký `designated => identifier` giữ quyền Accessibility), `OPDFocusMonitor.swift` v5 (chặn bàn phím ảo tự bật trên ô bảng Activity Monitor và `AXGroup`/`AXWebArea` của Chrome), `OPDPinPadView.swift` (màn khóa Liquid Glass đa ngôn ngữ).
- **Công thức build 1 bản Master Clean-Install cuối cùng (khi test xong hết):**
  1. Build sạch từ `worktrees/macos-orig` (`daa097e`) + `core` (`ac23f61`) + `NativeMetal` (`8fa434c`) + `oppo-pad-mini` (`6d00090`) trên `mydnc-mac`.
  2. Đóng gói 1 ảnh `vendor_boot-macos-master.img` (chỉ ghi `vendor_boot_b`, không chạm slot A / `userdata`) kèm `owner-trust.bundle` chứa CDHash của `NativeAdrenoMetalV2`, `ShengAudio.driver`, `AppleAuthStore` (3 binary 16K), `usbdesc`.
  3. Đóng gói 1 gói userland cài 1 phát (`master-userland.tgz`): `uke-screend`, `pad7-perfd`, `Pad7Control.app`, `OPDTouchControl.app` v5, `OPDUnlockPlugin.bundle`, `AppleAuthStore` (`libunixnu_apple_auth_store.dylib` + `unixnu-anisetted` + `unixnu-sapd` + FairPlay engines), `pad7-tune.sh` chạy `silicon-daemons install` + `lean-8gb apply --deep` + `mode auto`.
- **3 điểm nhỏ đang chờ người dùng xác nhận trước khi bấm nút build Master cuối:**
  1. Chrome 159 Canary ép Dawn/Graphite (cài Chrome Stable chính thức hoặc tạo launcher `--disable-skia-graphite`).
  2. Hộp thoại cho phép Admin báo sai mật khẩu khi nhập bằng phím ảo → **đã tìm ra nguyên nhân gốc (`CGEventPost` bị chặn bởi Secure Input) và fix qua Kernel HID Feature Report 7 ở `daily45`**, chờ test xác nhận thực tế.
  3. Kiểm tra lại chu kỳ ngủ/thức + cảm giác mượt sau bản `uke-screend`/`pad7-perfd` mới (và ảnh chụp viền slider độ sáng/âm thanh nếu nghi lỗi shader).

---

## 30/12/2026 21:05 — `daily40`: Tích hợp trọn bộ App Store (`AppleAuthStore` 16K + dung lượng `/` + bypass sạc cứng) + Google Chrome arm64 + Fix dứt điểm bàn phím ảo Activity Monitor

- **Ảnh đang chạy (`vendor_boot_b`):** `/work/uke-macos/images/vendor_boot-macos-daily40.img` (`100,663,296 B`, SHA-256 xem tại `/work/uke-macos/images/daily40.sha`). Kernel SHA-256 `d5ab08eadeef3ecaca1d97408812567d58516332705c037b30fb5f94fcd3785e` (`no unixnu partition`, tuyệt đối không chạm slot A Android / `userdata`). Đường lui nguyên vẹn: `daily35`–`daily39`.
- **IPv6 USB NCM hiện tại trên `ruri-meiko@100.87.179.8` (`enxacde48001122`):** `fe80::10b3:7383:f2d4:2d81%enxacde48001122` (MAC `ac:de:48:33:44:55`).
- **Bộ 3 App Store / Apple ID (`AppleAuthStore` 16K) + dung lượng gốc `/` (`worktrees/macos-orig` commit `46e6ad2`):**
  - Áp đủ 3 bản vá XNU từ `TongHuaQWQ/UniXNU-uke-macOS` `v1.1.0`: `apple-auth-store-inject.patch`, `csops-entitlements-teamid.patch`, `macos-rootfs-statfs-data-space.patch` (giữ nguyên toàn bộ patch scheduler SM7675).
  - Nạp đủ 3 CDHash 16K vào `owner-trust.bundle` (`b509354b...`, `91a2f303...`, `566c6f3d...`) cùng `NativeAdrenoMetalV2` (`7de2f9d9...`, PR `#153`/`#155`) và `ShengAudio.driver` (`bfde72d6...`).
  - Cài đủ userland trên Pad 7: `/Library/Application Support/UniXNU/AppleAuthStore/libunixnu_apple_auth_store.dylib`, `/usr/local/bin/unixnu-anisetted` (`:6969`, `org.unixnu.anisetted`), `/usr/local/bin/unixnu-sapd` (`:8099`, `org.unixnu.sapd`), 2 thư viện FairPlay (`libCoreFP.so`, `libstoreapi.so`) tại `/private/var/db/unixnu-auth/fp-engines/`, và cờ `auth_native_mode.txt=fast` + `cdpd_guard.txt=0`.
  - **Kiểm chứng sống:** `df -h /` báo `110Gi / 102Gi avail` (khớp `/System/Volumes/Data`); `unixnu-anisetted` & `unixnu-sapd` (`sap_available: true`) chạy ổn định; XNU đã tự inject `libunixnu_apple_auth_store.dylib` vào `appstored`, `apsd`, `nehelper`, `cloudd`, `installcoordinationd`.
- **Bypass sạc cứng (`kern.unixnu_charge_limit`):**
  - Port `ShengBattery.cpp` + `ShengBattmgr.{c,h}` + `UkeDpu9Sysctl.c` (`XM_PROP_NIGHT_CHARGING 0x37`, mặc định `100%`, hỗ trợ `0` hoặc `60..100`). Kiểm chứng sống: `kern.unixnu_charge_limit: 100`, nhiệt pin mát `37.0°C`, die GPU `50.7°C`, màn `144 Hz`, video phần cứng tự bật (`kern.unixnu_video_on=1`, `kern.vt_paravirt=2`).
- **Google Chrome arm64 & Fix bàn phím ảo Activity Monitor:**
  - Cài bản chính chủ `/Applications/Google Chrome.app` (Universal/arm64) để lướt web & xem YouTube đủ icon điều khiển, không dính lỗi SVG của Safari 27.3 beta.
  - Sửa dứt điểm `/work/uke-macos/ref/oppo-pad-mini/tools/tablet/OPDTouchControl/Keyboard/OPDFocusMonitor.swift`: kiểm tra thêm `kAXSelectedTextRangeAttribute` (`selSettable`) và tọa độ điểm chạm trong `mouseDown`/`mouseUp`/`followup` (đo trực tiếp `axprobe2` thấy ô bảng Activity Monitor có `role=AXTextField`, `valSet=1` nhưng `selSet=0`), đã build & cài nóng `/Applications/OPDTouchControl.app`.

---

## 30/12/2026 20:26 — `daily39`: Bản vá Safari CSS/text speckles (`NativeMetal` PR `#153`/`#155`) + Sửa lỗi bàn phím ảo khi lướt Activity Monitor + Bỏ bóp ẩn 40°C khi cắm sạc

- **Ảnh đang chạy (`vendor_boot_b`):** `/work/uke-macos/images/vendor_boot-macos-daily39.img` (`100,663,296 B`, SHA-256 `d2b954294e6a8262404218d523d63048d3807b387263a1047d5a19ef939a5096`, lưu tại `/work/uke-macos/images/daily39.sha`). Đường lui: `daily35`–`daily38`.
- **Sửa lỗi đốm CSS/text trên Safari & tối ưu barrier (`NativeMetal` `1ba8800` trên `ruri/uke-merge`):**
  - Merge `UniXNU/NativeMetal` `origin/main` (`2ff51c4`): **PR `#155`** (`9cb2f08` tắt sysmem fast-clear sync trên A740/A732 sửa dứt điểm đốm chữ/CSS trình duyệt + `ec29141` invalidate `TPL1/UCHE` cho `WindowServer BlurStateCompute -> CASDFLayer`) và **PR `#153`** (`1a15702` thứ tự GMEM fb-fetch + `e162c42` serial buffer write).
  - Binary đã đóng gói: `/work/uke-macos/nmv2-daily39/NativeAdrenoMetalV2.bundle` (`16,431,136 B`, SHA-256 `98ddf4aaba7590e7d71ed8edaca522b7f93232ee2a2b0843bbfa04ba331cb3d4`, CDHash `7de2f9d9a9f2332e50311ef19964371dda74ef7e`).
- **Sửa lỗi lướt Activity Monitor bị bật bàn phím ảo (`/work/uke-macos/ref/oppo-pad-mini/tools/tablet/OPDTouchControl/Keyboard/OPDFocusMonitor.swift`):**
  - Các ô bảng chỉ đọc `NSTableView`/`NSOutlineView` trong Activity Monitor/Finder báo `role="AXTextField"` + `AXEnabled=true` nhưng `AXValue` không cho sửa; đã thêm kiểm tra `AXUIElementIsAttributeSettable(element, kAXValueAttribute)` để không coi ô chỉ đọc là ô nhập liệu. Đã build & cài sống `/Applications/OPDTouchControl.app`.
- **Bỏ bóp ẩn 40°C khi cắm sạc (`worktrees/macos-orig` `44a93cf`):**
  - Nâng `PAD7_BATT_WARM_ENTER/HOT_ENTER` lên `43.5°C / 46.5°C` (`pad7_perf_policy.h`) và không ép `gpu_eco=1` ở mức `WARM`, giúp máy giữ trọn `144 Hz`, `cap=100%`, `d2=2803 MHz`, `gpu eff_top=9` (`950 MHz`) khi cắm cáp sạc (`batt=40°C`).
- **Ghi chú bước mở rộng tiếp theo (nếu cần):** `TongHuaQWQ/UniXNU-uke-macOS` `upstream/main` (`f4b3c85`) đã có sẵn bản vá **App Store (`apple-auth-store-inject` + `unixnu-sapd` + `23fbbb3` chiếu dung lượng Data lên `/`)** và **bypass sạc cứng (`1dae483`)**.

---

## 30/12/2026 20:15 — `daily38`: Giải mã video phần cứng Qualcomm Iris VPU33 + Tối ưu pin/nhiệt/Tiết kiệm pin thật cho SM7675 + Màn khóa Liquid Glass đa ngôn ngữ

### 1. Ảnh đang chạy trên máy thật (`daily38`, chỉ ghi `vendor_boot_b`)
- **Ảnh đang chạy:** `/work/uke-macos/images/vendor_boot-macos-daily38.img` (`100,663,296 B`, SHA-256 `8439f76bf0a7e220283223107885fff5e06324c0345f622b0911031136259b19`, lưu tại `/work/uke-macos/images/daily38.sha`).
  - Kernel: `1dc25293e454f81827409c92ed36a4ee5761b79f40377bdf197ba47596ed922b` (`no unixnu partition`, tuyệt đối không chạm slot A Android / `userdata`).
  - GPU bundle: `/work/uke-macos/nmv2-daily36/NativeAdrenoMetalV2.bundle` (CDHash `94534f3ee98ab26e99e675dfb7843cca4e5652d2`, mở rộng pool tái sử dụng texture YCbCr→RGB).
  - Audio HAL: `/work/uke-macos/audio-daily36/ShengAudio.driver` (CDHash `bfde72d6d9321edc9412c1778cab90a9c7c7a994`, Xiaomi ODM Dolby DAX 20-band + `kern.unixnu_amp_vol=255`).
  - **Đường lui nguyên vẹn:** `daily35`, `daily36`, `daily37` trong `/work/uke-macos/images/`.
- **Máy chủ USB hiện tại (Linux Tailscale):** `ruri-meiko@100.87.179.8` (`ruri-meiko-G5-GD`), fastboot `/home/ruri-meiko/Android/Sdk/platform-tools/fastboot` (serial `6e87bb98`), USB NCM `enxacde48001122` (`fe80::2/64` unmanaged), SSH Pad 7 qua ProxyJump: `ssh -i ~/.ssh/id_ed25519 -J ruri-meiko@100.87.179.8 "ruri@fe80::1488:a6ec:b6aa:a045%enxacde48001122"`.

### 2. Các hạng mục đã hoàn thiện & kiểm chứng sống trên `daily38`
1. **Giải mã video phần cứng Qualcomm Iris VPU33 (`QcomIris` / `vpu30_2v.mbn`) — HOẠT ĐỘNG 100% NGUYÊN BẢN & TỰ BẬT KHI KHỞI ĐỘNG:**
   - **Nguyên nhân gốc đã tìm ra:** `qcom_iris_vpu_power_off_controller()` (`drivers/QcomIris/src/IrisVpu.c`) ghi `AON_WRAPPER_MVP_NOC_LPI_CONTROL` (`0xe0000`) = `1` (`REQ_POWER_DOWN_PREP`) sau vòng tự kiểm khi `start()` nhưng không xóa về `0`. Trên VPU33 (SM7675), thanh ghi này thuộc miền Always-On nên kẹt vĩnh viễn Q-channel của MVP Data NoC, khiến khối CCE treo ngay gói bitstream đầu tiên (`SC WD fired`) dù Xtensa CPU và SMMU không báo lỗi.
   - **Bản vá:** xóa `0xe0000` về `0` sau khi poll `0xe0004` trong `IrisVpu.c` và `UkeVideoProbe.cpp` (`prepareBoot()`), đồng thời đặt `RCG_CFG_HW_CLK_CTRL` trong `Sm7675VideoCc.c` và ghi SMMU `ACTLR = 0x103` + `coherent_walk = 1` trước `qcom_iris_mmu_program()`. `pad7-perfd` tự động bật `kern.unixnu_video_on=1` và `kern.vt_paravirt=1` (`1 -> 2`) sau khi userspace lên (an toàn boot).
   - **Kiểm chứng sống ngay sau reboot (không chạy sysctl tay):**
     - **H.264 1080p60:** `UsingHW=1`, `60/60` khung hình (`0` lỗi), ảnh PNG xuất từ NV12 chuẩn màu, sắc nét.
     - **H.264 4K30:** `UsingHW=1`, `30/30` khung hình (`0` lỗi).
     - **HEVC 1080p:** `UsingHW=1`, `10/10` khung hình (`0` lỗi), ảnh PNG chuẩn 100%.
     - **Hình nền động macOS (`WallpaperAerialsExtension`):** đã bật lại (`pad7-wallpaper dynamic`), dùng giải mã phần cứng (`kern.unixnu_video_sessions: sessions 24`), CPU nền `WindowServer` chỉ ~6.6% và GPU idle `0%` (`53.9°C`).
2. **Tối ưu pin, nhiệt & chế độ Tiết kiệm pin thật riêng cho chip SM7675:**
   - **Kernel (`package/CpuFreqProbe.cpp`, `package/GpuPowerProbe.cpp`, `package/UkeDpu9Sysctl.c`):**
     - Thêm 3 sysctl điều khiển nóng: `kern.unixnu_cpu_cap_pct` (`40..100`), `kern.unixnu_cpu_eco` (`0/1`), `kern.unixnu_gpu_eco` (`0/1`).
     - Chế độ thường (`eco=0`): tăng tốc ngưỡng leo xung A720/X4 (`busy >= 550`), nâng A520 khi chạm để mở app bốc hơn, đồng thời rút `frame_ms=180` + `hold_ms=250` để xung tự hạ về mức nghỉ trong `<0.5s` thay vì bị ghim 2.8 GHz bởi các nhịp vẽ 1 Hz.
     - Chế độ Tiết kiệm pin (`eco=1`, `cap=65%`, `gpu_eco=1`): tắt turbo, giới hạn trần A720/X4 còn 65% (`1593/1766 MHz`), đỗ nhân lớn Cortex-X4 (`rec_mask=0x7f` khi tải nhẹ/vừa), giới hạn L3 và DDR5X BCM (`MC0`/`SH0`), hạ trần Adreno 732 xuống mức 6 (`eff_top=6`, sàn hoạt động mức 3 `500 MHz`) và về nghỉ nhanh hơn.
   - **Daemon & thanh menu (`tools/pad7/perf/pad7-perfd.c`, `pad7_perf_policy.h`, `tools/pad7/tune/pad7-tune.sh`, `tools/pad7/control/Pad7Control.m`):**
     - `pad7-perfd` đọc trực tiếp trạng thái *Low Power Mode* của macOS qua Darwin notification `com.apple.system.lowpowermode` (phản ứng trong ~2–3s, ưu tiên cao hơn cả chế độ `max`).
     - `Pad7Control.app` hiển thị nhãn `ECO` / `Tiết kiệm pin` trên thanh menu bar khi Low Power Mode bật.
     - Đặt `/var/db/pad7-tune/perf-mode` về `auto`, `pmset -b tcpkeepalive 0 powernap 0 lessbright 1`.
   - **Đo thực tế trên Pad 7 (với hình nền động đang bật):**
     - Trước (`daily36` bị ghim `max`): dòng rút pin **`-1853 mA` (~7.3 W)**, GPU lên tới `75.3°C`.
     - Sau (`daily38`, LPM OFF): dòng rút **`-1010 mA` (~3.96 W)**, GPU ổn định **`53.9°C`** (-21.4°C).
     - Sau (`daily38`, **bật Low Power Mode**): dòng rút giảm còn **`-532 mA` (~2.09 W — giảm 71% công suất tiêu thụ!)**, CPU hạ ngay xuống `1478 / 1593 / 1766 MHz`, GPU `500 MHz`, màn `120 Hz`.
3. **Loa lớn chuẩn Android & Màn hình khóa Liquid Glass đa ngôn ngữ:**
   - Loa: `kern.unixnu_amp_vol: 255` (`FS19xx` reg `0x16` = `0xffc0`), Dolby DAX `dynamic` (`0 overloads`).
   - Màn hình khóa (`OPDUnlockPlugin.bundle` trong `/work/uke-macos/ref/oppo-pad-mini/tools/tablet/OPDUnlock/Plugin/OPDPinPadView.swift`): đồng bộ ngôn ngữ hệ thống macOS (EN/VI/ZH) và nâng cấp toàn bộ nút bấm (bàn phím PIN, bàn phím QWERTY cảm ứng, nút pill dưới đáy, nút chuyển tay) sang Liquid Glass tương tác (`.glassEffect(.clear.interactive())`).
4. **Ghi chú App Store & Python:**
   - App Store không tải/cài được app DRM vì macOS trên UniXNU không có Apple Silicon SEP attestation & FairPlay hardware keybag thật (nên dùng `.dmg`/`.pkg` hoặc Homebrew thay thế).
   - Cài Python: không dùng hộp thoại Command Line Tools (catalog beta `26C5035r`), nên cài trực tiếp bộ cài universal2 `.pkg` từ python.org hoặc qua Homebrew.

---

## 30/12/2026 17:43 — `daily35` chạy ổn định trên slot B + sửa dứt điểm lỗi đen màn khi tắt/bật nguồn với màn hình khóa OPPO (`OPDUnlock`)

### 1. Ảnh đang chạy trên máy thật (`daily35`, chỉ ghi `vendor_boot_b`)
- **Ảnh đang chạy:** `/work/uke-macos/images/vendor_boot-macos-daily35.img` (`100,663,296 B`, SHA-256 `adfeaac1f490ae41d566be91fc0e777e2d8a39a6838ddc378165571c33dd8c99`, lưu tại `/work/uke-macos/images/daily35.sha`, `pack.sh` đã bật `native-ufs-mcq=1`, giữ `awdl=0 bluetooth=0`).
  - Ghi chú thử `awdl=1` (`daily34`): panic khi boot → ABL đánh dấu `slot-unbootable:b`, đã xác nhận phải giữ `awdl=0` (và AirDrop cũng cần thêm stack Bluetooth QCA + firmware).
  - **Đường lui nguyên vẹn:** `daily29`, `daily30`, `daily31`, `daily32`, `daily33` trong `/work/uke-macos/images/`.
- **Màn hình khóa OPPO (`OPDUnlock`) & `uke-screend` (commit `3ee5b73` trên `worktrees/macos-orig`):**
  - Đã bật `OPDUnlock` (`authdbEnabled: true`, `autoLoginEnabled: false`, `MultipleSessionEnabled: true`) với PIN 6 số cho user `ruri`.
  - **Sửa 2 lỗi gốc gây màn khóa cũ + đen màn khi bấm nút nguồn tắt → bật lại (`tools/screend/uke-screend.c`, `tools/pad7/control/Pad7Control.m`):**
    1. `opd-unlockd` tự đặt quyền `0700 root:wheel` cho `/Library/Application Support/org.unixnu.OPDUnlock`, làm `uke-screend -L` (chạy dưới quyền `ruri`) và `Pad7Control` không `stat()` được `vault.json` nên rớt về `SACLockScreenImmediate()` (màn khóa gốc). Đã sửa để daemon root kiểm tra `hasOpdUnlock()` trước rồi truyền cờ `-O` (`SACSwitchToLoginWindow` có guard `kCGSessionOnConsoleKey`), còn `Pad7Control` kiểm tra `OPDUnlockPlugin.bundle` + socket `/var/run/org.unixnu.opdunlock.sock`.
    2. `pmset displaysleepnow` chạy bất đồng bộ nên ngay sau `lockAndSleep()`, `follow()` thấy `!displayAsleep() && screen_off==1` liền đẩy ngược `kern.unixnu_screen_off=0` đúng 1 ms trước khi `powerd` tắt màn → làm kernel tưởng màn đang sáng trong khi `WindowServer` đang ngủ đen (bấm nguồn lại bị coi là tắt tiếp). Đã thêm `gSleepGraceUntil`, đợi `SecurityAgentHelper-arm64` khởi tạo xong trước khi `displaysleepnow`, đồng bộ idle-timeout màn khóa (30s) qua `com.apple.iokit.hid.displayStatus` + timer 2s với cờ `gIdleOff`/`gActivityOn`, và tự đánh thức ngay nếu bấm nguồn lúc `CGDisplayIsAsleep()==1`.
  - **Kiểm chứng sống trên Pad 7:** Tắt màn (`kern.unixnu_screen_off=1`) → chờ 6s giữ nguyên tắt (`Display is turned off`, 0 bounce) → bật màn (`kern.unixnu_screen_off=0`) → sáng tức thì (`Display is turned on`, `brightness=898`) thẳng vào màn hình nhập PIN OPPO (`SecurityAgentHelper-arm64` / `OPDUnlockPlugin:pin`), cảm ứng `paused=0`, Wi-Fi giữ nguyên kết nối.
  - **Đường lui khẩn cấp `OPDUnlock`:** `sudo /usr/local/bin/pad7-unlock.sh rollback`.
- **Hiệu năng SM7675 thực đo trên `daily35`:** `kern.unixnu_ufs_mcq=1` + `coherent=1` (đọc/ghi 256 MB đạt **~1.0–2.0 GB/s** vs ~288 MB/s khi `mcq=0`), mở app Calculator `0.15s` / TextEdit `0.17s` / Calendar `0.17s` / Activity Monitor `0.36s`, `pad7-perfd` chế độ `max` (144 Hz, CPU full `1.9/2.61/2.80 GHz`, GPU full `950 MHz`), Mission Control 6 cửa sổ ~84 FPS trung bình (gồm cả nhịp nghỉ `0.45s`), Wi-Fi tự nối mạng 5 GHz trong `<41s` từ cold boot (`ping 1.1.1.1` 4/4, `0% loss`).

---

## 30/12/2026 15:36 — `daily33` (chi tiết kỹ thuật gốc các bản vá)

### 1. Ảnh đang chạy trên máy thật (`daily33`, chỉ ghi `vendor_boot_b`)
- **Ảnh đang chạy:** `/work/uke-macos/images/vendor_boot-macos-daily33.img` (`100,663,296 B`, SHA-256 `f4d9105ffe56d5564e12f7c946cc450d12b886917341d9fcb613468c6d6eb80e`, lưu tại `/work/uke-macos/images/daily33.sha`).
  - Kernel: `f82b79b8cacb316b79b905b7548a918ae5cbf2c7d95c3af7df374d3c05696af0` (`no unixnu partition`, không chạm slot A Android / `userdata`).
  - GPU bundle: `/work/uke-macos/nmv2-daily32/NativeAdrenoMetalV2.bundle` (`16,430,912 B`, CDHash `ed12c57aa8a670aab2d77059d606a112b8a30b3b`, **không có `/Library/Preferences/org.unixnu.nm.env`**).
  - Audio HAL: `/work/uke-macos/audio-out-new/ShengAudio.driver` (`88,752 B`, CDHash `56f478e68f39ed5a7be54b4cc569a9912d7427ed`, Xiaomi ODM Dolby DAX 20-band).
  - **Đường lui nguyên vẹn:** `daily29`, `daily30`, `daily31`, `daily32` trong `/work/uke-macos/images/`.
- **Kết nối SSH / Fastboot trực tiếp qua máy Windows Tailscale (`laptop-rc47tegq`, `100.65.215.0`):**
  - Windows PC: `ssh -i ~/.ssh/id_ed25519 pc@100.65.215.0` (serial fastboot chữ thường `6e87bb98`).
  - Pad 7 USB NCM: `ssh -i ~/.ssh/id_ed25519 -J pc@100.65.215.0 "ruri@fe80::1488:a6ec:b6aa:a045%38"`.

### 2. Kết quả kiểm chứng trực tiếp trên máy thật (`daily33`)
1. **Hình ảnh & đổ bóng Liquid Glass — 0 lỗi hình ảnh (giữ nguyên hiệu ứng macOS, xóa sạch `nm.env`):**
   - Bisect 4 cờ an toàn A732 xuống đúng 2 cơ chế cần thiết (vẫn giữ **HW-VSC ON** cho tốc độ): `DISABLE_UBWC_UCHE_COHERENT` + `SPLIT_ALL_BARRIERS` (Clean-before-Invalidate trên UCHE).
   - Nướng thẳng vào `/work/uke-macos/nm/NativeMetal`: `cpp/pm4-a740/src/emitter.cpp`, `cpp/pm4-a740/src/ib_writer.cpp`, `cpp/pm4-a740/src/gmem_a740.cpp`, `objc/NativeAdrenoMetalV2/NativeAdrenoMetalV2.mm`.
   - Kiểm chứng bằng video `screencapture -x -V 5` (`30/30` khung hình sạch 100% qua Mission Control 12 cửa sổ, thanh `Q Search`, pill `< | >`, System Settings active/inactive).
2. **Màn hình 144 Hz & DPU9 UBWC 4.0 direct scanout:**
   - `kern.unixnu_panel_hz: 144`, `hw.unixnu_dpu_ubwc_scanout: 2`, `kern.unixnu_dpu9_ubwc_diag: reg=1 ready=1 mode=2 ... errs=0`, `kern.unixnu_ufs_coherent: 1`.
   - Đo thực tế không tắt bóng/Liquid Glass: cuộn liên tục ~55 FPS (giới hạn bởi tốc độ lặp phím gửi vào Finder; DPU9 scanout 144 Hz, 0 lỗi UBWC); Mission Control nhẹ mượt và 0 glitch.
3. **Cảm ứng khi đánh thức / khởi động:**
   - Sửa đồng bộ `uke-screend` + `package/AppleARMBacklight.cpp` + `package/TouchProbe.cpp`.
   - Test thực tế `pmset displaysleepnow` (5s, `screen_off=1`, `paused=1`) → đánh thức (`screen_off=0`, `hz=144`, `paused=0`, `f=100 ok=100`) — cảm ứng sống ngay lập tức.
4. **Loa Dolby DAX (Xiaomi ODM 20-band):**
   - `/usr/local/bin/pad7-sound` → `dynamic`, `/usr/local/bin/pad7-sound check` → `375 cycles, 0 overloads`, `afplay` → `AFPLAY_OK`.
5. **Wi-Fi kết nối thật & ổn định (sửa triệt để 2 bug gốc):**
   - **Bug #1 (`package/WifiNet.cpp`):** Trường timestamp `0x8d0` của struct kết quả quét `0x8e8` trên macOS 27.3 bị ghi raw ticks 24 MHz thay vì nanosecond → `CoreWiFi` tính `age_ms ~ 741,000 ms` và lọc bỏ 100% AP sau 10 giây kể từ lúc boot; đồng thời bổ sung đủ kênh 2.4/5 GHz DFS. Đã sửa bằng `absolutetime_to_nanoseconds(mach_continuous_time()) - age_ms * 1e6`.
   - **Bug #2 (`drivers/Ath12kWifi/src/nw_cfg80211_control.c`, `nw_mainline.c`):** Sau mỗi lần `dev_open(primary)` (mỗi lần disassociate/reconnect), `ath11k` đặt `state_11d = ATH11K_11D_PREPARING` và đẩy `channel_update_work` vào hàng đợi; work này gọi `wait_for_completion_timeout(&ar->completed_11d_scan, 20 * HZ)` chặn toàn bộ vòng lặp đơn luồng `lx_pump()` đúng 20 giây, làm `nw_mainline_run()` không kịp gửi `op 264` (`JOIN_REQUEST`) trước khi `airportd` timeout `-3905` ở giây thứ 10. Đã sửa bằng cách gọi `ath11k_mac_11d_scan_stop(hw->priv)` ngay sau `dev_open` (không đụng `deps/linux/`) và báo `ui.operation != 0` trong `nw_mainline_pending()`.
   - **Xác minh sống:** `en0` tự kết nối Wi-Fi 5 GHz ch 157 (`5785 MHz`, `WPA: Key negotiation completed`), `ping 1.1.1.1` `5/5` (`0% loss`, ~30.5 ms), `ping google.com` `10/10` (`0% loss`, ~51.6 ms), đồng bộ giờ NTP tự động, và **giữ nguyên kết nối + `ping 1.1.1.1` `4/4` `0% loss` sau chu kỳ ngủ/thức màn hình**.
6. **Icon Wi-Fi trên thanh menu bar:**
   - Bật `com.apple.controlcenter` (`WiFi=18`, `NSStatusItem Visible WiFi=true`) và xác minh trực quan qua ảnh chụp thanh menu bar (`topbar_connected.png` hiện đủ vạch sóng Wi-Fi trắng cạnh icon pin).

---

## 30/12/2026 10:36 — Lịch sử bản `daily30` (lưu tham khảo)

### 1. Trạng thái máy thật hiện tại (AN TOÀN — chưa ghi gì lên máy)
- **Slot B vẫn đang chạy nguyên `daily29`** (`vendor_boot-macos-daily29.img`, `0a1d9a1e...`). Slot A (Android) và `userdata` tuyệt đối không chạm.
- **Tình trạng pin sáng 30/12:** Đêm 29→30/12 (~00:15) máy đã vào **Fastboot** (`USB\VID_18D1&PID_D00D\6E87BB98`) để chờ bấm *Install* driver Google Fastboot trên Windows; lệnh `fastboot flash` **chưa hề chạy**. Máy nằm ở Fastboot ~10 tiếng trên cổng USB PC nên cạn pin sâu (hiện đang cắm củ sạc tường, đèn đỏ chớp pre-charge). Đợi sạc lên ≥20–30% rồi mới bật máy / nạp `daily30`.
- **`/Library/Preferences/org.unixnu.nm.env` trên Pad đã được xóa sạch** trước khi vào fastboot, nên khi boot `daily30` sẽ kiểm chứng 100% hành vi mặc định trong driver.
- **Ghi chú máy Windows đang cắm cáp Pad 7:**
  - Đã bật persistent CDC Union grouping cho `UsbNcm` (`HKLM\SYSTEM\CurrentControlSet\Control\Class\{36fc9e60-c465-11cf-8056-444553540000}\0003\EnumeratorClass = 02 00 00`), hoạt động ổn định qua cáp USB (`Ethernet 3`, Pad IP `169.254.83.221`, MAC `AC-DE-48-33-44-55`).
  - Đã chuẩn bị sẵn tại `C:\Users\PC\Documents\deepseek-harness\default-workspace\pad7-flash\`:
    - `platform-tools\fastboot.exe` (`37.0.3-16887417`)
    - `usb_driver\android_winusb.inf` (hôm qua đang dừng ở hộp thoại Windows Security hỏi bấm *Install*)
    - `vendor_boot-macos-daily30.img` (`100,663,296 B`, SHA-256 khớp bit-for-bit `d584c7e166c7439a1a440bd67c5789b1bc522847a9cf8d0d9de15b867f6fbe15`).
  - Có sẵn relay ConPTY-safe `C:\Users\PC\Documents\deepseek-harness\default-workspace\pad7-relay.exe`.

### 2. Toàn bộ thay đổi đã tích hợp vào `daily30` (đã build & kiểm tra toàn vẹn)
- **Ảnh đầu ra:** `/work/uke-macos/images/vendor_boot-macos-daily30.img` (`100,663,296 B`, SHA-256 `d584c7e166c7439a1a440bd67c5789b1bc522847a9cf8d0d9de15b867f6fbe15`, lưu tại `/work/uke-macos/images/daily30.sha`, script đóng gói `/work/uke-macos/chain30.sh`). Boot-args `995 B` (không `data-reset`, giữ `vsync=144`, `acm=3 sep=3`, `awdl=0`).
  - **Đường lui:** `/work/uke-macos/images/vendor_boot-macos-daily29.img`, kernel cũ `/work/uke-macos/kernel-daily29/`.
- **Thành phần đã đóng gói trong `daily30`:**
  1. **Sửa triệt để lỗi hình ảnh / header / đổ bóng Liquid Glass cho toàn hệ thống (không tắt hiệu ứng, giữ `Apple4=YES`):**
     - Đối chiếu trực tiếp Mesa `freedreno_devices.py` trên `mydnc-mac`: Adreno 732 (`0x43030B00` / FD735) là **`a7xx_gen2`** (`num_ccu = 3`), **KHÔNG phải `a7xx_gen3` (A750)**.
     - Xác minh thực tế trên Pad (`Reboot 1` & `Reboot 2` bằng `screencapture -v` Light/Dark Mode): tắt `Shared-RT UBWC` + `Heap CS-only UBWC` triệt hoàn toàn khối vuông 16×4 UBWC trên thanh tiêu đề Finder & ô Search Settings (`NSScrollEdgeEffect`) mà không tụt tốc độ. Phát hiện thêm khi vuốt 3 ngón (Mission Control) bị lỗi header vì `nm.env` chỉ áp cho `WindowServer` (bỏ sót `Dock`/app) và A732 bị gộp nhầm bỏ `tile-end WFI`.
     - Đã sửa thẳng vào `/work/uke-macos/nm/NativeMetal` (sync sang `mydnc-mac:~/uke-macos-build/NativeMetal-new`):
       - `objc/NativeAdrenoMetalV2/NativeAdrenoMetalV2.mm` (`nm_v2_shared_rt_ubwc_allowed`, `nm_v2_heap_cs_only_ubwc_allowed`, `sharedRtAllowed`): bỏ `NM_ADRENO732_CHIP_ID` khỏi nhánh A750.
       - `cpp/pm4-a740/src/gmem_a740.cpp` (`emit_gmem_tile_end_mrt`): giữ `CP_WAIT_FOR_IDLE` cuối tile cho A732 giống A740 (`a7xx_gen2`).
     - Binary mới `/work/uke-macos/nmv2-daily30/NativeAdrenoMetalV2.bundle/Contents/MacOS/NativeAdrenoMetalV2` (`16,430,912 B`, SHA-256 `73479d2d...`, CDHash `b5ff9c8793465826cc931b77bfaab55207fb0432`, đã thêm vào `owner-trust.bundle`).
  2. **Sửa lỗi đánh thức sáng màn nhưng không ăn cảm ứng (`paused=1` kẹt khi `screen_off=1`):**
     - `worktrees/macos-orig/package/AppleARMBacklight.cpp`: trong `requestFired` (khi `goal > 0` và nắp không đóng) và `uke_backlight_power_unblank`, tự đồng bộ gọi `uke_screen_set_off(false)` nếu `uke_screen_is_off()` đang kẹt `true`.
     - `worktrees/macos-orig/package/TouchProbe.cpp`: thêm cờ `justWoke` sau khi thoát ngủ màn để xả ngay frame cảm ứng đầu tiên thay vì `continue` thẳng vào `thread_block()`.
  3. **Bật mặc định DPU9 UBWC 4.0 direct scanout + UFS coherent DMA trong kernel:**
     - `worktrees/macos-orig/package/UkeDpu9Backend.cpp`: đổi mặc định `ubwcMode = 2u` (vẫn cho phép ghi đè qua `dpu-ubwc=0/1/2`, không tốn byte `boot-args`) để `WindowServer` cấp phát swapchain UBWC 4.0 ngay từ lúc khởi động (trước đây SIP khóa không restart được `WindowServer` nên `hw.unixnu_dpu_ubwc_scanout=2` qua sysctl không có tác dụng).
     - `worktrees/macos-orig/drivers/ShengUfs/NativeUfs.cpp`: mặc định `wanted = 1` cho UFS cache-coherent DMA (gồm luôn toàn bộ tối ưu touch IRQ + UFS zero-copy 4 MiB).
     - Kernel mới `/work/uke-macos/out/uke/macos-27.3-uke/uke-macos/kernel/kernel.macho` (SHA-256 `2e2512d8e284d810c2d68678d931172d3e4ade39ef2a383e893a0a37ec0b11f2`, qua `check-core-contract.py`, `check-patch-copies.py`, và 7/7 host tests `tools/pad7/run-opt-tests.sh`).
  4. **Nhập loa Dolby DAX (Xiaomi ODM 20-band):**
     - Thay `Library/Audio/Plug-Ins/HAL/ShengAudio.driver` từ bản cũ `71,552 B` (báo `no tuning 2003332927`) sang bản mới `/work/uke-macos/audio-out-new/ShengAudio.driver` (`88,752 B`, SHA-256 `061e6543...`, CDHash `56f478e68f39ed5a7be54b4cc569a9912d7427ed`, đã nằm sẵn trong `owner-trust.bundle`; cũng đã cập nhật `mydnc-mac:~/uke-macos-build/make-runtime-new.py`).
  5. **Sửa `wifi-join.sh` phá Wi-Fi nhà:**
     - Cập nhật cả `/work/uke-macos/debug-ssh/ssh/wifi-join.sh` và `worktrees/macos-orig/tools/pad7/boot/wifi-join.sh` (và sync sang `mydnc-mac`): bỏ vòng lặp vô hạn spam `networksetup -setairportnetwork` cho SSID công ty, bỏ tắt/bật radio `en0` mỗi 3 lần, bỏ `launchctl kickstart -k system/org.unixnu.wifi.supplicant` mỗi 6 lần, chỉ thêm SSID dự phòng ở index 99 nếu chưa có rồi để macOS tự quản lý.
     - **Lưu ý Wi-Fi cần theo dõi thêm sau khi lên `daily30`:** Log `airportd` lúc thử mạng Wi-Fi 5 GHz trên `daily29` cho thấy `wpa_supplicant` đã bắt tay 5 GHz thành công (`WPA: Key negotiation completed` → `CTRL-EVENT-CONNECTED`), nhưng `airportd` vẫn báo `Failed to associate ... returned error code -3905` (`Join timed out ... stop EAPOL and disassoc`) rồi đá sang 2.4 GHz (chưa nhận được `kEvAssocDone` kịp hoặc `NW_CONTROL_SET_PORT` báo muộn). Cần kiểm chứng lại trên `daily30` sau khi đã dẹp `wifi-join.sh`; nếu vẫn bị `-3905`, truy tiếp đường `NW_CONTROL_SET_PORT` → `on_connect_done` → `post_association_result` trong `package/WifiNet.cpp` & `drivers/Ath12kWifi/src/nw_mainline.c`.

### 3. Trạng thái Git hiện tại (TẤT CẢ CHƯA COMMIT — chờ xác minh sống trên `daily30` rồi mới commit gọn)
- `worktrees/macos-orig` (`ruri/pad7-dual`, trên `4400ba6`):
  - Modified: `drivers/ShengUfs/{NativeUfs.cpp,RootCommands.h,UfsMcq.h}`, `package/{AppleARMBacklight.cpp,ShengBattery.cpp,TouchBoard.h,TouchProbe.cpp,UkeDpu9Backend.cpp,UkeScreenSysctl.c}`, `tools/pad7/boot/wifi-join.sh`, `tools/pad7/ux/pad7-touch-ux.sh`
  - Untracked: `tools/pad7/host/{diskbench.c,diskdog.c,wakebench.c}`, `tools/pad7/patches/{genispi-dma-irq.patch,ramblock-zerocopy-4m.patch}`
- `/work/uke-macos/nm/NativeMetal` (`ruri/uke-merge`, trên `3252bba`):
  - Modified: `cpp/pm4-a740/src/gmem_a740.cpp`, `objc/NativeAdrenoMetalV2/NativeAdrenoMetalV2.mm`
- `/work/uke-macos/core/drivers/{QcomGeniSpi,RamBlock}` (đã sync sang `mydnc-mac:~/uke-macos-build/UniXNU/drivers/`):
  - Modified: `QcomGeniSpi/{GeniSpi.c,GeniSpi.h,Test/geni-spi.c}`, `RamBlock/{DirectDisk.h,NativeRamBlock.cpp,Test/direct.cpp}`

### 4. Việc kế tiếp ngay khi Pad 7 sạc xong (≥20–30%)
1. **Nạp `vendor_boot_b` bản `daily30` (tuyệt đối KHÔNG chạm slot A / `userdata`):**
   - **Nếu cắm vào máy Linux:** chạy `/work/uke-macos/flash-wait.sh /work/uke-macos/images/vendor_boot-macos-daily30.img d584c7e166c7439a1a440bd67c5789b1bc522847a9cf8d0d9de15b867f6fbe15` rồi vào Fastboot (`Vol- + Power` hoặc `sysctl -w kern.unixnu_next_boot=1 && reboot`).
   - **Nếu cắm vào máy Windows:** bấm **Install** cho `android_winusb.inf` nếu chưa cài xong, rồi chạy:
     ```powershell
     cd C:\Users\PC\Documents\deepseek-harness\default-workspace\pad7-flash
     .\platform-tools\fastboot.exe -s 6e87bb98 flash vendor_boot_b .\vendor_boot-macos-daily30.img
     .\platform-tools\fastboot.exe -s 6e87bb98 set_active b
     .\platform-tools\fastboot.exe -s 6e87bb98 reboot
     ```
2. **Xác minh đủ 5 hạng mục trên máy thật (`daily30`, `/Library/Preferences/org.unixnu.nm.env` trống):**
   - **Hình ảnh / header / vuốt 3 ngón:** kiểm tra vuốt 3 ngón lên/xuống Mission Control, Finder, Settings, Safari ở cả Light & Dark Mode → 0 lỗi header, 0 mất đổ bóng/Liquid Glass. (Nếu vuốt 3 ngón vẫn còn chớp 1 khung nào, kiểm tiếp `NATIVE_METAL_DISABLE_VSC_EMPTY_TILE_SKIP=1` và `NATIVE_METAL_DISABLE_UBWC_UCHE_COHERENT=1` qua `nm.env` có prefix `*` để áp cả `Dock`).
   - **144 Hz + DPU9 UBWC 4.0:** kiểm `kern.unixnu_dpu9_ubwc_diag` phải có `mode=2 flips>0 errs=0`; đo lại FPS thật (`fps.sh` + `gNmCpuProf`) cho Mission Control (cả số cửa sổ bình thường lẫn nặng) và cuộn/kéo cửa sổ.
   - **Cảm ứng khi đánh thức:** khóa/tắt màn hình rồi bấm nút nguồn bật lại nhiều lần → `kern.unixnu_screen_off == 0`, `paused == 0`, ăn cảm ứng ngay, `kernel_task` rảnh ~1,4% CPU.
   - **Loa Dolby DAX:** chạy `/usr/local/bin/pad7-sound` (phải ra `dynamic`), test đổi `music`/`movie`/`voice`, chạy `pad7-sound check` (0 overloads) và phát thử âm thanh thực.
   - **Wi-Fi:** kiểm nối mạng Wi-Fi 5 GHz giữ kết nối ổn định không bị ngắt; nếu còn lỗi `-3905` thì bắt log `dmesg` + `unixnu-wifi.log` + `airportd` để vá dứt điểm `WifiNet.cpp`/`nw_mainline.c`.
3. **Chốt Git:** sau khi cả 5 mục đạt trên máy thật, tách commit gọn theo từng mục tiêu trên `ruri/pad7-dual` (và `ruri/uke-merge` của `NativeMetal`).

---

## 29/12/2026 20:40 — Touch IRQ + UFS zero-copy xong; đã tìm ra nguyên nhân lỗi kính & nút thắt 144 Hz

### 1. Đã hoàn tất và xác minh trên máy thật (`daily29`, slot B)
- **Ảnh đang nạp:** `/work/uke-macos/images/vendor_boot-macos-daily29.img` (`0a1d9a1e...`), kernel `8239d0f0...`. Đường lui: `vendor_boot-macos-daily28.img`. Android ở slot A nguyên vẹn (tuyệt đối không chạm `*_a` / `userdata`).
- **Sửa `sheng-touch` đốt ~28% CPU lúc rảnh (`kernel_task` 28,0% → 1,4%):**
  - Đổi TLMM GPIO 54 IRQ sang `armcpu_spi_share(TB_TLMM_INTID, ...)` (có thử lại tới khi `armcpu_gic_ready`), gắn DMA IRQ QUPv3 SE4 (INTID 389 = `32 + 0x165`) qua `prep_dma`/`wait_dma` trong `QcomGeniSpi` cho gói `>= 256 B`, tạm dừng hẳn khi màn tắt hoặc gập nắp (`uke_screen_wait`).
  - Xác minh sống trên Pad: `kern.unixnu_touch_stats: irq=1/9/0/0 spi=1/8/0/0 paused=1 f=8 ok=8 c=0 hid=0 doze=1/0/4/t2`, `kernel_task` ~1,4% CPU.
- **Sửa nghẽn đĩa UFS + RamBlock (zero-copy 4 MiB + pipeline):**
  - `RamBlock`: khai báo trần 4 MiB (`kIOMaximumByteCountRead/WriteKey`), chuyển `stage` sang lazy, thêm đường nhanh zero-copy `readDesc`/`writeDesc` trực tiếp trên `IOMemoryDescriptor` + `readv` fallback, tăng `kRanges` lên 32.
  - `ShengUfs`: thêm `hostSlotTryTake` không chặn/không deadlock, `gSpinUs=0`, `native_ufs_store_{read,write}_desc` (tái dùng `UfsPrd[64]` 1 KiB trên stack), sysctl `kern.unixnu_ufs_{desc,pipe,chunk_kb}`.
  - Kết quả đo thực tế trên Pad (file 128 MiB `/dev/urandom` sau `purge`, kiểm bit-for-bit `diskbench fill/check` 256 MiB 0 lỗi trên cả `mcq=0` và `mcq=1`, 47 GiB + 900.804 lệnh 0 lỗi):
    - Đọc tuần tự 1 luồng: **460 → 3.161 MiB/s**; 4 luồng: **1.560 → 4.150 MiB/s** (52 µs/op, 0,22 core).
    - `mcq=1` vs `mcq=0` với zero-copy: đọc ngẫu nhiên 4K×32 nhanh hơn ~2–3% (91,6k vs 87,9k IOPS) và nhẹ CPU hơn 5–10%; tuần tự ngang nhau (~4,12 vs 4,15 GB/s).
  - **Chưa build vào ảnh:** đã đảo mặc định `probeUfsCoherence` `wanted = 1` trong `worktrees/macos-orig/drivers/ShengUfs/NativeUfs.cpp:1311` (chưa sync/build sang `daily30`; trên `daily29` đang bật nóng bằng `sysctl -w kern.unixnu_ufs_coherent=1`).
- **Tất cả chỉnh sửa hiện CHƯA commit:**
  - `worktrees/macos-orig` (`ruri/pad7-dual`): `drivers/ShengUfs/{NativeUfs.cpp,RootCommands.h,UfsMcq.h}`, `package/{ShengBattery.cpp,TouchBoard.h,TouchProbe.cpp,UkeScreenSysctl.c}`, `tools/pad7/ux/pad7-touch-ux.sh`, thêm `tools/pad7/host/{diskbench.c,diskdog.c,wakebench.c}` và `tools/pad7/patches/{genispi-dma-irq.patch,ramblock-zerocopy-4m.patch}`.
  - `/work/uke-macos/core/drivers/{QcomGeniSpi,RamBlock}` (đã sync sang `mydnc-mac:~/uke-macos-build/UniXNU/drivers/`).

### 2. Đang dở: Hết lỗi hình ảnh/đổ bóng (Liquid Glass) + Mượt native 144 Hz
- **Kết quả kiểm mã nguồn `NativeMetal` (`/work/uke-macos/nm/NativeMetal`, nhánh `ruri/uke-merge` `3252bba`) đối chiếu Mesa `freedreno_devices.py` trên `mydnc-mac`:**
  - **Sự thật phần cứng:** Adreno 732 (`0x43030B00` / FD735) thuộc **`a7xx_gen2`** (`num_ccu = 3`, 1,5 MiB GMEM, 768 KiB SYSMEM Color CCU), **KHÔNG phải `a7xx_gen3` (A750)**.
  - **3 nguyên nhân nghi phạm số 1 gây lỗi vệt xám/mép đen (ô tìm kiếm Settings, thanh tiêu đề Finder) và nháy 1 khung (2 nút Back/Forward):**
    1. `NativeAdrenoMetalV2.mm:1418,20547` bật nhầm `Shared-RT UBWC` và `Heap CS-only UBWC` cho A732 như `a7xx_gen3` (trên `a7xx_gen2` A740 tắt `Heap CS-only UBWC` để tránh hỏng UBWC flag-plane trên texture blur `makeAliasable`).
    2. `gmem_a740.cpp:3562` và `emitter.cpp:7377,7398` bỏ `tile-end WFI` và bật `HW-VSC empty-tile skip` kiểu A750 cho A732 (khớp dấu hiệu lần trước tắt GMEM `NATIVE_METAL_FORCE_SYSMEM=1` thì sạch).
    3. `ib_writer.cpp:1609-1630,1907-1913` và `emitter.cpp:10903`: các rào chắn bảo vệ `MTLHeap` aliased (`heap_ok_for_sp`, `tex_ccu_ok_for_sp`, `allow_a740_ubwc_uche`) và tách `Clean -> WFI -> Invalidate` (`split_clean_inv`) chỉ check `is_a750()` nên A732 bị bỏ sót.
  - **3 nút thắt đang kìm tốc độ 144 Hz (hiện Overview ~76 fps / 8–10 ms vs 6,94 ms):**
    1. **Cấu hình thử cũ còn sót trên Pad:** `/Library/Preferences/org.unixnu.nm.env` vẫn đang có `WindowServer NM_V2_DISABLE_WS_APPLE4=1` → ép QuartzCore rơi khỏi compute blur về ~168 render pass PingPong/khung!
    2. **DPU9 UBWC 4.0 scanout đang TẮT (`hw.unixnu_dpu_ubwc_scanout=0`):** phần cứng báo `ready=1` (từng xác minh `flips=6371 errs=0`), nhưng `pack.sh` chưa truyền `dpu-ubwc=2`. 3200×2136×144 Hz không nén tốn 27,3 MB/khung (~12+ GB/s DRAM). Đổi nóng được bằng `sysctl -w hw.unixnu_dpu_ubwc_scanout=2`.
    3. **Đợi nộp batch trong `WindowServer`:** `pad-logs/prof1/ws.txt` cho thấy `ws_main_thread` mất ~79/456 ms chờ `rt-submit` (`nm_v2_ws_drain_pending_submits`). Dùng profiler tích hợp `gNmCpuProf` (`/tmp/nm_cpuprof_trigger_<pid>`) để đo lại sau khi bật `Apple4=YES` + `dpu-ubwc=2`.

### 3. Bước tiếp theo ngay khi Pad 7 nối lại (USB `10.77.0.214` hoặc Wi-Fi `192.168.120.157`)
- **Lưu ý pin:** lần đọc cuối pin ở **40% đang tụt** và hiện Pad đang offline. Nhớ kiểm `pmset -g batt` trước; chỉ chạy vòng thử nặng khi đang cắm sạc nhanh hoặc pin > 50%.
- **Bước A — Khoanh đúng 100% thủ phạm lỗi kính/đổ bóng (KHÔNG cần reboot, chỉ sửa `/Library/Preferences/org.unixnu.nm.env` + `killall WindowServer`):**
  1. Xóa `NM_V2_DISABLE_WS_APPLE4=1` (trả `Apple4=YES`), thử lần lượt các công tắc:
     - `NATIVE_METAL_DISABLE_HEAP_CS_ONLY_UBWC=1` + `NATIVE_METAL_DISABLE_SHARED_RT_UBWC=1`
     - `NATIVE_METAL_TILE_END_WFI=1`
     - `NATIVE_METAL_DISABLE_VSC_EMPTY_TILE_SKIP=1` / `NATIVE_METAL_DISABLE_A750_VSC_GMEM=1`
     - `NATIVE_METAL_DISABLE_UBWC_UCHE_COHERENT=1` + `NATIVE_METAL_SPLIT_ALL_BARRIERS=1`
     - đối chứng `NATIVE_METAL_FORCE_SYSMEM=1`
  2. Quay vùng tìm kiếm Settings + Finder titlebar + 2 nút Back/Forward khi vào/ra Overview để xác nhận **0 khung lỗi** và **không tắt đổ bóng/Liquid Glass**.
- **Bước B — Đo & tối ưu 144 Hz:**
  1. Bật `Apple4=YES` + `sysctl -w hw.unixnu_dpu_ubwc_scanout=2` (kiểm `kern.unixnu_dpu9_ubwc_diag` `flips>0 errs=0`).
  2. Đo FPS thật bằng `tools/pad7/host/fps.sh`, `tools/pad7/measure/prof-ws.sh` và `gNmCpuProf` cho Overview, cuộn Safari/Settings, kéo cửa sổ; kiểm thêm GPU DCVS (`kern.unixnu_gpu_dcvs`) có lên 950 MHz kịp nhịp không.
- **Bước C — Đóng gói & commit sạch:**
  1. Sửa dứt điểm vào `NativeMetal` (`NativeMetal-new` trên `mydnc-mac` → build `nm.bundle` / runtime) và thêm `dpu-ubwc=2` vào `pack.sh` + build `daily30` (gồm cả `NativeUfs.cpp` `wanted = 1`).
  2. Flash `vendor_boot_b` bằng `/work/uke-macos/flash-wait.sh` (giữ `retry` khe B, tuyệt đối không đụng khe A), kiểm chứng lại trên máy thật rồi commit gọn theo từng mục tiêu trên `ruri/pad7-dual`.

---

# Bàn giao Xiaomi Pad 7 Global · 28/12/2026 · mốc 3 đã boot thử một lần

**28/12/2026 23:25: cảm ứng không chạy vì sai firmware màn.** Máy này dùng tấm Tianma (`qcom,mdss_dsi_o82_36_02_0a`), repo mặc định nhúng CSOT (`o82_42_02_0b`). Repo iOSNJBrepo/macOS-uke ghi cùng triệu chứng và cách sửa. Đã đổi mặc định trong `scripts/gen-touch-firmware.py` và thay thẳng 245.760 byte trong `kernel.macho` (sha mới b10a246b…, bản cũ ở `/work/uke-macos/kernel-csot-505f8005.macho`). Ảnh install và daily đã đóng lại, chưa thử trên máy.

**28/12/2026 23:17: macOS 27.3 LÊN TỚI MÀN HÌNH NỀN trên Pad 7** (chủ máy báo bằng mắt). Khởi động lúc 23:13:54 với `boot-macos.img` dùng DarwinBoot `r16-uke` + căn 32 MiB, `vendor_boot-macos-install.img`. Màn hình đen một lúc rồi mới hiện hình nền.
- Còn phải làm: tắt máy sạch, ghi `vendor_boot-macos-daily.img` vào `vendor_boot_b` (bản đang chạy có `data-reset=1`, mỗi lần boot làm mới Data). Chưa đo cảm ứng, Wi-Fi, loa, GPU.

**28/12/2026 23:04: đã chia ổ, xóa Android, ghi macOS và boot slot B lần đầu. Treo trước console.** Android A lên lại bình thường sau khi chia ổ (màn hình chào).
- Màn hình dừng ở vạch xanh lá, xanh dương, hồng: đã vào nhân, dừng quanh lúc bật MMU. Không có màn hình panic.
- Nguyên nhân tìm được: lõi ghim DarwinBoot ở `main` (80d1695), căn 2 MiB và không điền bảng bộ nhớ. Nhân 16K cần nhánh `r16-uke` (510e17d) và `patches/exp-16k/darwinboot-32mb-block.patch` (README, bảng Bootloader). Đã đổi trong `/work/uke-macos/core/drivers/DarwinBoot`, build lại UEFI và `boot-macos.img`. Chưa thử trên máy.
- Bước tiếp: chỉ ghi lại `boot_b`. Lần boot hỏng chưa chắc đã chạy `data-reset=1`, nên giữ `vendor_boot-macos-install.img`.
- Test DarwinBoot trên Linux cần `LD_PRELOAD` libubsan của GCC và `-fno-sanitize=alignment` (hàm giả trong test ghi lệch).

**28/12/2026 khoảng 22:45: bộ cài macOS đã đóng xong, CHƯA ghi gì lên máy.** Chủ máy nói Android trống ("android trắng, solo đi"), đồng ý xóa dữ liệu Android. Vẫn phải có người ngồi cạnh máy trước khi chạy.
- Ảnh ở `/work/uke-macos/images` (có `SHA256SUMS`): `boot-macos.img`, `vendor_boot-macos-install.img` (có `data-reset=1`, chỉ dùng lần đầu), `vendor_boot-macos-daily.img`, `unixnu-root.img`. Chỉ ghi `boot_b`, `vendor_boot_b`, `unixnu`.
- Thứ tự: `split-pad.py --write` (đã chạy khô đạt) → bootloader → xóa `userdata` và `metadata` → thử Android A trước → `flash-root.py --flash` → ghi slot B → `set_active b`. Đường lui: `set_active a`.
- Slot B là firmware 3.0.304, slot A là 3.0.305. Tác giả chạy trên 3.0.302.
- Tham số: `gpu-metal=2 native-ufs-mcq=0 -v -uketextconsole bluetooth=0`. Bluetooth làm treo cứng 5/5 (BRINGUP-MACOS27-UKE-20261219).
- UEFI gốc cần PlatformPeiLibNull, `UKE_VENDOR_BUTTONS=0`; đã sửa trong `/work/uke-macos/uefi-uke`. Lõi `devicetree.py` sửa để nhận cluster `M`.
- Tài khoản macOS và mã máy: `~/.config/uke-pad7/` (riêng tư, không đưa vào Git).

**Đã chạy `fastboot boot boot-diag.img` một lần lúc khoảng 21:16, chủ máy đồng ý.** Không flash, không đổi slot. Máy tự về Android A, ADB và dữ liệu hoạt động.

- Bootloader: product uke, unlocked yes, slot a, successful yes, unbootable no, retry 6. ABL trả OKAY cho cả gửi và boot.
- Mốc USB trên laptop: ngắt lúc 1798467371.57, tín hiệu khởi động lại lúc 1798467397.39, cách 25,8 giây. Lần reboot thường ngay trước đó cách 2,9 giây. Chênh khoảng 23 giây, khớp nhánh vẽ đầy đủ (23,1 giây trong giả lập), không khớp nhánh FDT lỗi (5 giây). Suy ra ảnh đã chạy, FDT và splash_region khớp, PSCI reset hoạt động.
- Chủ máy xác nhận chữ hiện rõ, nên địa chỉ và kích thước framebuffer đúng trên máy thật.
- Có su lại, đã so chỉ đọc: 24 KiB đầu của 6 LUN và devinfo giống từng byte với bản chụp trước khi thử (`~/uke-backup/pre-boot-20261228-2115/after-su`).
- CHƯA biết: EL và địa chỉ FDT thật hiện trên màn hình.

**Đổi hướng 28/12/2026 tối: chủ máy chọn làm macOS 27.3 trước, iPadOS sau.**

**29/12/2026 08:40: nạp daily4 (kernel mới), chờ kết quả trên máy.**
- Người dùng báo: daily3 có Wi-Fi tối 28/12, sáng 29/12 mất hết mạng; cảm ứng rất lag, máy nóng; nghi GPU không nhận. Chưa có log. Chưa SSH vào được lần nào.
- Nghi phạm (chưa chứng minh): `CONFIG_XNU_NATIVE_CS_HASH_CACHE=y` chỉ dành cho kernel 4K. TongHuaQWQ tắt ở commit 61b563a (28/12 23:30), sau bản ta build. Đã áp fef32cd..fddd1c1 (trừ `.github`) vào working tree `worktrees/macos-orig`, chưa commit; gồm cả slab bảng trang SMMU 16K của Adreno740.
- Kernel mới c8ce6752… (build trên Mac 5 phút, firmware Tianma từ nguồn). `scripts/check-16k-contract.py --macho` phải chạy trên `mach.development.bcm2837.unstripped.noctf`, không chạy trên kernel.macho đã đóng gói. Test: smmu_memory và MinimalAppleSEP đạt; `run-core-host.py` không link được trên Linux (thiếu hàm CPU/IOKit).
- `vendor_boot-macos-daily4.img` e81a519f… đã nạp `vendor_boot_b`, retry 7. Quay lui: `vendor_boot-macos-daily3.img` 13983a7c…, kernel cũ `/work/uke-macos/kernel-daily3/`.
- `debug-ssh/ssh/report.sh`: 90 giây sau khi khởi động tự mở báo cáo bằng TextEdit (`/Users/Shared/uke-bao-cao.txt`), log lần trước giữ ở `/var/log/unixnu-debug/prev/`; tự khởi động lại supplicant một lần nếu không thấy mạng; ping <địa chỉ trong ~/.config/uke-pad7> và <địa chỉ trong ~/.config/uke-pad7> mỗi 15 giây.
- Máy bàn: fastboot ở `~/.local/share/uke-platform-tools/`. Lệnh treo dù `devices` vẫn thấy máy thì reset USB (ioctl USBDEVFS_RESET). macOS chưa có USB debug (`usb=1` chỉ bật mạch).

## 29/12/2026 10:20: daily11 đang chạy ở slot B

- **Vào Pad qua cáp USB:** `~/.config/uke-pad7/pad` (`-r` là root) tự chọn cáp trước, Wi-Fi sau. Pad là 10.77.0.214, máy tính cấp địa chỉ bằng kết nối `pad7-usb`. Đo được khoảng 33 MB/s.
- **Nạp bản mới không cần người:** `sysctl kern.unixnu_next_boot=1` rồi `shutdown -r now` đưa Pad vào fastboot; `flash-wait.sh` nạp `vendor_boot_b`.
- **Mã nguồn và mục tiêu:** nhánh `ruri/pad7-dual` của `UniXNU-uke-macOS` (worktree `worktrees/macos-orig`), đã nằm trên `upstream/main`, mỗi mục tiêu một commit. Bắt đầu từ `tools/pad7/README.md`.
- **Độ mượt:** `kern.unixnu_sched_place=3` cho khoảng 43 hình/giây ở Mission Control, tắt đi còn khoảng 22 (lúc máy rảnh). Luồng chính của WindowServer bận 69% thời gian; luồng vsync kẹt khóa 27%, một phần do luồng chính giữ khóa trong lúc chờ GPU ở `finish_external_update`.
- **Wi-Fi:** vẫn hay hỏng, phần lớn lần nối hết giờ ở bước bắt tay khóa. Giả thuyết đồng hồ nhảy đã bị bác bỏ (chương trình Wi-Fi dùng đồng hồ chạy đều).
- **Bản lùi:** `images/vendor_boot-macos-daily10.img`, `daily4`.

## 2026-12-29 00:05 — macOS lên màn hình nền; vá Wi-Fi và loa (chưa thử)

- Người dùng xác nhận: màn hình nền, cảm ứng (firmware Tianma), độ sáng chạy. Hỏng: Wi-Fi, loa, camera; Safari dấu "?"; giật; chấm đen trên cùng.
- **Wi-Fi: thiếu dịch vụ `org.unixnu.wifi.supplicant`** trong gói runtime tự soạn. Log máy: `stage=14 err=0 scans=0`, tức chip chạy nhưng không ai yêu cầu quét. `docs/STATE.md` của board ghi đúng triệu chứng này. Giả thuyết firmware Global khác bản CN đã bị loại: `regdb_xiaomi.bin` và `bd_o82.elf` trong modem 3.0.304/305 khớp hash driver ghim.
- **Loa: gói cũng thiếu plug-in `ShengAudio.driver`** (`/Library/Audio/Plug-Ins/HAL`). Chưa có log âm thanh, nên đây mới là nguyên nhân chắc chắn thiếu, chưa chắc là duy nhất.
- Gói mới dựng bằng `/work/uke-macos/make-runtime.py` (chạy trên Mac, đường dẫn trust cache phải tuyệt đối). Ảnh: `images/vendor_boot-macos-daily2.img` a4e9eefa…, cùng kernel, không `data-reset`. Bản cũ: `images/vendor_boot-macos-daily.img`.
- Safari: UUID ổ AppCryptex đúng với kernel; ổ lại hiện trên desktop dù kernel gắn kiểu ẩn, nên nghi bước gắn của kernel lỗi. Cần dòng log `owner Data: App cryptex … stage … status`.

## macOS: chia bộ nhớ và đầu vào (CHƯA ghi gì lên máy)

- Chủ máy chọn 128 GiB cho macOS. Mô phỏng trên bản sao GPT LUN 0: `userdata` 0x2d3000..0x1b146ff (97,0 GiB), `unixnu` mục 33, 0x1b14700..0x3b146ff (128 GiB). 31 mục đầu không đổi.
- Bảng khai báo 32 mục đã đầy, nhưng LBA 2..5 dành sẵn đủ 128 mục và phần sau mục 32 đang trống ở cả hai bản GPT. Mô phỏng tăng số mục lên 128. `gpt.py` nay tự tăng số mục khi bảng đầy, và dừng nếu vùng dự phòng không trống (13/13 test, đúng kết quả trên bản sao GPT máy này). Chưa commit.
- ABL chấp nhận khi số mục × cỡ mục <= 0x6000, tức 192 mục (`0x3f2c0`, pe0_b8.efi). LUN `sde` gốc đã khai báo 96. Toàn máy có 121 phân vùng. Chưa thử bảng 128 mục trên máy thật.
- `UniXNU-uke-macOS/board.toml` ghi `last_lba = 0x38417fa`, KHÔNG khớp máy này (userdata kết thúc ở 0x3b147fa). Phải dùng số ở trên khi build, không dùng số của board.
- README của repo macOS flash boot_a/vendor_boot_a và ghi đè userdata. Không làm theo, vì mất Android. macOS phải vào slot B và `unixnu`.
- KHÔNG dùng `UniXNU/out/uke/macos-27.3-uke/uke_macos27/kernel/kernel.macho` (build 17:42). Driver trong đó chỉ tìm `userdata`, tức vùng Android.
- 28/12, chủ máy chọn CÀI THEO REPO GỐC (`TongHuaQWQ/UniXNU-uke-macOS` fef32cd, lõi `TongHuaQWQ/UniXNU` nhánh macos daafee3). `worktrees/macos-dual` đã bỏ vì thiếu DPU9, cảm biến, AWDL, Gunyah.
- Bản đang làm: `worktrees/macos-orig`, nhánh `ruri/pad7-dual`, chưa commit; lõi ở `/work/uke-macos/core`. Khác gốc: ShengUfs và NativeUfs chỉ nhận `unixnu`; hình học 128 GiB; `data_gib = 110` (111 không vừa).
- Build nhân trên Mac `mydnc-mac`: `~/uke-macos-build/mac-build-kernel.sh`, log `build.log` (Xcode 26.6 như tác giả). KHÔNG build bản này trên Linux: clang mở thiếu `authenticates-null-values`, bản vá thay thế làm lệch cách ký con trỏ so với kext gốc của Apple.
- Ảnh gốc: `unixnu userdata` trên Linux, log `/work/uke-macos/userdata.log`. Nhân đúng phải chứa `no unixnu partition`, không chứa `no userdata partition`.
- `gen71100_zap.mbn` của máy khác mã ghim: Xiaomi ký theo vùng/ROM, dùng bản của máy.
- Lõi gốc in lệnh `flash userdata` ở bước tạo ảnh. TUYỆT ĐỐI không dùng, chỉ flash `unixnu`.
- `/work/uke-macos/tools/aea.py` giải mã ảnh AEA trên Linux, `vroot.py` tạo bảng băm và đối chiếu chữ ký. OS, SystemOS và App đều đạt.
- Ảnh Data: trên Mac `~/uke-macos-seed/make-seed.command`, cần chủ máy gõ mật khẩu sudo và đặt tài khoản macOS.
- Đầu ra và bộ cài 26C5035r ở `/work/uke-macos/out` (UNIXNU_OUT), log `/work/uke-macos/fetch.log`.

## Bản thử thứ hai, ĐÃ boot một lần lúc 21:37

- Chủ máy đồng ý. ABL trả OKAY. Không flash, không đổi slot. Máy tự về Android A, ADB và pin 92% bình thường.
- USB im 37,2 giây (1798468669.27 tới 1798468706.44). Trừ khoảng 2,9 giây của reboot thường còn khoảng 34 giây, trong khi giả lập là khoảng 19 giây. CHƯA biết do UEFI chạy chậm hơn trên máy thật rồi timer 16 giây reset, hay do treo và watchdog 30 giây cắt. Bootreason chỉ ghi `bootloader`, không phân biệt được. Chủ máy xác nhận giao diện menu với các lựa chọn đã hiện, nên SEC, DXE, BDS, GIC và GOP chạy được trên máy thật.
- GPT 6 LUN và devinfo ngay trước lần này: `~/uke-backup/pre-boot2-20261228-2137/`. Có su lại, đã so: cả 6 LUN và devinfo không đổi (`after-su`).

- `repos/UniXNU/out/uke-check-16k/diag2/boot-diag2.img`, SHA-256 `8ca413fcee32c135bcb387064417f5735afda8750a3af1c2bd8ae808621e4feb`. Nguồn `uefi-diag2`, build bằng `firmware-diag2.sh`, thay đổi trong `diag2/diag2.patch`.
- Chạy SEC, DXE, BDS tới menu UniXNU. Không có driver UFS/SD/PMIC (`UKE_VENDOR_HW=0`), biến UEFI nằm trong RAM. Không payload nên không boot hệ điều hành.
- Tự PSCI reset 16 giây sau khi UkeBootMemoryDxe chạy. Watchdog Gunyah 30 giây được giữ bật để dự phòng, chưa kiểm chứng trên máy. ASSERT ở TPL cao có thể chặn timer; khi đó chờ watchdog hoặc giữ nút nguồn.
- Giả lập `emu/precise.py`: 4/4 nhịp ngắt lên menu rồi reset ở 15,95–15,97 giây; MMIO chỉ chạm SMMU 0x15000000 (đọc) và GIC. `emu/menu.py` cắt ngang theo đồng hồ host nên có lỗi ngẫu nhiên, đừng dùng để kết luận. Giả lập không mô phỏng SMMU, GIC và watchdog thật.
- Mỗi lần boot thêm phải hỏi lại chủ máy.

## Bút Focus Pen thường (M80p)

- Driver hiện chỉ bật chế độ P81c (Pro): lệnh `7b 03` trong `nvt_set_p81c_scan`. Cần tìm mã chế độ và giao thức Bluetooth của M80p từ driver gốc.
- Tham khảo cách ghép bút của OPD2515 (Goodix GT9966, OPPO Pencil 3): https://github.com/GuangYiDing/OPPO-Pad-Mini-macOS-Release . Khác chip cảm ứng nên không chép thẳng được.

## Ảnh thử

`repos/UniXNU/out/uke-check-16k/diag/` (ngoài Git), kiểm bằng `sha256sum -c SHA256SUMS`:

- `boot-diag.img`, boot v4, 1.032.192 byte, SHA-256 `0f5d3ce1ef85b0860d6306e3f87e80a14886795be68d009dad909c9fb5bb8427`. Không ramdisk, không DTB nối sau.
- `SILICIUM_UEFI.fd` biến thể chẩn đoán `8b988d44…`, `sec-diag.patch` là toàn bộ thay đổi nguồn, `ABL-REPORT.md` là báo cáo phân tích ABL của dst. Nguồn ở `uefi-diag/`, build bằng `firmware-diag.sh`. Bản nền không đổi.
- Hành vi: dừng ở SEC trước ArmSmmuDetach. Chớp trắng/đen/trắng/đen, hiện chữ và đếm 20 giây, rồi PSCI SYSTEM_RESET. FDT không khớp thì không ghi màn hình, chờ 5 giây rồi reset.

## Bằng chứng trên host

- Giả lập Unicorn (`emu/run2.py`, `run3.py`) với FDT lấy nguyên từ máy, bật bẫy truy cập lệch hàng: đạt ở EL1, EL2, nạp tại 0xA8000000 và 0xA8080000. Bốn ca FDT xấu (sai splash, thiếu, hỏng, lệch căn) không ghi framebuffer. Không MMIO, SMC duy nhất là 0x84000009. Đối chứng: bản nền bị bắt khi chạm SMMU 0x15000024.
- ABL đang chạy (abl_a, sao lưu ở `~/uke-backup/uefi-stock/`) có lệnh `boot` → 0xaaec0, chỉ từ chối khi máy khóa. Header v4 lấy DTB từ vendor_boot và overlay từ dtbo của slot đang chạy. Gzip nạp ở nền + 0x80000, bỏ qua text_offset. Kernel stock nằm ở 0xA8000000 nên không đè FD 0xA7100000.
- `fastboot boot` KHÔNG hoàn toàn không ghi: ABL xóa bit 55 (unbootable) của boot slot active rồi ghi lại GPT. boot_a đã có bit này bằng 0 trong bản sao lưu, nên nội dung không đổi. Hàm AVB dùng chung với boot thường có nhánh ghi rollback index vào devinfo.
- Panel thật 3200×2136 (DRM mode và ABL), 3048×2032 là sai. PSCI ở `/soc/psci`, method `smc`.
- Trước reboot: slot A successful, không có OTA đang merge, pin 91%.

## Chưa biết, chỉ máy thật trả lời được

Màn hình có còn quét splash sau khi rời fastboot không, stride có đúng 12800 không, và SYSTEM_RESET có được hypervisor chuyển tiếp không. Màn hình đen không đủ để kết luận lỗi: nếu máy tự khởi động lại sau khoảng 25 giây thì mã đã chạy.

## Mốc 3

1. Chủ máy ở cạnh máy. Copy `boot-diag.img` sang laptop, đối chiếu SHA-256.
2. `adb reboot bootloader`. Đọc `fastboot getvar product`, `unlocked`, `current-slot`, `slot-successful:a`. Dừng nếu khác uke / yes / a / yes.
3. `fastboot boot boot-diag.img`. Quay video màn hình. Không dùng `flash`, `set_active`, `erase`.
4. Đường lui: máy tự reset về Android A. Nếu treo, giữ nút nguồn 10–15 giây. Sau đó kiểm tra slot, ADB, và so GPT với bản sao lưu. su tạm có thể mất.

---

# Điểm trước đó · 20:23

**Đang ở mốc 2 trong [PAD7-TEST-PLAN.md](PAD7-TEST-PLAN.md).** Người dùng đã đồng ý bắt đầu. Ưu tiên thử UEFI từ RAM, giữ HyperOS A để quay về. Chưa boot thử, chưa reboot, chưa đổi slot, chưa flash hay sửa GPT. Kernel iPadOS và UEFI là hai đầu ra riêng. Không flash file FD hay Mach-O.

## Mở lại đúng chỗ

Workspace `~/projects/unixnu-uke-allinone`. Đọc AGENTS.md của workspace và device, [PLAN.md](PLAN.md), [DUAL-BOOT.md](DUAL-BOOT.md), [RECOVERY.md](RECOVERY.md). Xem `git status --short` và nhánh trong cả hai repo. Device `repos/UniXNU-uke` ở `4ad59b8`, core `repos/UniXNU` ở `034289fe`, đều trên `ruri/allinone`. Có thay đổi chưa commit ở cả hai. Không reset, không đưa dữ liệu máy, firmware, DTB, khóa hay bản sao vào Git. Workspace cha có thay đổi có sẵn. File xuất phiên cũ `~/dsh-tui-export-1798461720387.md` chỉ để tham khảo.

Linux giữ mã nguồn và bản sao. Mac build qua alias SSH `mydnc-mac`. USB nằm trên laptop G5, kết nối bằng khóa SSH đã có. Không cần lưu mật khẩu. Lệnh đọc lại trạng thái:

```bash
cd ~/projects/unixnu-uke-allinone/repos/UniXNU
D="$PWD/out/uke-check-16k"
U="$D/uefi-uke"
W="$PWD/out/uke/ipados-27.0.1-24A446/uke_ipados27"
tail -8 "$D/build-fw4.log"
tail -8 "$W/logs/firmware.log" | cut -c1-200
~/uke-backup/adb-g5 get-state
~/uke-backup/adb-g5 shell 'getprop ro.product.device; getprop ro.boot.slot_suffix; getprop ro.build.version.incremental'
```

`~/uke-backup/adb-g5` chuyển lệnh ADB qua SSH. Tài khoản `ruri-meiko@100.87.179.8`, cổng USB 1-4. Fastboot trên laptop là `~/Android/Sdk/platform-tools/fastboot`. Máy `uke` 2410CRP4CG, Android 16 OS3.0.305.0.WOZMIXM, bootloader mở theo Android, slot A. Chưa xác minh bằng fastboot. Người dùng đã bật su tạm, lần kiểm tra trả uid=0. Reboot có thể mất su. Không cần nâng quyền để đọc log build.

## Build firmware

Mọi đường dẫn bên dưới dùng D, U, W ở trên. Tệp trong out/ tồn tại cục bộ, không theo Git.

- UEFI `Allenwdk/uefi-uke` main `8044f8f1de532e00c96e29141e563f7d5020700d` ở U. Đã lấy 6 submodule. Dùng wrapper `bash "$D/firmware.sh"` từ core. Đừng chạy trùng hai build vì driver tạm áp dụng rồi hoàn nguyên Gic-Spurious.patch. Wrapper dùng LLVM 21, DEBUG, 8 job, giữ ENABLE_SECUREBOOT và MEMORY_PROTECTION.
- Lỗi lần 1: hardware.dtb sinh từ DTS chung thiếu /reserved-memory. Đã tách 4 DTB từ vendor_boot_a đã sao lưu. SoC ID máy 643 = 0x283, dùng `$D/stock-2.dtb` cho preflight. Cả 4 qua 42 reservation / 77 descriptor. Dữ liệu runtime ở `$D/live-reservations.txt`, splash 0xe3940000 dài 0x02b00000. Cần đối chiếu tiếp phần overlay. Cấu hình uefiplat.cfg stock không có mục MemoryMap, bộ kiểm tra đếm 0 stock regions.
- Lỗi lần 2: thiếu SecParti.cfg. Đã sao lưu thêm uefi_a, uefi_b, xbl_config_a ở `~/uke-backup/uefi-stock/`, đối chiếu SHA-256, dùng uefiextract cục bộ đọc uefi_a. Có cảnh báo thiếu Volume Top File. Đã tìm thấy đúng GUID raw SecParti.cfg và đưa vào `$U/Binaries/uke/RawFiles/`. Không thay bằng file của máy khác.
- Lỗi lần 3: Mu_Basecore trong U thiếu CryptoIndicatorRegistrationLib. Build 4 dùng `out/feeds/mu_basecore-8f10084c` tại đúng pin `cfb93724a06ff86ff5ba971413368a7809ee42a5` từ unixnu.lock. BaseTools build thành công.
- FD dự kiến `$U/Build/ukePkg/DEBUG_CLANGPDB/FV/SILICIUM_UEFI.fd` dài 0x300000. Đây là bản nền đầy đủ, chưa chứa điểm dừng chẩn đoán. Đọc kết quả cuối ở cuối file.

## Việc kế tiếp, theo thứ tự

1. Build 4 thành công, FD nền đã lưu riêng và kiểm tra hash. Bắt đầu từ bước 2. Đọc báo cáo của dst ở `$D/dst-uefi-review.txt`. Không coi bản nền là ảnh boot tạm.
2. Tạo biến thể chẩn đoán riêng trong thư mục build. Điểm dừng đề xuất ở `Platforms/Xiaomi/ukePkg/Library/UkePlatformSecLib/UkePlatformSecLib.c`, sau UkePrepareMemoryMap và trước ArmSmmuDetach, trước DXE, BDS và driver lưu trữ. Kiểm tra đường vào từ BootShim và SecEntry. Xác minh dữ liệu framebuffer thật, kích thước, điều kiện hiển thị và đường reset có kiểm soát trước khi thử. Cấu hình ghi 3200×2136 nhưng có tài liệu nêu 3048×2032. Không giả định stride. Android không có /proc/device-tree/psci/method ở vị trí đã thử.
3. Xác minh ảnh Android boot v4 tự chứa với ramdisk trống và DTB đúng máy. Board gốc chèn linux,initrd-start/end cho vendor_boot chứa FAT UniXNU. Trên máy thật vendor_boot vẫn là Android. Cần chứng minh bản thử không sử dụng vùng đó. README của UEFI chỉ xác nhận bộ cài hai ảnh. Chưa có bằng chứng ABL chấp nhận ảnh thử tạm này. Nếu chưa có đường boot RAM an toàn, dừng ở kiểm thử host và báo lý do. Không tự thay bằng flash, không đổi slot. Chỉ thử khi có người tại máy để xử lý treo và đã xác nhận đường lui.
4. Song song kiểm tra đầu vào iPadOS 24A446, còn thiếu Data seed DBR và bộ ảnh root/payload đủ điều kiện. Không dùng chính sách host-only để boot thật. Chưa có bản sao userdata + metadata ngoại tuyến. GPT LUN 0 đủ 32/32 mục. Mô phỏng trong bộ nhớ với 128 mục khớp board, chưa xác nhận firmware chấp nhận. Không dùng apply hoặc flash. Script mô phỏng `PYTHONPATH=scripts python3 "$D/test-stock-gpt.py"`.

## Bản sao và kernel

- Xem `~/uke-backup/README.txt`. 30 ảnh phân vùng, GPT chính và dự phòng trên cả 6 LUN, đã kiểm CRC và SHA-256. Bản persist chụp nóng có lỗi journal ở một số lần chụp. Bản sao thử từ persist-history/first.img qua e2fsck, kiểm tra lại 332/332 tệp khớp tar. Không đảm bảo phục hồi DRM phần cứng. Không chạy lại read-stock.py trong cùng thư mục đã có dữ liệu.
- Kernel thử 16 KiB `$D/mac-lto/kernel/kernel.macho`, SHA-256 `1710aacc7a6aad814f8b6b73dfccbba6ea9d4dbb11015dde168132fe4020cdb3`. Đã qua prelink với Mac RELEASE/LTO. Còn 50 missing và 37 stubbed. Hai cờ loadable/runtime_qualified trong emitter luôn false. Kernel trong W chỉ là native chưa prelink. Xem [DUAL-BOOT.md](DUAL-BOOT.md) để tái tạo. Mac giữ cây tham chiếu `~/uke-16k.NSoN2t` và NativeMetal V2 `~/uke-metal-build`.
- Đã kiểm thử 74/74 XnuPrelink, 44/44 core, 12/12 dual_sys, 5/5 backup và giả lập flash. Chạy lại `tools/uke.sh check` trong device trước khi bàn giao. Không commit/push trong phiên này.

## Điểm tiếp quản firmware lúc 20:23

**Build 4 đã kết thúc thành công, exit 0. Không còn build đang chạy.** Đã lưu bản nền 3.145.728 byte tại `$D/baseline/SILICIUM_UEFI.fd`, SHA-256 `e47a81f2e749974b9674a5caeffd1a22e571fd2272f01c856fb420a7d09cfb31`. Đã kiểm tra lại bằng sha256sum -c. Bước kế tiếp là thiết kế biến thể SEC chẩn đoán riêng, không boot trực tiếp bản nền. Các lệnh dưới dùng để rà soát khi tiếp tục.

```bash
cd ~/projects/unixnu-uke-allinone/repos/UniXNU
D="$PWD/out/uke-check-16k"
W="$PWD/out/uke/ipados-27.0.1-24A446/uke_ipados27"
FD="$D/uefi-uke/Build/ukePkg/DEBUG_CLANGPDB/FV/SILICIUM_UEFI.fd"
ps -eo pid,etime,comm,args | grep -E '[u]nixnu build firmware|[b]uild -p Platforms/Xiaomi/ukePkg' | cut -c1-180
tail -8 "$D/build-fw4.log" | cut -c1-220
grep -Ei 'error:|: error |not found|no such file' "$W/logs/firmware.log" | tail -12 | cut -c1-220
if test -f "$FD"; then stat -c '%s bytes' "$FD"; sha256sum "$FD"; fi
```

Nếu không còn tiến trình và build chưa hoàn thành, kiểm tra `git -C out/feeds/mu_basecore-8f10084c status --short` trước khi chạy lại. Khi build bị ngắt có thể còn patch GIC tạm, không reset thay đổi khác. Sau khi xác minh không có build trùng và cây nguồn sẵn sàng, chạy `bash "$D/firmware.sh" >"$D/build-fw5.log" 2>&1`. Ghi lại kết quả FD và đổi sang log lần mới nhất.

## 29/12/2026 09:40 — SSH chạy, đo độ mượt và nhiệt

- SSH: `~/.config/uke-pad7/pad CMD` (thêm `-r` để chạy root). Wi-Fi tự nối bằng `/work/uke-macos/debug-ssh/ssh/wifi-join.sh` (daily7). Mật khẩu nằm trong `wifi-net.txt`, không đưa vào Git.
- daily9 (đã đóng gói, chưa thử trên máy): `vsync=120` thay 144, `awdl=0`, khóa ngủ, tự gắn AppCryptex cho Safari, supplicant có log.
- Tấm nền quét 120 Hz (bộ đếm khung INTF1/2). 144 Hz cần đổi h-front-porch 113 -> 18 và lệnh DCS b2/b3 (dtbo gốc, timing@144), cùng clock.
- Lỗi xếp việc: luồng chính WindowServer chạy 43% ở E (0-2), 4% ở X4. 40/48 lần rơi vào E là lúc có nhân nhanh rảnh; cả 8 nhân có vẻ dùng chung một runq của clutch, nhân đang chạy lấy việc trước khi nhân được chọn kịp tỉnh. Cần sửa trong `thread_select`.
- Đo khi bật Mission Control liên tục: ~14 ms CPU WindowServer mỗi khung, GPU gần rảnh. Hình nền động, trong suốt, UBWC scanout: không đổi đáng kể.
- Đã tắt trên máy: `tailspin disable` (bật lại `tailspin enable`), `netbiosd` (ăn 100% một nhân; bật lại `launchctl enable system/com.apple.netbiosd`).
- Wi-Fi trượt ở daily6: AP đã nhận (status 0) rồi máy tự deauth sau 0,1-0,35 giây, chưa rõ vì sao.
- USB: `QcomDwc3Xdci` có mặt nhưng nhà cung cấp chưa mở (PM ready=0); macOS có `AppleUSBDeviceNCM`. Cấu hình đang là `standardMuxOnly`. Mục tiêu: SSH qua cáp.
- ADSP vẫn sập vì thiếu gói cảm biến `/private/var/root/uke-sensors.pack`.
