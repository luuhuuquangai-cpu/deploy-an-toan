# Sự cố: nghi bị xâm nhập

Dùng khi: người dùng nói "bị hack", "nghi xâm nhập", "có web lạ", hoặc B0 (`chan-doan-may.md`) trả
`NGHI_BI_CHIEM`.
Trả về: bằng chứng đã chụp, đường vào đã cắt, bí mật đã xoay — và quyết định thay máy hay dựng lại.

Mục tiêu 15 phút đầu là giữ bằng chứng và cắt đường vào, **không phải dọn dẹp**.

Ba việc không được đảo thứ tự:

1. **Ghi giờ bắt đầu và mọi lệnh mình chạy** vào một tệp, kể cả lệnh chỉ đọc. Sau này đó là
   timeline.
2. **Cắt đường vào, không xoá gì:** `ufw allow from <IP quản trị> to any port 22`,
   `ufw deny 80,443`, hoặc dừng site trong nginx. Không xoá tệp lạ, không kill tiến trình lạ trước
   khi chụp lại.
3. **Chụp bằng chứng** trước khi chạm vào bất cứ thứ gì.

## Bảy bước

1. **Ghi giờ và mọi lệnh** — mở một tệp, gõ từng lệnh trước khi chạy. Không có timeline thì không
   truy được gì.
2. **Cắt đường vào nhưng không xoá, không kill**: chặn 80/443 ở ufw, hoặc `systemctl stop` site.
   Đóng cửa trước, dọn sau.
3. **Chụp bằng chứng:** ảnh máy (snapshot của nhà cung cấp), `ps auxf`, `ss -lntup`,
   `systemctl list-units --failed`, `crontab -l` của mọi user, `/etc/cron.d/*`,
   `~/.ssh/authorized_keys` của mọi user, `journalctl --since "24 hours ago"`, toàn bộ `/var/log`.
4. **Xoay mọi bí mật** đã từng nằm trên máy: khoá SSH, khoá API, mật khẩu DB, secret JWT, khoá
   thanh toán. Đổi ở nơi cấp, không chỉ đổi trên máy.
5. **Thay máy, không sửa máy.** Dựng máy mới từ ảnh gốc, dựng lại theo `quy-trinh.md`, phát hành
   bản đã biết là sạch, chuyển DNS. Máy bị xâm nhập ở mức root thì không có cách nào chứng minh đã
   sạch.
6. **Tìm đường vào** bằng chính bảng ở `lo-hong.md`: đối chiếu từng dòng với log. Ghi lại lỗ hổng
   nào bị dùng, vá đúng chỗ đó trước khi mở lại dịch vụ.
7. **Báo người dùng** phạm vi ảnh hưởng thật: dữ liệu gì, của ai, khoảng thời gian nào. Nếu có dữ
   liệu cá nhân thì đây là nghĩa vụ pháp lý, không phải lựa chọn.

## Điều không làm

- Không dọn dẹp trước khi chụp bằng chứng — dọn là xoá chỗ duy nhất ghi lại chuyện đã xảy ra.
- Không `kill` tiến trình lạ ngay: tiến trình đó còn đang chỉ cho biết nó nói chuyện với đâu.
- Không deploy bản mới lên máy đang nghi bị chiếm để "xem còn lỗi không". Máy bị chiếm ở mức root
  thì bản mới cũng bị đọc khoá từ `/etc/app/app.env`.
- Không hứa "đã sạch". Sau khi dựng lại máy, câu đúng là: bản này sạch vì máy mới, và đây là danh
  sách đã kiểm.
