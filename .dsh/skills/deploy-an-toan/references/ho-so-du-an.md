# Hồ sơ dự án — B0.5

Dùng khi: B0 ở `chan-doan-may.md` đã ra kết luận **không phải** `NGHI_BI_CHIEM`, và **chưa ghi gì**
lên máy chủ.
Trả về: một bản tư vấn kiến trúc để người dùng duyệt, cộng dòng `quyet_dinh=` trong tệp phiên.

`chan-doan-may.md` trả lời "máy này đang có gì". Bước này trả lời "dự án này cần gì". Bốn quyết định
dưới đây đổi cách dựng máy chứ không phải chi tiết của nó, nên phải chốt trước B1:

| Quyết định | Nó đổi bước nào | Chốt muộn thì sao |
|:---|:---|:---|
| bí mật nào tồn tại | B9 ghi gì vào `/etc/app/app.env` | phát hiện thêm bí mật sau khi app đã chạy = sửa file cấu hình trên production |
| mấy tiến trình phải chạy | B12 đặt một unit hay ba | app có worker mà chỉ có một unit thì tác vụ nền chết im lặng |
| khu quản trị chạy riêng process hay chung | B8 (user và thư mục), B11 (vhost thứ hai), B12 (unit thứ hai) | ghép chung rồi mới tách = dựng lại user, thư mục phát hành và luật tường lửa trên máy đang chạy |
| chiều nào phải mở | B3 (ufw) và B11 (proxy) | app gọi API ngoài mà tường lửa chỉ mở vào = lỗi lúc chạy thật |

Bước này **chỉ đọc**. Không cài gói, không tạo user, không tạo thư mục, không sửa tệp trên máy chủ.
Mọi lệnh dưới đây chạy trên **máy bạn**, trong thư mục dự án, không phải trên VPS.

## 1. Đọc dự án trước, hỏi sau

Code tự trả lời được phần lớn. Chỉ hỏi người dùng những gì code không thể biết — và hỏi **một lượt**,
cùng với bản tư vấn, không hỏi lắt nhắt.

| Cần biết | Lệnh đọc | Ra rỗng thì |
|:---|:---|:---|
| runtime và phiên bản | `cat package.json \| head -40`, `cat pyproject.toml`, `cat go.mod`, `cat composer.json` | hỏi; đừng đoán theo đuôi tệp |
| khoá phiên bản | `ls -1 *.lock package-lock.json pnpm-lock.yaml poetry.lock go.sum 2>/dev/null` | ghi "không ghim phiên bản" vào rủi ro |
| engine cơ sở dữ liệu | `grep -rniE 'postgres\|mysql\|mariadb\|sqlite\|mongodb' --include='*.json' --include='*.toml' --include='*.txt' --include='*.yml' --include='*.example' . \| grep -vE 'node_modules\|vendor' \| head -20` | hỏi thẳng: "app lưu dữ liệu ở đâu?" |
| thư viện truy cập DB | `grep -rniE 'psycopg\|pg\b\|mysql2\|sqlite3\|mongodb\|prisma\|sequelize\|sqlalchemy\|gorm' --include='*.json' --include='*.toml' --include='*.txt' . \| head` | như trên |
| migration | `ls -d migrations prisma alembic db/migrate 2>/dev/null` | ghi "không có migration" — schema do người dựng tay |
| tên biến môi trường | `grep -rhoE 'process\.env\.[A-Z][A-Z0-9_]*' --include='*.ts' --include='*.js' . \| sed 's/.*\.//' \| sort -u` | với Python: `grep -rhoE 'os\.(environ\|getenv)[^)]{0,40}' --include='*.py' .` |
| upload của người dùng | `grep -rniE 'multer\|formidable\|busboy\|UploadFile\|request\.files\|Storage::put' --include='*.js' --include='*.ts' --include='*.py' . \| head` | không có upload — nhưng phép kiểm 8 ở `ban-giao.md` vẫn cần một chỗ ghi |
| tiến trình nền, queue | `grep -rniE 'bullmq\|bull\b\|celery\|rq\b\|sidekiq\|worker_threads\|queue' --include='*.json' --include='*.py' --include='*.ts' . \| head` | một tiến trình |
| việc định kỳ | `grep -rniE 'node-cron\|APScheduler\|crontab\|schedule' --include='*.json' --include='*.py' --include='*.js' . \| head`; `ls Procfile crontab* 2>/dev/null` | không có |
| websocket | `grep -rniE 'socket\.io\|new WebSocket\|channels\|ws://' --include='*.js' --include='*.ts' --include='*.py' . \| head` | không có |
| gọi ra ngoài | `grep -rhoE 'https://[a-zA-Z0-9.-]+' --include='*.js' --include='*.ts' --include='*.py' --include='*.example' . \| sort -u \| head -20` | hỏi: "app có gọi dịch vụ nào bên ngoài không?" |
| tệp tĩnh đã build | `ls -d dist build public .next 2>/dev/null` | app tự phục vụ mã |
| khu quản trị hoặc app phụ | `grep -rniE "'/admin\|/quan-tri\|/quan-ly\|/backoffice\|adminRouter\|AdminController" --include='*.js' --include='*.ts' --include='*.py' . \| head`; `ls -d admin backoffice dashboard 2>/dev/null` | không có — một process |

Ba luật khi đọc:

1. **Không tin README.** README mô tả ý định, code mô tả sự thật. Lệch nhau thì ghi vào rủi ro và
   hỏi, đừng chọn bên nào theo cảm giác.
2. **Không tin `.env.example` là đủ.** Nó thường thiếu biến đã thêm sau. Đối chiếu với danh sách
   biến đọc được từ code ở bảng trên; biến nào code đọc mà `.env.example` không có thì phải hỏi.
3. **Không tin "chắc là giống mẫu".** Engine DB, số tiến trình, chiều gọi ra — ba thứ này sai là
   phải dựng lại máy, không phải sửa một dòng.

## 2. Hồ sơ dự án — mười một dòng phải điền

Điền trước, rồi mới vẽ bản tư vấn. Ô nào không suy được từ code thì đánh dấu để hỏi.

| Ô | Ghi gì | Suy từ đâu |
|:---|:---|:---|
| runtime | tên + phiên bản chính xác | tệp khai báo phụ thuộc |
| tiến trình | `1` (web) hay `2` (web + worker) hay `3` (thêm scheduler) | thư viện queue, `Procfile` |
| khu quản trị | không có, tách process riêng, hay chung process với web (không tính vào dòng tiến trình) | grep route quản trị; quyết định ở 3.6 |
| cơ sở dữ liệu | engine + phiên bản + cùng máy hay ngoài | thư viện truy cập DB |
| lưu tệp | không có, hoặc đường dẫn | thư viện upload, biến môi trường |
| chiều ra | danh sách tên miền app gọi | grep URL, hỏi phần còn thiếu |
| xác thực | không có, mật khẩu trong DB, hay dịch vụ ngoài | thư viện auth, biến môi trường |
| dữ liệu cá nhân | có email/số điện thoại/địa chỉ/thanh toán không | schema migration, model |
| cổng nội bộ | một số, và nó phải khớp ba chỗ | `cau-hinh.md` mục 1 |
| tên miền | tên thật | hỏi, không có mặc định |
| đỉnh tải | bao nhiêu người dùng cùng lúc, có tệp lớn không | hỏi, một câu |

Dòng "dữ liệu cá nhân" không phải để làm hồ sơ cho đẹp: nó quyết định bản sao lưu có phải mã hoá
không, và quyết định ghi gì vào `ban-giao.md` mục 6.

## 3. Sáu bảng phải trình cho người dùng

Đây là phần "tư vấn đến người dùng". Sáu bảng, không phải văn xuôi: người dùng duyệt bằng cách đọc
bảng và nói một câu, không phải đọc một bài giải thích.

### 3.1 Sáu ranh giới tin cậy

Mỗi ranh giới là một chỗ dữ liệu đi từ nơi kém tin hơn sang nơi tin hơn. Bảng này là thứ trả lời
câu "bảo mật cái gì", thay vì "cài thêm công cụ gì".

| # | Ranh giới | Ai ở ngoài | Thứ đi qua | Chốt ở đâu | Kiểm bằng gì |
|:--|:---|:---|:---|:---|:---|
| 1 | Internet → nginx | bất kỳ ai | HTTP, HTTPS | `ufw` 22/80/443 + `server_name` | `curl -sI https://<domain>` ra `200`; `curl -sI http://<domain>` ra `301` |
| 2 | nginx → app | máy trong cùng mạng | HTTP nội bộ | app nghe `127.0.0.1:<cổng>`, **không** nghe `0.0.0.0` | `ss -lntH \| grep ':<cổng>'` chỉ thấy `127.0.0.1` |
| 3 | app → cơ sở dữ liệu | — | SQL | role hẹp, DB chỉ nghe localhost | `ss -lntH \| grep -E ':(5432\|3306\|27017)'` không thấy `0.0.0.0` |
| 4 | app → bí mật | mọi user khác trên máy | đọc tệp lúc khởi động | `/etc/app/app.env` `0640 root:app` | `sudo -u app test -r <tệp>` đạt; `sudo -u deploy test -r <tệp>` hỏng |
| 5 | app → dữ liệu người dùng | — | tệp tải lên | `shared/uploads` nằm **ngoài** `current` | phát hành một bản rồi `ls` thấy tệp cũ còn nguyên |
| 6 | app → dịch vụ ngoài | dịch vụ bên thứ ba | HTTPS, SMTP ra ngoài | danh sách tên miền + khoá riêng từng dịch vụ | gọi thử từ máy chủ; log lỗi khi khoá sai |

Ranh giới 6 là ranh giới hay bị bỏ nhất: mọi tài liệu khác trong skill này nói về chiều **vào**.
App gọi API thanh toán mà không ai ghi lại khoá nào, tên miền nào, hỏng thì sao — đó là sự cố không
có dấu vết để lần.

### 3.2 Sổ bí mật

Mỗi dòng là một bí mật. Bốn câu hỏi, và câu nào không trả lời được thì ghi rõ là chưa trả lời được
— đừng để trống, vì ô trống bị đọc là "đã xong".

| Bí mật | Ai được đọc | Đọc lúc nào | Xoay thế nào | Lộ thì sao |
|:---|:---|:---|:---|:---|
| `<TÊN_BIẾN>` | `app` | lúc khởi động | sửa `/etc/app/app.env` rồi `restart` | thu hồi ở đâu, mất bao lâu |
| … | | | | |

Ba câu hỏi phải trả lời được **trước** khi đặt bí mật lên máy:

- **Ai được đọc?** Chỉ `app`, hay cả tài khoản `deploy`? Bí mật cần người xoay thì `deploy` phải
  đọc được, và đó là một quyền phải khai.
- **Đọc lúc nào?** Một lần lúc khởi động khác với đọc ở mỗi request: cái sau nằm trong bộ nhớ suốt
  vòng đời, nên một lệnh in biến môi trường của tiến trình là đủ để lộ.
- **Xoay thế nào?** Không trả lời được nghĩa là bí mật đó sẽ không bao giờ được xoay, kể cả khi
  nghi lộ. Bí mật không xoay được thì phải ghi vào rủi ro đã chấp nhận.

Bí mật **không được** nằm ở: trong repo, trong artifact, trong tham số lệnh, trong log, trong tệp
bàn giao. Bốn chỗ đó là `khong-lam.md` mục 3, không nhắc lại ở đây.

### 3.3 Kế hoạch quyền

Bảng này là thứ sửa đúng chuyện "leo thang bằng mật khẩu root". Nguyên tắc: **root chỉ ở giai đoạn
dựng máy, và phải có bước hạ xuống.**

| Việc | Cần quyền gì | Đường | Kiểm bằng gì |
|:---|:---|:---|:---|
| thêm user, `ufw`, `fail2ban`, `/etc/nginx`, unit systemd, `/etc/app/app.env` | root | chỉ một lần, lúc dựng máy (B1…B12) | `passwd -S deploy`; `sudo -l -U deploy` |
| đẩy bản mới, quay lui | một script cố định | đường 2 hẹp (B12.5, `nang-quyen.md` mục 12) | `sudo -n -l /srv/app/bin/phat-hanh.sh` |
| đặt bản mới vào thư mục nhận | ghi thư mục | nhóm + `setgid` (đường 1) | `test -w /srv/app/incoming` chạy bằng `deploy` |
| xem log, kiểm sức khoẻ, đọc `deploy.log` | không cần gì | user `deploy` | `tail -n 5 /srv/app/deploy.log` không `sudo` |

Câu chốt phải ghi vào bàn giao, nguyên văn: **sau B12.5, phát hành không dùng mật khẩu root; nếu
buộc phải dùng thì đó là lỗi thiết kế phải sửa, không phải chuyện bình thường.**

### 3.4 Nhu cầu hạ tầng

Suy từ hồ sơ ở mục 2, và mỗi dòng dẫn tới một bước cụ thể:

| Phát hiện | Cần thêm gì | Bước |
|:---|:---|:---|
| có queue hoặc worker | một unit systemd thứ hai, cùng user `app` | B12 |
| có việc định kỳ | `timer` của systemd, không phải `crontab` của user | B12 |
| có upload | `shared/uploads` `app:app 0750`, ngoài `current` | B8 |
| app gọi dịch vụ ngoài | mở chiều ra, ghi tên miền vào bàn giao | B3, mục 6 |
| có dữ liệu cá nhân | bản sao lưu phải mã hoá, ghi vào bàn giao mục 6 | mục 6 bàn giao |
| nhiều hơn 1000 người dùng cùng lúc | cân nhắc tách DB ra máy khác — ngoài phạm vi skill này | ghi rủi ro |

### 3.5 Rủi ro đã chấp nhận

Ba dòng đầu chép từ `khong-lam.md` mục 2 kèm cái giá; dòng thứ tư là cái giá của quyết định ở 3.6 —
để người dùng biết mình đang mua gì:

- không dựng tầng phân quyền cho dự án một người (nhóm theo vai trò, ACL, policy tự viết) — cái mất:
  một tài khoản bị lộ là mất cả máy; cái được: không phải bảo trì một hệ thống quyền chỉ có một người dùng;
- không tách tài khoản giữa hai app dùng chung một database — chúng đã tin nhau qua database;
- người giữ khoá SSH sửa được nội dung site (đường 1) — đó là giá của một tài khoản deploy, và không
  có cấu hình nào vừa cho tài khoản đó đẩy mã vừa chặn chính nó;
- khu quản trị dùng chung máy và chung database với app public (3.6) — cái mất: một lỗ hổng leo thang
  quyền ở mức hệ điều hành, hoặc một câu SQL của app public, chạm được dữ liệu của cả hai; cái được:
  không phải vá, sao lưu và canh một con máy thứ hai.

### 3.6 Tách hay ghép: khu quản trị và process thứ hai

Gần như dự án nào cũng có mặt thứ hai: khu quản trị, API nội bộ, hoặc một app quản lý riêng. Câu hỏi
không phải "tách hay ghép" mà là **tách cái gì**. Chốt của skill này: **tách process, dùng chung
máy** — tách theo quyền và tài nguyên, không tách theo máy.

Máy thứ hai là thêm một hệ điều hành phải vá, một chứng chỉ, một job sao lưu, một pipeline, một
alert. Với một người vận hành, cái giá đó thường lớn hơn phần cô lập mà nó mang lại. Process thứ hai
trên cùng máy thì gần như miễn phí: một unit, một cổng nội bộ, một user.

| Dấu hiệu đọc được từ dự án | Quyết định | Vì sao | Bước đổi |
|:---|:---|:---|:---|
| có `/admin`, `/quan-tri`, hoặc một frontend quản trị riêng | process thứ hai, cổng nội bộ riêng, cùng máy | một cú xuất CSV hay một query đếm cả bảng của admin bóp hết worker của app public; tách process là chặn được bằng `MemoryMax=` và `CPUQuota=` | B8, B12 |
| khu quản trị cần luật đăng nhập khác (2FA, phiên ngắn, chặn theo IP) | vhost riêng, `allow`/`deny` trước `proxy_pass` | chạy chung thì policy thành nhánh `if` theo đường dẫn, và nhánh đó rò ở route thêm sau | B11 |
| sửa một bảng của admin không nên bắt app public phát hành lại | hai thư mục phát hành, hai cờ quay lui | chung một bản phát hành thì mọi lần sửa admin đều là một lần deploy của toàn hệ thống | B12, `phat-hanh.md` |
| admin giữ dữ liệu mà app public không được thấy (giấy tờ tuỳ thân, khoá thanh toán, log kiểm toán) | tách máy thật, chỉ mở qua WireGuard — **ngoài phạm vi skill này** | cô lập mạng là thứ duy nhất mua được bằng máy thứ hai | ghi rủi ro, skill không dựng máy thứ hai |
| khu quản trị chỉ nội bộ, vài chục người, chung một pipeline | ghép process được, nhưng vẫn mount router riêng và ghi một dòng `shortcut:` | không có dòng nợ thì vài năm sau không ai nhớ vì sao nó còn chung | ghi vào 3.5 |

Chốt tách rồi thì bốn thứ sau là mức tối thiểu; mỗi dòng có phép kiểm riêng, không dòng nào là "nên
cân nhắc":

| Thứ | Làm thế nào | Kiểm bằng gì |
|:---|:---|:---|
| user hệ điều hành riêng cho mỗi process | `app` và `admin`, không thư mục nào dùng chung | `sudo -u admin test -r /etc/app/app.env` hỏng |
| hai unit systemd, hai cổng nội bộ | cả hai nghe `127.0.0.1`, cổng khác nhau | `ss -lntH \| grep -E ':(3001\|3002)'` thấy hai dòng, cả hai `127.0.0.1` |
| giới hạn tài nguyên cho bên quản trị | `MemoryMax=768M`, `CPUQuota=60%` trong unit | `systemctl show -p MemoryMax admin` |
| hai vhost, cái quản trị chặn trước | `allow` IP hoặc dải WireGuard, rồi `deny all` | `curl -sI https://admin.<tên-miền>` từ IP ngoài ra `403`, từ IP cho phép ra `200` |

Dùng chung: nginx, certbot, Postgres, Redis, script sao lưu, monitoring. Không nhân đôi mấy thứ đó —
đó chính là phần đắt khi tách máy. Phân quyền cơ sở dữ liệu không nằm trong bảng này: `khong-lam.md`
mục 2 đã chốt một tài khoản khi hai app dùng chung một database, và lý do ở đó vẫn đúng — cô lập thật
nằm ở process và user hệ điều hành.

Ba cách tách sai, gặp thường hơn cách tách đúng:

- **Tách package trong monorepo nhưng chạy cùng process.** Ranh giới chỉ là trang trí; không có luật
  lint nào chặn `import` thì sớm muộn khu quản trị cũng gọi thẳng vào module của app public.
- **Đổi đường dẫn thành `/admin` rồi coi là đã tách.** Đường dẫn không phải ranh giới; process và
  quyền của user hệ điều hành mới là.
- **Hai bảng người dùng riêng cho admin và cho khách.** Giờ phải đồng bộ hai chỗ, và một ngày chúng
  lệch nhau. Một bảng, thêm cột vai trò.

## 4. Cổng duyệt

Trình sáu bảng, rồi hỏi **một** câu. Không phải sáu câu, không phải một bài giảng.

```
Bản tư vấn ở trên: <số> ranh giới, <số> bí mật, <số> process, phát hành bằng <đường nào>.
Duyệt thì tôi dựng máy theo đúng bảng này. Có chỗ nào bạn muốn khác không?
```

Người dùng duyệt thì ghi vào tệp phiên, một dòng, đúng tám khoá:

```
quyet_dinh=tien-trinh=2; quan-tri=tach; db=postgresql-16; upload=/srv/app/shared/uploads; ranh-gioi=6; bi-mat=4; quyen=duong-2; nhip-do=cao
```

Chưa có dòng đó thì **không** sang B1. Sửa bảng theo ý người dùng rồi ghi lại — bảng đã duyệt là
bản đang có hiệu lực, `ho-so-du-an.md` không phải.

**Kiểm:** sáu bảng không còn ô trống nào (ô không áp dụng ghi "không có"); mỗi bí mật có đủ bốn câu;
kế hoạch quyền có đúng một dòng nêu bước hạ quyền; dòng `quyet_dinh=` có đủ tám khoá.

**Hỏng:** người dùng không muốn duyệt bảng mà muốn "cứ làm đi" — ghi một dòng "chưa duyệt, dựng theo
mặc định của skill" vào tệp phiên, rồi vẫn dựng. Đừng bỏ bước này mà không nói; bảng chưa duyệt là
rủi ro đã biết, không phải rủi ro đã giấu.

## 5. Sáu chỗ hay sai

| Sai | Dấu hiệu | Sửa |
|:---|:---|:---|
| đoán engine DB theo tên dự án | không có bằng chứng trong tệp khai báo | grep thư viện; không ra thì hỏi |
| coi `package.json` là đủ | có `Procfile`, `docker-compose.yml` nói khác | đọc cả ba, lệch nhau thì hỏi |
| bỏ qua upload vì "app nhỏ" | phép kiểm 8 ở `ban-giao.md` không có chỗ nào để kiểm | luôn có một thư mục ghi, kể cả khi chỉ để log |
| coi mọi biến môi trường là bí mật | sổ bí mật phình lên, không ai xoay được cái nào | bí mật là thứ lộ ra thì phải đổi; `PORT`, `NODE_ENV` không phải bí mật |
| coi `/admin` là đã tách | khu quản trị và app public chạy cùng process, cùng user, cùng cổng | tách process và user hệ điều hành; đường dẫn không phải ranh giới (3.6) |
| chốt xong rồi vẫn đổi kiến trúc ở B9 | bí mật mới xuất hiện không có trong sổ | quay lại bảng 3.2, cập nhật, ghi lại `quyet_dinh=` |

## 6. Nó nuôi bước nào

| Sản phẩm của bước này | Bước dùng nó |
|:---|:---|
| danh sách bí mật (3.2) | B9 — quyết định ghi gì vào `/etc/app/app.env` và quyền `0640 root:app` |
| số tiến trình (3.4) | B12 — một unit hay hai, và `User=app` cho cả hai |
| thư mục ghi (3.4) | B8 — `install -d` cho `shared/uploads`, `var/lib/app` |
| chiều ra (3.1 ranh giới 6) | B3 — luật `ufw`, và bàn giao mục 6 |
| kế hoạch quyền (3.3) | B1 (chọn nhánh tài khoản) và B12.5 (hạ quyền) |
| dữ liệu cá nhân (mục 2) | bàn giao mục 6 — bản sao lưu có mã hoá hay không |
| quyết định tách hay ghép (3.6) | B8 (user và thư mục), B11 (vhost thứ hai), B12 (unit thứ hai) |

## 7. Bước này không làm gì

- Không chạy lệnh nào trên máy chủ. Nếu đã lỡ `ssh` sang rồi mới nhớ ra bước này: quay về máy bạn,
  làm xong, rồi mới sang.
- Không sửa code dự án. Phát hiện app ghi upload vào trong thư mục mã là một **phát hiện**, ghi vào
  bảng 3.4 và nói với người dùng; sửa code là việc khác, có yêu cầu riêng.
- Không thay `chan-doan-may.sh`. B0 đọc máy, bước này đọc dự án; chạy thiếu bước nào cũng ra một
  quyết định sai kiểu của bước đó.
