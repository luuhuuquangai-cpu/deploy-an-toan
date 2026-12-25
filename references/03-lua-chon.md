# Đánh giá và lựa chọn — phần cuối của báo cáo G1

Dùng khi: G1 vừa có điểm và kết luận.
Trả về: mục 4 của `reports/<host>/BAO-CAO-VPS.md`, và — **chỉ khi máy chưa đủ chuẩn** — một câu trả
lời của người dùng, ghi thành một dòng `huong=`.

Đây không phải một cổng duyệt, và không phải bước "chọn đường" của agent. Việc của skill là **đánh
giá** và **đưa ra lựa chọn**; việc chọn là của người dùng.

## 1. Nguyên tắc

- **Máy đủ chuẩn thì không có gì để chọn.** Người dùng đã yêu cầu deploy; bản lựa chọn vẫn nằm
  trong báo cáo (để họ biết mình đang ở đâu, và biết hướng nào còn phía trước), nhưng không có câu
  hỏi nào chặn đường.
- **Máy chưa đủ chuẩn thì lựa chọn là quyết định thật.** Nó đổi tiền hằng tháng, thời gian triển
  khai, và có khi đổi cả việc mất dữ liệu. Người dùng giữ quyết định đó.
- **Skill nêu ý kiến, một dòng.** "Hợp nhất là A vì máy không rõ nguồn" là thông tin; nó không
  phải điều kiện để đi tiếp.
- **Không có chuyện agent tự chọn hộ rồi làm.** Chọn thay là quyết định về tiền và rủi ro của
  người khác, và lần sau người dùng không biết mình đã mua gì.

## 2. Năm hướng, mỗi hướng bốn câu

### `A` — dựng lại từ ảnh sạch

| | |
|:---|:---|
| Sửa gì | mọi thứ nghi ngờ: khoá lạ, app lạ, OS hết hỗ trợ, cấu hình không rõ nguồn |
| Thời gian | 45–90 phút, cộng thời gian chép dữ liệu ra |
| Mất gì | mọi thứ chưa chép ra: cron, gói, cấu hình, chứng chỉ cũ; và một cửa sổ downtime |
| Không sửa được gì | máy ảo bị nhà cung cấp can thiệp; IP đã nằm trong danh sách đen |

Dữ liệu phải ra ngoài trước khi xoá: `pg_dump -Fc` cho DB, `rsync` cho uploads, kiểm `sha256sum`
hai đầu. Bí mật thì không chép lại — tạo mới.

### `B` — gia cố tại chỗ

| | |
|:---|:---|
| Sửa gì | bề mặt: SSH, tường lửa, vá lỗi, quyền, chỗ đặt bí mật |
| Thời gian | 30–60 phút, không cần downtime cho app đang chạy |
| Mất gì | khả năng nói "máy này sạch tuyệt đối"; có thể phải khởi động lại một lần |
| Không sửa được gì | trạng thái ẩn: khoá cũ, cron cũ, gói cài tay từ lâu |

Luật riêng của `B`: **không đổi hai thứ cùng lúc**. Đóng SSH và đổi unit systemd trong cùng một
cửa sổ là hai biến số; khi hỏng thì không biết cái nào.

### `C` — nâng cấu hình

| | |
|:---|:---|
| Sửa gì | tài nguyên dưới ngưỡng lớp sản phẩm: RAM, đĩa, CPU |
| Thời gian | 10–20 phút cho đĩa (không downtime); 5–15 phút cho RAM (có reboot) |
| Mất gì | tiền hằng tháng; một cửa sổ downtime nếu đổi RAM |
| Không sửa được gì | máy yếu vì cấu hình sai (thiếu index, query xấu): nâng RAM chỉ mua thêm vài tháng |

Đĩa, sau khi nhà cung cấp đã tăng:

```
lsblk
growpart /dev/sda 1
resize2fs /dev/sda1          # XFS: xfs_growfs /
df -h /
```

LVM: `pvresize /dev/sda3 && lvextend -l +100%FREE /dev/mapper/ubuntu--vg-ubuntu--lv && resize2fs …`.
RAM/CPU: snapshot trước, `systemctl stop app`, ghi giờ, tắt máy, tăng, bật, kiểm `free -m` và
`systemctl is-active app`.

### `D` — tách dữ liệu

| | |
|:---|:---|
| Sửa gì | rủi ro dữ liệu: sao lưu, vá, khôi phục do nhà cung cấp lo; DB không chung số phận với app |
| Thời gian | 1–3 giờ, gồm cửa sổ đóng ghi 5–30 phút |
| Mất gì | tiền hằng tháng; 1–5 ms độ trễ thêm; một chỗ nữa phải quản bí mật |
| Không sửa được gì | lỗi code (xoá nhầm bảng vẫn xoá); hoá đơn; khoá API bị lộ |

Chép dữ liệu, đúng thứ tự:

```
pg_dump -Fc -h <db-cũ> -U <user> <db> > /tmp/db.dump
pg_restore -h <db-mới> -U <user> -d <db> --clean --if-exists /tmp/db.dump
psql -h <db-mới> -U <user> -d <db> -c "select count(*) from users;"
psql -h <db-cũ> -U <user> -d <db> -c "select count(*) from users;"
```

Đếm khớp rồi mới đổi `DATABASE_URL`, giữ DB cũ 7 ngày ở chế độ chỉ đọc. App dưới 100 ghi/phút thì
dừng 5 phút, dump, restore, đổi, bật lại — rẻ hơn mọi giải pháp đồng bộ hai chiều.

### `E` — không dùng VPS

| | |
|:---|:---|
| Sửa gì | toàn bộ việc vận hành tầng dưới: vá OS, TLS, sao lưu, rollback |
| Thời gian | 1–2 giờ, ít hơn `A` vì không phải dựng máy |
| Mất gì | quyền kiểm soát kernel/cổng/gói; giá tăng nhanh theo RAM; dữ liệu ở nước ngoài |
| Không sửa được gì | yêu cầu đặc biệt về mạng, cài agent, dữ liệu tại chỗ |

Nếu người dùng chọn `E`: `T1…T10` không chạy; việc còn lại là G2 (soát repo) và cấu hình biến môi
trường trên nền tảng đó.

## 3. Bảng gợi ý: kết luận G1 → hướng nào hợp

Bảng này là gợi ý để người dùng đọc nhanh, không phải bảng tra để agent tự áp.

| Kết luận G1 | Hướng hợp nhất | Hướng thứ hai | Vì sao |
|:---|:---|:---|:---|
| `DU_TIEU_CHUAN`, máy mới | `A` | `B` | dựng từ ảnh sạch rẻ hơn dọn máy lạ |
| `DU_TIEU_CHUAN`, máy đang chạy | `B` | `A` | không có gì để sửa, chỉ cần đóng bề mặt |
| `DAT_CO_DIEU_KIEN` | `B` + danh sách sửa | `A` + danh sách sửa | sửa ít, không đáng dựng lại |
| `CHUA_DU` vì tài nguyên | `C` rồi `B` | `C` rồi `A` | thiếu máy, không thiếu cấu hình |
| `CHUA_DU` vì dịch vụ lạ | `A` | `D` + `A` | máy có lịch sử thì dựng lại rẻ hơn điều tra |
| `KHONG_DU` vì OS hết hỗ trợ | `A` | — | không có đường nào khác |
| `KHONG_DU` vì uid 0 / khoá lạ / dùng chung máy | `A` trên máy mới | `E` | dựng lại là cách duy nhất xoá nghi ngờ |
| `KHONG_DU` vì đĩa | `C` (đĩa) rồi `B` | `D` nếu dữ liệu làm đầy đĩa | nâng đĩa nhanh hơn chuyển dữ liệu |
| `NGHI_BI_CHIEM` | `A` trên máy **mới** | `E` | máy bị chiếm không sửa sạch được |
| `MAY_TRANG` | `A` chạy đủ `T1…T10` | — | máy mới, không có gì phải giữ; chỉ cần xác nhận danh sách thay đổi |
| dữ liệu cá nhân hoặc > 50 GB | `D` + `A` | `E` | sao lưu và khôi phục phải có người chịu trách nhiệm |

## 4. Mẫu bảng lựa chọn trong báo cáo

Mục 4 của `BAO-CAO-VPS.md` là bảng này, không phải văn xuôi. Người dùng đọc bảng và nói một câu.

| Hướng | Sửa được gì | Thời gian | Mất gì | Không sửa được gì |
|:---|:---|:---|:---|:---|
| `A` dựng lại | toàn bộ nghi ngờ | 90 phút + chép dữ liệu | dữ liệu chưa chép ra; downtime | can thiệp từ nhà cung cấp |
| `B` gia cố | bề mặt | 45 phút | trạng thái ẩn còn nguyên | khoá lạ đã có từ trước |
| `C` nâng máy | tài nguyên | 20 phút + tiền | tiền hằng tháng | cấu hình sai trong app |
| `D` tách DB | rủi ro dữ liệu | 2 giờ | tiền; độ trễ; thêm bí mật | lỗi code |
| `E` PaaS | toàn bộ vận hành | 1–2 giờ | kiểm soát tầng dưới | yêu cầu mạng đặc biệt |

Kèm đúng một dòng ý kiến, dạng: `Hợp nhất: <hướng> — <một lý do lấy từ bằng chứng G1>.`

Kết luận `MAY_TRANG` là ngoại lệ: không có bảng năm hướng, vì không có gì để chọn giữa "dựng lại
máy" và "gia cố máy" khi máy chưa có gì. Thay vào đó là bảng thay đổi `T1…T10` và một câu xác nhận,
theo `09-thay-doi-tren-may.md`.

## 5. Khi nào hỏi, khi nào không

| Kết luận G1 | Hỏi? | Ghi gì |
|:---|:---|:---|
| `DU_TIEU_CHUAN` | **không** | `huong=deploy-ngay` — người dùng đã yêu cầu deploy |
| `DAT_CO_DIEU_KIEN` | **không**, trừ khi danh sách sửa cần downtime hoặc tiền | `huong=B` (mặc định) hoặc hướng người dùng nói |
| `CHUA_DU` | **có**, một câu | `huong=C|D|E` kèm lý do |
| `KHONG_DU` | **có**, một câu, nêu rõ hệ quả nếu không chọn | `huong=A` (thường), `huong=dung` nếu người dùng dừng |
| `NGHI_BI_CHIEM` | **có**, và câu hỏi là "dựng máy mới hay dừng" | `huong=A-may-moi` hoặc `huong=dung` |
| `MAY_TRANG` | **có**, một câu xác nhận danh sách thay đổi (không phải năm hướng) | `may_trang=xac-nhan`, `may_trang=dong-be-mat`, hoặc `huong=dung` |
| người dùng chỉ hỏi "máy có ổn không" | **không** | chỉ báo cáo, không đề nghị deploy |

Câu hỏi khi cần, một câu, kèm hệ quả của việc không chọn:

```
Máy chưa đủ chuẩn để deploy: <lý do, một dòng>.
A dựng lại (90 phút, mất dữ liệu chưa chép ra) · B gia cố (45 phút, giữ nguyên máy)
· C nâng máy (20 phút + tiền) · D tách DB (2 giờ + tiền) · E dùng PaaS.
Không chọn thì không deploy được lên máy này ở trạng thái hiện tại. Bạn muốn hướng nào?
```

Nếu người dùng chọn "để tôi quyết sau": ghi `huong=chua-chon`, dừng, và báo cáo đứng nguyên đó.
Không tự chọn hộ.

## 6. Ghi lựa chọn

Một dòng trong `trang-thai.txt`:

```
huong=A; vi=may-khong-ro-nguon; ngay=2026-12-23; nguoi=chu-du-an
```

Chưa có dòng đó mà kết luận khác `DU_TIEU_CHUAN` thì không chạy `T1`. Kết luận `MAY_TRANG` ghi
`may_trang=xac-nhan` (hoặc `may_trang=dong-be-mat`) thay cho `huong=`; hai giá trị này thay nhau,
không cần cả hai.

## 7. Người dùng chọn hướng rẻ hơn mức máy cần

Chuyện thường: G1 nói `KHONG_DU` vì 1 GB RAM cho `L2`, người dùng chọn `B` vì "đang chạy được".
Đó là quyền của họ, và báo cáo nói rõ cái giá thay vì lặp lại lời khuyên:

```
Được: không nâng máy, không downtime hôm nay.
Mất: OOM killer chọn tiến trình tốn RAM nhất — thường là database, không phải app.
Dấu hiệu: `dmesg -T | grep -i 'killed process'`, app trả 502 ngẫu nhiên.
Mốc: ghi sổ rủi ro, nâng máy trước khi số người dùng tăng 2×.
```

Ba dòng đó vào `BAN-GIAO.md` mục 7. Không từ chối deploy vì người dùng chọn khác.

## 8. Kiểm

- Mục 4 của báo cáo có đủ năm hướng, mỗi hướng có bốn cột.
- Có đúng một dòng "Hợp nhất", lý do lấy từ bằng chứng G1.
- Kết luận khác `DU_TIEU_CHUAN` → có `huong=` trong `trang-thai.txt`, hoặc có `huong=chua-chon`
  kèm việc dừng.
- Kết luận `MAY_TRANG` → có `may_trang=` và không có bảng năm hướng trong báo cáo.
- `huong=C` → cửa sổ downtime đã ghi vào bàn giao. `huong=D` → cửa sổ đóng ghi và ngày xoá DB cũ.
- `huong=dung` → không chạy gì thêm; báo cáo nói rõ máy đang ở trạng thái nào.
