# Phạm vi đã kiểm của skill

Dùng khi: trước khi tin một con số, một script, hay một tệp văn xuôi trong skill này.
Trả về: chỗ nào đã chạy thật, chỗ nào mới rà bằng mắt.

Đọc tệp này trước khi tin bất kỳ kết quả nào. "Đã kiểm" ở đây nghĩa là đã chạy và đã thấy kết quả,
không phải "đọc qua thấy hợp lý".

## 1. Đã kiểm những gì, và chưa kiểm những gì

Ba script đã chạy trong container Ubuntu 24.04: cú pháp `bash -n`, phát hành thật, quay lui thật,
từ chối artifact có `.env` và có khoá riêng, dọn bản cũ, hai lần phát hành sát nhau, restart hỏng,
nhật ký. Hai template đã kiểm bằng chương trình thật: `nginx -t` và chạy nginx thật (301, 403 cho
`/.git/HEAD` `/.env` `.bak`, 405 cho TRACE, đủ header), `sshd -t`, `systemd-analyze verify`.
Hai script kiểm đã thử cả hai chiều: bắt đúng 9 lỗi trên máy cấu hình sai, và báo ĐẠT trên máy
dựng bằng template này. `kiem-tra-dau-vao.sh` đã thử 22 trường hợp: chặn `root@<ip>` còn nguyên
chỗ mẫu, chặn đường dẫn không có thật, chặn cổng 99999, và tách đúng `USER`/`HOST`/`CONG` cho cả
dạng `user@ip`, `user@ip:cổng`, tên miền, và địa chỉ không có `user@`.

Chưa kiểm, phải tự xác nhận trên máy thật: `ufw`, `fail2ban`, `certbot`, `timedatectl`,
`unattended-upgrades`, và `systemd` chạy thật (container chỉ stub được `systemctl`). Ba thứ này
khác nhau giữa các bản Ubuntu, nên đừng tin phép kiểm của script thay cho lần chạy đầu tiên.

`ssl_stapling` cố ý không bật: Let's Encrypt đã bỏ OCSP nên chứng chỉ không còn responder URL,
bật lên chỉ sinh cảnh báo `ssl_stapling ignored` mỗi lần `nginx -t`.

## 2. Tài liệu viết cho người vận hành

Bốn tệp `references/he-thong.md`, `references/van-hanh.md`, `references/ban-giao.md` và
`templates/nginx-giai-doan-1.conf` được thêm vào ngày 2026-12-14.

**Chưa chạy thử được gì trong bốn tệp này.** Ba tệp đầu là văn xuôi: không có lệnh nào để chạy,
và tính đúng của chúng phụ thuộc vào việc chúng khớp với runbook ở `quy-trinh.md` — khớp về mã
bước, về đường dẫn, về con số. Đã đối chiếu bằng mắt, chưa có bài kiểm tự động.

`templates/nginx-giai-doan-1.conf` **chưa chạy `nginx -t` lần nào**, và chưa dựng thử trên máy
thật. Nó là bản viết lại của khối nginx từng nằm inline trong bước B10 của runbook, có hai chỗ
khác: `location /` trả `503` thay cho `301` (để khách không nhận HTTPS khi chưa có chứng chỉ),
và thêm `try_files $uri =404` trong khối ACME. Chạy `nginx -t` trước khi dùng là bắt buộc, và
đó cũng là việc đầu tiên đáng làm nếu muốn kiểm lại tệp này.

Hai eval `d5` và `d6` thêm ngày 2026-12-13. Hai eval `d7` và `d8` thêm ngày 2026-12-14. Cả bốn chưa
qua vòng đánh giá nào. `evals.json` đang ở trạng thái `needs_review` với `needs_review_count: 4`
cho đúng thực tế đó.

## 3. `scripts/chan-doan-may.sh`

Thêm ngày 2026-12-14 cho cổng B0 (`chan-doan-may.md`). **Chưa chạy `bash -n` và chưa chạy lần nào
trên máy thật.** Máy dùng để viết skill này là Windows, và sandbox của phiên chặn cả `bash` (Git
Bash) lẫn `wsl` — Git Bash chết với `couldn't create signal pipe, Win32 error 5`, WSL trả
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

## 4. Đợt sửa 2026-12-15 — kiến thức từ một VPS thật

Đợt này thêm hai tệp tham chiếu (`references/nang-quyen.md`, `references/mat-duong-vao.md`), hai
dòng vào bảng lỗi (19, 20), và ba phép kiểm vào `scripts/kiem-tra-may-chu.sh`. Nguồn: các phiên
deploy thật trên một VPS Ubuntu 24.04, nơi ba chuyện dưới đây đã xảy ra và đã được đo.

**Đã kiểm bằng máy:**

- `bash -n` trên cả năm script trong `scripts/` — qua hết, exit 0.
- `bash evals/kiem-thu-nopasswd.sh` — 11/11 đạt. Tệp này kiểm hai biểu thức mới của
  `kiem-tra-may-chu.sh` theo cả hai chiều: bắt được `NOPASSWD: ALL`, bắt được lệnh nhận tham số
  đường dẫn (`cat *`, `tar xzf *`, `find … -name *`, `systemctl cat`), và **không** báo nhầm trên
  luật hẹp (`/usr/local/sbin/du-an-deploy`, `systemctl restart`, `journalctl -u`). Nó cũng kiểm
  phép so giá trị chỉ thị `sshd` (hai giá trị khác nhau → báo; một giá trị lặp lại → không báo).

**Chưa kiểm:**

- Ba phép kiểm mới trong `kiem-tra-may-chu.sh` chưa chạy trên máy Linux thật. Chúng dựa vào `ss`,
  `systemctl`, `find -perm`, và hình dạng `/etc/sudoers.d/` — cùng loại phụ thuộc bản phân phối như
  các phép kiểm cũ. Việc đầu tiên khi có máy thật: chạy script trên một máy **sạch** (phải ra toàn
  ĐẠT) rồi trên một máy cố tình đặt `NOPASSWD: /bin/cat *` và một thư mục 777 (phải ra HỎNG).
- Hai tệp tham chiếu mới là văn xuôi. Phần **đã chạy thật** trên VPS gồm: `sudo -n`/`sudo -l -U` ra
  `(ALL:ALL) ALL` kèm danh sách `NOPASSWD`; tài khoản tạo bằng `adduser --disabled-password` không
  qua được `sudo`; `su - root` bằng mật khẩu root; `PasswordAuthentication no` cho ra
  `allowed types: ['publickey']`; bốn lệnh nhóm + `setgid` cấp được quyền ghi trên ba cây
  `/opt/<dự án>`; `usermod -l` từ chối khi tài khoản đang có tiến trình. Phần đánh dấu **chưa chạy
  thật** trong `nang-quyen.md` (mục 5, `NOPASSWD` cho một script cố định) chưa được dùng trên máy
  thật — đọc kỹ trước khi tin.
- Chưa thêm eval cho hai khối kiến thức mới; `evals/evals.json` giữ nguyên. Câu hỏi "mất đường vào
  thì mở lại bằng gì" và "vì sao có khoá vẫn bị hỏi mật khẩu" là hai ca đáng có eval, và chúng sẽ
  cần một ca âm (câu trả lời sai kiểu "cấp root cho nhanh") để giữ cho câu trả lời không trôi.

**Rủi ro khi tin vào đợt này:** mọi con số trong hai tệp mới là hành vi đã quan sát trên **một** bản
Ubuntu 24.04. `sudo -l` in cùng nội dung nhưng khác thứ tự giữa các bản sudo; `sshd -T` đổi danh
sách khoá giữa các bản OpenSSH. Đọc kết quả, đừng so chuỗi nguyên văn.

## 5. Chia lại tệp, 2026-12-15

`SKILL.md` từ 830 dòng xuống còn một bản đồ: định nghĩa "xong", thẻ ba câu, bảng việc↔tệp, thứ tự
chạy, bảng chọn chế độ, danh sách kiểm `B1…B13`, ba luật không đổi, từ điển nội bộ, và ba ví dụ.
Mười ba mục cũ được tách thành tệp riêng, mỗi tệp một việc:

| Trước | Sau |
|:---|:---|
| mục 2 (cổng `HOI`, dò khoá, bốn tình huống, mật khẩu) | `references/vao-cua.md` |
| mục 2.6 (B0) | `references/chan-doan-may.md` |
| mục 4, 5 (runbook, máy đã có app) | `references/quy-trinh.md` |
| mục 6, 8 (phát hành, quay lui) | `references/phat-hanh.md` |
| mục 7 (kiểm sau deploy) | `references/kiem-sau-deploy.md` |
| mục 9 (tệp cũ `lo-hong-va-su-co.md`, phần sự cố) | `references/su-co.md` |
| mục 3 (tệp cũ `lo-hong-va-su-co.md`, bảng 20 dòng) | `references/lo-hong.md` |
| mục 10 (những việc không làm) | `references/khong-lam.md` |
| mục 12 (bàn giao) | `references/ban-giao.md` |

**Đã kiểm:** không có nội dung nào bị bỏ — mỗi mục cũ có đúng một tệp đích trong bảng trên; mọi
đường dẫn tệp được nhắc trong `SKILL.md` và trong `references/` đều trỏ tới tệp có thật (kiểm bằng
`grep` và `ls`); `scripts/chan-doan-may.sh` in đúng tên tệp mới thay cho số mục cũ.

**Chưa kiểm:** chưa chạy lại vòng eval nào với `SKILL.md` mới. Bốn eval đang `needs_review` vẫn
`needs_review` — việc chia tệp không làm chúng đúng hơn. Đường trỏ giữa các tệp chưa có bài kiểm
tự động, chỉ rà bằng mắt và bằng `grep`.
