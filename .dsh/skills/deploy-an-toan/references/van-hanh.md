# Sổ tay vận hành — mười việc bạn tự làm được

Tệp này viết cho người **không biết lập trình**. Mỗi việc ghi đủ bốn thứ: khi nào cần, gõ gì, bạn
sẽ thấy gì, và thấy khác thì làm gì. Không việc nào ở đây cần hiểu code.

Trước khi làm việc nào, đọc mục 0 — nó giải thích gõ lệnh ở đâu và ba từ bạn sẽ gặp liên tục.

Đường dẫn và cổng trong tệp này là **mặc định của skill**. Con số thật của máy bạn ở
`/srv/app/BAN-GIAO.md`, và mục 2 của tệp đó là bảng đường dẫn thật. Hai tệp nói khác nhau thì tin
`BAN-GIAO.md`.

## 0. Trước khi bắt đầu: gõ lệnh ở đâu

Bạn không mở web để làm những việc dưới đây. Bạn mở **terminal** — một cửa sổ chỉ có chữ, nơi bạn
gõ lệnh và máy trả lời bằng chữ. Trên Windows: mở **Windows Terminal** hoặc **PowerShell**.

**Bước 1 — vào máy chủ.** Gõ dòng này, thay `<IP máy chủ>` bằng địa chỉ thật:

```
ssh deploy@<IP máy chủ>
```

Lần đầu nó hỏi `Are you sure you want to continue connecting?` — gõ `yes` rồi Enter. Sau đó bạn
đứng trong máy chủ: dấu nhắc đổi thành `deploy@tên-máy:~$`. Mọi lệnh trong tệp này gõ tiếp ở đó.
Gõ `exit` để ra.

**Bước 2 — ba từ bạn sẽ gặp:**

| Từ | Nghĩa đời thường |
|:---|:---|
| `sudo` | "cho tôi mượn quyền quản trị một lệnh". Bạn là `deploy`, không phải chủ máy; việc gì đụng tới cấu hình thì cần `sudo` phía trước. Không có `sudo` thì máy từ chối, và nó từ chối **trước khi** làm gì — không hỏng gì cả |
| `sudo -n` | như `sudo`, nhưng "làm luôn, đừng hỏi mật khẩu". Nếu lệnh đó cần mật khẩu thì nó báo lỗi ngay thay vì treo chờ bạn. Lệnh trong tệp này dùng `-n` vì chúng nằm trong danh sách được phép sẵn — treo chờ mật khẩu là kiểu hỏng khó hiểu nhất |
| `systemctl` | công tắc của một dịch vụ: `status` xem, `restart` khởi động lại, `is-active` hỏi còn chạy không |
| `journalctl` | đọc sổ ghi sự kiện của máy. Log của app nằm ở đây, không nằm trong thư mục dự án |

**Ba điều cấm khi gõ lệnh:**

- Không dán một khối lệnh dài lấy từ đâu đó mà không đọc từng dòng. Lệnh trong tệp này thì dán
  được, vì chúng đã được kiểm.
- Không gõ lệnh có `rm` khi chưa chắc chắn xoá cái gì. `rm` không có thùng rác.
- Gặp lệnh chạy mãi không dừng (như `journalctl -f`): bấm `Ctrl+C` để thoát. Đó là cách dừng, không
  phải lỗi.

## 1. Kiểm trang web còn sống — 30 giây

**Khi nào:** khách báo web lỗi, hoặc sau khi bạn vừa phát hành bản mới, hoặc mỗi sáng.

```
curl -sS -o /dev/null -w '%{http_code} %{time_total}s\n' https://vidu.example/
```

`curl` là lệnh "mở trang này rồi in ra thông tin", không mở trình duyệt. Thay `vidu.example` bằng
tên miền thật của bạn.

**Bạn sẽ thấy:** `200 0.214s`. Đọc hai số: `200` là trang trả lời được, thời gian dưới 1 giây là
máy không quá tải.

**Thấy mã khác 200** thì tra bảng này trước khi làm gì:

| Mã | Nghĩa | Bước tiếp theo |
|:---|:---|:---|
| 502 | nginx sống, app chết | việc 2 |
| 503 | nginx sống, app không kịp trả lời | việc 3, xem log |
| 404 | nginx sống, không có file hay cấu hình cho đường dẫn đó | kiểm `server_name` trong cấu hình nginx |
| 000 | không kết nối được | máy chủ hoặc DNS, không phải app |

## 2. Xem app có đang chạy không

**Khi nào:** web trả 502, hoặc bạn không chắc app còn sống.

```
systemctl is-active app && systemctl is-enabled app
```

**Bạn sẽ thấy:** hai dòng `active` và `enabled`.

- `active` = đang chạy.
- `enabled` = tự lên khi máy khởi động lại. Thiếu dòng này thì máy reboot là web tắt cho tới khi
  bạn vào bật tay.

**Chết thì đọc lý do ngay trong lần chạy này:**

```
systemctl status app --no-pager -l
journalctl -u app -n 50 --no-pager
```

Dòng `Active:` nói chết lúc nào và vì sao; mấy dòng cuối của `journalctl` là lời cuối của app trước
khi chết. Đọc dòng cuối cùng trước — thường nó nói thẳng thiếu file gì hoặc cổng nào bị chiếm.

## 3. Đọc log khi có lỗi

**Khi nào:** bạn vừa nghe khách báo lỗi, hoặc app chết mà chưa biết vì sao.

```
journalctl -u app -n 100 --no-pager
journalctl -u app -f | grep -E 'ERROR|FATAL|Exception'
```

Dòng đầu: 100 dòng gần nhất, in ra rồi dừng. Dòng thứ hai: chạy mãi và in ra **ngay khi có lỗi
mới** — dùng khi bạn đang chờ tái hiện một lỗi. Thoát bằng `Ctrl+C`.

Log của nginx ở chỗ khác, và là chỗ duy nhất cho biết khách bị chặn hay bị chuyển hướng:

```
tail -n 50 /var/log/nginx/vidu.error.log
tail -n 20 /var/log/nginx/vidu.access.log
```

`tail` nghĩa là "in ra mấy dòng cuối". `error.log` là lỗi, `access.log` là từng lượt khách vào.
Tên file mang tên miền — máy bạn dùng tên miền khác thì tên file khác; xem tên thật bằng
`ls /var/log/nginx/`.

**Đừng xoá file log để "cho gọn".** logrotate tự cắt log cũ. Xoá tay là mất đúng đoạn cần đọc khi
sự cố.

## 4. Khởi động lại app — 3 giây, khách không thấy gì

**Khi nào:** app treo, hoặc bạn vừa sửa `/etc/app/app.env` (file chứa mật khẩu database và cấu
hình — app chỉ đọc file này lúc khởi động, nên sửa xong phải khởi động lại).

```
sudo -n systemctl restart app && sleep 2 && curl -fsS http://127.0.0.1:3000/healthz
```

`127.0.0.1` nghĩa là "chính máy này" — đây là kiểm từ bên trong, không đi qua Internet. Cổng `3000`
là cổng nội bộ của app; máy bạn dùng cổng khác thì đọc ở `BAN-GIAO.md` mục 2.

**Bạn sẽ thấy:** `ok` hoặc một chuỗi JSON ngắn, không có lỗi.

Lệnh này chỉ khởi động lại app, không đụng tới nginx, nên không có khoảng trống phục vụ.

## 5. Quay lui về bản trước — một lệnh

**Khi nào:** bản vừa phát hành có lỗi, và bạn cần web chạy lại bản cũ **ngay**.

```
sudo -n /srv/app/bin/phat-hanh.sh --quay-lui
curl -fsS https://vidu.example/healthz
```

**Bạn sẽ thấy:** script in ra tên bản đã quay về, rồi `/healthz` trả `200`. Mất dưới 30 giây.

**Điều phải biết trước khi bấm: quay lui chỉ đưa mã về bản cũ.** Nếu bản mới đã chạy migration
(đoạn lệnh sửa cấu trúc database) thì mã cũ có thể không đọc được dữ liệu mới. Lúc đó đường lui là
phục hồi bản sao lưu ở việc 10, và bạn mất dữ liệu phát sinh sau mốc sao lưu. **Không tự làm một
mình — gọi người phụ trách.**

## 6. Thêm hoặc xoá người được vào khu vực có mật khẩu

**Khi nào:** chỉ khi dự án của bạn **có** khu vực riêng cần mật khẩu (ví dụ trang quản trị nội bộ).
Dự án không có khu vực đó thì bỏ qua việc này — không có file nào để sửa.

```
sudo htpasswd -B /etc/<tên-dự-án>-auth/htpasswd ten-moi    # thêm, gõ mật khẩu tại dấu nhắc
sudo htpasswd -D /etc/<tên-dự-án>-auth/htpasswd ten-cu     # xoá
sudo systemctl reload nginx                                 # áp dụng, không cần restart
```

Tên thư mục thật (`<tên-dự-án>-auth`) ghi ở `BAN-GIAO.md` mục 2. `htpasswd` là công cụ quản lý
danh sách tài khoản cho khu vực đó; `-B` là kiểu băm mật khẩu mạnh nhất hiện có — đừng bỏ, mặc
định trên một số bản là kiểu băm yếu, và file này là thứ đứng giữa Internet với khu vực riêng.

**Bạn sẽ thấy:** `Adding password for user ten-moi` rồi lệnh reload không in gì.

Thử bằng **cửa sổ ẩn danh** của trình duyệt — cửa sổ thường đã lưu phiên cũ nên vẫn vào được dù
mật khẩu đã đổi, và bạn sẽ tưởng việc xoá không có tác dụng.

## 7. Xem file khách đã tải lên

**Khi nào:** khách báo ảnh vỡ, hoặc mỗi tháng kiểm dung lượng đĩa.

```
ls -lht /srv/app/shared/uploads | head -n 20
du -sh /srv/app/shared/uploads
```

Dòng đầu: 20 file mới nhất kèm kích thước. Dòng thứ hai: tổng dung lượng. Đĩa đầy là app chết, và
nó luôn bắt đầu từ thư mục này.

**Chỉ đọc, đừng sửa hay xoá file trong đây bằng tay.** Tên file do app đặt; xoá tay là database
còn trỏ tới một file không tồn tại, và người dùng thấy ảnh vỡ.

## 8. Đọc nhật ký phát hành — bản nào đang chạy, ai đẩy

**Khi nào:** cần biết máy đang chạy bản nào (để báo lỗi, để so với lúc còn tốt), hoặc nghi có
người phát hành mà bạn không biết.

```
tail -n 30 /srv/app/deploy.log
readlink -f /srv/app/current
ls -1 /srv/app/releases | tail -n 5
```

**Bạn sẽ thấy:** `deploy.log` mỗi dòng một sự kiện kèm giờ; `readlink` in ra đường dẫn đầy đủ của
bản đang chạy; dòng cuối là 5 bản gần nhất.

Cần đúng số bản đang chạy để báo lỗi: nó là thư mục cuối trong kết quả `readlink -f`, dạng
`2026-12-13T04-15-02-137Z`.

## 9. Kiểm chứng chỉ còn hạn

**Khi nào:** trình duyệt cảnh báo trang không an toàn, hoặc mỗi quý một lần.

```
sudo certbot certificates | grep -E 'Certificate Name|Expiry'
curl -sI https://vidu.example | head -n 1
```

**Bạn sẽ thấy:** ngày hết hạn còn hơn 30 ngày, và dòng đầu `HTTP/2 200`.

Chứng chỉ sống 90 ngày và tự gia hạn hai lần mỗi ngày; bạn chỉ cần kiểm khi thấy trình duyệt cảnh
báo. Gia hạn hỏng thì thử tay một lần, xem lỗi thật:

```
sudo certbot renew --dry-run
```

`--dry-run` là tập dượt: nó làm mọi bước trừ bước cuối, nên không đụng tới chứng chỉ thật.

## 10. Kiểm sao lưu — và thử phục hồi một lần

**Khi nào:** mỗi tháng kiểm có file mới; mỗi quý thử phục hồi một lần.

```
ls -lht /var/backups | head -n 5
sudo -u postgres pg_restore --list /var/backups/<file>.dump | head -n 10
```

**Bạn sẽ thấy:** có file mới trong 24 giờ, và `pg_restore --list` in ra danh sách bảng.

Dòng thứ hai quan trọng hơn dòng đầu: file dump hỏng vẫn nằm đó với kích thước bình thường, chỉ khi
đọc được nó mới chứng minh bản sao lưu dùng được.

Lệnh đúng phụ thuộc **database của bạn là loại nào**. Loại đó ghi ở `BAN-GIAO.md` mục 6, dòng
"Database". Không thấy ghi thì hỏi người phụ trách — đừng đoán, vì ba loại dưới đây dùng ba bộ lệnh
khác nhau và không thay nhau được:

| Database | Dump | Kiểm file dump | Phục hồi thử |
|:---|:---|:---|:---|
| PostgreSQL (mặc định) | `sudo -u postgres pg_dump -Fc <db> > /var/backups/<file>.dump` | `sudo -u postgres pg_restore --list <file>.dump` | bốn lệnh ở dưới |
| MySQL / MariaDB | `mysqldump --single-transaction <db> > /var/backups/<file>.sql` | `grep -c 'CREATE TABLE' <file>.sql` | `mysql -e 'CREATE DATABASE app_kiemtra'`, `mysql app_kiemtra < <file>.sql`, `mysql -e 'SHOW TABLES' app_kiemtra` |
| SQLite | `sqlite3 <tệp>.db ".backup '/var/backups/<file>.db'"` | `sqlite3 <file>.db '.tables'` | `cp <file>.db app_kiemtra.db` rồi `sqlite3 app_kiemtra.db '.tables'` |

Bốn lệnh phục hồi thử cho PostgreSQL, mỗi quý một lần, vào database tạm — **không** đụng database
thật:

```
sudo -u postgres createdb app_kiemtra
sudo -u postgres pg_restore -d app_kiemtra /var/backups/<file>.dump
sudo -u postgres psql -d app_kiemtra -c '\dt'
sudo -u postgres dropdb app_kiemtra
```

**Bạn sẽ thấy:** `\dt` liệt kê bảng, rồi database tạm bị xoá. Bước này hỏng nghĩa là bản sao lưu
của bạn không tồn tại trên thực tế, dù trong thư mục có file.

## Ba việc không tự làm

| Việc | Vì sao phải gọi người phụ trách |
|:---|:---|
| Phục hồi dữ liệu từ bản sao lưu | ghi đè database thật; chọn sai mốc là mất dữ liệu không lấy lại được |
| Nghi máy bị xâm nhập | mọi thao tác dọn dẹp đều xoá bằng chứng; thứ tự sai làm mất khả năng truy nguyên |
| Đổi tên miền hoặc đổi IP | cần sửa DNS, cấu hình nginx, xin lại chứng chỉ, và có 5–60 phút web gián đoạn |

Ngoài ba việc trên, mười việc trong tệp này là toàn bộ những gì một tuần vận hành bình thường cần
tới. Muốn hiểu máy này gồm những gì trước khi làm: đọc `references/he-thong.md`.
