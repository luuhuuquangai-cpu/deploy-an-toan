# G1 — khám VPS

Dùng khi: đã có phiên SSH (G0) và **chưa ghi gì** lên máy.
Trả về: `reports/<host>/BAO-CAO-VPS.md`, một dòng `g1=` trong tệp trạng thái, và một kết luận
trong năm kết luận.

Câu hỏi cổng này trả lời, đúng ba phần: **máy này đang là gì**, **nó có đủ chuẩn cho sản phẩm
này không**, **nếu chưa thì đi đường nào**. Không có phần thứ tư kiểu "một số lưu ý chung".

## 1. Chạy

```
scp scripts/kham-vps.sh <user>@<host>:/tmp/
ssh -t <user>@<host> 'sudo bash /tmp/kham-vps.sh --lop <L0..L4> [--ten-mien <tên-miền>]'
```

`--lop` là lớp sản phẩm, suy từ hồ sơ dự án (G2, mục 2 của `04-soat-repo.md`). Không truyền thì
script dùng `L2` và in một dòng cảnh báo — máy đánh giá theo lớp sai thì ngưỡng sai, và kết luận
sai theo.

Script **chỉ đọc**: không cài gói, không tạo thư mục, không sửa tệp, không khởi động lại gì. Nó
không giả định `/srv/app` hay service `app` tồn tại. Thời gian chạy: 20–60 giây, phần lớn là
`sshd -T` và `apt-get -s`.

Mã thoát mang kết luận, nên dùng được trong `if`:

| Mã | Kết luận |
|:---|:---|
| `0` | `DU_TIEU_CHUAN` |
| `10` | `DAT_CO_DIEU_KIEN` |
| `20` | `CHUA_DU` |
| `30` | `KHONG_DU` |
| `40` | `NGHI_BI_CHIEM` |
| `5` | `MAY_TRANG` |
| `2` | script lỗi, chưa có kết luận — đọc dòng `[khamVps.*] LỖI` |

Mã `2` không phải kết luận, và không được ghi thành kết luận. Máy không đọc được thì chưa biết,
và chưa biết thì không deploy.

## 2. Mười nhóm, và mỗi nhóm cho điểm thế nào

Mỗi nhóm 0/1/2. Tổng 20. Điểm 0 nghĩa là nhóm đó **không đạt hoặc không xác định được** — hai thứ
này cùng một điểm, vì "không biết" không phải "an toàn".

### Nhóm 1 — nhận dạng và vòng đời (2 điểm)

Đọc: `/etc/os-release`, `uname -r`, `uname -m`, `systemd-detect-virt`, `uptime`, ngày cài đặt ảnh.

- **2**: bản phân phối còn hỗ trợ bảo mật ≥ 6 tháng tính từ hôm nay, kiến trúc `x86_64`/`aarch64`,
  ảo hoá nhận diện được.
- **1**: còn hỗ trợ nhưng < 6 tháng, hoặc không nhận diện được ảo hoá.
- **0**: hết hỗ trợ (EOL), hoặc kiến trúc lạ.

EOL là **chặn cứng**, không phải điểm trừ: OS hết hỗ trợ nghĩa là lỗ hổng mới không có bản vá, và
mọi bước sau đều đang đứng trên nền không vá được. Bảng hết hỗ trợ ở `02-tieu-chuan.md` mục 4.

### Nhóm 2 — tài nguyên so với lớp sản phẩm (2 điểm)

Đọc: `nproc`, `free -m`, `df -P /`, `df -Pi /`, `swapon --show`, `/proc/loadavg`, `/proc/meminfo`
(`MemAvailable`).

- **2**: mọi ngưỡng của lớp đạt, đĩa trống ≥ 2× nhu cầu 12 tháng, RAM còn trống ≥ 30%.
- **1**: đạt ngưỡng tối thiểu nhưng không có headroom.
- **0**: dưới ngưỡng tối thiểu, hoặc đĩa trống < 20% / < 5 GB, hoặc inode > 90%.

Đĩa là chặn cứng vì nó không báo trước: đầy đĩa thì database ghi hỏng trang, và hỏng trang không
phải lỗi bắt được bằng cách đọc log. Công thức tính nhu cầu: `02-tieu-chuan.md` mục 3.

### Nhóm 3 — đường vào (2 điểm)

Đọc: `sshd -T` (`permitrootlogin`, `passwordauthentication`, `kbdinteractiveauthentication`,
`allowusers`, `maxauthtries`), `awk -F: '$3==0' /etc/passwd`, thành viên `sudo`/`adm`/`wheel`,
`authorized_keys` của từng user có shell (số khoá, dấu vân tay, ngày sửa), `passwd -S -a`.

- **2**: root không đăng nhập được, mật khẩu tắt, ≤ 2 user có khoá và cả hai nhận diện được, không
  có uid 0 thứ hai.
- **1**: mật khẩu còn bật nhưng khoá đã có, hoặc có user có shell không dùng.
- **0**: root đăng nhập bằng mật khẩu được, **hoặc** có khoá không ai nhận, **hoặc** có uid 0 lạ.

Một khoá trong `authorized_keys` mà không ai nhận là chặn cứng dù mọi thứ khác đẹp: đó là cửa hậu
đang mở, và việc thêm khoá của bạn chỉ là thêm một cửa nữa.

### Nhóm 4 — bề mặt mạng (2 điểm)

Đọc: `ss -lntu`, `ufw status verbose` (hoặc `nft list ruleset`, `iptables -S`), `docker ps` +
`docker port` nếu có Docker, cổng nghe trên `0.0.0.0`/`::`.

- **2**: tường lửa bật, mặc định chặn vào; chỉ 22 (và 80/443) công khai; mọi thứ khác nghe
  `127.0.0.1`.
- **1**: tường lửa bật nhưng có cổng thừa, hoặc app đang nghe `0.0.0.0` trong khi sẽ đứng sau
  proxy.
- **0**: không có tường lửa, hoặc database/cache nghe ra ngoài.

Cổng ra ngoài cũng phải mở đúng: app gọi API thanh toán mà `ufw` chặn chiều ra thì lỗi xuất hiện
sau khi deploy, không phải lúc deploy.

### Nhóm 5 — vá lỗi (2 điểm)

Đọc: `apt-get -s dist-upgrade` (đếm `^Inst`, đếm dòng có `security`), `apt-mark showhold`,
`/var/run/reboot-required`, `systemctl is-enabled unattended-upgrades`.

- **2**: `unattended-upgrades` bật, 0 gói bảo mật đang chờ, không có cờ cần khởi động lại.
- **1**: còn gói chờ nhưng cập nhật tự động đã bật.
- **0**: cập nhật tự động tắt, hoặc kernel đang chạy cũ hơn kernel đã cài quá 30 ngày.

Kernel mới mà chưa khởi động lại là lỗ hổng đã vá trên đĩa và chưa vá trong bộ nhớ. Đây là lý do
`/var/run/reboot-required` là một phép kiểm riêng, không phải một dòng trong danh sách gói.

### Nhóm 6 — dịch vụ dữ liệu (2 điểm)

Đọc: unit `postgresql`/`mysql`/`mariadb`/`redis-server`/`mongod`, `ss` cho 5432/3306/6379/27017,
`listen_addresses` (Postgres), `bind-address` (MySQL), `requirepass` (Redis), `security.authorization`
(Mongo), và cổng quản trị (8080 phpMyAdmin, 5050 pgAdmin, 15672 RabbitMQ, 9200 Elasticsearch).

- **2**: không có dịch vụ nào, **hoặc** tất cả nghe localhost và có xác thực.
- **1**: nghe localhost nhưng cấu hình mặc định (không mật khẩu Redis, `trust` trong `pg_hba`).
- **0**: bất kỳ dịch vụ nào nghe ra ngoài, hoặc không xác thực.

Database nghe ra ngoài là chặn cứng cho tới khi đóng và xoay mật khẩu. Nó không chỉ là "một cổng
thừa": dữ liệu người dùng nằm sau cổng đó, và máy quét toàn cầu tìm 5432/6379 trong vài giờ.

### Nhóm 7 — dấu hiệu bị chiếm (2 điểm)

Đọc, theo đúng thứ tự này:

| Dấu hiệu | Lệnh | Vì sao |
|:---|:---|:---|
| tiến trình có `exe` đã bị xoá | `ls -l /proc/*/exe 2>/dev/null \| grep deleted` | chạy rồi xoá tệp để không ai thấy trên đĩa |
| tiến trình chạy từ `/tmp`, `/dev/shm`, `/var/tmp` | `readlink /proc/*/exe` | thư mục ai cũng ghi được |
| uid 0 thứ hai | `awk -F: '$3==0' /etc/passwd` | cửa sau kinh điển |
| setuid trong thư mục tạm | `find /tmp /dev/shm /var/tmp -perm -4000` | leo thang quyền |
| `ld.so.preload` có nội dung | `cat /etc/ld.so.preload` | chèn thư viện vào mọi tiến trình |
| unit systemd chạy từ thư mục tạm | `grep -r 'ExecStart=.*/tmp/' /etc/systemd/system` | tồn tại qua reboot |
| cron lạ | `crontab -l` mọi user, `/etc/cron.d`, `systemctl list-timers` | chỗ cài lại sau khi bị chiếm |
| `authorized_keys` sửa gần đây | `stat` từng tệp | khoá thêm sau khi bạn rời máy |

- **2**: không có dòng nào.
- **1**: có dòng nhưng giải thích được bằng việc bạn vừa làm (khoá bạn vừa thêm, gói bạn vừa cài).
- **0**: có dòng không giải thích được → `NGHI_BI_CHIEM`.

Nhóm này không chấm theo số lượng mà theo khả năng giải thích. Một dòng lạ là đủ để dừng: máy bị
chiếm ở mức root thì không sửa sạch được, và dựng lại máy rẻ hơn điều tra.

### Nhóm 8 — nhật ký, đồng hồ (2 điểm)

Đọc: `journalctl --disk-usage`, `Storage=` trong `/etc/systemd/journald.conf`, `timedatectl`
(`NTPSynchronized`), dung lượng `/var/log`, có `logrotate` hay không.

- **2**: NTP đồng bộ, journal giữ được qua reboot (`Storage=persistent` hoặc `auto` trên máy có
  `/var/log/journal`), logrotate có.
- **1**: NTP đồng bộ, journal mất sau reboot.
- **0**: đồng hồ lệch > 60 giây.

Đồng hồ lệch làm hỏng ba thứ cùng lúc: chứng chỉ TLS, so sánh thời hạn token, và thứ tự log để
điều tra. Nó cũng là dấu hiệu của máy vừa bị đổi cấu hình.

### Nhóm 9 — sao lưu và phục hồi (2 điểm)

Đọc: `systemctl list-timers` và `crontab` tìm `restic`/`borg`/`rclone`/`pg_dump`/`mysqldump`, có
thư mục sao lưu cục bộ, và hỏi người dùng về snapshot của nhà cung cấp.

- **2**: có job sao lưu, bản sao nằm **ngoài máy**, **và** người dùng xác nhận đã thử khôi phục.
- **1**: có job, chưa rõ ngoài máy hay chưa, chưa thử khôi phục.
- **0**: không có gì.

Chưa thử khôi phục thì chưa có sao lưu, chỉ có tệp. Con số duy nhất đáng tin là thời gian khôi phục
đã đo được một lần.

### Nhóm 10 — nền cho TLS và tên miền (2 điểm)

Đọc: 80/443 có trống không, `certbot` có chưa, IP công khai (`curl -m 3 https://api.ipify.org`),
`hostname -f`, và nếu có `--ten-mien` thì `dig +short A <tên-miền>`.

- **2**: 80/443 trống, `certbot` cài được, `A` record trỏ đúng IP này, DNS phân giải được.
- **1**: hai trong ba.
- **0**: 80/443 bị dịch vụ lạ giữ, hoặc tên miền chưa trỏ về máy.

## 3. Kết luận

```
DU_TIEU_CHUAN       điểm ≥ 18, không nhóm nào 0, không chặn cứng
DAT_CO_DIEU_KIEN    14 ≤ điểm ≤ 17, không nhóm 3/4/5/6 nào 0
CHUA_DU             điểm < 14, hoặc có nhóm 3/4/5/6 bằng 0
KHONG_DU            chặn cứng (danh sách dưới)
NGHI_BI_CHIEM       nhóm 7 bằng 0
MAY_TRANG           máy mới dựng, chặn cứng chỉ là thứ máy mới chưa có (mục 4)
```

Chặn cứng — điểm số không cứu được, gặp là `KHONG_DU`:

1. OS hết hỗ trợ bảo mật.
2. Đĩa trống < 5 GB, hoặc < 20%, hoặc inode > 90%.
3. RAM dưới ngưỡng tối thiểu của lớp sản phẩm.
4. uid 0 lạ, hoặc khoá trong `authorized_keys` không ai nhận.
5. Không có đường vào dự phòng (console/nhà cung cấp) **và** chỉ có một cách đăng nhập.
6. Máy dùng chung với app của người khác mà không cô lập được.
7. Database/cache đang nghe ra internet.

`KHONG_DU` không phải "không làm gì": nó là "không deploy lên máy này ở trạng thái này", và
`03-lua-chon.md` là chỗ đưa ra các hướng sửa nó để người dùng chọn.

## 4. Máy trắng — máy mới dựng

Máy trắng là máy vừa tạo từ ảnh của nhà cung cấp, chưa có gì của bạn. Nó **không** hỏng, và nó
thường bị chấm thấp: nhóm 3/4/5/9 bằng 0 vì chưa có tường lửa, chưa bật cập nhật tự động, chưa có
sao lưu. Điểm thật của một máy trắng lành: 6–10/20.

Dấu hiệu (script in ra ở mục `may trang: dau hieu`, tất cả phải cùng đúng):

| Dấu hiệu | Đọc bằng gì |
|:---|:---|
| không có `/srv/app`, không có `/etc/app/app.env` | `[[ -d ]]`, `[[ -e ]]` |
| không dịch vụ nào đang chạy ngoài `sshd` | `systemctl is-active` cho nginx, apache2, caddy, docker, postgresql, mysql, mariadb, redis-server, mongod |
| `/var/www` trống hoặc chỉ có `html` | `find -mindepth 1 ! -name html` |
| uptime ≤ 7 ngày | `/proc/uptime` |
| chỉ tài khoản mặc định (`root`, `ubuntu`, `debian`, `admin`, `ec2-user`, …) | `/etc/passwd`, uid ≥ 1000 |

Kết luận `MAY_TRANG` (mã thoát `5`) chỉ ra khi **mọi** chặn cứng đều nằm trong hai thứ một máy mới
chưa có: `root dang nhap duoc bang mat khau`, `khong co tuong lua`. Chặn cứng khác — OS hết hỗ trợ,
RAM/đĩa dưới ngưỡng, uid 0 lạ, database nghe ra ngoài, không đọc được `sshd -T` — vẫn là `KHONG_DU`,
và máy trắng không xoá được mấy lỗi đó. Nhóm 7 bằng 0 thì là `NGHI_BI_CHIEM`, không phải `MAY_TRANG`:
máy mới không có cửa hậu nào.

`MAY_TRANG` **không** cho phép chạy `T1` ngay. Nó cho phép bỏ bảng năm hướng `A…E` và thay bằng
**một thông báo + một câu xác nhận**: máy sẽ đổi những gì, cái gì không lùi được, đường lui ở đâu.
Danh sách thay đổi, mẫu thông báo và câu hỏi: `09-thay-doi-tren-may.md`. Ghi `may_trang=xac-nhan`
vào tệp trạng thái rồi mới sang `T1`.

## 5. Báo cáo

Ghi `reports/<host>/BAO-CAO-VPS.md`, đúng sáu mục, không thêm:

```markdown
# Khám VPS <host> — <ngày>

Kết luận: <DU_TIEU_CHUAN|DAT_CO_DIEU_KIEN|CHUA_DU|KHONG_DU|NGHI_BI_CHIEM|MAY_TRANG> — <điểm>/20
Lớp sản phẩm: <L0..L4> — <lý do chọn lớp>

## 1. Điểm theo nhóm
| # | Nhóm | Điểm | Bằng chứng |
|:--|:---|:---|:---|

## 2. Chặn cứng
<danh sách, hoặc "không có">

## 3. Việc phải sửa
| Việc | Vì sao | Thời gian | Kiểm bằng gì |
|:---|:---|:---|:---|

## 4. Các lựa chọn cho người dùng
| Hướng | Sửa được gì | Thời gian | Mất gì | Không sửa được gì |
|:---|:---|:---|:---|:---|
| A dựng lại | | | | |
| B gia cố | | | | |
| C nâng máy | | | | |
| D tách dữ liệu | | | | |
| E PaaS | | | | |

Hợp nhất: <hướng> — <một lý do lấy từ bằng chứng G1>. Chi tiết: 03-lua-chon.md.

Kết luận `MAY_TRANG` thì mục 4 không phải bảng năm hướng: thay bằng bảng "Thay đổi sẽ thực hiện"
(mười một việc, cột Hoàn tác) chép từ `09-thay-doi-tren-may.md` mục 3, và một dòng `may_trang=` sau
khi người dùng trả lời.

## 5. Chưa xác định được
<những gì script không đọc được: snapshot, console, chủ sở hữu máy, lịch sử máy>

## 6. Bằng chứng thô
<đường dẫn tới đầu ra script>
```

Mục 5 không được để trống và không được ghi "không có" khi thật ra là chưa biết. Ba thứ luôn chưa
biết sau khi chạy script: máy có snapshot hay không, nhà cung cấp có console hay không, và ai đã
dùng máy này trước bạn. Cả ba đều phải hỏi người dùng và ghi lại câu trả lời.

## 6. Sáu chỗ hay sai

| Sai | Dấu hiệu | Sửa |
|:---|:---|:---|
| chấm điểm theo cảm giác "máy nhìn sạch" | bảng điểm không có bằng chứng từng dòng | mỗi điểm phải chỉ được dòng đầu ra script |
| coi "không đọc được" là "không sao" | nhóm 7 ghi 2 điểm dù `ss` thiếu quyền | không đọc được = 0 điểm |
| bỏ nhóm 9 vì "nhà cung cấp lo" | không có dòng nào về sao lưu | hỏi, và ghi câu trả lời vào mục 5 |
| đánh giá bằng lớp sản phẩm đoán | `--lop` lấy mặc định L2 | suy lớp từ repo, ghi lý do |
| chạy script rồi sửa máy luôn | có `apt install` trong cùng phiên | G1 chỉ đọc; sửa là `T1…T10`, sau khi người dùng nói `huong=` |
| tin kết quả cũ 3 tuần | `g1=` trong tệp trạng thái cũ | quá 7 ngày thì khám lại |
