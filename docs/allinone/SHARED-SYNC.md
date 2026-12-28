# SHARED-SYNC — Đồng bộ fix dùng chung từ line macOS 27.3 (Dec 7–27)

> Ngày lập: 2026-12-28 · Worktree: `worktrees/macos-sync` · Nhánh: `ruri/macos-sync` (M1/B04)
>
> Baseline worktree: `8b80003` (`ruri/allinone`, gồm `origin/feat/macOS27` tới `dca14dc`,
> 2026-12-21). Nguồn tham chiếu read-only: `repos/UniXNU-uke-macOS` `main` `9947ab2`
> (2026-12-27), cùng các nhánh `origin/feat/macOS27`, `origin/main` trong `repos/UniXNU-uke`.
>
> Phạm vi đụng trong đợt này: chỉ `drivers/`, `package/`, `scripts/`, `patches/`,
> `feeds.toml`, `configs/` nếu cần và `docs/allinone/SHARED-SYNC.md`. **Không sửa**
> `board.toml`, `boards/**`, `tools/**`, `.github/**`. Không build kernel (không có
> macOS runner / inputs).

## 1. Cách làm & kết luận nhanh

Hai repo khác lịch sử git nên đã so sánh trực tiếp cây file (`diff -rq` / `diff -u`)
cho `drivers/`, `package/`, `scripts/`, `patches/`, `feeds.toml`, `configs/`, đồng thời
đọc `git log`/`git diff` của cả hai để truy nguyên commit nguồn. Cần lưu ý:

- Worktree `ruri/allinone` **đã có sẵn phần lớn nhóm B04** nhờ các commit `feat/macOS27`
  ngày 2026-12-19 → 21 (Wi-Fi scan/sleep/wake, UFS coherent + deep sleep/WDT, USB3 QMP,
  display stubs/UBWC, Adreno740/GopFramebuffer pins).
- `repos/UniXNU-uke-macOS` dùng **driver copy local + fork riêng** (`Adreno740`,
  `GopFramebuffer`, `Ath12kWifi`, `QcaBluetooth`, `ArmCpu`, `QcomIris`, `ShengUfs`…),
  còn worktree chủ yếu dùng **git pin trong `feeds.toml`** hoặc copy local cũ hơn.
  Vì vậy phần còn khác nhau chủ yếu là native stack macOS 27.3 (16K, DPU9, UFS MCQ,
  QcomIris VPU 444 MHz, AWDL, battery/mic, sensors, Gunyah…) — không copy mù.
- Đã port an toàn trong branch này các fix nhỏ, có nguồn commit rõ ràng (xem §3).
  Các fix lớn hơn được ghi rõ đề xuất + phân loại ở §4.

**Phân loại dùng trong tài liệu:**

- **SAFE-TO-PORT**: nhỏ, cục bộ, không đổi hành vi iPadOS hoặc chỉ sửa build/script/
  16K correctness; đã port trong branch này (hoặc đã có sẵn).
- **NEED-HW-TEST**: thay đổi driver/package thật sự, cần build + chạy trên máy thật
  (iPadOS và/hoặc macOS 27.3) trước khi merge; hiện chỉ ghi đề xuất.
- **MACOS-ONLY**: thuộc riêng macOS 27.3 / fork local của macOS line, không cần (hoặc
  không nên) đưa vào iPadOS profile.

## 2. Đã có sẵn trong `ruri/allinone` (từ `feat/macOS27`) — không port lại

| Hạng mục | Commit worktree | File chính | Ghi chú |
|---|---|---|---|
| Wi-Fi scan policy / named-scan / `kScanReqMultiple` / event 26C5035r | `de38873`, `d6b1a28`, `ce1e67f` | `package/WifiNet.cpp`, `WifiScan.h`, `WifiScanPolicy.h` | Đã có; worktree còn giữ scan/auto-join của iPadOS (`508d24d`, `4e5aedd`) |
| Wi-Fi 11d stall 20s, teardown worker, `wmi_mgmt_tx_work` flush lúc sleep/wake | `ec6d487`, `3d80e6a` | `package/WifiNet.cpp`, `scripts/build-ath11k-wifi.py` | Đã port vào patch của `ath11k` |
| Wi-Fi sleep/wake: BSD link down khi sleep, `link_down` khi wake, `APPLE80211_M_DRIVER_AVAILABLE` | `3aad7dc`, `92274d2`, `15ef980` | `package/WifiNet.cpp`, `WifiAth11k.cpp` | Đã có; liên quan `IOPM kActive` (`de38873`) |
| UFS coherent Stage-1 + đưa context khỏi shared bypass bank 70 | `15ef980`, `5fa9b19` | `drivers/ShengUfs/NativeUfs.cpp` | Mặc định bật (`probeUfsCoherence` `wanted=1`); rollback SCTLR=0 nếu fail |
| Deep sleep stages 1–3, WDT hooks, darkwake / `requestUserActive`, `fPCDFunctionOverride` | `ce1e67f`, `15ef980`, `72d82cc`, `0be9882` | `package/UkeSleep.cpp`, `BootWatchdogPolicy.c`, `ButtonProbe.cpp`, `AppleARMBacklight.cpp`, `BluetoothProbe.cpp`, `CpuFreqProbe.cpp`, `GpuPowerProbe.cpp`, `patches/xnu-12377/uke-pm-powerchangedone-arm64e.patch`, `patches/xnu/series` | Đã có cho profile macOS 27.3 |
| USB3 QMP 5 Gbps SuperSpeed | `6d59653` | `board.toml`/`boards/*/board.toml` (`uke-usb3=1`), `drivers/QcomDwc3`, `package/QcomDwc3Platform.c`, `UkeQmpUsb3.h` | `drivers/QcomDwc3` worktree **byte-identical** với macOS repo; `QcomDwc3Platform.c`/`UkeQmpUsb3.h` giống nhau |
| Display stubs / UBWC signatures / vblank abs | `04f4dee`, `1782477` | `package/NativeDisplayOptionalStubs.c`, `UfsDpuStubs.c`, `UfsDpuTableStubs.c`, `LegacyDisplayProbe.cpp` | Đã có `sheng_dpu_vblank_last_abs`, `native_dpu_ubwc_*`, `native_dpu_ubwc_ready` |
| Adreno740 / GopFramebuffer pins | `5c0fc00` | `feeds.toml`: Adreno740 `7e2d8cfa` (Allenwdk/Adreno735), GopFramebuffer `a436a814` (Allenwdk/GopFramebuffer) | Pin sạch cho nhánh hiện tại; **khác** fork local macOS (xem §4.5) |
| Wi-Fi/BT/touch/MT2, ACM/SEP, readv stub | `1782477` | `package/KeyStoreProbe.cpp`, `KeyboardCover.cpp`, `WifiNet.cpp`, `WifiAth11k.cpp`, `drivers/ShengHidInput/NativeHidInput.cpp` | Đã có; `NativeNovatekTouch` worktree thậm chí đi trước (Focus Pen Pro P81c) |

## 3. Đã port trong branch này (`ruri/macos-sync`)

| File | Commit nguồn macOS 27.3 | Nội dung | Phân loại | Ghi chú test |
|---|---|---|---|---|
| `scripts/prepare-uke-gmu.py` | `01a49a5` (2026-12-26) | Chấp nhận `gen71100_zap.mbn` là ELF build-signed theo vùng (CN/Global/EEA HyperOS ROM), kích thước 8–64 KiB; vẫn bắt pin chính xác cho `gmu`/`sqe` | **SAFE-TO-PORT** | Script build host; giữ nguyên hành vi khi ZAP khớp pin. Đã `py_compile` + `--help` OK |
| `scripts/build-native-adreno-kits.py` | `b6c3b62` (2026-12-27) | Cùng nới pin ZAP ELF khi nhúng firmware vào kit; chỉ in WARN thay vì exit | **SAFE-TO-PORT** | Script build host; `py_compile` OK. Không đổi byte output khi pin khớp |
| `drivers/ShengUfs/NativeUfs.cpp` | `54fe9c7` (ShengUfs#21, 2026-12-20) | Đổi hằng `4096` → `PAGE_SIZE` cho overflow guard và kích thước cấp policy table (`configureVerification`) | **SAFE-TO-PORT** | No-op tuyệt đối trên iPadOS 4 KiB; đúng cho macOS 16 KiB. Cần build/check HW profile macOS 16K |
| `package/ShengAudioReach.c` | `643641d` (2026-12-25) | `pcm_word_q()`: PCM 24-bit dùng `word_bits=32`, `qfmt=23` cho `pcm_output` và `ar_config_uke_playback_shmem` | **SAFE-TO-PORT** | File giờ **byte-identical** với macOS repo; không đổi 16/32-bit. Test phát 24-bit nếu có nguồn |
| `patches/xnu-12377/uke-platform-sleep.patch`, `uke-sleep-readiness.patch` | `9eb0228` (2026-12-26), bối cảnh `3cbf985` | Đổi `uke_platform_sleep_ready` từ `weak_import` sang định nghĩa `__attribute__((weak)) { return false; }` để bootstrap link không thiếu symbol | **SAFE-TO-PORT** | Chỉ sửa nội dung patch; series macOS dùng `patches/xnu/series` → `uke-platform-sleep.patch`. Cần CI apply-patch pass |
| `drivers/ShengUfs/NativeUfs.cpp` | `643641d` (2026-12-25) | Bảng Stage-1 SMMU của DPU: bỏ yêu cầu `kIOMemoryPhysicallyContiguous`, cấp phát/`prepare()` rồi lấy PA từng trang 4 KiB bằng `getPhysicalSegment(offset)`, validate alignment/length | **SAFE-TO-PORT / NEED-HW-TEST (16K)** | Tương đương ngữ nghĩa trên 4K iPadOS (mọi trang vẫn hợp lệ); tránh `0xdead0002` sớm trên XNU 16K. Cần test boot/display profile macOS 27.3 |

## 4. Chưa port — phân loại và đề xuất

### 4.1 Wi-Fi / AWDL

| Hạng mục / file | Commit macOS | Trong worktree? | Đề xuất | Phân loại | Rủi ro / test |
|---|---|---|---|---|---|
| AWDL: `package/WifiAwdl.cpp/.h`, `WifiAwdlCore.h`, `WifiAwdlIoucRing.h`, `drivers/Ath12kWifi/*awdl*`, hook trong `WifiNet.cpp`/`WifiAth11k.cpp` | `d95ee12` (2026-12-19) | Chưa (worktree không có file `WifiAwdl*`; pin Ath12kWifi là `e5b8e714` Allenwdk/Ath11kWifi) | Port cùng pin Ath12kWifi khi cần AWDL/Peer-to-Peer trên macOS; **không** đụng scan/sleep fixes iPadOS đã có | **NEED-HW-TEST** (tính năng macOS) | Cần AWDL test (AirDrop/AirPlay/macOS Continuity); pin driver khác fork local macOS |
| `WifiNet.cpp` / `WifiAth11k.cpp` / `WifiProbe.cpp` / `WcnPower.h` khác biệt còn lại (LQM `ifnet_set_link_quality`, `sheng_ethernet_*`, speed, AWDL start, log rate-limit, `sheng_wcn_power_*` alias) | `d95ee12`, `9cbd32b`, `a6d2d67` | Khác nhau (worktree 446 dòng WifiNet, 53 dòng WifiProbe) | Giữ bản worktree; chỉ port từng hunk sau khi test | **MACOS-ONLY / NEED-HW-TEST** | Copy cả file dễ phá scan/join/auto-join iPadOS (`WifiScanPolicy.h` chỉ có ở worktree) |
| `scripts/build-ath11k-wifi.py`: khác biệt AWDL hooks vs patch 11d/flush của worktree | `d95ee12`, `ec6d487`... | Worktree đã có bản vá 11d + flush | Giữ worktree; gộp AWDL khi port Ath12kWifi | **NEED-HW-TEST** | Không chạy lại patch nếu chưa test Wi-Fi sleep/wake |

### 4.2 UFS / storage

| Hạng mục / file | Commit macOS | Trong worktree? | Đề xuất | Phân loại | Rủi ro / test |
|---|---|---|---|---|---|
| UFS 4.0 MCQ 8-queue: `drivers/ShengUfs/UfsMcq.h` (thiếu trong worktree), code MCQ trong `NativeUfs.cpp`/`RootCommands.h` | `d95ee12` (2026-12-19) | Chưa (`UfsMcq.h` không có; `NativeUfs.cpp` không gọi `hostMcq*`) | Port ở **M2/B12** cùng test storage/16K; không trộn M1 | **NEED-HW-TEST** | Thay đổi đường submit/completion sớm khi boot; lỗi driver = panic/không mount root |
| ShengUfs 16K/perf khác: pool 12 slot DPU (`kDpuExternalSlots` 6→8), map slot hợp nhất, lock-free slot CAS, `cacheInvalidate` cho aligned read, lock `gSlotFree` atomic | `d95ee12`, `643641d`, `2863764` | Chưa (worktree bản cũ hơn: `kDpuExternalSlots=6`, lock đơn giản) | Đề xuất port riêng từng phần sau MCQ/DPU9 test | **NEED-HW-TEST** | Perf/DPU pool gắn với GopFramebuffer mới; port lẻ cần test I/O và display |
| `drivers/NativeUfs/NativeUfs.cpp` (classic bring-up driver): `geometryFromBootArgs()` cho cửa sổ log freestanding (`uke-log-first/last`) | `9cbd32b`/`d95ee12` | Chưa (worktree 31 dòng thiếu) | Chỉ cần nếu chạy freestanding log window trên macOS; giữ iPadOS driver hiện tại | **MACOS-ONLY** | Không ảnh hưởng root path khi không dùng `uke-log-*` |
| `drivers/ShengUfs/CompletionWait.h`, `RootCommands.h`, `RootLayout.h`, `SmmuTakeover.h` | Nhiều commit Dec 13–25 | Khác (một phần do MCQ/16K) | Đi kèm khi port MCQ/16K; chưa port lẻ | **NEED-HW-TEST** | ABI nội bộ UFS; cần build + HW |

### 4.3 USB3 / QMP

| Hạng mục / file | Commit macOS | Trong worktree? | Đề xuất | Phân loại | Rủi ro / test |
|---|---|---|---|---|---|
| `drivers/QcomDwc3`, `package/QcomDwc3Platform.c`, `UkeQmpUsb3.h`, `UkeUsbBoard.cpp` (chỉ khác 1 hằng `kTriggered` unused), `uke-usb3=1` | `6d59653`, `b88b158`... | **Đã synced** (driver & QMP header identical; cả 2 board snapshot đều có `uke-usb3=1`) | Không cần port thêm | **SAFE (đã có)** | Test USB3 SuperSpeed/DP nếu có HW |
| `package/UsbProbe.cpp` khác: gọi `qcom_dwc3_host_load(host)`, `IOLog` thay `printf`, `enabled != 1` vs `!enabled`, bớt comment | `c69b778`... | Chưa (13 dòng diff) | Không cần; chỉ là debug/ghi log (stat `[46]` còn bị gán lại ngay sau đó) | **SAFE-TO-PORT (tùy chọn) / MACOS-ONLY** | Không đổi chức năng USB; test boot log nếu port |

### 4.4 Display / DPU9 / legacy display

| Hạng mục / file | Commit macOS | Trong worktree? | Đề xuất | Phân loại | Rủi ro / test |
|---|---|---|---|---|---|
| `package/UkeDpu9Backend.cpp`, `package/UkeDpu9Sysctl.c`, `package/uke_dpu9_backend_host.cpp`, DPU9 3-layer + HW VSync IRQ + YUV + ALS/TrueTone PCC4 + QSEED4 v3.2 + cursor DMA0 rotation | `d95ee12`, `643641d`, `2863764`, `4ddbf3b` | **Chưa có** (`UkeDpu9*` không tồn tại trong worktree) | Port ở **M2/B11** cùng pin GopFramebuffer/Adreno740 và `legacy-display-26C5035r.json` tương ứng | **NEED-HW-TEST** | Native display stack macOS 27.3 riêng; iPadOS hiện dùng đường GopFramebuffer pin + `NativeDisplayOptionalStubs.c` |
| `scripts/build-macos27-legacy-display.py` (220 dòng khác), `scripts/legacy-display-26C5035r.json` (5887 dòng khác), `scripts/build-native-legacy-display-27.py` | `d95ee12`, `643641d`, `4ddbf3b` | Có file nhưng nội dung khác | Chỉ sync đồng bộ với DPU9/GopFramebuffer M2; không copy JSON mù | **NEED-HW-TEST** (macOS profile) | JSON/ABI gắn chặt version GopFramebuffer/Adreno740 và cờ compile |
| `package/LegacyDisplayProbe.cpp` (668 dòng khác), `LegacyDisplayStubs.c` (6 dòng), `MobileDisplayProviderProbe.cpp` | `d95ee12`, `643641d` | Khác | Giữ bản worktree (weak stub phù hợp iPadOS); sync khi port DPU9 | **NEED-HW-TEST / MACOS-ONLY** | Dễ gãy panel/scanout iPadOS nếu copy nhầm |
| GopFramebuffer `protectionBits() override {return 0;}` cho protected playback (`NATIVE_LEGACY_PROTECTION_BITS`) | `54fe9c7` (GopFB#18) | Không thấy trong pin driver (driver không nằm trong cây worktree) | Kiểm tra pin `a436a814` có fix này không; nếu chưa, bump pin sau khi test | **NEED-HW-TEST** | Ảnh hưởng macOS WindowServer/protected playback; iPadOS ít liên quan |

### 4.5 GPU / Adreno740 / GopFramebuffer pins & feeds

| Hạng mục | macOS 27.3 | Worktree hiện tại | Đề xuất / phân loại |
|---|---|---|---|
| `Adreno740` | local copy dựa trên UniXNU/Adreno740@`18384cb4` + A732 patches, sau đó `f24b2ab` (PR#39/DCVS/scanout), `801f381` (2026-12-27 drop `const` ring pointer) | pin git `Allenwdk/Adreno735@7e2d8cfa` (`feeds.toml`) | **NEED-HW-TEST (M2/B10)**; giữ pin Allenwdk cho iPadOS, chỉ bump khi test GPU; không copy local vì có delta 16K/A732 |
| `GopFramebuffer` | local copy đè lên base `UniXNU/GopFramebuffer@f39d82b` + uke deltas (boot FB IOVA/stride, Display-P3, backlight hooks) + GopFB#18/#19 | pin git `Allenwdk/GopFramebuffer@a436a814` | **NEED-HW-TEST**; GopFB#18/#19 gắn DPU9 3-layer/12-slot; giữ pin hiện tại cho M1 |
| `AdrenoMetal` | `UniXNU/AdrenoMetal@a4f768f6` | `Allenwdk/AdrenoMetal@cd97e74f` | **NEED-HW-TEST** (khác fork; kiểm tra khi test Metal/Adreno) |
| `NativeMetal` | `TongHuaQWQ/NativeMetal` ref `feat/uke-a732-7b8620c` commit `742852b` (A732 5-point spec) | **không có entry trong `feeds.toml`** | **NEED-HW-TEST (M2)**; thêm pin khi port NativeMetal V2 A732 |
| `sm7675` common | `e5c8d35c` | `00ade5a1` (feat/macOS27 refresh `1771623`/`406b6eb`) | Giữ worktree; coi như mới hơn/đã sync |
| `ShengUfs` | local (MCQ + coherent default-on + DPU 12-slot) | local (`7d6a27c` base + coherent fix từ feat/macOS27) | Coherent **đã sync**; MCQ/DPU/16K còn **NEED-HW-TEST** (xem §4.2) |
| `QcomDwc3` | pin `4825d1f9` + local copy | `drivers/QcomDwc3` byte-identical macOS + pin `c366b3fd` | **Đã sync** |
| `Ath12kWifi` | local copy dựa trên `UniXNU/Ath12kWifi@28de7b91` + AWDL | pin `Allenwdk/Ath11kWifi@e5b8e714` | **NEED-HW-TEST** khi cần AWDL; `9947ab2` (fetch-sources detach) chỉ áp dụng nếu dùng fork/local driver này |
| `QcaBluetooth` | local WCN6750-enabled (`qbt_boot_soc`) | pin `Allenwdk/QcaBluetooth@fa528145` | **NEED-HW-TEST** (BT/WCN); không bump mù vì ABI BT đang ổn định |
| `ArmCpu` / `ArmDTPlatform` | local `87212886` + `ArmCpuSleep.h`; platform IO provider | pin `ArmCpu@694240fd`, `ArmDTPlatform@e8bd8d5d` | **NEED-HW-TEST** cho deep sleep/platform provider; worktree đã có đường sleep riêng qua `UkeSleep`/Gunyah hooks |
| `QcomIris` | local (VPU 444 MHz, `VtHost`/`VtParavirt`, 2863764) | local cũ hơn (192 MHz decode/capture iPadOS; 3263 dòng khác) | **NEED-HW-TEST (M2)**; port khi làm video/VPU và test lại decode/encode iPadOS |
| `AppleKeyStoreState` | local AKS@`2051df3` | pin `c61ff9f3` | **NEED-HW-TEST**; không bump nếu chưa test keybag/SEP |

### 4.6 Audio / mic / charge / battery

| Hạng mục / file | Commit macOS | Trong worktree? | Đề xuất | Phân loại | Rủi ro / test |
|---|---|---|---|---|---|
| 24-bit PCM word/qfmt trong `ShengAudioReach.c` | `643641d` | **Đã port** (xem §3) | — | **SAFE-TO-PORT (đã port)** | File identical macOS |
| Mic WCD939x capture: `UkeAudioProbe.cpp` (`kCapOffset`, `kCapSlots`, `native_mic_stats`, low-latency CoreAudio defaults 2ms/96 frame/lead 1152/inFlight 3) | `66c89e5` (2026-12-06), `9cbd32b` | Worktree không có mic capture; audio hiện lead 14400/4 in-flight | Port riêng khi làm M2 audio/mic; không copy cả file vì iPadOS dùng speaker path `5d67403` | **NEED-HW-TEST** | Thay đổi timing/underrun; phải thử phát + thu + sleep/wake |
| `ShengBattery.cpp`, `ShengBattmgr.c/.h` (AppleSmartBatteryPack/BHM, UCSI timeout, charge auth, MiPPS MI FC2.0) | `66c89e5`, `9cbd32b` | Khác nhau ~475–476 dòng; `ShengChargeAuth.c/.h` **đã giống** | Chỉ port phần dùng chung sau khi test sạc/pin; giữ logic pen power/USB-C của iPadOS | **NEED-HW-TEST** | Pin/sạc/USB-C critical; dễ ảnh hưởng hiển thị pin, nhiệt, sạc nhanh |
| `minimal-appleacm/MinimalAppleACM.cpp`, `minimal-applesep`, ACM/SEP | `1782477` (đã bật ở worktree), `9cbd32b` | Có nhưng khác 21 dòng ACM | Giữ nguyên; chỉ sync khi test iCloud/SEP/keychain | **NEED-HW-TEST / MACOS-ONLY** | Ảnh hưởng keychain/SEP/an ninh |

### 4.7 Touch / input / keyboard / sensors / Gunyah

| Hạng mục / file | Commit macOS | Trong worktree? | Đề xuất | Phân loại | Rủi ro / test |
|---|---|---|---|---|---|
| `drivers/NativeNovatekTouch` | — (macOS line thiếu helper P81c) | Worktree **đi trước** (Focus Pen Pro P81c: `nvt_read_pen_*`, `nvt_set_p81c_scan`, `NVT_THP_PEN_*`) | Giữ worktree | **SAFE (đã có)** | Không cần port ngược |
| `drivers/ShengHidInput/NativeHidInput.cpp` | `1782477` (đã có trong worktree), macOS repo khác ở edge/axis/pen cũ hơn | Worktree có pen descriptor/rotation 270°; macOS repo ít hơn | Giữ worktree; kiểm tra MT2 trackpad khi port KeyboardCover | **NEED-HW-TEST** | Cảm ứng/bút/rotation rất nhạy; không copy file macOS |
| `package/TouchProbe.cpp`, `TouchBoard.h` | `9cbd32b`, `643641d` | Khác 542 dòng (TouchBoard chỉ khác comment path) | Giữ worktree (iPadOS pen/motion); chỉ lấy hunk MT2 nếu cần | **NEED-HW-TEST** | Có thể gãy touch/pen nếu copy mù |
| `package/KeyboardCover.cpp` (613 dòng), `KeyboardProbe.cpp`, `KeyboardAuth` scripts (`4864aad`: nhận TA biến thể vùng + chuyển `__UNIXNU_RO,__firmware`) | `643641d`, `4864aad` | Worktree khác; `scripts/keyboard-auth-assets.py` chưa nhận TA biến thể và còn `__DATA_CONST,__const` | Đề xuất port TA-variant acceptance; đổi section `__UNIXNU_RO` chỉ sau khi kiểm tra mapping section cho cả 2 profile | **NEED-HW-TEST / MACOS-ONLY** | `__UNIXNU_RO` cần `uke-iris-kernel-segments.patch`; worktree có patch này trong series macOS, nhưng iPadOS dùng series riêng → test link/boot trước |
| Sensors `package/Sensors*.c`, `ShengSsc.c`, `UkeSensorRpc.cpp`, Gunyah `UkeGunyah*` | `d95ee12`, `643641d`, `2863764` | Worktree dùng `UkeSsc*.c` (UkeMotionHid) chứ không có `Sensors*.c`/`UkeGunyah*` | Coi là stack macOS 27.3 riêng; port khi M2 nếu cần | **MACOS-ONLY / NEED-HW-TEST** | Không cần cho iPadOS hiện tại |
| `package/Ota`/`ShengEthernet.cpp` (469 dòng khác), `WcnPower`, `ShengQrtr.c`, `ShengGmuVotes.c`, `GpuPowerProbe.cpp`, `CpuFreqProbe.cpp` | Nhiều commit Dec 7–27 | Khác do fork/stack | Chỉ sync từng hunk có test; ưu tiên sau | **NEED-HW-TEST** | Ảnh hưởng nguồn/GPU/Wi-Fi/BT |

### 4.8 Patches / XNU / scripts / CI

| Hạng mục | Commit macOS | Trong worktree? | Đề xuất / phân loại |
|---|---|---|---|
| Weak fallback `uke_platform_sleep_ready` | `9eb0228` | **Đã port** (xem §3) | **SAFE-TO-PORT (đã port)** |
| Bỏ superseded `macos-awdl-wifip2pd-unblock` khỏi series | `68eb094` | Khác; liên quan AWDL/macOS | **MACOS-ONLY** — port cùng AWDL |
| `uke-shutdown-howto.patch`, `uke-vm-align-16k.patch`, `patches/exp-16k/*` (scheduler X4, SSBS, HW crypto…), `macos-corebrightness-physical-blcontrol` | `12a6544`, `643641d`, `2863764`... | Không có/khác | **MACOS-ONLY / NEED-HW-TEST (16K M3)**; worktree có cơ chế shutdown PSCI riêng (`BootReset.c`/`UkeSleep.cpp`) |
| `scripts/check-uke.py` thêm `mkdir build/uke` | worktree đã có `cf4f491`; macOS hiện tại lại thiếu | Có | **Đã có** (không port ngược) |
| `scripts/stage-bluetooth-firmware.py` (chỉ có ở macOS repo): nhận prefix `UKE_` hoặc `SHENG_` | `3cbf985` | Không có file | **MACOS-ONLY/optional** — chỉ thêm nếu worktree dùng script staging BT |
| `scripts/make-uke-adt.py`: khác biệt serial/MLB/ROM (macOS) vs node `wlan` (worktree) | — | Khác | **NEED-HW-TEST**; giữ node `wlan` cho iPadOS (`wifid`), chỉ gộp serial nếu cần macOS identity |
| `scripts/build-qca-bluetooth.py`: worktree dùng UkeUsbBoard shared rail; macOS dùng `sheng_wcn_power` | — | Khác 20 dòng | Giữ worktree (khớp `UkeUsbBoard.cpp`/`QcomDwc3`); **không copy macOS** |
| `scripts/check-xnu-patch-set.sh` (bản macOS 179 dòng có hygiene check, resolve series theo profile), `check-boot-watchdog-policy.py`, `check-bluetooth-platform.py` | Nhiều commit | Khác | **SAFE-TO-PORT (tùy chọn)** cho check script, nhưng cần đối chiếu API core hiện tại rồi mới thay; chưa port trong đợt này |
| `scripts/build-boot-log.py` thêm `MissingKernelSymbols.c` | `3cbf985`... | Worktree không có file `MissingKernelSymbols.c` | **MACOS-ONLY** (prelinked fileset macOS) |
| CI Xiaomi CDN ROM extractor (`d4c1901`, `74a5b13`), `ota-changelog.json`, `tools/rotationsync/*` (`4ddbf3b`), workflow fixes (`50402dd`, `0058960`, `e08a765`…) | Dec 26–27 | Không/chỉ macOS | **MACOS-ONLY / ngoài phạm vi đường dẫn đợt này** (`tools/**`, `.github/**` bị giới hạn không sửa) |

## 5. Kiểm chứng đã chạy

Trong `worktrees/macos-sync`:

- `./tools/uke.sh check` → **PASS**:
  - `bash -n scripts/use-board.sh tools/uke.sh` OK
  - 3 file `board.toml`, `boards/ipados/board.toml`, `boards/macos/board.toml` là TOML hợp lệ
  - active = `macos` (root `board.toml` khớp snapshot macOS)
  - `configs/uke_ipados27_defconfig`, `configs/uke_macos27_defconfig` tồn tại
- `python3 -m py_compile scripts/prepare-uke-gmu.py scripts/build-native-adreno-kits.py` → **OK**
- `python3 scripts/prepare-uke-gmu.py --help` → **rc 0**
- `git diff --check` → **OK** (không lỗi whitespace)
- `diff -q` `package/ShengAudioReach.c` với macOS repo → **giống nhau**
- **Chưa build kernel** (không có macOS runner / inputs), **chưa test HW**.
- Chưa chạy `python3 scripts/porting-record.py check --device .` (cần checkout UniXNU core;
  `porting.toml` chưa cập nhật vì nằm ngoài phạm vi file được phép sửa của đợt này —
  cần bổ sung khi chốt/publish các thay đổi driver/package theo `AGENTS.md`).

## 6. Việc cần hardware test

1. **iPadOS 27.0.1 (24A446, 4 KiB)** — regression bắt buộc:
   - boot, hiển thị/panel, touch + Focus Pen Pro, keyboard cover, USB-C/DP, audio loa.
   - Wi-Fi scan/join/auto-join, sleep → wake, Wi-Fi sau wake; UFS root mount/read/write/log.
   - Kiểm tra audio 16-bit/24-bit sau khi port `ShengAudioReach.c` (nếu có nguồn 24-bit).
2. **macOS 27.3 (26C5035r, 16 KiB)**:
   - boot với UFS policy verification (`configureVerification` dùng `PAGE_SIZE`).
   - DPU/display boot (đảm bảo bảng Stage-1 không còn `0xdead0002` do cấp phát liền mạch).
   - sleep/wake, power key/lid, Wi-Fi, keyboard devauth; nếu test 24-bit audio thì nghe/record thử.
3. **Scripts build**:
   - build với `gen71100_zap.mbn` khớp pin: output không đổi, không in NOTE/WARN.
   - build với ZAP ELF biến thể vùng (CN/Global/EEA): `prepare-uke-gmu.py` in NOTE và
     `build-native-adreno-kits.py` in WARN, không exit.
4. **Trước khi merge/publish**: build CI cho cả 2 profile; chạy
   `python3 scripts/porting-record.py check --device .` từ checkout UniXNU; ghi kết quả HW
   vào `porting.toml`.
5. **M2 tiếp theo (đề xuất thứ tự)**: UFS MCQ 8-queue + 16K DPU slots (§4.2) → DPU9 +
   GopFramebuffer/Adreno740 pins (§4.4–4.5) → QcomIris VPU 444 MHz (§4.5) → audio/mic/charge
   (§4.6) → AWDL/sensors/Gunyah (§4.1/4.7).
