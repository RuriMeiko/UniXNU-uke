# iPadOS 27.0.1 — Kế hoạch chuyển sang 16 KiB page (M3)

> **Phạm vi:** nhánh `ruri/ipados-16k`, worktree `worktrees/ipados-16k` (base `8b80003`),
> đối tượng `boards/ipados/board.toml` + `configs/uke_ipados27_defconfig` + `patches/xnu*` +
> `scripts/` / `feeds.toml` của profile iPadOS. Tài liệu chỉ là kế hoạch triển khai M3;
> mọi thay đổi mã nguồn nên làm trên nhánh thử nghiệm riêng, từng commit nhỏ, giữ nhánh
> tài liệu sạch.
>
> **Mục tiêu M3** (`docs/allinone/PLAN.md:173-178`): iPadOS 27.0.1 chạy ổn định với
> `hw.pagesize = 16384`, bỏ các giả định/hack 4 KiB (đặc biệt WeChat trampoline), không
> regression WeChat/Flutter và giữ fallback 4 KiB.

## 0. Tóm tắt điều hành

- **Hiện trạng:** iPadOS đang là **4 KiB** trên cả ba lớp: profile arm64e mặc định
  `page_size = 4096`, `boards/ipados/board.toml` không có `[arch] page_size`, và
  `configs/uke_ipados27_defconfig` không bật `CONFIG_XNU_ARM64_16K_PAGES`.
  `pagesize = 4096` ở `boards/ipados/board.toml:408` chỉ là page size của **header Android
  boot image**, không phải granule của CPU.
- **Đối chuẩn đã chạy thật:** macOS 27.3 trên cùng máy đã chạy native 16 KiB
  (`hw.pagesize = 16384`, `TG0=2`, `TG1=1`, `T0SZ=T1SZ=17`, stack 32 KiB) trong
  `repos/UniXNU-uke-macOS` (`README.md:3,16`). Các thành phần dùng chung (core
  `arm64-bcm2837-16k-option`, XnuPrelink, cách chọn page size, hybrid 16 KiB CPU + 4 KiB
  GPU SMMU) đã có sẵn; phần iPadOS cần làm là **nối đúng cấu hình, dọn patch 4 KiB, đồng bộ
  feed/driver và kiểm chứng userland/root/Data trên 24A446**.
- **Bắt buộc P0:** bật 16 KiB ở board/config; đồng bộ patch series XNU (stack, T0SZ/T1SZ,
  checkpoint/zone VA, dyld/CS); rebuild fileset reference có define 16 KiB; đưa DarwinBoot
  sang block 32 MiB; đánh bóng/tăng feed Adreno740, ShengUfs, GopFramebuffer, XnuPrelink;
  bỏ/viết lại WeChat trampoline 4 KiB và các test/script đang hard-code 4 KiB;
  kiểm tra lại root policy/Data seed/userdata (APFS vẫn 4 KiB).
- **Fallback:** giữ nguyên baseline 4 KiB trên `ruri/allinone` / tag, sao lưu `boot_a`,
  `vendor_boot_a` và Data seed trước khi thử; nếu 16 KiB hồi quy, flash lại cặp 4 KiB và
  dùng lại userdata cũ (không wipe) nhờ cùng Data volume UUID.

## 1. Hiện trạng: vì sao iPadOS đang là 4 KiB

| Hạng mục | Bằng chứng hiện tại | Hệ quả |
|---|---|---|
| Profile arch arm64e | `repos/UniXNU/profiles/arch/arm64e/profile.toml:3` — `page_size = 4096` | Nếu board/config không override, mặc định vẫn 4 KiB. |
| Board iPadOS | `boards/ipados/board.toml:18` chỉ có `os_profile = "ipados-27.0.1-24A446"`; không có mục `[arch]` trong toàn file | `active_page_size()` không thấy `page_size` từ board; cần thêm `[arch] page_size = 16384`. |
| Defconfig iPadOS | `configs/uke_ipados27_defconfig:1-36` không có `CONFIG_XNU_ARM64_16K_PAGES`, không có `CONFIG_XNU_NATIVE_CS_HASH_CACHE` | Kernel build không bật `__ARM_16K_PG__`; xem thêm bẫy CS hash ở §3.1. |
| Cách core chọn page size | `repos/UniXNU/scripts/unixnu/config.py:119-143`: ưu tiên `CONFIG_XNU_ARM64_16K_PAGES` trong config, rồi `[arch] page_size`, else 4096 | Phải đặt **cả** defconfig và `[arch]` để board/config/tool không lệch nhau. |
| `pagesize = 4096` trong board | `boards/ipados/board.toml:403-408` (`[bootimg.image] header_version=4`, `pagesize=4096`) | Đây là page size của boot image v4 header; giữ nguyên khi chuyển CPU lên 16 KiB. Không sửa thành 16384. |
| Hack WeChat 4 KiB | `boards/ipados/board.toml:252-256`: comment nói WeChat 8.0.80.34 dùng `vm_page_size` 4 KiB; 2 fixup `WeChat,160b0000,...` và `WeChat,160b0010,...` | Phải bỏ hoặc tính lại theo 16 KiB; giữ fixup cũ sẽ sai byte guard trên IPA/trình cài đặt. |
| `board.toml` active hiện tại | `cmp` với snapshot cho thấy `board.toml` đang giống `boards/macos/board.toml` (không phải `boards/ipados`) | Trước khi build M3 phải chọn lại board (`tools/uke.sh board ipados`), rồi `tools/uke.sh check` xác nhận active = ipados. |
| Prelink reference | `scripts/build-fileset-reference-27.py:68-86` không thêm `-DXNU_ARM64_16K_PAGES=1` vào `CFLAGS_EXTRA`; cache stamp ở `:25-56` chỉ hash patch list, không hash flags | Nếu không sửa, reference kernel vẫn là 4 KiB trong khi kernel chính 16 KiB → prelink lệch symbol/segment. |
| DarwinBoot trong feed | `feeds.toml:76-79` pin `Allenwdk/DarwinBoot@aa7ac178...`; `boards/ipados/board.toml:187-207` chỉ gắn `Resources/MuPatches/Gic-Spurious.patch` | Chưa có thay đổi block 32 MiB cho 16 KiB; cần patch/feed mới. |
| Stack iPadOS | `patches/xnu-12377/zzzz-sheng-ipados27-bringup.patch:1550-1559` dùng `roundup_pow2(kernel_stack_size + ptoa(3)) - 1`; `patches/xnu-12377/native-4k-stack-shift.patch:22-31` lặp lại logic 4 KiB; `package/BootWatchdogPolicy.c:57-65` chỉ truyền `kernel_stack_pages=2` **bên trong nhánh `XNU_TARGET_OS_OSX`** | iPadOS 16 KiB cần stack 32 KiB (`kernel_stack_pages=2`) và nhánh alignment riêng cho 16 KiB; không có arg này trên iPadOS thì stack có thể chỉ 16 KiB. |
| Check/script 4 KiB | `scripts/check-wechat-trampoline.py:2,20-21,88-97,122-139,155,206-227` (`PAGE=0x1000`, allocator `2*PAGE`, remap `PAGE`); nhiều `scripts/check-*.py` đòi `TCR_EL1 == 0x22a51a251a`, `_PAGE_SHIFT_CONST = 12`, `_page_size = 4096` (ví dụ `scripts/check-original-sandbox-iokit.py:45`) | Check host sẽ fail hoặc kiểm tra sai register trên 16 KiB; phải parameterize theo board/page size. |

### 1.1. Cách cấu hình đi vào kernel (để không sửa nhầm chỗ)

1. `tools/uke.sh board ipados` chỉ copy snapshot `boards/ipados/board.toml` → `board.toml`.
2. `configs/uke_ipados27_defconfig` + fragment `profiles/os/ipados-27.0.1-24A446/configs/ipados.config`
   + `arch:configs/common.config` được resolve thành config kernel.
3. Core `scripts/unixnu/kernel.py:15-35` chuyển `CONFIG_XNU_*` thành biến môi trường
   `XNU_*`; `scripts/build-xnu-4k-baseline.sh:271-303` truyền
   `-DXNU_ARM64_16K_PAGES=1` và dùng stamp `.page-size-mode` để dọn object dir khi đổi mode.
4. `scripts/unixnu/kernel.py:416-417` thêm `--page-size` (lấy từ `active_page_size`) khi gọi
   XnuPrelink; `scripts/build-fileset-reference-27.py` là script riêng của Uke, phải tự
   truyền define 16 KiB (xem §3.3).

## 2. Đối chiếu với macOS 16 KiB (nguồn tham chiếu)

### 2.1. Board/config và hình học trang

| Khía cạnh | macOS 16 KiB (đã chạy máy) | iPadOS hiện tại | Việc cần làm cho iPadOS |
|---|---|---|---|
| Board `[arch]` | `boards/macos/board.toml:16-17`: `[arch] page_size = 16384` | Không có `[arch]` | Thêm `[arch] page_size = 16384` |
| Defconfig | `configs/uke_macos27_defconfig:3-6`: `CONFIG_XNU_ARM64_16K_PAGES=y`, comment nói GPU SMMU vẫn 4 KiB qua `ArmSmmu4K`; `configs/uke-macos_defconfig:107-108`: thêm `CONFIG_XNU_NATIVE_CS_HASH_CACHE=n` | `configs/uke_ipados27_defconfig:1-36` thiếu cả hai | Thêm `CONFIG_XNU_ARM64_16K_PAGES=y`, `CONFIG_XNU_NATIVE_CS_HASH_CACHE=n` (lý do CS hash ở §3.1) |
| Patch 16 KiB dùng chung | Core `repos/UniXNU/profiles/arch/arm64e/patches/xnu/series:77` dẫn `patches/xnu-12377/arm64-bcm2837-16k-option.patch`; patch bật `__ARM_16K_PG__`, `HAS_ARM_INDEPENDENT_TNSZ`, `__ARM64_PMAP_KERN_SUBPAGE_L1__`, `ARM_PARAMETERIZED_PMAP`, sửa `start.s`/`pmap.c`; macOS README `:16` ghi nhận `TG0=2/TG1=1/T0SZ=T1SZ=17` | Core đã có patch, nhưng iPadOS chưa bật config nên nhánh 16 KiB chưa được compile | Chỉ bật bằng config; **không** áp thêm bản `uke-enable-16k-pg.patch` vô điều kiện của macOS nếu đã dùng patch core (tránh define trùng/xung đột) |
| Stack | macOS `patches/exp-16k/uke-enable-16k-pg.patch:6-9,31-44`: với `__ARM_16K_PG__`, `stack_addr_mask = roundup_pow2(kernel_stack_size) - 1`; README `:16` xác nhận stack 32 KiB | iPadOS `zzzz-sheng-ipados27-bringup.patch:1559` vẫn cộng `ptoa(3)`; `BootWatchdogPolicy.c:62` chỉ có `kernel_stack_pages=2` cho macOS | Xem §3.2: dùng nhánh 16 KiB, thêm `kernel_stack_pages=2` cho iPadOS, kiểm tra `CHECK_KERNEL_STACK`/`sleh_invalid_stack` |
| Root/Data | macOS board có `[root]`, `packed_data_ramdisk`, Data seed; dùng cùng cơ chế owner trust/root policies/userdata | iPadOS `boards/ipados/board.toml:240-242,395-398`; `configs/uke_ipados27_defconfig:21-36` | Không re-sign APFS/root chỉ vì 16 KiB; kiểm tra lại policy header/table và Data seed (§3.5) |
| GPU SMMU | Hybrid 16 KiB CPU + 4 KiB GPU SMMU (`uke_macos27_defconfig:3-6`); driver Adreno tham chiếu có `NativeAdrenoCpuPageBytes() { return PAGE_SIZE; }` và nhận cả `native4k`/`native16k` (`repos/UniXNU-uke-macOS/drivers/Adreno740/NativeAdrenoCpu.cpp:67-81`) | Feed iPadOS pin bản Adreno735 cũ `7e2d8cfa...` (`feeds.toml:20-24`), chưa có local `drivers/Adreno740` | Đồng bộ/tăng feed Adreno740 lên bản có 16K support hoặc backport patch `adreno740-16k-to-4x4k.patch`; giữ SMMU 4 KiB |
| DarwinBoot | `repos/UniXNU-uke-macOS/patches/exp-16k/darwinboot-32mb-block.patch:5-16`: đổi `BLOCK_SIZE` từ `SIZE_2MB` → `SIZE_32MB` vì `Kernel.Base = 0xfffffff007004000` và 16 KiB XNU yêu cầu `Address % 32 MiB == Kernel.Base % 32 MiB`; README `:51,212` dùng `TongHuaQWQ/DarwinBoot` nhánh `r16-uke` | Chưa có patch/feed 32 MiB; `feeds.toml:76-79` vẫn `Allenwdk/DarwinBoot@aa7ac178...` | Áp patch `darwinboot-32mb-block.patch` (hoặc feed `r16-uke`) rồi rebuild UEFI/boot.img; xem §3.3 |
| Prelink/reference | Core `docs/drivers/xnu-prelink.md:9` nói XnuPrelink hỗ trợ cả hybrid 16 KiB và 4 KiB | `build-fileset-reference-27.py` chưa có define 16 KiB; XnuPrelink pin cũ `1cf697...` (`feeds.toml:88-91`) | Thêm define + xóa cache reference; kiểm tra/xem lại pin XnuPrelink |
| CodeDirectory/icon | macOS README `:104` vẫn ký native addon bằng 4 KiB CodeDirectory và trust cache riêng; icon cache iPadOS cũng ký detached 4 KiB | `scripts/build-icon-service-cache.py:97-147` hard-code hash page 4 KiB; các script `--pagesize 4096` | Giữ 4 KiB signing nếu kernel/userland chấp nhận; audit/kiểm chứng trên máy, chỉ đổi khi có lỗi xác thực |

### 2.2. Các patch `exp-16k` của macOS: dùng gì, bỏ gì

Danh sách trong `repos/UniXNU-uke-macOS/patches/exp-16k/`:

- **Cần tham chiếu/port cho iPadOS:**
  - `uke-enable-16k-pg.patch`: logic stack 16 KiB, define `__ARM_16K_PG__`; lưu ý
    core `arm64-bcm2837-16k-option.patch` đã làm việc bật 16 KiB có điều kiện, nên chỉ
    lấy phần stack/khác biệt chưa có, không define trùng.
  - `darwinboot-32mb-block.patch`: bắt buộc cho 16 KiB.
  - `adreno740-16k-to-4x4k.patch`: tham chiếu cho driver GPU; iPadOS có thể sync feed
    thay vì tự viết.
  - `cshash-timebase-fixup-revalidation.patch`: chỉ cần xem xét nếu bật
    `timebase-user=1` với scale 5/4; comment `:5-9` nói trên 16 KiB, `/usr/lib/dyld`
    page 16 KiB chứa routine bị patch in-place nên các process sau fail `EBADEXEC` nếu
    không revalidate.
  - `arm64-commpage-crypto-from-isar0.patch`, `arm64-user-ssbs-default.patch`,
    `arm64-connectivity-tg-isolation.patch`: cải thiện hiệu năng/crypto, không phải điều
    kiện đúng đắn của page size; để sau khi 16 KiB boot ổn định.
- **Không bê nguyên cho iPadOS:** `macos-jetsam-swap-policy.patch`,
  `macos-swapin-io-priority.patch` (chính sách macOS/`XNU_TARGET_OS_OSX`),
  `aksstate-pr4-code.patch` (phần AKS của macOS), `uke-gunyah-16k-host.patch` (chỉ cần
  nếu bật Gunyah host/VMM trên iPadOS).
- **Không dùng để thay 16 KiB thật:** `uke-vm-align-16k.patch` là opt-in
  `vm-align-16k=1` cho kernel 4 KiB (mô phỏng alignment 16 KiB); chỉ dùng làm so sánh
  hoặc fallback, không phải mục tiêu M3.

## 3. Thay đổi bắt buộc cho iPadOS

### 3.1. Board + defconfig (P0)

1. `boards/ipados/board.toml`:
   - Thêm ngay sau `[board]`:
     ```toml
     [arch]
     page_size = 16384
     ```
     (cùng vị trí/ý nghĩa với `boards/macos/board.toml:16-17`).
   - Bỏ hai fixup WeChat 4 KiB ở dòng 252-256 (hoặc thay bằng fixup tính lại cho 16 KiB
     sau khi trace thực tế trên máy; xem §3.6).
   - Đổi tiêu đề payload dòng 233 `"uke first boot: source 4K XNU to console"` thành
     16K (chỉ là metadata hiển thị, nhưng dễ gây nhầm khi đọc log/verify).
   - Thêm `kernel_stack_pages=2` cho nhánh iPadOS: hiện `package/BootWatchdogPolicy.c:57-65`
     chỉ đưa `kernel_stack_pages=2` vào `PE_builtin_boot_args` khi
     `XNU_TARGET_OS_OSX`, còn nhánh iPadOS (`#else`) không có. Cách an toàn là thêm
     vào `kernel_args` của board hoặc thêm vào nhánh `#else` của
     `BootWatchdogPolicy.c` (nếu sửa package, phải kiểm tra giới hạn 1000 byte boot args
     và test host liên quan).
   - Giữ `[bootimg.image] pagesize = 4096` (dòng 408); đó là header Android, không phải
     CPU page size.
2. `configs/uke_ipados27_defconfig`:
   - Thêm `CONFIG_XNU_ARM64_16K_PAGES=y`.
   - Thêm `CONFIG_XNU_NATIVE_CS_HASH_CACHE=n`.
   - **Bẫy profile fragment:** `repos/UniXNU/profiles/os/ipados-27.0.1-24A446/configs/ipados.config`
     có `CONFIG_XNU_NATIVE_CS_HASH_CACHE=y` và `CONFIG_XNU_CRYPTO_BOOTSTRAP="prelinked"`,
     trong khi defconfig iPadOS đang đặt `CONFIG_XNU_CRYPTO_BOOTSTRAP="source"`
     (`configs/uke_ipados27_defconfig:8`). Với 16 KiB, `kernel.py:25-35` mặc định đặt
     `XNU_NATIVE_CS_HASH_CACHE=0` **chỉ khi** device defconfig không override; vì vậy
     muốn chắc chắn `n` (giống `configs/uke-macos_defconfig:107-108`) thì phải ghi
     tường minh trong defconfig và kiểm tra config cuối cùng sau khi resolve fragment.
     Giữ `CONFIG_XNU_CRYPTO_BOOTSTRAP="source"` cho luồng owner-source-storage trừ khi có
     lý do đổi; ghi lại config resolved để đối chiếu.
3. Trước khi build: chạy `tools/uke.sh board ipados`, sau đó `tools/uke.sh check` để chắc
   `board.toml` active = ipados và TOML/config hợp lệ. (Hiện `board.toml` active đang là
   snapshot macOS; thao tác này sẽ đổi file `board.toml`, nên làm trên nhánh thử nghiệm.)

### 3.2. XNU: patch series, hình học trang, stack, checkpoint (P0)

1. **Bật 16 KiB bằng patch core:** core arch profile đã có
   `patches/xnu-12377/arm64-bcm2837-16k-option.patch` trong series
   (`repos/UniXNU/profiles/arch/arm64e/patches/xnu/series:77`). Chỉ cần
   `CONFIG_XNU_ARM64_16K_PAGES=y`; kiểm tra log build có `-DXNU_ARM64_16K_PAGES=1`,
   `__ARM_16K_PG__=1`, `ARM_PGSHIFT=14`, `ARM_PGBYTES=16384`, `T0SZ_BOOT=T1SZ_BOOT=17`,
   `TG0=2/TG1=1` (comment trong `patches/exp-16k/uke-enable-16k-pg.patch:6-9`).
   Không áp thêm một patch define `__ARM_16K_PG__` vô điều kiện thứ hai.
2. **Stack 16 KiB:** `patches/xnu-12377/zzzz-sheng-ipados27-bringup.patch:1550-1559`
   và `patches/xnu-12377/native-4k-stack-shift.patch:22-31` đều đang dùng
   `roundup_pow2(kernel_stack_size + ptoa(3)) - 1` (logic 4 KiB). Cần:
   - Dùng nhánh `#if defined(__ARM_16K_PG__) && __ARM_16K_PG__` →
     `stack_addr_mask = roundup_pow2(kernel_stack_size) - 1` (như
     `uke-enable-16k-pg.patch:31-44`), giữ nhánh 4 KiB nguyên vẹn;
   - Tránh hai patch cùng sửa cùng đoạn `stack.c` (một patch có thể bị skip/series
     conflict); gộp hoặc gate `native-4k-stack-shift.patch` để chỉ áp cho 4 KiB;
   - Đảm bảo `kernel_stack_pages=2` có hiệu lực cho iPadOS để stack = 2 × 16 KiB = 32 KiB;
   - Audit `CHECK_KERNEL_STACK` / `sleh_invalid_stack` và hằng `KERNEL_STACK_SIZE` trong
     `locore.s` / khai báo kernel: phải khớp runtime `kernel_stack_size` 32 KiB, tránh
     báo lỗi stack sai khi data abort (đây là cảnh báo đã ghi cho board khác trong core
     docs; kiểm tra bằng build + test panic/stack).
3. **T0SZ/T1SZ, 47-bit user VA và các nhánh `!__ARM_16K_PG__`:**
   - Trong `zzzz-sheng-ipados27-bringup.patch` (~dòng 1207-1236) có gate
     `#if defined(BCM2837) && !defined(__ARM_16K_PG__) && defined(__arm64e__)` cho
     `T0SZ_USER 17ULL`, `TCR_EL1_4KB/16KB`, `TCR_EL1_KVA_ENTRY`; với 16 KiB phải đi nhánh
     16 KiB (`TG0=2`, `TG1=1`, `T0SZ=T1SZ=17`), không rơi vào hằng 4 KiB.
   - `patches/xnu/zzzzzzzzzzzzzzzzzzzzzz-uke-macos27-userland.patch` đang mô tả userland
     4 KiB: 47-bit T0SZ_USER=17, chèn 16 KiB dyld chained-fixup trên nền 4 KiB, stack guard
     4 KiB (`patches/xnu/series:215-220`). Trên 16 KiB tự nhiên, phần “16 KiB dyld on 4K”
     không còn là workaround bắt buộc; kiểm tra để không double-assemble/không sai
     `T0SZ_USER` (47-bit user VA vẫn cần cho xzone malloc 455-512 GiB và arm64e PAC).
4. **Các assert/giả định 4 KiB cứng:**
   - `patches/xnu-12377/uke-vm-init-checkpoints.patch:235` assert
     `ARM_PGBYTES == 4096 && (T1SZ_BOOT == 25 || T1SZ_BOOT == 26)`. Patch này đang tạm
     skipped trong `patches/xnu-12377/series:41-42`; nếu bật lại phải chấp nhận cả hình
     học 16 KiB (hoặc tách assert theo `#if __ARM_16K_PG__`).
   - `patches/xnu-12377/uke-zone-map-va-budget.patch` gate `!__ARM_16K_PG__` và đang
     skipped (`series:201`); đối chiếu `macos-4k-zone-va-budget.patch` của macOS trước
     khi dùng.
   - `patches/xnu-12377/series:1-5` mô tả thiết kế sheng gốc (T0SZ_USER=17…); cập nhật
     comment/geometry để không gây hiểu nhầm rằng 16 KiB cần `TCR_EL1_KVA_ENTRY` 4 KiB.
   - Các chỗ khác trong patch iPadOS dùng `4096`, `0x1000`, `ptoa(...)` cho page walk
     (xem `uke-vm-init-checkpoints.patch:257,277,290-294`) phải chuyển sang `PAGE_SIZE`/
     `ARM_PGBYTES`/`page_shift` nếu bật lại.
5. **Dyld/code signing:**
   - `patches/xnu-12377/sheng-tmp-dyld-initial-page-workaround.patch` đang là workaround
     tạm (series `patches/xnu/series:287-289`) cho page đầu dyld offset `0x120000` của
     uniXNU-sheng; kiểm tra xem còn cần trên 16 KiB + 24A446 hay không, và không giữ nó
     như một “đặc quyền” làm che lỗi alignment thật.
   - Nếu dùng `timebase-user=1` (macOS branch có trong BootWatchdogPolicy) thì port/
     kiểm tra `cshash-timebase-fixup-revalidation.patch`; nếu không dùng thì ghi lý do.
   - `CONFIG_XNU_NATIVE_CS_HASH_CACHE=n` để 16 KiB dùng hash trực tiếp 16 KiB thay vì
     cache hash 4 KiB suy diễn; kiểm tra log/check chứng minh không bật nhầm từ fragment.
6. **Biên dịch/prelink segment:** theo ghi chú core cho iPadOS 27 16 KiB, cân nhắc
   `-Os` nếu `__TEXT_EXEC`/segment layout vượt ngân sách prelink; trước tiên đo bằng
   reference/`prelink` plan. `scripts/build-native-legacy-display-27.py` hiện compile với
   flag lấy từ recipe (`compile_cpp`/`compile_c`, dòng ~314-370) và chưa thấy `-Os` tường
   minh; rà lại khi prelink báo thiếu chỗ, không đổi flag khi chưa có số đo.
7. **Kiểm tra patch:** chạy `scripts/check-xnu-patch-set.sh` (cần `UNIXNU_CORE` trỏ
   `../UniXNU` hoặc đường dẫn core tương ứng) để verify toàn bộ series áp sạch lên
   revision XNU đã pin; thêm bước này vào gate trước khi build kernel.

### 3.3. Prelink, fileset reference và DarwinBoot (P0)

1. **Fileset reference 16 KiB:**
   - `scripts/build-fileset-reference-27.py:68-86` phải thêm
     `-DXNU_ARM64_16K_PAGES=1` vào `CFLAGS_EXTRA` (và đảm bảo `SFLAGS`/assembly nhận
     define tương đương như MakeInc.def của patch core; nếu không, `start.s` vẫn 4 KiB
     trong khi C là 16 KiB).
   - Cache ở `:25-56` chỉ dựa vào patch list signature, **không** dựa vào flags: phải
     thêm page-size (hoặc flag) vào signature hoặc xóa
     `build/xnu/fileset-reference/{source,DEVELOPMENT_ARM64_BCM2837,sym,dst}` trước khi
     rebuild, nếu không sẽ dùng lại reference 4 KiB đã build.
   - Cập nhật `boards/ipados/board.toml:185` nếu hash/tên file reference đổi; giữ
     `--fileset-reference ... --allow-missing` như cũ.
2. **XnuPrelink:** core `docs/drivers/xnu-prelink.md:9` xác nhận hỗ trợ 16 KiB hybrid;
   `scripts/unixnu/kernel.py:416-417` tự truyền `--page-size 16384` từ board/config.
   Tuy nhiên feed iPadOS đang pin `Allenwdk/XnuPrelink@1cf697a...` (`feeds.toml:88-91`);
   phải kiểm tra pin này có xử lý page size 16384 (không chỉ nhận tham số) hay cần bump
   lên bản tương ứng của macOS/core. Không đổi XnuPrelink một cách mù quáng vì prelink
   roots và policy của 24A446 vẫn phải khớp.
3. **DarwinBoot 32 MiB:**
   - Áp `repos/UniXNU-uke-macOS/patches/exp-16k/darwinboot-32mb-block.patch` cho
     `drivers/DarwinBoot` (đổi `BLOCK_SIZE` `SIZE_2MB` → `SIZE_32MB`), hoặc bump feed
     `feeds.toml:76-79` lên DarwinBoot có alignment 32 MiB (macOS README `:51,212` dùng
     `TongHuaQWQ/DarwinBoot` `r16-uke`). Nếu bump feed, ghi revision và kiểm tra diff
     với pin cũ; nếu patch cục bộ, thêm patch vào `[firmware] patches` hoặc cơ chế patch
     tương ứng của board.
   - Kiểm tra lý do hình học: `Kernel.Base = 0xfffffff007004000`; 16 KiB XNU yêu cầu
     `Address % 32 MiB == Kernel.Base % 32 MiB`
     (`darwinboot-32mb-block.patch:5-6`), 4 KiB dùng 2 MiB. Đây là điều kiện cứng của
     kernel, không thay bằng cách chỉnh boot args.
   - Rebuild UEFI firmware + `boot.img`; build lại **cặp** `boot` + `vendor_boot` và
     flash cùng slot. Kiểm tra lại kích thước: `boards/ipados/board.toml:225-227` ghi
     kernel fileset 24A446 ~91 MiB, partition `vendor_boot` 96 MiB, payload `size_mib=160`
     (FAT/compressed runtime), nên phải kiểm tra boot/vendor_boot sau khi đổi loader.

### 3.4. Driver, feed và DMA/GPU alignment (P0/P1)

1. **Adreno740 / Adreno732:** feed iPadOS `feeds.toml:20-24` đang pin
   `Allenwdk/Adreno735@7e2d8cfa...`; bản tham chiếu macOS đã có
   `NativeAdrenoCpuPageBytes() { return PAGE_SIZE; }`, `kernel_page_bytes=page_size`,
   `native16k` với `TCR` TG0/TG1, cache attribute page shift và BO/mailbox alignment
   (`repos/UniXNU-uke-macOS/drivers/Adreno740/NativeAdrenoCpu.cpp:67-81` +
   `patches/exp-16k/adreno740-16k-to-4x4k.patch`). Phải bump/đồng bộ feed hoặc port patch
   tương ứng; **không** đổi `ArmSmmu4K` sang 16 KiB — SMMU/IOMMU vẫn 4 KiB, chỉ CPU
   mapping là 16 KiB.
2. **GopFramebuffer / display:** feed `feeds.toml:27-31` pin bản cũ
   (`a436a814...`); rà các vòng lặp/giả định 4096 trong đường display/BO/SMMU (kể cả
   `kMaxSlotPages`, `NativeLegacyDisplay` 4K message/page loops) để phân biệt:
   (a) SMMU leaf page 4 KiB — được phép; (b) CPU host page/BO size — phải theo
   `PAGE_SIZE`/`page_size`. Đối chiếu bản macOS mới (`GopFramebuffer@379eaa8` + #30) nếu
   cần; không kéo cả bản 3-layer vào M3 nếu làm tăng rủi ro, nhưng phải chứng minh display
   presentation không giả định 4 KiB host page.
3. **ShengUfs / root storage:** feed `feeds.toml:41-45` pin `UniXNU/ShengUfs@7d6a27c...`;
   macOS README `:20` ghi nhận bản `ShengUfs#21` có “16 KiB `PAGE_SIZE` alignment”
   (đọc 3.22 GB/s). Kiểm tra pin hiện tại đã chứa fix chưa; nếu chưa, bump hoặc backport
   phần align policy buffer/DMA descriptor. Đặc biệt phải kiểm tra buffer root-policy
   (544-byte header/raw table) và read path vì lỗi align ở đây sẽ hỏng mount OS/SystemOS
   ngay cả khi kernel boot được.
4. **Các driver khác:** `Ath12kWifi`, `QcaBluetooth`, `QcomDwc3`, `QcomIris`,
   `RamBlock`, `VirtioMmioBlock`, `AdrenoMetal`, `NativeMetal` và package C/C++:
   audit mọi chỗ dùng `4096`/`0x1000` làm host page hoặc buffer alignment; chuyển sang
   `PAGE_SIZE`/`page_size`/`sysconf` trừ khi đó là chuẩn giao thức/4K SMMU leaf.
   Dùng `git grep -E '4096|0x1000'` theo từng archive đã chọn trong
   `boards/ipados/board.toml:64-...` để lập danh sách kiểm tra.

### 3.5. Root policy, Data seed, userdata và APFS (P0 kiểm chứng, chưa chắc sửa)

1. **APFS/root hash vẫn 4 KiB:** CPU page size là chuyện của kernel/pmap; block size
   của APFS/root policy/userdata vẫn 4 KiB. Core `scripts/unixnu/root_policies.py:32`
   dùng block 4096; `scripts/unixnu/userdata.py:168-174` ghi manifest object block 4096;
   `boards/ipados/board.toml:40-50` có `lba_bytes = 4096` và cửa sổ `OS`, `SystemOS`.
   Vì vậy **không re-sign root policy/APFS chỉ vì đổi 16 KiB**; chỉ ký/ghi lại nếu nội
   dung image/policy thực sự đổi.
2. **Salted root policy:** `configs/uke_ipados27_defconfig:21-27` bật source storage với
   `SOURCE_STORAGE_TABLES="userdata"`, policy `OS,SystemOS`; signed 544-byte header đi
   trong payload `kernel.macho.vroot`, hash table lớn nằm trong userdata dạng
   `OS.vroot`/`SystemOS.vroot` (`boards/ipados/board.toml:240-242,44-50`). Kiểm tra sau
   khi rebuild:
   - `root-policies.bin` vẫn có magic `VROOTB01`/version/số policy/size hợp lệ
     (`payload.py:179-190` trong core build driver);
   - header/table khớp userdata object offsets sau khi đóng gói;
   - boot manifest/owner trust vẫn pass; không đổi root UUID/volume identity.
3. **Data seed:** `configs/uke_ipados27_defconfig:36` đặt
   `CONFIG_XNU_OWNER_DATA_VOLUME_UUID="292E72B9-7594-431D-ADBC-2D354CC918DD"`;
   `boards/ipados/board.toml:395-398` có `packed_data_ramdisk = true`,
   `persistent_data = true`, `ipad_identity = true`, `unique_chip_id = "required"`.
   - Giữ nguyên Data seed và UUID; **không wipe userdata** khi thử 16 KiB.
   - Lưu ý `--skip-setup` sửa Data seed nên nếu dùng phải truyền seed gốc
     (`payload.py:172`); backup seed gốc (local, không commit) trước trial.
   - Sau boot: xác nhận SystemOS + Data mount, ghi file vào Data, reboot và đọc lại;
     xác nhận Setup/boot flow và `sheng-data-persist` vẫn hoạt động.
4. **Signed runtime/icon cache:** `scripts/build-icon-service-cache.py:97-147` kiểm tra/
   ký detached launchd cache với page 4 KiB (`bytes([32,2,0,12])`, hash mỗi 4096,
   `slots=(limit+4095)//4096`); `scripts/check-icon-service-cache.py` test lại. Giữ 4 KiB
   CodeDirectory (macOS tham chiếu cũng ký NativeMetal addon 4 KiB, README `:104`), nhưng
   phải kiểm tra trên máy 16 KiB: icon services agent/launchd cache mount và load, không
   bị reject; nếu reject, mở nhánh sửa builder/check sang 16 KiB (không sửa mù).

### 3.6. Bỏ hack 4 KiB: WeChat, Flutter và fixup liên quan (P0)

1. **WeChat:** `boards/ipados/board.toml:252-256` có 2 fixup dựa trên giả định
   `vm_page_size == 4096`: data/code distance của slot `160b0000` và PC-relative header ở
   `160b0010`. Trên 16 KiB, `vm_page_size` đổi thành 16384 → allocator/remap layout đổi;
   fixup cũ không còn đúng. Việc bắt buộc:
   - Bỏ 2 fixup khỏi `text_fixups` (và kiểm tra chúng không còn xuất hiện trong
     `scripts/verify-uke-upstream-image.py:55` hoặc manifest/expected output);
   - Viết lại `scripts/check-wechat-trampoline.py` cho 16 KiB, hoặc thay bằng check mới
     kiểm tra IPA gốc/chạy thực tế nếu không còn trampoline. Các hằng hiện tại:
     `PAGE = 0x1000` (`:21`), `TEMPLATE_SIZE = 0x4000` (`:20`), allocator giả lập
     `data/text` cách `PAGE` (`:88-97`), `vm_allocate:8192` / remap `4096` (`:122-139,155`),
     report `system_page_bytes`/`allocator_bytes`/`remap_bytes` (`:206-227`) — tất cả phải
     chuyển sang 16384/32768 nếu vẫn mô phỏng trampoline;
   - Không sửa IPA đã ký; nếu cần fixup mới, phải dựa trên byte gốc của IPA và kiểm tra
     app launch/login/scroll/IME/attachment/Impeller;
   - Kiểm tra `scripts/package-uke-upstream-runtime.py:12` (tham chiếu
     `2026-11-29-uke-wechat-impeller`) xem release/runtime packaging có giả định 4 KiB
     hay chứa fixup cũ.
2. **Flutter/Impeller:** không có patch riêng trong board nhưng phụ thuộc `vm_page_size`,
   dyld/code-signing page, GPU buffer align. Test các app Flutter/WeChat sau khi 16 KiB
   boot; ghi lại crash log nếu có và đối chiếu `hw.pagesize`.
3. **4 KiB trong test/script khác:** rà tất cả check đang so sánh cứng:
   - TCR `0x22a51a251a` / `pagesize 4096`: `scripts/check-original-sandbox-iokit.py:45`,
     `scripts/check-native-metal-shared-events.py:57`, `scripts/check-original-metal-async.py:47`,
     `scripts/check-original-metal-fences.py:42`, `scripts/check-original-metal-layer.py:42`,
     `scripts/check-renderbox-presentation.py:77`, cùng các check GPU/Metal liên quan;
   - các test dựng node/mapping 4 KiB (`scripts/check-offline-gop-presentation.py:171`,
     `scripts/check-renderbox-presentation.py:105`): xác nhận đó là leaf SMMU 4 KiB hay
     host page; nếu là host page thì parameterize;
   - CodeDirectory `--pagesize 4096` trong `scripts/build-bluetooth-runtime.py:82,148`,
     `scripts/build-wifi-launchd-cache-macos.py:72`, `scripts/build-sheng-audio-hal.py:52`,
     `scripts/build-uke-gles-probe.py:19`, icon cache: giữ 4 KiB nếu được chấp nhận, kiểm
     chứng trên máy; nếu đổi, sửa cả builder + checker.
   - Các script verify ảnh/boot có hard-code `pagesize = 4096` cho boot header (và
     `resolve_pagesize`/`pagesize` trong các script boot/payload) — phân biệt với CPU
     page; boot header vẫn 4096.
4. **Check tổng hợp:** thêm/điều chỉnh check để đọc `page_size` từ board/config; với
   16 KiB kiểm tra `TCR_EL1` TG0=2/TG1=1, T0SZ/T1SZ=17, stack 32 KiB; với 4 KiB giữ
   `0x22a51a251a`. Không xóa check hoặc nới assertion chung chung làm mất khả năng phát
   hiện lỗi.

### 3.7. Scripts build/packaging cần rà (P0/P1)

- `scripts/build-fileset-reference-27.py`: define 16 KiB + cache invalidation (§3.3).
- `scripts/build-native-legacy-display-27.py`: rà compile flags/`-Os`, segment size;
  xác nhận object/archive được compile lại khi `PAGE_SIZE` đổi (không tái sử dụng cache
  4 KiB).
- Các archive builder dùng chung: build lại toàn bộ archive kernel sau khi đổi 16 KiB
  (`build-corecrypto-14.py`, `build-software-aes-27.py`, `build-sheng-source-storage.py`,
  `build-sheng-hid-input.py`, `build-adreno740-kits.py`, display/HID/storage/GPU…) vì
  C/C++ compile với `__ARM_16K_PG__`/`PAGE_SIZE` khác; kiểm tra `make clean` hoặc cache
  key.
- `scripts/build-icon-service-cache.py` + `check-icon-service-cache.py`: chạy lại, giữ
  hoặc parameterize 4 KiB signing.
- `scripts/check-wechat-trampoline.py`, `scripts/verify-uke-upstream-image.py`,
  `scripts/package-uke-upstream-runtime.py`: cập nhật fixup expectation/runtime pin.
- `scripts/check-xnu-patch-set.sh`: chạy gate trước build.
- Các check khác trong `scripts/check-*.py` có hard-code 4 KiB/page/register như §3.6;
  rà thêm `grep -RIn -E '4096|0x1000|0x22a51a251a|PAGE_SHIFT_CONST|page_size' scripts`.

## 4. Nhánh thử nghiệm, thứ tự commit và gate

### 4.1. Tách nhánh/worktree

- Giữ nhánh `ruri/ipados-16k` chỉ cho tài liệu/plan này (và commit doc).
- Thực thi trên nhánh riêng, ví dụ `ruri/ipados-16k-trial`, tách từ `ruri/ipados-16k`
  hoặc `ruri/allinone` tùy thời điểm; có thể dùng worktree riêng để không làm bẩn
  `ruri/allinone`. Clone/fetch feed đầy đủ trước khi sửa `feeds.toml`.
- Trước khi sửa: chụp baseline 4 KiB (commit/CI build log, hash `boot.img`/`vendor_boot.img`,
  bản backup local, kết quả `sysctl hw.pagesize`, `TCR_EL1`, M2 test) và backup Data seed
  nếu định chạy `--skip-setup`.

### 4.2. Chuỗi commit nhỏ (mỗi commit có thể revert độc lập)

1. **config/board 16 KiB:** `boards/ipados/board.toml` (`[arch] page_size`, bỏ/ghi chú
   WeChat fixup, `kernel_stack_pages`, title), `configs/uke_ipados27_defconfig` (16K,
   CS cache n). Cập nhật `tools/uke.sh board ipados` snapshot; chạy `tools/uke.sh check`.
2. **kernel patch series:** đồng bộ `patches/xnu*` (stack 16 KiB, T0SZ/T1SZ, checkpoint/
   zone, dyld/CS, gate 4K patch, optional timebase); `scripts/check-xnu-patch-set.sh`.
3. **DarwinBoot 32 MiB:** patch/bump feed + firmware build + boot/vendor_boot package;
   kiểm tra `BLOCK_SIZE` 32 MiB và kích thước ảnh.
4. **driver/feed 16 KiB:** Adreno740, ShengUfs, GopFramebuffer, XnuPrelink; audit DMA/
   page-size; rebuild archive và check host liên quan.
5. **prelink reference:** sửa `build-fileset-reference-27.py`, xóa/rebuild cache, cập
   nhật path/hash reference trong board, build kernel + prelink; lưu ý `--allow-missing`/
   unresolved/stub không xấu hơn baseline.
6. **bỏ WeChat hack + test/script:** fixup, checker, icon/signing, TCR/page-size checks,
   verify/package runtime; giữ check 4 KiB song song nếu vẫn hỗ trợ fallback.
7. **đóng gói/kiểm chứng/ghi nhận:** boot/vendor_boot cá nhân hóa, root policy/Data seed,
   ghi kết quả vào `porting.toml`/docs khi có hardware result (theo `AGENTS.md`), tùy chọn
   port các patch perf `exp-16k` sau khi 16 KiB ổn định.

## 5. Tiêu chí chấp nhận, đo lường và fallback

### 5.1. Gate build/offline

- `tools/uke.sh check` pass với active = ipados.
- `scripts/check-xnu-patch-set.sh` pass (0 patch conflict/skip ngoài danh sách đã biết).
- Config resolved có `CONFIG_XNU_ARM64_16K_PAGES=y`,
  `CONFIG_XNU_NATIVE_CS_HASH_CACHE=n`; build log có `XNU_ARM64_16K_PAGES=1`,
  `ARM_PGBYTES=16384`, `ARM_PGSHIFT=14`, `TG0=2/TG1=1`, `T0SZ/T1SZ` 17.
- Fileset reference được rebuild với define 16 KiB (không dùng cache 4 KiB);
  prelink chạy với `--page-size 16384`; unresolved/stub không hồi quy so với baseline
  4 KiB (lấy số mới nhất từ log baseline đã chụp trước khi thử 16 KiB).
- Host tests liên quan pass; mọi check hard-code 4 KiB được cập nhật hoặc có nhánh 16 KiB.
- Boot/vendor_boot build thành công, kích thước dưới giới hạn partition; kiểm tra
  DarwinBoot 32 MiB và cặp ảnh dùng cùng slot.

### 5.2. Gate trên máy (đối chiếu M3/M2)

- Boot tới iPadOS 27.0.1 home screen; không panic/reset loop; log có owner trust/root
  policy, SystemOS + Data mount, launchd/SpringBoard hoàn tất.
- `sysctl hw.pagesize` = `16384`; `uname`/kernel log xác nhận build 16 KiB; dump/check
  register xác nhận `TG0=2`, `TG1=1`, `T0SZ=T1SZ=17`; bằng chứng stack 32 KiB.
- M2 regression suite: touch, Pencil/PencilPairing, keyboard cover/trackpad, USB/DP,
  display/scanout/VSync, audio/mic, Wi-Fi/Bluetooth, UFS, GPU/Metal; icon/widget/
  SpringBoard; Safari/video/Files; chụp ảnh/log nếu có lỗi.
- Ứng dụng trọng tâm: WeChat 8.0.80.34 (mở, đăng nhập, chat, gõ bàn phím, gửi ảnh,
  scroll/Impeller), app Flutter, các app dùng `hw.pagesize`/Metal.
- Data persist: ghi file/thiết lập vào Data → reboot → còn nguyên; Setup/skip-setup
  không phá seed; root policy OS/SystemOS còn pass sau reboot.
- Không hồi quy hiệu năng/ổn định so với 4 KiB; ghi nhận boot time, frame time, RAM
  free/wired, nhiệt/pin, crash/panic log, UKELLOG1 nếu cần.

### 5.3. Đo lường và bằng chứng cần lưu

| Hạng mục | Dữ liệu tối thiểu |
|---|---|
| Build | commit, config resolved, log patch/build/prelink, hash + kích thước `boot.img`/`vendor_boot.img`/kernel/reference |
| Kernel | `hw.pagesize`, `TCR_EL1`/`SCTLR_EL1`, stack size, prelink unresolved/stubs/segment layout |
| Boot | mốc log kernelcache → root policy → SystemOS/Data → launchd → SpringBoard; thời gian boot; panic screenshot nếu có |
| Hiệu năng | frame time/UI, Geekbench/Metal nếu chạy, bộ nhớ free/wired/compressor, nhiệt/pin |
| App/Data | checklist WeChat/Flutter/Safari/video/Files/icon cache; Data persist sau reboot |
| Hồi quy | so sánh danh sách test M2 trên cùng máy, cùng seed/partition khi có thể |

### 5.4. Fallback 4 KiB (bắt buộc giữ)

- Tag/branch baseline 4 KiB hiện tại (`ruri/allinone`, base `8b80003` và các commit
  iPadOS 4 KiB) không bị viết đè; ghi rõ commit/hash ảnh 4 KiB đã chạy tốt.
- Trước khi flash 16 KiB: backup `boot_a.img`, `vendor_boot_a.img` (và nếu có thể
  `boot_b`, `vendor_boot_b`, GPT/userdata metadata) ra host; giữ Data seed gốc; không
  wipe userdata.
- Nếu 16 KiB fail ở gate build hoặc boot/app: flash lại **cặp** boot + vendor_boot 4 KiB
  vào cùng slot, khôi phục `board.toml` snapshot/config 4 KiB (revert commit tương ứng),
  reboot với userdata hiện có. Vì Data volume UUID giữ nguyên
  (`292E72B9-7594-431D-ADBC-2D354CC918DD`) và APFS/root policy vẫn 4 KiB, userdata/root
  cũ có thể dùng lại; nếu đã chạy `--skip-setup` hoặc seed bị sửa, phục hồi seed backup
  trước khi boot lại.
- Các thay đổi được chia commit theo lớp ở §4.2 để có thể revert từng lớp (ví dụ giữ
  DarwinBoot/config mới nhưng quay lại driver/feed/WeChat cũ nếu lỗi cô lập), đồng thời
  luôn giữ đường quay lại 4 KiB không phụ thuộc driver 16 KiB.

## 6. Rủi ro chính và điểm cần kiểm chứng sớm

| Rủi ro | Mức | Cách giảm/kiểm chứng |
|---|---|---|
| Userland 24A446/prelink/kernelcache giả định 4 KiB hoặc segment 16 KiB vượt ngân sách | Cao | Rebuild reference đúng define, so unresolved/stub với baseline, thử `-Os` sau khi đo; kiểm tra dyld/CS/dyld temp patch |
| WeChat/Flutter hồi quy do bỏ trampoline hoặc `vm_page_size` đổi | Cao | Bỏ fixup 4 KiB có kiểm soát, cập nhật checker, test app thực tế; giữ IPA gốc/backup để quay lại fixup 16 KiB nếu cần |
| GPU/display/UFS DMA alignment 4 KiB (host page vs SMMU leaf 4 KiB) | Cao | Sync Adreno740/ShengUfs/GopFramebuffer, audit 4096/0x1000, test Metal/display/UFS đọc ghi/root policy |
| DarwinBoot chưa align 32 MiB hoặc payload vượt partition | Cao | Patch/feed r16-uke, verify `Address % 32 MiB == Kernel.Base % 32 MiB`, kiểm tra boot/vendor_boot size và flash cặp |
| Root policy/Data seed/icon cache facts bị bỏ sót | Trung bình–Cao | Giữ block 4 KiB, kiểm tra VROOTB01/table offsets trong userdata, test mount/Data persist/icon cache trên máy |
| Patch series xung đột (2 patch stack, patch skipped) | Trung bình | Chạy `check-xnu-patch-set.sh`, rà `patches/xnu*/series`, giải quyết stack/checkpoint/zone trước khi build |
| Cache build/prelink dùng lại object 4 KiB | Trung bình | Xóa object dir/stamp `.page-size-mode`, thêm page size vào cache key reference, rebuild toàn bộ archive |
| Mất fallback/không quay lại được 4 KiB | Cao | Không wipe userdata, backup boot/vendor_boot + seed, giữ nhánh/tag 4 KiB, commit nhỏ tách lớp |

## 7. Tham chiếu nhanh

- Kế hoạch M3/B20: `docs/allinone/PLAN.md:173-178,213`;
  `docs/allinone/BACKLOG.md:37`; `docs/allinone/FEATURE-MATRIX.md:10,55,72`.
- iPadOS hiện tại: `boards/ipados/board.toml`; `configs/uke_ipados27_defconfig`;
  `patches/xnu/series`; `patches/xnu-12377/series`;
  `scripts/check-wechat-trampoline.py`; `scripts/build-fileset-reference-27.py`.
- Core chọn page size/prelink: `repos/UniXNU/profiles/arch/arm64e/profile.toml:3`;
  `repos/UniXNU/scripts/unixnu/config.py:119-143`;
  `repos/UniXNU/scripts/unixnu/kernel.py:15-35,416-417`;
  `repos/UniXNU/scripts/build-xnu-4k-baseline.sh:271-303`;
  `repos/UniXNU/patches/xnu-12377/arm64-bcm2837-16k-option.patch`;
  `repos/UniXNU/docs/drivers/xnu-prelink.md:9`;
  `repos/UniXNU/docs/xnu/four-k-page-tables.md`.
- macOS 16 KiB thực chiến: `repos/UniXNU-uke-macOS/README.md:3,16,20,51,104-118,212`;
  `repos/UniXNU-uke-macOS/patches/exp-16k/*`;
  `repos/UniXNU-uke-macOS/configs/uke_macos27_defconfig`;
  `repos/UniXNU-uke-macOS/configs/uke-macos_defconfig:107-108`;
  `repos/UniXNU-uke-macOS/drivers/Adreno740/NativeAdrenoCpu.cpp:67-81`.
- Worktree macOS ref: `boards/macos/board.toml:16-17`.
