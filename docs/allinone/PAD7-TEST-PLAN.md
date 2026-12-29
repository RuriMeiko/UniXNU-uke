# Kế hoạch thử iPadOS 27 trên Xiaomi Pad 7 Global

Cập nhật 20:16 ngày 28/12/2026, giờ Việt Nam. Nhánh `ruri/allinone`, máy `uke` 256 GB, HyperOS `OS3.0.305.0.WOZMIXM`.

**Quyết định hiện tại** là thử đường khởi động trong RAM trước, giữ Android ở A và chưa ghi GPT. Mục tiêu đầu tiên là thấy UEFI hoặc log XNU rồi trở lại Android. SpringBoard và dual-boot là các mốc sau. Không xóa Android trong kế hoạch này.

## Thời gian và thứ tự

Đây là ước lượng thời gian làm việc kể từ khi có đủ đầu vào của từng bước. Mỗi mốc kết thúc bằng kết quả đạt hoặc lý do dừng cụ thể. Hết thời lượng không tự động chuyển sang bước có ghi dữ liệu.

| Mốc | Thời lượng dự kiến | Công việc và tiêu chí hoàn thành |
|---|---:|---|
| 0. Xác minh máy và sao lưu | Đã xong phần cấu hình | Đã xác minh bootloader mở, Android A, GPT 6 LUN, 30 ảnh phân vùng và 332 tệp persist. Còn thiếu bản sao ngoại tuyến ở mốc 4. |
| 1. Kiểm kê đầu vào | Đã kiểm tra lần đầu | Có kernel 16 KiB đã prelink, bundle NativeMetal V2 và hai DMG của 24A446. Đã tải mã nguồn UEFI. Chưa thấy bộ ảnh boot thử, Data seed dạng DBR hay root image trong workspace. |
| 2. Dựng bản thử UEFI chỉ chạy trong RAM (đã bắt đầu) | 30–60 phút đầu để xác định có thể build, thêm 1–3 giờ nếu toolchain và nguồn tương thích | Kiểm tra nguồn UEFI cho đúng uke, phiên bản và sơ đồ nạp. Build bản chẩn đoán tối thiểu, lưu hash, xem lại lệnh khởi động. Loại mọi đường ghi UFS, ghi log vào userdata hoặc tự flash. Xác minh ảnh có thể nạp tạm độc lập trên ABL của máy. Không dùng kernel Mach-O hay vendor_boot rời làm ảnh thử. |
| 3. Thử trên máy lần đầu | 10–20 phút sau khi mốc 2 đạt | Trước reboot, chuyển đủ backup về host vì su tạm có thể mất. Kiểm tra có người tại máy để dùng phím cứng nếu treo. Vào bootloader, xác nhận đúng thiết bị, unlocked, A active và successful, không có OTA đang merge. Chỉ nạp ảnh tạm nếu đã xác thực được cách nạp. Ghi nhận màn hình hoặc log, khởi động lại Android A, kiểm tra dữ liệu và ADB. Dừng nếu chỉ có phương án flash. |
| 4. Chuẩn bị phục hồi và chia ổ | 1–2 giờ để xác minh quy trình, cộng thời gian sao lưu thực tế | Kiểm tra recovery tương thích F2FS mã hóa và bộ nhớ ngoài. Sao lưu ngoại tuyến userdata cùng metadata, kiểm tra hash và thử đọc bản sao. Chứng minh khả năng mở rộng GPT và khôi phục trên ảnh đĩa thử. Kiểm tra ABL, fastboot, recovery đều hiểu bảng mới. Chỉ xem xét ghi sau khi các kiểm tra này đạt. |
| 5. Ghép bộ iPadOS | Có thể làm cùng mốc 2–4. Ước lượng 2–6 giờ sau khi đủ input | Dùng đúng kernel đã kiểm tra, UEFI, firmware, runtime, trust cache, Data seed đúng UUID và chính sách root của chủ máy. Kiểm tra các vị trí thiếu ánh xạ có chạm đường boot, UFS, hiển thị và USB không. Kiểm tra cặp boot/vendor_boot, ảnh SHNGROOT, hash, dung lượng và đường ghi log. Không dùng khóa hoặc policy dành riêng cho kiểm thử trên host. |
| 6. Cài dual-boot và thử quay về | 30–60 phút sau khi mốc 3–5 đạt, chưa tính truyền ảnh | Xem lại kế hoạch ghi thực tế với chủ máy trước khi thu nhỏ dữ liệu. Xác minh GPT và F2FS sau khi chia, boot Android A thành công trước. Chỉ sau đó mới ghi boot_b, vendor_boot_b và unixnu. Kiểm tra B rồi thử boot. Nếu treo, vào fastboot bằng phím cứng, chọn A và reboot. Xác minh A hoạt động trước lần thử tiếp. |

**Kết quả kiểm tra nguồn lúc 20:16.** Đã tải [uefi-uke ở revision 8044f8f](https://github.com/Allenwdk/uefi-uke/tree/8044f8f1de532e00c96e29141e563f7d5020700d) vào `repos/UniXNU/out/uke-check-16k/uefi-uke`. Có `Platforms/Xiaomi/ukePkg`. README mô tả cặp boot/vendor_boot với payload FAT nén. Chưa có xác nhận cách chạy một ảnh chẩn đoán độc lập từ RAM. Đã lấy các submodule phục vụ build và bắt đầu biên dịch. Xem [bàn giao mốc 2](HANDOFF-PAD7.md) để kiểm tra kết quả mới nhất.

**Mốc 2 đã đạt trên host.** ABL của máy có `fastboot boot`, ảnh chẩn đoán đã qua giả lập. Xem [bàn giao](HANDOFF-PAD7.md). Mốc 3 đã boot thử một lần và máy tự về Android A. Màn hình hiện rõ chữ, GPT và devinfo không đổi.

**Mốc báo kết quả tiếp theo** sau 30–60 phút làm mốc 2 là có hay không có đường nạp UEFI tạm, kèm log build hoặc lỗi cụ thể. Chưa có cơ sở hẹn giờ iPadOS lên màn hình. Nếu cần thêm driver hoặc ABL không hỗ trợ boot tạm, phải đánh giá lại kế hoạch.

## Ba vấn đề phải giải quyết

1. **Đường nạp tạm.** Bộ cài đầy đủ tách boot và vendor_boot. Cần chứng minh ảnh chẩn đoán tự chứa chạy được từ RAM. Đường lui là khởi động lại A. Không đổi slot, không sửa recovery cho bài thử đầu.
2. **GPT và F2FS.** Máy dùng 32/32 mục GPT trên LUN 0. Mô phỏng mở rộng lên 128 mục trong vùng đã dành sẵn cho kết quả chia 64 GiB khớp board. Chưa có bằng chứng firmware chấp nhận. Công cụ hiện tại trả về `no free GPT entry`. Không xóa mục hiện có. Nếu gián đoạn khi chia, giữ nguyên recovery và bộ hồ sơ thao tác. Không khôi phục riêng GPT cũ một cách máy móc sau khi đã đổi kích thước F2FS.
3. **Khả năng phục hồi.** Hai phân vùng cần sao lưu ngoại tuyến có tổng kích thước khoảng 225,1 GiB. Dự trù ổ có ít nhất 250 GiB trống cho một bộ raw và kiểm tra, thêm dung lượng nếu cần bản thử riêng. Lúc kiểm tra, ổ home còn 66 GiB và /work còn 111 GiB. Với 225 GiB, ước lượng một lượt truyền là 3 giờ 12 phút ở 20 MiB/s hoặc 64 phút ở 60 MiB/s. Chưa đo tốc độ thực. Bản sao cấu hình không đảm bảo khôi phục được khóa DRM phần cứng.

## Bằng chứng và giới hạn

- `~/uke-backup/README.txt` mô tả các bản sao riêng tư. Ảnh persist chụp nóng có lần phát lại journal lỗi. Bản thử phục hồi từ lần chụp đầu qua e2fsck, 332/332 tệp khớp bản tar. Không ghi bản thử trở lại máy.
- Từ `repos/UniXNU`, xem `out/uke-check-16k/mac-lto/kernel/kernel.json` và `kernel.macho`. SHA-256 của kernel là `1710aacc7a6aad814f8b6b73dfccbba6ea9d4dbb11015dde168132fe4020cdb3`. Còn 50 vị trí thiếu ánh xạ và 37 vị trí dùng hàm tạm. Trong `kits/XnuPrelink/fileset_emit.py`, hai trường `loadable` và `runtime_qualified` luôn được ghi là false. Không lấy chúng làm tiêu chí chờ tự đổi thành true. Phải kiểm tra đường thực thi và kết quả thật trên máy.
- Các đầu ra trong `out/` chỉ có trên host hiện tại. Xem [ghi chú build và dual-boot](DUAL-BOOT.md), [đầu vào](SETUP-INPUTS.md) và [phục hồi](RECOVERY.md). Quy trình ghi cả A và B trong tài liệu cũ không áp dụng cho máy này.
- Sau khi lên SpringBoard, thử ba lần khởi động nguội, cảm ứng, GPU, Wi-Fi, âm thanh, sạc, sleep/wake, bút Focus Pen M80p và khởi động ngược về Android. Ghi kết quả riêng từng mục.
