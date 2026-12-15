# templates/

Bốn tệp cấu hình mẫu. Chép ra máy chủ, sửa các chỗ đánh dấu, rồi kiểm bằng lệnh ghi trong
`quy-trinh.md`. Cả bốn đều thuộc `root:root`; đặt bằng `sudo install`, không bằng `cat >` (chuyển
hướng của shell người thường bị từ chối trước khi `sudo` kịp chạy).

| Tệp | Đích trên máy chủ | Phải sửa trước khi dùng |
|:---|:---|:---|
| `nginx-giai-doan-1.conf` | `/etc/nginx/sites-available/app.conf` (tạm, trước khi có chứng chỉ) | `server_name` |
| `nginx-site.conf` | `/etc/nginx/sites-available/app.conf` (sau khi đã có chứng chỉ) | `server_name`; ba đường dẫn chứng chỉ; cổng nội bộ `127.0.0.1:3000` ở **hai** chỗ (`proxy_pass` của `/` và của `/healthz`); tên file log `vidu.*.log` nếu tên miền khác |
| `app.service` | `/etc/systemd/system/app.service` | `Description`; `ExecStart` (runtime và file khởi động thật); `Environment=PORT=3000` phải khớp cổng trong nginx và `HEALTH_URL`; `ReadWritePaths` nếu app ghi chỗ khác; `MemoryMax` |
| `ssh-hardening.conf` | `/etc/ssh/sshd_config.d/00-hardening.conf` | `AllowUsers` phải là user vận hành thật |

Hai file nginx dùng thay nhau, không dùng cùng lúc: giai đoạn 1 chỉ có cổng 80 để `certbot
--webroot` đọc được file thử; giai đoạn 2 có TLS đầy đủ. Đặt giai đoạn 1 trước, xin chứng chỉ,
rồi thay bằng file thứ hai — thứ tự ngược lại thì `nginx -t` báo `cannot load certificate` và
không nạp được cấu hình nào.

Đặt file, ví dụ với unit systemd:

```
sudo install -o root -g root -m 0644 app.service /etc/systemd/system/app.service
sudo systemctl daemon-reload
```

Kiểm sau khi đặt:

```
sudo nginx -t                                  # hai file nginx: phải ra syntax is ok
sudo systemd-analyze verify /etc/systemd/system/app.service
sudo sshd -t                                   # chỉ khi vừa sửa ssh-hardening.conf
```

Đọc `references/cau-hinh.md` để biết từng dòng trong ba tệp sau làm gì và vì sao không được bỏ.
