# G3 — triển khai `T1…T10`

Dùng khi: G1 và G2 đã có kết luận; nếu G1 khác `DU_TIEU_CHUAN` thì người dùng đã nói `huong=`.
Trả về: app chạy bằng user riêng, sau nginx có TLS, phát hành được không cần mật khẩu root, có
đường lui đã thử.

Đúng thứ tự này. Bước nào chưa đạt phép kiểm thì không sang bước sau. Mười bước, không phải mười
gợi ý: mỗi bước có lệnh, có phép kiểm, và có chỗ nói hỏng thì đọc đâu.

Đường `B` (gia cố tại chỗ) chạy cùng danh sách, trừ `T5` (`/srv/app` đã có) và `T9` (phát hành bản
đang chạy). Đường `A` chạy đủ mười bước.

Máy trắng (`MAY_TRANG`) là đường `A`. Trước `T1`, người dùng đã nhận **danh sách thay đổi** và đã
trả lời: mẫu thông báo, bảng thay đổi từng bước, cái gì không lùi được ở `09-thay-doi-tren-may.md`;
tệp trạng thái có `may_trang=xac-nhan` hoặc `may_trang=dong-be-mat`. Chưa có thì `T1` chưa chạy.

## T1 — tài khoản vận hành

```
adduser --disabled-password --gecos "" deploy
install -d -m 0700 -o deploy -g deploy /home/deploy/.ssh
```

Khoá công khai đẩy từ máy bạn, không tạo trên máy chủ:

```
ssh-keygen -t ed25519 -a 100 -C "deploy@<tên-máy>" -f ~/.ssh/deploy_ed25519   # nếu chưa có
ssh root@<host> 'cat >> /home/deploy/.ssh/authorized_keys' < ~/.ssh/deploy_ed25519.pub
ssh root@<host> 'chown deploy:deploy /home/deploy/.ssh/authorized_keys && chmod 0600 /home/deploy/.ssh/authorized_keys'
```

**Kiểm** — mở **phiên thứ hai**, không đóng phiên đang mở:

```
ssh -i ~/.ssh/deploy_ed25519 deploy@<host> 'id && ls -ld ~/.ssh'
```

Ra `uid=…(deploy)` và `drwx------`. Chưa ra thì chưa sang T2.

**Hỏng**: `Permission denied` → khoá chưa vào đúng tệp, sai quyền, hoặc `deploy` bị khoá đăng nhập
(`usermod -U deploy` không cần, khoá mật khẩu không khoá khoá công khai). `passwd -S deploy` phải
ra `L` — khoá mật khẩu là đúng ý, không phải lỗi.

## T2 — khoá SSH

```
cp templates/ssh-hardening.conf /etc/ssh/sshd_config.d/00-hardening.conf
sshd -t && systemctl reload ssh
```

Tệp mẫu đặt `PasswordAuthentication no`, `PermitRootLogin no`, `AuthenticationMethods publickey`,
`AllowUsers deploy`, `MaxAuthTries 3`, và tắt X11/forward/tunnel. `AllowUsers deploy` chỉ đúng khi
bạn chắc `deploy` là tài khoản duy nhất cần vào: thêm user khác sau này là thêm vào dòng đó, nếu
không họ mất đường vào mà không có cảnh báo.

fail2ban, cùng lúc:

```
apt-get install -y fail2ban
printf '[sshd]\nenabled = true\nmaxretry = 5\nfindtime = 10m\nbantime = 1h\n' > /etc/fail2ban/jail.d/sshd.local
systemctl enable --now fail2ban
fail2ban-client status sshd
```

**Kiểm**: phiên thứ hai vẫn vào được; `sshd -T | grep -E '^(permitrootlogin|passwordauthentication) '`
ra `no no`; `ss -lnt | grep :22` vẫn nghe.

**Hỏng**: mất cả hai phiên → `08-su-co.md` mục 1, dùng console của nhà cung cấp. Đây là bước duy
nhất tự khoá được mọi người ra ngoài, nên phép kiểm của nó là phiên thứ hai **trước khi** đóng
phiên thứ nhất.

## T3 — tường lửa

```
ufw default deny incoming
ufw default allow outgoing
ufw limit 22/tcp comment 'ssh'
ufw allow 80,443/tcp comment 'web'
ufw --force enable
ufw status verbose
```

**Kiểm**: `ufw status` ra `Status: active`, `Default: deny (incoming)`. Từ máy bạn:
`curl -m 3 -sI http://<ip>` phải trả lời (503 ở giai đoạn 1, 200/301 khi đã có TLS), còn một cổng
khác, ví dụ `nc -z <ip> 8080`, phải treo hoặc bị từ chối.

**Hỏng**: Docker cài sau này sẽ mở cổng vòng qua `ufw`. Nếu có Docker, mọi container phải bind
`127.0.0.1:<cổng>:<cổng>`, hoặc thêm luật vào chain `DOCKER-USER`. Kiểm bằng `docker ps` +
`ss -lntu` sau mỗi lần chạy container mới.

## T4 — vá lỗi, đồng hồ

```
apt-get update && apt-get -y upgrade
dpkg-reconfigure --priority=low unattended-upgrades     # chọn Yes
systemctl enable --now unattended-upgrades
apt-get install -y chrony
systemctl enable --now chrony
timedatectl
[ -f /var/run/reboot-required ] && reboot
```

**Kiểm**: `unattended-upgrade --dry-run -d 2>&1 | tail -5` không báo lỗi cấu hình;
`timedatectl | grep 'System clock synchronized'` ra `yes`; `/var/run/reboot-required` không còn.

**Hỏng**: máy không reboot được vì provider giữ phiên → dùng console, hoặc để cờ đó và ghi vào bàn
giao là "cần khởi động lại". Không được deploy lên kernel cũ quá 30 ngày mà không ghi lại.

## T5 — gói, user app, cây thư mục

```
apt-get install -y nginx certbot python3-certbot-nginx curl rsync
adduser --system --group --home /srv/app --shell /usr/sbin/nologin app
install -d -m 0755 -o root -g root /srv/app/releases /srv/app/incoming /srv/app/shared
install -d -m 0750 -o root -g app  /srv/app/shared/uploads
install -d -m 0750 -o root -g root /etc/app
chgrp app /srv/app/incoming && chmod 2775 /srv/app/incoming
install -m 0750 -o root -g root /dev/null /srv/app/bin/phat-hanh.sh   # rồi chép nội dung vào
```

`setgid` trên `incoming` để tệp `deploy` đẩy vào vẫn thuộc nhóm `app`, và script phát hành đọc được
mà không cần `sudo` cho việc chép.

**Kiểm**:

```
sudo -u deploy test -w /srv/app/incoming && echo 'incoming ghi được'
sudo -u app test -r /srv/app && echo 'app đọc được cây'
ls -ld /srv/app/incoming /srv/app/shared/uploads
```

## T6 — bí mật

Nội dung lấy từ sổ bí mật ở `BAO-CAO-REPO.md` mục 3, **bản mới** nếu bí mật từng lộ.

```
install -m 0640 -o root -g app /dev/null /etc/app/app.env
# soạn bằng editor, không gõ qua dòng lệnh:
#   vi /etc/app/app.env
```

Mẫu nội dung, đủ tên biến, không có giá trị mẫu:

```
APP_ENV=production
NODE_ENV=production
DEBUG=false
PORT=3000
DATABASE_URL=postgresql://app:<mật-khẩu-mới>@127.0.0.1:5432/app
SESSION_SECRET=<32 byte ngẫu nhiên>
```

**Kiểm**:

```
sudo -u app test -r /etc/app/app.env && echo 'app đọc được'
sudo -u deploy test -r /etc/app/app.env && echo 'LỘ: deploy đọc được' || echo 'deploy bị chặn'
stat -c '%a %U:%G' /etc/app/app.env        # 640 root:app
```

**Hỏng**: app không đọc được là app không khởi động — đó là lỗi đúng chiều, sửa bằng
`chown root:app` chứ không bằng `chmod 644`. Bí mật ghi vào `/etc/app/app.env` bằng lệnh có tham số
là bí mật đã vào `~/.bash_history`; nếu lỡ, `history -c` không đủ, phải xoay.

## T7 — nginx, TLS

Giai đoạn 1, chỉ cổng 80, để `certbot` có chỗ đặt thử thách:

```
cp templates/nginx-giai-doan-1.conf /etc/nginx/sites-available/app.conf
# sửa server_name và cổng nội bộ
ln -sf /etc/nginx/sites-available/app.conf /etc/nginx/sites-enabled/app.conf
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx
curl -sI http://<tên-miền> | head -1        # phải ra 200 hoặc 502, không ra timeout
```

`503` là đúng ở bước này: tệp mẫu giai đoạn 1 cố tình trả 503 vì app chưa chạy. `timeout` là sai —
nghĩa là DNS chưa trỏ về máy hoặc tường lửa còn chặn 80.

Chứng chỉ:

```
certbot --nginx -d <tên-miền> --redirect -m <email> --agree-tos --no-eff-email
systemctl list-timers | grep certbot
```

Giai đoạn 2, cấu hình đầy đủ:

```
cp templates/nginx-site.conf /etc/nginx/sites-available/app.conf
# sửa server_name, cổng nội bộ, đường dẫn upload nếu có
nginx -t && systemctl reload nginx
```

Tệp mẫu đã có: chuyển hướng 80 → 443, TLS 1.2+, header bảo mật, `client_max_body_size`, chặn tệp
ẩn và đuôi dữ liệu (`/.env`, `/.git`, `*.sql`, `*.bak`, `*.log`, `*.map`), chặn
`/phpmyadmin|/adminer|/backup|/dump`.

**Kiểm**: `curl -sI https://<tên-miền>` ra `200`; `curl -sI http://<tên-miền>` ra `301`;
`curl -sI https://<tên-miền>/.env` ra `403` hoặc `404`; `openssl s_client -connect <tên-miền>:443
-servername <tên-miền> </dev/null 2>/dev/null | openssl x509 -noout -dates` còn hạn > 30 ngày.

## T8 — unit systemd

```
cp templates/app.service /etc/systemd/system/app.service
# sửa Description, ExecStart, MemoryMax
systemctl daemon-reload
systemctl enable --now app
systemctl status app --no-pager
curl -fsS http://127.0.0.1:3000/healthz && echo ok
```

Unit mẫu đã có: `User=app`, `EnvironmentFile=/etc/app/app.env`, `Restart=on-failure`,
`NoNewPrivileges=yes`, `PrivateTmp=yes`, `ProtectSystem=strict`, `ProtectHome=yes`,
`ReadWritePaths=/var/lib/app /srv/app/shared`, `CapabilityBoundingSet=` (rỗng), `MemoryMax=1G`.

**Kiểm**:

```
ss -lntH | grep ':3000'                  # phải là 127.0.0.1:3000, không phải 0.0.0.0:3000
systemd-analyze security app --no-pager | tail -3
journalctl -u app -n 20 --no-pager
```

**Hỏng**: `ProtectSystem=strict` chặn ghi vào mọi nơi trừ `ReadWritePaths` — app ghi upload vào
`/srv/app/current/...` sẽ chết với `EROFS`. Đó là phát hiện, không phải lỗi cấu hình: sửa app trỏ
vào `/srv/app/shared/uploads` (G2 nhóm 9 đã bắt trường hợp này).

## T9 — đóng gói và phát hành

Trên máy bạn, trong thư mục dự án:

```
npm ci --omit=dev                 # hoặc: pip install -r requirements.txt --target .vendor
tar --exclude=.git --exclude=.env --exclude=.env.* --exclude='*.log' \
    --exclude=node_modules/.cache -czf app-$(date -u +%Y%m%dT%H%M%SZ).tar.gz .
sha256sum app-*.tar.gz > "$(ls -t app-*.tar.gz | head -1).sha256"
scp app-*.tar.gz app-*.tar.gz.sha256 deploy@<host>:/srv/app/incoming/
```

Phát hành trên máy chủ, **không cần mật khẩu root**:

```
sudo -n /srv/app/bin/phat-hanh.sh
```

Script tự: kiểm `sha256`, giải nén vào `/srv/app/releases/<thời điểm>`, chặn tệp cấm trong artifact
(`.env`, `.git`, `*.pem`), đổi symlink `current`, restart, gọi `/healthz` 20 lần × 2 giây, quay lui
nếu trượt, dọn bản cũ (giữ 5).

**Kiểm**: dòng cuối `Xong: <tên> đang chạy`. `readlink /srv/app/current` ra bản mới.
`tail -5 /srv/app/deploy.log` có `ket_qua=dat`.

**Thử đường lui một lần**, ngay bây giờ, đừng đợi sự cố:

```
sudo -n /srv/app/bin/phat-hanh.sh --quay-lui
sudo -n /srv/app/bin/phat-hanh.sh        # phát hành lại bản mới
```

**Hỏng**: `sha256 lệch` → tệp bị chép dở, chép lại. `không có artifact nào` → tệp không nằm trong
`/srv/app/incoming` hoặc thiếu `.sha256`. `bản mới không qua kiểm sức khoẻ` → đọc
`journalctl -u app -n 50`, sửa, phát hành lại; script đã tự đưa bản cũ về.

## T10 — hạ quyền

```
cat > /etc/sudoers.d/deploy-app <<'EOF'
Cmnd_Alias PHAT_HANH = /srv/app/bin/phat-hanh.sh
deploy ALL=(root) NOPASSWD: PHAT_HANH
Defaults:deploy !requiretty
EOF
chmod 0440 /etc/sudoers.d/deploy-app
visudo -c
```

Nếu trước đó có `NOPASSWD: ALL` cho `deploy`, xoá đúng dòng đó (`visudo -f /etc/sudoers.d/<tệp>`).
Luật `NOPASSWD` chỉ dành cho **một** script, **không** có wildcard: `/srv/app/bin/*` từng cho phép
`sudo /srv/app/bin/phat-hanh.sh --thêm-tham-số` chạy bất cứ thứ gì đặt vào thư mục đó.

**Kiểm**, chạy bằng chính `deploy`:

```
sudo -n -l /srv/app/bin/phat-hanh.sh        # phải liệt kê được đúng lệnh này
sudo -n -u root true                        # phải HỎNG (mã thoát khác 0)
sudo -n cat /etc/shadow 2>&1 | head -1      # phải bị từ chối
```

Ba dòng trên là định nghĩa của "phát hành không cần mật khẩu root nhưng không thành root". Dòng thứ
hai trả `0` nghĩa là `deploy` vẫn là root trá hình.

## Không làm trong `T1…T10`

- Không `chmod 777`, không `chown -R app /`, không `setenforce 0`.
- Không đặt `NOPASSWD: ALL` "cho nhanh": gỡ nó là bước `T10`, không phải việc của tuần sau.
- Không build trên máy chủ (trừ `L0`): build cần RAM và để lại `node_modules` rác; artifact build ở
  máy bạn, `T9` chỉ giải nén.
- Không sửa trực tiếp trong `/srv/app/current`: nó là symlink, và bản sửa sẽ mất ở lần phát hành
  sau. Sửa ở máy bạn, phát hành lại.
- Không mở cổng nội bộ ra ngoài để "tiện kiểm": `T3` đóng, `T7` proxy. Kiểm bằng `curl` từ trong
  máy hoặc qua tên miền.
