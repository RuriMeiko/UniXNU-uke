# UKE-PORT — Đánh giá iDroid cho Xiaomi Pad 7 (uke) và kế hoạch hấp thụ vào UKE All-in-One

> **Ngày khảo sát:** 2026-12-28
> **Worktree:** `worktrees/idroid`, nhánh `ruri/uke`, baseline `6a2ebed` (2026-12-12, fork `RuriMeiko/iDroid` từ `tiann/iDroid` v0.12-ish)
> **Tham chiếu UKE:** `repos/UniXNU-uke` (`ruri/allinone` @ `8b80003`) — `docs/allinone/{PLAN,FEATURE-MATRIX,BACKLOG,UPSTREAM}.md`, `boards/ipados/board.toml`, `docs/APPSYNC-20261113.md`, `docs/GPU-NATIVE-METAL-A732.md`, `docs/GPU-PORT.md`
> **Tài liệu iDroid đã đọc:** `README.md`, `KNOWN-ISSUES.md`, `docs/{architecture,building,development}.md`, `docs/gpu/README.md`, `docs/gpu/adreno-740-turnip.md`, `gpu/README.md`, `app/src/dev/idroid/panel/*.java`, `guest/installer/idroid-installd.m`, `tools/fwprep/*`, `docker/*`, `scripts/build-*.sh`, `.github/workflows/apk.yml`

## 0. TL;DR

| Câu hỏi | Kết luận ngắn |
|---|---|
| Pad 7 (SM7675, Adreno 732) chạy được iDroid? | **Có khả năng cao**, nếu kernel ≥ 5.13 (hoặc 5.10 có backport PAC prctl) và đủ 50 GB trống; CPU arm64 LSE/PAuth của SM7675 đạt. **GPU là ẩn số chính**: chưa có bằng chứng Adreno 732 trong repo iDroid; nếu driver Qualcomm dưới floor → tự fallback Turnip; nếu vẫn refuse → CPU rendering (chậm nhưng chạy). |
| Có hỗ trợ iPadOS 27.2.1 / macOS 27.2.1 guest? | **Chưa.** Bản phát hành chỉ có iPhone14,7 iOS 27.2.1 (24B156) và Apple Watch Series 9 watchOS 27.2 (24S118, thử nghiệm). iPadOS 27.2.1 cần bổ sung firmware set + cache patches + registry cho iPad; macOS 27.2.1 khó hơn nhiều (WindowServer/daemon/DT khác), không thực tế cho M6. |
| Build APK trên Linux? | **Một phần.** `ikernel`, `fwprep`, GPU lib/host, và đóng gói APK cần Android SDK/NDK + Java chạy được trên Linux; nhưng Metal bundle + daemon iOS (audio/installer/DNS/camera) cần macOS + Xcode. CI chính thức dùng runner `xcode-27`. |
| Tính hay nên hấp thụ cho bare-metal UKE? | IPA UX (share-sheet/Files, inbox, thông báo lỗi, kiểm tra cryptid/Info.plist), pipeline IPSW kiểu `fwprep` (range download resume + CRC/chunk state + local IPSW in-place + AEA/APFS `ls/extract`), checklist `fwprep data` cho Data seed, preflight/setup UX kiểu `SetupActivity`, Docker arm64 harness cho host tooling, và bộ test Metal + kinh nghiệm driver (UBWC/in-place reads) cho NativeMetal A732. Runtime `ikernel`/PAuth/seccomp/panel link chỉ dùng cho app-mode. |
| App-mode no-flash có đáng thử? | **Có** — thử nhanh bằng release APK trên Pad 7 trước, giữ nguyên Android. Đây là kênh test/fallback, không thay bản bare-metal (iPadOS 27.0.1 + macOS 27.3). |

**Kiểm tra nhanh trên máy này (2026-12-28, x86_64):**
- Có `go 1.26.8`, JDK 21, `adb`, `docker 29.1.3`, `cargo`, `meson`, `ninja`, `cmake`, `aapt2`; **không có** Android SDK (`ANDROID_HOME=/home/rurimeiko/Android/Sdk` không tồn tại), `ANDROID_NDK` chưa set, không có thiết bị `adb` nào.
- `scripts/build-fwprep.sh host` **chạy thành công** (sau khi đặt `GOTMPDIR` sang ext4 vì `/tmp` bị quá hạn mức); tạo `build/host/fwprep` (~11.5 MB, x86-64), usage in đủ `install/ls/extract/decrypt/cache/camera/registry/data/job`.
- `sh -n` / `bash -n` các script build iDroid, `py_compile` `docker/fetch-firmware.py` + `web-panel.py`: **pass**.
- `docs/allinone` và `tools/uke.sh check` trong `repos/UniXNU-uke`: **pass** (active board = `macos`, cả `ipados`/`macos` TOML hợp lệ).
- Chưa build APK do thiếu Android SDK/NDK; không thay đổi code build.

---

## 1. Đánh giá iDroid chạy trên Xiaomi Pad 7 (uke)

### 1.1 Điều kiện CPU / kernel / RAM / storage / Android

Thiết bị: Xiaomi Pad 7 / POCO Pad X1, `uke`, SM7675 “Cliffs”, Adreno 732 (`0x43030b00`), 8 GB / 12 GB RAM, 128/256 GB UFS, panel 3200×2136, HyperOS trên Android 15/16.

| Hạng mục | Yêu cầu iDroid (README, KNOWN-ISSUES, `Setup.java`, `Device.java`) | Pad 7 (uke) | Đánh giá |
|---|---|---|---|
| CPU | arm64, bắt buộc `atomics` (LSE); `lrcpc`, `jscvt`, `paca`, `pacg` có thể vá trong shared cache hoặc xử lý mềm | SM7675 dùng Cortex-X4 + A720 + A520, arm64-v8a, Armv8.3+/v9 features (có LSE, PAuth, RCpc, JSCVT) | **Đạt**, nên kiểm tra thực tế `/proc/cpuinfo` (`Features`) trên máy. Nếu thiếu `lrcpc/jscvt/paca/pacg` sẽ hiện amber “làm trong phần mềm”, không chặn. |
| Kernel | Linux **5.13+** (cần `PR_PAC_SET_ENABLED_KEYS` để tắt PAuth key); hoặc **5.10** nếu CPU không PAuth, hoặc 5.10 GKI có backport PAC prctl | HyperOS Android 15/16 trên SM7675 thường là GKI 5.15/6.1, nhưng chưa có số liệu xác nhận trong repo | **Nhiều khả năng đạt** nếu `uname -r` ≥ 5.13; nếu là 5.10 phải thử `prctl(60,...)` (Setup tự probe). Chạy `adb shell uname -r` trước. |
| RAM | README: **8 GB**; `Setup.MEMORY_RECOMMENDED = 6 GiB + 1` (điện thoại 8 GB báo ~7 GiB vẫn đạt; < 6 GiB chỉ amber) | 8 GB hoặc 12 GB; bản 8 GB báo usable khoảng 7+ GiB | **Đạt** cả 8/12 GB. Bản 8 GB sẽ chật hơn khi Android + iOS (~28 GB root + app) chạy cùng lúc; 12 GB thoải mái hơn. |
| Free storage | **50 GB trống** khi tải firmware từ Apple (toàn bộ quá trình); **ít hơn khi dùng local IPSW**: `storageNeededLocal = 50e9 − 10,804,578,692 ≈ 39,2 GB` (chưa kể bản thân file IPSW ~11,4 GB). Root đã giải nén ~28 GB. | 128/256 GB UFS; phải kiểm tra `df` | **Cần ≥ 50 GB trống** cho luồng trong app; local IPSW cần ~39,2 GB trống trong app + file IPSW ~11,4 GB. Bản 128 GB nên dọn trước; có `files/setup-ignore-space` để test nhưng không khuyến nghị. |
| Firmware | iOS 27.2.1 (24B156) cho iPhone14,7, tải 3 member (~10,8 GB theo `Device.java`; IPSW ~11,4 GB); hoặc watchOS 27.2 cho Watch7,1 | Không có bản iPadOS/macOS trong `Device.java`/`fwprep`/`fetch-firmware.py` | Chạy được **guest iPhone iOS 27.2.1** như máy ảo iOS trên tablet (chưa phải iPadOS guest). |
| Android | App `dev.idroid.panel`, `minSdk 26`, `targetSdk 33`, plain Java + JNI; cần lift phantom process limit (Android 12+), không cần root | Android 15/16 HyperOS đáp ứng minSdk; có thể lift bằng Developer options hoặc ADB (`device_config`) | **Đạt**, nhưng HyperOS có thêm rủi ro kill nền và cần bật “USB debugging (Security settings)” cho lệnh ADB. |
| Màn hình / orientation | PanelView fit-aspect và letterbox khi tỉ lệ khác; manifest khoá `screenOrientation="portrait"` cho MainActivity/Setup/Settings; guest iPhone 1170×2532 (0,462) | Panel 3200×2136 (3:2), tablet dùng ngang | **Hạn chế UX:** app chạy dọc, guest iPhone được vẽ lớn nhất theo chiều cao, chừa hai dải đen hai bên; chưa tận dụng bàn phím cover/ngang. Muốn đẹp phải sửa fork (orientation/panel/tablet guest). |

### 1.2 GPU — Adreno 732 / SM7675, KNOWN-ISSUES và docs/gpu

Các dữ kiện trong iDroid:

- `KNOWN-ISSUES.md` mục **GPU**:
  - Adreno “mostly supported”: máy test là **Adreno 840**; lỗi first-boot trên **750, 825, 829, 830** đã fix ở v0.2.
  - **Adreno 740** (Snapdragon 8 Gen 2) có driver Qualcomm dưới floor nên phải vẽ qua **Mesa Turnip** đi kèm APK (`docs/gpu/adreno-740-turnip.md`).
  - “Some models fail the GPU check (the Snapdragon 7 Gen 4's, #61).”
- `docs/gpu/adreno-740-turnip.md`:
  - Trên Xiaomi 13 Ultra (Adreno 740, HyperOS Android 16, kernel 5.15, driver V@0676, Vulkan 1.3.128), `metal2vulkan-runtime` từ chối driver hệ thống vì thiếu `shaderInt64`, `shaderTessellationAndGeometryPointSize`, `shaderOutputLayer`, `shaderOutputViewportIndex`, `VK_EXT_calibrated_timestamps` + time domains. Turnip cung cấp đủ (trừ calibrated timestamps; floor đã được nới cho các extension đó), và `gpu-host --driver` nạp Turnip qua `libidroid_vulkan.so` + libadrenotools.
  - Mặc định Turnip chạy `TU_DEBUG=noubwc` (không nén UBWC) để tránh chấm đen hình thoi do lệch `TP_UBWC_FLAG_HINT` giữa driver hệ thống và Turnip khi SurfaceFlinger composite. Có thể tắt noubwc bằng `files/gpu-host.args`:
    ```
    -v
    --env
    TU_DEBUG=
    --env
    FD_DEV_FEATURES=enable_tp_ubwc_flag_hint=1
    ```
    (đã thấy flicker trên Galaxy S23 One UI 9 khi bật hint, nên chỉ bật sau khi biết firmware Pad 7 đặt hint).
- `gpu/README.md` / `docs/gpu/README.md`:
  - `gpu-host` thử driver hệ thống trước, rồi Turnip; nếu cả hai không lên được thì boot CPU (`files/no-gpu` ép CPU). `files/gpu-driver` nhớ driver lần trước; update APK/OS sẽ thử lại driver hệ thống trước.
  - In-place attachment reads (`[[color(n)]]`) trên Adreno có 4 fix trong `gpu/patches/metal2vulkan` (clear `DontCare` về 0, bật `VK_EXT_rasterization_order_attachment_access`, barrier load→read, hai-subpass own-inputs cho driver Qualcomm single-sample ≥2 color attachment để né lỗi FlexRender 840). `GuestFiles` ghi managed preference `CAEnableDeepFramebuffer=false` để Core Animation composite BGRA 8-bit thay vì framebuffer sâu RGB10A8_2P_XR10.
  - Một số hạn chế đã biết: `cameracaptured` không dùng GPU; Core Animation precompiled pipelines/compressed images tắt; compute blur chạy render pass; video YCbCr 444f lệch xanh; `gpu-host` thiếu surface seed/refill; chưa chạy thử first boot Data volume mới với GPU.
- **Adreno 732 / SM7675 trong UKE** (`docs/GPU-PORT.md`, `docs/GPU-NATIVE-METAL-A732.md`, `boards/ipados/board.toml`):
  - chip ID `0x43030b00`, `qcom,adreno-gpu-gen7-11-0`, model `Adreno732`, **cùng family `ADRENO_7XX_GEN2` với A740**; Mesa device table dùng `FD735`. GMEM 1,5 MiB; firmware `gen71100_*`.
  - UKE bare-metal dùng NativeMetal V2/A732 trực tiếp trên PM4 (không qua Vulkan); điều này không đảm bảo driver Vulkan của Qualcomm/Turnip trên Android chấp nhận A732, nhưng cho thấy A732 thuộc dòng 7xx Gen2 mà Turnip/iDroid đã có kinh nghiệm với A740.

**Kết luận GPU Pad 7:**

1. **Chưa có bằng chứng chạy iDroid trên SM7675/Adreno 732** trong repo; phải test thật và lấy `gpu-probe.log` bằng Settings → Share logs.
2. Issue **#61** là **Snapdragon 7 Gen 4 (SM7750-AB / Adreno 722)** trên Nothing Phone (4a) Pro / OPPO Reno 15 5G (Android 16/17), **không phải** Pad 7 (SM7675 / Adreno 732). Tuy vậy #61 vẫn mở (GPU check fail, iDroid 0.8 trên Adreno 722 báo `backboardd: Metal failed to build render pipeline`, trước đó bản 0.6/0.7 có chạy nhưng glitch) → cho thấy rủi ro “Adreno 7xx khác nhau” và regression giữa các release là có thật.
3. Với Adreno 732, kỳ vọng hợp lý:
   - Nếu driver Qualcomm HyperOS trên Pad 7 đủ floor → chạy trực tiếp driver hệ thống.
   - Nếu thiếu `shaderInt64`/các feature như A740 → APK tự thử **Turnip** (package có `libvulkan_freedreno.so`, `libidroid_vulkan.so`; Turnip hỗ trợ Adreno 6xx/7xx, có FD735 cho A732). Trên kernel 5.15 có thể thiếu `VK_EXT_calibrated_timestamps` (KGSL ioctl không có) nhưng floor hiện đã chấp nhận.
   - Nếu cả hai driver bị refuse → **CPU rendering** vẫn boot được (chậm), Setup hiện GPU amber.
4. Cần theo dõi riêng: chấm đen UBWC, flicker khi bật hint, màu/video YCbCr, Safari/WebKit GPU, icon/wallpaper render lỗi; `gpu-host.log` phải không có `refused`/`abort`/lost device.

### 1.3 Khả năng hỗ trợ iPadOS 27.2.1 / macOS 27.2.1 guest trên Pad 7

Hiện trạng code iDroid:

- `Device.java` chỉ có hai entry:
  - `PHONE`: `iPhone14,7`, iOS 27.2.1 / 24B156, IPSW URL `...iPhone14,7_27.2.1_24B156_Restore.ipsw`, kích thước 11.435.790.353 byte, members `Firmware/all_flash/DeviceTree.d27ap.im4p` + `141-09773-235.dmg.aea` + `141-10327-223.dmg.aea`, storageNeeded 50 GB, aspect 1170/2532.
  - `WATCH`: `Watch7,1`, watchOS 27.2 / 24S118, IPSW 5.578.255.034 byte, 2 members, storageNeeded 24 GB, aspect 352/430 (thử nghiệm trong app, dùng chung `gpu-host` với bundle watchOS).
- `tools/fwprep/install.go` hardcode đúng 2 firmware set trên; `tools/fwprep/cache.go` có `patchesByCache` theo UUID shared cache cho iPhone 27.2.1 và watchOS 27.2, kèm `codePatches` ghi địa chỉ cố định (ví dụ QuartzCore `0x184301BB4`, `0x1846BA540`).
- `tools/fwprep/registry.go` dựng IOKit registry từ device tree iPhone/Watch, thêm service pin/motion/display/battery theo `phoneAdded`/`watchAdded`.
- `docker/fetch-firmware.py` cũng mirror đúng 2 device trên.

Để có **iPadOS 27.2.1 guest** trong app mode cần fork thêm (khả thi nhưng là việc riêng):

1. Chọn model iPad trong bản 27.2.1, thêm `Device` entry: IPSW URL/size, member names/sizes (System volume, OS cryptex, device tree), `storageNeeded`, aspect/panel (3200×2136 hoặc panel iPad), install weights.
2. Đồng bộ `fwprep install.go` (`firmwares`), `localipsw.go`/`Device` metadata, `docker/fetch-firmware.py`, và `iccid`/panel identity.
3. Bổ sung `codePatches` + UUID shared cache cho iPadOS 27.2.1 (nếu không, patcher “no Metal device / CAMetalContextCreate” sẽ trỏ sai địa chỉ), đồng thời kiểm tra `phoneAdded`/fills của `registry.go` cho device tree iPad.
4. Sửa UI/orientation (đang khoá portrait, chuỗi “iPhone”, panel 1170×2532), có thể thêm `files/` mode tablet.
5. Test lại toàn bộ: launchd, SpringBoard, panel link, GPU, IPA, network. Bản watch cho thấy kiến trúc `Device`/`identity` cho phép thêm device thứ 3, nhưng iPad chưa được thử.

**macOS 27.2.1 guest** khó hơn nhiều:

- Không có SpringBoard; userland macOS dùng WindowServer/Dock/Finder, launchd jobs, framework/daemon và hardware expectations khác iPhone/iPad.
- iDroid chỉ build `guest/*` bằng iOS SDK (`arm64e`, iPhoneOS); `fwprep data`/pruned daemon list/launchd cache đều dành cho iOS.
- `registry.go` và `fwprep cache` chưa có patch/identity cho macOS; panel/IOKit services khác.
- Không thực tế trong M6. Bare-metal UKE đã có macOS 27.3 (16 KiB, NativeMetal V2, DPU9…); app-mode macOS 27.2.1 chỉ nên coi là thí nghiệm dài hạn, không nằm trong tiêu chí M6.

**Đề xuất:** thử nghiệm app-mode trên Pad 7 dùng **guest iPhone iOS 27.2.1** trước (đúng phần iDroid hỗ trợ), coi như bản “iOS no-flash”; còn iPadOS 27.2.1/macOS 27.2.1 để bare-metal UKE lo (iPadOS 27.0.1 / macOS 27.3 hiện tại, nâng version sau).

### 1.4 Build APK trên Linux?

Từ `docs/building.md`, `gpu/README.md`, `scripts/build-*.sh`, `.github/workflows/apk.yml`:

| Thành phần | Công cụ cần | Linux? |
|---|---|---|
| `ikernel` (`scripts/build.sh`) | CMake, Ninja, Android NDK 29 (`aarch64-linux-android33-clang`) | **Được** (nếu có NDK) |
| `fwprep` host/android (`scripts/build-fwprep.sh`) | Go ≥ 1.26 + cgo/LZFSE; NDK cho bản Android | **Được** (bản host đã build thử thành công tại đây) |
| GPU `lib` + `host` (`scripts/build-gpu.sh lib host`) | Rustup nightly theo `reims-vgpu`, target `aarch64-linux-android`, NDK 29 | **Được** trên Linux (cần cài toolchain/cargo target) |
| GPU `bundle` (Metal bundle iOS) | `xcrun`, iOS SDK, `codesign`, `vtool`; `RVG_COMMITTED_METALLIBS=1` chỉ bỏ bước compile metallib | **Không** nếu không có Xcode/iOS SDK (Linux host luôn cần SDK cho bundle) |
| `driver` (Turnip + libadrenotools) | NDK, CMake/Ninja, Meson, Mako, PyYAML, flex/bison, glslangValidator, Rust? (meson cross) | Có thể build trên Linux nếu đủ tool; CI hiện làm trên macOS (`brew install meson bison flex glslang`) |
| `build-audio.sh`, `build-installer.sh`, `build-dns.sh`, `build-camera.sh` | `xcrun -sdk iphoneos clang -arch arm64e`, `codesign` | **Không** (macOS + Xcode) |
| `build-apk.sh` (đóng gói) | Android SDK platform 36 (`android.jar`), build-tools (`aapt2`, `d8`, `zipalign`, `apksigner`), JDK, `zip`, `keytool`; không dùng Gradle | **Được** trên Linux nếu có SDK; nhưng APK sẽ thiếu các thành phần iOS SDK nếu không có sẵn `build/guest-*`/`build/gpu/bundle` từ máy Mac/CI |
| CI phát hành `.github/workflows/apk.yml` | Runner `xcode-27`, `ANDROID_HOME/ndk/29.0.14206865`, platform android-36, Go, Rust cache, Turnip cache, ký bằng `ANDROID_KEYSTORE` | macOS runner; tag `v*` tạo release |

**Kết luận:** Linux build được “xương sống” (ikernel, fwprep, GPU lib/host, đóng gói APK, và có thể Turnip) nhưng **muốn APK đầy đủ (có audio, idroid-installd, DNS, Metal bundle, camera) cần macOS/Xcode** (CI hiện tại dùng macOS `xcode-27`). Máy dev này thiếu Android SDK/NDK nên chưa đóng gói APK được; chỉ xác nhận `fwprep` host + syntax scripts + Python Docker.

### 1.5 Các cảnh báo vận hành khác

- **Phantom process:** Android 12+ giới hạn 32 process con/app; boot iOS cần ~210 process. App hướng dẫn bật “Disable child process restrictions” (Developer options, Android 13+) hoặc chạy ADB:
  ```sh
  adb shell device_config set_sync_disabled_for_tests persistent
  adb shell device_config put activity_manager max_phantom_processes 2147483647
  adb shell settings put global settings_enable_monitor_phantom_procs false
  ```
  Xiaomi/Redmi/POCO cần bật thêm **USB debugging (Security settings)** để lệnh cuối không bị từ chối; reboot có thể xoá giới hạn ADB (app nhớ trạng thái ADB nhưng user phải chạy lại khi iOS bị dừng).
- **HyperOS background:** cần battery unrestricted (app có nút mở Settings `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`), bật autostart, khoá app trong recents; khi chuyển sang app khác iOS vẫn chạy nền nhưng HyperOS có thể kill.
- **Mạng:** iOS hiển thị Wi-Fi tắt / không có cellular dù ra Internet qua Android; một số app DNS lỗi (#210), WebKit ép TCP cho HTTPS; listening socket chỉ loopback.
- **Pháp lý / dữ liệu:** APK không chứa firmware Apple; tải trực tiếp từ CDN Apple theo license Apple, người dùng tự chịu trách nhiệm tuân thủ; 50 GB / ~10,8 GB mạng; update firmware/đổi device có thể phải tải lại.

---

## 2. Tính hay của iDroid có thể hấp thụ vào UKE All-in-One (bare-metal iPadOS/macOS)

Bảng phân loại rõ: **port được cho bare-metal**, **chỉ app-mode/không liên quan bare-metal**.

| Tính năng iDroid | Vị trí trong iDroid | Bare-metal UKE hấp thụ được? | Ghi chú triển khai |
|---|---|---|---|
| **IPA installer / share-sheet** | `app/.../Installer.java`, `InstallActivity.java`, `guest/installer/idroid-installd.m`, `adb` signing trong daemon | **Có (UX + handoff)**. Runtime cài IPA của UKE đã mạnh hơn: `boards/ipados/board.toml` bật `payload.runtime.appsync = true`, `appsync=1`; core có `/usr/libexec/unixnu-appinst` dùng `LSApplicationWorkspace installApplication:withOptions:error:` + AppSync (`installd`/`helper`/`SpringBoard` hooks) + sửa chữ ký ad-hoc bằng ldid trong installd. | Không copy daemon `idroid-installd` (nó tự tạo MCM container/rebuild LS DB, dựa vào ikernel). Hấp thụ: app UIKit/Files nhận `.ipa` (document picker + “Open in”), giải nén `Payload/` vào inbox, kiểm tra dung lượng 2×, chặn path traversal, nhận `Info.plist` XML lẫn binary, phát hiện IPA mã hoá FairPlay (`LC_ENCRYPTION_INFO_64.cryptid`), thông báo lỗi, hàng đợi `.part` + rename + FIFO `.wake`, rồi gọi `/usr/libexec/unixnu-appinst`. IPA FairPlay vẫn cần iAuth/giải mã trước (M5). |
| **Shared Android folder / ADB bridge** | `Installer.java` dùng `/private/var/mobile/Media/iDroidInbox`; `GuestFiles.java` copy asset app vào root mỗi boot; không có mount `/sdcard` thật trong code hiện tại | **Bare-metal: một phần** (inbox/Files folder + daemon). **Android↔iOS folder + ADB bridge: app-mode/dual-boot only.** | Bare-metal: tạo thư mục Files-visible (Media/UKEInbox), watcher launchd, nhận file qua Files.app / USB-C / SSH (`scp`); không có `adb` trong XNU. Nếu dual-boot giữ Android (M4): cần bố trí shared partition hoặc copy qua app-mode; iDroid cũng chưa mount `/sdcard` — chỉ inbox một chiều. |
| **`fwprep` tải/giải nén IPSW trên máy** | `tools/fwprep/` (Go+cgo LZFSE: `install`, `cache`, `registry`, `data`, `job`, `ls/extract/decrypt`, `local-ipsw`), `FirmwareDownload.java`, `docker/fetch-firmware.py` | **Có, ở dạng host/tooling + checklist**; **on-device rootfs installer: app-mode only**. | Hấp thụ thuật toán tải member bằng HTTP Range song song (6 kết nối, chunk 32 MiB, file `.part.chunks` resume, CRC32 ZIP), local IPSW đọc in-place không copy, `ls/extract/decrypt` AEA/APFS, thông báo `step/progress`, và `fwprep data` (Data volume restore leftovers: `SetupDone`, `SBDontLockEver`, `CAEnableDeepFramebuffer`, stage system apps, prune poster proxy apps, launchd cache prune, disabled daemons, timezone). UKE bare-metal không cần unpack rootfs kiểu iDroid vì đã có `unixnu ipsw fetch` + `OS/SystemOS` window image + Signed Root Policy + Data seed; dùng để bổ sung UX download resume/verify + rà Data seed cho 27.2.1/macOS. Lưu ý license GPL-3.0-or-later của iDroid vs BSD-2-Clause-Patent của UKE. |
| **Setup / installer UX** | `SetupActivity.java`, `Setup.java`, `DownloadService.java`, `FirmwareInstall.java`, `LogShare.java` | **Có (ý tưởng/UX/document)** | Mượn checklist xanh/vàng/đỏ (CPU, kernel, RAM, storage, phantom, battery), hướng dẫn riêng Xiaomi, tính dung lượng “whole vs local IPSW”, resume download, nút chia sẻ log/`gpu-host.args`. Áp vào `docs/INSTALL.md` + `tools/uke.sh preflight`/`doctor`, và (tuỳ chọn) app “UKE Installer” trên iPadOS; không cần `ikernel`. |
| **Docker arm64 test harness** | `Dockerfile` (multi-stage gcc/golang, debian-slim), `docker/entrypoint.sh`, `web-panel.py`, `fetch-firmware.py`, `docker-compose.yml` | **Có cho host-side tooling/userland prep; không thay boot XNU** | Container iDroid chạy ikernel iOS userland trên arm64 Linux 5.13+ (`seccomp=unconfined`, ≥8 GB RAM cho Docker, ~40 GB disk), không chứa firmware; hữu ích test `fwprep`/rootfs/IPA daemon/docs, CI arm64. Bare-metal UKE kernel vẫn cần build macOS + flash; Pad 7 không chạy Docker trừ khi dùng Gunyah EL2 Linux VM (bonus M4+). Máy x86_64 hiện tại chỉ nên dùng để test static/host tool hoặc `buildx` arm64 emulation, không đại diện cho tốc độ/seccomp. |
| **ikernel / PAuth / shared cache / IOKit registry** | `kernel/` (seccomp trap, Mach/BSD/IOKit, shared arena), `tools/fwprep/cache.go` (rebase slide 0, TPIDRRO `x18`, PAuth/RCpc/JSCVT rewrite, `codePatches` theo UUID), `fw/isa_census.py`, `tools/fwprep/registry.go` | **Ý tưởng/test tool: có**; **runtime: app-mode only** | Bare-metal XNU chạy native arm64e (PAuth thật), không cần tắt key/rewrite cache. Hấp thụ: (a) `fw/isa_census.py` để audit tập lệnh shared cache firmware mới (LSE/PAuth/RCpc/JSCVT) cho iPadOS/macOS 27.x; (b) cách gắn `codePatches` theo UUID cache + incremental `-patch-only` như mô hình prelink/root-policy của UKE; (c) `registry.go` như tài liệu tham chiếu để thêm service IOKit/ADT tổng hợp (battery, motion, HID, display, `AHSFirmwareReadyNotifier`) — UKE đã có `make-uke-adt.py`/driver thật; (d) `fwprep data` daemon-disable list/restore leftovers. `ikernel` trap/panel/audio link/guest networking chỉ có giá trị app-mode. |
| **Metal → Vulkan `reims-vgpu` testbench** | `gpu/`, `gpu/host/`, `gpu/patches/{reims-vgpu,metal2vulkan}`, `tests/guest/metal*.m`, `gpu/tests/{regress,stress,kill,lib-tests}.sh`, `gpu/perf/`, `gpu/record/` | **Testbench/kinh nghiệm: có**; **reims-vgpu runtime: app-mode only** | Bare-metal UKE dùng **NativeMetal V2** trực tiếp Adreno 732 PM4, không qua Vulkan; nên `reims-vgpu`/`metal2vulkan` chỉ dùng cho app-mode (và tham chiếu cách xử lý A7xx). Hấp thụ: bộ test `metaltri/metalfetch/metalsurf/metaldev/metalblur` (đặc biệt `metalfetch` test `[[color(n)]]` in-place attachment reads) để chạy trên NativeMetal A732; bảng lỗi/xử lý đã biết (UBWC hint, shader compiler crash, small floor, video YCbCr, RenderBox). `gpu/record`/perf scripts phụ thuộc panel link ikernel nên chỉ app-mode. |

### 2.1 Điều cần tránh khi hấp thụ

- **Không nhân đôi AppSync:** UKE đã có `/usr/libexec/unixnu-appinst` + `appsync=1` + owner trust. Việc thiếu duy nhất là **đường vào từ người dùng** (share-sheet/Files/importer) và **thông báo/queue** — hấp thụ phần UX đó, không mang MCM container/Machinery của iDroid sang XNU.
- **Không copy mù `fwprep data`:** danh sách disable daemon/framebuffer setting của iDroid viết cho iOS 27.2.1 iPhone14,7; UKE iPadOS 27.0.1 (24A446) và macOS 27.3 (26C5035r) có daemon/Data seed/root policy khác. Dùng làm checklist đối chiếu, test từng mục.
- **License:** iDroid GPL-3.0-or-later, `gpu/patches` GPL-2.0+/LGPL-3.0+, `tools/fwprep/aea` MIT; UKE BSD-2-Clause-Patent. Nếu chép code, giữ SPDX và ghi nguồn; phương án sạch là reimplement thuật toán/UX trong script BSD hoặc để tool GPL riêng dưới `tools/`.
- **Trademark:** fork APK iDroid đổi tên/icon/package nếu phát hành theo `TRADEMARKS.md`; key ký release chính thức là private.

---

## 3. Kế hoạch thử nghiệm “app mode no-flash” cho Pad 7

Mục tiêu: chạy **iOS 27.2.1 iPhone14,7** trên Xiaomi Pad 7 trong app Android, **không root, không flash, giữ nguyên Android/HyperOS**; đánh giá xem có dùng làm kênh test/fallback được không. Không thay bản bare-metal UKE.

### 3.1 Tiền đề & kiểm tra thiết bị

Trên Pad 7 bật Developer options + USB debugging (và **USB debugging (Security settings)** trên HyperOS), cắm ADB, kiểm tra:

```sh
adb devices -l
adb shell uname -r                         # cần >= 5.13 (hoặc 5.10 có PAC prctl)
adb shell cat /proc/cpuinfo | grep -m1 -E 'Features|Features\s*:'
adb shell getprop ro.product.cpu.abi       # cần arm64-v8a
adb shell getprop ro.build.version.release
adb shell getprop ro.mi.os.version.release 2>/dev/null || true
adb shell dumpsys meminfo | head -20       # tổng RAM
adb shell df -h /data                      # cần >= 50 GB trống (hoặc ~39,2 GB + IPSW ~11,4 GB)
```

Kỳ vọng: `arm64-v8a`; `Features` có `atomics` (bắt buộc), tốt nhất có `paca`, `pacg`, `lrcpc`, `jscvt`; kernel 5.15/6.1+ (nếu 5.10 phải có prctl 60); RAM usable > 6 GiB (bản 8 GB) hoặc 12 GB; `/data` trống ≥ 50 GB.

### 3.2 APK: dùng release trước, fork build sau

**Cách A — nhanh nhất (khuyến nghị cho lần đầu):**

1. Tải APK mới nhất từ `https://github.com/tiann/iDroid/releases/latest` (hoặc fork `RuriMeiko/iDroid` nếu đã có release mới); baseline repo này tương ứng v0.12-ish (`6a2ebed`, 2026-12-12). Kiểm tra file `.apk.sha256` nếu có.
2. `adb install -r iDroid-*.apk`.
3. Kiểm tra APK có đủ thành phần (release CI fail nếu thiếu; bản tự build có thể thiếu):
   ```sh
   unzip -l iDroid-*.apk | grep -E 'libikernel|libfwprep|libgpuhost|libreims_vgpu|libvulkan_freedreno|libidroid_vulkan|assets/daemons|assets/audio|assets/gpu/'
   ```
   Phải thấy tối thiểu `libikernel.so`, `libfwprep.so`, `libgpuhost.so`, `libreims_vgpu.so`, `libreims_vgpu_compile.so`, `assets/gpu/reims-graphics.bundle`, `assets/daemons/idroid-installd`, `assets/daemons/idroid-dns`, `assets/audio/iDroidAudio.driver`; muốn có Turnip thì thêm `libvulkan_freedreno.so` + `libidroid_vulkan.so`.
4. Nếu cài bản tự build ký key khác với bản chính thức → `adb uninstall dev.idroid.panel` trước (hoặc đổi `package`/tên/icon theo `TRADEMARKS.md` nếu phát hành).

**Cách B — build fork (khi cần sửa orientation/tablet hoặc thử A732):**

- Cần Android SDK platform 36 + build-tools + NDK `29.0.14206865` + Go + JDK + CMake/Ninja; nếu build đầy đủ thêm Xcode/macOS để build `guest/*` và Metal bundle (hoặc chạy GitHub Actions workflow `.github/workflows/apk.yml` trên runner macOS / `workflow_dispatch`).
- Trên Linux có thể build trước `scripts/build.sh`, `scripts/build-fwprep.sh android`, `scripts/gpu-sources.sh && scripts/build-gpu.sh lib host` (và có thể `python3 docker/fetch-firmware.py` cho firmware), nhưng audio/installer/DNS/camera/bundle cần lấy từ Mac/CI.
- `scripts/build-apk.sh` in cảnh báo `build-apk.sh: no ...` cho thành phần thiếu — đừng bỏ qua nếu muốn IPA installer/audio.

### 3.3 Chuẩn bị firmware trên Pad 7

Hai đường trong SetupActivity → Firmware:

| Đường | Cách làm | Dung lượng / thời gian | Lưu ý |
|---|---|---|---|
| **Download từ Apple CDN** | Trong app chọn Download; app tải 3 member của iPhone14,7 27.2.1 (10.804.578.692 byte ≈ 10,1 GiB) bằng HTTP Range 6 kết nối, chunk 32 MiB, ghi `.part` + `.part.chunks`, resume được, verify CRC32 ZIP trước khi đổi tên; DownloadService foreground + notification | Cần **≥ 50 GB** trống; tùy mạng (CDN Apple có thể chậm) | Giữ app/notification sống; pause/resume được; nếu lỗi mạng tự retry |
| **Local IPSW** | Chọn file `.ipsw` qua SAF (`ACTION_OPEN_DOCUMENT`), app đọc seekable in-place, chỉ đọc các member cần, không copy AEA lớn | Cần **~39,2 GB** trống trong app + file IPSW (~11,4 GB) đã có trên máy; nhanh hơn, tốn ít mạng | File IPSW phải đúng kích thước 11.435.790.353 byte; hữu ích khi mạng chậm hoặc test lại |

Sau khi firmware sẵn sàng, nhấn **Prepare/Install**: `libfwprep.so install` chạy 5 bước (`system`, `cryptex`, `cache`, `registry`, `data`), ~2 phút trên máy test (Adreno 840), có thể lâu hơn trên Pad 7; kết quả root ~28 GB trong `files/root`. Có thể bật/tắt `files/setup-ignore-space`, `files/no-gpu`, `files/ikernel.args` (xem `docs/building.md`, `docs/development.md`). Lần boot đầu chậm hơn (migrate 49 app hệ thống; có thể vài phút → ~10 phút), các lần sau < 1 phút, không có lock screen.

### 3.4 Các bước thử nghiệm và log

1. Cài app, mở app; chạy hết SetupActivity: **Check device** → **Graphics** → **Background** → **Firmware** → **First boot**.
2. Nếu máy dùng Xiaomi: lift phantom process bằng ADB (mục 1.5) hoặc bật “Disable child process restrictions” trong Developer options; bật battery unrestricted; bật autostart/khoá recents.
3. Theo dõi log:
   ```sh
   adb logcat -s iDroid:* | tee pad7-idroid-logcat.txt
   adb shell run-as dev.idroid.panel cat files/ikernel.log   # nếu bản debug/run-as được
   adb shell run-as dev.idroid.panel cat files/gpu-host.log
   adb shell run-as dev.idroid.panel cat files/gpu-probe.log
   ```
   Hoặc long-press icon iDroid → **Settings** → **Share logs** (ZIP gồm logcat/ikernel/gpu-host/gpu-probe) ngay sau lỗi, trước khi mở lại app.
4. Chụp màn hình / điều khiển qua panel link:
   ```sh
   adb forward tcp:27042 tcp:27042
   tools/panel.py swipe 0.5 0.995 0.5 0.3 shot home.png
   # nếu panel.port bị dời:
   PORT=$(adb shell run-as dev.idroid.panel cat files/panel.port); adb forward tcp:27042 tcp:$PORT
   ```
   Audio link: `adb forward tcp:27043 tcp:27043; tools/panel.py listen out.wav 10` (nếu `PORT` dời thì `PORT+1`).
5. Test IPA: `adb push sample-unencrypted.ipa /sdcard/Download/` → mở Files/Chia sẻ → chọn iDroid (“Install in iOS”), chờ icon xuất hiện ở trang Home cuối, mở app; thử thêm IPA có `Info.plist` XML (bug v0.5 đã fix), IPA không ký/ad-hoc, IPA có nested framework; thử IPA FairPlay (kỳ vọng báo lỗi/không chạy).
6. Test GPU: đọc kết quả bước Graphics; nếu Turnip/driver hệ thống lên, xem `gpu-host.log` tìm dòng `gpu-host: listening`, `the display: N frames to the app`, lỗi `refused/abort`; chạy `gpu/perf/drag.sh` nếu có root, hoặc đo bằng log frames; thử `files/gpu-host.args` với `TU_DEBUG=` + `FD_DEV_FEATURES=enable_tp_ubwc_flag_hint=1` nếu nghi UBWC; thử `files/no-gpu` để so sánh CPU baseline.
7. Test nền/độ bền: chuyển sang app Android khác 5–10 phút rồi quay lại; khoá/mở màn hình; xoay thiết bị (kiểm tra limitation portrait); `adb reboot` rồi mở lại app (firmware còn, phantom ADB có thể mất); chạy Home/Settings/Safari/Photos/Files 10–15 phút, theo dõi nhiệt/pin.
8. Dọn dẹp: Settings → xoá firmware hoặc `adb uninstall dev.idroid.panel` (mất toàn bộ root/firmware).

### 3.5 Rủi ro và cách giảm thiểu

| Rủi ro | Biểu hiện | Giảm thiểu / kiểm tra |
|---|---|---|
| Phantom process limit | iOS boot xong nhưng SpringBoard/daemon chết, về Apple logo/đen | Lift bằng Developer options hoặc ADB Xiaomi (bật USB debugging Security settings); kiểm tra `max_phantom_processes`; reboot xong chạy lại nếu cần |
| HyperOS kill nền | Chuyển app khác quay lại iOS đã chết/restart | Battery unrestricted, autostart, khoá recents, tắt tiết kiệm pin; tránh rời app khi first boot |
| Adreno 732 driver dưới floor / Turnip lỗi | Setup GPU amber, iOS chậm (CPU); hoặc `gpu-host.log` báo refused/abort, Metal pipeline fail, chấm đen/flicker | Thử cả system driver và Turnip (APK phải có driver); ghi `gpu-probe.log`; thử `TU_DEBUG=noubwc` (mặc định) rồi hint; so sánh CPU fallback; báo issue kèm log |
| A732 chưa được test / regression Adreno 7xx (#61) | Glitch, Safari đen, icon lỗi, crash backboardd | Test kỹ Home/Settings/Safari/Photos; thử release cũ hơn (0.6/0.7) nếu bản mới lỗi GPU; ưu tiên xác nhận bằng `gpu-probe.log` |
| Tablet layout | App khoá portrait, guest iPhone 1170×2532 letterbox trên 3200×2136; xoay không đẹp | Chấp nhận cho lần thử đầu; nếu cần, sửa fork: orientation sensor/manifest, panel identity, aspect; không dùng làm tiêu chí fail core |
| RAM 8 GB | iOS bị jetsam/Android kill, chậm | Dùng bản 12 GB nếu có; đóng app Android khác; theo dõi `dumpsys meminfo`/log; coi là rủi ro trung bình |
| Thiếu 50 GB / bộ nhớ đầy | Setup đỏ, download/giải nén lỗi, app data bị dọn | Dọn ≥ 50 GB (hoặc local IPSW đường ~39,2 GB + file IPSW); không bật “clear data”/storage manager cho app; `files/setup-ignore-space` chỉ test |
| Mạng/DNS/iOS Wi-Fi off | Safari có trang lỗi, app không mạng, Wi-Fi icon off | Đây là known issue; test Safari + app dùng Network.framework; không kỳ vọng Wi-Fi/cellular chuẩn |
| Âm thanh/daemon thiếu nếu tự build Linux | Không tiếng, IPA không cài | Dùng release APK đầy đủ hoặc build guest components trên macOS/CI |
| Firmware/license/ổn định | Phải tải lại ~10,8 GB, app update/Data volume mới chậm, root chiếm 28 GB | Dùng local IPSW khi test lại; giữ log; coi app-mode là thử nghiệm, không thay bare-metal |

### 3.6 Tiêu chí đánh giá (pass / partial / fail)

- **Điều kiện tiên quyết:** CPU `atomics` + kernel đạt + RAM > 6 GiB + storage đạt → Setup device xanh (GPU có thể amber).
- **Firmware:** tải/resume và CRC pass hoặc local IPSW pass; `fwprep install` đủ 5 bước (`system/cryptex/cache/registry/data`), không lỗi; root có `.system-volume`, `private/var/.data-volume`, registry; đo thời gian prepare.
- **Boot:** lần đầu tới Home Screen trong thời gian hợp lý (ghi nhận nếu > 5–10 phút và có tiến triển); các lần sau < 1–2 phút; không crash-loop launchd/backboardd; Home/Settings/Safari mở được.
- **GPU:** ghi rõ driver dùng (system/Turnip/CPU); nếu GPU: `gpu-host.log` không lỗi chí mạng, không chấm đen/flicker rõ, FPS drag đo được (hoặc log frames); nếu CPU: ghi baseline FPS và xác nhận tính năng vẫn dùng được.
- **IPA:** cài thành công ≥ 1 IPA không mã hoá (kèm XML plist), icon xuất hiện, app launch được; IPA lỗi/không tương thích báo lý do; không cần biết trước danh sách app.
- **Nền/ổn định:** chuyển app 5–10 phút quay lại vẫn sống; reboot mở lại app firmware còn; chạy liên tục 10–15 phút không crash/treo, nhiệt/pin chấp nhận được.
- **Kết luận ghi vào `docs/allinone/M6-APP-MODE-RESULTS.md`:** pass/partial/fail, driver GPU, log ZIP, ảnh chụp, điểm cần fork (tablet orientation/A732/UBWC), quyết định có làm tiếp app-mode hay chỉ giữ bare-metal.

---

## 4. Đề xuất tích hợp vào UKE All-in-One

### 4.1 Nguyên tắc

- **Profile tách biệt:** iPadOS 27.0.1 (24A446) là mục tiêu đầu tiên cho IPA UX/AppsSync; macOS 27.3 (26C5035r) làm sau (không có `LSApplicationWorkspace`/AppSync iOS giống hệt).
- **Không đụng `main`**, làm trên `ruri/allinone` hoặc nhánh `ruri/m6-*`; mỗi tính năng kèm script check/CI, không commit IPSW/firmware/Data seed/chip id/`local.toml`.
- **Tận dụng thứ đã có:** `/usr/libexec/unixnu-appinst` + AppSync (`appsync=1`), `unixnu ipsw fetch` + board pin `[ipsw.sha256]`, `tools/uke.sh check`, mẫu addon/owner trust `scripts/build-pencil-picker.py` / `scripts/build-pencil-runtime.py` (`extend_trust`), mẫu launchd job `scripts/build-pencil-hover.py`/`build-bluetooth-runtime.py`.
- **License:** script mới ưu tiên BSD-2-Clause-Patent (SPDX) và tự viết lại thuật toán; nếu chép code iDroid (GPL-3.0-or-later) phải giữ file/SPDX riêng và ghi nguồn.

### 4.2 IPA installer / share-sheet

**Trạng thái UKE hiện có:** `boards/ipados/board.toml` đã bật `payload.runtime.appsync = true`, kernel arg `appsync=1`; core `repos/UniXNU/scripts/appsync/` có `appinst.m` (`unixnu-appinst`), AppSync adapter + ldid signing + owner trust; `docs/APPSYNC-20261113.md` có lệnh `/usr/libexec/unixnu-appinst /path/on/device/Example.ipa`. Thiếu: **đưa IPA vào máy/UX** và **script đóng gói/trust/check**.

**File/thư mục đề xuất thêm vào `repos/UniXNU-uke`:**

| Đường dẫn | Nội dung / vai trò |
|---|---|
| `package/UkeIpaImporter.m` + `package/UkeIpaImporter-Info.plist` (hoặc thư mục `package/UkeIpaImporter/`) | App UIKit nhỏ (document-based, `CFBundleDocumentTypes` cho `.ipa`, UTType zip/octet-stream; có nút Files/“Install in iOS”): chọn `.ipa` → copy vào inbox `/private/var/mobile/Media/UKEInbox/<timestamp>.part` (kiểm tra dung lượng ≥ 2×, chặn zip-slip), rename thành `<timestamp>`, ghi 1 byte vào FIFO `.wake`; hiển thị tiến trình/kết quả/lỗi. Có thể mở rộng thành share-sheet “Open in” qua Files. Đóng gói ad-hoc + owner trust giống `UkePenPairing`/`UkeIpaImporter` app. |
| `package/UkeIpaInboxd.m` + `package/UkeIpaInboxd.plist` | Daemon launchd watch FIFO `/private/var/mobile/Media/UKEInbox/.wake` (và quét lúc start): lấy entry cũ nhất, gọi `/usr/libexec/unixnu-appinst <entry.ipa>` (copy IPA vào temp trước vì appinst đã tự copy; kiểm tra app/non-arm64/encrypted trước để báo lỗi sớm), ghi log `/private/var/log/uke-ipa.log`, xoá entry, hiển thị alert `CFUserNotificationDisplayNotice` khi lỗi; không tự tạo container MCM/rebuild LS DB (để AppSync/installd làm). |
| `scripts/build-ipa-installer.py` | Build `UkeIpaImporter.app` + `UkeIpaInboxd` bằng iOS SDK + ld64/ldid adhoc (tham chiếu `build-pencil-picker.py`, `build-appsync-runtime.py`); `extend_trust` owner trust; thêm file vào addon (`addon-add-dir.py`), cập nhật `xpc/launchd.plist` job `org.unixnu.uke.ipainboxd` (nếu dùng launchd cache), xuất report SHA-256; thêm biến thể `--profile ipados` (và macOS sau). |
| `scripts/check-ipa-installer.py` | Host test các fixture IPA giả lập (không chứa Apple binary): XML/binary Info.plist, không có Payload, zip-slip, thiếu arm64, có `LC_ENCRYPTION_INFO_64.cryptid=1`, thiếu dung lượng, đặt tên/rename `.part`, FIFO wake; kiểm tra report/CDHash/entitlements. |
| `scripts/uke-install-ipa.sh` | Wrapper trên thiết bị/host: `/usr/libexec/unixnu-appinst "$1"` + kiểm tra file tồn tại, log, return code; hữu ích cho SSH/Files/automation. |
| `scripts/uke-push-ipa.sh` | Host → iPadOS: `scp`/SSH vào `private/var/mobile/Media/UKEInbox` (hoặc `adb push` khi app-mode/dual-boot); gọi `uke-install-ipa.sh` từ xa nếu có SSH. |
| `docs/IPA-INSTALL.md` | Hướng dẫn người dùng: Files share-sheet/Open in, inbox, CLI `unixnu-appinst`, giới hạn IPA FairPlay cần iAuth/decrypt, log, gỡ app/update; ghi rõ trạng thái macOS (chưa hỗ trợ). |
| `tests/ipa/` | Fixtures nhỏ sinh bằng script (zip/plist giả), hash/expected results; không commit IPA thương mại. |

**Tích hợp addon/trust:** làm theo đúng chuỗi hiện có: app/daemon mới ký adhoc (identity + entitlements tối thiểu, platform-application/no-sandbox nếu cần) → `extend_trust(owner-trust)` như `build-pencil-runtime.py` → `addon-add-dir.py` ghi `gpuaddon.bin` (hoặc addon riêng nếu muốn tách) → `xpc/launchd.plist` job được thêm theo mẫu `build-pencil-hover.py`/`build-bluetooth-runtime.py`; cập nhật `boards/ipados/board.toml` nếu thêm file/trust vào image. **Không sửa** `appinst.m`/`AppSync.m` trừ khi test cho thấy thiếu (ví dụ: appinst hiện chỉ trả exit code/log, chưa có UI; wrapper/daemon đã bù).

### 4.3 fwprep-like installer / IPSW UX cho UKE

UKE bare-metal cần IPSW để lấy OS/SystemOS, cryptex/trust/root policy, **không** cần unpack rootfs thành cây `root/` như iDroid. Vì vậy hấp thụ phần **tải/verify/inspect/UX**, không copy toàn bộ `fwprep install`:

| Đường dẫn | Nội dung / vai trò |
|---|---|
| `scripts/uke-ipsw.py` (Python 3 stdlib) | Port độc lập hành vi `FirmwareDownload.java`/`docker/fetch-firmware.py`: đọc ZIP central directory (ZIP/ZIP64), chọn member cần theo board/profile, tải HTTP Range nhiều kết nối (6), chunk 32 MiB, ghi `.part` + trạng thái `.part.chunks`, resume sau ngắt, verify CRC32 (và pin SHA-256 trong `board.toml [ipsw.sha256]`), hỗ trợ file IPSW local đọc in-place (seekable, không copy), xuất progress `step/progress` và summary dùng được trong CI/terminal. Không đưa dữ liệu firmware vào repo. |
| `tools/uke.sh ipsw fetch|verify|ls [--profile ipados|macos] [--local-ipsw PATH]` | Nối `uke-ipsw.py` vào entrypoint; `fetch` tải member theo `board.toml`/profile + kiểm tra pin; `verify` kiểm tra SHA-256/kích thước; `ls` liệt kê member (ZIP + có thể gọi `fwprep ls` cho AEA nếu có). |
| `scripts/check-ipsw-pins.py` | Kiểm tra `[ipsw].sha256` khớp danh sách member/profile, phát hiện member thiếu trong BuildManifest/local IPSW; chạy CI. |
| `scripts/build-fwprep-host.sh` (tuỳ chọn) | Build `tools/fwprep` host từ iDroid (pin commit/license) để có `ls/extract/decrypt` AEA/APFS; hoặc reimplement `ls/extract` bằng Python/`unixnu ipsw`; dùng cho người dùng không có `ipsw`/macOS. Ghi rõ license GPL-3.0-or-later + `aea` MIT. |
| `scripts/check-data-seed.py` (hoặc cập nhật `scripts/seed-data-*.py`) | Đối chiếu Data seed/preserved root với checklist `fwprep data`: thư mục bắt buộc, `com.apple.purplebuddy` (`SetupDone/SetupFinishedAllSteps/SetupState/SetupVersion/SetupLastExit/ForceNoBuddy`), `SBDontLockEver`, `CAEnableDeepFramebuffer=false`, stage `staged_system_apps`, prune `prunedPosterApps`, launchd cache prune/disable daemons, `timezone/localtime`, `disabled.plist`; không ghi đè cái UKE đã có mà chỉ báo thiếu. |
| `scripts/uke-doctor.sh` / `tools/uke.sh preflight` | Kiểm tra trước cài: model `uke`/fastboot, phiên bản Android/Global-China, GPT/partition slots, dung lượng trống host/thiết bị, IPSW pin, quyền/backup; in checklist xanh/vàng/đỏ kiểu `SetupActivity`. |
| `docs/INSTALL.md` (M7 chốt, M6 bản nháp) | Quy trình từng bước: tải IPSW (resume/local), verify SHA-256, build/package theo profile, backup GPT, flash 4 partition, chọn slot, recovery; phần “khác biệt với app-mode iDroid” rõ ràng. |
| `docs/SETUP-INPUTS.md` (nếu chưa có) | Liệt kê input riêng tư (`local.toml`, IPSW pin, Data seed, chip ID, root policy) không commit; hướng dẫn lấy/verify. |

**Không mang sang bare-metal:** `fwprep cache` rewrite slide/TPIDRRO/PAuth (XNU thật + prelink/root policy riêng), `fwprep registry` sinh IOKit registry (XNU dùng ADT + driver thật), `fwprep install` root/`newfs_apfs`/`Data volume` (UKE dùng userdata windows + Data seed). Có thể giữ `tools/fwprep` như công cụ host độc lập để inspect/decrypt AEA.

### 4.4 Shared folder / ADB bridge

| Đường dẫn | Nội dung / vai trò |
|---|---|
| `package/UkeInboxd.m` (gộp vào `UkeIpaInboxd` nếu muốn) | Daemon nhẹ xử lý thư mục chia sẻ `/private/var/mobile/Media/UKEInbox` (hoặc thư mục Media Files nhìn thấy trong Files.app): tạo thư mục, ghi `README.txt`, quét/install `.ipa` tự động (nếu bật), trả kết quả `UKEInbox/status.log`, không xoá file người dùng trừ IPA đã cài; log. |
| `scripts/build-inbox.py` / `scripts/check-inbox.py` | Build/trust/addon như trên; test host cho logic quét, quyền, file lạ, rename atomic. |
| `scripts/uke-push-ipa.sh` | Đã nêu ở 4.2: bare-metal dùng `scp`/SSH (khi bật Wi-Fi/Ethernet + sshd) hoặc Files/USB-C; app-mode/dual-boot dùng `adb push /sdcard/Download/UKEInbox/` rồi sync; thêm option `--via files|ssh|adb`. |
| `docs/SHARED-FOLDER.md` | Mô tả 3 kênh: (1) Files.app + USB host storage (`QcomDwc3`/Files) — có sẵn bare-metal; (2) SSH/SCP qua Wi-Fi (M1/M7 SSH root); (3) app-mode Android `adb push` + mirror vào iOS inbox; ghi rõ chưa có MTP/AFC/ADB gadget trong XNU UKE. |
| Patch iDroid app (tuỳ chọn, app-mode) | Trong fork `RuriMeiko/iDroid`: thêm `SharedFolder.java`/boot step mirror `/sdcard/Download/iDroidInbox` ↔ `files/root/private/var/mobile/Media/iDroidInbox` (hoặc dùng SAF lấy thư mục Download) để giao diện “shared folder” giữa Android/iOS thật sự có; hiện iDroid chỉ có inbox một chiều IPA. |

**ADB bridge trên bare-metal:** XNU UKE hiện có `QcomDwc3` host và `Files + USB storage`, chưa có USB gadget/adbd (xem `docs/USB-DP-20261119.md`, `USB2-20261115.md`). Vì vậy M6 không hứa ADB; dùng SSH/SCP/Files. Nếu sau này cần ADB thật (như Android), phải thêm USB gadget + adbd/functionfs vào XNU/driver — việc lớn, ngoài M6. Shared folder giữa Android và iPadOS chỉ có ý nghĩa khi dual-boot (M4) và cần partition dùng chung hoặc copy khi boot; với bare-metal chỉ Android bị wipe/thay thế, không đọc được `/data` FBE của Android từ XNU nếu không giải mã.

### 4.5 Docker arm64 test harness

| Đường dẫn | Nội dung / vai trò |
|---|---|
| `docker/arm64/Dockerfile` | Image Debian/Ubuntu arm64 nhẹ có Python 3, bash, git, `go` (nếu test fwprep), `qemu-utils`/`7z`; không chứa Apple firmware. Copy `tools/uke.sh`, `scripts/check-*`, fixtures; entrypoint chạy `tools/uke.sh check` + `scripts/check-*.py` + test fixtures IPA/IPSW. |
| `docker/arm64/compose.yml` | Profile `check` (nhanh, x86/arm64 đều được) và profile `idroid` (tuỳ chọn, `platform: linux/arm64`, `--security-opt seccomp=unconfined`, ≥8 GB RAM Docker, ~40 GB disk, volume firmware người dùng tự mount — tham chiếu iDroid Dockerfile/entrypoint) để test userland/fwprep/rootfs/IPA daemon trước khi lên Pad 7. |
| `scripts/uke-docker-test.sh` | Wrapper `docker compose -f docker/arm64/compose.yml run --rm check` hoặc `docker buildx`; tài liệu yêu cầu máy arm64 Linux (5.13+) hoặc Apple Silicon; ghi rõ x86_64 hiện tại chỉ chạy `check`/static, muốn boot ikernel cần arm64 thật/CI arm64. |
| `.github/workflows/ci.yml` (bổ sung job) | Thêm job `ubuntu-24.04-arm` (nếu runner khả dụng) hoặc `ubuntu-latest` cho `uke.sh check` + `scripts/check-*.py`; cache Go/Python; artifact log; không cần secrets. |

**Điều chỉnh kỳ vọng:** Docker arm64 iDroid **không** test được kernel XNU/NativeMetal V2 của UKE; nó chỉ giúp test logic userspace/rootfs/IPA/fwprep tách khỏi phần cứng. Trên chính Pad 7, muốn chạy Docker phải có Linux VM (Gunyah EL2 trong `macOS-uke` là bonus M4+), không nằm trong M6.

### 4.6 Milestone M6 chi tiết + tiêu chí đạt

| Mốc | Việc | Deliverable | Đạt khi |
|---|---|---|---|
| **M6.0 (xong)** | Đánh giá iDroid → UKE-PORT.md, xác định phần port/app-mode-only | `worktrees/idroid/UKE-PORT.md` (commit này) | Tài liệu được lead duyệt; BACKLOG/PLAN tham chiếu |
| **M6.1 — IPA installer + share-sheet (iPadOS)** | App importer + inbox daemon gọi `unixnu-appinst`; trust/addon/launchd; script build/check; docs | `package/UkeIpaImporter*`, `package/UkeIpaInboxd*`, `scripts/build-ipa-installer.py`, `scripts/check-ipa-installer.py`, `docs/IPA-INSTALL.md`, fixtures `tests/ipa/` | Trên iPadOS 27.0.1: cài/test IPA không mã hoá qua Files/Open-in; IPA update/launch sống qua reboot; XML/binary plist, lỗi zip-slip/dung lượng/encrypted báo đúng; check script pass CI |
| **M6.2 — fwprep-like IPSW UX** | `uke-ipsw.py` (range resume/CRC/SHA pin/local in-place), `tools/uke.sh ipsw`, `uke-doctor`, rà Data seed checklist | `scripts/uke-ipsw.py`, `scripts/check-ipsw-pins.py`, `scripts/check-data-seed.py`, `docs/INSTALL.md` (bản nháp), `tools/uke.sh` update | Tải/resume IPSW 24A446/26C5035r + verify pin pass trên Linux/macOS; local IPSW pass; check pin fail khi sai; Data seed check xanh cho profile hiện tại; có hướng dẫn không cần Mac cho host steps |
| **M6.3 — Shared folder / bridge** | Thư mục `UKEInbox` nhìn thấy trong Files + watcher/IPA auto-install + push script SSH/SCP/Files; tài liệu | `package/UkeInboxd.m`, `scripts/uke-push-ipa.sh`, `docs/SHARED-FOLDER.md`, test fixture | Copy IPA qua Files/USB-C → cài được; scp/SSH push cài được (khi SSH bật); file lạ/không đủ chỗ không phá dữ liệu; reboot vẫn hoạt động |
| **M6.4 — Docker arm64 harness** | Container check + profile iDroid tuỳ chọn; CI job arm64/static | `docker/arm64/{Dockerfile,compose.yml}`, `scripts/uke-docker-test.sh`, workflow update | `uke-docker-test.sh check` pass trên CI/máy x86_64 (static) và arm64; tài liệu nêu rõ giới hạn; không tăng thời gian CI quá mức |
| **M6.5 — App mode no-flash Pad 7** | Chạy kế hoạch mục 3 bằng release APK; nếu cần fork orientation/tablet/A732; ghi kết quả | `docs/allinone/M6-APP-MODE-RESULTS.md` + log ZIP/ảnh (vòng ngoài repo nếu lớn) | Có kết quả pass/partial/fail theo tiêu chí 3.6; nêu rõ driver GPU, thời gian boot, hạn chế tablet; quyết định có cần build fork riêng hay dừng ở release APK |
| **M6.6 (tuỳ chọn) — iPadOS 27.2.1 app-mode spike** | Chỉ làm nếu có nhu cầu & thời gian: thêm Device/fwprep patches/registry iPad, test 1 máy Pad 7 | Fork iDroid branch + ghi chú diff/members; không chặn M6 | Boot được iPadOS 27.2.1 trong app mode, hoặc tài liệu rõ blocker và dừng |

### 4.7 Test matrix M6 (rút gọn)

| Nhóm | Kịch bản | Profile / môi trường | Kỳ vọng / ghi chú |
|---|---|---|---|
| Device/OS | Boot regression sau khi thêm addon/trust/launchd | iPadOS 27.0.1 (24A446), macOS 27.3 (26C5035r), 8 GB & 12 GB, Global/China | Wi-Fi, backlight, sleep, audio/mic, touch/pen/keyboard cover, USB/DP không regression; `tools/uke.sh check` + `porting-record.py check` pass |
| IPA | IPA không mã hoá (Info.plist XML và binary), IPA có nested framework/extension, IPA ad-hoc/không ký | iPadOS 27.0.1 | Cài qua Files/Open-in + watcher; icon, launch; update đè giữ data; reboot vẫn còn |
| IPA lỗi | Zip-slip, không có `Payload/`, thiếu arm64, `cryptid=1` (FairPlay), hết dung lượng | iPadOS 27.0.1 | Báo lỗi rõ, không để lại entry hỏng; FairPlay chờ iAuth/decrypt (M5) |
| IPA | macOS App/ipa (nếu muốn) | macOS 27.3 | Ngoài scope M6.1 nếu chưa có AppSync macOS; ghi rõ chưa hỗ trợ |
| IPSW | Tải mới, ngắt giữa chừng rồi resume, sai SHA/CRC, local IPSW, thiếu chỗ < ngưỡng | Host Linux x86_64/arm64 + macOS | Resume đúng byte, verify đúng pin, fail sớm khi thiếu chỗ; không ghi dữ liệu bẩn |
| IPSW/Data | Data seed check với 24A446/26C5035r; không đổi trạng thái Data hiện có | Host Linux | Check xanh; thay đổi chỉ áp cho seed/profile mới |
| Shared folder | Copy IPA qua Files/USB-C; `scp`/SSH; file lạ; đồng thời nhiều file | iPadOS 27.0.1 | Cài đúng thứ tự, không mất file/không treo daemon; log rõ |
| Docker | Build + run `check` trên x86_64 và arm64; (tuỳ chọn) iDroid container arm64 | Linux CI / arm64 host | Check pass; iDroid smoke boot nếu đủ 8 GB/40 GB; không chứa Apple firmware trong image |
| App-mode Pad 7 | Setup checks, firmware download/local, boot, GPU system/Turnip/CPU, IPA, nền, reboot, tablet layout | Pad 7 Android 15/16 HyperOS, 8/12 GB | Theo tiêu chí 3.6; lưu `gpu-probe.log`/`gpu-host.log`/`ikernel.log`, ảnh chụp, FPS baseline |
| Pháp lý | Không commit firmware/IPSW/IPA Apple/seed/chip ID/local.toml | Repo | `git status` sạch; chỉ file nguồn/script/tài liệu |

### 4.8 Tóm tắt file/thư mục cần thêm (checklist nhanh)

- **Device repo `repos/UniXNU-uke`:**
  - `package/UkeIpaImporter*`, `package/UkeIpaInboxd*`, `package/UkeInboxd*` (hoặc gộp daemon)
  - `scripts/build-ipa-installer.py`, `scripts/check-ipa-installer.py`, `scripts/check-ipa-fixtures.py` (nếu cần)
  - `scripts/uke-ipsw.py`, `scripts/check-ipsw-pins.py`, `scripts/check-data-seed.py`, `scripts/uke-doctor.sh`
  - `scripts/uke-install-ipa.sh`, `scripts/uke-push-ipa.sh`, `scripts/build-inbox.py`/`check-inbox.py`
  - `tools/uke.sh` thêm `ipsw`/`preflight`; cập nhật `docs/allinone/{PLAN,FEATURE-MATRIX,BACKLOG}.md` khi xong
  - `docs/IPA-INSTALL.md`, `docs/SHARED-FOLDER.md`, `docs/INSTALL.md` (M6 nháp → M7 chốt), `docs/allinone/M6-APP-MODE-RESULTS.md`
  - `docker/arm64/{Dockerfile,compose.yml}`, `scripts/uke-docker-test.sh`, cập nhật `.github/workflows/ci.yml`
  - `tests/ipa/` fixtures nhỏ (sinh bằng script), không chứa IPA thương mại/Apple
  - `boards/ipados/board.toml` (runtime/addon/trust/launchd job nếu cần), `boards/macos` sau M6.1
- **Fork iDroid `worktrees/idroid` (chỉ khi M6.5/M6.6 cần):**
  - Sửa orientation/tablet hoặc panel identity (nếu test release APK cho thấy cần)
  - (Tuỳ chọn) app mirror `/sdcard/Download/iDroidInbox` ↔ iOS inbox cho shared folder app-mode
  - (Tuỳ chọn spike) thêm Device/fwprep patches/registry cho iPadOS 27.2.1
  - Giữ `UKE-PORT.md` làm tài liệu tham chiếu; không đưa firm/asset Apple vào repo.

---

## 5. Việc làm ngay / thứ tự đề xuất

1. **Chạy M6.5 trước** (rẻ, có kết quả nhanh): cài release APK lên Pad 7, chạy Setup check + GPU probe, chụp `gpu-probe.log`; quyết định có cần fork GPU/tablet không.
2. **M6.1 IPA UX**: dựng app importer + daemon gọi `/usr/libexec/unixnu-appinst`, test bằng IPA không mã hoá; đây là giá trị người dùng thấy ngay trên bare-metal iPadOS.
3. **M6.2 IPSW UX**: viết `uke-ipsw.py` + `tools/uke.sh ipsw` + `uke-doctor`; rà Data seed theo checklist `fwprep data`.
4. **M6.3 shared folder**: thư mục `UKEInbox` Files-visible + watcher; `uke-push-ipa.sh` cho SSH/SCP/Files.
5. **M6.4 Docker harness**: tách phần check nhanh CI (x86_64) và arm64 tùy chọn; giữ image không firmware.
6. Cập nhật `BACKLOG.md`/`FEATURE-MATRIX.md` trạng thái M6 sau từng mốc; không push/không sửa `main` của fork.

---

*Tài liệu này chỉ tạo/sửa `UKE-PORT.md` trong worktree iDroid; không thay đổi code build chính, không commit firmware/IPSW.*
