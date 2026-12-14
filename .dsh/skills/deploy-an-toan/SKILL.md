---
name: deploy-an-toan
description: >
  Securely deploy a web app to a Linux VPS. Always ask for the VPS address, auth method and
  project path before any plan or command. nginx, TLS, systemd, hardening, security headers,
  blocked files and backup dumps with curl checks, atomic release with one-command rollback,
  health check, incident response. Use for production deployment of Python/Node/Go/PHP apps,
  VPS setup, nginx config, server hardening, failing health check, rolling back, or auditing
  files and headers that must not be public. /deploy-an-toan.
metadata:
  author: Jax
  tags:
    - deploy
    - nginx
    - systemd
    - hardening
---

# Deploy an toàn

Một lần deploy chỉ xong khi đủ năm thứ: bản mới chạy đúng, kiểm bảo mật đạt, đường lui chỉ một
lệnh, người vận hành biết máy đang chạy bản nào, và **`/srv/app/BAN-GIAO.md` tồn tại** — một tệp
mà người không biết gì về server đọc là hiểu máy này chạy gì và tự làm được mười việc thường ngày.
Thiếu một thứ là chưa xong.

Skill này viết cho hai người đọc khác nhau, và hai người đó cần hai thứ khác nhau:

| Người đọc | Cần gì | Đọc ở đâu |
|:---|:---|:---|
| agent | thứ tự bước, lệnh, phép kiểm | file này, mục 4 |
| người vận hành | máy này là gì, tự làm được gì | `references/he-thong.md`, `references/van-hanh.md`, và `/srv/app/BAN-GIAO.md` |

Thứ tự không đổi được: đóng bề mặt trước, chạy app sau, kiểm chứng cuối. Đưa app lên máy chưa
đóng bề mặt là mở cửa trước rồi mới lắp khoá.

## Instructions

**Làm ngay khi vào skill:** gọi `ask_user_question` với bốn câu ở mục 2 — địa chỉ VPS, cách xác thực, mật khẩu (bỏ trống nếu dùng khoá), dự án cần đẩy. **Không trình bày kế hoạch, không liệt kê bước, không chạy lệnh** trước khi có bốn câu trả lời. Mỗi môi trường là một cấu hình khác nhau; đoán thì deploy sai.

Khi người dùng hỏi file và header nào không được công khai, hoặc xin lệnh curl kiểm tra, nạp skill rồi đọc mục 3 và `scripts/kiem-tra-sau-deploy.sh`.

Đây là quy trình, không phải danh sách gợi ý. Đọc theo thứ tự, làm xong bước nào kiểm bước đó:

1. Mục 1–2: hỏi bốn câu, kiểm câu trả lời, mở phiên làm việc. Chưa có địa chỉ VPS thật thì dừng.
2. Mục 3: bảng 18 lỗi bị can thiệp từ ngoài, và chốt ở tầng nào. Đọc trước khi dựng máy.
3. Mục 4–5: dựng máy theo runbook `B1…B13`, mỗi bước có lệnh, phép kiểm, và ai làm. Bước nào
   chưa đạt phép kiểm thì không đi tiếp.
4. Mục 6: phát hành qua năm cổng A–E, dùng `scripts/phat-hanh.sh`.
5. Mục 7–8: kiểm bảo mật bắt buộc, rồi mới coi là xong. Quay lui khi kiểm trượt.
6. Mục 9–10: xử lý sự cố, và những việc không được làm.
7. Mục 11: tệp kèm.
8. Mục 12: bàn giao hai tầng — tám dòng trong chat, và `/srv/app/BAN-GIAO.md` ghi ra hai chỗ.
   Đây là bước cuối, không phải bước phụ: người dùng đọc tệp đó để hiểu máy, không đọc lại chat.
9. Mục 13: ràng buộc 4S khi sửa script.

Lệnh nào cũng có phép kiểm đi kèm. Phép kiểm là thứ quyết định đã xong hay chưa, không phải cảm
giác chắc là ổn.

## 0. Từ dùng trong skill này

| Từ | Nghĩa chốt |
|:---|:---|
| bản phát hành | một thư mục mã đã build xong, không sửa sau khi tạo: `/srv/app/releases/<thời điểm>` |
| chuyển symlink | đổi `/srv/app/current` sang bản mới; tức thời, không copy, không gián đoạn |
| kiểm sức khoẻ | gọi endpoint nội bộ, phải trả 200 trong 3 giây; đây là điều kiện để giữ bản mới |
| đường lui | chuyển symlink về bản trước, restart, kiểm lại; mục tiêu dưới 30 giây |
| bề mặt tấn công | mọi cổng, đường dẫn, header, file mà người ngoài chạm tới được |
| bí mật | khoá, mật khẩu, token: chỉ tồn tại trên máy chủ, không tồn tại trong repo hay artifact |

Sáu từ trên là từ nội bộ, dùng giữa agent với tài liệu. Từ dùng với người dùng là bộ khác:
`references/he-thong.md` mục 5 có bảng từ điển viết bằng lời đời thường. Nói hoặc viết cho người
dùng thì dùng bộ đó, không dùng bảng này.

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
| `vps` | Địa chỉ VPS | "VPS cần đẩy lên là địa chỉ nào? Gõ `user@ip`, thêm `:cổng` nếu SSH khác 22. Ví dụ: `deploy@198.51.100.10`" | **không có** — ô trả lời tự do |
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
Thiếu địa chỉ thật: câu trả lời là "root@<ip>". Gõ lại giúp tôi, ví dụ: root@198.51.100.10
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
   có phải dự án không: có tệp khai báo phụ thuộc (package.json, pyproject.toml, go.mod, composer.json), hoặc
   index.html. Không có gì trong số đó thì hỏi lại đường dẫn, đừng đóng gói thư mục cha.
4. **Ghi phiên, không ghi bí mật:** lưu tệp phiên vào đường dẫn đã có trong `.gitignore`. Không có
   mật khẩu, không có khoá riêng tư. Lần chạy sau thấy tệp thì hiện lại và hỏi **một** câu xác
   nhận, không hỏi lại bốn câu. Nội dung tệp:
   ```
   vps=deploy@198.51.100.10:22
   xac_thuc=khoa
   du_an=/duong/dan/du-an
   che_do=dung-may
   mo_luc=2026-12-13T14:02:11+07:00
   buoc_da_xong=B1,B2,B3
   buoc_dang_lam=B4
   bang_chung=B2:sshd -T ra no/no/no; B3:ufw dung 4 luat
   quyet_dinh=cong_noi_bo=3082; giu_ban=5; mui_gio=Asia/Saigon; domain=vidu.example
   ```
   Ba dòng `buoc_da_xong`, `bang_chung`, `quyet_dinh` là bắt buộc, không phải tuỳ chọn: phiên đứt
   giữa lúc dựng máy mà thiếu chúng thì lần sau chạy lại bước đã xong và ăn lỗi `user already
   exists`, còn người dùng thì không biết cái nào đã làm rồi. Cập nhật ngay khi bước đó xong, một
   dòng, không để dồn tới cuối phiên.
5. **Chọn chế độ** theo bảng ở mục 1 rồi đi tiếp, không hỏi thêm.

### 2.2 Mật khẩu: dùng một lần, rồi bỏ

Mật khẩu chỉ để làm đúng một việc: cài khoá công khai lên máy chủ.

```
ssh-copy-id -p <cổng> <user>@<ip>          # gõ mật khẩu ở dấu nhắc, không truyền qua tham số
ssh -o BatchMode=yes -p <cổng> <user>@<ip> 'echo khoa-ok'
```

- Không đưa mật khẩu vào tham số lệnh (`sshpass -p '...'`, `echo '...' | ssh`): nó nằm trong lịch
  sử shell và trong `ps` của mọi user trên máy đang chạy lệnh.
- Không ghi mật khẩu vào file nào, kể cả file phiên, kể cả deploy.log, kể cả câu trả lời cho
  người dùng. Nhắc lại mật khẩu trong báo cáo cũng là rò rỉ.
- Mật khẩu gõ vào thẻ hỏi vẫn nằm trong log phiên ở `~/.dsh/sessions/`. Nói thẳng điều đó với
  người dùng ngay khi nhận, và đề nghị đổi mật khẩu sau khi khoá đã cài xong.
- `BatchMode` phải bật ở mọi lệnh `ssh` sau bước này. Nó làm lệnh **thất bại thay vì treo** chờ
  gõ mật khẩu — treo im lặng là kiểu hỏng tệ nhất trong một script tự động.
- Cài khoá xong mà vẫn vào được bằng mật khẩu là chưa xong: phải tắt `PasswordAuthentication`
  theo B2, rồi kiểm lại.

- Mật khẩu đã gửi mà sai: báo một dòng, xin lại **một** lần. Sai lần nữa thì dừng, đề nghị dùng
  khoá SSH hoặc vào bằng bảng điều khiển của nhà cung cấp.

### 2.3 Hồ sơ cấu hình

Bảng mười ô và giá trị mặc định: `references/cau-hinh.md`. Không dồn vào thẻ hỏi.

## 3. Mười tám lỗi hay bị can thiệp từ ngoài

Bảng đầy đủ 18 dòng nằm ở `references/lo-hong-va-su-co.md`: mỗi dòng nói kẻ ngoài làm được gì,
chốt ở tầng nào, và kiểm bằng lệnh gì. Đọc bảng đó khi dựng máy (mục 4), khi kiểm sau deploy
(mục 7), và khi truy nguyên sự cố.

Ba nhóm đáng nhớ nhất, vì chúng là cửa vào của phần lớn vụ việc:

- thứ nằm trong webroot mà không nên nằm đó: `.git/`, `.env`, `*.bak`, `*.sql`, `*.zip`
- thứ chạy được mà không nên chạy được: tệp người dùng upload, mã app chạy bằng root
- thứ nghe ra ngoài mà không nên nghe ra ngoài: DB, Redis, cổng nội bộ, cổng quản trị

## 4. Dựng máy từ số 0 — runbook B1…B13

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

**B1 — Tạo user vận hành, cấm root đăng nhập.** `root`

```
adduser --disabled-password --gecos "" deploy
usermod -aG sudo deploy
```

Kiểm: `id deploy` có nhóm `sudo`.
Hỏng: `adduser` báo user đã tồn tại nghĩa là phiên trước đã làm bước này. Đọc `buoc_da_xong`
trong tệp phiên trước khi làm lại.

**B2 — Khoá SSH bằng khoá, tắt mật khẩu.** `bạn` + `root`

Từ máy của bạn: `ssh-copy-id deploy@IP`, đăng nhập thử bằng khoá. Trên server tạo
`/etc/ssh/sshd_config.d/00-hardening.conf` (mẫu: `templates/ssh-hardening.conf`).

```
sshd -t && systemctl reload ssh
sshd -T | grep -Ei '^(passwordauthentication|permitrootlogin|kbdinteractiveauthentication)'
```

Kiểm: ba dòng ra `no`, `no`, `no`. **Mở một phiên SSH thứ hai** trước khi đóng phiên đang mở;
cấu hình sai thì phiên cũ là đường vào duy nhất còn lại.
Hỏng: `sshd -t` báo lỗi là cấu hình chưa được nạp, nên phiên hiện tại vẫn an toàn — sửa file rồi
chạy lại, đừng reload bằng `systemctl restart` khi `-t` còn đỏ.

**B3 — Đóng tường lửa, mặc định chặn vào.** `root`

```
ufw default deny incoming
ufw default allow outgoing
ufw allow from <IP quản trị> to any port 22 proto tcp
ufw allow 80,443/tcp
ufw enable
```

Kiểm: `ufw status verbose` ra `Default: deny (incoming), allow (outgoing)` và đúng bốn luật.
Hỏng: bật `ufw enable` qua SSH mà quên luật 22 là tự khoá mình ra ngoài. Cổng 22 mở cho mọi IP
khi IP quản trị động, nhưng phải làm B4 trước khi mở rộng như vậy.

**B4 — fail2ban cho SSH.** `root`

```
apt install -y fail2ban
printf '[sshd]\nenabled = true\nmaxretry = 4\nfindtime = 10m\nbantime = 1h\n' \
  > /etc/fail2ban/jail.d/sshd.local
systemctl enable --now fail2ban
```

Kiểm: `fail2ban-client status sshd` có mục `Currently banned`.
Hỏng: dịch vụ tên `ssh` hay `sshd` khác nhau giữa các bản Ubuntu. `systemctl list-units --type=service
| grep -i ssh` để biết tên thật, rồi sửa `[sshd]` cho khớp.

**B5 — Cập nhật bảo mật tự động.** `root`

```
apt install -y unattended-upgrades
dpkg-reconfigure -plow unattended-upgrades
```

Kiểm: `apt-config dump APT::Periodic::Unattended-Upgrade` ra `"1"`. Đặt
`Unattended-Upgrade::Automatic-Reboot "false"` và tự hẹn giờ khởi động lại, vì reboot tự động
giữa đêm làm app chết mà không ai biết.

**B6 — Đồng hồ.** `root`

```
timedatectl set-ntp true
```

Kiểm: `timedatectl show -p NTPSynchronized --value` ra `yes`. Lệch giờ làm chứng chỉ và
chữ ký token sai, và làm log không đối chiếu được.

**B7 — Cài gói tối thiểu.** `root`

nginx, runtime, `curl`, `fail2ban`, `unattended-upgrades`, `certbot`. Không cài trình biên dịch,
không cài `git` nếu không cần kéo mã trên máy chủ.
Hỏng: mỗi gói thêm là một bề mặt thêm. Thấy mình đang cài `build-essential` để "cho chắc" là dấu
hiệu build đang chạy sai chỗ — build ở máy bạn hoặc ở CI.

**B8 — Tạo user app và cây thư mục.** `root`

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

**B9 — Bí mật ra khỏi repo, vào file.** `root`

```
install -o root -g app -m 0640 /dev/null /etc/app/app.env
```

Nội dung file là các dòng `KHOÁ=giá_trị`. Kiểm: `stat -c '%a %U:%G' /etc/app/app.env` ra
`640 root:app`; `git -C <repo> grep -nE 'SECRET|PASSWORD|PRIVATE KEY'` không ra gì.
Hỏng: ghi bằng `cat > /etc/app/app.env` sẽ bị từ chối hoặc để lại file `root:root 0600`, và app
đọc không được. Dùng `sudo install -m 0640 -o root -g app /tmp/app.env /etc/app/app.env` để đặt
đúng chủ trong một lệnh.

**B10 — Dựng nginx giai đoạn 1, chỉ cổng 80, rồi xin chứng chỉ.** `root`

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

**B11 — Đặt cấu hình nginx đầy đủ.** `root`

Từ `templates/nginx-site.conf`, sửa `server_name`, đường dẫn chứng chỉ, cổng nội bộ. Lúc này
chứng chỉ đã có nên khối 443 nạp được.

```
sudo install -o root -g root -m 0644 templates/nginx-site.conf \
  /etc/nginx/sites-available/app.conf
sudo nginx -t && sudo systemctl reload nginx
```

Kiểm: `nginx -t` ra `syntax is ok` và `test is successful`. Lỗi thì **không** reload, vì reload
với cấu hình hỏng làm sập site đang chạy.

**B12 — Đặt unit systemd.** `root`

Từ `templates/app.service` vào `/etc/systemd/system/app.service`.

```
sudo install -o root -g root -m 0644 templates/app.service /etc/systemd/system/app.service
sudo systemctl daemon-reload && sudo systemctl enable --now app
systemctl status app --no-pager
```

Kiểm: `active (running)`, và `ps -o user= -p $(systemctl show -p MainPID --value app)` ra
`app`, không phải `root`.
Hỏng: app thoát ngay với `status=226/NAMESPACE` hoặc `EPERM` là sandbox chặt hơn app cần. Nới
từng dòng trong unit, mỗi lần một dòng, rồi `daemon-reload` và `restart`. Đừng bỏ cả khối sandbox
rồi để đó.

**B13 — Kiểm lần cuối bằng script.** `agent`

```
bash scripts/kiem-tra-may-chu.sh
bash scripts/kiem-tra-sau-deploy.sh https://vidu.example
```

Cả hai phải không còn dòng `HỎNG`.
Hỏng: script exit khác 0 khi có dòng `HỎNG`. Sửa đúng chỗ nó chỉ, chạy lại, đừng chuyển sang
bước sau với một dòng `HỎNG` còn treo.

Bước này xong thì chuyển sang mục 12 để ghi bàn giao. Chưa có `/srv/app/BAN-GIAO.md` là chưa
xong, kể cả khi mười ba bước trên đã đạt hết.

## 5. Cấu trúc thư mục và quyền

Cây thư mục, chủ và quyền: `references/cau-hinh.md`. Nguyên tắc: mã do root sở hữu, app chỉ
đọc; thư mục app ghi được nằm ngoài `current`.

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

### 6.3 Migration và theo dõi

Migration phải tương thích ngược, sao lưu trước khi chạy; xong thì theo dõi 15 phút. Chi tiết:
`references/cau-hinh.md`.

## 7. Kiểm sau deploy (bắt buộc)

```
bash scripts/kiem-tra-sau-deploy.sh https://vidu.example
```

Script kiểm từ bên ngoài, đúng góc nhìn kẻ tấn công: chuyển hướng HTTP, phiên bản TLS, hạn chứng
chỉ, header bảo mật, header lộ phiên bản, 18 đường dẫn nhạy cảm, method `TRACE`, endpoint sức khoẻ.
Mã thoát khác 0 khi có dòng `HỎNG`.

Script không kiểm được những thứ sau, phải làm tay:

1. Đăng nhập, xem `Set-Cookie` có đủ `Secure`, `HttpOnly`, `SameSite`.
2. Upload một file sai loại, xem app từ chối hay nhận.
3. Gửi payload path traversal vào mọi tham số nhận đường dẫn, thử đọc tệp hệ thống.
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

Mục tiêu 15 phút đầu là giữ bằng chứng và cắt đường vào, không phải dọn dẹp. Bảy bước đầy đủ nằm
ở cuối `references/lo-hong-va-su-co.md`.

Ba việc không được đảo thứ tự:

1. Ghi giờ và mọi lệnh mình chạy — không có timeline thì không truy được gì.
2. Cắt đường vào nhưng **không xoá, không kill**: chụp `ps`, `ss -lntup`, cron, `authorized_keys`,
   `journalctl` trước đã.
3. Xoay mọi bí mật từng nằm trên máy, đổi ở nơi cấp chứ không chỉ trên máy.

Máy đã bị vào ở mức root thì không sửa được cho sạch: dựng máy mới từ ảnh gốc, phát hành bản đã
biết là sạch, chuyển DNS.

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
| bàn giao bằng tám dòng chat rồi coi là xong | phiên đóng là mất; người dùng không có gì để đọc lại, và không ai biết máy đã có những gì |
| viết bàn giao bằng từ nghề mà không định nghĩa | người đọc không hiểu thì không dám đụng vào hệ thống, và lần sau vẫn phải gọi bạn |

## 11. Tệp kèm

| Tệp | Dùng khi nào |
|:---|:---|
| `references/he-thong.md` | mục 1 của bàn giao; khi người dùng hỏi "cái này là gì": sơ đồ đường đi của request, cổng, user, và bảng từ điển đời thường |
| `references/van-hanh.md` | mục 3 của bàn giao; khi người dùng hỏi họ tự làm được gì: mười việc kèm lệnh, kết quả đúng, và khi nào phải gọi người |
| `references/ban-giao.md` | ở mục 12, trước khi báo xong: mẫu tám mục, luật viết, năm phép kiểm bàn giao |
| `references/lo-hong-va-su-co.md` | bảng 18 lỗi và trình tự xử lý sự cố (mục 3, 7, 9) |
| `references/cau-hinh.md` | hồ sơ cấu hình, cây thư mục, migration, theo dõi sau phát hành |
| `templates/nginx-giai-doan-1.conf` | giai đoạn 1 ở B10: chỉ cổng 80, có chỗ cho ACME, chưa có TLS |
| `templates/nginx-site.conf` | giai đoạn 2 ở B11, sau khi đã có chứng chỉ; sửa ba chỗ: `server_name`, đường dẫn chứng chỉ, cổng nội bộ |
| `templates/app.service` | đặt ở `/etc/systemd/system/app.service`, sửa `Description`, `ExecStart`, `EnvironmentFile` |
| `templates/ssh-hardening.conf` | đặt ở `/etc/ssh/sshd_config.d/00-hardening.conf`, sửa `AllowUsers` |
| `scripts/phat-hanh.sh` | phát hành: `phat-hanh.sh <artifact.tar.gz> [sha256]`, quay lui: `phat-hanh.sh --quay-lui` |
| `scripts/kiem-tra-sau-deploy.sh` | sau mỗi lần phát hành, kiểm từ ngoài vào |
| `scripts/kiem-tra-may-chu.sh` | kiểm cấu hình máy chủ từ bên trong, chạy sau mục 4 và mỗi tháng |
| `scripts/kiem-tra-dau-vao.sh` | ngay sau thẻ hỏi ở mục 2: kiểm `vps` và `du_an` có dùng được thật không, tách ra `USER`/`HOST`/`CONG` |

Biến môi trường của `phat-hanh.sh`: `APP_DIR` (mặc định `/srv/app`), `APP_USER` (`app`),
`SERVICE` (`app`), `HEALTH_URL` (`http://127.0.0.1:3000/healthz`), `KEEP_RELEASES` (`5`),
`HEALTH_RETRIES` (`20`). Đổi ở `/etc/systemd/system` hay script gọi, đừng sửa thẳng trong script.

### 11.1 Phạm vi kiểm chứng

Đã kiểm gì và chưa kiểm gì: `references/kiem-chung.md`. Đọc trước khi tin vào kết quả.

## Examples

Ba tình huống thường gặp, và việc đầu tiên phải làm ở mỗi tình huống.

**VPS trắng, chưa có gì.** Người dùng nói "đưa web của tôi lên VPS này". Hỏi bốn câu ở mục 2, chạy
`kiem-tra-dau-vao.sh`, thử `ssh -o BatchMode=yes` xem vào được chưa, rồi đi runbook từ B1. Không
cài app trước khi tường lửa và SSH xong: máy chưa đóng bề mặt là máy đang mở. Xong B13 thì ghi bàn
giao theo mục 12 — người dùng đọc tệp đó, không đọc lại chat.

**Máy đang chạy, cần đưa bản mới.** Hỏi bốn câu, kiểm kết nối, rồi kiểm máy đã qua mục 4 chưa bằng
`scripts/kiem-tra-may-chu.sh`. Đóng gói artifact ở máy build, `scp` lên, chạy `phat-hanh.sh` với
sha256. Trượt kiểm sức khoẻ thì script tự quay lui và thoát mã 1 — không phải chạy lại tay.

**Nghi bị xâm nhập.** Không sửa gì trước. Ghi giờ, cắt đường vào, chụp `ps`/`ss`/cron/
`authorized_keys`/`journalctl`, rồi mới xoay bí mật. Máy đã bị vào ở mức root thì dựng máy mới;
sửa máy bị chiếm là việc không có điểm kết thúc.

## 12. Bàn giao

Bàn giao có hai tầng. Tầng thứ hai mới là tầng tính là đã xong — tầng thứ nhất chỉ để đọc nhanh.

### 12.1 Tầng chat — tám dòng

Để người dùng quét nhanh ngay trong phiên, đúng tám dòng:

```
VPS:                 deploy@198.51.100.10:22
Dự án đã đẩy:        /path/to/du-an → /srv/app
Tên miền:            vidu.example
Bản đang chạy:       2026-12-13T04-15-02-137Z (sha256 <8 ký tự đầu>)
Cổng mở:             22 (chỉ IP quản trị), 80, 443
Bí mật:              /etc/app/app.env, 640 root:app
Đường lui:           sudo /srv/app/bin/phat-hanh.sh --quay-lui
Kiểm bảo mật:        scripts/kiem-tra-sau-deploy.sh — 0 HỎNG, <n> CẢNH BÁO
```

Cảnh báo còn lại phải nêu kèm lý do, không giấu trong log.

### 12.2 Tầng tệp — `/srv/app/BAN-GIAO.md`

Tám mục theo mẫu `references/ban-giao.md`, ghi ra **hai chỗ** cùng nội dung:

```
/srv/app/BAN-GIAO.md      trên máy chủ, root:root 0644
<dự án>/BAN-GIAO.md       trong repo, để đọc được khi máy chủ không vào được
```

Đây là thứ còn lại sau khi phiên chat đóng. Người đọc không biết gì về server: không biết nginx là
gì, không biết `systemctl` là gì. Tệp này là chỗ duy nhất trả lời "máy này đang chạy gì, tôi tự
làm được gì, việc gì phải gọi ai".

Ba mục không được để mờ:

- **Mục 2 — đã đặt gì lên máy.** Mỗi dòng một đường dẫn kèm chủ:quyền, để làm gì, kiểm bằng gì,
  và **gỡ bằng gì**. Thiếu cột gỡ thì người nhận không dám dọn, và hệ thống thành thứ không ai
  dám đụng.
- **Mục 5 — tám phép kiểm người dùng tự chạy.** Phép kiểm 8 là đăng nhập, tải một file lên, rồi
  thấy file đó trên đĩa. Đây là phép duy nhất chứng minh hệ thống dùng được thật.
- **Mục 6 — sao lưu, kèm ngày thử phục hồi gần nhất.** Chưa thử phục hồi thì ghi đúng là chưa
  thử. Đây là mục hay bị ghi "có" nhất mà thực tế chưa ai làm.

Ba phép kiểm bắt buộc trước khi báo xong:

```
test -f /srv/app/BAN-GIAO.md && echo co                      # phải ra: co
grep -c '^## ' /srv/app/BAN-GIAO.md                          # phải ra: 8
grep -n '<' /srv/app/BAN-GIAO.md | head                       # phải rỗng: không còn chỗ mẫu
```

Còn dấu `<` nghĩa là còn chỗ chưa điền, và bàn giao chưa xong. Hai phép kiểm còn lại — số dòng
bảng ở mục 2, và app đọc được file bí mật bằng quyền thật của nó — ở `references/ban-giao.md`.

### 12.3 Phiên làm việc

Ghi phiên ở tệp phiên (không chứa mật khẩu) để lần sau chỉ cần xác nhận một câu, và để phiên đứt
giữa lúc dựng máy không phải làm lại từ B1.

Dòng "Dự án đã đẩy" không chỉ là thông tin: nó là thứ duy nhất chứng minh đúng thư mục nào đã lên
máy nào, và là chỗ để lần ra khi hai dự án cùng tên nằm trên một VPS.

## 13. Quy ước khi sửa

Đọc `references/quy-uoc.md` trước khi sửa script.
