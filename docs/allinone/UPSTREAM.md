# Upstream & Sync

## Fork map

| Repo | Upstream | Fork của tôi | Vai trò |
|---|---|---|---|
| device iPadOS | `Allenwdk/UniXNU-uke` | `RuriMeiko/UniXNU-uke` | Repo tích hợp chính (nhánh `ruri/allinone`) |
| device macOS | `TongHuaQWQ/UniXNU-uke-macOS` (alias `macOS-ForUke`) | `RuriMeiko/UniXNU-uke-macOS` | Tham chiếu/đồng bộ native stack macOS 27.3 |
| core | `UniXNU/UniXNU` | `RuriMeiko/UniXNU` | Build driver/catalog, các fix core nếu cần |
| iDroid | `tiann/iDroid` | `RuriMeiko/iDroid` | Tham chiếu kiến trúc, IPA/installer, GPU host |
| iAuth | `tiann/iauth` | `RuriMeiko/iauth` | Nguồn daemon/hook Apple Account/iCloud/App Store |

Upstream phụ (chưa fork, dùng qua `feeds.toml` / submodule):
`Allenwdk/UniXNU-sm7675-common`, `Allenwdk/uefi-uke`, `TongHuaQWQ/uefi-uke`,
`UniXNU/DarwinBoot`, `TongHuaQWQ/DarwinBoot`, `Allenwdk/Adreno735`,
`UniXNU/NativeMetal`, `TongHuaQWQ/NativeMetal`, `Allenwdk/GopFramebuffer`,
`Allenwdk/QcomIris`, `UniXNU/AdrenoMetal`, `Allenwdk/vendor`…

## Nhánh

- `main` (trên fork): mirror upstream, **không commit trực tiếp** (chỉ fast-forward khi sync).
- `ruri/allinone` (trên `RuriMeiko/UniXNU-uke`): nhánh tích hợp chính; bắt đầu từ
  `origin/feat/macOS27` (bao gồm `UniXNU-uke` main + macOS27 configs/profile).
- Nhánh con dự kiến: `ruri/ipados-native`, `ruri/16k`, `ruri/iauth`, `ruri/macos-sync`.
- `RuriMeiko/UniXNU-uke-macOS`: `ruri/allinone` (tham chiếu/port các commit chọn lọc).
- `RuriMeiko/UniXNU`: `ruri/allinone` (chỉ commit khi cần core changes).

## Lệnh sync

```sh
cd ~/projects/unixnu-uke-allinone/repos/UniXNU-uke
# cập nhật upstream iPadOS
git fetch upstream
git checkout main && git merge --ff-only upstream/main && git push origin main
# cập nhật upstream macOS (remote mac)
git fetch mac
# xem commit mới từ macOS chưa có:
git log --oneline ruri/allinone..mac/main | head -50

cd ../UniXNU-uke-macOS
git fetch upstream
git checkout main && git merge --ff-only upstream/main && git push origin main
```

Kiểm tra branch `feat/macOS27` của `UniXNU-uke`:

```sh
git log --oneline ruri/allinone..origin/feat/macOS27
```

## Profile build

```sh
cd ~/projects/unixnu-uke-allinone/repos/UniXNU-uke
./scripts/use-board.sh ipados   # hoặc macos
grep -m1 '^os_profile' board.toml
```

## Inputs riêng tư (không commit)

- Apple IPSW:
  - iPadOS 27.0.1 / `24A446` (iPad17,3 / J820AP)
  - macOS 27.3 / `26C5035r` (UniversalMac, Mac17,11 / k114cap)
- `kernelcache` đã giải nén, StaticTrustCache / SystemTrustCache / AppTrustCache
- Owner Data seed, `unique_chip_id`, owner key/trust bundle
- Signed root policies + block hash tables (`hashes.bin`) cho cả hai build
- Firmware stock uke: `gen71100` (GMU/SQE/ZAP), modem, ADSP, WCN6750, BT, sensors, ODM/touch
- Bộ firmware/input local đặt trong `local.toml` của từng profile; `local.toml.example` có mẫu.

## Build host

- **Kernel**: build được trên **Linux x86_64** không cần Xcode/macOS nhờ lớp nhẹ
  `UniXNU/scripts/linux` (clang có `__builtin_xnu_type_*`, cctools ld64, MIG, iig, lzfse,
  shim `xcrun`/`plutil`/`codesign`) và wrapper `tools/linux-runner.sh`; CI chạy
  `ubuntu-latest` cho cả `ipados` và `macos` (xem `docs/allinone/LINUX-RUNNER.md`).
- **Package/payload**: Linux hoặc macOS; một số bước `hdiutil`/seed-data-grow vẫn cần macOS.
- Nên dùng CI matrix thay vì build tay trên một máy; cache toolchain Linux theo
  `UniXNU/scripts/linux/**` và cache `out/` + `.cache/` theo sha core + file device.

## License

- `UniXNU-uke`: BSD-2-Clause-Patent.
- `iAuth`: GPL-3.0-or-later (nếu tích hợp code/binary vào image phải tuân thủ phân phối source/notice).
- `iDroid`: kiểm tra `LICENSE` trước khi copy code; ưu tiên tham khảo ý tưởng/port độc lập.
- Không commit binary Apple hoặc IPSW; chỉ commit patch/script/config và hash.

## Đợt sync 2026-12-28

- Core `RuriMeiko/UniXNU@ruri/allinone`: merge `Allenwdk/UniXNU@feat/macOS27` và `UniXNU/UniXNU@main`.
  Bốn patch macOS đã được upstream đưa lên lớp arch nên gỡ khỏi series của profile uke.
- Device: nâng pin `UniXNU-sm7675-common`, `DarwinBoot`, `AppleKeyStoreState`. Giữ `QcomDwc3` vì
  bản mới không phải fast-forward của pin hiện tại.
- Firmware ký theo vùng (zap, devauth, vpu30) nhận thêm mã của ROM Global OS3.0.305.0 và OS2.0.201.0.
- `vnio_openfd` được ghi vào bảng hàm đã rà của XnuPrelink cho 24A446; matcher tự động không ghép được.
- `UniXNU-uke-macOS` có lịch sử git riêng, không merge được. Phần kernel 16 KiB, DPU9, `GpuLlcc`,
  Gunyah và QcaBluetooth local của nó chưa port sang repo này.
