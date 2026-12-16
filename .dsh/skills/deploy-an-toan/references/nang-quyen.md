# Nâng quyền: ba tầng, bốn đường, chọn đường hẹp nhất

Tệp này trả lời ba câu hỏi mà người mới (và cả agent) hỏi sai nhiều nhất:

- "Máy đã có khoá SSH rồi, sao vẫn hỏi mật khẩu?"
- "Tài khoản tôi có toàn quyền, sao vẫn không ghi được vào thư mục web?"
- "Cấp root cho tiện thì sao?"

Câu trả lời ngắn: **ba thứ đó là ba tầng khác nhau, và chúng không thay nhau được.** Hiểu sai chỗ
này là gốc của phần lớn vòng lặp trong một lần deploy.

Ghi chú nguồn: các mục đánh dấu **đã chạy thật** là những thứ đã chạy trên một VPS Ubuntu 24.04
thật trong workspace này. Mục đánh dấu **chưa chạy thật** là quy trình đúng về cơ chế nhưng chưa
được dùng trên máy thật — đọc kỹ trước khi tin.

## 1. Ba tầng, đừng lẫn

| Tầng | Ai quyết định | Mở bằng | Không liên quan tới |
|:---|:---|:---|:---|
| Đăng nhập SSH | `sshd` + `~/.ssh/authorized_keys` của từng user | private key, hoặc mật khẩu nếu `PasswordAuthentication yes` | quyền file, `sudo` |
| Quyền file | kernel: chủ, nhóm, mode trên từng đường dẫn | bit `w` trên file; `w` **và** `x` trên thư mục cha khi tạo file mới | khoá SSH, `sudo` |
| Nâng quyền | PAM → `/etc/shadow`; sudoers; polkit/D-Bus | mật khẩu, luật `NOPASSWD`, hoặc đã là root | khoá SSH |
| Sandbox tiến trình | systemd unit | `ProtectSystem=`, `ReadWritePaths=` | ai đăng nhập được |

Hai hệ quả dùng ngay:

- **Sửa hay xoá file đã có** → cần `w` trên chính file đó. Không cần `w` trên thư mục cha.
- **Tạo file mới** → cần `w` **và** `x` trên thư mục cha. `/etc` là `root:root 0755` nên mọi thứ
  "tạo mới trong `/etc`" đều bắt buộc root, kể cả khi file đích chưa tồn tại để mà phân quyền.

## 2. Vì sao "đã có khoá" mà vẫn bị hỏi mật khẩu — **đã chạy thật**

Khoá SSH chỉ chứng minh bạn là `deploy` với `sshd`. Hết. `sudo` và `su` không đọc khoá SSH: chúng
đi qua PAM, so với `/etc/shadow`. Đo trên máy thật:

```
sudo -n true                      → sudo: a password is required
sudo -l -U deploy                 → (ALL : ALL) ALL                ← toàn quyền, nhưng phải nhập mật khẩu
                                    (ALL) NOPASSWD: … systemctl restart <svc>, reload nginx, status *, cat * …
```

Và đây là chỗ chết người: tài khoản `deploy` được tạo bằng `adduser --disabled-password`, tức
`/etc/shadow` không có mật khẩu để so. Nên `sudo` hỏi, và **mọi mật khẩu đều sai** — kể cả mật
khẩu root đưa vào `sudo -S`. Đường duy nhất còn lại là `su - root` với mật khẩu **của root**.

Ba lệnh để biết mình đang ở tầng nào:

```
sudo -n true; echo "exit=$?"                  # 0 = đang có NOPASSWD cho lệnh này
sudo -l -U <user>                             # danh sách luật thật, gồm cả NOPASSWD
passwd -S <user>                              # L = khoá, P = có mật khẩu, NP = không mật khẩu
```

**Luật rút ra:** đừng tạo tài khoản vận hành bằng `--disabled-password` rồi vẫn trông vào `sudo` có
mật khẩu. Chọn một trong hai, và nói rõ với người dùng:

| Chọn | Được gì | Phải làm thêm |
|:---|:---|:---|
| Tài khoản **có** mật khẩu | `sudo` hoạt động bình thường, có xác thực lại | đặt mật khẩu cho user (`passwd deploy`), không dùng `--disabled-password` |
| Tài khoản **không** mật khẩu | không có mật khẩu nào trên đĩa để lộ | phải có `NOPASSWD` hẹp hoặc quyền nhóm, không dựa vào `sudo` |

## 3. Bốn đường, xếp từ hẹp tới rộng

| # | Đường | Người có khoá làm được gì | Giá phải trả | Chọn khi |
|:--|:---|:---|:---|:---|
| 1 | **Nhóm ghi + `setgid`** trên cây của dự án | ghi/xoá đúng trong cây đó | nội dung web do người giữ khoá kiểm soát | đích là mã nguồn hay tài liệu của một site |
| 2 | **`NOPASSWD` một script cố định** | chạy đúng một hành động, không tham số | phải viết và bảo trì script đó | đích là một hành động (giải nén, reload, đặt cấu hình) |
| 3 | **`NOPASSWD: ALL`** | mọi lệnh bằng root | khoá = root | chỉ khi đã chấp nhận mất ranh giới, và có lý do viết ra |
| 4 | **Thêm khoá vào `/root/.ssh/`** hoặc `PermitRootLogin prohibit-password` | đăng nhập thẳng root | khoá = toàn máy, log mất dấu ai làm gì | gần như không bao giờ |

Đường 1 và 2 hay bị bỏ qua vì nghĩ "phải sudo mới xong". Sai: phần lớn việc deploy chỉ là **ghi vào
một cây thư mục của dự án**, và việc đó giải bằng quyền nhóm, không cần nâng quyền hệ thống.

## 4. Đường 1 — nhóm ghi + `setgid` — **đã chạy thật**

Chạy một lần bằng root, sau đó tài khoản deploy ghi trực tiếp, không `sudo`, không `su`:

```bash
usermod -aG <nhom-so-huu> <user-deploy>
chgrp -R <nhom-so-huu> /opt/<du-an>
chmod -R g+rwX /opt/<du-an>
find /opt/<du-an> -type d -exec chmod g+s {} +
```

Bốn dòng, mỗi dòng một việc:

- `usermod -aG` đưa tài khoản vào nhóm sở hữu. **Chỉ có hiệu lực ở phiên SSH mới** — đang đăng nhập
  thì `exit` rồi vào lại.
- `chgrp -R` đổi nhóm của cả cây. Không đổi **chủ**: app vẫn là chủ, nên app không bị ảnh hưởng.
- `g+rwX` bật ghi cho nhóm; `X` (hoa) chỉ cấp `x` cho thư mục và cho file vốn đã có `x`, nên không
  biến file cấu hình thành file chạy được.
- `g+s` (setgid) để tệp mới do tài khoản deploy tạo ra vẫn mang nhóm đúng. Thiếu dòng này thì file
  mới thuộc nhóm riêng của người tạo và lần ghi sau lại hỏng.

Kiểm, bằng chính tài khoản deploy, sau khi mở phiên mới:

```
id -Gn | tr ' ' '\n' | grep -qx <nhom-so-huu> && echo NHOM_OK
test -w /opt/<du-an> && echo GHI_OK
touch /opt/<du-an>/.thu && rm /opt/<du-an>/.thu && echo TAO_XOA_OK
```

Hậu quả phải nói ra, một lần, không giấu: **ai giữ private key sửa được nội dung site.** Đó là giá
của một tài khoản deploy; không có cấu hình nào vừa cho tài khoản đó đẩy mã, vừa chặn người giữ khoá
đẩy mã — vì đó là cùng một quyền.

Đừng quên: `setgid` chỉ áp cho thư mục **đã có** lúc chạy `find`. Thư mục tạo sau bằng user khác thì
lại phải `chmod g+s` lại.

## 5. Đường 2 — `NOPASSWD` cho một script cố định — **chưa chạy thật**

Hẹp hơn đường 1 khi việc cần làm không phải "ghi", mà là "làm đúng một thao tác có kiểm tra". Mẫu:

```bash
# /usr/local/sbin/du-an-deploy — root:root 0755, không nhận tham số
#!/bin/bash
set -euo pipefail
DEST=/opt/<du-an>
PATCH=/tmp/du-an-patch.tar.gz

[ -f "$PATCH" ] || { echo "thiếu $PATCH"; exit 1; }
[ "$(stat -c %U "$PATCH")" = <user-deploy> ] || { echo "gói không thuộc $USER"; exit 1; }
tar tzf "$PATCH" | grep -qE '^/|(^|/)\.\.' && { echo "gói có đường dẫn tuyệt đối hoặc .."; exit 1; }
tar xzf "$PATCH" -C "$DEST"
```

Rồi cấp đúng một luật:

```bash
printf '%s ALL=(root) NOPASSWD: /usr/local/sbin/du-an-deploy\n' <user-deploy> \
  > /etc/sudoers.d/90-du-an-deploy
chown root:root /etc/sudoers.d/90-du-an-deploy
chmod 0440 /etc/sudoers.d/90-du-an-deploy
visudo -cf /etc/sudoers.d/90-du-an-deploy          # phải ra: parsed OK
```

Ba thứ làm nên "hẹp": script **không nhận tham số**, nó tự kiểm chủ của gói, và nó từ chối đường dẫn
tuyệt đối hay `..` trong tar. Thiếu một trong ba thì luật này bằng `NOPASSWD: ALL` trên thực tế —
người dùng chỉ cần đặt một file tar độc là chạy được lệnh tuỳ ý dưới quyền root.

## 6. Đường 3 — `NOPASSWD: ALL` — **đang dùng thật, có giá**

Đo bằng lệnh, đừng đoán:

```
grep -rn 'NOPASSWD' /etc/sudoers /etc/sudoers.d/ 2>/dev/null
sudo -l -U <user> | sed -n '/NOPASSWD/p'
```

Nếu ra `(ALL : ALL) NOPASSWD: ALL` thì tài khoản đó **là root**. Viết ra một dòng trong bàn giao,
đừng để nó nằm im trong `sudoers.d`. Nếu không có lý do viết ra được thì hạ xuống đường 1 hay 2.

## 7. `NOPASSWD` cho lệnh nhận tham số = đường đọc mọi tệp — **đã gặp thật**

Trong một profile thật, danh sách `NOPASSWD` có `cat *`. Nghe vô hại, nhưng:

```
sudo cat /etc/shadow      # khớp `cat *`, chạy bằng root, in hash mật khẩu
```

Vì vậy các mục sau **không** phải "hẹp" dù trông như vậy: `cat`, `less`, `more`, `head`, `tail`,
`awk`, `sed`, `grep`, `find`, `tar`, `vi`/`vim`/`nano`, `systemctl edit`, `journalctl -u` kèm
`--follow`, `env`, `install`, `cp`, `mv`, `chmod`, `chown`. Cách kiểm:

```
sudo -l -U <user> | grep -nE 'NOPASSWD.*\b(cat|less|more|head|tail|awk|sed|grep|find|tar|vi|vim|nano|cp|mv|install|chmod|chown|env)\b'
```

Ra dòng nào thì dòng đó là đường leo thang. Xoá được thì xoá; phải giữ thì ghi vào bàn giao kèm một
câu "tài khoản này đọc được mọi tệp của root".

`systemctl status *`, `is-active *`, `list-units *`, `show *`, `cat *` — ba cái đầu tương đối vô hại,
`cat *` thì không.

## 8. `systemctl` cần root kể cả khi file đã đặt đúng

Đặt được unit file chưa đủ: `systemctl` nói chuyện với PID 1 qua D-Bus, nên nó kiểm quyền ở tầng
polkit chứ không chỉ ở tầng file. Phiên không đủ quyền nhận:

```
Failed to reload daemon: Interactive authentication required.
```

Đây là lý do hay gặp của "file đã có mà service không chạy". Hai cách xử lý, đúng thứ tự:

1. Chạy bằng `sudo` trong phiên có TTY (`ssh -t`), không chạy trong script không TTY — không TTY thì
   `sudo` treo tới hết giờ.
2. Cấp `NOPASSWD` **hẹp** cho đúng lệnh cần: `systemctl restart <svc>`, `reload nginx`. `daemon-reload`
   là lệnh riêng, phải cấp riêng; đừng cấp `systemctl *`.

## 9. Máy đã có app thì không dựng lại `/srv/app` — **đã gặp thật**

Runbook `B8` dựng `/srv/app` cho máy trắng. Máy mua sẵn hoặc máy đang chạy thường khác hẳn:

```
/opt/<du-an>                        chủ: <user-dich-vu>, mode 755
/etc/systemd/system/<du-an>.service User=<user-dich-vu>
/etc/nginx/sites-available/<du-an>.conf
```

Luật khi gặp máy như vậy:

- **Không đổi chủ cây web.** app phải là chủ để app ghi được; đổi sang `root` là app chết.
- **Không di chuyển sang `/srv/app` giữa chừng.** Đường lui và bàn giao đang trỏ vào đường dẫn cũ;
  di chuyển là tự làm gãy cả hai. Ghi nhận cấu trúc hiện tại vào bàn giao, đừng tái cấu trúc.
- **Cấp ghi bằng nhóm** (đường 1), không cấp root chỉ để ghi được một thư mục.
- `/etc/nginx` và `/etc/systemd` vẫn `root:root` — đúng như nó phải thế; cần root thật, dùng đường 2
  với `NOPASSWD` hẹp cho `reload nginx`.
- Nhiều site trên một máy: mỗi site một nhóm sở hữu riêng, tài khoản deploy vào cả ba nhóm nếu nó
  phụ trách cả ba. Kiểm bằng `id -Gn`.

## 10. `sudoers`: cách ghi để không tự bắn chân

- Tệp trong `/etc/sudoers.d/`, tên **không có dấu chấm** và không có `~` (sudo bỏ qua tệp có dấu
  chấm — đây là lý do một luật "đã thêm" mà không có tác dụng).
- Chủ `root:root`, mode `0440`. Mode khác là sudo từ chối cả tệp.
- Viết ra tệp tạm, kiểm bằng `visudo -cf <tệp-tạm>`, rồi mới `install` vào chỗ thật. Sửa trực tiếp
  bằng `sed` rồi mới kiểm là cách mất đường nâng quyền.
- Sau mỗi lần sửa: `visudo -c` (kiểm cả cây) và `sudo -l -U <user>` (đọc luật thật của user đó).
- Luật sai một ký tự làm `sudo` từ chối **toàn bộ** — kể cả luật cũ đúng. Trên máy chỉ có một đường
  vào bằng root thì đó là sự cố, không phải lỗi nhỏ.

## 11. Ba câu người dùng hay hỏi, và câu trả lời đúng tầng

**"Tôi full quyền mà, sao vẫn hỏi mật khẩu?"** — `(ALL:ALL) ALL` nghĩa là *được phép* làm mọi thứ,
không phải *không cần xác thực*. `sudo` vẫn hỏi mật khẩu của chính bạn; muốn khỏi hỏi thì phải có
luật `NOPASSWD` riêng. Tài khoản tạo bằng `--disabled-password` thì không có mật khẩu nào để trả lời
— xem mục 2.

**"Sao không cho tài khoản deploy ghi thẳng vào thư mục web?"** — Được, và thường là đúng (đường 1).
Cái mất là: người giữ khoá sửa được nội dung site. Cái không mất: bí mật, vì bí mật nằm ở `/etc`
với quyền `0640`.

**"Cấp root cho tiện thì sao?"** — Thì mọi người giữ private key đều là root. Và nếu khoá không có
passphrase, "mọi người" nghĩa là "bất kỳ ai copy được một file 399 byte".

## 12. Luật hẹp cho script phát hành — ba dòng sudoers

Đây là đường 2 ở mục 5, áp cho việc có thật: phát hành và quay lui. Nó khác mục 5 ở một điểm quyết
định: `phat-hanh.sh` **nhận tham số** (đường dẫn artifact), và `NOPASSWD: /srv/app/bin/phat-hanh.sh *`
là `NOPASSWD: ALL` trá hình — người dùng truyền được bất kỳ đường dẫn nào. Vì vậy script có thêm chế
độ **không tham số**: nó tự lấy bản mới nhất trong `/srv/app/incoming`.

Cơ chế làm nên tính hẹp: **luật sudoers không có tham số chỉ khớp đúng lời gọi không tham số.**

```
deploy ALL=(root) NOPASSWD: /srv/app/bin/phat-hanh.sh
deploy ALL=(root) NOPASSWD: /srv/app/bin/phat-hanh.sh --quay-lui
deploy ALL=(root) NOPASSWD: /usr/bin/systemctl restart app
```

Ba dòng, ba lý do:

- **dòng 1** — phát hành. Script tự chọn artifact trong `/srv/app/incoming` và tự kiểm sha256 từ tệp
  `<artifact>.sha256` đi kèm; thiếu tệp đó thì nó từ chối. `deploy` không truyền được đường dẫn
  khác, nên không đưa được gói từ ngoài thư mục nhận vào.
- **dòng 2** — quay lui, đúng một tham số. Đường lui một lệnh không được đòi mật khẩu: quay lui lúc
  3 giờ sáng không phải lúc đi tìm mật khẩu root.
- **dòng 3** — khởi động lại service khi cần, và **không có `*`**. `systemctl *` là toàn quyền root,
  vì `systemctl edit` ghi được tệp tuỳ ý (`khong-lam.md` mục 2).

Giới hạn phải nói ra: luật này cho `deploy` chạy một chương trình bằng root. Gói xấu nhất vẫn chỉ
chạy được dưới quyền `app`, đúng quyền mà `deploy` đã có sẵn qua đường 1 — chứ không thành lệnh của
root, vì script không thực thi nội dung nào từ artifact: nó giải nén, từ chối `.env` và khoá riêng,
đặt `root:app` chỉ đọc, rồi chuyển symlink.

Đặt tệp: chủ `root:root`, mode `0440`, tên không có dấu chấm (mục 10), `visudo -cf` trước khi dùng.
Kiểm: `sudo -l -U deploy`, `grep -rn NOPASSWD /etc/sudoers.d/`. Gỡ: xoá tệp rồi `visudo -c`.

Bước nào đặt luật này, và phép kiểm bắt buộc đi kèm: `quy-trinh.md` B12.5.
