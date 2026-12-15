# Dựng máy từ số 0 — runbook B1…B13

Dùng khi: B0 trả `SACH`, hoặc `LA` đã rõ và người dùng xác nhận, và máy chưa có cấu trúc của skill.
Trả về: máy dựng xong, mười ba phép kiểm đạt — rồi `phat-hanh.md`.

Mười ba bước, đúng thứ tự này. Mỗi bước ghi bốn thứ: ai làm, lệnh, phép kiểm, hỏng thì đọc ở đâu.
Bước nào chưa đạt phép kiểm thì không sang bước sau. Mã bước được dùng lại ở các tài liệu khác,
nên không đổi số.

| Ký hiệu | Nghĩa |
|:---|:---|
| `agent` | agent tự chạy bằng user `deploy`, không cần thêm quyền |
| `root` | phải qua `sudo`; đây là quyền của máy, không phải quyền của agent |
| `bạn` | người dùng phải làm: mua tên miền, trỏ DNS, mở quyền truy cập, xác nhận |

`sudo` trong phiên SSH không có TTY sẽ đòi mật khẩu rồi treo tới hết giờ. Gặp cảnh đó thì dùng
`ssh -t` để có TTY, hoặc xin một luật `NOPASSWD` hẹp đúng lệnh cần. Không lặp lại lệnh treo để
"thử lại" — mỗi lần treo là một lần chờ vô ích và không có thông tin mới.

Trước khi chọn cách nâng quyền nào, đọc `nang-quyen.md`: ba tầng quyền (khoá SSH ≠ `sudo` ≠ quyền
file), bốn đường từ hẹp tới rộng, và vì sao `NOPASSWD` cho `cat *` tương đương quyền root.

## B1 — Tạo user vận hành, cấm root đăng nhập. `root`

```
adduser --disabled-password --gecos "" deploy
usermod -aG sudo deploy
```

Kiểm: `id deploy` có nhóm `sudo`.

Hỏng: `adduser` báo user đã tồn tại nghĩa là phiên trước đã làm bước này. Đọc `buoc_da_xong`
trong tệp phiên trước khi làm lại.

`--disabled-password` là lựa chọn **có hậu quả**: tài khoản không có mật khẩu trong `/etc/shadow`,
nên `sudo` hỏi mật khẩu và mọi mật khẩu đều sai — kể cả mật khẩu root. Phải chọn một trong hai, và
nói ra với người dùng ngay ở bước này: hoặc đặt mật khẩu cho tài khoản (`passwd deploy`), hoặc đi
đường không cần `sudo` (nhóm ghi, hoặc `NOPASSWD` hẹp). Bốn đường và giá của từng đường:
`nang-quyen.md`.

## B2 — Khoá SSH bằng khoá, tắt mật khẩu. `bạn` + `root`

Bước này là bước duy nhất trong skill có thể **khoá mọi người ra ngoài máy**. Thứ tự không đổi được:

1. `ssh-copy-id` khoá công khai cho user sẽ dùng, từ máy của bạn.
2. Kiểm bằng đúng khoá đó, đúng user đó:
   `ssh -o BatchMode=yes -o IdentitiesOnly=yes -i ~/.ssh/<khoá> deploy@IP 'id'` phải ra `uid=`.
   **Chưa ra `uid=` thì dừng, chưa được làm bước 3.**
3. Mở một phiên SSH thứ hai, để nguyên.
4. Đặt `/etc/ssh/sshd_config.d/00-hardening.conf` (mẫu: `templates/ssh-hardening.conf`), rồi:

   ```
   sshd -t && systemctl reload ssh
   sshd -T | grep -Ei '^(passwordauthentication|permitrootlogin|kbdinteractiveauthentication|allowusers)'
   ```

5. Mở phiên **thứ ba** bằng khoá sau khi reload. Ra được `uid=` thì mới đóng phiên cũ.

Kiểm: ba dòng đầu ra `no`, `no`, `no`, và `allowusers` có tên user của bạn.

Hỏng: `sshd -t` báo lỗi là cấu hình chưa được nạp, nên phiên hiện tại vẫn an toàn — sửa file rồi
chạy lại, đừng reload bằng `systemctl restart` khi `-t` còn đỏ.

Hỏng nặng hơn, và đã xảy ra thật: tắt `PasswordAuthentication` khi khoá **chưa** nằm trong
`authorized_keys`. Dấu hiệu là `Permission denied (publickey)` cho mọi user, và
`BadAuthenticationType: allowed types: ['publickey']` khi thử bằng mật khẩu. Lúc đó không còn đường
vào qua SSH — đọc `mat-duong-vao.md` trước khi làm bất cứ gì khác.

## B3 — Đóng tường lửa, mặc định chặn vào. `root`

```
ufw default deny incoming
ufw default allow outgoing
ufw allow from <IP quản trị> to any port 22 proto tcp
ufw allow 80,443/tcp
ufw enable
```

Kiểm: `ufw status verbose` ra `Default: deny (incoming), allow (outgoing)` và đúng bốn luật.

Hỏng: bật `ufw enable` qua SSH mà quên luật 22 là tự khoá mình ra ngoài. Cổng 22 mở cho mọi IP khi
IP quản trị động, nhưng phải làm B4 trước khi mở rộng như vậy.

## B4 — fail2ban cho SSH. `root`

```
apt install -y fail2ban
printf '[sshd]\nenabled = true\nmaxretry = 4\nfindtime = 10m\nbantime = 1h\n' \
  > /etc/fail2ban/jail.d/sshd.local
systemctl enable --now fail2ban
```

Kiểm: `fail2ban-client status sshd` có mục `Currently banned`.

Hỏng: dịch vụ tên `ssh` hay `sshd` khác nhau giữa các bản Ubuntu. `systemctl list-units
--type=service | grep -i ssh` để biết tên thật, rồi sửa `[sshd]` cho khớp.

## B5 — Cập nhật bảo mật tự động. `root`

```
apt install -y unattended-upgrades
dpkg-reconfigure -plow unattended-upgrades
```

Kiểm: `apt-config dump APT::Periodic::Unattended-Upgrade` ra `"1"`. Đặt
`Unattended-Upgrade::Automatic-Reboot "false"` và tự hẹn giờ khởi động lại, vì reboot tự động
giữa đêm làm app chết mà không ai biết.

## B6 — Đồng hồ. `root`

```
timedatectl set-ntp true
```

Kiểm: `timedatectl show -p NTPSynchronized --value` ra `yes`. Lệch giờ làm chứng chỉ và chữ ký
token sai, và làm log không đối chiếu được.

## B7 — Cài gói tối thiểu. `root`

nginx, runtime, `curl`, `fail2ban`, `unattended-upgrades`, `certbot`. Không cài trình biên dịch,
không cài `git` nếu không cần kéo mã trên máy chủ.

Hỏng: mỗi gói thêm là một bề mặt thêm. Thấy mình đang cài `build-essential` để "cho chắc" là dấu
hiệu build đang chạy sai chỗ — build ở máy bạn hoặc ở CI.

## B8 — Tạo user app và cây thư mục. `root`

`--user-group` là bắt buộc: thiếu nó thì trên máy có `USERGROUPS_ENAB no`, nhóm `app` không được
tạo và mọi lệnh `-g app` ngay dưới sẽ hỏng.

```
useradd --system --user-group --home-dir /srv/app --shell /usr/sbin/nologin app
install -d -o root -g app -m 0755 /srv/app /srv/app/releases
install -d -o app  -g app -m 0750 /srv/app/shared /srv/app/shared/uploads /var/lib/app
install -d -o app  -g adm -m 0750 /var/log/app
install -d -o root -g app -m 0755 /etc/app
```

Kiểm: `getent group app` phải có; `ls -ld /srv/app /srv/app/releases /etc/app` đúng chủ và
quyền như trên.

Hỏng: `install -d` trên thư mục đã tồn tại thì không đổi chủ cũ. Muốn sửa quyền đã lỡ đặt thì
`chown`/`chmod` tường minh, đừng chạy lại `install -d` rồi tưởng đã đổi.

## B9 — Bí mật ra khỏi repo, vào file. `root`

```
install -o root -g app -m 0640 /dev/null /etc/app/app.env
```

Nội dung file là các dòng `KHOÁ=giá_trị`. Kiểm: `stat -c '%a %U:%G' /etc/app/app.env` ra
`640 root:app`; `git -C <repo> grep -nE 'SECRET|PASSWORD|PRIVATE KEY'` không ra gì.

Hỏng: ghi bằng `cat > /etc/app/app.env` sẽ bị từ chối hoặc để lại file `root:root 0600`, và app
đọc không được. Dùng `sudo install -m 0640 -o root -g app /tmp/app.env /etc/app/app.env` để đặt
đúng chủ trong một lệnh.

## B10 — Dựng nginx giai đoạn 1, chỉ cổng 80, rồi xin chứng chỉ. `root`

Phải theo thứ tự này: `certbot --webroot` cần đọc được file thử qua cổng 80, mà khối TLS thì chưa
dựng được vì chưa có chứng chỉ. Vì vậy cổng 80 trước, chứng chỉ sau, TLS cuối.

```
sudo install -o root -g root -m 0644 templates/nginx-giai-doan-1.conf \
  /etc/nginx/sites-available/app.conf
sudo ln -sfn /etc/nginx/sites-available/app.conf /etc/nginx/sites-enabled/app.conf
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t && sudo systemctl reload nginx
```

Kiểm giai đoạn 1 trước khi xin chứng chỉ — bỏ qua bước này là chờ 10 phút rồi mới thấy lỗi
`unauthorized` khó hiểu:

```
install -d /var/www/html/.well-known/acme-challenge
echo phe-thu >/var/www/html/.well-known/acme-challenge/phe-thu
curl -s http://vidu.example/.well-known/acme-challenge/phe-thu    # phải in ra: phe-thu
```

Ra đúng `phe-thu` thì mới xin chứng chỉ:

```
certbot certonly --webroot -w /var/www/html \
  -d vidu.example -d www.vidu.example --agree-tos -m admin@example.com
certbot renew --dry-run
```

Kiểm: `openssl s_client -connect vidu.example:443 -servername vidu.example </dev/null 2>/dev/null \
| openssl x509 -noout -enddate` ra ngày hết hạn còn hơn 60 ngày; `renew --dry-run` chạy sạch;
`systemctl list-timers | grep certbot` có mục.

Hỏng: `curl` không ra `phe-thu` thì **dừng**, đừng xin chứng chỉ. Nguyên nhân thường là DNS chưa
trỏ về máy này, hoặc `server_name` trong file không khớp tên miền đang gọi.

## B11 — Đặt cấu hình nginx đầy đủ. `root`

Từ `templates/nginx-site.conf`, sửa `server_name`, đường dẫn chứng chỉ, cổng nội bộ. Lúc này
chứng chỉ đã có nên khối 443 nạp được.

```
sudo install -o root -g root -m 0644 templates/nginx-site.conf \
  /etc/nginx/sites-available/app.conf
sudo nginx -t && sudo systemctl reload nginx
```

Kiểm: `nginx -t` ra `syntax is ok` và `test is successful`. Lỗi thì **không** reload, vì reload
với cấu hình hỏng làm sập site đang chạy.

## B12 — Đặt unit systemd và script phát hành. `root`

Từ `templates/app.service` vào `/etc/systemd/system/app.service`, và `scripts/phat-hanh.sh` vào
`/srv/app/bin/`. Thiếu script này thì đường lui ở `phat-hanh.md` không chạy được: nó là đường lui
duy nhất có sẵn trên máy, và nó phải do `root` sở hữu để app không sửa được nó.

```
sudo install -d -o root -g root -m 0750 /srv/app/bin
sudo install -o root -g root -m 0750 scripts/phat-hanh.sh /srv/app/bin/phat-hanh.sh
sudo install -o root -g root -m 0644 templates/app.service /etc/systemd/system/app.service
sudo systemctl daemon-reload && sudo systemctl enable --now app
systemctl status app --no-pager
```

Kiểm: `active (running)`, và `ps -o user= -p $(systemctl show -p MainPID --value app)` ra
`app`, không phải `root`. Kiểm script: `test -x /srv/app/bin/phat-hanh.sh && echo co` ra `co`.

Hỏng: app thoát ngay với `status=226/NAMESPACE` hoặc `EPERM` là sandbox chặt hơn app cần. Nới
từng dòng trong unit, mỗi lần một dòng, rồi `daemon-reload` và `restart`. Đừng bỏ cả khối sandbox
rồi để đó.

## B13 — Kiểm lần cuối bằng script. `agent`

```
bash scripts/kiem-tra-may-chu.sh
bash scripts/kiem-tra-sau-deploy.sh https://vidu.example
```

Cả hai phải không còn dòng `HỎNG`.

Hỏng: script exit khác 0 khi có dòng `HỎNG`. Sửa đúng chỗ nó chỉ, chạy lại, đừng chuyển sang
bước sau với một dòng `HỎNG` còn treo.

Bước này xong thì ghi bàn giao theo `ban-giao.md`. Chưa có `/srv/app/BAN-GIAO.md` là chưa xong,
kể cả khi mười ba bước trên đã đạt hết.

## Máy đã có app thì không dựng lại `/srv/app`

VPS mua sẵn, hoặc máy đang chạy site thật, thường có `/opt/<dự án>` với chủ là user dịch vụ và unit
`User=<user-dịch-vụ>`. Khi gặp cấu trúc đó: không đổi chủ cây web (app phải là chủ để app ghi được),
không di chuyển sang `/srv/app` giữa chừng (đường lui và bàn giao đang trỏ vào đường dẫn cũ), và cấp
quyền ghi bằng **nhóm + `setgid`** thay vì cấp root. Công thức bốn dòng và cách kiểm:
`nang-quyen.md` mục 9.

Cây thư mục chuẩn, chủ và quyền: `cau-hinh.md`. Nguyên tắc: mã do root sở hữu, app chỉ đọc; thư mục
app ghi được nằm ngoài `current`.
