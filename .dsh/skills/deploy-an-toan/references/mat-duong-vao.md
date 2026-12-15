# Mất đường vào: giữ một cửa thứ hai, và bốn cách mở lại

Đây là tệp cho tình huống đã xảy ra thật trong workspace này: tắt `PasswordAuthentication` xong mới
phát hiện khoá công khai chưa từng được cài, và mọi user đều nhận `Permission denied (publickey)`.
Máy vẫn chạy, web vẫn lên, nhưng không ai vào được để sửa gì.

Đọc tệp này **trước** khi siết SSH (B2), không phải sau.

## 1. Luật duy nhất: mỗi lần siết phải có cửa thứ hai đã kiểm

Trước khi ghi bất cứ thay đổi nào vào `sshd`, phải trả lời được: **nếu thay đổi này sai, tôi vào lại
bằng đường nào?** Có câu trả lời cụ thể (đường nào, đã thử chưa) thì mới sửa. Không có thì dừng.

Ba đường thường có, xếp theo độ chắc:

1. Một phiên SSH **đang mở** trên terminal khác. Chỉ cứu được khi bạn chưa đóng nó, và chỉ cứu được
   cấu hình đã nạp — không cứu được `sshd` đã restart hỏng.
2. Console/VNC của nhà cung cấp.
3. Khoá công khai cài qua panel (mục 4.1).

## 2. Trình tự đúng của B2 — chống tự khoá ngoài

Thứ tự này không đổi được. Bước nào chưa đạt phép kiểm thì **không** sang bước sau.

```
# 1. Cài khoá công khai cho user sẽ dùng, từ máy của bạn
ssh-copy-id -i ~/.ssh/<khoá>.pub deploy@<host>

# 2. Kiểm bằng đúng khoá đó, đúng user đó, không dựa vào mật khẩu
ssh -o BatchMode=yes -o IdentitiesOnly=yes -i ~/.ssh/<khoá> \
    -o PreferredAuthentications=publickey deploy@<host> 'id'
# phải ra uid=... (deploy). Chưa ra thì DỪNG, chưa được làm bước 3.

# 3. Mở MỘT phiên SSH thứ hai, để nguyên đó

# 4. Đặt drop-in sshd rồi kiểm cú pháp
sudo install -o root -g root -m 0644 templates/ssh-hardening.conf \
  /etc/ssh/sshd_config.d/00-hardening.conf
sudo sshd -t && sudo systemctl reload ssh        # -t đỏ thì KHÔNG reload

# 5. Kiểm giá trị đã nạp
sshd -T | grep -Ei '^(passwordauthentication|permitrootlogin|kbdinteractiveauthentication|allowusers)'

# 6. Mở phiên THỨ BA bằng khoá, sau khi đã reload. Ra được uid= thì mới đóng phiên cũ.
```

**Sai theo kiểu đã xảy ra thật:** tắt mật khẩu ở bước 4 khi bước 1–2 chưa làm, vì "đằng nào cũng có
khoá trên máy tôi". Khoá trên máy bạn không phải khoá trong `authorized_keys` của máy chủ. Kết quả:

```
deploy@<host> bằng id_ed25519 → Permission denied (publickey)
root@<host>   bằng id_ed25519 → Permission denied (publickey)
root + mật khẩu đúng          → BadAuthenticationType: allowed types: ['publickey']
```

Chú ý dấu hiệu cuối: dòng `allowed types: ['publickey']` (không có `password`) **là bằng chứng mật
khẩu đã bị tắt**, không phải bằng chứng mật khẩu sai.

## 3. Vòng luẩn quẩn, và vì sao nó không phá được từ trong

Cần quyền vào máy để cấp quyền vào máy. Mọi cách qua SSH đều đóng cùng lúc:

- mật khẩu: đã tắt.
- khoá: khoá chưa nằm trong `authorized_keys`, mà ghi vào đó thì phải vào được máy.
- tạo khoá mới: không giúp gì, vẫn phải có bước ghi lên máy chủ.

Nên đường phá vòng **không đi qua SSH**. Nó đi qua bảng điều khiển của nhà cung cấp, nơi có quyền
truy cập máy ảo ở tầng hypervisor.

## 4. Bốn đường mở lại, thử từ rẻ

### 4.1 Panel có mục `SSH Key` / `Public key` — rẻ nhất, không cần gõ phím

Dán khoá công khai vào, lưu, khởi động lại máy ảo nếu panel yêu cầu. Panel sẽ tự ghi vào
`authorized_keys` của user mặc định (thường là `root` hoặc `ubuntu`), với quyền đúng.

Kiểm ngay sau khi máy lên: `ssh -o BatchMode=yes -i ~/.ssh/<khoá> <user>@<host> 'id'`. Được thì vào
được bằng user đó; còn `deploy` thì tạo tiếp bằng root.

Giá: một lần khởi động lại, site tắt khoảng ba mươi giây.

### 4.2 Panel có `Cloud-init` / `User-data` / `Custom script` — chạy bằng root lúc boot

Dán khối lệnh ở mục 6 vào, chọn chạy một lần khi khởi động. Không cần gõ phím, không cần console.

Giá: một lần khởi động lại, và script chỉ chạy **một lần** — sai chính tả thì phải sửa rồi khởi động
lại lần nữa.

### 4.3 Console / noVNC — đường chắc nhất, nhưng khó gõ nhất

Xem mục 5. Giá: không phải khởi động lại, nhưng phải vật lộn với bàn phím.

### 4.4 Ticket cho nhà cung cấp — chậm nhất, chắc thứ hai

Gửi nguyên khối lệnh ở mục 6 và nói rõ: cần chạy bằng `root` trên máy ảo. Họ có quyền ở tầng
hypervisor nên làm được trong vài phút. Giá: thời gian chờ.

## 5. noVNC: bốn lỗi hay gặp, và ba trạng thái màn hình

| Triệu chứng | Nguyên nhân | Cách xử |
|:---|:---|:---|
| Xem được hình, gõ không ra chữ | khung vẽ chưa được focus | bấm một lần vào **giữa** vùng đen (không bấm viền, không bấm thanh panel), rồi Enter |
| Vẫn không nhận phím | console nhúng trong `iframe`, phím đi vào trang cha | chuột phải giữa khung → **mở khung trong thẻ mới**, rồi gõ ở tab đó |
| Dán không được | noVNC không nhận `Ctrl+V` ở nhiều bản | dùng bảng `Clipboard` của panel rồi `Shift+Insert`; hoặc `Ctrl+V` trực tiếp ở bản mới; hoặc gõ tay khối ngắn |
| Không thấy thanh công cụ | panel ẩn tay nắm, hoặc khung vẽ sát mép | rê chuột sát mép trái giữa chiều cao; `Ctrl+-` để thu nhỏ trang một nấc |
| Màn hình đen, không có dấu nhắc `login:` | máy ảo tắt, hoặc console đang xem một tty không có getty | bấm nút nguồn/khởi động trên panel trước; hoặc `Ctrl+Alt+F1` rồi `F2` |
| Hình đứng ở log khởi động | kernel lên, getty chưa vẽ | đợi, bấm Enter |
| Tất cả đều đúng mà vẫn không gõ | extension chặn quảng cáo chặn WebSocket | mở bằng cửa sổ ẩn danh, tắt extension |

`Ctrl+Alt+Del` trong console là **lệnh khởi động lại thật** — chỉ bấm khi chấp nhận site tắt.

## 6. Khối lệnh cài lại đường vào — chạy bằng root trên console

Đây là khối đã dùng thật. Không chứa mật khẩu, không chứa khoá riêng; chỉ cài **khoá công khai** của
người dùng.

```bash
# 1) Tài khoản: có thì thôi, chưa có thì tạo
id deploy >/dev/null 2>&1 || useradd -m -s /bin/bash -G sudo deploy
usermod -s /bin/bash deploy
usermod -aG sudo deploy

# 2) Thư mục khoá, đúng chủ và quyền
install -d -m 0700 -o deploy -g deploy /home/deploy/.ssh
touch /home/deploy/.ssh/authorized_keys
chown deploy:deploy /home/deploy/.ssh /home/deploy/.ssh/authorized_keys
chmod 0700 /home/deploy/.ssh
chmod 0600 /home/deploy/.ssh/authorized_keys

# 3) Chèn khoá công khai, idempotent
K='<dán khoá công khai ở đây>'
grep -qxF "$K" /home/deploy/.ssh/authorized_keys || echo "$K" >> /home/deploy/.ssh/authorized_keys

# 4) Chỉ khi cần đường ghi /etc mà không có mật khẩu: NOPASSWD
printf 'deploy ALL=(ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/90-deploy-agent
chown root:root /etc/sudoers.d/90-deploy-agent
chmod 0440 /etc/sudoers.d/90-deploy-agent
visudo -cf /etc/sudoers.d/90-deploy-agent          # phải ra: parsed OK

# 5) Nạp lại sshd, chỉ khi cấu hình đã đúng
if sshd -t; then
  systemctl reload ssh 2>/dev/null || systemctl reload sshd
  echo "sshd: da reload"
else
  echo "sshd -t HONG - khong reload, gui nguyen dong loi"
fi

# 6) Bằng chứng
echo "--- tai khoan ---"; getent passwd deploy
echo "--- so khoa ---";   wc -l < /home/deploy/.ssh/authorized_keys
echo "--- quyen ---";     ls -ld /home/deploy/.ssh; ls -l /home/deploy/.ssh/authorized_keys
echo "--- sudo ---";      sudo -l -U deploy 2>&1 | tail -3
echo "--- sshd dang chan gi ---"
grep -RhsE '^[[:space:]]*(AllowUsers|AllowGroups|PasswordAuthentication|PermitRootLogin)' \
  /etc/ssh/sshd_config /etc/ssh/sshd_config.d/ 2>/dev/null
```

Ba chỗ dễ hỏng, và khối trên xử lý sẵn:

- `install -d` **không** đổi chủ thư mục đã tồn tại → `chown` phải đứng riêng ngay sau đó. Sai chủ
  thì `sshd` từ chối khoá dù nội dung đúng.
- `useradd` thiếu `-m` thì không có thư mục nhà, và `authorized_keys` rơi vào chỗ không ai đọc.
- `visudo -cf` phải chạy **trước** lần dùng `sudo` đầu tiên. Tệp sudoers sai một ký tự là mất luôn
  đường nâng quyền, và phải vào lại console.

Kiểm ngay sau khi đóng console, từ máy bạn:

```
ssh -o BatchMode=yes -o IdentitiesOnly=yes -i ~/.ssh/<khoá> deploy@<host> 'id; sudo -n true; echo sudo=$?'
```

Ra `uid=…(deploy)` và `sudo=0` là xong. Ra `sudo=1` là có `sudo` nhưng chưa có `NOPASSWD` — quay lại
mục 4 của khối trên.

## 7. `AllowUsers` — chỗ chặn thứ hai, dễ bỏ sót

Khoá đã cài đúng mà vẫn `Permission denied` thì kiểm dòng này trước mọi thứ khác:

```
sshd -T | grep -i allowusers
grep -RhsE '^[[:space:]]*AllowUsers' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/
```

`AllowUsers` không có tên user của bạn thì khoá trong `authorized_keys` cũng vô nghĩa. Thêm tên vào
rồi `sshd -t && systemctl reload ssh`.

Cùng nhóm lỗi này: hai dòng `PermitRootLogin` mâu thuẫn ở hai tệp khác nhau. `sshd -T` chỉ in giá trị
**thắng**, nên nó không cho biết là đang có xung đột. Kiểm:

```
grep -rn 'PermitRootLogin\|PasswordAuthentication' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/
```

Quy tắc của OpenSSH: **giá trị đầu tiên thắng**, và `sshd_config.d/*.conf` được `Include` ở đầu tệp
chính — nên drop-in thắng cấu hình cũ ở dưới. Nhưng đừng dựa vào thứ tự: dọn cho còn đúng một dòng.

## 8. Sửa tài khoản đang dùng: `usermod -l` sẽ từ chối

Đổi tên tài khoản mà chính bạn đang đăng nhập bằng nó thì `usermod` báo:

```
usermod: user deploy is currently used by process 2485601
```

Đó là tiến trình shell của bạn. Cách đã dùng thật: sửa trực tiếp các tệp tài khoản, ghi **nguyên tử**
(ghi tệp tạm rồi `os.replace`, giữ nguyên mode và chủ), có sao lưu trước.

```
/etc/passwd  /etc/shadow  /etc/group  /etc/gshadow  /etc/subuid  /etc/subgid
/etc/sudoers.d/*            ← mọi luật có tên cũ
/home/<tên-cũ>/             ← đổi tên thư mục nhà nếu muốn
```

Thứ tự an toàn:

1. Sao lưu cả thư mục tài khoản: `cp -a /etc/{passwd,shadow,group,gshadow,subuid,subgid} /root/backup-<giờ>/`
   và `cp -a /etc/sudoers.d /root/backup-<giờ>/`.
2. Đổi tên trong **cả sáu** tệp, kể cả danh sách thành viên trong `group` và `gshadow`.
3. `visudo -c` sau khi sửa `sudoers.d` — phải `parsed OK`.
4. Kiểm `authorized_keys` vẫn còn ở thư mục nhà mới, chủ và mode đúng.
5. Mở **phiên mới** bằng tên mới trước khi đóng phiên cũ: `ssh <tên-mới>@<host> 'id; pwd'`.

Nhóm mới thêm (`usermod -aG`) chỉ có hiệu lực ở phiên mới. Đang đăng nhập mà `id -Gn` chưa thấy nhóm
mới là chuyện bình thường, không phải lỗi.

## 9. Bài học đắt, viết lại cho lần sau

- **Khoá không passphrase là cả mô hình bảo mật gói trong một tệp copy được.** Ai copy được tệp
  `id_ed25519` là vào được máy, không cần biết gì thêm. Đặt passphrase là việc quan trọng nhất trong
  danh sách việc nhỏ.
- **Mật khẩu root từng nằm trong log phiên là mật khẩu phải đổi**, không phải "nhắc nhau đừng đọc".
- **Đừng bao giờ chỉ có một cửa.** Trước mọi thay đổi `sshd`: một phiên đang mở, hoặc một đường
  console đã kiểm được, hoặc một khoá đã cài qua panel.
- **Đừng tạo khoá hộ người dùng và đừng nhận khoá riêng của họ.** Việc cần làm chỉ là khoá công khai
  nằm trong `authorized_keys`.
