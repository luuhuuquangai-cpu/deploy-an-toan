# Deploy an toàn

![Deploy an toàn](assets/deploy-an-toan.png)

Skill dạy agent đưa một web app lên VPS Linux sao cho đúng thứ tự và không tự khoá mình ngoài:
đóng bề mặt trước, chạy app sau, kiểm chứng cuối. Mọi bước trong đây đã chạy trên máy thật, và
những chỗ hỏng thật thì hỏng đúng như tài liệu mô tả.

## Vì sao có repo này

Deploy lên VPS không khó ở chỗ gõ lệnh. Nó khó ở chỗ **thứ tự**: tắt `PasswordAuthentication`
trước khi khoá công khai nằm trong `authorized_keys` là mất đường vào, và đường mở lại chỉ còn
console của nhà cung cấp. Cấp `NOPASSWD: ALL` cho nhanh thì tài khoản vận hành thành root trá
hình, và mọi lần phát hành sau đó vẫn phải sống chung với nó.

Skill này giữ những quyết định đó ở một chỗ: một runbook mười bốn bước, mỗi bước có lệnh, có phép
kiểm, và có chỗ nói hỏng thì đọc tệp nào.

## Một lần deploy coi là xong khi đủ sáu thứ

1. Bản mới chạy đúng.
2. Kiểm bảo mật đạt.
3. Đường lui chỉ một lệnh.
4. Người vận hành biết máy đang chạy bản nào.
5. Phát hành không cần mật khẩu root.
6. `/srv/app/BAN-GIAO.md` tồn tại — người không biết gì về server đọc là tự làm được mười việc
   thường ngày.

Thiếu một thứ là chưa xong, kể cả khi site đã trả 200.

## Thứ tự không đổi được

**Đóng bề mặt → chạy app → kiểm chứng.** Đưa app lên máy chưa đóng bề mặt là mở cửa trước rồi mới
lắp khoá.

Trước cả ba bước đó là **B0 — chẩn đoán máy, chỉ đọc**. B0 trả ba kết luận: `SACH` (máy trắng),
`LA` (có app lạ) hoặc `NGHI_BI_CHIEM` (có dấu hiệu bị chiếm). Gặp `NGHI_BI_CHIEM` thì không ghi gì
lên máy — `/etc/app/app.env` là mật khẩu database và khoá ký; máy đang bị chiếm thì đó là quà.

## Trong này có gì

```
.dsh/skills/deploy-an-toan/
├── SKILL.md                 Bản đồ: thứ tự bước, bảng việc ↔ tệp, danh sách kiểm B1…B13
├── references/              18 tệp, mỗi tệp một chủ đề
├── scripts/                 5 script bash, chạy được nguyên trạng
├── templates/               4 tệp mẫu chép ra máy chủ rồi sửa chỗ đánh dấu
└── evals/                   Bộ kiểm và kết quả chấm
```

Mười tám tệp tham chiếu, nhóm theo việc:

| Nhóm | Tệp |
|:---|:---|
| Vào cửa | `vao-cua.md`, `mat-duong-vao.md`, `nang-quyen.md` |
| Chẩn đoán | `chan-doan-may.md`, `ho-so-du-an.md`, `kiem-chung.md` |
| Dựng máy | `quy-trinh.md`, `cau-hinh.md`, `templates.md` |
| Phát hành | `phat-hanh.md`, `kiem-sau-deploy.md` |
| Sự cố | `su-co.md`, `lo-hong.md`, `khong-lam.md` |
| Bàn giao | `ban-giao.md`, `he-thong.md`, `van-hanh.md`, `quy-uoc.md` |

Năm script, mỗi tệp một việc:

| Tệp | Việc |
|:---|:---|
| `kiem-tra-dau-vao.sh` | kiểm ba câu trả lời có dùng được thật không, tách `USER`/`HOST`/`CONG` |
| `chan-doan-may.sh` | B0: đọc máy lạ, kết luận `SACH`/`LA`/`NGHI_BI_CHIEM`, không ghi gì |
| `phat-hanh.sh` | phát hành bản mới nhất trong `/srv/app/incoming`, hoặc `--quay-lui` |
| `kiem-tra-sau-deploy.sh` | sau mỗi lần phát hành: kiểm từ ngoài vào |
| `kiem-tra-may-chu.sh` | kiểm cấu hình máy từ bên trong, chạy lại mỗi tháng |

## Runbook mười bốn bước

| Bước | Việc | Ai |
|:---|:---|:---|
| B0.5 | Hồ sơ dự án, sáu ranh giới tin cậy, sổ bí mật, kế hoạch quyền — duyệt trước khi ghi | agent |
| B1 | Tạo user vận hành | root |
| B2 | Khoá SSH bằng khoá, tắt mật khẩu — bước duy nhất có thể khoá mọi người ra ngoài | bạn + root |
| B3 | Tường lửa, mặc định chặn vào | root |
| B4 | fail2ban cho SSH | root |
| B5 | Cập nhật bảo mật tự động | root |
| B6 | Đồng hồ NTP | root |
| B7 | Cài gói tối thiểu | root |
| B8 | User `app` và cây thư mục, gồm `/srv/app/incoming` | root |
| B9 | Bí mật ra khỏi repo, vào `/etc/app/app.env` `0640` | root |
| B10 | nginx giai đoạn 1, chỉ cổng 80, rồi xin chứng chỉ | root |
| B11 | nginx đầy đủ, có TLS | root |
| B12 | Unit systemd cho app, chạy bằng `app` | root |
| B12.5 | Hạ quyền: gỡ `NOPASSWD: ALL` tạm, đặt ba luật hẹp, kiểm bằng chính `deploy` | root |
| B13 | Kiểm lần cuối bằng hai script | agent |

Mười ba trong mười bốn bước cần root, và điều đó không tránh được: `/etc` là `root:root 0755`
nên mọi thứ tạo mới trong đó đều bắt buộc root. Cái tránh được là **root vĩnh viễn** — B12.5 là
bước sửa nó, và nó có phép kiểm: `sudo -n -u root true` phải trả về khác `0`.

## Dùng thế nào

Skill nằm trong `.dsh/skills/`, nên nó tự nạp khi mở agent trong thư mục này. Muốn dùng ở mọi
dự án thì chép sang `~/.dsh/skills/deploy-an-toan/`.

Vào skill là nó hỏi ba câu trước mọi lệnh khác: địa chỉ VPS, cổng vào, và dự án cần đẩy. Không có
ô nào để dán mật khẩu — thứ gõ vào thẻ nằm nguyên trong log phiên, và mật khẩu đã vào log là phải
đổi.

## Những chỗ đã hỏng thật

Ba lỗi dưới đây không phải lý thuyết. Chúng xảy ra trên máy thật, tháng 12/2026, và mỗi lỗi thành
một tệp trong `references/`.

1. **Tự khoá SSH ngoài.** Tắt `PasswordAuthentication` trước khi khoá công khai nằm trong
   `authorized_keys`. Không user nào vào được, kể cả root. → `mat-duong-vao.md`.
2. **Tài khoản `--disabled-password` nhưng vẫn cấp `(ALL:ALL) ALL`.** `sudo` hỏi mật khẩu, và
   không có mật khẩu nào đúng. "Full quyền" không có nghĩa là "không cần xác thực". →
   `nang-quyen.md` mục 2.
3. **`NOPASSWD` cho `cat *`.** Trông vô hại, nhưng `sudo cat /etc/shadow` khớp luật đó và chạy
   bằng root. → dòng kiểm mới trong `kiem-tra-may-chu.sh`.

Ngoài ra, bản nháp đầu tiên của skill có bảy lỗi chỉ lộ ra khi chạy thật trong container Ubuntu
24.04: `certbot --nginx` chạy trước khi có server block nên luôn `unauthorized`; `cmd | grep -q`
dưới `set -o pipefail` trả 141 dù đã khớp; `read -r` trong một hàm ghi đè biến của hàm gọi; bản
mới trượt sức khoẻ, quay lui xong vẫn in "Xong". Chi tiết và cách sửa ở `TONG-HOP-SESSION.md`.

## Hai tài liệu ngoài skill

- [`KIEN-THUC-DEPLOY-SERVER.md`](KIEN-THUC-DEPLOY-SERVER.md) — bản đồ kiến thức: chủ đề nào nằm ở
  tệp nào, và những gì chỉ máy này biết. Không chép lại nội dung skill, vì hai bản của cùng một
  luật là cách chắc chắn nhất để hai bản lệch nhau.
- [`TONG-HOP-SESSION.md`](TONG-HOP-SESSION.md) — kiến thức này đến từ phiên nào, đo được gì, còn
  treo gì.

## Địa chỉ trong tài liệu

Mọi IP và tên miền trong repo là địa chỉ ví dụ (`203.0.113.10`, `198.51.100.10`, `example.com`,
`vidu.example`). Địa chỉ máy thật đã được thay trước khi đưa lên đây. Khi dùng skill, địa chỉ VPS
là câu trả lời đầu tiên bạn gõ vào thẻ hỏi, không nằm trong repo.
