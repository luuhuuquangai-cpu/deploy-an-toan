# templates/

Bốn tệp cấu hình mẫu trong skill `deploy-an-toan`. Chép nội dung ra máy chủ, sửa các chỗ đánh dấu,
rồi kiểm bằng lệnh ghi trong SKILL.md.

| Tệp | Đích trên máy chủ | Phải sửa trước khi dùng |
|:---|:---|:---|
| `nginx-site.conf` | `/etc/nginx/sites-available/app.conf` | `server_name`, ba đường dẫn chứng chỉ, cổng nội bộ `127.0.0.1:3000` |
| `app.service` | `/etc/systemd/system/app.service` | `Description`, `ExecStart`, `EnvironmentFile`, `MemoryMax` |
| `ssh-hardening.conf` | `/etc/ssh/sshd_config.d/00-hardening.conf` | `AllowUsers` phải là user vận hành thật |
| `nginx-giai-doan-1.conf` | `/etc/nginx/sites-available/app.conf` (tạm, trước khi có chứng chỉ) | `server_name` |

Đọc `references/cau-hinh.md` để biết từng dòng trong ba tệp đầu làm gì và vì sao không được bỏ.
