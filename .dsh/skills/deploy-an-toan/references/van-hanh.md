# Sổ tay vận hành — mười việc bạn tự làm được

Không cần biết lập trình. Mỗi việc ghi rõ: làm gì, gõ gì, kết quả đúng trông thế nào, và khi nó
sai thì đọc ở đâu. Mọi lệnh chạy sau khi đã SSH vào máy chủ bằng tài khoản `deploy`.

Đường dẫn và cổng trong file này là mặc định. Bản thật của dự án bạn ở `/srv/app/BAN-GIAO.md`,
mở file đó trước nếu tên thư mục hoặc cổng khác.

## 1. Kiểm trang web còn sống — 30 giây

```
curl -sS -o /dev/null -w '%{http_code} %{time_total}s\n' https://vidu.example/
```

Kết quả đúng: `200 0.214s`. Đọc hai số: mã 200 là trang trả lời được, thời gian dưới 1 giây là
máy không quá tải.

Mã khác 200 thì tra theo bảng này trước khi làm gì:

| Mã | Nghĩa | Bước tiếp theo |
|:---|:---|:---|
| 502 | nginx sống, app chết | việc 2 |
| 503 | nginx sống, app không kịp trả lời | việc 3, xem log |
| 404 | nginx sống, không có file/cấu hình cho đường dẫn đó | kiểm `server_name` trong cấu hình nginx |
| 000 | không kết nối được | máy chủ hoặc DNS, không phải app |

## 2. Xem app có đang chạy không

```
systemctl is-active app && systemctl is-enabled app
```

Kết quả đúng: hai dòng `active` và `enabled`. `active` là đang chạy; `enabled` là tự lên khi
máy khởi động lại. Thiếu dòng thứ hai thì máy reboot là web tắt tới khi bạn vào bật tay.

Chết thì đọc lý do ngay trong lần chạy này:

```
systemctl status app --no-pager -l
journalctl -u app -n 50 --no-pager
```

## 3. Đọc log khi có lỗi

```
journalctl -u app -n 100 --no-pager
journalctl -u app -f | grep -E 'ERROR|FATAL|Exception'
```

Dòng đầu là 100 dòng gần nhất. Dòng thứ hai chạy mãi và in ra ngay khi có lỗi mới; thoát bằng
`Ctrl+C`. Đây là thứ nên mở khi bạn vừa nghe khách báo web lỗi.

Log của nginx ở chỗ khác, và là chỗ duy nhất cho biết khách bị chặn hay bị chuyển hướng:

```
tail -n 50 /var/log/nginx/vidu.error.log
tail -n 20 /var/log/nginx/vidu.access.log
```

Đừng xoá file log để "cho gọn": logrotate tự cắt. Xoá tay là mất đúng đoạn cần đọc khi sự cố.

## 4. Khởi động lại app — 3 giây, khách không thấy gì

```
sudo systemctl restart app && sleep 2 && curl -fsS http://127.0.0.1:3082/healthz
```

Kết quả đúng: `ok` hoặc một chuỗi JSON ngắn, không có lỗi. Lệnh này chỉ khởi động lại app, không
đụng tới nginx, nên không có khoảng trống phục vụ.

Chỉ dùng `restart` khi app treo. App vẫn chạy mà bạn vừa đổi cấu hình trong `/etc/app/app.env`
thì cũng dùng lệnh này — biến môi trường chỉ được đọc lúc khởi động.

## 5. Quay lui về bản trước — một lệnh

```
sudo /srv/app/bin/phat-hanh.sh --quay-lui
curl -fsS https://vidu.example/healthz
```

Kết quả đúng: script in ra tên bản đã quay về, rồi `/healthz` trả 200. Mất dưới 30 giây.

Điều phải biết trước khi bấm: **quay lui chỉ đưa mã về bản cũ.** Nếu bản mới đã chạy migration
sửa cấu trúc database thì mã cũ có thể không đọc được dữ liệu mới. Lúc đó đường lui là phục hồi
bản dump ở việc 10, và bạn mất dữ liệu phát sinh sau mốc dump. Không tự làm một mình — gọi người
phụ trách.

## 6. Thêm hoặc xoá người được vào khu vực có mật khẩu

```
sudo htpasswd -B /etc/uniqlo-auth/htpasswd ten-moi        # thêm, gõ mật khẩu tại dấu nhắc
sudo htpasswd -D /etc/uniqlo-auth/htpasswd ten-cu         # xoá
sudo systemctl reload nginx                                # áp dụng, không cần restart
```

Kết quả đúng: `Adding password for user ten-moi` rồi lệnh reload không in gì. Thử bằng cửa sổ ẩn
danh của trình duyệt — cửa sổ thường đã lưu phiên cũ nên vẫn vào được dù mật khẩu đã đổi.

`-B` là bcrypt. Đừng bỏ: mặc định trên một số bản là hàm băm yếu, và file này là thứ đứng giữa
Internet với khu vực riêng.

## 7. Xem file khách đã tải lên

```
ls -lht /srv/app/shared/uploads | head -n 20
du -sh /srv/app/shared/uploads
```

Dòng đầu là 20 file mới nhất kèm kích thước. Dòng thứ hai là tổng dung lượng — chạy mỗi tháng
một lần. Đĩa đầy là app chết, và nó luôn bắt đầu từ thư mục này.

Chỉ đọc, đừng sửa hay xoá file trong đây bằng tay. Tên file do app đặt; xoá tay là database còn
trỏ tới một file không tồn tại, và người dùng thấy ảnh vỡ.

## 8. Đọc nhật ký phát hành — bản nào đang chạy, ai đẩy

```
tail -n 30 /srv/app/deploy.log
readlink -f /srv/app/current
ls -1 /srv/app/releases | tail -n 5
```

Kết quả đúng: `deploy.log` mỗi dòng một sự kiện kèm giờ; `readlink` in ra đường dẫn đầy đủ của
bản đang chạy; dòng cuối là 5 bản gần nhất. Ba lệnh này trả lời câu "máy đang chạy bản nào" mà
không cần hỏi ai.

Cần biết đúng số bản đang chạy để báo lỗi: nó là thư mục cuối trong `readlink -f`, dạng
`2026-12-13T04-15-02-137Z`.

## 9. Kiểm chứng chỉ còn hạn

```
sudo certbot certificates | grep -E 'Certificate Name|Expiry'
curl -sI https://vidu.example | head -n 1
```

Kết quả đúng: ngày hết hạn còn hơn 30 ngày. Chứng chỉ sống 90 ngày và tự gia hạn hai lần mỗi
ngày; bạn chỉ cần kiểm khi thấy trình duyệt cảnh báo.

Gia hạn hỏng thì thử tay một lần, xem lỗi thật:

```
sudo certbot renew --dry-run
```

## 10. Kiểm sao lưu — và thử phục hồi một lần

```
ls -lht /var/backups | head -n 5
sudo -u postgres pg_restore --list /var/backups/<file>.dump | head -n 10
```

Kết quả đúng: có file mới trong 24 giờ, `pg_restore --list` in ra danh sách bảng. Dòng thứ hai
quan trọng hơn dòng đầu: file dump hỏng vẫn nằm đó với kích thước bình thường, chỉ khi đọc được
nó mới chứng minh bản sao lưu dùng được.

Thử phục hồi thật, mỗi quý một lần, vào database tạm — không đụng database thật:

```
sudo -u postgres createdb app_kiemtra
sudo -u postgres pg_restore -d app_kiemtra /var/backups/<file>.dump
sudo -u postgres psql -d app_kiemtra -c '\dt'
sudo -u postgres dropdb app_kiemtra
```

Kết quả đúng: `\dt` liệt kê bảng, rồi database tạm bị xoá. Nếu bước này hỏng thì bản sao lưu của
bạn không tồn tại trên thực tế, dù trong thư mục có file.

## Ba việc không tự làm

| Việc | Vì sao phải gọi người phụ trách |
|:---|:---|
| Phục hồi dữ liệu từ bản sao lưu | ghi đè database thật; chọn sai mốc là mất dữ liệu không lấy lại được |
| Nghi máy bị xâm nhập | mọi thao tác dọn dẹp đều xoá bằng chứng; thứ tự sai làm mất khả năng truy nguyên |
| Đổi tên miền hoặc đổi IP | cần sửa DNS, cấu hình nginx, xin lại chứng chỉ, và có 5–60 phút web gián đoạn |

Ngoài ba việc trên, mười việc trong file này là toàn bộ những gì một tuần vận hành bình thường
cần tới.
