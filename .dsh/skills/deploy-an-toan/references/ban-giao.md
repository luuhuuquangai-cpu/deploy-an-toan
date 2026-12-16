# Bàn giao: hai tầng, một tệp

Dùng khi: `kiem-sau-deploy.md` không còn dòng `HỎNG`, tức là trước khi báo xong với người dùng.
Trả về: một lần deploy được coi là xong — tám dòng trong chat, cộng `/srv/app/BAN-GIAO.md` ở hai chỗ.

Bàn giao là một tệp, không phải một đoạn chat. Tám mục dưới đây là mẫu; điền xong thì ghi ra **hai
chỗ**, cùng nội dung:

```
/srv/app/BAN-GIAO.md          trên máy chủ, chủ root:root, quyền 0644
<dự án>/BAN-GIAO.md           trong repo dự án, để đọc được khi không có máy chủ
```

Hai chỗ vì hai tình huống khác nhau: vào được máy chủ thì đọc bản trên máy; máy chủ chết hoặc
không vào được thì vẫn còn bản trong repo để biết máy đó đã có gì.

## Tầng chat — tám dòng, đúng tám

Để người dùng quét nhanh ngay trong phiên. Đây **chỉ** là bản đọc nhanh; tầng tệp mới là tầng tính
là đã xong.

```
VPS:                 deploy@198.51.100.10:22
Dự án đã đẩy:        /path/to/du-an → /srv/app
Tên miền:            vidu.example
Bản đang chạy:       2026-12-13T04-15-02-137Z (sha256 <8 ký tự đầu>)
Cổng mở:             22 (chỉ IP quản trị), 80, 443
Bí mật:              /etc/app/app.env, 640 root:app
Đường lui:           sudo -n /srv/app/bin/phat-hanh.sh --quay-lui
Kiểm bảo mật:        scripts/kiem-tra-sau-deploy.sh — 0 HỎNG, <n> CẢNH BÁO
```

Cảnh báo còn lại phải nêu kèm lý do, không giấu trong log.

Dòng "Dự án đã đẩy" không chỉ là thông tin: nó là thứ duy nhất chứng minh đúng thư mục nào đã lên
máy nào, và là chỗ để lần ra khi hai dự án cùng tên nằm trên một VPS.

## Luật viết

1. **Người đọc là người không biết gì về server.** Viết như giải thích cho đồng nghiệp làm kinh
   doanh, không phải cho người đã biết nginx là gì. Từ nào chưa chắc người đọc biết thì định nghĩa
   ngay trong ngoặc, một lần.
2. **Không có mục nào được để trống.** Không áp dụng thì ghi "không có", kèm lý do một dòng. Mục
   trống bị hiểu là chưa làm.
3. **Mỗi dòng trong mục 2 phải có đường gỡ.** Bàn giao mà không nói cách gỡ là bàn giao một nửa:
   người nhận muốn dọn cũng không dám.
4. **Số liệu phải là số thật của máy này.** Cổng nội bộ là 3000 hay cổng khác, đường dẫn `/srv/app`
   hay `/opt/app` — chép từ máy, không chép từ mẫu.
5. **Tệp phải tự đứng được.** Không viết "xem tin nhắn trước", "như đã nói ở trên". Người đọc tệp
   này có thể chưa từng thấy cuộc trao đổi nào.

## Ba mục hay bị viết cho có

- **Mục 2 — đã đặt gì lên máy.** Mỗi dòng một đường dẫn kèm chủ:quyền, để làm gì, kiểm bằng gì, và
  **gỡ bằng gì**. Thiếu cột gỡ thì người nhận không dám dọn, và hệ thống thành thứ không ai dám
  đụng.
- **Mục 5 — chín phép kiểm người dùng tự chạy.** Phép kiểm 9 là đăng nhập, tải một file lên, rồi
  thấy file đó trên đĩa. Đây là phép duy nhất chứng minh hệ thống dùng được thật, không chỉ "trả
  200". Phép kiểm 7 mới thêm để chứng minh không còn root vĩnh viễn — thiếu nó, mọi lần phát hành
  sau lại phải đi tìm mật khẩu root.
- **Mục 6 — sao lưu, kèm ngày thử phục hồi gần nhất.** Chưa thử phục hồi thì ghi đúng là chưa thử.
  Đây là mục hay bị ghi "có" nhất mà thực tế chưa ai làm.

## Mẫu

Chép khối dưới, thay chỗ trong `<...>`. Ví dụ in nghiêng là mức chi tiết cần đạt, không phải để
chép nguyên.

```markdown
# Bàn giao — <domain> — <YYYY-MM-DD HH:MM giờ Asia/Saigon>

## 1. Máy này là gì

Một VPS <nhà cung cấp>, <hệ điều hành>, địa chỉ <IP>. Nó phục vụ <tên sản phẩm> tại
https://<domain>. Người dùng vào bằng trình duyệt, không cài gì.

Đường đi của một lượt truy cập:

    khách → DNS <domain> → <IP>:443 → nginx → 127.0.0.1:<cổng app> → app (user <app>)
                                                              → <engine> 127.0.0.1:<cổng DB>
                                                              → /srv/app/shared/uploads

Đang chạy bản: <2026-12-13T04-15-02-137Z>, đẩy lúc <giờ>, bởi <ai>.

Phát hành không cần mật khẩu root: <có / không>, qua ba luật hẹp ở `/etc/sudoers.d/90-app-phat-hanh`.
Nếu dòng này ghi "không" thì máy chưa qua B12.5, và mỗi lần đưa bản mới vẫn phải có mật khẩu root —
đó là việc còn nợ, không phải cách máy này chạy.

## 2. Đã đặt gì lên máy

| Đường dẫn | Chủ : quyền | Để làm gì | Kiểm bằng | Gỡ bằng |
|:---|:---|:---|:---|:---|
| `/etc/systemd/system/<app>.service` | `root:root 0644` | hệ điều hành biết khởi động app và tự bật lại khi app chết | `systemctl is-enabled <app>` | `systemctl disable --now <app> && rm` |
| `/etc/nginx/sites-available/<app>.conf` | `root:root 0644` | nginx biết tên miền này thuộc về đâu | `nginx -T \| grep -c <domain>` | `rm` và `systemctl reload nginx` |
| `/etc/<app>-auth/htpasswd` | `root:www-data 0640` | danh sách tài khoản được vào khu vực có mật khẩu | `stat -c '%a %U:%G'` | `rm -rf /etc/<app>-auth` |
| `/etc/<app>/app.env` | `root:<app> 0640` | mật khẩu database và khoá bí mật | `stat -c '%a %U:%G'` | `rm`, app không khởi động được nữa |
| `/srv/app/releases/` | `root:<app> 0755` | chứa từng bản mã, giữ 5 bản gần nhất | `ls -1 \| wc -l` | xoá từng thư mục, giữ bản đang chạy |
| `/srv/app/current` | symlink | trỏ bản đang chạy | `readlink -f` | đổi sang bản khác |
| `/srv/app/bin/phat-hanh.sh` | `root:root 0750` | script phát hành và quay lui, chạy qua luật `NOPASSWD` hẹp, **không cần mật khẩu** | `sudo -n -l /srv/app/bin/phat-hanh.sh` | `rm -f`, mất đường lui một lệnh |
| `/srv/app/incoming/` | `root:<deploy> 2775` | chỗ tài khoản vận hành đặt bản mới vào; script tự dọn sau mỗi lần phát hành | `test -w /srv/app/incoming` | `rm -rf`, phát hành phải đặt bản vào chỗ khác |
| `/etc/sudoers.d/90-app-phat-hanh` | `root:root 0440` | ba luật hẹp cho phát hành, quay lui, restart — đây là toàn bộ quyền của tài khoản vận hành | `sudo -l -U <tài khoản vận hành>` | `rm` rồi `visudo -c`, phát hành lại cần mật khẩu root |
| `/srv/app/deploy.log` | `root:root 0644` | nhật ký từng lần phát hành, mỗi dòng một sự kiện | `tail -n 5` **không cần `sudo`** | `rm`, mất lịch sử phát hành |
| `/srv/app/shared/uploads/` | `<app>:<app> 0750` | file khách tải lên; **không** mất khi cập nhật | `du -sh` | **không gỡ**: xoá là mất dữ liệu |
| `/var/backups/` | `root:root 0700` | bản sao lưu database hằng ngày | `ls -lht \| head -3` | xoá theo chính sách lưu trữ, không xoá tay |
| user `<app>` | user hệ thống | chạy app, không đăng nhập được | `getent passwd <app>` | `userdel <app>` sau khi đã dừng service |
| luật ufw 22/80/443 | — | mở đúng ba cổng | `ufw status numbered` | `ufw delete <số>` |
| gói: nginx, <runtime>, certbot, fail2ban, unattended-upgrades | — | các phần mềm đã cài | `dpkg -l \| grep -E '...'` | `apt remove`, trừ khi còn dùng |

## 3. Mười việc bạn tự làm được

Mở `references/van-hanh.md` của skill, đối chiếu các con số dưới đây với máy này:

- kiểm web còn sống: `curl -sS -o /dev/null -w '%{http_code}' https://<domain>/`
- app có chạy: `systemctl is-active <app>`
- xem log: `journalctl -u <app> -n 100`
- khởi động lại: `sudo -n systemctl restart <app>`
- quay lui: `sudo -n /srv/app/bin/phat-hanh.sh --quay-lui`
- thêm người vào khu vực mật khẩu: `sudo htpasswd -B /etc/<app>-auth/htpasswd <tên>`
- xem file khách tải lên: `du -sh /srv/app/shared/uploads`
- bản đang chạy: `readlink -f /srv/app/current`
- chứng chỉ còn hạn: `sudo certbot certificates`
- kiểm sao lưu: `ls -lht /var/backups | head -3`

## 4. Ba việc phải gọi người phụ trách

- phục hồi dữ liệu từ bản sao lưu,
- nghi máy bị xâm nhập,
- đổi tên miền hoặc đổi IP.

Lý do và hậu quả khi tự làm: `references/van-hanh.md`, mục cuối.

## 5. Chín phép kiểm bạn tự chạy

Không cần tin lời ai; gõ và đọc kết quả.

1. `curl -sI https://<domain>` → dòng đầu `HTTP/2 200`.
2. `curl -sI https://<domain>/.env` → `403` hoặc `404`, **không** phải 200.
3. `curl -sI https://<domain>/.git/HEAD` → `403` hoặc `404`.
4. `curl -sI http://<domain>` → `301` trỏ sang `https://`.
5. `sudo ss -lntp | grep -E ':(5432|3306|6379)'` → chỉ thấy `127.0.0.1`, không thấy `0.0.0.0`.
6. `ps -o user= -p $(systemctl show -p MainPID --value <app>)` → `<app>`, không phải `root`.
7. `sudo -n -u root true; echo $?` → **khác `0`**: tài khoản vận hành không có toàn quyền root.
8. `sudo certbot certificates | grep Expiry` → còn hơn 30 ngày.
9. Mở web bằng cửa sổ ẩn danh, đăng nhập, tải lên một file, rồi `ls -lht /srv/app/shared/uploads`
   → thấy file vừa tải.

Phép kiểm 9 là phép duy nhất chứng minh hệ thống dùng được thật, không chỉ "trả 200".

## 6. Sao lưu và phục hồi

- Database: `<engine>` (PostgreSQL / MySQL / SQLite), tên `<db>`, dump hằng ngày lúc <giờ> vào
  `/var/backups/`, giữ <số> ngày. Engine phải ghi rõ: lệnh dump và phục hồi khác nhau theo engine,
  và người đọc tệp này không tự đoán được.
- File khách tải lên: `/srv/app/shared/uploads`, sao lưu <cách>, <tần suất>.
- Cấu hình: `/etc/<app>/`, `/etc/nginx/`, `/etc/systemd/system/` nằm trong <repo hay bản sao lưu>.
- **Đã thử phục hồi lần cuối:** <ngày>. Cách thử: `references/van-hanh.md` việc 10.
- Chưa thử phục hồi thì ghi đúng như vậy. Đây là mục hay bị ghi "có" mà thực tế chưa ai làm.

## 7. Lịch định kỳ

| Việc | Bao lâu một lần | Ai làm |
|:---|:---|:---|
| vá bảo mật hệ điều hành | tự động hằng ngày, kiểm lại mỗi tháng | `unattended-upgrades`, bạn kiểm |
| gia hạn chứng chỉ | tự động, kiểm mỗi quý | certbot, bạn kiểm |
| thử phục hồi sao lưu | mỗi quý | bạn |
| xem dung lượng đĩa | mỗi tháng | bạn, `df -h` |
| nâng cấp phụ thuộc của app | mỗi tháng | người phụ trách |
| đọc lại bàn giao này | mỗi 6 tháng | bạn, và sửa chỗ đã lệch |

## 8. Từ vựng riêng của máy này

Những từ chỉ đúng ở máy này, người ngoài đọc sẽ không hiểu:

- `<tên khu vực có mật khẩu>`: dùng để <mục đích>, tài khoản do <ai> cấp.
- `<tên service>`: <mô tả một dòng>, nghe cổng <số>.
- `<thư mục dữ liệu riêng>`: <chứa gì, ai ghi>.
```

## Kiểm bàn giao đã đạt

Năm phép kiểm, làm trước khi báo xong:

```
test -f /srv/app/BAN-GIAO.md && echo co                      # phải ra: co
grep -c '^## ' /srv/app/BAN-GIAO.md                          # phải ra: 8
grep -n '<' /srv/app/BAN-GIAO.md | head                       # phải rỗng: không còn chỗ mẫu
grep -c '^|' /srv/app/BAN-GIAO.md                             # mục 2 phải có ít nhất 8 dòng bảng
sudo -u <app> test -r /etc/<app>/app.env && echo doc-duoc     # phép kiểm quyền thật, không đoán
```

Dòng thứ ba là dòng quan trọng nhất: còn dấu `<` nghĩa là còn chỗ chưa điền, và bàn giao chưa xong.

Kiểm cuối cùng, bằng mắt: đưa tệp cho một người chưa từng nghe về dự án này, nhờ họ trả lời ba câu
— "máy này làm gì", "file khách tải lên nằm ở đâu", "web chết thì bấm gì". Trả lời được cả ba mà
không hỏi lại là bàn giao đạt.
