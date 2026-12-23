# G4 — kiểm sau phát hành

Dùng khi: `T9` báo xong. Không dùng lời của script làm bằng chứng duy nhất — script kiểm cái nó
được viết để kiểm.
Trả về: một trong ba kết cục, và một dòng trong `deploy.log`.

Ba kết cục, không có kết cục thứ tư:

| Kết cục | Khi | Làm gì |
|:---|:---|:---|
| giữ bản mới | mọi phép kiểm ngoài đạt, trong không có lỗi mới | sang G5 |
| quay lui | một phép kiểm ngoài hỏng, nhưng bản trước còn | `phat-hanh.sh --quay-lui`, rồi mở lỗi |
| dừng, gọi người | quay lui cũng hỏng, hoặc mất đường vào, hoặc nghi bị chiếm | `08-su-co.md`, không thử thêm |

Quay lui là hành động bình thường, không phải thất bại. Giữ một bản hỏng đang chạy mới là thất bại.

## 1. Mười hai phép kiểm từ ngoài

Chạy từ máy bạn, không phải từ máy chủ. Máy chủ kiểm chính nó thì luôn thấy mình ổn.

```
D=<tên-miền>
curl -sI https://$D | head -1                       # 1
curl -sI http://$D  | head -1                       # 2
echo | openssl s_client -connect $D:443 -servername $D 2>/dev/null | openssl x509 -noout -dates   # 3
curl -sI https://$D | grep -iE 'strict-transport|x-content-type|x-frame|referrer-policy|content-security'   # 4
for p in .env .git/HEAD .git/config backup.sql dump.sql db.sqlite3 config.php.bak .DS_Store; do
  printf '%s %s\n' "$(curl -s -o /dev/null -w '%{http_code}' https://$D/$p)" "$p"
done                                                 # 5-8
curl -sI https://admin.$D | head -1                  # 9
curl -sI https://khong-ton-tai.$D | head -1          # 10
```

| # | Phép kiểm | Đạt khi | Không đạt nghĩa là |
|:--|:---|:---|:---|
| 1 | HTTPS | `200` (hoặc `3xx` về trang đăng nhập) | app chết, hoặc TLS sai |
| 2 | HTTP | `301` sang HTTPS | còn phục vụ plaintext |
| 3 | chứng chỉ | `notAfter` còn > 30 ngày | gia hạn hỏng, sẽ sập trong tháng |
| 4 | header | có `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `X-Frame-Options` hoặc `frame-ancestors`, `Referrer-Policy` | cấu hình mẫu chưa áp |
| 5 | `/.env` | `403` hoặc `404` | bí mật tải được — dừng mọi thứ khác |
| 6 | `/.git/*` | `403` hoặc `404` | toàn bộ lịch sử tải được |
| 7 | `backup.sql`, `dump.sql` | `403` hoặc `404` | database tải được |
| 8 | `db.sqlite3`, `config.php.bak` | `403` hoặc `404` | tệp cấu hình cũ công khai |
| 9 | `admin.` | `403`/`401` từ IP ngoài, `200` từ IP cho phép | khu quản trị mở |
| 10 | host lạ | `444`, `404`, hoặc không trả lời | `default_server` đang phục vụ nhầm site |
| 11 | cổng | `nmap -Pn -p- --min-rate 1000 <ip>` chỉ thấy 22/80/443 | có cổng khác mở (Docker, app bind sai) |
| 12 | phiên bản | header không có `Server: nginx/1.x.y` | `server_tokens` chưa tắt |

Phép 11 cần quyền quét máy của chính mình; nếu không muốn quét toàn dải, quét 20 cổng hay gặp:
`nmap -Pn -p 22,80,443,3000,5000,8000,8080,5432,6379,27017,9200,15672 <ip>`.

## 2. Tám phép kiểm từ trong

```
ss -lntup | grep -v '127.0.0.1\|::1'                 # 1: chỉ 22/80/443 được ra ngoài
systemctl is-active app nginx; systemctl show -p NRestarts app   # 2
stat -c '%a %U:%G %n' /etc/app/app.env /srv/app/current /srv/app/shared/uploads   # 3
journalctl -u app --since '-5 min' -p warning --no-pager | tail -20                # 4
df -h /; df -Pi /                                     # 5
systemd-analyze security app --no-pager | tail -1     # 6
apt-get -s dist-upgrade | grep -c '^Inst'; ls /var/run/reboot-required 2>/dev/null # 7
readlink /srv/app/current; tail -3 /srv/app/deploy.log                              # 8
```

| # | Đạt khi |
|:--|:---|
| 1 | app chỉ nghe `127.0.0.1`; nginx nghe `0.0.0.0:80,443`; sshd nghe 22 |
| 2 | `active`/`active`, `NRestarts=0` |
| 3 | `640 root:app`, `current` là symlink, `uploads` thuộc `app` |
| 4 | không có dòng `error`/`critical` mới sau lần phát hành |
| 5 | đĩa còn > 20%, inode < 90% |
| 6 | điểm hardening không tụt so với lần trước |
| 7 | 0 gói bảo mật, không có cờ reboot |
| 8 | `current` trỏ bản mới, log dòng cuối `ket_qua=dat` |

## 3. Mười lăm phút yên tĩnh

Sau khi mọi phép kiểm đạt, chờ **15 phút** rồi đọc lại ba thứ — đây là cửa sổ mà lỗi chỉ xuất hiện
khi có traffic thật:

```
journalctl -u app --since '-15 min' -p warning --no-pager | tail -30
grep -c ' 502 ' /var/log/nginx/access.log 2>/dev/null
df -h /
```

Chưa tới 15 phút thì chưa bàn giao. App chết vì rò rỉ bộ nhớ thường chết ở phút thứ tám, sau khi
mọi phép kiểm đã xanh.

## 4. Ghi kết quả

```
luc=<ISO>
ban=<tên bản đang chạy>
ngoai=dat|hong:<số phép hỏng>
trong=dat|hong:<số phép hỏng>
ket_cuc=giu|quay-lui|dung
```

Dòng này vào `reports/<host>/trang-thai.txt` và vào `/srv/app/deploy.log`.

## 5. Kiểm lại hằng tháng

Cùng một script, cùng một mục đích, khác một điều: so với lần trước.

```
bash scripts/kham-vps.sh --lop <Lx> > reports/<host>/kham-$(date +%Y%m).txt
```

Ba thứ phải so: điểm từng nhóm, danh sách cổng đang mở, và số gói bảo mật đang chờ. Điểm tụt là
tín hiệu, không phải phiền toái — nó nói cái gì đó đã đổi mà bạn không đổi.

Mỗi tháng, đọc lại sổ rủi ro ở `BAN-GIAO.md` mục 7: dòng nào tới mốc sửa thì sửa, dòng nào hết lý
do chấp nhận thì đóng. Sổ rủi ro không có ngày rà là danh sách những thứ sẽ không bao giờ được sửa.
