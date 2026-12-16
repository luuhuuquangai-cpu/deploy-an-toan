# Dựng máy từ số 0 — runbook B1…B13

<!-- shortcut: L300 tệp dài 348 dòng nhưng làm một việc (runbook dựng máy); tách khi có runbook thứ
     hai dùng chung số bước, ví dụ bản cho máy không phải Debian/Ubuntu -->

Dùng khi: B0 trả `SACH`, hoặc `LA` đã rõ và người dùng xác nhận, và máy chưa có cấu trúc của skill.
Trả về: máy dựng xong, mười bốn phép kiểm đạt — rồi `phat-hanh.md`.

Mười bốn bước, đúng thứ tự này (B12.5 nằm giữa B12 và B13). Mỗi bước ghi bốn thứ: ai làm, lệnh,
phép kiểm, hỏng thì đọc ở đâu. Bước nào chưa đạt phép kiểm thì không sang bước sau. Mã bước được
dùng lại ở các tài liệu khác, nên không đổi số.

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

Nhánh phải chọn **trước khi chạy `adduser`**, và nhánh đã chốt ở bước B0.5 (`ho-so-du-an.md` mục
3.3). Chọn sai nhánh thì `sudo` không xác thực được ở mọi bước sau, và đường thoát duy nhất còn
lại là mật khẩu root — đúng vòng lặp mà `nang-quyen.md` mục 2 đã đo trên máy thật.

### B1a — tài khoản có mật khẩu. Chọn nhánh này khi không có lý do cụ thể để chọn nhánh kia.

```
adduser --gecos "" deploy
usermod -aG sudo deploy
passwd deploy
```

Mật khẩu do người dùng tự gõ ở `passwd` và ở lần `sudo` đầu tiên; agent không nhận mật khẩu trong
chat, không đưa mật khẩu vào tham số lệnh (`khong-lam.md` mục 3).

Kiểm: `passwd -S deploy` ra `P` (có mật khẩu); `id deploy` có nhóm `sudo`; `sudo -l -U deploy` ra
`(ALL : ALL) ALL`.

### B1b — tài khoản không mật khẩu. Chỉ chọn khi đã có đường hẹp thay thế.

```
adduser --disabled-password --gecos "" deploy
```

Kiểm: `passwd -S deploy` ra `L` hoặc `NP`.

Nhánh này **không** đi cùng `usermod -aG sudo`: tài khoản không có mật khẩu trong `/etc/shadow` thì
`sudo` từ chối mọi mật khẩu, kể cả mật khẩu root nhập qua `sudo -S` (`nang-quyen.md` mục 2). Muốn
dựng máy tiếp thì phải có sẵn một trong hai thứ, và đã ghi ở bước B0.5:

- **đường 1** — nhóm ghi + `setgid` trên cây dự án (`nang-quyen.md` mục 4), cho việc ghi tệp;
- **đường 2** — luật `NOPASSWD` hẹp cho đúng script phát hành (`nang-quyen.md` mục 12).

Trong lúc dựng máy (B2…B12) vẫn cần root, và lấy root bằng một trong hai cách: phiên `ssh -t` với
mật khẩu root, hoặc `NOPASSWD: ALL` **tạm thời** ở `/etc/sudoers.d/90-deploy-tam`. Cách thứ hai chỉ
chấp nhận được vì B12.5 có phép kiểm bắt buộc gỡ nó; bỏ B12.5 thì nhánh này biến tài khoản `deploy`
thành root vĩnh viễn.

Ghi nhánh đã chọn vào tệp phiên: `quyet_dinh=quyen=b1a` hoặc `quyen=b1b:duong-2`.

Hỏng: `adduser` báo user đã tồn tại nghĩa là phiên trước đã làm bước này. Đọc `buoc_da_xong` trong
tệp phiên trước khi làm lại. Đã lỡ tạo bằng `--disabled-password` rồi vẫn cần `sudo` có mật khẩu:
`passwd deploy` là xong, không phải xoá tài khoản.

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
install -d -o root -g deploy -m 2775 /srv/app/incoming
```

Thư mục `/srv/app/incoming` là chỗ `deploy` đặt bản mới vào; `deploy` ghi được vì **nhóm**, không
phải vì root (bit `2775` là `setgid`, để tệp mới vẫn mang nhóm `deploy`). Nó tách khỏi
`/srv/app/releases` — thư mục chỉ script phát hành chạy bằng root mới ghi được. Chưa có thư mục này
thì B12.5 không kiểm được đường phát hành không mật khẩu.

Kiểm: `getent group app` và `getent group deploy` phải có; `ls -ld /srv/app /srv/app/releases
/srv/app/incoming /etc/app` đúng chủ và quyền như trên.

Hỏng: `install -d` trên thư mục đã tồn tại thì không đổi chủ cũ. Muốn sửa quyền đã lỡ đặt thì
`chown`/`chmod` tường minh, đừng chạy lại `install -d` rồi tưởng đã đổi.

## B9 — Bí mật ra khỏi repo, vào file. `root`

```
install -o root -g app -m 0640 /dev/null /etc/app/app.env
```

Nội dung file là các dòng `KHOÁ=giá_trị`. Danh sách khoá lấy từ **sổ bí mật** ở `ho-so-du-an.md`
mục 3.2, không phát hiện dần bằng cách đọc code lúc đang viết tệp: bí mật phát hiện muộn là bí mật
đã nằm thiếu trong lần chạy đầu. Kiểm: `stat -c '%a %U:%G' /etc/app/app.env` ra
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

## B12.5 — Hạ quyền về đường hẹp, kiểm bằng chính tài khoản `deploy`. `root`

Bước này trả lời câu "vì sao lần nào phát hành cũng phải có mật khẩu root". Sau B12, mọi thứ cần
root đã đặt xong. Từ đây phát hành và quay lui đi qua đúng một script, không cần mật khẩu.

1. Đọc luật đang có, không suy từ trí nhớ:

   ```
   sudo -l -U deploy
   ```

2. Gỡ quyền tạm nếu B1b đã đặt, rồi kiểm lại toàn bộ cây sudoers:

   ```
   rm -f /etc/sudoers.d/90-deploy-tam
   visudo -c
   ```

3. Đặt đúng ba luật hẹp. Nội dung tệp và lý do từng dòng: `nang-quyen.md` mục 12.

   ```
   install -o root -g root -m 0440 /dev/null /etc/sudoers.d/90-app-phat-hanh
   ```

   Rồi ghi sáu dòng của `nang-quyen.md` mục 12 vào tệp đó bằng trình soạn thảo trên máy chủ — không
   ghi qua `echo` nhiều dòng trong một lệnh, vì sai một ký tự là `sudo` từ chối cả tệp.

   ```
   visudo -cf /etc/sudoers.d/90-app-phat-hanh
   ```

4. Cho `deploy` ghi được thư mục nhận bản, bằng nhóm chứ không bằng root (`nang-quyen.md` mục 4):

   ```
   install -d -o root -g deploy -m 2775 /srv/app/incoming
   ```

5. Kiểm bằng chính `deploy`, không kiểm bằng root — bốn dòng, cả bốn phải ra đúng. Mở phiên SSH của
   `deploy`, hoặc bọc mỗi lệnh bằng `su - deploy -c '<lệnh>'`. Chạy chúng trong phiên root là kiểm vô
   nghĩa: root không đi qua `sudo`, nên dòng đầu sẽ ra `0` trên cả máy sạch lẫn máy còn
   `NOPASSWD: ALL`.

   ```
   sudo -n -u root true; echo "toan-quyen=$?"                  # phải KHÁC 0: không còn sudo toàn phần
   sudo -n -l /srv/app/bin/phat-hanh.sh | head -3              # phải liệt kê được luật phát hành
   sudo -n -l /srv/app/bin/phat-hanh.sh --quay-lui | head -3   # phải liệt kê được luật quay lui
   test -w /srv/app/incoming && echo GHI_OK                    # phải ra GHI_OK
   ```

Kiểm: `toan-quyen` khác `0`; hai lệnh `sudo -n -l` in ra luật tương ứng; `GHI_OK` có mặt;
`grep -rn NOPASSWD /etc/sudoers /etc/sudoers.d/` chỉ còn đúng ba dòng của tệp `90-app-phat-hanh`.

Hỏng: `toan-quyen=0` nghĩa là vẫn còn `NOPASSWD: ALL` ở đâu đó — `sudo -l -U deploy` chỉ ra tệp, gỡ
rồi kiểm lại. `sudo -n -l` báo `a password is required` nghĩa là luật chưa khớp: đường dẫn trong
sudoers phải tuyệt đối và khớp đúng tệp trên đĩa (`ls -l /srv/app/bin/phat-hanh.sh`), và lời gọi
phải đúng số tham số của luật. `GHI_OK` không ra nghĩa là `deploy` chưa vào nhóm `deploy` — nhóm chỉ
có hiệu lực ở phiên SSH mới.

Ghi kết quả vào tệp phiên và bàn giao: `quyet_dinh=quyen=sau-b12.5:duong-2`, kèm nguyên văn câu chốt
ở `ho-so-du-an.md` mục 3.3: sau bước này phát hành không dùng mật khẩu root.

## B13 — Kiểm lần cuối bằng script. `agent`

```
bash scripts/kiem-tra-may-chu.sh
bash scripts/kiem-tra-sau-deploy.sh https://vidu.example
```

Cả hai phải không còn dòng `HỎNG`.

Hỏng: script exit khác 0 khi có dòng `HỎNG`. Sửa đúng chỗ nó chỉ, chạy lại, đừng chuyển sang
bước sau với một dòng `HỎNG` còn treo.

Bước này xong thì ghi bàn giao theo `ban-giao.md`. Chưa có `/srv/app/BAN-GIAO.md` là chưa xong,
kể cả khi mười bốn bước trên đã đạt hết.

## Máy đã có app thì không dựng lại `/srv/app`

VPS mua sẵn, hoặc máy đang chạy site thật, thường có `/opt/<dự án>` với chủ là user dịch vụ và unit
`User=<user-dịch-vụ>`. Khi gặp cấu trúc đó: không đổi chủ cây web (app phải là chủ để app ghi được),
không di chuyển sang `/srv/app` giữa chừng (đường lui và bàn giao đang trỏ vào đường dẫn cũ), và cấp
quyền ghi bằng **nhóm + `setgid`** thay vì cấp root. Công thức bốn dòng và cách kiểm:
`nang-quyen.md` mục 9.

Cây thư mục chuẩn, chủ và quyền: `cau-hinh.md`. Nguyên tắc: mã do root sở hữu, app chỉ đọc; thư mục
app ghi được nằm ngoài `current`.
