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
Chín mục cũ được tách thành tệp riêng, mỗi tệp một việc; bốn mục còn lại ở nguyên trong `SKILL.md`
vì chúng là thứ phải đọc trước khi tra bất cứ tệp nào:

| Mục trong `SKILL.md` cũ | Tệp bây giờ |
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

## 6. Soát xung đột và viết lại cho người mới, 2026-12-15 (đợt 2)

Đợt này đối chiếu tài liệu với **thứ chạy thật** — `scripts/*.sh` và `templates/*` — thay vì đối
chiếu tài liệu với tài liệu. Mười xung đột tìm được, tám cái đã sửa trong đợt này:

| # | Xung đột | Sửa |
|:--|:---|:---|
| 1 | `/srv/app/bin/phat-hanh.sh` được nhắc ở 5 tệp, nhưng không bước nào trong runbook cài nó, và `/srv/app/bin` không được tạo — tức đường lui một lệnh không tồn tại trên máy mới | B12 nay tạo `/srv/app/bin` và đặt script `0750 root:root`, kèm phép kiểm `test -x`; `ban-giao.md` mục 2 thêm hai dòng cho script và `deploy.log` |
| 2 | Cổng nội bộ: `he-thong.md` và `van-hanh.md` nói **3082**, còn `app.service` (`Environment=PORT=3000`), `nginx-site.conf` (`proxy_pass 127.0.0.1:3000`) và `phat-hanh.sh` (`HEALTH_URL`) đều dùng **3000** — người vận hành gõ theo tài liệu sẽ nhận `connection refused` | toàn bộ tài liệu về **3000**; `phat-hanh.md` thêm một đoạn nói cổng là quyết định, phải khớp ở ba chỗ, và cổng thật đọc ở `BAN-GIAO.md` |
| 3 | `templates.md` nói `nginx-site.conf` sửa "ba chỗ", nhưng cổng nội bộ nằm ở **hai** `proxy_pass`; `app.service` cần sửa `Environment=PORT=` và `ReadWritePaths` mà danh sách không có | bảng trong `templates.md` liệt kê đủ, kèm cảnh báo tên file log mang tên miền mẫu |
| 4 | `kiem-sau-deploy.md` nói "18 đường dẫn nhạy cảm"; mảng trong `scripts/kiem-tra-sau-deploy.sh` có **15** | sửa thành 15 |
| 5 | `van-hanh.md` việc 6 ghi cứng `/etc/uniqlo-auth/htpasswd` — tên một dự án cụ thể nằm trong sổ tay chung, và không bước nào tạo khu vực đó | đổi thành `/etc/<tên-dự-án>-auth/htpasswd`, thêm câu "dự án không có khu vực đó thì bỏ qua" |
| 6 | Cổng `HOI` trong `SKILL.md` đòi ba câu "trước mọi lệnh khác", nhưng `vao-cua.md` nói phiên đã có tệp thì chỉ hỏi **một** câu xác nhận | `SKILL.md` ghi ngoại lệ đó ngay tại cổng |
| 7 | `lo-hong.md` tự nhận "hai mươi lỗi" rồi nhắc thêm hai lỗi quy trình, không đánh số | hai lỗi đó thành dòng 21 và 22 |
| 8 | `kiem-chung.md` (chính tệp này) nói "mười ba mục cũ được tách" nhưng bảng chỉ có 9 dòng | sửa thành chín, và nói rõ bốn mục ở lại `SKILL.md` |

Hai xung đột dưới đây **đã sửa ở đợt 3** (mục 7), sau khi đợt 2 để lại có chủ ý:

- `he-thong.md` và `van-hanh.md` viết theo **PostgreSQL** (5432, `pg_restore`, `createdb`), trong
  khi `cau-hinh.md` ghi "cơ sở dữ liệu: không có mặc định" — ba tệp nói ba kiểu về cùng một thứ.
- `he-thong.md` mục 3 khẳng định chỉ 22/80/443 mở. Đó là hành vi đo được trên **một** VPS, không
  phải hằng số: máy có dịch vụ khác (mail, game server) sẽ mở thêm cổng.

## 7. Đợt 3 — sửa nốt xung đột, 2026-12-15

Bốn xung đột, tìm bằng cách soát lại toàn bộ chứ không chỉ soát chỗ đã biết:

| # | Xung đột | Sửa |
|:--|:---|:---|
| 1 | **`deploy.log` sai quyền, và nó phá một việc trong sổ tay.** `ban-giao.md` khai `root:<app> 0640`, còn script ghi bằng `>>` khi chạy root → `root:root` với umask của người chạy. Ở `0640 root:app` thì `deploy` — tài khoản vận hành, không thuộc nhóm `app` — **không đọc được**, nên `tail -n 30 /srv/app/deploy.log` ở `van-hanh.md` việc 8 (chạy không có `sudo`) chết với `Permission denied` | `nhat_ky()` trong `phat-hanh.sh` tự tạo file bằng `install -m 0644` và `chmod 0644` mỗi lần ghi, không phụ thuộc umask; `ban-giao.md` ghi `root:root 0644` và nói rõ đọc được **không cần `sudo`** |
| 2 | **Database: ba tệp ba kiểu.** `cau-hinh.md` nói "không có mặc định", còn `he-thong.md`, `ban-giao.md`, `van-hanh.md` hardcode PostgreSQL | `cau-hinh.md` ghi PostgreSQL là mặc định của skill và engine khác phải ghi vào `BAN-GIAO.md`; `van-hanh.md` việc 10 có bảng ba engine (PostgreSQL / MySQL / SQLite) với dump, kiểm, phục hồi; `ban-giao.md` mẫu đổi thành `<engine>` |
| 3 | **Cổng: bảng trong `he-thong.md` đọc như bản kiểm kê máy**, trong khi nó là thiết kế của skill | thêm một đoạn nói rõ bảng là cổng **skill mở**, máy chạy thêm dịch vụ thì mở thêm cổng là bình thường, cái sai là cổng nội bộ hở ra Internet |
| 4 | **`lo-hong.md` tự nhận "hai mươi lỗi"** nhưng từ đợt 2 đã có 22 mục (bảng 20 dòng + dòng 21, 22) | tiêu đề và bảng ở `SKILL.md` đổi thành hai mươi hai |

**Đã kiểm:** mọi con trỏ `mục N` — cả nội bộ lẫn dạng `` `tệp.md` mục N `` — trỏ tới tiêu đề có
thật (soát tự động toàn bộ 17 tệp); bảng "mục trong `SKILL.md` cũ" đặt tên cột như vậy để số mục
cũ không bị đọc thành số mục của tài liệu hiện tại; `bash -n scripts/phat-hanh.sh` qua sau khi sửa
`nhat_ky()`.

**Chưa kiểm:** chưa chạy `phat-hanh.sh` thật để thấy `deploy.log` ra `0644` — phép kiểm là đọc mã,
chưa phải chạy máy. Bảng MySQL/SQLite viết theo lệnh chuẩn của từng công cụ, chưa chạy trên máy có
hai engine đó.

**Đã kiểm:** không còn chuỗi `3082` hay `uniqlo` trong toàn skill; mọi đường dẫn `references/`,
`scripts/`, `templates/` được nhắc đều trỏ tới tệp có thật; `bash -n` trên
`scripts/chan-doan-may.sh` exit 0 sau khi sửa chuỗi in ra; `he-thong.md` khai `shortcut: L300` vì
dài 330 dòng mà làm một việc.

**Chưa kiểm:** chưa dựng lại máy từ `B1…B13` để xác nhận B12 (bản mới) chạy đúng trên Linux thật;
chưa chạy `evals/`; các con số trong hai tệp viết lại cho người mới vẫn là mặc định của skill, chưa
phải số đo trên máy của người đọc.

## 8. Đợt 4 — hồ sơ dự án và hạ quyền, 2026-12-16

Đợt này sửa một lỗi thiết kế có bằng chứng: runbook cũ để B1 chạy `adduser --disabled-password` rồi
`usermod -aG sudo deploy`, tức tạo tài khoản **có quyền sudo nhưng không có cách xác thực** — đúng
tình huống `nang-quyen.md` mục 2 đã đo là "mọi mật khẩu đều sai, đường thoát duy nhất là mật khẩu
root". Mười bước sau đều gọi `sudo`, nên mỗi lần dựng máy đều phải đi qua mật khẩu root, và không có
bước nào hạ quyền sau khi dựng xong. Đợt này cũng thêm bước chẩn đoán dự án, vì B0 chỉ đọc máy.

Đã đổi:

| Tệp | Đổi gì |
|:---|:---|
| `references/ho-so-du-an.md` | **tệp mới.** B0.5: hồ sơ dự án, sáu ranh giới tin cậy, sổ bí mật, kế hoạch quyền, cổng duyệt trước khi ghi |
| `references/quy-trinh.md` | B1 tách thành `B1a` (có mật khẩu) và `B1b` (không mật khẩu), bỏ lệnh mặc định dẫn vào nhánh chết; B8 tạo `/srv/app/incoming`; B9 lấy danh sách bí mật từ sổ bí mật; **B12.5 mới** — hạ quyền và kiểm bằng chính `deploy` |
| `references/nang-quyen.md` | mục 12 mới: ba luật sudoers hẹp cho script phát hành, và vì sao luật không tham số mới là hẹp |
| `scripts/phat-hanh.sh` | thêm chế độ **không tham số**: lấy bản mới nhất trong `/srv/app/incoming`, bắt buộc có `<artifact>.sha256`, dọn gói sau khi phát hành xong |
| `references/phat-hanh.md` | lệnh phát hành và quay lui đổi sang `sudo -n`, kèm lý do |
| `SKILL.md` | định nghĩa "xong" thành sáu thứ; bảng bước thêm B0.5 và B12.5; luật thứ tư; ba từ mới ở bảng từ dùng |
| `references/ban-giao.md` | dòng "phát hành không cần mật khẩu root"; ba hàng bảng cho `/srv/app/incoming`, tệp sudoers, script; phép kiểm 7 |
| `references/van-hanh.md` | `sudo` → `sudo -n` ở việc 4 và 5; một hàng giải thích `-n` bằng lời đời thường |

**Đã kiểm:** `bash -n scripts/phat-hanh.sh` exit 0 sau khi thêm chế độ không tham số (chạy bằng
`C:\Program Files\Git\bin\bash.exe -n`, phải mở quyền sandbox cho đúng lệnh đó vì sandbox chặn tạo
pipe — xem `quy-uoc.md` mục 2). Mọi đường dẫn `references/` được nhắc trong tệp mới đều trỏ tới tệp
có thật.

**Chưa kiểm, phải tự xác nhận trên máy Linux thật:**

- Chế độ **không tham số** của `phat-hanh.sh` **chưa chạy lần nào**: chưa thử phát hành thật từ
  `/srv/app/incoming`, chưa thử nhánh thiếu `<artifact>.sha256`, chưa thử hai gói cùng nằm trong
  thư mục nhận (nó phải chọn gói mới nhất, và đây là chỗ dễ sai nhất).
- Ba luật sudoers ở `nang-quyen.md` mục 12 **chưa dùng trên máy thật**. Phép kiểm bằng
  `sudo -n -l /srv/app/bin/phat-hanh.sh` là hành vi phải thấy tận mắt, không phải suy từ tài liệu:
  sudo khớp lời gọi không tham số theo cách không hiển nhiên, và một bản sudo khác có thể in ra
  khác thứ tự.
- `B12.5` chưa chạy trên máy thật, nên chưa biết `sudo -n -u root true` có luôn trả khác `0` sau khi
  gỡ `NOPASSWD: ALL` trên mọi bản Ubuntu hay không.
- `ho-so-du-an.md` là văn xuôi: mười hai lệnh grep trong mục 1 đã chạy trên một dự án Node/Python,
  chưa chạy trên Go, PHP, hay monorepo nhiều dự án trong một thư mục.
- Chưa chạy lại `evals/` với `SKILL.md` mới; bốn eval `needs_review` vẫn nguyên trạng.

**Rủi ro khi tin vào đợt này:** `B0.5` làm lần dựng máy đầu lâu hơn, vì phải chốt năm bảng với người
dùng trước khi ghi. Thời gian tăng chưa đo. Nếu người dùng bỏ qua cổng duyệt, bước này vẫn để lại
dấu trong tệp phiên (`quyet_dinh=`) — nhưng một bảng chưa duyệt là rủi ro đã biết, không phải rủi ro
đã hết.

**Hai bản skill đang lệch, có chủ ý.** `quy-uoc.md` mục 3 nói sau mỗi đợt sửa phải chép sang bản
global. Đợt này **không chép**, theo quyết định của người dùng ngày 2026-12-16: bản global ở
`~/.dsh/skills/deploy-an-toan/` vẫn là bản 8 tệp từ trước đợt tách tệp (chưa có `quy-trinh.md`,
`nang-quyen.md`, `ho-so-du-an.md`, chưa có B0.5 và B12.5), còn bản trong workspace là 18 tệp và là
bản có hiệu lực.

Hệ quả cụ thể, để người sau không nhầm: dự án khác mở skill này sẽ nhận **luồng cũ**, gồm B1 tạo tài
khoản `--disabled-password` rồi `usermod -aG sudo` — tức đúng cái bẫy mật khẩu root mà đợt này sửa.
Ai muốn hai bản khớp thì phải chép tay, và xoá `references/lo-hong-va-su-co.md` ở bản global trước,
vì tệp đó đã được tách thành `lo-hong.md` và `su-co.md`.
