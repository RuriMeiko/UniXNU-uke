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
