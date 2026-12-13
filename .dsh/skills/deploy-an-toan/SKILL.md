---
name: deploy-an-toan
description: >
  Quy trình tổ chức deploy sản phẩm web lên server Linux cho đúng và an toàn. Vào skill là hiện
  một thẻ hỏi ba câu: địa chỉ VPS, cách xác thực (khoá hay mật khẩu), và dự án nào cần đẩy lên.
  Sau đó: dựng máy từ số 0, phát hành nguyên tử có đường lui một lệnh, cấu hình nginx và systemd
  để đóng bề mặt tấn công, quản lý bí mật và quyền file, kiểm chứng sau deploy, xử lý sự cố nghi
  bị xâm nhập. Kèm bảng lỗi hay bị can thiệp từ ngoài với chỗ chốt và cách kiểm, template
  nginx/systemd/sshd, script phát hành tự quay lui và script kiểm bảo mật chạy được. Dùng cho
  "deploy", "triển khai lên production", "đưa web lên VPS", "đẩy dự án lên server", "cấu hình
  nginx", "hardening server", "rollback", "server bị tấn công", /deploy-an-toan.
---

# Deploy an toàn

Một lần deploy chỉ xong khi đủ bốn thứ: bản mới chạy đúng, kiểm bảo mật đạt, đường lui chỉ một
lệnh, và người vận hành biết máy đang chạy bản nào. Thiếu một thứ là chưa xong.

Thứ tự không đổi được: đóng bề mặt trước, chạy app sau, kiểm chứng cuối. Đưa app lên máy chưa
đóng bề mặt là mở cửa trước rồi mới lắp khoá.

## 0. Từ dùng trong skill này

| Từ | Nghĩa chốt |
|:---|:---|
| bản phát hành | một thư mục mã đã build xong, không sửa sau khi tạo: `/srv/app/releases/<thời điểm>` |
| chuyển symlink | đổi `/srv/app/current` sang bản mới; tức thời, không copy, không gián đoạn |
| kiểm sức khoẻ | gọi endpoint nội bộ, phải trả 200 trong 3 giây; đây là điều kiện để giữ bản mới |
| đường lui | chuyển symlink về bản trước, restart, kiểm lại; mục tiêu dưới 30 giây |
| bề mặt tấn công | mọi cổng, đường dẫn, header, file mà người ngoài chạm tới được |
| bí mật | khoá, mật khẩu, token: chỉ tồn tại trên máy chủ, không tồn tại trong repo hay artifact |

## 1. Chọn chế độ

Chế độ suy ra từ câu trả lời ở cổng `HOI` (mục 2), không hỏi thêm một câu riêng.

| Máy chủ đang thế nào | Chế độ | Đọc mục |
|:---|:---|:---|
| máy trắng, mới mua, chưa có gì | dựng máy | 4 → 5 → 6 → 7 |
| đã chạy app, cần đưa bản mới | phát hành | 5 → 6 → 7 |
| đã chạy nhưng chưa qua mục 4 | phát hành trước, rồi quay lại 4 | 4 sau khi app sống |
| "kiểm tra có an toàn không", "audit" | kiểm tra | 7 + `scripts/kiem-tra-may-chu.sh` |
| "bị hack", "nghi xâm nhập", "web lạ" | sự cố | 9, không làm gì khác trước |

Máy đang chạy mà chưa qua mục 4 thì bản thân máy là lỗ hổng lớn hơn app. Phát hành cho chạy được
rồi quay lại đóng bề mặt, đừng coi là xong.

## 2. Cổng `HOI` — hỏi ngay, hỏi một lần, bằng thẻ

Vào skill là **gọi `ask_user_question` trước mọi lệnh khác**. Đây là thứ người dùng thấy: một thẻ
bốn câu hỏi trong giao diện. Bốn câu, một lần gọi, không hỏi lẻ từng câu, không hỏi lại câu đã có
câu trả lời.

| `id` | `header` | `question` | `options` |
|:---|:---|:---|:---|
| `vps` | Địa chỉ VPS | "VPS cần đẩy lên là địa chỉ nào? Gõ `user@ip`, thêm `:cổng` nếu SSH khác 22. Ví dụ: `deploy@203.0.113.10`" | **không có** — ô trả lời tự do |
| `xac_thuc` | Xác thực | "Đăng nhập VPS bằng gì?" | `Khoá SSH có sẵn` — đã có khoá trong `~/.ssh` (khuyến nghị) · `Mật khẩu` — dùng một lần để cài khoá rồi thôi · `Chưa biết` — tôi dò `~/.ssh` rồi báo lại |
| `mat_khau` | Mật khẩu | "Nếu dùng mật khẩu thì gõ vào đây; dùng khoá SSH thì bỏ trống câu này." | **không có** — ô trả lời tự do |
| `du_an` | Dự án cần đẩy | "Đẩy dự án nào lên? Gõ đường dẫn tuyệt đối tới thư mục dự án, hoặc chọn thư mục đang mở." | `Dùng thư mục đang mở` — chính workspace này · **hoặc gõ** một đường dẫn khác |

Hai câu `vps` và `mat_khau` **không được có `options`**. Đặt `root@<ip>` làm nhãn lựa chọn là bẫy
đã thử và đã hỏng: người dùng bấm vào nhãn, hệ thống trả về đúng chuỗi `root@<ip>`, và agent có
một "địa chỉ" không kết nối được. Lựa chọn chỉ dùng cho câu hỏi có sẵn đáp án cố định; câu cần
giá trị thật thì để trống cho người dùng gõ.

### 2.0 Câu trả lời không dùng được

Kiểm từng giá trị trước khi dùng, và coi là **thiếu** nếu rơi vào một trong ba trường hợp:

- chứa `<` hoặc `>` — người dùng bấm vào chỗ mẫu chứ chưa gõ địa chỉ thật
- rỗng, hoặc chỉ có `ip`, `host`, `user`, `đường dẫn`
- `xac_thuc` là `Khoá SSH` mà `mat_khau` vẫn có giá trị — bỏ qua mật khẩu, không dùng, không nhắc
  lại nội dung, và nói một dòng là đã bỏ qua vì đang dùng khoá

Giá trị không dùng được thì **không hỏi lại bằng thẻ thứ hai**. Nói một câu đúng thứ còn thiếu và
dừng:
```
Thiếu địa chỉ thật: câu trả lời là "root@<ip>". Gõ lại giúp tôi, ví dụ: root@203.0.113.10
```
Không đoán IP, không tự chọn thư mục, không lấy IP của máy đang chạy thay cho VPS.

Bỏ trống không phải là đồng ý. Không có `vps` thì không có gì để kết nối, và im lặng không phải
là "cứ làm đi".

### 2.1 Xử lý câu trả lời

1. **Kiểm bốn câu trả lời bằng script, đừng tự tách chuỗi bằng mắt:**
   ```
   bash scripts/kiem-tra-dau-vao.sh --vps "<vps>" --du-an "<du_an>" --xac-thuc "<xac_thuc>"
   ```
   Ra `KET_QUA=du-thong-tin` và các dòng `USER=`, `HOST=`, `CONG=`, `DU_AN=` thì mới đi tiếp.
   Ra `KET_QUA=thieu-thong-tin` kèm dòng `KHONG_DUNG` thì đọc lý do, nói lại một câu, dừng.
   Script bắt đúng ba kiểu hỏng hay gặp: chuỗi mẫu còn nguyên (`root@<ip>`), đường dẫn không có
   thật, và cổng ngoài dải 1–65535. Không có `user@` thì nó tự đặt `deploy` và in dòng `MAC_DINH`
   để bạn nói lại với người dùng.
2. **Kiểm kết nối trước khi làm gì khác:**
   ```
   ssh -o BatchMode=yes -o ConnectTimeout=8 -p <cổng> <user>@<ip> 'id; lsb_release -ds 2>/dev/null; uname -r'
   ```
   Ra được thông tin máy là xong cổng. Lỗi `Permission denied` thì quay lại `xac_thuc`, không đoán
   tiếp bằng cách thử mật khẩu.
3. **Đường dẫn dự án:** script đã kiểm thư mục có thật và in đường dẫn tuyệt đối. Vẫn phải xem nó
   có phải dự án không: có `package.json`, `pyproject.toml`, `go.mod`, `composer.json`, hoặc
   `index.html`. Không có gì trong số đó thì hỏi lại đường dẫn, đừng đóng gói thư mục cha.
4. **Ghi phiên, không ghi bí mật:** lưu `.dsh/deploy-session.json` gồm `vps`, `xac_thuc`,
   `du_an`, `che_do`, giờ mở phiên. Không có mật khẩu, không có khoá riêng tư. Tệp này đã nằm
   trong `.gitignore`. Lần chạy sau thấy tệp thì hiện lại và hỏi **một** câu xác nhận, không hỏi
   lại bốn câu.
5. **Chọn chế độ** theo bảng ở mục 1 rồi đi tiếp, không hỏi thêm.

### 2.2 Mật khẩu: dùng một lần, rồi bỏ

Mật khẩu chỉ để làm đúng một việc: cài khoá công khai lên máy chủ.

```
ssh-copy-id -p <cổng> <user>@<ip>          # gõ mật khẩu ở dấu nhắc, không truyền qua tham số
ssh -o BatchMode=yes -p <cổng> <user>@<ip> 'echo khoa-ok'
```

- Không đưa mật khẩu vào tham số lệnh (`sshpass -p '...'`, `echo '...' | ssh`): nó nằm trong lịch
  sử shell và trong `ps` của mọi user trên máy đang chạy lệnh.
- Không ghi mật khẩu vào file nào, kể cả file phiên, kể cả `deploy.log`, kể cả câu trả lời cho
  người dùng. Nhắc lại mật khẩu trong báo cáo cũng là rò rỉ.
- Mật khẩu gõ vào thẻ hỏi vẫn nằm trong log phiên ở `~/.dsh/sessions/`. Nói thẳng điều đó với
  người dùng ngay khi nhận, và đề nghị đổi mật khẩu sau khi khoá đã cài xong.
- `BatchMode` phải bật ở mọi lệnh `ssh` sau bước này. Nó làm lệnh **thất bại thay vì treo** chờ
  gõ mật khẩu — treo im lặng là kiểu hỏng tệ nhất trong một script tự động.
- Cài khoá xong mà vẫn vào được bằng mật khẩu là chưa xong: phải tắt `PasswordAuthentication`
  theo mục 4 bước 2, rồi kiểm lại.

- Mật khẩu đã gửi mà sai: báo một dòng, xin lại **một** lần. Sai lần nữa thì dừng, đề nghị dùng
  khoá SSH hoặc vào bằng bảng điều khiển của nhà cung cấp.

### 2.3 Phần còn lại của hồ sơ — hỏi đúng lúc cần, không hỏi trước

Ba câu trên là cổng vào. Những ô dưới đây chỉ hỏi khi bước đang làm thật sự cần, và ô nào có giá
trị mặc định hợp lý thì dùng luôn rồi nói ra một dòng.

| Ô | Mặc định nếu người dùng không nói | Hỏi ở bước |
|:---|:---|:---|
| tên miền | không có mặc định — thiếu là không xin được chứng chỉ, phải hỏi | 4.10 |
| hệ điều hành | đọc từ `lsb_release -ds` ở bước kiểm kết nối | 2.1 |
| runtime | suy từ file trong dự án: `package.json` → Node, `pyproject.toml`/`requirements.txt` → Python, `go.mod` → Go, `composer.json` → PHP | 4.7 |
| cổng nội bộ app | `3000` cho Node, `8000` cho Python, `8080` cho Go/PHP-FPM nghe qua socket | 4.11 |
| user chạy app | `app` | 4.8 |
| thư mục phát hành | `/srv/app` | 4.8 |
| endpoint kiểm sức khoẻ | `/healthz`, thử `/health`, `/healthz`, `/api/health`, `/` theo thứ tự đó và dùng cái trả 200 | 6.2 |
| cơ sở dữ liệu | không có mặc định — hỏi nếu dự án có migration | 6.3 |
| IP quản trị | IP công khai hiện tại của máy đang chạy; nói rõ đã lấy IP nào | 4.3 |
| kênh báo sự cố | không hỏi; báo thẳng trong câu trả lời | 12 |

Không dồn mười hai ô này vào thẻ hỏi đầu tiên: người dùng phải trả lời mười hai câu trước khi thấy
được việc gì xảy ra là cách chắc chắn nhất để họ bỏ ngang.


## 3. Mười tám lỗi hay bị can thiệp từ ngoài, và chốt ở đâu

Cột cuối là phép kiểm chạy được, không phải lời khuyên.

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

Hai lỗi nữa nằm ở quy trình, không ở cấu hình: cổng quản trị (`/admin`, `/actuator`, `/phpinfo.php`)
mở công khai, và bản sao lưu nằm trong webroot. Cả hai đều nằm trong danh sách kiểm của
`scripts/kiem-tra-sau-deploy.sh`.

## 4. Dựng máy từ số 0 (làm đúng thứ tự)

Mỗi bước có lệnh và phép kiểm. Bước nào chưa đạt phép kiểm thì không sang bước sau.

1. **Tạo user vận hành, cấm root đăng nhập.**
   ```
   adduser --disabled-password --gecos "" deploy
   usermod -aG sudo deploy
   ```
   Kiểm: `id deploy` có nhóm `sudo`.

2. **Khoá SSH bằng khoá, tắt mật khẩu.** Từ máy của bạn: `ssh-copy-id deploy@IP`, đăng nhập thử
   bằng khoá. Trên server tạo `/etc/ssh/sshd_config.d/00-hardening.conf` (mẫu:
   `templates/ssh-hardening.conf`).
   ```
   sshd -t && systemctl reload ssh
   sshd -T | grep -Ei '^(passwordauthentication|permitrootlogin|kbdinteractiveauthentication)'
   ```
   Kiểm: ba dòng ra `no`, `no`, `no`. **Mở một phiên SSH thứ hai** trước khi đóng phiên đang mở;
   cấu hình sai thì phiên cũ là đường vào duy nhất còn lại.

3. **Đóng tường lửa, mặc định chặn vào.**
   ```
   ufw default deny incoming
   ufw default allow outgoing
   ufw allow from <IP quản trị> to any port 22 proto tcp
   ufw allow 80,443/tcp
   ufw enable
   ```
   Kiểm: `ufw status verbose` ra `Default: deny (incoming), allow (outgoing)` và đúng bốn luật.
   Cổng 22 để mở cho mọi IP nếu IP quản trị động, nhưng phải bật fail2ban ở bước 4 trước khi mở.

4. **fail2ban cho SSH.**
   ```
   apt install -y fail2ban
   printf '[sshd]\nenabled = true\nmaxretry = 4\nfindtime = 10m\nbantime = 1h\n' \
     > /etc/fail2ban/jail.d/sshd.local
   systemctl enable --now fail2ban
   ```
   Kiểm: `fail2ban-client status sshd` có mục `Currently banned`.

5. **Cập nhật bảo mật tự động.**
   ```
   apt install -y unattended-upgrades
   dpkg-reconfigure -plow unattended-upgrades
   ```
   Kiểm: `apt-config dump APT::Periodic::Unattended-Upgrade` ra `"1"`. Đặt
   `Unattended-Upgrade::Automatic-Reboot "false"` và tự hẹn giờ khởi động lại, vì reboot tự động
   giữa đêm làm app chết mà không ai biết.

6. **Đồng hồ.**
   ```
   timedatectl set-ntp true
   ```
   Kiểm: `timedatectl show -p NTPSynchronized --value` ra `yes`. Lệch giờ làm chứng chỉ và
   chữ ký token sai, và làm log không đối chiếu được.

7. **Cài gói tối thiểu.** nginx, runtime, `curl`, `fail2ban`, `unattended-upgrades`, `certbot`.
   Không cài trình biên dịch, không cài `git` nếu không cần kéo mã trên máy chủ.

8. **Tạo user app và cây thư mục.** `--user-group` là bắt buộc: thiếu nó thì trên máy có
   `USERGROUPS_ENAB no`, nhóm `app` không được tạo và mọi lệnh `-g app` ngay dưới sẽ hỏng.
   ```
   useradd --system --user-group --home-dir /srv/app --shell /usr/sbin/nologin app
   install -d -o root -g app -m 0755 /srv/app /srv/app/releases
   install -d -o app  -g app -m 0750 /srv/app/shared /srv/app/shared/uploads /var/lib/app
   install -d -o app  -g adm -m 0750 /var/log/app
   install -d -o root -g app -m 0755 /etc/app
   ```
   Kiểm: `getent group app` phải có; `ls -ld /srv/app /srv/app/releases /etc/app` đúng chủ và
   quyền như trên.

9. **Bí mật ra khỏi repo, vào file.**
   ```
   install -o root -g app -m 0640 /dev/null /etc/app/app.env
   ```
   Nội dung file là các dòng `KHOÁ=giá_trị`. Kiểm: `stat -c '%a %U:%G' /etc/app/app.env` ra
   `640 root:app`; `git -C <repo> grep -nE 'SECRET|PASSWORD|PRIVATE KEY'` không ra gì.

10. **Dựng nginx giai đoạn 1, chỉ cổng 80, rồi xin chứng chỉ.** Phải theo thứ tự này:
    `certbot --nginx` cần sẵn một server block mang đúng `server_name`, mà block có TLS thì chưa
    dựng được vì chưa có chứng chỉ. Vì vậy cổng 80 trước, chứng chỉ sau, TLS cuối.
    ```
    mkdir -p /var/www/html
    cat >/etc/nginx/sites-available/app.conf <<'CONF'
    server {
        listen 80;
        listen [::]:80;
        server_name vidu.com www.vidu.com;
        server_tokens off;
        location ^~ /.well-known/acme-challenge/ { root /var/www/html; }
        location / { return 301 https://$host$request_uri; }
    }
    CONF
    ln -sf /etc/nginx/sites-available/app.conf /etc/nginx/sites-enabled/app.conf
    rm -f /etc/nginx/sites-enabled/default
    nginx -t && systemctl reload nginx
    ```
    Kiểm giai đoạn 1 trước khi xin chứng chỉ — bỏ qua bước này là chờ 10 phút rồi mới thấy lỗi
    `unauthorized` khó hiểu:
    ```
    printf 'phe-thu\n' >/var/www/html/.well-known/acme-challenge/phe-thu
    curl -s http://vidu.com/.well-known/acme-challenge/phe-thu    # phải in ra: phe-thu
    ```
    Ra đúng `phe-thu` thì mới xin chứng chỉ:
    ```
    certbot certonly --webroot -w /var/www/html \
      -d vidu.com -d www.vidu.com --agree-tos -m admin@vidu.com
    certbot renew --dry-run
    ```
    Kiểm: `openssl s_client -connect vidu.com:443 -servername vidu.com </dev/null 2>/dev/null \
    | openssl x509 -noout -enddate` ra ngày hết hạn còn hơn 60 ngày; `renew --dry-run` chạy sạch;
    `systemctl list-timers | grep certbot` có mục.

11. **Đặt cấu hình nginx đầy đủ** từ `templates/nginx-site.conf`, sửa `server_name`, đường dẫn
    chứng chỉ, cổng nội bộ. Lúc này chứng chỉ đã có nên khối 443 nạp được.
    ```
    nginx -t && systemctl reload nginx
    ```
    Kiểm: `nginx -t` ra `syntax is ok` và `test is successful`. Lỗi thì **không** reload, vì
    reload với cấu hình hỏng làm sập site đang chạy.

12. **Đặt unit systemd** từ `templates/app.service` vào `/etc/systemd/system/app.service`.
    ```
    systemctl daemon-reload && systemctl enable --now app
    systemctl status app --no-pager
    ```
    Kiểm: `active (running)`, và `ps -o user= -p $(systemctl show -p MainPID --value app)` ra
    `app`, không phải `root`.

13. **Kiểm lần cuối bằng script.**
    ```
    bash scripts/kiem-tra-may-chu.sh
    bash scripts/kiem-tra-sau-deploy.sh https://vidu.com
    ```
    Cả hai phải không còn dòng `HỎNG`.

## 5. Cấu trúc thư mục và quyền trên máy chủ

```
/srv/app/releases/2026-12-13T04-15-02-137Z/   root:app  0755  mã, chỉ đọc với app
/srv/app/releases/2026-12-12T09-02-11-004Z/   root:app  0755  bản trước, giữ để quay lui
/srv/app/current -> releases/2026-12-13T04-15-02-137Z      symlink, đổi bằng một lệnh
/srv/app/shared/uploads/                  app:app   0750  dữ liệu người dùng, ngoài bản phát hành
/etc/app/app.env                          root:app  0640  bí mật, app đọc được, người khác không
/var/lib/app/                             app:app   0750  dữ liệu app ghi ra
/var/log/app/                             app:adm   0750  log, systemd-journal và adm đọc được
```

Nguyên tắc: mã do `root` sở hữu, app chỉ đọc. Kẻ ngoài thả được webshell cũng không sửa được mã,
và lần phát hành sau xoá sạch thứ nó thả vào. Thư mục app ghi được nằm ngoài `current`.

## 6. Phát hành

### 6.0 Năm cổng, chạy theo thứ tự, cổng nào trượt thì dừng

| Cổng | Nội dung | Trượt thì |
|:---|:---|:---|
| A | CI xanh: test, lint, audit phụ thuộc không có lỗi mức high | không tạo artifact |
| B | artifact có sha256, không chứa `.env`, `.git`, khoá | không tải lên máy chủ |
| C | sao lưu DB xong trước khi chạy migration | không chạy migration |
| D | kiểm sức khoẻ đạt sau khi chuyển symlink | tự quay lui (script làm) |
| E | kiểm bảo mật đạt sau khi phát hành | quay lui, không chờ "chắc là ổn" |

### 6.1 Chuẩn bị artifact (trên máy build, không phải trên production)

```
git archive --format=tar.gz --prefix= -o app-$(git rev-parse --short HEAD).tar.gz HEAD
tar -tzf app-<sha>.tar.gz | grep -E '(^|/)\.(env|git)' && echo "DỪNG: artifact có file cấm"
sha256sum app-<sha>.tar.gz
```

Build trên CI, không build trên máy chủ: máy chủ production không cần trình biên dịch, và mỗi
công cụ build trên đó là một bề mặt tấn công thêm.

### 6.2 Đưa lên máy chủ

```
scp app-<sha>.tar.gz deploy@IP:/tmp/
ssh deploy@IP
sudo /srv/app/bin/phat-hanh.sh /tmp/app-<sha>.tar.gz <sha256>
```

Script `scripts/phat-hanh.sh` (đặt ở `/srv/app/bin/`, chủ `root:root`, quyền `0750`) làm đúng
trình tự: khoá chống chạy chồng → kiểm sha256 → giải nén vào `releases/<thời điểm>` → kiểm file
cấm → `chown root:app`, `chmod` chỉ đọc → chuyển symlink → `systemctl restart` → kiểm sức khoẻ 20
lần, mỗi lần cách 2 giây → không đạt thì tự quay lui → giữ 5 bản gần nhất.

Tên bản có mili giây (`2026-12-13T04-15-02-137Z`) để hai lần phát hành sát nhau không đụng tên và
vẫn sắp xếp được. Trượt kiểm sức khoẻ thì script quay lui, rồi **thoát với mã 1** — không bao giờ
in "Xong" cho một bản vừa bị bỏ. Trạng thái thật nằm ở `/srv/app/deploy.log`, mỗi dòng một sự kiện.

### 6.3 Migration cơ sở dữ liệu

Migration phải tương thích ngược với bản đang chạy: thêm cột thì cho phép null hoặc có giá trị
mặc định, đổi tên cột thì làm hai lần phát hành (thêm cột mới, ghi cả hai, bỏ cột cũ ở lần sau).
Quay lui mã mà dữ liệu đã đổi theo kiểu không tương thích là mất dữ liệu, không phải rollback.

Trước migration: `pg_dump -Fc <db> > /var/backups/<db>-$(date -u +%FT%TZ).dump` và kiểm file dump
có kích thước hợp lý. Không xoá bản dump đó trong 7 ngày.

### 6.4 Thông báo và theo dõi

Trước khi chuyển symlink: báo giờ và phạm vi. Sau khi xong: theo dõi 15 phút — mã 5xx trong log,
độ trễ, số kết nối, log xác thực. 15 phút yên tĩnh rồi mới coi là xong.

## 7. Kiểm sau deploy (bắt buộc)

```
bash scripts/kiem-tra-sau-deploy.sh https://vidu.com
```

Script kiểm từ bên ngoài, đúng góc nhìn kẻ tấn công: chuyển hướng HTTP, phiên bản TLS, hạn chứng
chỉ, header bảo mật, header lộ phiên bản, 18 đường dẫn nhạy cảm, method `TRACE`, endpoint sức khoẻ.
Mã thoát khác 0 khi có dòng `HỎNG`.

Script không kiểm được những thứ sau, phải làm tay:

1. Đăng nhập, xem `Set-Cookie` có đủ `Secure`, `HttpOnly`, `SameSite`.
2. Upload một file sai loại, xem app từ chối hay nhận.
3. Gửi `../../etc/passwd` vào mọi tham số nhận đường dẫn.
4. Gửi một URL do người dùng nhập vào tính năng tải nội dung từ xa, phải bị chặn ở dải nội bộ.
5. Gọi một endpoint với token `alg:none` hoặc token hết hạn.
6. Đọc log 5xx: không có stack trace, không có chuỗi kết nối, không có token.

Kiểm máy chủ từ bên trong bằng `scripts/kiem-tra-may-chu.sh`: SSH, tường lửa, cổng đang nghe, user
của tiến trình, quyền file bí mật, sandbox của unit, cập nhật tự động, hẹn giờ gia hạn chứng chỉ.

## 8. Quay lui

```
sudo /srv/app/bin/phat-hanh.sh --quay-lui
```

Hoặc làm tay, ba lệnh:

```
sudo ln -sfn releases/<bản trước> /srv/app/.current.tmp
sudo mv -Tf /srv/app/.current.tmp /srv/app/current
sudo systemctl restart app && curl -fsS http://127.0.0.1:3000/healthz
```

Quay lui xong phải kiểm lại bằng `scripts/kiem-tra-sau-deploy.sh` và ghi vào nhật ký phát hành:
giờ, bản bị bỏ, lý do. Bản bị bỏ giữ lại, không xoá, để còn đọc log và tái hiện.

Dữ liệu: nếu migration đã chạy và không tương thích ngược, quay lui mã sẽ hỏng dữ liệu. Lúc đó
đường lui là khôi phục bản dump ở 6.3, và phải nói rõ với người dùng là mất dữ liệu phát sinh
sau mốc dump.

## 9. Sự cố: nghi bị xâm nhập

Mục tiêu 15 phút đầu là giữ bằng chứng và cắt đường vào, không phải dọn dẹp.

1. **Ghi giờ bắt đầu và mọi lệnh mình chạy** vào một file, kể cả lệnh chỉ đọc. Sau này đó là
   timeline.
2. **Cắt đường vào, không xoá gì:** `ufw allow from <IP quản trị> to any port 22`, `ufw deny 80,443`,
   hoặc dừng site trong nginx. Không `rm` file lạ, không kill tiến trình lạ trước khi chụp lại.
3. **Chụp bằng chứng:** ảnh máy (snapshot của nhà cung cấp), `ps auxf`, `ss -lntup`,
   `systemctl list-units --failed`, `crontab -l` của mọi user, `/etc/cron.d/*`, `~/.ssh/authorized_keys`
   của mọi user, `journalctl --since "24 hours ago"`, toàn bộ `/var/log`.
4. **Xoay mọi bí mật** đã từng nằm trên máy: khoá SSH, khoá API, mật khẩu DB, secret JWT, khoá
   thanh toán. Đổi ở nơi cấp, không chỉ đổi trên máy.
5. **Thay máy, không sửa máy.** Dựng máy mới từ ảnh gốc, dựng lại theo mục 4, phát hành bản đã biết
   là sạch, chuyển DNS. Máy bị xâm nhập ở mức root thì không có cách nào chứng minh đã sạch.
6. **Tìm đường vào** bằng chính bảng ở mục 3: đối chiếu từng dòng với log. Ghi lại lỗ hổng nào bị
   dùng, vá đúng chỗ đó trước khi mở lại dịch vụ.
7. **Báo người dùng** phạm vi ảnh hưởng thật: dữ liệu gì, của ai, khoảng thời gian nào. Nếu có dữ
   liệu cá nhân thì đây là nghĩa vụ pháp lý, không phải lựa chọn.

## 10. Những việc không làm

| Không làm | Vì sao |
|:---|:---|
| `git pull` trên production | mã trên máy chủ thành thứ không tái tạo được; build ở CI |
| sửa tay file trên máy chủ | lần phát hành sau xoá mất, và không ai biết đã sửa gì |
| deploy bằng root | một lỗi ở app thành toàn quyền máy |
| `chmod -R 777` để "cho nhanh" | mọi user trên máy ghi được vào mã |
| `.env` trong repo hoặc trong artifact | khoá vào lịch sử git thì phải coi như đã lộ, phải xoay |
| mở 3306/5432/6379 ra Internet | bị quét trong vài giờ, brute force trong vài ngày |
| `docker run -p 8080:8080` không có IP | Docker ghi luật iptables riêng, ufw không chặn được |
| bật HSTS trước khi HTTPS chạy ổn | trình duyệt khoá cứng 1 năm, không có nút huỷ phía máy chủ |
| đặt `MemoryDenyWriteExecute=yes` cho Node/JVM/.NET | JIT cần bộ nhớ thực thi, app chết ngay khi khởi động |
| phát hành thứ chưa qua cổng A | sửa trên production là đắt nhất trong mọi cách sửa |
| đặt `root@<ip>` làm nhãn lựa chọn trong thẻ hỏi | người dùng bấm vào nhãn, nhận lại đúng chuỗi mẫu, và không có địa chỉ nào để kết nối |
| đưa mật khẩu vào `sshpass -p`, `echo | ssh`, hay tham số lệnh | nằm trong lịch sử shell và trong `ps` của mọi user trên máy |
| hỏi lại câu người dùng vừa bỏ trống | họ bỏ trống là đã trả lời; hỏi lại là lý do phổ biến nhất khiến họ đóng phiên |

## 11. Tệp kèm

| Tệp | Dùng khi nào |
|:---|:---|
| `templates/nginx-site.conf` | đặt ở `/etc/nginx/sites-available/app.conf`, sửa ba chỗ: `server_name`, đường dẫn chứng chỉ, cổng nội bộ |
| `templates/app.service` | đặt ở `/etc/systemd/system/app.service`, sửa `Description`, `ExecStart`, `EnvironmentFile` |
| `templates/ssh-hardening.conf` | đặt ở `/etc/ssh/sshd_config.d/00-hardening.conf`, sửa `AllowUsers` |
| `scripts/phat-hanh.sh` | phát hành: `phat-hanh.sh <artifact.tar.gz> [sha256]`, quay lui: `phat-hanh.sh --quay-lui` |
| `scripts/kiem-tra-sau-deploy.sh` | sau mỗi lần phát hành, kiểm từ ngoài vào |
| `scripts/kiem-tra-may-chu.sh` | kiểm cấu hình máy chủ từ bên trong, chạy sau mục 4 và mỗi tháng |
| `scripts/kiem-tra-dau-vao.sh` | ngay sau thẻ hỏi ở mục 2: kiểm `vps` và `du_an` có dùng được thật không, tách ra `USER`/`HOST`/`CONG` |

Biến môi trường của `phat-hanh.sh`: `APP_DIR` (mặc định `/srv/app`), `APP_USER` (`app`),
`SERVICE` (`app`), `HEALTH_URL` (`http://127.0.0.1:3000/healthz`), `KEEP_RELEASES` (`5`),
`HEALTH_RETRIES` (`20`). Đổi ở `/etc/systemd/system` hay script gọi, đừng sửa thẳng trong script.

### 11.1 Đã kiểm những gì, và chưa kiểm những gì

Ba script đã chạy trong container Ubuntu 24.04: cú pháp `bash -n`, phát hành thật, quay lui thật,
từ chối artifact có `.env` và có khoá riêng, dọn bản cũ, hai lần phát hành sát nhau, restart hỏng,
nhật ký. Ba template đã kiểm bằng chương trình thật: `nginx -t` và chạy nginx thật (301, 403 cho
`/.git/HEAD` `/.env` `/.bak`, 405 cho TRACE, đủ header), `sshd -t`, `systemd-analyze verify`.
Hai script kiểm đã thử cả hai chiều: bắt đúng 9 lỗi trên máy cấu hình sai, và báo ĐẠT trên máy
dựng bằng template này. `kiem-tra-dau-vao.sh` đã thử 22 trường hợp: chặn `root@<ip>` còn nguyên
chỗ mẫu, chặn đường dẫn không có thật, chặn cổng 99999, và tách đúng `USER`/`HOST`/`CONG` cho cả
dạng `user@ip`, `user@ip:cổng`, tên miền, và địa chỉ không có `user@`.

Chưa kiểm, phải tự xác nhận trên máy thật: `ufw`, `fail2ban`, `certbot`, `timedatectl`,
`unattended-upgrades`, và `systemd` chạy thật (container chỉ stub được `systemctl`). Ba thứ này
khác nhau giữa các bản Ubuntu, nên đừng tin phép kiểm của script thay cho lần chạy đầu tiên.

`ssl_stapling` cố ý không bật: Let's Encrypt đã bỏ OCSP nên chứng chỉ không còn responder URL,
bật lên chỉ sinh cảnh báo `ssl_stapling ignored` mỗi lần `nginx -t`.

## 12. Bàn giao

Báo cho người dùng đúng tám dòng, không hơn:

```
VPS:                 deploy@203.0.113.10:22
Dự án đã đẩy:        /path/to/du-an → /srv/app
Tên miền:            vidu.com
Bản đang chạy:       2026-12-13T04-15-02-137Z (sha256 <8 ký tự đầu>)
Cổng mở:             22 (chỉ IP quản trị), 80, 443
Bí mật:              /etc/app/app.env, 640 root:app
Đường lui:           sudo /srv/app/bin/phat-hanh.sh --quay-lui
Kiểm bảo mật:        scripts/kiem-tra-sau-deploy.sh — 0 HỎNG, <n> CẢNH BÁO
```

Cảnh báo còn lại phải nêu kèm lý do, không giấu trong log. Phiên làm việc ghi ở
`.dsh/deploy-session.json` (không có mật khẩu) để lần sau chỉ cần xác nhận một câu.

Dòng "Dự án đã đẩy" không chỉ là thông tin: nó là thứ duy nhất chứng minh đúng thư mục nào đã lên
máy nào, và là chỗ để lần ra khi hai dự án cùng tên nằm trên một VPS.

## 13. Liên hệ 4S

Script trong skill này theo `4s` cấp full: mỗi script một việc (`S1`), log lỗi kèm tên module dạng
`[module.ham]` (`S4`), lỗi là giá trị trả về chứ không nuốt (`S4`), không có nhánh cho tình huống
không tồn tại. Khi sửa script: đọc `4s` trước, giữ nguyên cách đặt tên và cách log.
