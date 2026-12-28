# Backlog ưu tiên — UKE All-in-One

## P0 — M1 (nền tảng, làm ngay)

- [x] **B01** Hoàn thiện `tools/uke.sh`:
  - `./tools/uke.sh board ipados|macos` → gọi `scripts/use-board.sh`
  - `./tools/uke.sh check` → syntax/test nhẹ local
  - `./tools/uke.sh build ipados|macos` → gọi `unixnu build kernel/payload/package`
  - `./tools/uke.sh status` → in branch, board, os_profile, pins
- [x] **B02** CI matrix `.github/workflows/allinone.yml` + lớp Linux nhẹ (đã thêm; chờ run xanh đầu tiên):
  - `ubuntu-latest` matrix `ipados`/`macos`: build kernel cho `uke_ipados27_defconfig` +
    `uke_macos27_defconfig` bằng `scripts/linux` (clang patched, cctools ld64, MIG, iig, lzfse, shims),
    wrapper `tools/linux-runner.sh install|check|build <profile>`
  - cache toolchain theo hash `UniXNU/scripts/linux/**`, cache build tree `out/` + `.cache/`
  - validate Ubuntu: shell syntax, board/defconfig, `tools/uke.sh check`
  - artifact `ipados-kernel`, `macos-kernel` kèm logs + SHA-256; chi tiết `docs/allinone/LINUX-RUNNER.md`
- [x] **B03** `docs/allinone/RECOVERY.md`: backup GPT/partition, lưu stock boot/vendor_boot,
  flash bốn partition, `set_active`, về Android, cứu bootloop.
- [x] **B04** Đồng bộ shared fixes từ `UniXNU-uke-macOS/main` (chi tiết trong `SHARED-SYNC.md`;
  phần NEED-HW-TEST chờ máy thật):
  - Wi-Fi sleep/wake/scan
  - UFS coherent + deep sleep/WDT
  - USB3 QMP PHY
  - display stubs/Adreno740/GopFramebuffer pins
  - tạo báo cáo diff trước khi merge, tách commit nhỏ.
- [x] **B05** `porting-record.py check --device .` pass (21 structured areas).
- [x] **B06** Bổ sung `scripts/policies/26C5035r/*` + core `profiles/os/macos-27.3-uke`
  để workflow macOS có đủ input/profile resolve.

## P1 — M2/M5 (giá trị lớn)

- [ ] **B10** NativeMetal V2 A732 + Adreno740 + DCVS/LLCC vào iPadOS; test app/icon/WeChat.
  (Đã bật `sheng-gpu-metal=2`, script đóng bundle `gpu-ipad`; còn gói runtime + test máy.)
- [ ] **B11** DPU9 3-layer + HW VSync + VRR 30–144 Hz + TrueTone/auto-brightness + cursor.
- [ ] **B12** UFS MCQ 8-queue + 16 KiB alignment cho iPadOS.
- [ ] **B13** Merge PR #9 (mic), #10 (MiPPS/UCSI), #11 (battery), #12 (GPU macOS), #13 (UFS MCQ).
- [x] **B14** Port iAuth cho iPadOS: build 3 daemon + hook, đối chiếu hàm với 24A446 (macOS chưa làm).
- [x] **B15** Cơ chế inject thay Sileo: `patches/xnu-12377/uke-iauth.patch` (chưa chạy trên máy).
- [ ] **B16** Tích hợp iAuth vào image: plist, app importer, state dir, self-test.
- [ ] **B17** Test Apple Account + 2FA + iCloud + App Store + IPA + sign-out.

## P2 — M3/M4/M6/M7

- [ ] **B20** iPadOS 16 KiB page trial + bỏ WeChat trampoline hack.
- [~] **B21** Dual-boot Android/iPadOS (slot A Android / slot B iPadOS, `unixnu` từ `userdata`) +
  tách GPT an toàn: script + kernel + runbook [`DUAL-BOOT.md`](DUAL-BOOT.md) xong; chờ máy test.
- [ ] **B22** IPA installer/share-sheet + Android↔iOS shared folder.
- [ ] **B23** Installer/updater kiểu `fwprep`: tải IPSW resume, verify, tạo rootfs.
- [ ] **B24** Bản iDroid Android app cho uke (no-flash) + Docker harness.
- [ ] **B25** Release pipeline: version, CHANGELOG, checksum, README/INSTALL, recovery zip.
- [ ] **B26** Ma trận test 8GB/12GB, Global/China, stress cold boot/sleep/thermal.
- [ ] **B27** Issues/discussions template trên fork; docs trạng thái tiếng Việt + English.

## Tiêu chí hoàn thành mỗi bản

1. Build xanh CI cho profile đích.
2. `porting-record.py check` pass; cập nhật `porting.toml` nếu có thay đổi driver/kết quả máy.
3. Test trên máy thật: boot, màn, touch/bút/bàn phím, Wi-Fi/BT, âm thanh, pin/sạc, sleep/wake,
   USB/DP, app cơ bản; ghi log/ảnh/CRC.
4. Không regression profile còn lại (nếu chạm shared driver).
5. Có changelog + hướng dẫn restore.
