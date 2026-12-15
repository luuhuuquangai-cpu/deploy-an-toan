# Hai mươi lỗi hay bị can thiệp từ ngoài

Mỗi dòng: kẻ ngoài làm được gì, chốt ở tầng nào, và **kiểm bằng lệnh gì**. Cột cuối là phép kiểm
chạy được, không phải lời khuyên. Đọc bảng này khi dựng máy (mục 4), khi kiểm sau deploy (mục 7),
và khi truy nguyên một sự cố (mục 9).

| # | Lỗi thấy từ ngoài | Kẻ ngoài làm được gì | Chốt ở tầng nào | Kiểm bằng |
|:--|:---|:---|:---|:---|
| 1 | `.git/`, `.env`, `*.bak`, `*.sql`, `*.zip` nằm trong webroot | tải cả kho mã và lịch sử, lấy khoá | nginx `deny` dotfile + đuôi file; build bằng `git archive` | `curl -sI https://host/.git/HEAD` phải 403/404 |
| 2 | upload nhận mọi loại file | thả webshell, chạy lệnh trên máy | lưu ngoài webroot, đổi tên, mount `noexec`, kiểm magic byte ở app | upload thử `.php`, `.phtml`, `.svg` phải bị từ chối |
| 3 | debug bật, có source map | lộ đường dẫn, biến môi trường, khoá | `NODE_ENV=production` / `APP_DEBUG=false`, không ship `.map` | gọi một URL hỏng, body không được có stack trace |
| 4 | header `Server:` / `X-Powered-By` lộ phiên bản | chọn đúng CVE cho bản đó | `server_tokens off`, `proxy_hide_header` | `curl -sI` không thấy số phiên bản |
| 5 | không có HSTS, HTTP không chuyển hướng | MITM, đánh cắp cookie | 301 sang HTTPS, HSTS sau khi HTTPS đã chạy | `curl -sI http://host` thấy 301; có `strict-transport-security` |
| 6 | cookie thiếu `Secure`/`HttpOnly`/`SameSite` | XSS đọc được session | đặt đủ ba cờ trong app | xem `Set-Cookie` sau khi đăng nhập |
| 7 | CORS `*` kèm credentials | trang lạ đọc dữ liệu người dùng | allowlist origin ở app | gửi `Origin: https://evil.test`, header trả về không được là `*` |
| 8 | không giới hạn tần suất | brute force đăng nhập, đốt CPU | `limit_req`, `limit_conn`, fail2ban trên log app | bắn 100 request/giây phải thấy 429/503 |
| 9 | DB/Redis nghe trên `0.0.0.0` | quét cổng rồi brute force | bind `127.0.0.1`, ufw default deny | `ss -lntp` không có 3306/5432/6379 hở |
| 10 | Docker publish cổng, bỏ qua ufw | container lộ thẳng ra Internet | `-p 127.0.0.1:8080:8080` hoặc chặn ở chuỗi `DOCKER-USER` | từ máy ngoài `nc -z IP PORT` phải đóng |
| 11 | app chạy bằng root | một lỗi ở app thành toàn quyền máy | user riêng + sandbox systemd | `ps -o user= -p $(systemctl show -p MainPID --value app)` |
| 12 | thư mục upload cho phép thực thi | webshell sống qua deploy | `noexec`, `ProtectSystem=strict`, upload ngoài `current` | thử chạy file trong thư mục upload |
| 13 | path traversal ở endpoint đọc/ghi file | đọc `/etc/passwd`, ghi đè mã | chuẩn hoá path và so khớp tiền tố tuyệt đối; `alias` nginx có `/` cuối | gửi `%2e%2e%2f%2e%2e%2fetc%2fpasswd` phải bị chặn |
| 14 | SSRF: server tải URL người dùng nhập | quét mạng nội bộ, lấy token metadata `169.254.169.254` | chặn dải riêng và link-local ở app | nhập URL nội bộ phải bị từ chối |
| 15 | SQL nối chuỗi | mất hoặc sửa dữ liệu | tham số hoá; user DB chỉ quyền cần | `SHOW GRANTS` không có `DROP`, `FILE`, `SUPER` |
| 16 | JWT secret mặc định, nhận `alg:none` | giả token quản trị | secret ≥ 32 byte ngẫu nhiên, ghim thuật toán | token `alg:none` phải bị từ chối |
| 17 | phụ thuộc lỗi thời | RCE đã có PoC công khai | audit ở CI, lockfile, nâng bản vá theo lô | `npm audit --omit=dev --audit-level=high`, `pip-audit`, `composer audit` |
| 18 | bản phát hành chứa `.env`/khoá | lộ qua artifact, tar, log build | build tách cấu hình, quét trước khi đóng gói | `grep -rE 'BEGIN [A-Z ]*PRIVATE KEY'` trong artifact phải rỗng |
| 19 | cổng quản trị kiểm **có token** chứ không kiểm **đúng vai trò** | tài khoản thường vào được toàn bộ khu quản trị, không cần đánh cắp gì | middleware kiểm vai trò ở mọi route dưới `/admin`, mặc định từ chối | đăng nhập tài khoản thường, gọi `/admin/<bất kỳ>` phải 403, không phải 200 |
| 20 | token phiên nằm trong `localStorage` | một lỗ XSS ở bất kỳ đâu đọc được token, không có `HttpOnly` che | token trong cookie `HttpOnly` + `SameSite`, refresh token quay vòng | DevTools → Application → Local Storage không được có token phiên |

**Dò route bằng chênh lệch mã trả về.** Express trả 404 cho route không tồn tại và 401 cho route có
nhưng thiếu token, nên từ ngoài liệt kê được cả cây route mà không cần đăng nhập. Dùng đúng kỹ thuật
đó để tự kiểm mình: nếu `/admin/<tên bừa>` trả 401 thì tồn tại một middleware chặn cả cụm; còn
`/adminxx` trả 404 nghĩa là ranh giới route rõ ràng. Điều này không phải lỗ hổng, nhưng nó nói rằng
kẻ ngoài biết máy có bao nhiêu route quản trị — và dòng 19 là câu hỏi phải trả lời ngay sau đó.

Hai lỗi nữa nằm ở quy trình, không ở cấu hình: cổng quản trị (`/admin`, `/actuator`, `/phpinfo.php`)
mở công khai, và bản sao lưu nằm trong webroot. Cả hai đều nằm trong danh sách kiểm của
`scripts/kiem-tra-sau-deploy.sh`.

## Xử lý sự cố: nghi bị xâm nhập

Mục tiêu 15 phút đầu là giữ bằng chứng và cắt đường vào, không phải dọn dẹp.

1. **Ghi giờ bắt đầu và mọi lệnh mình chạy** vào một tệp, kể cả lệnh chỉ đọc. Sau này đó là
   timeline.
2. **Cắt đường vào, không xoá gì:** `ufw allow from <IP quản trị> to any port 22`, `ufw deny 80,443`,
   hoặc dừng site trong nginx. Không xoá tệp lạ, không kill tiến trình lạ trước khi chụp lại.
3. **Chụp bằng chứng:** ảnh máy (snapshot của nhà cung cấp), `ps auxf`, `ss -lntup`,
   `systemctl list-units --failed`, `crontab -l` của mọi user, `/etc/cron.d/*`,
   `~/.ssh/authorized_keys` của mọi user, `journalctl --since "24 hours ago"`, toàn bộ `/var/log`.
4. **Xoay mọi bí mật** đã từng nằm trên máy: khoá SSH, khoá API, mật khẩu DB, secret JWT, khoá
   thanh toán. Đổi ở nơi cấp, không chỉ đổi trên máy.
5. **Thay máy, không sửa máy.** Dựng máy mới từ ảnh gốc, dựng lại theo mục 4, phát hành bản đã biết
   là sạch, chuyển DNS. Máy bị xâm nhập ở mức root thì không có cách nào chứng minh đã sạch.
6. **Tìm đường vào** bằng chính bảng ở trên: đối chiếu từng dòng với log. Ghi lại lỗ hổng nào bị
   dùng, vá đúng chỗ đó trước khi mở lại dịch vụ.
7. **Báo người dùng** phạm vi ảnh hưởng thật: dữ liệu gì, của ai, khoảng thời gian nào. Nếu có dữ
   liệu cá nhân thì đây là nghĩa vụ pháp lý, không phải lựa chọn.
