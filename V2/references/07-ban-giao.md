# G6 — bàn giao

Dùng khi: G5 ra kết cục "giữ bản mới".
Trả về: tám dòng trong chat, và `/srv/app/BAN-GIAO.md` — tệp mà "xong" được định nghĩa bằng sự tồn
tại của nó.

Người đọc tệp này không biết gì về server. Họ cần tự làm được mười việc thường ngày mà không phải
hỏi ai, và cần biết khi nào thì phải gọi người.

## 1. Tám dòng trong chat

Không phải báo cáo, không phải bài tổng kết. Tám dòng:

```
Đã chạy: <tên bản> trên <tên miền>, kiểm 12 phép ngoài + 8 phép trong đều đạt.
Khám máy: <kết luận G1> (<điểm>/20), đường dựng <A/B/C/D>.
Soát repo: <kết luận G2> — <n> CHAN, <n> NANG đã xử lý, <n> ghi sổ.
Phát hành: `sudo -n /srv/app/bin/phat-hanh.sh`, quay lui `--quay-lui` (đã thử, <giây>).
Máy đang chạy bản: <tên bản> — xem `readlink /srv/app/current`.
Dữ liệu: <upload ở đâu>, <DB ở đâu>, sao lưu <lúc nào> ra <đâu>, khôi phục đã thử <ngày>.
Cần bạn làm: <0-2 việc, hoặc "không có">.
Tệp bàn giao: /srv/app/BAN-GIAO.md — người khác đọc là làm được.
```

Dòng cuối là quan trọng nhất và hay bị bỏ nhất: nó nói rằng chat này sẽ bị đóng, và thứ còn lại là
tệp.

## 2. `/srv/app/BAN-GIAO.md`

Tám mục, không hơn. Mẫu dưới đây chép ra rồi điền; chỗ nào chưa biết ghi "chưa biết", không để
trống — ô trống bị đọc là "đã xong".

```markdown
# Bàn giao máy <host> — <ngày>

## 1. Máy này là gì
- Nhà cung cấp, IP, OS + phiên bản, kernel, RAM/đĩa.
- Kết luận khám lần cuối: <DU_TIEU_CHUAN|…> (<điểm>/20) ngày <…>.
- Lớp sản phẩm: <Lx>, lý do: <…>.

## 2. Đường đi của một request
Trình duyệt → :443 nginx (TLS) → 127.0.0.1:<cổng> app (user `app`) → DB 127.0.0.1:5432
→ (tuỳ app) dịch vụ ngoài: <danh sách tên miền>.

## 3. Sổ bí mật
| Bí mật | Nằm ở đâu | Ai đọc | Xoay thế nào | Xoay lần cuối |
|:---|:---|:---|:---|:---|
| `DATABASE_URL` | /etc/app/app.env | app | ALTER USER + sửa tệp + restart | <ngày> |

## 4. Phát hành và quay lui
- Đóng gói: <lệnh đóng gói thật>.
- Phát hành: `sudo -n /srv/app/bin/phat-hanh.sh`.
- Quay lui: `sudo -n /srv/app/bin/phat-hanh.sh --quay-lui`.
- Log: `/srv/app/deploy.log`. Giữ 5 bản trong `/srv/app/releases`.

## 5. Dữ liệu và sao lưu
- Dữ liệu người dùng: <đường dẫn / DB>.
- Sao lưu: <lệnh>, <lịch>, <đích>, <giữ bao lâu>.
- Khôi phục: <lệnh>, đã thử ngày <…>, mất khoảng <…> phút.

## 6. Mười việc tự làm
1. Xem app có sống: `systemctl status app` → `active (running)`.
2. Xem lỗi gần nhất: `journalctl -u app -n 50 --no-pager`.
3. Xem log web: `tail -50 /var/log/nginx/error.log`.
4. Khởi động lại app: `sudo systemctl restart app` (hỏi trước nếu đang có người dùng).
5. Phát hành bản mới: chép artifact vào `/srv/app/incoming`, chạy lệnh ở mục 4.
6. Quay lui: lệnh ở mục 4.
7. Kiểm đĩa: `df -h /` (dưới 20% là gọi người).
8. Kiểm chứng chỉ: `certbot certificates` (còn dưới 30 ngày là gọi người).
9. Xem ai đăng nhập: `last -n 10`, `who`.
10. Kiểm máy còn sạch: `bash kham-vps.sh --lop <Lx>` (script ở `/srv/app/bin/`).

## 7. Sổ rủi ro đã chấp nhận
| Rủi ro | Vì sao chấp nhận | Mốc phải sửa | Người chấp nhận |
|:---|:---|:---|:---|
| <ví dụ: chưa có rate limit ở /login> | <ra mắt trước Tết> | <trước 15/02> | <tên> |

## 8. Khi nào gọi người
- Site trả 5xx quá 5 phút mà `systemctl restart app` không cứu.
- `df -h /` dưới 10%, hoặc inode trên 90%.
- Có dòng lạ trong `last`, `authorized_keys`, `crontab`.
- Chứng chỉ còn dưới 14 ngày mà `certbot renew` hỏng.
- Quay lui cũng hỏng.
```

## 3. Ba luật của tệp bàn giao

1. **Không có bí mật trong tệp.** Sổ bí mật ghi *tên* biến, *nơi* nằm, *cách xoay* — không ghi giá
   trị. Tệp này bị chép, gửi, in; giá trị trong đó là giá trị đã lộ.
2. **Lệnh phải chạy được nguyên trạng.** Không `<…>`, không "tuỳ cấu hình". Chép dòng lệnh ra
   terminal là chạy.
3. **Mục 7 có ngày.** Một dòng rủi ro không có mốc sửa là dòng đã bị lãng quên.

## 4. Nơi lưu

- `/srv/app/BAN-GIAO.md`, `0644 root:root` — người vận hành đọc không cần `sudo`.
- Bản sao trong repo workspace ở `reports/<host>/BAN-GIAO.md`, để lần sau mở máy lên là thấy.
- Hai bản lệch nhau thì bản trên máy chủ là bản đúng: nó đi cùng máy.

## 5. Kiểm

Năm phép kiểm, chạy hết mới coi là giao xong:

| Kiểm | Đạt khi |
|:---|:---|
| tệp tồn tại và đọc được | `test -r /srv/app/BAN-GIAO.md` bằng user không phải root |
| đủ tám mục | `grep -c '^## ' /srv/app/BAN-GIAO.md` ra `8` |
| không có giá trị bí mật | `grep -nE '(BEGIN .*PRIVATE KEY|sk_live_|AKIA|postgres://[^ ]*:[^ ]*@)' /srv/app/BAN-GIAO.md` ra rỗng |
| mục 6 có mười lệnh chạy được | chạy thử ba lệnh bất kỳ trong đó, không lệnh nào báo "command not found" |
| mục 7 có ít nhất một dòng hoặc ghi "không có" | không được để trống |
