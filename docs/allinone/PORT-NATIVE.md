# PORT-NATIVE — Kế hoạch port native stack macOS 27.3 sang iPadOS 27.0.1

> Phạm vi: tài liệu kỹ thuật cho M2 của `ruri/allinone`; chỉ đọc các repo nguồn, không sửa source trong bước này.
> Ngày khảo sát: 2026-12-28.


> 28/12/2026, driver GPU native cho iPadOS 24A446, build bằng `scripts/build-native-metal-ios27.py` và SDK iOS 26.5:
>
> - Bản cài đầu tiên: NativeMetal `0dadc81`. Có nhịp khung hình, cache shader và GLES riêng cho iPad, dòng này đã từng
>   chạy trên Pad 7. CDHash `dfdb74ebbd1c90a4d37a409f10b8d62b23dc7eac`.
> - Bản đối chiếu: `211c5f8` (nhánh hiệu năng macOS), build bằng `build-native-metal-plugin.py --target ios27`. Chưa có
>   phần riêng cho iPad, lớp chính tên `NativeAdrenoMetalDevice` nên không dùng được với `sheng-gpu-metal=2`.
> - Mọi hàm hai bản cần đều có trong shared cache 24A446. ABI với driver kernel cùng phiên bản 2.
> - Gộp `211c5f8` với `0dadc81` xung đột 26 file. Làm sau khi có số đo của bản đầu tiên trên máy.
> - Đã bật `sheng-gpu-metal=2` trong `boards/ipados/board.toml`; runtime cần đóng
>   `NativeAdrenoMetalV2.bundle` + `NativeAdrenoShaderCacheWorker` bằng
>   `scripts/package-uke-native-metal.py --build ../UniXNU/out/uke-pad7-20261228/gpu-ipad`.
>   Fallback `sheng-gpu-metal=1` nếu V2 chưa publish.
> - Dual-boot giữ Android: xem [DUAL-BOOT.md](DUAL-BOOT.md) (slot A Android, slot B iPadOS,
>   partition `unixnu` tách từ cuối `userdata`).

## 0. Mốc, baseline và quy ước

| Mục | Giá trị |
|---|---|
| Worktree đích | `worktrees/ipados-native`, nhánh `ruri/ipados-native`, HEAD `8b80003` |
| Base worktree | `origin/feat/macOS27` (`84197ad`) + 2 commit scaffold/docs của `ruri/allinone` |
| Profile đích | iPadOS 27.0.1 (`24A446`), XNU 12377, arm64e, kernel **4 KiB** |
| Nguồn macOS | `repos/UniXNU-uke-macOS`, `main` @ `9947ab2`, macOS 27.3 (`26C5035r`), native **16 KiB** |
| Core dùng chung | `repos/UniXNU` (scripts, fixtures, `drivers/`, `kits/`) |
| Defconfig hiện tại | `configs/uke_ipados27_defconfig`: `CONFIG_XNU_NATIVE_LEGACY_DISPLAY=y`, `CONFIG_XNU_NATIVE_ADRENO=y`, `CONFIG_XNU_SOURCE_STORAGE=y`; chưa bật archive GPU/display/UFS đầy đủ |
| Ranh giới port | Giữ nguyên tên runtime/file/class/symbol/bundle ID/protocol ID; component canonical lấy từ catalog; pin board ghi ở `feeds.toml` |

**Tóm tắt điều hành (10–15 dòng):**

1. Worktree `ruri/ipados-native` mới là Phase-1 link gate: đã khai báo nhiều component trong `boards/ipados/board.toml` nhưng archive/script và driver local chưa đầy đủ.
2. Stack macOS 27.3 có 5 cụm cần port: GPU NativeMetal V2 A732/Adreno740/DCVS/LLCC; DPU9 3-layer + HW VSync + cursor; TrueTone/NightShift/ALS/backlight/rotation; UFS MCQ + 16 KiB alignment; deep sleep/clean reboot/power-off.
3. Các PR #9–#13 đều **đang mở** trên `Allenwdk/UniXNU-uke` (audit đến 2026-12-13), chưa merge; macOS `main` đã có equivalent cho cả 5 PR, nên port từ macOS rồi đối chiếu PR thay vì merge mù.
4. NativeMetal có lệch pin/version: feed macOS ghi `742852b` (`feat/uke-a732-7b8620c`) nhưng README ghi `211c5f8` (`feat/uke-a732-v2-perf`); cần chốt một commit trước khi build bundle iPadOS.
5. Adreno740 hiện là feed cũ `Allenwdk/Adreno735@7e2d8cfa`; macOS dùng bản local dựa trên `UniXNU/Adreno740@18384cb` (README ghi `@f24b2ab`) với A732 deltas, cần mang local/pin mới.
6. GopFramebuffer hiện là feed cũ `Allenwdk/GopFramebuffer@a436a814`; macOS dùng local dựa trên `f39d82b` (README ghi `@379eaa8` + #30/#32). DPU9 mới cần `UkeDpu9Backend.cpp`, `UkeDpu9Sysctl.c`, `kits/Sm8550Dpu9` và fixture ABI 24A446 mới.
7. Fixture `scripts/legacy-display-24A446.json` có 379 slot/17 method, không có `prototypes`; fixture macOS `26C5035r` có 483 slot/31 method, `base_slots=272`, `prototypes`, `notify`, request fields mới. Cần regenerate từ kernelcache 24A446 (nhiều khả năng `base_slots=168`, chênh 211 slot như macOS) trước khi thay `NativeLegacyDisplay`.
8. GPU hiện skip 5 patch XNU (`uke-gpu-iokit-phases`, `uke-gpu-prepare-outside-iokit`, `uke-gpu-private-pool-reservation`, `uke-gpu-cache-bindfs-devvp`, `uke-gpu-system-shader-cache`); macOS còn có sandbox grant/addon stage log và **không** dùng chung `kext-vtable-padding.patch` cho iPadOS.
9. Worktree dùng `UkeGpuSystemCache.h`/`Sm7675Llcc` cũ; macOS thay bằng `GpuLlcc.h` (SCID9 GPU 3200 KiB + SCID11 HTW 256 KiB, GBIF routing, mặc định bật). `GpuPowerProbe` cũng khác ~1300 dòng và bộ boot arg (`gpu-*` + fallback `sheng-*`).
10. UFS: PR #13 (`69fd357f`) là 8-queue MCQ, nhưng `drivers/ShengUfs` của macOS `main` mới hơn (coherent path, `smmuOutputSize`, 12 slot DPU, `kDpuExternalSlots=8`, L3 pages rời). Nên lấy macOS làm base, cherry-pick test của PR #13; giữ `PAGE_SIZE` để không vỡ 4 KiB iPadOS và kiểm tra cả SKU 8 GB/12 GB.
11. Có hai xung đột dữ liệu board cần đo lại trên máy thật: `[gpu].ubwc_swizzle` iPadOS ghi `6` còn macOS ghi `3`/comment "levels 2 and 3"; pin `gen71100_zap.mbn` iPadOS `129499…` còn macOS `78530…`.
12. Backlight/TrueTone: iPadOS cũ dùng `UkeBrightnessTransactions.m` + `uke-backlight-runtime.patch`; macOS dùng `AppleARMBacklight` mới + CoreBrightness `vmm_present=0` + DPU9 PCC4. Cần chọn một đường chính, giữ đường cũ làm fallback.
13. Sleep: macOS có `ArmCpu` local @`8721288` với API `armcpu_sleep_register*` mới, `UkeSleep.cpp` mới và patch `uke-platform-sleep`/`uke-shutdown-howto`; worktree dùng feed `ArmCpu@694240f` + API `armcpu_sleep_register_deep` cũ và đang skip các patch sleep. Phải port theo một đơn vị.
14. Thứ tự đề xuất: (1) đồng bộ pin/driver/script, (2) GPU, (3) DPU9/display + fixture, (4) màu/ALS/backlight/rotation, (5) UFS MCQ + PR #13, (6) audio/mic + pin/sạc + battery health (#9/#10/#11), (7) sleep/reboot, (8) kiểm chứng cuối.
15. Rủi ro lớn nhất: ABI 24A446 của GopFramebuffer và Metal (`IOAcceleratorES`, IOService vtable 168 so với 272 của macOS), file cảm biến/ALS và firmware sensor, sleep với UFS/Wi-Fi/BT/GPU, và sai khác `ubwc_swizzle`/firmware giữa SKU.

## 1. Bảng pin và khác biệt phiên bản

| Thành phần | Worktree iPadOS | macOS `main` @ `9947ab2` | Ghi chú port |
|---|---|---|---|
| Adreno740 | feed `Allenwdk/Adreno735@7e2d8cfa5314…` | local `drivers/Adreno740`, dựa trên `UniXNU/Adreno740@18384cb4f5ed`; README ghi `@f24b2ab` | Cần local copy/pin mới; kiểm tra delta A732/GMU/UBWC |
| GopFramebuffer | feed `Allenwdk/GopFramebuffer@a436a8148bbf…` | local `drivers/GopFramebuffer`, dựa trên `UniXNU/GopFramebuffer@f39d82b40cab…`; README ghi `@379eaa8` + #30/#32 | Cần local copy/pin mới; không copy mù các thay đổi chỉ dành cho 16 KiB |
| AdrenoMetal | feed `Allenwdk/AdrenoMetal@cd97e74ff686…` | `UniXNU/AdrenoMetal@a4f768f65f08…` + local `OriginalAcceleratorABI.h` | Mang `OriginalAcceleratorABI.h` hoặc bump feed; giữ `IOAcceleratorES` cho iOS |
| NativeMetal | không có entry trong `feeds.toml` worktree | `TongHuaQWQ/NativeMetal`, ref `feat/uke-a732-7b8620c`, commit `742852b`; README ghi `211c5f8` nhánh `feat/uke-a732-v2-perf` | Chốt pin; đây là lệch tài liệu/pin cần xử lý |
| ArmCpu | feed `Allenwdk/ArmCpu@694240fdd1aa…` | local `drivers/ArmCpu@8721288`, có `ArmCpuSleep.h` API mới | API sleep cũ/mới không tương thích; port cùng `UkeSleep` |
| ShengUfs | feed/local `7d6a27c56788…` | local mới hơn PR #13 (coherent, 12 slot, L3 rời) | Lấy macOS làm base; cherry-pick test PR #13 |
| QcomIris | local cũ | local mới (`444 MHz`, video) | Port kèm display/video |
| QcomDwc3 | feed `Allenwdk/QcomDwc3@c366b3fd085e…` | local, `4825d1f98b98…` | Kiểm tra nhu cầu USB-C DP/2 màn hình |
| Ath12kWifi | feed `Allenwdk/Ath11kWifi@e5b8e714625c…` | local mới | Kiểm tra scan policy/AWDL nếu chạm Wi-Fi |
| QcaBluetooth | feed `Allenwdk/QcaBluetooth@fa528145aee3…` | local mới | Kiểm tra WCN6750/BT audio |
| ArmDTPlatform | feed `Allenwdk/ArmDTPlatform@e8bd8d5de395…` | local mới | Cần cho sensor/display DT nếu port ALS |
| XnuPrelink | không có local | local `kits/XnuPrelink` | Kiểm tra builder/prelink iPadOS trước khi dùng |
| Firmware GPU | `gen71100_zap.mbn` sha `129499…` | sha `78530…` (comment: lấy từ máy uke hiện tại) | Xác minh SKU/region trước khi đổi pin |
| GPU UBWC | `ubwc_swizzle = 6` | `ubwc_swizzle = 3` | Xác minh từ DT máy thật/`check-uke-gpu.py` |
| Display ABI | `legacy-display-24A446.json`: 379 slot, 17 method | `legacy-display-26C5035r.json`: 483 slot, 31 method, `base_slots=272` | Phải regenerate/verify cho 24A446 |

### 1.1 Boot arg / board cần thống nhất

Worktree `boards/ipados/board.toml` đang dùng chuỗi cũ trong `[adt.chosen.string] unixnu-driver-args`:

```text
... sheng-dpu-scanout=2 sheng-vsync=120 sheng-vsync-fixed=1 ... platform-sleep=1 platform-sleep-wake-after=60 sheng-gpu-owned-coherent=1 ...
```

macOS dùng tên mới (và giới hạn `kernel_args <= 1000 B`):

```text
gpu-power=9 gpu-metal=2 gpu-dcvs=1 gpu-preempt=2 gpu-llcc=1 fb-gpu=1 gpu-addon=1
vsync=144 dpu-scanout=2 dpu-ubwc=2 backlight=1 platform-sleep=1
```

Khi port cần:
- Chuẩn hóa về tên mới, giữ alias `sheng-*` trong code để fallback;
- Bỏ arg trùng/không còn đọc (ví dụ `sheng-gpu-owned-coherent` nếu `gpu-owned-coherent` đã mặc định 1) để không vượt 1000 B;
- Không đổi `sleep-disabled=1`/`platform-sleep` cho tới khi kiểm chứng sleep xong.

## 2. Cụm 1 — GPU: NativeMetal V2 A732, Adreno740, DCVS/LLCC

### 2.1 Hiện trạng

- `boards/ipados/board.toml` đã khai báo `Adreno740`, `AdrenoMetal`, `AdrenoFirmware`, `AdrenoPM4`, `ArmSmmu4K`, `AirNir`, `Sm7675Platform`; defconfig đã bật `CONFIG_XNU_NATIVE_ADRENO=y`.
- `[kernel].archives` đã gọi `prepare-uke-gmu.py`, `component:Adreno740`, `build-adreno740-kits.py`, `build-adreno740-accelerator.py`; nhưng `scripts/build-adreno740-accelerator.py` **không có trong worktree** (core `repos/UniXNU/scripts` có bản cũ; bản macOS có thêm `XNU_NATIVE_ADRENO` guard, `native_arguments()`, `-Wno-unknown-warning-option`, slot-indirect trampoline và xử lý ABI 24A446).
- Worktree có sẵn `scripts/package-uke-native-metal.py` và `scripts/check-uke-native-metal-image.py` cho iPadOS: `STEM = NativeAdrenoMetalV2`, principal class `NativeAdrenoMetalV2Device`, build dir `build/native-metal-ios27`, CodeDirectory 4 KiB, platform iOS27; macOS dùng quy trình `build-gpu-addon-blob.py` khác.
- `package/GpuPowerProbe.cpp` worktree chỉ đọc bộ `sheng-gpu-*` cũ; macOS đọc thêm `gpu-power`, `gpu-metal`, `gpu-dcvs`, `gpu-coherent`, `gpu-owned-coherent`, `gpu-llcc`, `gpu-wc`, `gpu-walk`, `gpu-zap`, `gpu-preempt`, `fb-gpu` (và fallback `sheng-*`), có thêm `gpu-dcvs-active`, `gpu-dcvs-idle-ms`, `gpu-dcvs-max-c`.
- Worktree có `package/UkeGpuSystemCache.h` (12 dòng), `package/Sm7675Llcc.h` cũ; macOS thay bằng `package/GpuLlcc.h` (476 dòng; SCID9 GPU 3200 KiB + SCID11 HTW 256 KiB, `GBIF_SCACHE_CNTL0/1`, mặc định `gpu-llcc=1`, sysctl `kern.unixnu_gpu_llcc`). Worktree cũng có `package/GpuMemoryPool.cpp`, `package/ShengGpuSmmuSource.h` và test `UkeGpuSystemCacheTests.cpp` cần đối chiếu với build macOS.
- XNU device series worktree đang **temporarily skipped**:
  - `uke-gpu-iokit-phases.patch`
  - `uke-gpu-prepare-outside-iokit.patch`
  - `uke-gpu-private-pool-reservation.patch`
  - `uke-gpu-cache-bindfs-devvp.patch`
  - `uke-gpu-system-shader-cache.patch`
  macOS có thêm `zzzzzzzzzzzz-uke-gpu-sandbox-client-grant.patch`, `zzzzzzzzzzzz-uke-gpu-addon-stage-log.patch`; **không dùng chung `kext-vtable-padding.patch` của macOS cho iPadOS**.

### 2.2 Việc phải port

1. **Đồng bộ driver và pin**
   - Mang `drivers/Adreno740` local từ macOS (khoảng 50 file, gồm `NativeAdrenoProfile.cpp`, `OriginalAcceleratorABI.h`) hoặc cập nhật pin tương ứng trong `feeds.toml`.
   - Mang `drivers/AdrenoMetal/OriginalAcceleratorABI.h` (hoặc bump pin AdrenoMetal).
   - Thêm entry/pin `NativeMetal` rõ ràng (branches/commit đã chốt) và kiểm tra `package-uke-native-metal.py` tìm bundle ở đâu.
   - Không ghi đè `OriginalAcceleratorABI.h` bằng bản chỉ dành cho macOS: iOS dùng `IOAcceleratorES` (136 B), macOS dùng `IOAccelerator` (cùng 136 B); IOService vtable iOS 168 entry, macOS 272 entry (xem `scripts/data/ioaccelerator-base-abi-26C5035r.json` và core `ioaccelerator-base-abi-24A446.json`).
   - Copy/đối chiếu fixture `scripts/data/ioaccelerator-base-abi-24A446.json` từ core cho build 24A446.

2. **Script build**
   - Port `build-adreno740-accelerator.py` từ macOS/core vào worktree, đảm bảo chọn đúng ABI 24A446 (`IOAcceleratorES`, `SERVICE_ENTRIES=168` so với macOS `IOAccelerator`/272) và không phá build normalize.
   - Port `build-native-adreno-kits.py` / `prepare-uke-gmu.py` (dùng `kits/uke/ShengGmu*.c` + header sinh từ DT) và thay `build-adreno740-kits.py` cũ dùng `kits/Sm7675Platform/ShengGmu*` nếu cần; giữ script cũ trong lúc chuyển để dễ fallback.
   - Chạy các check host: accelerator ABI, GPU inputs, kit host tests, `check-adreno-*` liên quan.

3. **`GpuPowerProbe` + LLCC/DCVS**
   - Đồng bộ `GpuPowerProbe.cpp` theo macOS, giữ nhánh fallback `sheng-*`.
   - Thay `UkeGpuSystemCache.h`/`Sm7675Llcc` bằng `GpuLlcc.h` hoặc aliases tương thích; kiểm tra `GpuMemoryPool.cpp`, `ShengGpuSmmuSource.h`, test host và build architecture.
   - Giữ PR #12: dưới `TARGET_OS_IOS`/`XNU_TARGET_OS_OSX` thích hợp, `MetalPluginClassName` phải là `NativeAdrenoMetalV2Device` cho iOS (NativeMetal V2), không vô tình publish `NativeAdrenoMetalDevice` của macOS.
   - Kiểm tra chuỗi khởi động Metal trên iPadOS: `IOGPUFamily`/`IOAcceleratorES`, `ukeClassBegin/End`, `MetalSandboxGrantProcess="*"`, attach vào `native_adreno_published_service`/platform, publish GLES renderer.

4. **XNU GPU patches**
   - Rebase và bật lại 5 patch đang skip; thêm các patch cần thiết từ macOS (`sandbox-client-grant`, `addon-stage-log`) sau khi kiểm tra context xnu-12377 iPadOS.
   - Không mang `kext-vtable-padding.patch` (khác layout ABI iPadOS).

5. **Board/args**
   - Chốt `ubwc_swizzle` bằng DT thật/check script; tạm thời ghi nhận xung đột `6` (iPadOS) vs `3` (macOS) và không sửa bừa.
   - Chốt pin firmware `gen71100_zap.mbn` giữa hai sha; kiểm tra SKU/region (Global/China).
   - Cập nhật arg GPU trong giới hạn 1000 B, giữ `gpu-power=9`, `gpu-metal=2`, `gpu-dcvs=1`, `gpu-preempt=2`, `fb-gpu=1`, `gpu-addon=1`, `gpu-llcc=1`.

### 2.3 Kiểm thử và fallback

- Boot tới SpringBoard; icon/widget; WeChat/Flutter; Safari; video.
- Geekbench 6 Metal (mục tiêu không thấp hơn đáng kể so với baseline iPadOS; macOS tham chiếu `10,516`).
- Kiểm tra `kern.unixnu_gpu_dcvs`, `kern.unixnu_gpu_llcc`, log GPU/DCVS, nhiệt độ; frame time ổn định.
- Fallback: `gpu-dcvs=0`, `gpu-llcc=0`, `gpu-metal=1` (AdrenoMetal cũ), `gpu-coherent=0`, `gpu-addon=0`; giữ alias `sheng-gpu-*`.

### 2.4 Rủi ro

- ABI/class name iOS vs macOS làm Metal không tìm thấy accelerator.
- LLCC/DCVS register map khác giữa firmware/SKU gây treo GPU hoặc lỗi cache.
- XNU GPU patch conflict do iPadOS 24A446 khác 26C5035r; đặc biệt `kext-vtable-padding` không được dùng chung.
- `ubwc_swizzle`/firmware pin sai gây corrupt scanout hoặc lỗi GMU.

## 3. Cụm 2 — DPU9, 3-layer, HW VSync, VRR, hardware cursor

### 3.1 Hiện trạng

- Worktree dùng feed `GopFramebuffer@a436a814`; chưa có local `drivers/GopFramebuffer`, chưa có `kits/Sm8550Dpu9`, `package/UkeDpu9Backend.cpp` (~2145 dòng), `package/UkeDpu9Sysctl.c`, `package/uke_dpu9_backend_host.cpp`.
- `build-native-legacy-display-27.py` của iPadOS hiện:
  - Build `NativeLegacyDisplay` qua `scripts/build-arm-driver.py` từ feed GopFramebuffer;
  - Compile các file GopFramebuffer cũ + `DpuProbe`, `GpuMemoryPool`, ...;
  - **Chưa compile** `UkeDpu9Backend.cpp`/`UkeDpu9Sysctl.c`;
  - **Chưa có block ALS** (ALS chỉ có ở macOS builder).
- macOS đã có:
  - `drivers/GopFramebuffer/`: `NativeLegacyDisplay.cpp` (3435+ dòng), `NativeDpuBackend.h`, `NativeLegacyRequest.h`, `NativeGOPPresenter.cpp`, `NativeScanReturn.h`, `NativeTimedPresent.h`, `NativeLatchSchedule.h`, `NativeSnapshotPin.h`, `NativeHalfCodes.h`, `OriginalMobileFramebufferABI.h`, `Test/` (`check-multilayer.py`, `check-fence-wait.py`, `check-scaled-swap.py`, `check-pm-standby.py`, ...).
  - `kits/Sm8550Dpu9/dpu/{Sm8550Dpu9Catalog.h,Sm8550Dpu9Color.h,Sm8550Dpu9Planes.h,Sm8550Dpu9Sync.h}`.
  - `package/UkeDpu9Backend.cpp`: 2-LM/2-pipe, VIG0/VIG1 + DMA2/DMA3 overlay + DMA0 cursor, 3-layer mapping, QSEED4 v3.2, UBWC 4.0, DSPP PCC/GC/IGC/Dither, 3-part VSync fix, INTID 115 (`32+0x53`) HW vblank, VFP/DSI schedule; MMIO align `PAGE_SIZE` nên chạy được cả 16 KiB lẫn 4 KiB; `dpu9=0` disable, `dpu-scanout>=2`, `dpu-ubwc<=2`; đăng ký qua `NativeDpuBackendOps`.
  - `package/UkeDpu9Sysctl.c`: các sysctl `hw.unixnu_dpu_ubwc_scanout`, `kern.unixnu_dpu9_ubwc_diag`, `kern.unixnu_gpu_dcvs`, `kern.unixnu_gpu_llcc`, `kern.unixnu_disp_rej`, `kern.unixnu_cpu_sched`, `kern.unixnu_dpu9_cct`, `kern.unixnu_dpu9_pcc_mask`, `kern.unixnu_dpu9_truetone`, `kern.unixnu_dpu9_pcc_gamma`, `kern.unixnu_dpu9_pcc_diag`, `kern.unixnu_dpu9_dma_test`, `kern.unixnu_dpu9_dma_diag`, `kern.unixnu_dpu9_ctl_dump`, `kern.unixnu_dpu9_cur_mode`, `kern.unixnu_dpu9_pipe_dump`.
  - Hardware cursor: DMA0 mode qua `native_dpu9_cur_mode` (mặc định 3 = single DMA0 unsplit), `CursorPlane=1` publish trong GopFramebuffer; fix cursor DMA0 rotation ở commit `4ddbf3b`.
  - Rotationsync userland ở `tools/rotationsync/`.

### 3.2 Fixture ABI 24A446 — điểm chặn chính

| Trường | `legacy-display-24A446.json` (iPadOS) | `legacy-display-26C5035r.json` (macOS) |
|---|---|---|
| slots | 379 | 483 |
| methods | 17 | 31 |
| `base_slots` | không có | 272 |
| `prototypes` | không có | có |
| `notify` | không có | có |
| request fields | `rect0/rect1/masks/options/dims/surfaces/next/prev` | thêm `drop_reasons`, `swap_info_a`, `swap_info_b` |
| display fields | `current/head/tail/vsync_clients/width/height/default_surface/surface_root/requested/digital_state/hpd_clients/powered` | thêm `swap_info_time`, `held` |
| ABI methods mới | thiếu `doSwapInfoNotify`, `executeFactoryConfigurations`, `factoryPortal`, `finfoSupportIOSharedQueue`, `getColorRemapMode`, `getMatrix`, `notifyCrcReady`, `protectionBits`, `setBrightnessGated`, `setColorRemapMode`, `setDigitalOutMode`, `setDisplayDevice`, `setFrameInfoNotificationState`, `setGammaTable`, `setMatrix`, `setNotifyTagMaskGated`, ... | có |

- Chênh lệch slot: `483 - 272 = 211` và `379 - 168 = 211`, gợi ý `base_slots` iPadOS là 168 (IOService vtable iOS) và cùng 211 slot mở rộng. **Phải regenerate/verify từ kernelcache 24A446**, không suy đoán.
- Cách làm: dùng `scripts/probe-*`/`XnuPrelink` của profile 24A446 để sinh lại fixture đầy đủ (slot addresses, discriminators, `prototypes`, `notify`, request/display layout) hoặc tối thiểu bổ sung các binding/field mà `NativeLegacyDisplay` mới đọc; kiểm tra `kernelcache_sha256` khớp profile 24A446.
- Nếu chưa regenerate kịp, có thể viết shim tương thích trong builder iPadOS, nhưng rủi ro sai slot/discriminator; ưu tiên regenerate.

### 3.3 Việc phải port

1. Mang local `drivers/GopFramebuffer` (hoặc bump feed + merge local deltas) từ macOS; đối chiếu delta uke (boot FB IOVA/stride, Display-P3, `swapSubmit`/`setBrightnessGated` hook) để không mất hành vi iPadOS.
2. Thêm `kits/Sm8550Dpu9` (4 header) và `package/UkeDpu9Backend.cpp`, `UkeDpu9Sysctl.c`, host test `uke_dpu9_backend_host.cpp`.
3. Sửa `scripts/build-native-legacy-display-27.py`:
   - Compile có điều kiện `UkeDpu9Backend.cpp` + `UkeDpu9Sysctl.c` (flags `-Oz -I kits -I drivers/GopFramebuffer -I kits/Sm8550Dpu9`);
   - Gọi `uke_dpu9_backend_probe()` đúng thời điểm/registration với `native_dpu_register_backend`;
   - Giữ binding GopFramebuffer cũ hoặc chuyển sang cơ chế binding mới của macOS (`build-macos27-legacy-display.py`), tùy mức độ tương thích fixture;
   - Đưa `scripts/legacy-display-24A446.json` mới vào archive/build report.
4. Port các fix/build hook liên quan: `UkeAudioProbe`/backlight hooks nếu builder dùng chung; `UkeSleep.cpp` (xem cụm 5), `ButtonProbe`, `KeyboardProbe`, `KeyboardCover`, `UkeBacklightState.h`.
5. Board/args:
   - `vsync=144` (hoặc 120 nếu panel/khả năng hiện tại chỉ 120; macOS dùng 144), `dpu-scanout=2`, `dpu-ubwc=2`, `dpu9=1` mặc định;
   - Giữ fallback `sheng-dpu-scanout`, `sheng-vsync`, `sheng-vsync-fixed` trong code; `dpu9=0`, `dpu-scanout=1` để quay lại CPU composition.
   - Kiểm tra `dts` reserved memory splash/DPU và `display-dot-pitch=345`, `display-rotation=270` của iPadOS; cân nhắc DPU slot 12 (ShengUfs mới).

### 3.4 Kiểm thử và fallback

- Host tests: `drivers/GopFramebuffer/Test/check-multilayer.py`, `check-fence-wait.py`, `check-scaled-swap.py`, `check-pm-standby.py`, `test_dpu_backend.cpp`, `package/uke_dpu9_backend_host.cpp`, `scripts/check-dpu-probe-host.py`, `parse-dpu-log.py`, `decode-ukelog.py`, `read-frame-path.py`.
- Máy thật:
  - Boot, splash, SpringBoard; icon/widget/3-layer; WeChat/Flutter; Safari; video H.264/HEVC; rotate.
  - Đo frame time/VRR 30–144 Hz; đọc `kern.unixnu_disp_rej` (mong đợi `rej=0`), `kern.unixnu_dpu9_ubwc_diag` (`errs=0`), `kern.unixnu_dpu9_dma_diag`, `kern.unixnu_dpu9_ctl_dump`, `kern.unixnu_dpu9_pipe_dump`.
  - Hardware cursor: mode 3 mặc định, thử `native_dpu9_cur_mode=0/1/2`, `kern.unixnu_dpu9_dma_test`; trackpad/chuột; xoay màn hình cursor không lệch.
  - Touch/Focus Pen/keyboard; USB-C DP extended + 2 màn hình (nếu có) với `kDpuExternalSlots=8`.
- Fallback: `dpu9=0`, `dpu-scanout=1`, `native_dpu9_cur_mode=0`, `vsync=60/90/120`, `dpu-ubwc=0/1/2`; nếu lỗi ABI quay lại GopFramebuffer cũ/CPU composition.

### 3.5 Rủi ro

- Fixture 24A446 thiếu field/prototype → gọi sai slot hoặc crash trong `IOMobileFramebufferLegacy` mới.
- DPU9 MMIO/UBWC/QSEED4 khác firmware iPadOS 24A446; lỗi 16 KiB/4 KiB nếu có chỗ hardcode page size.
- HW VSync INTID 115 xung đột với driver khác (ShengUfs/ArmCpu/GIC).
- HW cursor + touch rotation + DPU cursor mode dễ lệch; cần test trackpad/rotation riêng.

## 4. Cụm 3 — TrueTone, NightShift, auto-brightness/ALS, backlight, auto-rotation

### 4.1 Hiện trạng và thành phần

- `UkeDpu9Backend.cpp` đã implement DSPP PCC4 hai nửa (`DSPP0=0x54000`, `DSPP1=0x56000`), `native_dpu9_pcc_mask=3`, staging seqlock trong `dpu9Present`, `native_dpu9_truetone` (mặc định 0 = dùng CoreBrightness native; 1 = kernel fallback auto CCT qua ALS), `uke_dpu9_set_truetone`, `uke_dpu9_apply_cct` / `kern.unixnu_dpu9_cct`, `native_dpu9_pcc_gamma=1` (tránh Night Shift đỏ).
- Backlight iPadOS hiện có:
  - `package/AppleARMBacklight.cpp` (1083 dòng), `package/BacklightProbe.cpp`, `package/UkeBrightnessTransactions.m`, `package/UkeBacklightState.h`;
  - `patches/xnu-12377/uke-backlight-runtime.patch` (bật trong series), board args `uke-backlight-runtime=1`, `uke-backlight-irq=1`.
- Backlight macOS (1100 dòng) khác:
  - Bảng marketing/calibration ~782–800 nits, xử lý `brightness-nits` và `brightness`, `NativeSandboxGrantProcess backboardd,corebrightnessd,WindowServer,SystemSettings`, `backlight-control=true`, đường CoreBrightness, sleep/idle, shared WCD bus;
  - `BacklightProbe.cpp` nhận thêm alias `backlight=`;
  - `UkeBrightnessTransactions.m` bị bỏ.
- CoreBrightness patch:
  - Worktree `patches/xnu-12377/macos-corebrightness-physical-blcontrol.patch` chỉ đặt `vmm_present=0` cho `corebrightnessd`;
  - macOS mở rộng thêm danh sách process (`wifip2pd`, `sharingd`, `rapportd`, `airportd`, `akd`, `adid`, `apsd`, `fairplayd`, `appstoreagent`, `cloudd`, `bird`, `accountsd`, `appleaccountd`, `amsaccountsd`, `itunescloudd`, `secd`, `FeatureAccessAge`).
- ALS/auto-brightness:
  - macOS `package/KeyboardCover.cpp` có `UkeAlsHidService` (IOHIDEventService, usage page `0xff00`/usage `0x04`, báo cáo XYZ CIE với calibration STK3BCX ~G1.39/B0.87, clamp daylight locus, gọi `uke_dpu9_truetone_tick`) do `native_als_stats[8]`/`native_als_rgb[4]` cung cấp.
  - Nguồn dữ liệu macOS: `package/ShengSsc.c` mới + 7 file `package/Sensors*.{c,h}` (`SensorsArena`, `SensorsFixed`, `SensorsOrient`, `SensorsPack`, `SensorsPb`, `SensorsRpc`, `SensorsSsc`) + `package/UkeSensorRpc.cpp`. Worktree có `UkeSsc.c` cũ, không có `Sensors*`/`UkeSensorRpc`.
  - Fixture ALS macOS: `scripts/hid-event-service-26C5035r.json` + `scripts/hid/IOHIDEventTypes.h`; worktree chỉ có `scripts/hid-device-24A446.json`.
- Auto-rotation: `tools/rotationsync/uke-rotationsync.m` + `install.sh` + `com.uke.rotationsync.plist` (4-way dùng MonitorPanel/CGDisplayRotation, touch rotation 0); worktree chưa có.
- `UkeMotionHid.*` worktree có trong builder (kiểm tra file thực tế trước khi port).

### 4.2 Việc phải port

1. **DPU9 color**: đưa `UkeDpu9Sysctl.c` + các hook color/PCC/TrueTone/CCT của `UkeDpu9Backend.cpp` vào build iPadOS; kiểm tra `DSPP0/1` offsets và hai nửa màn hình (2-LM).
2. **Chọn đường backlight chính**:
   - Phương án A (ưu tiên theo macOS): CoreBrightness native + `AppleARMBacklight` mới + patch CoreBrightness mở rộng; bỏ/disable `UkeBrightnessTransactions.m` & `uke-backlight-runtime.patch` nếu xung đột.
   - Phương án B (giữ iPadOS cũ): `uke-backlight-runtime` + backboardd; ít rủi ro hơn nhưng thiếu calibration/TrueTone.
   - Dù chọn A/B, giữ `BacklightProbe` alias `backlight=` và `sheng-backlight=` fallback; test slider/auto-brightness.
3. **ALS/auto-brightness**:
   - Port `KeyboardCover.cpp` bản macOS (UkeAlsHidService) + `ShengSsc.c` mới + `Sensors*` + `UkeSensorRpc.cpp`;
   - Sinh fixture ALS `scripts/hid-event-service-24A446.json` từ kernelcache 24A446 (cùng `kernelcache_sha256` với legacy-display fixture) và thêm block binding trong `build-native-legacy-display-27.py` tương tự macOS; thêm `scripts/hid/IOHIDEventTypes.h` nếu cần.
   - Kiểm tra firmware sensor trong `proprietary-files.txt` (config `/vendor/etc/sensors`, `/odm/etc/sensors`).
4. **Auto-rotation**: mang `tools/rotationsync/`; kiểm tra xung đột với `display-rotation=270`/touch rotation hiện tại.
5. **Board/args**: `backlight=1`, `uke-backlight-runtime` (nếu dùng B), giữ `native_dpu9_truetone=0` mặc định; test `native_dpu9_truetone=1` fallback.

### 4.3 Kiểm thử và fallback

- Brightness slider, auto-brightness (ALS), TrueTone, NightShift (không ám đỏ), màn hình tối/ánh sáng mạnh, khóa/mở, sleep/wake.
- Đọc `kern.unixnu_dpu9_cct`, `kern.unixnu_dpu9_truetone`, `kern.unixnu_dpu9_pcc_gamma`, `kern.unixnu_dpu9_pcc_mask`, `kern.unixnu_dpu9_pcc_diag`, `kern.unixnu_dpu9_cct`; `dmesg`/log CoreBrightness/backlight.
- Auto-rotation 4 hướng; touch/pen/cursor khớp hướng.
- Fallback: `native_dpu9_truetone=1/0`, `uke-backlight-runtime=0/1`, tắt ALS (`als=0` nếu code hỗ trợ hoặc bỏ UkeAlsHidService), `backlight=0`; quay lại `UkeBrightnessTransactions` nếu CoreBrightness lỗi.

### 4.4 Rủi ro

- CoreBrightness/backboardd ownership tranh nhau; patch danh sách process có thể ảnh hưởng app khác.
- ALS firmware/config khác 24A446; fixture HID event-service sai slot/field làm crash khi mở `KeyboardCover`.
- PCC4 hai nửa DSPP có thể lệch màu trên panel 2-LM; Night Shift gamma sai gây đỏ.
- Rotation làm lệch touch/cursor nếu không cập nhật `display-rotation`/rotationsync đúng.

## 5. Cụm 4 — UFS MCQ 8-queue, 16 KiB alignment

> 28/12/2026: đã ghép MCQ vào `drivers/ShengUfs` cho iPadOS, giữ slot màn hình ngoài và bank SMMU riêng.
> Kernel build được, `tests/UfsMcq.cpp` và `tests/check_slot_pool.py` đạt, chưa chạy trên máy.
> Tắt bằng `native-ufs-mcq=0`. Sau khi boot xem `UkeUfsDiag`: `mcq=1` là đang dùng, số âm là đã lùi về
> hàng đợi cũ. `tests/RootCommands.cpp` không biên dịch được từ trước lần ghép này.

### 5.1 Hiện trạng

- PR #13 (`feat/uke-ufs4-mcq`, head `69fd357feea43d670a1bc31bfe24f3bbe72a01bc`, base `84197ad`, +624/-33, 6 file):
  - `drivers/ShengUfs/{CompletionWait.h,NativeUfs.cpp,RootCommands.h,UfsMcq.h}`;
  - `drivers/ShengUfs/tests/{UfsMcq.cpp,RootCommandsBridge.cpp}`.
  - 8 queue (per-CPU affinity), register MCQ (`QCFGPTR=0xe0`, `mcq_sqd=0x01da5000`, `mcq_vs=0x01da4000`, `OCQS` bitmap), lock-free atomic slot pool, cacheClean/cacheInvalidate, read buffer 64 B-aligned, `kBounces=16`, adaptive spin ladder, `TEST UNIT READY` + atomic rollback legacy, `native-ufs-mcq=0` opt-out, `mcq=active/status` telemetry.
  - Đã verify macOS 27.3: SEQ 1M QD=8/16/24 đọc ~3.07–3.22 GB/s, ghi ~2.78–2.85 GB/s; 4K QD=24 ~80,298 IOPS; legacy ~1.72/1.88 GB/s.
- Worktree `drivers/ShengUfs` cũ (`7d6a27c`-era local): không có `UfsMcq.h`, không MCQ, bảng DPU cũ contiguous, chưa có 12 slot/`kDpuExternalSlots=8`.
- macOS `main` `drivers/ShengUfs` **mới hơn PR #13**: đã có `UfsMcq.h` (commit `d95ee12`), coherent `gUfsCoherent`, `smmuOutputSize`, DPU L3 rời (`getPhysicalSegment`), `kDpuExternalSlots=8`, unified 12 slot, `RootCommands.h` mới.
- 16 KiB alignment:
  - `54fe9c7` đổi verified storage allocation sang `PAGE_SIZE` (`round_page` + `PAGE_SIZE` thay `4096`) và bỏ yêu cầu bảng DPU contiguous 776 KiB, tránh `0xdead0002` trên XNU 16 KiB;
  - Trên iPadOS 4 KiB, `PAGE_SIZE` biên dịch 4 KiB; cần audit các chỗ còn hardcode 4096 trong `RootCommands.h`/zero-copy/cache operations.

### 5.2 Việc phải port

1. Lấy `drivers/ShengUfs` từ macOS `main` làm base cho iPadOS, sau đó đối chiếu PR #13 để lấy:
   - test host `tests/UfsMcq.cpp`, `tests/RootCommandsBridge.cpp`;
   - phần nào PR #13 có mà macOS chưa có (nếu có);
   - kiểm tra `UfsMcq.h`/`NativeUfs.cpp` 24A446 ABI, coherent path mặc định `native-ufs-coherent=1` (fallback `=0`).
2. Đối chiếu `build-native-legacy-display-27.py` / `build-sheng-source-storage.py` / `build-ufs-*.py` với danh sách file mới (`UfsMcq.h`, tests) và archive UFS trong `board.toml`.
3. Kiểm tra `RootCommands.h` 12 slot/`kDpuExternalSlots=8` cho DPU/external display; giữ `PAGE_SIZE` thay vì 4096 ở chỗ cấp phát; kiểm tra 16 KiB chỉ là compile-time trên macOS, không thêm giả định 16 KiB vào iPadOS 4 KiB.
4. Board/userdata:
   - iPadOS board hiện `first_lba=0x2d3000`, `last_lba=0x3b147fa` (tham chiếu 12 GB); macOS `main` dùng giá trị 8 GB khác (`0x38417fa`); board macOS cũ dùng `0x1ef3aff` (unit khác).
   - Không hardcode 12 GB; xác nhận geometry theo từng SKU 8 GB/12 GB và Global/China, test userdata integrity sau UFS changes.
5. Kiểm tra `uke-vm-align-16k.patch` không cần cho iPadOS 4 KiB (chỉ dành cho 16 KiB macOS); không bật nhầm.

### 5.3 Kiểm thử và fallback

- Host tests `UfsMcq`/`RootCommandsBridge`, UFS coherence tests.
- Máy thật: `F_NOCACHE` SEQ 1M QD=8/16/24, RAND 4K QD=1/24; đọc `mcq=active`/telemetry; mount OS/SystemOS/userdata; copy file lớn, reboot, fsck; kiểm tra cả SKU 8 GB/12 GB.
- Fallback: `native-ufs-mcq=0`, `native-ufs-coherent=0`; quay lại driver cũ nếu lỗi.

### 5.4 Rủi ro

- MCQ register/queue affinity khác trên firmware 24A446; lỗi atomic slot/rollback gây mất dữ liệu.
- Cache coherency (WB-IS) khác giữa 4 KiB iPadOS và 16 KiB macOS.
- `PAGE_SIZE`/4096 lẫn lộn trong zero-copy hoặc DPU L3 table gây `0xdead0002`/corruption.
- Userdata geometry 8 GB/12 GB hoặc Global/China khác nhau.

## 6. Cụm 5 — Deep sleep, clean reboot, power-off

### 6.1 Hiện trạng

- Worktree đã có sleep work cũ (`ce1e67f`, `15ef980`, `5fa9b19`, `72d82cc`, `0be9882`):
  - `UkeSleep.cpp` dùng `armcpu_sleep_register_deep` + `uke_gunyah_wdt_sleep_suspend/resume`;
  - `ArmCpu` feed `694240f` API cũ;
  - Các patch sleep/PSCI đang skip: `sheng-platform-sleep.patch`, `uke-sleep-readiness.patch`, `uke-root-domain-power-change-done.patch`, `uke-root-union-shutdown.patch`, `uke-pm-powerchangedone-arm64e.patch`; `uke-platform-sleep.patch` có file nhưng chưa dùng bản macOS mới;
  - board có `sleep-disabled=1`, `platform-sleep=1`, `platform-sleep-wake-after=60`.
- macOS mới:
  - `drivers/ArmCpu/ArmCpuSleep.h` + `ArmCpu.cpp` @`8721288`: `armcpu_sleep_register`, `armcpu_sleep_register_poll`, board struct 56 B/stats 48 B, PSCI conduit từ `/psci`, CPU_OFF các core khác, wake-after timer;
  - `package/UkeSleep.cpp` mới: PSCI `SYSTEM_OFF`/`SYSTEM_RESET`/`SYSTEM_RESET2` fallback qua `PE_halt_restart` cho clean reboot/power-off, watchdog shutdown 10 s, lid poll 200 ms, backlight blank/unblank, Wi-Fi sleep/resume, `uke_shutdown_howto` RB_HALT;
  - Patch `uke-platform-sleep.patch` mới (`arm64_platform_sleep_hook` trong `cpu.c`, `cpu_common` SIGP recovery, IOPMrootDomain live gate `uke_platform_sleep_ready`), patch mới `uke-shutdown-howto.patch`;
  - `uke-idle-timer-rearm.patch` dùng chung (worktree đã có);
  - `AppleARMBacklight` sleep hooks; `ButtonProbe.cpp`, `KeyboardProbe.cpp`, `KeyboardCover.cpp` (lid/power wake, trackpad 120 Hz, QTEE devauth);
  - macOS board `platform-sleep=1`, `sleep-disabled=1`.

### 6.2 Việc phải port

1. Sync `drivers/ArmCpu` local (hoặc pin mới) có `ArmCpuSleep.h`; port `UkeSleep.cpp` mới cùng API; giữ fallback code cũ nếu cần trong commit riêng.
2. Port các patch XNU:
   - `uke-platform-sleep.patch` mới (kiểm tra context `cpu.c`/`cpu_common` xnu-12377, weak symbol định nghĩa khác worktree);
   - `uke-shutdown-howto.patch`;
   - giữ `uke-idle-timer-rearm.patch`;
   - quyết định các patch cũ `sheng-platform-sleep`, `uke-sleep-readiness`, `uke-root-domain-power-change-done`, `uke-root-union-shutdown`, `uke-pm-powerchangedone-arm64e` (bật lại sau khi rebase hoặc thay bằng patch macOS mới, tránh double-apply).
3. Port các hook backlight/button/keyboard/lid/trackpad từ macOS (`AppleARMBacklight.cpp`, `ButtonProbe.cpp`, `KeyboardProbe.cpp`, `KeyboardCover.cpp`, `UkeBacklightState.h`) — có thể tách commit nếu muốn nhưng phải đảm bảo sleep dùng được.
4. Board/args: giữ `sleep-disabled=1`, bật `platform-sleep=1`, `platform-sleep-wake-after=60` (hoặc giá trị đã qualify), `backlight=1`; kiểm tra arg không vượt 1000 B.

### 6.3 Kiểm thử và fallback

- Nhiều chu kỳ sleep/wake (ít nhất 10–20), sleep qua đêm/để lâu, lid đóng/mở, power button, keyboard/trackpad wake.
- Clean reboot (`reboot`), power-off (`halt`/shutdown), panic reboot, không treo watchdog; UFS log bền sau reboot; không corrupt userdata.
- Kiểm tra Wi-Fi/BT/GPU/UFS sau wake; test với 8 GB và 12 GB.
- Fallback: `platform-sleep=0`, `sleep-disabled=1`, `platform-sleep-wake-after=...`, `wdt` cũ; power button cancel; quay lại `UkeSleep` cũ nếu API mới không ổn định.

### 6.4 Rủi ro

- API `ArmCpu` cũ/mới không tương thích → link hoặc crash khi sleep.
- Patch `uke-platform-sleep`/`shutdown-howto` context xnu-12377 iPadOS khác; mất wake hoặc treo reboot.
- PSCI conduit/CPU_OFF trên iPadOS 24A446 khác macOS 26C5035r; sleep sâu có thể treo UFS/GPU/Wi-Fi.
- Backlight/lid/trackpad hooks ảnh hưởng hành vi wake; data corruption nếu UFS chưa flush.

## 7. PR #9–#13 đang mở

Tất cả **OPEN**, mergeable CLEAN với `Allenwdk/UniXNU-uke` main (`84197ad`/`4f31240`) tại thời điểm khảo sát (author `TongHuaQWQ`, 6–13/12/2026); chưa merge upstream. macOS `main` đã có equivalent dưới các commit khác.

| PR | Head / file chính | Nội dung | Trạng thái trong worktree/macOS | Đề xuất |
|---|---|---|---|---|
| #9 | `68851eeb`; `package/UkeAudioProbe.cpp` (+368/-14), `build-native-legacy-display-27.py` | Mic WCD939x TX SoundWire, AMIC1/ADC1/MICBIAS1, RPMh rails, LPI GPIO12, TX Macro DEC0, dùng nửa sau DMA 64 KiB, nối `ShengAudioStartInput/StopInput` | Worktree `UkeAudioProbe` 689 dòng, input stub; macOS 1051 dòng, có code WCD939x (commit `66c89e5`) | Port từ macOS `66c89e5` + đối chiếu PR #9; sửa builder iPadOS |
| #10 | `d3250e8c`; `package/ShengBattery.cpp`, `ShengChargeAuth.c/.h`, `package/tests/uke_charge_auth_host.c`, builder | MiPPS/UCSI fast charge 29 W live/33 W contract 67 W | Worktree đã có `ShengChargeAuth.c/h` (giống macOS) nhưng `ShengBattery.cpp` 773 dòng chưa dùng; macOS 1069 dòng đã tích hợp (`66c89e5`) | Port `ShengBattery` + test từ macOS/PR; kiểm tra `ShengChargeAuth` include |
| #11 | `3e6e0560`; `package/ShengBattery.cpp` (+87) | Battery health: `AppleSmartBatteryPack` ID=0 child + BatteryData (Serial/DesignCapacity/AppleRawMaxCapacity/NominalChargeCapacity/MaxCapacity/PermanentFailureStatus/CycleCount) | Worktree chưa có; macOS `ShengBattery.cpp` đã có (`9cbd32b`) | Port cùng PR #10 (cùng file) |
| #12 | `d12639f8`; `package/GpuPowerProbe.cpp` (+5) | Guard `MetalPluginClassName` theo `XNU_TARGET_OS_OSX` để macOS giữ `NativeAdrenoMetalDevice`, iOS dùng `NativeAdrenoMetalV2Device` | Worktree dynamic `nativeMetal ? ...` (chạy iPadOS nhưng dùng chung macOS cần guard); macOS hiện hardcode `NativeAdrenoMetalDevice` | Gộp vào commit GPU |
| #13 | `69fd357f`; `drivers/ShengUfs/{CompletionWait.h,NativeUfs.cpp,RootCommands.h,UfsMcq.h}`, `tests/{UfsMcq.cpp,RootCommandsBridge.cpp}` | UFS MCQ 8 queue, atomic pool, rollback, `native-ufs-mcq`, telemetry | Worktree chưa có; macOS main mới hơn PR #13 | Lấy macOS `ShengUfs` làm base + cherry-pick test PR #13 |

Ghi chú: vì macOS `main` đã tích hợp cả 5 PR (và có thêm fix 24A446/16 KiB/DPU slot), ưu tiên port từ macOS rồi đối chiếu diff PR; chỉ cherry-pick trực tiếp khi PR có phần chưa có trong macOS (đặc biệt test #13). Có thể giữ PR upstream mở và ghi rõ trạng thái port trong docs.

## 8. Thứ tự commit nhỏ đề xuất cho M2

Mỗi bước phải build/check được độc lập; không push.

1. **Commit 1 — Đồng bộ pin/driver/script (không đổi hành vi)**
   - Mang local/pin: `Adreno740`, `AdrenoMetal/OriginalAcceleratorABI.h`, `GopFramebuffer`, `NativeMetal` pin, `ArmCpu` (API mới), `ShengUfs` macOS main, `QcomIris`, `kits/Sm8550Dpu9`, `kits/XnuPrelink` nếu cần; thêm `scripts/build-adreno740-accelerator.py`, `scripts/build-native-adreno-kits.py`; copy fixture `scripts/data/ioaccelerator-base-abi-24A446.json`.
   - Cập nhật `feeds.toml`/`board.toml`/check scripts; chạy `tools/uke.sh check` + host checks. Chưa bật hành vi mới.

2. **Commit 2 — GPU NativeMetal V2 A732 + Adreno740 + DCVS/LLCC**
   - Sync `GpuPowerProbe.cpp`, `GpuLlcc.h`, Metal publish guard PR #12, XNU GPU patches (rebase/bật 5 patch + cần thiết), packaging `NativeAdrenoMetalV2`, board `[gpu]`/args.
   - Verify boot/Metal/Geekbench/frame time; fallback args.

3. **Commit 3 — DPU9 3-layer/HW VSync/VRR/cursor**
   - `UkeDpu9Backend.cpp`, `UkeDpu9Sysctl.c`, `GopFramebuffer` local mới + `NativeDpuBackend.h`, builder hooks, regenerate `legacy-display-24A446.json`, `vsync=144`/`dpu-scanout=2`/`dpu-ubwc=2`; test host + máy thật + fallback `dpu9=0`.

4. **Commit 4 — TrueTone/NightShift/ALS/backlight/auto-rotation**
   - Chọn CoreBrightness/backlight path; port `AppleARMBacklight` mới, `BacklightProbe`, `UkeBacklightState`, CoreBrightness patch mở rộng; port `KeyboardCover` ALS + `ShengSsc.c` + `Sensors*` + `UkeSensorRpc.cpp`; sinh `hid-event-service-24A446.json` + builder binding; mang `tools/rotationsync`; test màu/ALS/rotation/fallback.

5. **Commit 5 — UFS MCQ + 16 KiB alignment (PR #13)**
   - `ShengUfs` macOS main + PR #13 tests; `UfsMcq.h`, coherent/rollback/telemetry, 12 slot DPU; board/userdata 8/12 GB; test tốc độ/IOPS/integrity/fallback.

6. **Commit 6 — Audio/mic, pin/sạc, battery health (#9/#10/#11)**
   - Port `UkeAudioProbe` WCD939x + builder; `ShengBattery` MiPPS/UCSI/health + `ShengChargeAuth` + host test; test mic/speaker/charge/battery health.

7. **Commit 7 — Deep sleep/clean reboot/power-off**
   - `ArmCpu` mới + `UkeSleep` mới + XNU `uke-platform-sleep`/`uke-shutdown-howto`/idle patch + backlight/button/keyboard hooks + board args; test nhiều chu kỳ sleep/lid/reboot/poweroff; fallback `platform-sleep=0`.

8. **Commit 8 — Tổng kiểm chứng/ghi nhận port** (ngoài phạm vi tài liệu này)
   - Chạy lại toàn bộ host tests + `tools/uke.sh check` + checklist máy thật; cập nhật docs/feature matrix.

## 9. Checklist kiểm chứng trên máy thật

| Nhóm | Việc cần đo/kiểm | Fallback/tham chiếu |
|---|---|---|
| Boot | Cold boot, boot lâu, splash, không panic; `tools/uke.sh check` pass | Log boot, `panic_screen`, `offline-legacy-*` |
| UI/hệ thống | SpringBoard, icon/widget, WeChat/Flutter, Safari, Settings, video H.264/HEVC | GPU fallback `gpu-metal=1/2`, `dpu9=0` |
| GPU | Geekbench 6 CPU/Metal; nhiệt độ; DCVS/LLCC; frame time | `gpu-dcvs=0`, `gpu-llcc=0`, `gpu-coherent=0` |
| Display | 3-layer, HW VSync, VRR 30–144 Hz, 120/144 Hz, UBWC, rotation, 2 màn hình/USB-C DP | `dpu-scanout=1/2`, `dpu-ubwc=0/1/2`, `vsync=60/90/120/144`, `dpu9=0` |
| Cursor/touch | Trackpad, chuột, hardware cursor DMA0, xoay cursor, touch, Focus Pen (pressure/pairing), keyboard cover | `native_dpu9_cur_mode=0/1/2`, `kern.unixnu_dpu9_dma_test` |
| Màu/ALS | Brightness slider, auto-brightness, TrueTone, NightShift, không ám đỏ; sysctl CCT/PCC | `native_dpu9_truetone=0/1`, `uke-backlight-runtime=0` |
| Rotation | 4-way auto-rotation, touch/cursor khớp hướng | Tắt rotationsync, `display-rotation=270` |
| UFS | SEQ 1M QD=8/16/24, RAND 4K QD=1/24, mount OS/SystemOS/userdata, reboot/fsck | `native-ufs-mcq=0`, `native-ufs-coherent=0` |
| Lưu trữ/SKU | 8 GB và 12 GB, Global/China, userdata integrity, log UFS sau reboot | Board geometry theo SKU; `native-ufs-mcq=0` |
| Sleep/reboot | 10–20 chu kỳ sleep/wake, lid, power button, wake-after; clean reboot, power-off, panic reboot | `platform-sleep=0`, `sleep-disabled=1` |
| Pin/sạc | Battery health, MiPPS/UCSI charge, nhiệt, charge current/contract | Host test `uke_charge_auth_host.c`; fallback charge path |
| Audio | 4 loa, mic WCD939x 48 kHz, Tai nghe/USB | Fallback audio; `UkeAudioProbe` cũ |
| Wi-Fi/BT | WCN6750, AWDL, BT audio 3 Mbaud, sau sleep/wake | `bluetooth=0`, Wi-Fi fallback |
| Tương thích chéo | Không làm hỏng profile macOS dùng chung (`build-macos27-*`) | Giữ pin/API chung; kiểm tra build macOS nếu sửa shared |

## 10. Giả định chưa chốt / cần quyết định

1. **NativeMetal pin**: `742852b` (`feat/uke-a732-7b8620c`) trong feed vs `211c5f8` (`feat/uke-a732-v2-perf`) trong README. Chốt commit thực tế trước khi đóng gói.
2. **GopFramebuffer base**: feed ghi `f39d82b`, README ghi `379eaa8` + #30/#32. Xác nhận commit đã verify và merge local deltas.
3. **UBWC swizzle**: iPadOS `6` vs macOS `3`; phải đọc DT máy thật/`scripts/check-uke-gpu.py` trước khi đổi.
4. **Firmware `gen71100_zap.mbn`**: hai sha khác nhau; xác minh SKU/region và pin tương ứng; không ghi đè mù.
5. **Fixture 24A446**: cần regenerate `legacy-display-24A446.json` (và `hid-event-service-24A446.json` cho ALS). Giả định `base_slots=168` là suy luận từ chênh 211 slot, chưa verify từ kernelcache.
6. **Backlight/CoreBrightness**: chọn đường CoreBrightness mới hay giữ `uke-backlight-runtime` + `UkeBrightnessTransactions.m`; ảnh hưởng patch XNU và behavior backboardd.
7. **ALS/sensor**: cần firmware/config sensor (`proprietary-files.txt`), 7 file `Sensors*` + `ShengSsc` mới; nếu thiếu firmware, ALS/auto-brightness có thể phải tạm disable.
8. **Sleep API/patch**: port `ArmCpu` mới là thay đổi không tương thích; cần rebase `uke-platform-sleep`/`uke-shutdown-howto` lên xnu-12377 iPadOS và quyết định các patch sleep cũ nào giữ/bỏ.
9. **UFS/8–12 GB**: geometry userdata phải theo SKU; macOS `main` đang dùng giá trị 8 GB khác; cần xác nhận lại `first_lba`/`last_lba` cho iPadOS 24A446.
10. **Phạm vi PR upstream**: các PR #9–#13 có thể vẫn mở trên `Allenwdk/UniXNU-uke`; quyết định giữ port nội bộ trong `ruri/allinone` hay cập nhật PR sau khi port xong.
