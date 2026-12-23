# Chuẩn để deploy — máy nào là "đủ"

Dùng khi: đang đọc kết quả G1, hoặc người dùng hỏi "máy này có đủ chuẩn không", "cần nâng gì".
Trả về: câu trả lời có ngưỡng số, có công thức, và có chỗ đào lại số khi cần.

## 1. "Đủ chuẩn" là ba lớp, không phải một điểm

Một máy đủ chuẩn khi đủ cả ba. Thiếu lớp nào cũng là chưa đủ, kể cả khi hai lớp kia rất tốt.

| Lớp | Câu hỏi | Đo bằng | Thiếu thì |
|:---|:---|:---|:---|
| 1. Đủ tài nguyên | chạy nổi sản phẩm này trong 12 tháng tới? | vCPU, RAM, đĩa trống, swap, inode | app chết dần: OOM, đầy đĩa, database hỏng trang |
| 2. Bề mặt đã đóng | người ngoài chạm được vào gì? | SSH, tường lửa, cổng nghe, bản vá | bị quét và bị thử mật khẩu trong vài giờ |
| 3. Có đường lùi | hỏng thì quay lại được trong bao lâu? | bản phát hành trước, sao lưu, console | một lần deploy sai là mất dữ liệu, không có đường về |

Điểm 20 ở G1 là ba lớp này chia thành mười nhóm. Không có lớp thứ tư kiểu "chứng chỉ bảo mật" hay
"HA": một VPS đơn lẻ không bao giờ đạt HA, và đó là chuyện của kiến trúc, không phải của việc khám
máy.

## 2. Lớp sản phẩm và ngưỡng tối thiểu

Ngưỡng dưới đây là **cửa tối thiểu để chạy được**, không phải mức thoải mái. Máy ở đúng ngưỡng thì
chạy được, và sẽ chạm trần trong 6–12 tháng.

| Lớp | Dấu hiệu nhận ra | vCPU | RAM | Đĩa trống | Swap | Ghi chú |
|:---|:---|:---|:---|:---|:---|:---|
| `L0` | trang tĩnh, SPA, không backend, không DB | 1 | 1 GB | 10 GB | 0 | `L0` chỉ cần nginx + TLS |
| `L1` | API nhỏ: ≤ 50 req/s, ≤ 1.000 user, không upload lớn | 2 | 2 GB | 40 GB | 2 GB | web + DB cùng máy được |
| `L2` | app đầy đủ: web + DB + upload, ≤ 5.000 user | 2 | 4 GB | 80 GB | 4 GB | mặc định của skill khi chưa rõ |
| `L3` | có worker/queue, > 5.000 user, dữ liệu > 10 GB | 4 | 8 GB | 160 GB | 4 GB | DB nên ra máy riêng |
| `L4` | nhiều tenant, dữ liệu cá nhân, > 50 GB, cần khôi phục có kiểm chứng | 4+ | 8 GB+ | 200 GB+ | 4 GB | DB quản lý hoặc máy riêng |

Suy lớp từ repo, không suy từ lời mô tả:

| Đọc gì | Ảnh hưởng lớp |
|:---|:---|
| `docker-compose.yml` có `postgres`/`mysql`/`redis` | +1 lớp so với app một mình |
| thư viện queue (`bullmq`, `celery`, `sidekiq`, `rq`) | `L3` trở lên |
| upload (`multer`, `Storage::put`, `UploadFile`) | đĩa + dung lượng upload × 3 (bản gốc + biến thể + sao lưu) |
| migration có cột `tenant_id`, `organization_id` | `L4` |
| bảng có email/số điện thoại/địa chỉ/thanh toán | `L4` nếu > 50 GB, `L2` nếu nhỏ |
| `next build`/`vite build` chạy trên máy chủ | +2 GB RAM tạm, hoặc build ở máy khác (khuyến nghị) |

Ba thứ **không** đổi lớp: số dòng code, số bảng trong DB, và số trang của giao diện.

## 3. Công thức đĩa và RAM

Không đoán. Tính bằng số, rồi so với `df`.

**Đĩa** cần trống:

```
đĩa_cần = 6 GB (OS + gói)
        + 2 GB (runtime + phụ thuộc)
        + 0,5 GB × số bản phát hành giữ lại (mặc định 5 → 2,5 GB)
        + 0,3 GB × số tháng log (xoay vòng) 
        + dữ liệu tải lên (đo thực tế, không ước)
        + database (đo thực tế: pg_database_size / information_schema)
nhân 1,5 cho headroom, và luôn ≥ 5 GB dư
```

Ví dụ `L2` có 2 GB upload và DB 3 GB: `6 + 2 + 2,5 + 3,6 + 2 + 3 = 19,1 GB`, ×1,5 ≈ 29 GB, cộng
dư 5 GB → **34 GB trống** là mức đúng. Ngưỡng 80 GB trong bảng là cho trường hợp chưa đo được;
đo rồi thì dùng số đo.

**RAM** cần:

```
RAM_cần = app (RSS đo được, chưa có thì 512 MB cho Node/Python, 256 MB cho Go)
        + database (shared_buffers = 25% RAM máy, hoặc 1 GB cho L1/L2)
        + nginx + hệ điều hành (400 MB)
nhân 1,3 cho headroom
```

Máy 4 GB cho `L2` ra `0,5 + 1,0 + 0,4 = 1,9 GB`, ×1,3 = 2,5 GB — vừa. Nhưng nếu app có worker
thứ hai thì cộng thêm RSS của nó, và đó là lúc 4 GB thành 6 GB.

**Swap**: 2 GB cho `L1`, 4 GB cho `L2` trở lên. Swap không cứu database, nhưng cứu được một lần
build hoặc một lần `apt upgrade` làm app không bị OOM kill giữa phiên.

**Inode**: `df -Pi /` trên 90% là chặn cứng. Đầy inode thường do hàng triệu tệp nhỏ trong
`uploads/` hoặc `node_modules` còn sót — `du --inodes` chỉ ra chỗ.

## 4. Bảng hết hỗ trợ (chốt 12/2026)

Máy chủ và runtime hết hỗ trợ là chặn cứng: lỗ hổng mới không có bản vá, và không bản vá nào cứu
được một kiến trúc đã bị bỏ.

| Thứ | Còn hỗ trợ tới | Ghi chú |
|:---|:---|:---|
| Ubuntu 26.04 LTS | 05/2031 | chọn mới |
| Ubuntu 24.04 LTS | 05/2029 | mặc định của skill |
| Ubuntu 22.04 LTS | 04/2027 (chuẩn), 2032 (ESM) | còn dùng được, sắp hết chuẩn |
| Ubuntu 20.04 LTS | hết chuẩn 05/2025 | không deploy mới |
| Debian 13 | 08/2028 (bảo mật), 06/2030 (LTS) | |
| Debian 12 | 07/2026 (bảo mật), 06/2028 (LTS) | chỉ còn LTS |
| Debian 11 | 08/2026 | hết |
| Node.js 26 | 04/2029 | |
| Node.js 24 LTS | 04/2028 | chọn mới |
| Node.js 22 LTS | 04/2027 | còn dùng được |
| Node.js 20 LTS | 04/2026 | hết, không deploy mới |
| Python 3.14 | 10/2030 | |
| Python 3.13 | 10/2029 | |
| Python 3.12 | 10/2028 | mặc định tốt |
| Python 3.11 | 10/2027 | còn dùng được |
| Python 3.10 | 10/2026 | hết |
| PHP 8.5 | 12/2029 | |
| PHP 8.4 | 12/2028 | |
| PHP 8.3 | 12/2027 | |
| PHP 8.2 | 12/2026 | hết trong tháng này |
| PostgreSQL 18 | 11/2030 | |
| PostgreSQL 17 | 11/2029 | |
| PostgreSQL 16 | 11/2028 | mặc định tốt |
| PostgreSQL 15 | 11/2027 | |
| PostgreSQL 14 | 11/2026 | hết |

Số trong bảng này lấy từ `endoflife.date` ngày 23/12/2026. Nó là **giá trị có thể tra lại**, không
phải chân lý: mỗi 6 tháng đọc lại nguồn, và khi sửa thì sửa cả `eol_thang()` trong
`scripts/kham-vps.sh` — chỗ đó là bản máy đọc của cùng bảng này. Hai chỗ lệch nhau thì kết luận
sai theo hướng nguy hiểm hơn (báo "còn hỗ trợ" cho máy đã hết).

## 5. "Đủ chuẩn" không có nghĩa là gì

Để người dùng khỏi mua nhầm thứ mình không mua:

- **Không phải tuân thủ.** Không có chứng chỉ, không có kiểm toán độc lập, không thay được yêu cầu
  pháp lý của ngành (thanh toán, y tế).
- **Không phải chịu lỗi.** Một VPS là một điểm chết. Đủ chuẩn nghĩa là chết thì khôi phục được
  trong thời gian biết trước, không phải là không chết.
- **Không phải chống được tấn công có chủ đích lớn.** DDoS, xâm nhập có nhắm tới, hay một lỗ hổng
  0-day trong runtime đều ngoài phạm vi của một máy đơn lẻ.
- **Không bảo vệ dữ liệu nếu người vận hành sai.** Bí mật nằm trong repo là lỗi quy trình; máy
  không sửa được lỗi đó, G2 sửa.

## 6. Đào lại số khi cần

Ngưỡng tài nguyên trong mục 2 là kinh nghiệm đã chạy thật, và sẽ lệch khi nhà cung cấp đổi loại
máy hoặc khi sản phẩm đổi hình dạng. Cách đào lại, không cần tin tài liệu này:

1. Đo thật: `ps -o rss= -p <pid>` cho app, `pg_database_size()` cho DB, `du -sh uploads`, `df -P`.
2. Lấy mức sử dụng đỉnh trong 7 ngày (`sar`, `vnstat` không cần; `systemd-cgtop` hoặc
   `pidstat -r 5` đủ).
3. Nhân đỉnh với 1,5 cho 12 tháng tới, so với ngưỡng lớp.
4. Nếu đỉnh đã vượt 70% ngưỡng lớp hiện tại trong tuần đầu, lên lớp ngay — đừng chờ đầy.

Số EOL: `https://endoflife.date/<tên>` (nodejs, python, php, postgresql, ubuntu, debian). Đọc ngày
trong bảng, không đọc năm trong trí nhớ.
