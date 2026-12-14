# Phạm vi đã kiểm của skill

### 11.1 Đã kiểm những gì, và chưa kiểm những gì

Ba script đã chạy trong container Ubuntu 24.04: cú pháp `bash -n`, phát hành thật, quay lui thật,
từ chối artifact có `.env` và có khoá riêng, dọn bản cũ, hai lần phát hành sát nhau, restart hỏng,
nhật ký. Hai template đã kiểm bằng chương trình thật: `nginx -t` và chạy nginx thật (301, 403 cho
`/.git/HEAD` `/.env` `/.bak`, 405 cho TRACE, đủ header), `sshd -t`, `systemd-analyze verify`.
Hai script kiểm đã thử cả hai chiều: bắt đúng 9 lỗi trên máy cấu hình sai, và báo ĐẠT trên máy
dựng bằng template này. `kiem-tra-dau-vao.sh` đã thử 22 trường hợp: chặn `root@<ip>` còn nguyên
chỗ mẫu, chặn đường dẫn không có thật, chặn cổng 99999, và tách đúng `USER`/`HOST`/`CONG` cho cả
dạng `user@ip`, `user@ip:cổng`, tên miền, và địa chỉ không có `user@`.

Chưa kiểm, phải tự xác nhận trên máy thật: `ufw`, `fail2ban`, `certbot`, `timedatectl`,
`unattended-upgrades`, và `systemd` chạy thật (container chỉ stub được `systemctl`). Ba thứ này
khác nhau giữa các bản Ubuntu, nên đừng tin phép kiểm của script thay cho lần chạy đầu tiên.

`ssl_stapling` cố ý không bật: Let's Encrypt đã bỏ OCSP nên chứng chỉ không còn responder URL,
bật lên chỉ sinh cảnh báo `ssl_stapling ignored` mỗi lần `nginx -t`.

### 11.2 Tài liệu viết cho người vận hành

Ba tệp `references/he-thong.md`, `references/van-hanh.md`, `references/ban-giao.md` và
`templates/nginx-giai-doan-1.conf` được thêm vào ngày 2026-12-14.

**Chưa chạy thử được gì trong bốn tệp này.** Ba tệp đầu là văn xuôi: không có lệnh nào để chạy,
và tính đúng của chúng phụ thuộc vào việc chúng khớp với runbook ở `SKILL.md` mục 4 — khớp về
mã bước, về đường dẫn, về con số. Đã đối chiếu bằng mắt, chưa có bài kiểm tự động.

`templates/nginx-giai-doan-1.conf` **chưa chạy `nginx -t` lần nào**, và chưa dựng thử trên máy
thật. Nó là bản viết lại của khối nginx từng nằm inline trong `SKILL.md` B10, có hai chỗ
khác: `location /` trả `503` thay cho `301` (để khách không nhận HTTPS khi chưa có chứng chỉ),
và thêm `try_files $uri =404` trong khối ACME. Chạy `nginx -t` trước khi dùng là bắt buộc, và
đó cũng là việc đầu tiên đáng làm nếu muốn kiểm lại tệp này.

Hai eval `d5` và `d6` thêm ngày 2026-12-13. Hai eval `d7` và `d8` thêm ngày 2026-12-14. Cả bốn chưa
qua vòng đánh giá nào. `evals.json` đang ở trạng thái `needs_review` với `needs_review_count: 4`
cho đúng thực tế đó.

### 11.3 `scripts/chan-doan-may.sh`

Thêm ngày 2026-12-14 cho cổng B0 (mục 2.6). **Chưa chạy `bash -n` và chưa chạy lần nào trên máy
thật.** Máy dùng để viết skill này là Windows, và sandbox của phiên chặn cả `bash` (Git Bash) lẫn
`wsl` — Git Bash chết với `couldn't create signal pipe, Win32 error 5`, WSL trả
`Wsl/E_ACCESSDENIED`. Vì vậy cú pháp được rà bằng mắt, không bằng trình phân tích.

Điều đó có nghĩa cụ thể: nếu script có lỗi cú pháp, nó sẽ hỏng ngay dòng đầu tiên khi chạy thật, và
người chạy sẽ thấy lỗi shell chứ không thấy bảy nhóm chẩn đoán. Việc đầu tiên khi có máy Linux là:

```
bash -n scripts/chan-doan-may.sh
```

rồi chạy thử trên một container dựng sẵn, và trên một máy cố tình cài dấu hiệu bị chiếm để xem
nhánh `NGHI_BI_CHIEM` có bắn đúng không.

Những gì script dựa vào mà chưa kiểm: `ss -lntH`, `systemctl --failed --no-legend`,
`systemd-detect-virt`, `df --output=pcent`, `journalctl -u ssh`, và đường dẫn
`/var/spool/cron/crontabs`. Chúng khác nhau giữa Debian/Ubuntu và RHEL, và bản này viết theo
Debian/Ubuntu.

