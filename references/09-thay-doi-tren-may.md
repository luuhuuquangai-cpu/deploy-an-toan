# Thay đổi trên máy — báo trước khi ghi

Dùng khi: G1 ra `MAY_TRANG`, hoặc người dùng chọn `huong=A`/`B` trên một máy sắp bị ghi.
Trả về: một thông báo đã gửi cho người dùng (mục 2), một câu trả lời của họ, và một dòng
`may_trang=xac-nhan` hoặc `may_trang=khong` trong `reports/<host>/trang-thai.txt`.

Không có dòng đó thì **không chạy `T1`**. Đây là cổng duy nhất nằm giữa G1 và G3, và nó chỉ hỏi
một câu.

## 1. Vì sao phải báo trước

Máy trắng không có gì để mất, trừ **đường vào**. Ba thay đổi trong `T1…T10` không lùi được bằng
một lệnh: tắt đăng nhập bằng mật khẩu, tắt root, bật tường lửa mặc định chặn. Làm đúng thứ tự thì
không sao; làm khi chưa có phiên thứ hai thì mất máy cho tới lúc mở console.

Người dùng cần biết trước ba thứ, và chỉ ba thứ đó:

1. **Cái gì sẽ đổi trên máy** — tệp nào, gói nào, user nào, cổng nào (mục 3).
2. **Cái gì không lùi được** — mục 4.
3. **Đường lui** — snapshot của nhà cung cấp, và console có hay không.

Không báo trước rồi vẫn làm là đúng kiểu "agent tự quyết"; báo trước rồi hỏi từng bước một là kiểu
ngược lại, và người dùng bấm "đồng ý" ba chục lần thì lần thứ ba chục họ không đọc nữa.

## 2. Thông báo, mẫu

Gửi bằng chat, không ghi tệp. Tối đa 20 dòng, đúng ba nhóm, kết thúc bằng **một** câu hỏi.

```
Máy <host> là máy trắng — <bằng chứng ngắn: chưa có /srv/app, không dịch vụ nào ngoài sshd,
chỉ có tài khoản mặc định, uptime <n> ngày>. Điểm G1 <n>/20, thấp vì máy chưa được dựng:
đó là trạng thái bình thường của máy mới, không phải máy hỏng.

Sẽ thay đổi trên máy (11 việc, theo thứ tự):
1. Tạo user `deploy` và đặt khoá công khai của bạn vào /home/deploy/.ssh/authorized_keys.
2. Thêm /etc/ssh/sshd_config.d/00-hardening.conf: tắt mật khẩu, tắt root, chỉ `deploy` vào được;
   cài fail2ban.
3. Bật ufw: chặn vào mặc định, chỉ mở 22/80/443.
4. Nâng gói hệ thống, bật cập nhật bảo mật tự động, cài chrony; có thể phải reboot một lần.
5. Cài nginx, certbot; tạo user `app` và cây /srv/app, /etc/app.
6. Tạo /etc/app/app.env (0640 root:app) chứa bí mật của dự án.
7. Đặt cấu hình nginx + xin chứng chỉ TLS cho <tên-miền>, xoá trang mặc định của nginx.
8. Tạo unit systemd `app`, chạy bằng user `app`, giới hạn RAM.
9. Phát hành bản đầu vào /srv/app/releases, symlink current, ghi /srv/app/deploy.log.
10. Thêm /etc/sudoers.d/deploy-app: `deploy` chạy đúng một script phát hành, không thành root.
11. Ghi /srv/app/BAN-GIAO.md.

Không đụng: dữ liệu trong /home của bạn, snapshot, cấu hình mạng, các user hệ thống, gói đã cài
(chỉ nâng cấp, không gỡ), chiều ra của tường lửa.

Không lùi được bằng một lệnh: tắt đăng nhập mật khẩu + tắt root (bước 2), policy chặn vào của ufw
(bước 3), reboot ở bước 4, xoá trang nginx mặc định (bước 7). Bí mật trong app.env tạo mới, không
lấy lại bản cũ.

Đường lui: snapshot <có/không — tạo trước khi bắt đầu>, console nhà cung cấp <có/không>. Thời gian
ước tính <n> phút.
```

Câu hỏi cuối, một thẻ, ba lựa chọn:

| `id` | Câu | Lựa chọn |
|:---|:---|:---|
| `xac_nhan` | "Làm theo danh sách trên chứ?" | `Đồng ý` · `Chỉ đóng bề mặt (bước 1–4, 10), chưa đẩy app` · `Dừng` |

Ghi `may_trang=xac-nhan` khi họ chọn `Đồng ý`; `may_trang=dong-be-mat` khi chọn lựa chọn giữa;
`huong=dung` khi chọn `Dừng`. Ba giá trị này khác nhau, và `T1` chỉ chạy với hai giá trị đầu.

Thiếu console **và** thiếu snapshot: nói rõ, rồi vẫn hỏi — nhưng thêm một dòng "mất đường vào là
phải nhờ nhà cung cấp, tôi không mở lại được từ đây".

## 3. Bảng thay đổi đầy đủ

Cột "Hoàn tác" là lệnh lùi, không phải lời hứa: chỉ đúng khi còn phiên SSH hoặc còn console.

| Bước | Thay đổi trên máy | Loại | Hoàn tác |
|:---|:---|:---|:---|
| `T1` | user `deploy`, `/home/deploy/.ssh/authorized_keys` | thêm | `deluser --remove-home deploy` |
| `T2` | `/etc/ssh/sshd_config.d/00-hardening.conf`; gói `fail2ban`; `/etc/fail2ban/jail.d/sshd.local` | thêm + reload sshd | `rm` tệp conf, `sshd -t && systemctl reload ssh`; `apt-get remove fail2ban` |
| `T3` | ufw: `default deny incoming`, `allow outgoing`, `limit 22`, `allow 80,443`, bật ufw | đổi policy | `ufw disable` (policy còn, hiệu lực mất) |
| `T4` | gói hệ thống được nâng; `unattended-upgrades` bật; gói `chrony`; có thể reboot | nâng cấp | không lùi gói; reboot là một lần |
| `T5` | gói `nginx certbot python3-certbot-nginx curl rsync`; user `app`; `/srv/app/{releases,incoming,shared}`, `/srv/app/bin`, `/etc/app` | thêm | `deluser app`, `rm -rf /srv/app /etc/app`, `apt-get remove` năm gói |
| `T6` | `/etc/app/app.env` `0640 root:app` | thêm bí mật | `shred -u /etc/app/app.env` rồi xoay khoá ở nguồn |
| `T7` | `/etc/nginx/sites-available/app.conf` + symlink; xoá `sites-enabled/default`; chứng chỉ Let's Encrypt; timer certbot | thêm + sửa | trả `default` lại, `rm` conf, `certbot delete --cert-name <tên-miền>` |
| `T8` | `/etc/systemd/system/app.service`; `/var/lib/app` | thêm | `systemctl disable --now app`, `rm` unit, `rm -rf /var/lib/app` |
| `T9` | `/srv/app/releases/<thời điểm>`, symlink `/srv/app/current`, `/srv/app/deploy.log` | thêm | `sudo -n /srv/app/bin/phat-hanh.sh --quay-lui`; dọn bản cũ bằng tay |
| `T10` | `/etc/sudoers.d/deploy-app` | thêm luật | `rm /etc/sudoers.d/deploy-app`, `visudo -c` |

Bảng này là **bản chữ** của `05-trien-khai.md`; khi hai bên lệch, `05-trien-khai.md` là bản chạy và
bảng này sai. Sửa một bên thì sửa cả hai.

## 4. Không lùi được

Bốn thứ dưới đây là lý do phải hỏi trước, không phải lý do để do dự:

1. `PasswordAuthentication no` + `PermitRootLogin no` — mất khoá là mất máy, chỉ còn console.
2. `ufw default deny incoming` — quên mở 22 trước khi `enable` là tự khoá ngoài.
3. Reboot ở `T4` — máy đang chạy gì cũng dừng; với máy trắng thì không sao, với máy đang chạy thì
   là downtime.
4. Bí mật mới trong `/etc/app/app.env` — bản cũ trong lịch sử git **không** quay lại được, phải xoay.

## 5. Máy trắng khác máy đang chạy ở chỗ nào

| | Máy trắng | Máy đang chạy |
|:---|:---|:---|
| Việc phải giữ | không có gì | app, dữ liệu, chứng chỉ, cron, khoá của người khác |
| Đường `huong=` | `A`, chạy đủ `T1…T10` | `B`: bỏ `T5`, `T9` chạy lại bản đang chạy |
| Rủi ro chính | tự khoá đường vào | làm hỏng thứ đang phục vụ người dùng |
| Thông báo ở mục 2 | đủ mười một việc | chỉ những việc thật sự chạy, phần còn lại ghi "đã có" |

Điểm G1 của máy trắng thường 6–10/20 vì nhóm 3/4/5/9 bằng 0 — máy mới chưa có tường lửa, chưa bật
cập nhật tự động, chưa có sao lưu. Đó không phải máy hỏng, và cũng không phải lý do dựng lại máy:
`MAY_TRANG` + danh sách thay đổi là câu trả lời đúng.

## 6. Kiểm

- Thông báo có đủ ba nhóm (thay đổi / không đụng / không lùi được) và đúng một câu hỏi.
- `trang-thai.txt` có `may_trang=` với một trong ba giá trị ở mục 2.
- Snapshot và console đã hỏi và đã ghi câu trả lời, kể cả khi câu trả lời là "không có".
