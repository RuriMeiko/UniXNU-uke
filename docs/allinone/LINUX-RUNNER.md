# Linux runner nhẹ cho kernel UKE (không cần Xcode/macOS)

## 1. Mục tiêu & phạm vi

UEK là kernel arm64e nhưng bước build XNU không còn phụ thuộc macOS: core
`UniXNU/scripts/linux` cung cấp toolchain cross-build tối thiểu để biên dịch, patch,
link và prelink kernel cho cả hai profile:

- `ipados` → iPadOS 27.0.1 (`24A446`, `uke_ipados27_defconfig`)
- `macos` → macOS 27.3 / Uke (`26C5035r`, `uke_macos27_defconfig`)

Runner Linux x86_64 chỉ cần host toolchain + lớp shim nhẹ; output vẫn là
`out/uke/<profile>/<board>/kernel/kernel.macho` + `kernel.json` (format-2), dùng
tiếp cho bước package/payload/flash như trước.

> Phạm vi lớp này là **kernel** (và prelink). Một số bước package/payload vẫn cần
> `hdiutil`/macOS (`unixnu --skip-setup`, `seed-data-grow`) — xem §7.

## 2. Thành phần

| Thành phần | Vai trò |
|---|---|
| `UniXNU/scripts/linux/setup-toolchain.py` | Cài host packages (apt/dnf/pacman/zypper), build clang upstream tại commit `58c46bae21181fb4240cf964461bea738d96d50e` với patch `llvm-xnu-builtin-type.patch` (`__builtin_xnu_type_*` cho kalloc_type), build `cctools-port` tag `1030.6.3-ld64-956.6` (ld64/libtool/nm/lipo; bản master ld64-609 làm hỏng link kernel), build MIG từ `bootstrap_cmds-138`, build `iig-port` commit `ea6d147d668ca15d490da638012243fcd705f30d` kèm 2 patch Darwin target/ptrauth, build `lzfse`, cài shim |
| `UniXNU/scripts/linux/prepare-xnu.py` | Các bước Linux-only của `build-xnu-4k-baseline.sh`: sửa giả định Apple clang/BSD tool (mawk, corecrypto asm, kextsymboltool seek, …), cài `TargetConditionals.h` và `libcc_kext.a` vào fakeroot |
| Shim trong `UniXNU/scripts/linux/` | `clang`/`clang++`/`cc`/`install`/`gm4` (trong `CommandLineTools/usr/bin`) và `xcrun`/`plutil`/`codesign` (cài vào `/usr/bin` khi chạy installer) |
| `UniXNU-uke/tools/linux-runner.sh` | Wrapper người dùng: `install [PREFIX]`, `check`, `build <ipados|macos> [unixnu build args...]` |
| `.github/workflows/allinone.yml` | Job `validate` + matrix `kernel` chạy `ubuntu-latest`, tự cài toolchain, cache toolchain/build tree, fetch Apple refs/IPSW, bootstrap → target kernel, upload artifact `ipados-kernel`/`macos-kernel` |
| `scripts/policies/macos-27.3-uke/{OS,SystemOS,App}/` | Mirror 9 header policy đã ký của `26C5035r` để core preflight resolve theo tên `os_profile`; cả 9 file trong `26C5035r` và bản mirror đều được track qua ngoại lệ `.gitignore`, còn `hashes.bin` vẫn là input local |
| `scripts/policies/ipados-27.0.1-24A446/{OS,SystemOS}/` | 6 file policy đã track (`manifest.header.bin`, `trusted-key.bin`, `verification.json`) cho preflight/tree iPadOS 27; header 544 B được ký bằng owner anchor RSA-3072 host mới (`trusted-key.bin` sha256 `63909ac3…`), `verification.json` ghi `host_only=true`, `boot_root_authenticated=false` — dùng cho build/preflight Linux, không thay owner key gốc trên thiết bị |
| `kits/XnuPrelink/` (local kit trong `feeds.toml`) | Bản kit prelink của thiết bị lấy từ core `XnuPrelink` nhánh `feat/macOS27` (`a8502f5`, đã có chained weak imports + layout 4K/16K) kèm bảng tên `fixtures/reference-names-25F84-kernel.release.t8142.json.gz`; `feeds.toml` trỏ `XnuPrelink` về `local = "kits/XnuPrelink"` |

Toolchain cài mặc định vào `/opt/unixnu-linux` (khoảng 179 MB sau khi build; source
LLVM/cctools tải và build tạm cần vài GB đĩa). Biến `UNIXNU_TOOLCHAIN` trỏ tới prefix
này; các script core và `unixnu` tự đọc biến khi chạy trên Linux.

## 3. Yêu cầu host & cài đặt

- Linux x86_64 (Ubuntu/Debian là đường đã đo; script cũng hỗ trợ dnf/pacman/zypper).
- Python 3.10+, `git`, `make`, `clang`/`llvm-dev`/`libclang-dev` (LLVM host để
  `llvm-config` và build `iig`), cùng các package trong workflow:
  `build-essential pkg-config ninja-build cmake flex bison python3 python3-dev
  xz-utils bzip2 cpio rsync curl wget ca-certificates git patch clang lld llvm-dev
  libclang-dev libssl-dev zlib1g-dev libbsd-dev uuid-dev tcsh unifdef mtools
  device-tree-compiler`.
- Quyền root/sudo để cài package và đặt shim `/usr/bin/{xcrun,plutil,codesign}`.
  Lần build toolchain đầu tiên mất khoảng 30–40 phút trên runner 4 core; các lần sau
  dùng lại prefix đã cài.

Cài và kiểm tra bằng wrapper (từ device repo, cạnh checkout core `../UniXNU`):

```sh
tools/linux-runner.sh install              # mặc định /opt/unixnu-linux
tools/linux-runner.sh check
# hoặc gọi trực tiếp core:
cd ../UniXNU
sudo env UNIXNU_TOOLCHAIN=/opt/unixnu-linux python3 scripts/linux/setup-toolchain.py \
  --llvm-config /usr/bin/llvm-config
UNIXNU_TOOLCHAIN=/opt/unixnu-linux python3 scripts/linux/setup-toolchain.py \
  --check --llvm-config /usr/bin/llvm-config
```

`install` có thể idempotent: nếu prefix đã có clang/cctools/MIG/iig/lzfse, installer
chỉ kiểm tra và cài lại shim. Trong CI, bước cài dùng
`--package-manager none` sau khi apt đã cài host packages, để cache toolchain dùng
được ngay ở lần sau.

## 4. Build local

### 4.1 Khi đã có build tree/bootstrap

```sh
cd ~/projects/unixnu-uke-allinone/repos/UniXNU-uke
tools/linux-runner.sh build macos    # hoặc: tools/linux-runner.sh build ipados
```

Wrapper chọn board (`tools/uke.sh board <profile>`), rồi chạy từ core:

```sh
cd ../UniXNU
UNIXNU_TOOLCHAIN=/opt/unixnu-linux ./unixnu build kernel -D ../UniXNU-uke
```

Kết quả nằm ở `../UniXNU/out/uke/<os_profile>/<target>/kernel/kernel.macho` (và log
tại `.../logs/kernel.log`). Với target đã được chuẩn bị trước (bootstrap candidate,
IPSW, driver deps, display ABI cache), lệnh trên chỉ rebuild phần thay đổi.

### 4.2 Luồng fresh checkout (giống CI)

`tools/linux-runner.sh build` chưa tự làm toàn bộ bước chuẩn bị của một checkout
trắng; workflow `allinone.yml` là bản chuẩn. Các bước tương đương:

```sh
# 0) Toolchain
cd ../UniXNU
sudo env UNIXNU_TOOLCHAIN=/opt/unixnu-linux python3 scripts/linux/setup-toolchain.py \
  --llvm-config /usr/bin/llvm-config
export UNIXNU_TOOLCHAIN=/opt/unixnu-linux

# 1) Chọn board (ipados hoặc macos)
cd ../UniXNU-uke
tools/uke.sh board macos

# 2) Apple references + IPSW members
cd ../UniXNU
./unixnu fetch sm7675 xnu libplatform libdispatch AvailabilityVersions libpthread \
  corecrypto-2023 IOStorageFamily IOHIDFamily -D ../UniXNU-uke
./unixnu ipsw fetch -D ../UniXNU-uke

# 3) Bootstrap: compile records + prelink candidate (không phải ảnh cuối)
./unixnu defconfig bootstrap_defconfig -D ../UniXNU-uke
./unixnu build kernel --skip-prelink -D ../UniXNU-uke
BS=$(./unixnu status --json -D ../UniXNU-uke | python3 -c \
  'import json,sys;print(json.load(sys.stdin)["output"])')
test -f "$BS/kernel/kernel.macho"

# 4) Dựng target tree + stage candidate vào 2 thư mục prelink
./unixnu defconfig uke_macos27_defconfig -D ../UniXNU-uke
./unixnu tree -D ../UniXNU-uke
OUT=$(./unixnu status --json -D ../UniXNU-uke | python3 -c \
  'import json,sys;print(json.load(sys.stdin)["output"])')
for dir in "$OUT/tree/build/xnu-prelink" "$OUT/tree/build/native-prelink"; do
  mkdir -p "$dir"
  for name in native-owner-mobile-graphics-candidate native-owner-ufs-cpu-desktop-v9-hid-init-candidate; do
    cp "$BS/kernel/kernel.macho" "$dir/$name.macho"
    cp "$BS/kernel/kernel.json" "$dir/$name.json"
  done
done
mkdir -p "$OUT/tree/build/xnu/checkpoints/native-4k-user-abi"
cp "$BS/kernel/kernel.macho" "$OUT/tree/build/xnu/checkpoints/native-4k-user-abi/kernel.macho"

# 5) Fetch driver sources Linux (QcomIris trong repos/UniXNU-uke; Ath12kWifi trong tree)
cd ../UniXNU-uke
for script in drivers/QcomIris/tools/fetch-sources.py \
              "$OUT/tree/drivers/Ath12kWifi/tools/fetch-sources.py"; do
  test -f "$script"
  python3 "$script"
done

# 6) Seed display ABI + touch firmware + kernelcache staging
cd ../UniXNU
mkdir -p "$OUT/tree/build/display-analysis"
python3 - <<'PY'
import json, os
from pathlib import Path
p = Path(os.environ['OUT']) / 'tree/build/display-analysis/mobile-graphics-legacy-abi.json'
if not p.exists():
    p.write_text(json.dumps({'runtime_metadata_checkpoint_sha256':
        '3044c2beff552911605994c0dc7aa73182066cbb5aed0b396999ceeb5a96da2b'}) + '\n')
PY
workspace="$OUT/tree"
( cd "$workspace" && python3 scripts/gen-touch-firmware.py )
mkdir -p "$workspace/.cache/firmware/kernelcache.macho"
source=$(find out -name 'kernelcache.decompressed' -print -quit)
test -n "$source"
cp "$source" "$workspace/.cache/firmware/kernelcache.macho/kernelcache.release.ipad7.decompressed"
cp "$source" "$workspace/.cache/firmware/kernelcache.macho/kernelcache.release.mac17j.decompressed"

# 7) Target kernel
./unixnu defconfig uke_macos27_defconfig -D ../UniXNU-uke
./unixnu status
./unixnu build kernel -D ../UniXNU-uke
```

Ghi chú:

- Với profile `ipados`, thay `uke_macos27_defconfig` bằng `uke_ipados27_defconfig`
  và chọn `tools/uke.sh board ipados`; bước seed/stage dùng cùng đường dẫn output.
- iPadOS 27 dùng `patches/xnu-12377/uke-upstream-boot-arg-aliases-ipados.patch`,
  `configs/bootstrap_defconfig` tắt archives/native timer/PAN/CS hash cache, và bật
  lại `uke-iris-kernel-segments.patch` + `uke-bootstrap-tables-segment.patch` để
  khai báo `__UNIXNU_EXEC` r-x, `__UNIXNU_RO` r--, `__UNIXNU_RW` rw- và đặt
  `bootstrap_pagetables` vào `__UNIXNU_RW` (prelink nhận segment native hợp lệ,
  không còn `Invalid native driver segment __UNIXNU_EXEC`).
- Archive cuối `build-fileset-reference-27.py` tự build comparison kernel
  DEVELOPMENT non-LTO từ source đã patch trên Linux vào
  `build/xnu/fileset-reference/mach.release.bcm2837.unstripped.noctf`, thay cho
  artifact Apple-clang RELEASE/LTO cũ (không có sẵn trên runner). Core đã chốt
  `scripts/policies/ipados-27.0.1-24A446/prelink-regression.json` theo baseline
  Linux này: 747 missing sites/46 owner và 3856 stubbed sites/51 owner (prelink
  báo 2799 hàm bị stub), vẫn giữ 2 required original branches và checksum
  kernelcache. Vì thiếu Apple LTO, số unresolved lớn hơn baseline Apple-clang cũ;
  kernel là ứng viên `--allow-missing`, chưa qualify runtime. Khi đổi source,
  patch hoặc flag của reference/native phải sinh lại baseline có chủ đích.
- Khi thiếu input private, builder dùng fallback thay vì fail link: GPU Adreno
  (`gen71100_{gmu.bin,sqe.fw,zap.mbn}`) dùng weak empty defaults; VPU/Iris
  (`uke-video-4.0.4/vpu30_2v.mbn`) bỏ Iris, link no-op `uke_video_probe`;
  keyboard devauth TA (`devauth.mdt`) dùng symbol rỗng; WN8030 RAM image,
  touch firmware, FS19xx audio preset lần lượt dùng controller-only, 0-byte,
  Stage-1 readiness fallback. Khi có firmware, driver thật được compile; artifact
  CI hiện tại là bản fallback, cần kiểm chứng lại runtime trên phần cứng.
- `drivers/Ath12kWifi/deps` có thể fetch sẵn bằng
  `python3 drivers/Ath12kWifi/tools/fetch-sources.py` (hoặc `--check` để kiểm tra
  offline). Trên fork hiện tại, fetch mới cho Ath12kWifi đã được đo ~48 giây; script
  tự checkout đúng commit pin cho cả FreeBSD/wpa_supplicant.
- `QcomIris` cần `drivers/QcomIris/tools/fetch-sources.py` (4 file Linux media).
- Nếu thiếu firmware video Iris (`tree/.cache/firmware/uke-video-4.0.4/vpu30_2v.mbn`),
  `build-macos27-legacy-display.py` tự link stub no-op `uke_video_probe` để kernel
  link không bị thiếu symbol; khi có firmware, probe Iris thật được compile.

## 5. Kết quả đo local

- Toolchain `/opt/unixnu-linux`: ~179 MB; `setup-toolchain.py --check` pass.
- `tools/linux-runner.sh check` pass (clang, ld64, mig, iig, lzfse, shim
  `/usr/bin/xcrun|plutil|codesign`).
- Bootstrap macOS (`macos-27.3-uke/bootstrap/kernel/kernel.macho`) build thành công:
  `sha256 = 7437892b70326cc33e33f77bf85b8316d860d4e2b02fd0c0f1757f36e78ded47`.
- Bootstrap iPadOS (`ipados-27.0.1-24A446/bootstrap/kernel/kernel.macho`) build
  thành công: 22,203,544 B,
  `sha256 = d76c39c965c9a0eea56d015122589ba57ce79844e2554aa0a5360ed15dcc6522`.
- Target macOS `uke_macos27` (`kernel/kernel.macho`): `sha256 = c607ec5f3238b25253fb42ed28c64bf4f432b2dc30569daa28e8546c55f71980`
  (lần build thành công local, xem log `out/uke/macos-27.3-uke/uke_macos27/logs/`).
- Target iPadOS `uke_ipados27` (`kernel/kernel.macho`): 97,730,560 B,
  `sha256 = e47429781f69d9276781f1a1fe959a07dc110886bcf27dd7372ecf4ff1384242`
  (full `build kernel` local pass, policy hồi quy pass; log tại
  `out/uke/ipados-27.0.1-24A446/uke_ipados27/logs/`).
- Sau đợt sync 2026-12-28 (core `64e762d2`, firmware lấy từ ROM Global OS3.0.305.0.WOZMIXM
  trong `.cache/firmware`, chưa chạy trên máy):
  - macOS `uke_macos27`: 146,587,648 B,
    `sha256 = caf36c6fc8bffda5136e8978dd739e719411ea042c6f7bb763e6c9e957fc61f5`.
  - iPadOS `uke_ipados27`: 100,450,304 B,
    `sha256 = 6b284b17b3978b081dfa71a363c2edf704d38082780af5d6f7ddee93a71f3a91`;
    missing 747, stubbed 3856, bằng bản trước sync.
  - iPadOS thêm `uke-iauth.patch` và UFS 8 hàng đợi: 100,466,688 B,
    `sha256 = e41d9dc835e121c0b9b6f6ff0b21b4810c3f4f351a002db739c6587fd534ed61`.
  - iPadOS thêm root dual-boot (`unixnu` ưu tiên, `userdata` fallback) và bật
    `sheng-gpu-metal=2`: 100,466,688 B,
    `sha256 = 4f44b15f6e057100739280329fee89027d1811c03c89d643628c90cf7141b623`.
- `tools/uke.sh check` và `python3 scripts/porting-record.py check --device .` pass.

## 6. GitHub Actions

Workflow `.github/workflows/allinone.yml`:

- `validate` (Ubuntu): kiểm tra syntax shell của `scripts/use-board.sh`, `tools/uke.sh`,
  `tools/linux-runner.sh`; board/defconfig TOML; `tools/uke.sh check`.
- `kernel` (`runs-on: ubuntu-latest`, timeout 240 phút, matrix fail-fast false):
  - `ipados` → `boards/ipados/board.toml` + `uke_ipados27_defconfig`
  - `macos` → `boards/macos/board.toml` + `uke_macos27_defconfig`
- Cache:
  - toolchain `unixnu-linux-toolchain-<hash(UniXNU/scripts/linux/**)>`
  - build tree `out/` + `.cache/` với key gồm `CACHE_SCHEMA`, profile, sha core
    `RuriMeiko/UniXNU@ruri/allinone`, và hash các file board/feeds/config/scripts/
    patches/package/drivers/kits của device repo.
- Artifact: `ipados-kernel` và `macos-kernel`, gồm `kernel.macho`,
  `kernel.macho.sha256`, `kernel.json` (nếu có), và `logs/`.
- Lượt chạy xác nhận `52238243703` (device `651c7b9`, core `b3099286`): cả ba job
  `validate`, `kernel (macos)`, `kernel (ipados)` đều success; toolchain cache
  được hit. Artifact CI: `ipados-kernel` 97,714,176 B,
  `sha256 = 0a3fcc320f64f2af3913c0de37b51ff24fcfbd31e01e6c82c03c4a216407569c`;
  `macos-kernel` 143,802,368 B,
  `sha256 = d0bb4057e84b8336975781ef57402dbb7024581a17c2201a98d56ecfeaef39a6`.
  Hash artifact CI khác hash build local ở §5 (cùng policy counts iPadOS
  747/3856, khác 16 KiB padding/layout giữa build tree runner và local); ghi
  riêng để đối chiếu khi tải artifact.
- Không cần secret cho bước kernel: Apple references/IPSW tải công khai qua `./unixnu`.
  Lần chạy đầu chưa có cache toolchain sẽ mất ~30–40 phút để build LLVM/cctools; các
  lần sau nhanh hơn nhờ cache.

## 7. Giới hạn & lưu ý

- `--skip-setup` và `seed-data-grow` cần `hdiutil`/macOS; một số bước package/payload
  (DMG/seed/trust bundle) có thể vẫn cần chạy trên macOS.
- Không commit IPSW, `kernelcache`, trust cache, Data seed, `unique_chip_id`, firmware
  Apple/Qualcomm, `hashes.bin` hay `local.toml`; chỉ commit signed header policy (9
  file mỗi thư mục `26C5035r` và `macos-27.3-uke`, và 6 file policy iPadOS 27 dưới
  `scripts/policies/ipados-27.0.1-24A446/{OS,SystemOS}`).
- File policy iPadOS 27 được ký bằng owner anchor host mới (`host_only=true`,
  `boot_root_authenticated=false`) để Linux preflight/build chạy không cần khóa
  owner; đây không phải owner key gốc cho hardware authentication. Khi có input
  owner gốc, thay cả bộ 3 file policy (`manifest.header.bin`, `trusted-key.bin`,
  `verification.json`) của từng volume.
- `prelink-regression.json` của iPadOS 27 là baseline Linux reference DEVELOPMENT:
  cập nhật có chủ đích khi đổi source/patch/flag; không nới policy thủ công để né
  lỗi prelink, và không coi `--allow-missing` pass là đã qualify runtime.
- `setup-toolchain.py` cài shim toàn cục `/usr/bin/{xcrun,plutil,codesign}` (cần
  sudo); nếu runner/container không cho ghi `/usr/bin`, cần tự thêm shim vào `PATH`
  hoặc dùng prefix/overlay phù hợp.
- Cache toolchain theo hash `UniXNU/scripts/linux/**`: khi sửa patch/script toolchain
  trong core, CI sẽ build lại toolchain; sửa patch/kernel device chỉ làm mới cache
  build tree (và invalidate phần tương ứng khi build).
- Một số driver/deps là input local hoặc fetch động (`QcomIris`, `Ath12kWifi`);
  workflow có bước fetch trước khi build archive; nếu thêm driver mới cần cập nhật
  bước `Fetch locked Linux driver sources` và cache/private inputs tương ứng.
