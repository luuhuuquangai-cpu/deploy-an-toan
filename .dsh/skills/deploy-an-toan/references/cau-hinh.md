# Hồ sơ cấu hình và cây thư mục

### 2.3 Phần còn lại của hồ sơ — hỏi đúng lúc cần, không hỏi trước

Ba câu trên là cổng vào. Những ô dưới đây chỉ hỏi khi bước đang làm thật sự cần, và ô nào có giá
trị mặc định hợp lý thì dùng luôn rồi nói ra một dòng.

| Ô | Mặc định nếu người dùng không nói | Hỏi ở bước |
|:---|:---|:---|
| tên miền | không có mặc định — thiếu là không xin được chứng chỉ, phải hỏi | 4.10 |
| hệ điều hành | đọc từ `lsb_release -ds` ở bước kiểm kết nối | 2.1 |
| runtime | suy từ file trong dự án: package.json → Node, pyproject.toml hoặc requirements.txt → Python, go.mod → Go, composer.json → PHP | 4.7 |
| cổng nội bộ app | `3000` cho Node, `8000` cho Python, `8080` cho Go/PHP-FPM nghe qua socket | 4.11 |
| user chạy app | `app` | 4.8 |
| thư mục phát hành | `/srv/app` | 4.8 |
| endpoint kiểm sức khoẻ | `/healthz`, thử `/health`, `/healthz`, `/api/health`, `/` theo thứ tự đó và dùng cái trả 200 | 6.2 |
| cơ sở dữ liệu | không có mặc định — hỏi nếu dự án có migration | 6.3 |
| IP quản trị | IP công khai hiện tại của máy đang chạy; nói rõ đã lấy IP nào | 4.3 |
| kênh báo sự cố | không hỏi; báo thẳng trong câu trả lời | 12 |

Không dồn mười hai ô này vào thẻ hỏi đầu tiên: người dùng phải trả lời mười hai câu trước khi thấy
được việc gì xảy ra là cách chắc chắn nhất để họ bỏ ngang.



## 5. Cấu trúc thư mục và quyền trên máy chủ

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


### 6.3 Migration cơ sở dữ liệu

Migration phải tương thích ngược với bản đang chạy: thêm cột thì cho phép null hoặc có giá trị
mặc định, đổi tên cột thì làm hai lần phát hành (thêm cột mới, ghi cả hai, bỏ cột cũ ở lần sau).
Quay lui mã mà dữ liệu đã đổi theo kiểu không tương thích là mất dữ liệu, không phải rollback.

Trước migration: `pg_dump -Fc <db> > /var/backups/<db>-$(date -u +%FT%TZ).dump` và kiểm file dump
có kích thước hợp lý. Không xoá bản dump đó trong 7 ngày.


### 6.4 Thông báo và theo dõi

Trước khi chuyển symlink: báo giờ và phạm vi. Sau khi xong: theo dõi 15 phút — mã 5xx trong log,
độ trễ, số kết nối, log xác thực. 15 phút yên tĩnh rồi mới coi là xong.

