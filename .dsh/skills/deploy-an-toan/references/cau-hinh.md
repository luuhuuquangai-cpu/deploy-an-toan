# Hồ sơ cấu hình

Bốn mục: mười ô cấu hình còn lại của hồ sơ, cây thư mục và quyền, migration database, và cách
theo dõi sau khi phát hành. Mã bước `B1…B13` là mã trong runbook ở `quy-trinh.md`.

Dùng khi: đang chọn cổng nội bộ, đặt quyền thư mục, hoặc chạy migration — sau `vao-cua.md`.
Trả về: những con số và quyền cụ thể cho máy này, không phải chỗ để đoán.

## 1. Mười ô còn lại của hồ sơ — hỏi đúng lúc cần, không hỏi trước

Ba câu ở cổng `HOI` là cổng vào. Những ô dưới đây chỉ hỏi khi bước đang làm thật sự cần, và ô nào
có giá trị mặc định hợp lý thì dùng luôn rồi nói ra một dòng.

| Ô | Mặc định nếu người dùng không nói | Hỏi ở bước |
|:---|:---|:---|
| tên miền | không có mặc định — thiếu là không xin được chứng chỉ, phải hỏi | B10 |
| hệ điều hành | đọc từ `lsb_release -ds` ở bước kiểm kết nối | 2.1 |
| runtime | suy từ file trong dự án: package.json → Node, pyproject.toml hoặc requirements.txt → Python, go.mod → Go, composer.json → PHP | B7 |
| cổng nội bộ app | `3000` cho Node, `8000` cho Python, `8080` cho Go/PHP-FPM nghe qua socket | B11 |
| user chạy app | `app` | B8 |
| thư mục phát hành | `/srv/app` | B8 |
| endpoint kiểm sức khoẻ | `/healthz`, thử `/health`, `/healthz`, `/api/health`, `/` theo thứ tự đó và dùng cái trả 200 | 6.2 |
| cơ sở dữ liệu | PostgreSQL, cổng 5432 — mặc định của skill; engine khác thì ghi engine vào `BAN-GIAO.md` mục 6 và vào tệp phiên | 6.3 |
| IP quản trị | IP công khai hiện tại của máy đang chạy; nói rõ đã lấy IP nào | B3 |
| kênh báo sự cố | không hỏi; báo thẳng trong câu trả lời | 12 |

Không dồn mười hai ô này vào thẻ hỏi đầu tiên: người dùng phải trả lời mười hai câu trước khi thấy
được việc gì xảy ra là cách chắc chắn nhất để họ bỏ ngang.

## 2. Cây thư mục và quyền trên máy chủ

```
/srv/app/releases/2026-12-13T04-15-02-137Z/   root:app  0755  mã, chỉ đọc với app
/srv/app/releases/2026-12-12T09-02-11-004Z/   root:app  0755  bản trước, giữ để quay lui
/srv/app/current -> releases/2026-12-13T04-15-02-137Z      symlink, đổi bằng một lệnh
/srv/app/shared/uploads/                  app:app   0750  dữ liệu người dùng, ngoài bản phát hành
/etc/app/app.env                          root:app  0640  bí mật, app đọc được, người khác không
/var/lib/app/                             app:app   0750  dữ liệu app ghi ra
/var/log/app/                             app:adm   0750  log, systemd-journal và adm đọc được
```

Nguyên tắc: mã do `root` sở hữu, app chỉ đọc. Kẻ ngoài thả được webshell cũng không sửa được mã,
và lần phát hành sau xoá sạch thứ nó thả vào. Thư mục app ghi được nằm ngoài `current`.

Bản giải thích cho người không biết gì về server, kèm sơ đồ đường đi của một request:
`references/he-thong.md`.

## 3. Migration cơ sở dữ liệu

Migration phải tương thích ngược với bản đang chạy: thêm cột thì cho phép null hoặc có giá trị
mặc định, đổi tên cột thì làm hai lần phát hành (thêm cột mới, ghi cả hai, bỏ cột cũ ở lần sau).
Quay lui mã mà dữ liệu đã đổi theo kiểu không tương thích là mất dữ liệu, không phải rollback.

Trước migration: `pg_dump -Fc <db> > /var/backups/<db>-$(date -u +%FT%TZ).dump` và kiểm file dump
có kích thước hợp lý. Không xoá bản dump đó trong 7 ngày.

Lệnh dump, kiểm và phục hồi cho MySQL/MariaDB và SQLite nằm ở `van-hanh.md` việc 10 — cùng một
bảng, ba engine, để engine của dự án không phải suy ra từ tài liệu này.

Migration chạy bằng user app, với role chỉ có quyền trên schema của nó; không chạy bằng `root` và
không chạy bằng role siêu quản trị:

```
sudo -u app psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f migrations/<file>.sql
```

`ON_ERROR_STOP=1` không phải trang trí: thiếu nó, `psql` bỏ qua lỗi và chạy tiếp, migration hỏng
nửa chừng mà script vẫn trả mã 0.

## 4. Thông báo và theo dõi khi phát hành

Trước khi chuyển symlink: báo giờ và phạm vi. Sau khi xong: theo dõi 15 phút — mã 5xx trong log,
độ trễ, số kết nối, log xác thực. 15 phút yên tĩnh rồi mới coi là xong.

Việc theo dõi này dùng lệnh ở `references/van-hanh.md` việc 1–3, và là cùng những lệnh người vận
hành dùng về sau. Không đưa ra kỹ thuật riêng cho một lần phát hành rồi người vận hành không tái
dùng được.
