# G3 — chọn đường dựng máy

Dùng khi: G1 có kết luận, và trước khi ghi bất cứ gì lên máy chủ.
Trả về: một dòng `duong=` trong tệp trạng thái, và một câu người dùng đã nói.

Không có một đường đúng cho mọi máy. Có bốn đường, khác nhau ở **thứ mất đi**: thời gian, tiền,
hay mức chắc chắn. Việc của cổng này là trình bảng giá của từng đường, để người dùng chọn thứ họ
muốn trả — không phải chọn hộ rồi giải thích sau.

## 1. Bốn đường

### `A` — dựng lại từ ảnh sạch

Xoá ảnh cũ (hoặc tạo máy mới cùng IP), cài OS sạch, chạy `T1…T10`.

| | |
|:---|:---|
| Làm gì | lấy dữ liệu cần giữ ra ngoài → cài lại OS (Ubuntu 24.04 LTS) → `T1…T10` → phát hành |
| Chọn khi | máy mới; máy không rõ ai dùng trước; máy từng bị chiếm; OS hết hỗ trợ; kết luận `KHONG_DU` vì uid 0 lạ hoặc khoá lạ |
| Thời gian | 45–90 phút, cộng thời gian chép dữ liệu |
| Mất gì | mọi thứ chưa chép ra: cron cũ, gói cũ, cấu hình cũ, chứng chỉ cũ |
| Được gì | trạng thái biết được từng dòng; đây là đường duy nhất xoá được nghi ngờ |
| Không bảo vệ | máy ảo bị nhà cung cấp can thiệp; IP đã nằm trong danh sách đen |

Dữ liệu phải chép ra **trước** khi xoá: database (`pg_dump -Fc`), uploads, `/etc/app/app.env` nếu
còn dùng được (và nếu đã nghi lộ thì không dùng lại — tạo mới). Chép ra bằng `rsync` sang máy bạn,
kiểm bằng `sha256sum` hai đầu, rồi mới xoá.

### `B` — gia cố tại chỗ

Giữ máy, giữ app đang chạy, đóng bề mặt quanh nó.

| | |
|:---|:---|
| Làm gì | `T1…T8` trên máy đang chạy, không đổi phiên bản app; sau đó `T9` cho bản mới |
| Chọn khi | máy của bạn từ đầu; G1 `DAT_CO_DIEU_KIEN`; app đang chạy và không được downtime |
| Thời gian | 30–60 phút |
| Mất gì | không mất dữ liệu; mất khả năng nói "máy này sạch tuyệt đối" |
| Được gì | ít rủi ro mất dữ liệu nhất, ít downtime nhất |
| Không bảo vệ | trạng thái ẩn: khoá cũ, cron cũ, gói cài tay từ 2 năm trước |

`B` có một luật riêng: **không đổi hai thứ cùng lúc**. Đóng SSH và đổi unit systemd trong cùng một
cửa sổ là hai biến số, và khi hỏng thì không biết cái nào. Mỗi lần một thứ, kiểm xong mới sang.

### `C` — nâng cấu hình

Tăng RAM/đĩa/CPU ở nhà cung cấp, rồi `A` hoặc `B`.

| | |
|:---|:---|
| Làm gì | snapshot → resize ở panel nhà cung cấp → mở rộng filesystem → kiểm → `A`/`B` |
| Chọn khi | G1 `CHUA_DU` vì tài nguyên dưới ngưỡng lớp sản phẩm |
| Thời gian | 10–20 phút cho đĩa (không downtime); 5–15 phút cho RAM (có reboot) |
| Mất gì | tiền hằng tháng; một cửa sổ downtime nếu đổi RAM |
| Được gì | máy đạt ngưỡng mà không phải chuyển dữ liệu |
| Không bảo vệ | máy yếu vì cấu hình sai (ví dụ DB không có index) thì nâng RAM chỉ mua thêm 2 tháng |

Đĩa, sau khi nhà cung cấp đã tăng:

```
lsblk                                  # xác nhận đĩa đã to hơn
growpart /dev/sda 1
resize2fs /dev/sda1                    # ext4; XFS dùng xfs_growfs /
df -h /                                # phải thấy dung lượng mới
```

LVM: `pvresize /dev/sda3 && lvextend -l +100%FREE /dev/mapper/ubuntu--vg-ubuntu--lv && resize2fs …`.

RAM/CPU: hầu hết nhà cung cấp bắt tắt máy. Trước khi tắt: `systemctl stop app`, ghi lại giờ, và
kiểm sau khi bật rằng `free -m` thấy RAM mới **và** app tự lên (`systemctl is-active app`).

### `D` — tách dữ liệu

Database ra dịch vụ quản lý của nhà cung cấp, hoặc ra VPS thứ hai trong cùng mạng riêng.

| | |
|:---|:---|
| Làm gì | tạo DB mới → chép dữ liệu có cửa sổ đóng ghi → đổi `DATABASE_URL` → kiểm đếm → giữ DB cũ 7 ngày |
| Chọn khi | dữ liệu cá nhân; > 50 GB; cần khôi phục có kiểm chứng; nhiều tenant; hoặc người vận hành không muốn tự vá DB |
| Thời gian | 1–3 giờ, gồm một cửa sổ đóng ghi 5–30 phút |
| Mất gì | tiền hằng tháng; một chặng mạng thêm (độ trễ 1–5 ms); một chỗ nữa phải quản bí mật |
| Được gì | sao lưu và vá do nhà cung cấp; DB không còn chung số phận với app |
| Không bảo vệ | lỗi code (xoá nhầm bảng vẫn xoá); hoá đơn; khoá API bị lộ |

Chép dữ liệu, đúng thứ tự:

```
# 1. chép (DB cũ vẫn chạy, chỉ đọc)
pg_dump -Fc -h <db-cũ> -U <user> <db> > /tmp/db.dump
pg_restore -h <db-mới> -U <user> -d <db> --clean --if-exists /tmp/db.dump

# 2. kiểm đếm trước khi đổi
psql -h <db-mới> -U <user> -d <db> -c "select count(*) from users;"
psql -h <db-cũ> -U <user> -d <db> -c "select count(*) from users;"

# 3. đổi, khởi động lại, kiểm sức khoẻ
# 4. giữ DB cũ 7 ngày, chỉ đọc, rồi mới xoá
```

Cửa sổ đóng ghi chỉ cần khi dữ liệu đổi liên tục. Với app dưới 100 ghi/phút, dừng app 5 phút, dump,
restore, đổi URL, bật lại là đủ và rẻ hơn mọi giải pháp đồng bộ hai chiều.

## 2. `E` — không dùng VPS

Đáng nói một lần, vì với một người vận hành nó thường là câu trả lời đúng: PaaS (Railway, Render,
Fly, App Engine, Vercel + DB quản lý).

| | |
|:---|:---|
| Được gì | vá OS, TLS, sao lưu, log, rollback do nhà cung cấp; không có SSH để tự khoá mình ngoài |
| Mất gì | quyền kiểm soát tầng dưới (kernel, cổng, gói); giá tăng nhanh theo RAM; một số giao thức không đi qua được; dữ liệu nằm ở nước ngoài |
| Chọn khi | sản phẩm CRUD thường; nhóm một người; không có yêu cầu đặc biệt về mạng hay dữ liệu |
| Không chọn khi | cần cổng lạ, cần cài agent, cần dữ liệu tại chỗ, hoặc chi phí ở quy mô hiện tại đã rẻ hơn PaaS |

Skill này không dựng PaaS. Nếu người dùng chọn `E`, việc còn lại là G2 (soát repo) và cấu hình
biến môi trường trên nền tảng đó — G4 không chạy.

## 3. Bảng chọn theo kết luận G1

| Kết luận G1 | Đường nên trình | Đường thứ hai |
|:---|:---|:---|
| `DU_TIEU_CHUAN`, máy mới | `A` | `B` nếu muốn giữ cấu hình sẵn có |
| `DU_TIEU_CHUAN`, máy đang chạy | `B` | `A` nếu có cửa sổ downtime |
| `DAT_CO_DIEU_KIEN` | `B` + danh sách sửa | `A` + danh sách sửa |
| `CHUA_DU` vì tài nguyên | `C` rồi `B` | `C` rồi `A` |
| `CHUA_DU` vì cấu hình/dịch vụ lạ | `A` | `D` + `A` nếu DB là thứ gây rối |
| `KHONG_DU` vì OS hết hỗ trợ | `A` bắt buộc | không có |
| `KHONG_DU` vì uid 0 / khoá lạ / dùng chung máy | `A` trên máy mới | `E` |
| `KHONG_DU` vì đĩa | `C` (đĩa) rồi `B` | `D` nếu dữ liệu là thứ làm đầy đĩa |
| `NGHI_BI_CHIEM` | `A` trên máy **mới**, sau `08-su-co.md` | `E` |
| dữ liệu cá nhân hoặc > 50 GB | `D` + `A` | `E` |

## 4. Cổng duyệt

Trình bốn dòng, không trình bài giảng:

```
Máy: <kết luận G1>, điểm <n>/20, lớp <Lx>.
Chặn cứng: <danh sách hoặc "không có">.
Sửa trước khi deploy: <n> việc, khoảng <phút>.
Đường: A dựng lại (90 phút, mất dữ liệu chưa chép ra) · B gia cố tại chỗ (45 phút, giữ nguyên máy)
      · C nâng cấu hình (20 phút + tiền) · D tách DB (2 giờ, thêm tiền hằng tháng).
Tôi đề xuất <đường> vì <một câu>. Bạn chọn đường nào?
```

Câu hỏi dùng `ask_user_question`, `options` là bốn đường, đường đề xuất đứng đầu và có chữ
"(Đề xuất)". Kèm một lựa chọn `Để tôi quyết theo mặc định` — người dùng bận thì không phải nghĩ,
nhưng chọn nó là một quyết định có ghi.

Ghi quyết định, một dòng:

```
duong=A; vi=may-khong-ro-nguon; suc-chua=<ip/host>; ngay=2026-12-23; nguoi=chu-du-an
```

Chưa có dòng đó thì không sang `T1`.

## 5. Người dùng chọn đường rẻ hơn mức máy cần

Chuyện thường: G1 nói `KHONG_DU` vì 1 GB RAM cho `L2`, người dùng chọn `B` vì "đang chạy được".
Đó là quyền của họ, và skill không giấu hệ quả:

```
Được: không nâng máy, không downtime hôm nay.
Mất: OOM killer sẽ chọn tiến trình tốn RAM nhất — thường là database, không phải app.
Dấu hiệu: `dmesg -T | grep -i 'killed process'` và app trả 502 ngẫu nhiên.
Mốc: ghi vào sổ rủi ro, và nâng máy trước khi số người dùng tăng 2×.
```

Ba dòng đó vào `BAN-GIAO.md` mục sổ rủi ro. Không lặp lại lời khuyên, không từ chối deploy.

## 6. Kiểm

- Tệp trạng thái có `duong=` với một trong `A/B/C/D/E`, kèm `vi=` và `ngay=`.
- Nếu `duong=C`: đã ghi cửa sổ downtime vào bàn giao.
- Nếu `duong=D`: đã ghi cửa sổ đóng ghi và ngày xoá DB cũ.
- Nếu `duong=E`: G4 không chạy; báo người dùng việc còn lại là G2.
- Nếu người dùng chọn đường dưới mức cần: sổ rủi ro có dòng tương ứng, có mốc nâng cấp.
