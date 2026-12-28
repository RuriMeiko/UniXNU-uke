# Feature Matrix — UKE All-in-One

Trạng thái: ✅ đã có bằng chứng trên phần cứng · 🟡 có code/đang test · ⏳ kế hoạch · ❌ chưa có

## A. Nền tảng & OS

| Tính năng | iPadOS-uke | macOS-uke | iDroid | iAuth | UKE All-in-One |
|---|---|---|---|---|---|
| OS chạy native | iPadOS 27.0.1 / 24A446 ✅ | macOS 27.3 / 26C5035r ✅ | iOS 27.2.1 / iPadOS 27.2.1 / macOS 27.2.1 (app) ✅ | add-on iOS 27.2.1 | iPadOS 27.0.1 + macOS 27.3 |
| Page size | 4 KiB 🟡 | 16 KiB ✅ | Linux host page | — | 16 KiB (M3 cho iPadOS) |
| CPU | 8 core, SMP/AMP ✅ | 3-cluster AMP, X4 2.8 GHz, Geekbench 6 1302/3925 ✅ | native arm64 | — | dùng chung |
| Crypto | Software AES ✅ | ARMv8 AES/SHA/PMULL ✅ | — | MbedTLS (userspace) | dùng chung |
| RAM | 8/12 GB, dynamic reclaim 🟡 | 7.19 GiB + encrypted UFS swap ✅ | 8 GB RAM host | — | dynamic 8/12 GB |
| Storage | ShengUfs + VerifiedRoot, Files ✅ | UFSHCI 4.0 MCQ 3.2 GB/s ✅ | host filesystem | state `/var/jb/var/db/idroid-auth` | ShengUfs + MCQ cho cả hai |
| Boot | UEFI+DarwinBoot ✅ | UEFI+DarwinBoot (16K align) ✅ | Android app (không flash) ✅ | — | UEFI+DarwinBoot, 2 profile |
| SEP/KeyStore | AppleKeyStoreState ✅ | MinimalAppleACM/SEP + KeyStoreState ✅ | — | — | dùng chung, có tool sync |
| Dual-boot iPadOS/macOS | — | — | multi-guest trong app ✅ | — | ⏳ M4 (slot A/B hoặc menu) |

## B. Hiển thị / GPU / media

| Tính năng | iPadOS-uke | macOS-uke | UKE All-in-One |
|---|---|---|---|
| Panel 3200×2136 | dual-DSI, 120 Hz ✅ | DPU9, VRR 30–144 Hz ✅ | lấy bản macOS |
| GPU Adreno 732 | NativeMetal (A732) ✅ | NativeMetal V2 A732 v2 + Adreno740, Metal 10.516 ✅ | port NativeMetal V2 sang iPadOS (M2) |
| Metal | Native Metal + AdrenoMetal/Turnip ✅ | NativeMetal V2 ✅ | thống nhất |
| Hardware composition | GopFramebuffer 🟡 | DPU9 3-layer VIG0/1 + DMA0 cursor ✅ | port sang iPadOS |
| VSync / frame pacing | 🟡 nhiều limit | HW VSync IRQ ✅ | port sang iPadOS |
| True Tone / Night Shift / auto-brightness | ⏳ | CoreBrightness DSPP + STK3BCX ✅ | port sang iPadOS |
| Auto-rotation | ⏳ | `uke-rotationsync` 4-way ✅ | port sang iPadOS |
| DisplayPort / màn phụ | XR10 HiDPI, 2 panel ✅ (fps tụt khi dual) | DPU9 DP ✅ | sửa bằng DPU9 + VSync |
| Video decode/encode | QcomIris H.264/HEVC ✅ | QcomIris 444 MHz, H.264/HEVC, AV1 off ✅ | dùng chung |
| Speaker | AudioReach 4 loa 🟡 (fork) | 4× FS19xx ✅ | merge PR #7 + macOS |
| Mic | WCD939x PR #9 🟡 | WCD939x SoundWire ~30 ms ✅ | merge |
| Hardware cursor | — | DMA0 cursor ✅ | port sang iPadOS (cho trackpad) |

## C. Input / ngoại vi

| Tính năng | iPadOS-uke | macOS-uke | UKE All-in-One |
|---|---|---|---|
| Touch | Novatek NT36532 ✅ | UkeTouchPointer (absolute pointer) ✅ | giữ native touch cho iPadOS |
| Bút | Focus Pen Pro (`P81c`, 0022:5081) ✅; Focus Pen (`M80p`, 0022:4d80) ❌ | ❌ driver touch chỉ có ngón tay | thêm `M80p` trên iPadOS |
| Bàn phím cover | WN8030 keyboard/touchpad/backlight/lid ✅ (vài limit) | WN8030 + QTEE devauth + AppleMultitouch 120 Hz ✅ | lấy bản macOS (đã fix idle/backlight) |
| USB host (chuột/phím/ổ) | QcomDwc3 + Files ✅ | QcomDwc3 + USB-C DP ✅ | dùng chung |
| USB3 5 Gbps | — | `uke-usb3=1` QMP PHY ✅ | port |
| Wi-Fi WCN6750 | ✅ (toggle/roam/sleep limit) | ath11k + sleep/wake + AWDL ✅ | lấy driver/fix macOS |
| Bluetooth | QcaBluetooth ✅ (mic/HFP chưa) | QcaBluetooth 3 Mbaud audio ✅ | dùng chung |
| Rotation / sensor | ⏳ | 4-way auto-rotation ✅ | port |
| Charge / pin | 🟡 | MiPPS + battery + UCSI ✅ | merge PR #10/#11 |

## D. Trải nghiệm / tính năng mềm

| Tính năng | Nguồn | Kế hoạch |
|---|---|---|
| SpringBoard, icon, widget, app iPadOS | iPadOS-uke | giữ |
| WeChat/Flutter compat | iPadOS-uke | giữ; 16 KiB có thể bỏ hack |
| Files + USB storage, USB trigger | iPadOS-uke | giữ |
| Apple Account + 2FA | iAuth | M5 |
| iCloud & qualification | iAuth (`idroid-nacd`) | M5 |
| App Store browse/mua/cài | iAuth (`idroid-anisetted`, hooks) | M5 |
| FairPlay decrypt (tùy chọn) | iAuth (`idroid-fairplayd`, `.fpauth`) | M5 |
| iAuth importer app | iAuth | M5 |
| IPA install (share-sheet/Files) | iDroid | M6 |
| Shared Android folder / ADB bridge | iDroid | M6 (nếu giữ Android/dual-boot) |
| On-device IPSW download/prep UX | iDroid `fwprep` | M6 |
| No-flash Android app mode | iDroid | M6 (optional) |
| Docker arm64 test harness | iDroid | M6 |
| Gunyah EL2 Linux VM | macOS-uke | M4+ (bonus) |
| SSH root / persistent log / recovery tools | macOS-uke + iPadOS-uke | M1/M7 |

## E. Gap cốt lõi cần đóng trong plan

- [ ] iPadOS 16 KiB page (bỏ 4 KiB workaround, giảm rủi ro app compat).
- [ ] NativeMetal V2 + DPU9 + VRR/TrueTone/auto-brightness cho iPadOS.
- [ ] UFS MCQ + audio/mic/charge cho iPadOS.
- [ ] iAuth chạy không cần Sileo/`/var/jb`.
- [ ] Một installer/updater cho cả hai OS, hỗ trợ 8/12 GB và Global/China.
- [ ] Ma trận test + stress tự động hóa ghi vào `porting.toml`.
