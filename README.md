# Deploy an toàn

![Deploy an toàn](assets/deploy-an-toan.png)

Skill cho agent đưa một web app lên VPS Linux theo đúng thứ tự: **đánh giá trước, triển khai sau**.
Khám máy chủ và soát repo là hai cổng chặn, không phải hai lời khuyên. Bản này là V2.

## Vì sao có repo này

Deploy lên VPS không khó ở chỗ gõ lệnh. Nó khó ở chỗ **thứ tự**: tắt `PasswordAuthentication`
trước khi khoá công khai nằm trong `authorized_keys` là mất đường vào, và đường mở lại chỉ còn
console của nhà cung cấp. Đẩy bản phát hành kèm `dump.sql` trong `public/` qua được mọi phép kiểm
"site trả 200" và chỉ bị cổng soát repo bắt.

Skill giữ những quyết định đó ở một chỗ: sáu cổng, mỗi cổng có lệnh, có phép kiểm, có chỗ nói hỏng
thì đọc tệp nào.

## Thứ tự không đổi được

**Cửa → khám máy → soát mã → triển khai → kiểm → bàn giao.**

| Cổng | Việc | Ghi lên máy chủ | Đọc ở đâu |
|:---|:---|:---|:---|
| `G0` | Hỏi ba câu: địa chỉ VPS, cổng vào, dự án | không | `references/00-vao-cua.md` |
| `G1` | Khám VPS, chấm điểm 20, ra kết luận kèm bản lựa chọn | không | `references/01-kham-vps.md`, `02-tieu-chuan.md`, `03-lua-chon.md` |
| `G2` | Soát repo: bí mật, lộ database, lỗ hổng code | không | `references/04-soat-repo.md` |
| `G3` | Triển khai `T1…T10` | có | `references/05-trien-khai.md` |
| `G4` | Kiểm sau phát hành, từ ngoài và từ trong | không | `references/06-kiem-sau.md` |
| `G5` | Bàn giao hai tầng | có | `references/07-ban-giao.md` |

Không có `G3` khi `G1` hoặc `G2` chưa ra kết luận. Nghi máy đã bị chiếm thì dừng mọi cổng khác và
**không ghi gì lên máy**: `/etc/app/app.env` là mật khẩu database và khoá ký, đặt nó lên máy đang
có người lạ là quà.

`G1` ra một trong sáu kết luận: `DU_TIEU_CHUAN` · `DAT_CO_DIEU_KIEN` · `CHUA_DU` · `KHONG_DU` ·
`NGHI_BI_CHIEM` · `MAY_TRANG`. `G2` ra một trong ba: `AN_TOAN` · `SUA_TRUOC` · `KHONG_DEPLOY`.

Máy vừa tạo từ ảnh nhà cung cấp mà chưa dựng gì là `MAY_TRANG`: điểm thấp (6–10/20) vì chưa có
tường lửa, chưa bật cập nhật tự động, chưa có sao lưu — trạng thái bình thường của máy mới, không
phải máy hỏng. Skill bỏ bảng năm hướng, đưa **danh sách mười một thay đổi sẽ thực hiện trên máy**
(tệp, gói, user, cổng, luật sudo), nói rõ cái gì không lùi được và đường lui, rồi hỏi một câu; không
ghi gì lên máy trước câu trả lời. Chi tiết: `references/09-thay-doi-tren-may.md`.

Điểm chỉ để tóm tắt; **chặn cứng quyết định một mình**. Máy 20/20 mà `authorized_keys` có một khoá
không ai nhận là `KHONG_DU`.

## Cài

```
git clone https://github.com/luuhuuquangai-cpu/deploy-an-toan
cp -r deploy-an-toan/{SKILL.md,references,scripts,templates} ~/.dsh/skills/deploy-an-toan/
```

Giữ nguyên tên `deploy-an-toan` để trigger cũ ("deploy lên VPS", `/deploy-an-toan`) vẫn khớp. Hai
bản cùng tên trong hai thư mục là cách chắc chắn nhất để chúng lệch nhau — chọn một.

Trước khi dùng, đọc `SKILL.md` mục "Sáu cổng" và chạy thử hai script trên một máy không quan trọng.

## Trong này có gì

```
SKILL.md                     Sáu cổng, mười bước triển khai, bốn luật không đổi
references/                  10 tệp, mỗi tệp một việc
scripts/                     3 script bash, chạy được nguyên trạng
templates/                   4 tệp mẫu chép ra máy chủ rồi sửa chỗ đánh dấu
```

**Script** — chỉ đọc trừ `phat-hanh.sh`:

| Tệp | Việc | Mã thoát |
|:---|:---|:---|
| `scripts/kham-vps.sh` | G1: khám máy, in điểm và kết luận | `0` đủ · `10` có điều kiện · `20` chưa đủ · `30` không đủ · `40` nghi bị chiếm · `5` máy trắng · `2` lỗi |
| `scripts/soat-repo.sh` | G2: soát repo, in phát hiện và kết luận | `0` an toàn · `10` sửa trước · `30` không deploy · `2` lỗi |
| `scripts/phat-hanh.sh` | T9: phát hành bản mới trong `/srv/app/incoming`, `--quay-lui` | `0` xong · `1` hỏng, đã quay lui |

**Mẫu cấu hình** — chép ra máy chủ rồi sửa chỗ đánh dấu:

| Tệp | Đích trên máy chủ |
|:---|:---|
| `templates/nginx-giai-doan-1.conf` | `/etc/nginx/sites-available/app.conf`, tạm, chỉ cổng 80 |
| `templates/nginx-site.conf` | `/etc/nginx/sites-available/app.conf`, sau khi có chứng chỉ |
| `templates/app.service` | `/etc/systemd/system/app.service` |
| `templates/ssh-hardening.conf` | `/etc/ssh/sshd_config.d/00-hardening.conf` |

## Đã kiểm gì, chưa kiểm gì

Đã kiểm, trên máy Windows dùng Git Bash:

| Việc | Kết quả |
|:---|:---|
| `bash -n` ba script | đạt, không lỗi cú pháp |
| `soat-repo.sh` trên thư mục mẫu 5 tệp có cài sẵn 5 lỗi | bắt đủ: `.env`, khoá AWS, khoá Stripe, URL DB có mật khẩu, `5432:5432`, dump, SQL ghép chuỗi, CORS `*`; kết luận `KHONG_DEPLOY`, thoát mã 30 |
| `kham-vps.sh` chạy trên Git Bash (không có `sshd`, `apt`, `ss`, systemd) | không lỗi thời gian chạy; thiếu dữ liệu thì tính 0 điểm và ra `KHONG_DU` — đúng chiều fail-closed |

Chưa kiểm:

- `kham-vps.sh` trên VPS Linux thật (Ubuntu 24.04 hoặc Debian 12). Việc đầu tiên nên làm khi có
  máy: chạy, đối chiếu từng nhóm bằng tay, rồi mới tin điểm.
- `phat-hanh.sh` giữ nguyên từ bản V1, không sửa dòng nào; V2 không thêm phép kiểm nào cho nó.
- Các mẫu nginx/systemd chép nguyên từ V1, chỉ thêm một khối chặn `/phpmyadmin|/backup`.

## Chỗ dễ lệch, và cách giữ

| Thứ | Nằm ở đâu | Khi sửa |
|:---|:---|:---|
| bảng EOL | `references/02-tieu-chuan.md` mục 4 **và** `eol_thang()` trong `scripts/kham-vps.sh` | sửa cả hai; đọc lại nguồn mỗi 6 tháng |
| ngưỡng lớp sản phẩm | `references/02-tieu-chuan.md` mục 2 **và** `cong_theo_lop()` | sửa cả hai; ngưỡng đổi khi sản phẩm đổi hình dạng |
| danh mục bí mật | `references/04-soat-repo.md` mục 2 **và** các mẫu `BM-*` trong `soat-repo.sh` | thêm mẫu mới ở cả hai |
| mã thoát | `SKILL.md` **và** đầu mỗi script | đổi thì đổi cả hai, nếu không `if` của người dùng sẽ sai |

Đây là giá của việc có cả bản chữ và bản máy: một luật hai chỗ. Khi lệch, script là bản chạy và
tài liệu là bản giải thích.
