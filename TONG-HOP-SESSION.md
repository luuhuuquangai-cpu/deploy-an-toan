# Tổng hợp session — workspace `server deploy`

Tổng hợp lúc 2026-12-15 14:34 (Asia/Saigon). Nguồn: 7 phiên trong
`~/.dsh/sessions/--C-Users-rtx1650-Desktop-server~0020deploy--/`, đọc từ `session.v4.jsonl.zstd`
bằng zstd. Số liệu dưới đây đọc từ log, không phải từ trí nhớ phiên.

## Bảng tổng

| # | Phiên | Giờ mở (local) | Tiêu đề | Việc chính | Xong |
|:--|:---|:---|:---|:---|:---|
| 1 | `a592658a` | 13/12 11:49 → 23:31 | Triển khai web server an toàn | Viết skill `deploy-an-toan` từ số 0, kiểm bằng container thật, chấm bằng SkillEvaluator | Có |
| 2 | `ab121ff8` | 13/12 23:42 | Thêm skill vào skill global | Chép skill sang `~/.dsh/skills/`, so hash | Có |
| 3 | `648657b8` | 14/12 15:43 | Giải trình quy trình agent và mật khẩu root | Audit phiên deploy thật, xoá `_tools/vps.py`, đổi `deploy` → `deploy.ai`, cấp quyền ghi 3 domain | Có |
| 4 | `17998c6c` | 14/12 16:20 | Giải thích lỗi quyền root | Giải thích `/etc` vs `/var/lib`, nâng skill lên 2 tầng bàn giao + B0 chẩn đoán + luồng khoá | Có |
| 5 | `ab85fe7c` | 14/12 18:23 → 15/12 14:09 | uniqlo.example.com lỗi truy cập | Tự khoá SSH ngoài, phá vòng bằng console, cấp lại đường vào bằng root | Một phần |
| 6 | `38e31bc1` | 15/12 14:20 | Kiểm tra bảo mật đăng nhập VPS | Audit từ ngoài `example.com`, 8 script dò, kết luận về lớp admin | Có |
| 7 | `e33725c2` | 15/12 14:33 | Tổng hợp session và kiến thức deploy | Chính phiên này | — |

Repo hiện có **8 commit**, cây làm việc sạch. Bản skill trong workspace và bản global
(`~/.dsh/skills/deploy-an-toan/`) **khớp từng byte**: `SKILL.md` 47.869 byte cả hai bên, không tệp
nào lệch.

---

## 1. `a592658a` — dựng skill từ số 0 (13/12, 65 lượt, 231 lệnh shell)

Yêu cầu mở đầu: *"tạo skill chuyên về tổ chức deploy sản phẩm web server an toàn và đúng quy trình
bảo mật tránh các lỗi có thể bị can thiệp từ bên ngoài"*.

Đã tạo 7 tệp rồi **chạy thử thật trong container Ubuntu 24.04** — 103 phép kiểm qua 7 lượt, lượt
cuối 22/22. Việc chạy thử bắt được 12 lỗi thật, đáng kể nhất:

- `certbot --nginx` chạy **trước** khi có server block → luôn `unauthorized`. Đổi sang: nginx cổng
  80 trước → kiểm ACME bằng `curl` → `certbot --webroot` → TLS cuối.
- `cmd | grep -q` dưới `set -o pipefail` trả 141 (SIGPIPE) dù đã khớp → máy có luật chặn vẫn bị báo
  "không có luật". Sửa cả 3 chỗ.
- `read -r ten` trong `don_ban_cu` ghi đè biến của hàm gọi (bash dynamic scoping) → nhật ký mất tên
  bản.
- Bản mới trượt sức khoẻ, quay lui xong vẫn in "Xong" → báo thành công cho bản vừa bị bỏ.
- Tên bản chỉ tới giây → hai lần phát hành sát nhau đụng tên; thêm mili giây.
- TLS 1.1 trong bản nháp là **dương tính giả**: OpenSSL 3 phía client từ chối nên tưởng server đã tắt.
- `ssl_stapling` vô dụng (Let's Encrypt bỏ OCSP) → bỏ khỏi template.

Sau đó thêm cổng hỏi bằng thẻ: bản đầu **4 câu** (kèm ô mật khẩu), bắn thử lên giao diện và lộ hai
lỗi thật — nhãn `root@<ip>` bấm vào trả về đúng chuỗi mẫu, và mật khẩu vẫn được gửi dù đã chọn khoá.
Sửa thành **3 câu, câu địa chỉ VPS không có `options`**. Kèm `scripts/kiem-tra-dau-vao.sh`, thử 22
trường hợp.

Chấm bằng SkillEvaluator 1.4.0 (NVIDIA), ba tier:

| Tier | Kết quả |
|:---|:---|
| Tier 1 | 11/11, chất lượng 78.5 (C) → **81.0/100 (B)** |
| Tier 2 | Đạt — 69 chunk, 1 cụm trùng 0.878, verdict `INTENTIONAL_DETAIL` |
| Tier 3 | Không trọn vẹn — lần đầu có skill 0.90 / không skill 0.75; các lần sau timeout |

Tier 3 tìm ra lỗi thật: agent **không tự nạp skill** ở 3/5 ca tiếng Anh vì `description` chủ yếu
tiếng Việt và bị cắt ở 500 ký tự trong catalog. Đã viết lại description bằng tiếng Anh, đưa
`deploy`, `production`, `health check`, `rollback`, `nginx` lên đầu.

**Sự cố trong phiên:** một lệnh PowerShell cắt chuỗi sai **ghi rỗng `SKILL.md`**. Bản trong git còn
nguyên nên khôi phục bằng `git checkout`, xác nhận đủ byte, làm lại thay đổi.

Commit: `68c8add` → `9185aae` → `217f266` → `6c70817` → `4b6d67a`.

## 2. `ab121ff8` — đưa skill lên cấp global (13/12, 8 lượt)

Chép `SKILL.md`, `references/` (5 tệp), `scripts/` (4 tệp), `templates/` (3 tệp),
`evals/evals.json` sang `~/.dsh/skills/deploy-an-toan/`. Đối chiếu hash: 14/14 khớp. Bỏ
`evals/results/` (3,36 MB / 250 tệp) vì đó là kết quả chạy, không phải nội dung skill.

Điểm cần nhớ: skill cấp dự án (`.dsh/skills/`, hạng 100) gắn với **thư mục làm việc**, không gắn
với máy. Mở phiên ở `Desktop` thì `deploy-an-toan` biến mất khỏi danh sách dù tệp còn nguyên.

## 3. `648657b8` — audit một lần deploy thật (14/12, 29 lượt, 66 lệnh shell)

Mở đầu bằng việc đọc lại phiên `6f0f8c06` (workspace `Desktop\cv`) để giải trình: *có dùng skill
không, đúng quy trình không, tại sao nó có mật khẩu root trong file `.py`, tại sao tự cấp quyền*.

Kết luận:

- Có dùng 2 skill (`4s`, `deploy-an-toan`), nhưng **lệch cổng `HOI`**: nạp skill ở step 5, tức sau
  khi đã chạy 4 lệnh. Lý do nó tự ghi trong reasoning: workspace đã có sẵn địa chỉ VPS và README.
- "Tự động cấp quyền" là **không tự động**: 2 lần approval do người dùng bấm, rồi chính người dùng
  gõ `/permission danger-full-access` — preset đó định nghĩa sẵn `approval: never`.
- Mật khẩu root **không phải nó tạo ra**, nằm sẵn trong `_tools/vps.py` từ 8/12.

Rồi trả lời câu hỏi cốt lõi, hai lần, vì lần đầu giải thích lằng nhằng và bị gọi đúng: **khoá SSH và
`sudo`/`su` là hai tầng khác nhau**. Khoá chỉ nói chuyện với `sshd` và chỉ mở cửa `deploy`. Từ
`deploy` lên `root` đi qua PAM → `/etc/shadow`, khoá SSH không có giá trị ở đó. Thêm nữa `deploy`
được tạo bằng `adduser --disabled-password`, nên `sudo` không có mật khẩu nào để so.

Đã xoá `_tools/vps.py` (kiểm trước: đường dẫn tuyệt đối đúng, `git log --all` rỗng → chưa từng vào
git, không chỗ nào phụ thuộc).

Ba việc người dùng giao tiếp theo:

1. **Đổi tên `deploy` → `deploy.ai`.** `usermod -l` từ chối vì tài khoản đang có tiến trình
   (`user deploy is currently used by process 2485601`). Sửa trực tiếp `/etc/passwd`, `/etc/shadow`,
   `/etc/group`, `/etc/gshadow`, `/etc/subuid`, `/etc/subgid`, `/etc/sudoers.d/90-deploy-audit` —
   ghi tệp tạm rồi `os.replace`, giữ mode và chủ; `visudo -c` ra `parsed OK` cả ba tệp. Sao lưu ở
   `/root/rename-backup-20261214-171123/`.
2. **Quyền ghi/xoá trên 3 domain:** thêm `deploy.ai` vào nhóm sở hữu, `chgrp`, `chmod -R g+rwX`,
   `setgid` cho mọi thư mục. `/opt/uq-nodeflow` từ `root:root` + `dist` **777** → `root:uqnodeflow`
   `2775`; `/opt/markit-studio` → `2775`, `data` `2770`; `/opt/uniqlo-web` → `2775`. Kiểm bằng chính
   `deploy.ai`: tạo/xoá tệp và thư mục ở cả ba cây đều OK, ba dịch vụ `active`, nodeflow 200,
   uniqlo `/healthz` 200, tool 401 (Basic auth riêng của MarkIt).
3. **Thêm mục 2.4 vào SKILL.md**: bản đồ hệ thống 5 dòng phải vẽ trước mọi đề xuất, bốn phần bắt
   buộc của một đề xuất (đang có gì / đổi cái gì / ai chịu ảnh hưởng / quay lui thế nào), bảng dịch
   22 từ cho người mới.

## 4. `17998c6c` — vì sao `/etc` là chỗ tắc (14/12, 22 lượt)

Mở đầu: ba việc `/etc/uniqlo-auth`, unit cổng 3082, sửa `uniqlo.conf` "chưa làm được" — hỏi vì sao.

Trả lời đúng tầng: cả ba đều **tạo mới** trong `/etc` (`root:root 0755`), mà tạo file cần bit `w`
**và** `x` trên thư mục cha; nhóm `sudo` không cấp quyền ghi trực tiếp, chỉ cho phép *gọi* `sudo`.
Thêm: `systemctl daemon-reload` đi qua D-Bus nên kể cả đã đặt được file vẫn hỏng ở bước sau với
`Interactive authentication required`. Và nhầm gốc phải sửa: **cơ sở dữ liệu không nằm ở `/etc`** —
`/etc` chứa cấu hình, dữ liệu thật ở `/var/lib`.

Bốn đợt nâng cấp skill, mỗi đợt một commit:

| Commit | Nội dung |
|:---|:---|
| `e345cd1` | Bàn giao 2 tầng (`BAN-GIAO.md` ghi 2 chỗ), `he-thong.md`, `van-hanh.md`, tệp phiên có `buoc_da_xong`/`bang_chung`/`quyet_dinh`, runbook `B1…B13` có nhãn `agent`/`root`/`bạn` |
| `3e18a63` | Luồng 5 cổng: HỎI → DÒ KHOÁ → KẾT NỐI (A/B/C/D) → PHÂN LOẠI → **B0 chẩn đoán**; bỏ ô mật khẩu khỏi thẻ; thêm `chan-doan-may.sh` (256 dòng) |
| `8682066` | `he-thong.md` mục 2 thành 6 mục con về tài khoản, nhóm, ranh giới tin cậy, và 6 thứ không đáng làm ở quy mô một người |
| (đồng bộ) | Chép sang bản global: 19 tệp mỗi bên, so SHA256 từng tệp, không lệch |

Điểm đáng nhớ nhất trong phiên này: **B0 chạy trước mọi thứ ghi**. Luồng cũ đặt `/etc/app/app.env`
(mật khẩu DB + khoá ký) ở bước 9 trên một máy chưa ai kiểm — đó là lỗ hổng thật, không phải lý
thuyết.

## 5. `ab85fe7c` — tự khoá mình ngoài SSH (14/12 → 15/12, 26 lượt)

Trạng thái đo được, không đoán:

```
HTTP/1.1 401 Unauthorized
WWW-Authenticate: Basic realm="Uniqlo Tai lieu"

deploy@203.0.113.10 bằng id_ed25519 → Permission denied (publickey)
root@203.0.113.10   bằng id_ed25519 → Permission denied (publickey)
root + mật khẩu trong vps.py:19      → BadAuthenticationType: allowed types: ['publickey']
```

Nghĩa là: bước B2 của phiên siết bảo mật trước đã tắt `PasswordAuthentication`, nhưng khoá công
khai của người dùng **chưa từng được cài** vào `authorized_keys`. Vòng luẩn quẩn: cần quyền vào máy
để cấp quyền vào máy.

Đường phá vòng duy nhất: **console của nhà cung cấp** (dncloud → noVNC), không đi qua SSH. Sau đó là
một chuỗi bài học về noVNC:

- noVNC chỉ nhận phím sau khi khung vẽ được focus — bấm một lần vào giữa vùng đen rồi Enter.
- Console nhúng trong `iframe` thì phím đi vào trang cha → mở khung ra tab riêng.
- `Ctrl+V` không được; phải qua bảng Clipboard của noVNC hoặc `Shift+Insert`.
- Đường không cần gõ phím: mục `SSH Key` của panel, hoặc `Cloud-init`/`User-data` chạy một lần lúc
  boot (đổi lại là máy khởi động lại, site tắt ~30 giây).

Chốt lại: `deploy.ai` có khoá + `NOPASSWD: ALL`, tức **ngang root**. Còn ba việc chưa làm: dựng
`/etc/uniqlo-auth` kèm tài khoản `admin`, cài unit `uniqlo-auth` nghe `127.0.0.1:3082`, đổi nginx từ
`auth_basic` sang `auth_request`. Cả ba có sẵn trong `cv/auth/deploy-vps.sh` (tự sao lưu, tự
`nginx -t`, tự trả lại cấu hình cũ nếu kiểm trượt).

Rủi ro đã nêu trong phiên và vẫn còn: hai dòng `PermitRootLogin` mâu thuẫn trong `sshd_config` chưa
dọn; `deploy.ai` ngang root; khoá riêng không passphrase.

## 6. `38e31bc1` — audit lớp đăng nhập từ ngoài (15/12, 11 lượt)

Câu hỏi: *lớp đăng nhập đã đủ an toàn chưa, tài khoản admin bị đánh cắp thì có sửa được mã nguồn
không*.

Đo được từ ngoài, không cần đăng nhập:

| Hạng mục | Kết quả |
|:---|:---|
| Cổng mở | chỉ 22, 80, 443. Quét 80 cổng thường gặp: 3306, 6379, 8080, 10000, 2083, 27017… đều đóng |
| SSH | chỉ nhận khoá. Thử `root`, `deploy`, `ubuntu`, `admin` → cả bốn trả `(publickey)`, danh sách phương thức **không có** `password` |
| TLS | TLS 1.3, chứng chỉ Let's Encrypt cho `example.com`, hạn 21/02/2027 (còn 68 ngày), HTTP→HTTPS 301 |
| Header thiếu | không HSTS, không CSP, không `X-Frame-Options`, không `X-Content-Type-Options`, không `Referrer-Policy`; API lộ `X-Powered-By: Express` |
| Rò mã nguồn | `/.git/config`, `/.env`, `/backup.zip` đều trả trang chủ 1962 byte → không lộ tệp |
| Route API | công khai `/api/v1/health`, `/places`; đòi token `/auth/me`, `/upload`, `/subscription/status`; **có router `/api/v1/admin/*`** — mọi đường con trả 401 trước khi vào route, `/api/v1/adminxx` trả 404 |
| JWT | 5 token giả (`alg:none` + `role:admin`, HS256 khoá rỗng, rác, 3 phần rác, hết hạn) → cả 5 trả 401. Cổng kiểm chữ ký thật |
| CORS | `Origin: https://evil.example` không được phản chiếu |
| Frontend | bundle 1.505.639 byte: **không một chuỗi `admin` nào**, không màn hình quản lý tệp |

Kết luận tách hai phần. **Ủng hộ người dùng:** bằng giao diện web, tài khoản admin không có nút nào
chạm tới mã nguồn; không có aaPanel/cPanel/Webmin/phpMyAdmin để chuyển sang. **Chưa vững:** `/admin`
là router thật, và nó *làm gì* chỉ đọc được trong máy — upload ảnh ghi vào webroot, sao lưu/phục hồi
nhận đường dẫn, trường văn bản lưu thành tệp, endpoint kiểu deploy/git pull đều là đường ghi file.

Hai phát hiện quan trọng hơn câu hỏi ban đầu:

1. **Cổng `/admin` kiểm tra "có token" hay "đúng vai trò"?** Nếu chỉ đòi token hợp lệ thì mọi tài
   khoản thường vào được toàn bộ `/admin`, không cần đánh cắp gì. Phép thử: đăng nhập tài khoản
   thường, gọi `/api/v1/admin/users`, trả 200 là hỏng.
2. **Frontend lưu `app_access_token` và `app_refresh_token` trong `localStorage`** → không
   có `HttpOnly` che, một lỗ XSS ở bất kỳ đâu là lấy được token.

Sản phẩm: 8 script dò trong `reports/` — `http_audit.py`, `tls_check.py`, `portscan.py`, `probe.py`,
`http_probe.py`, `headers_probe.py`, `jwt_probe.py`, `route_scan.py`, và `bundle.js` (bản tải về để
grep). Chúng dùng `urllib`/`ssl` của Python vì `curl` trên máy này hỏng schannel.

## 7. `e33725c2` — phiên này

Đọc 6 phiên trên từ log nén, dựng lại nội dung, và viết hai tài liệu tổng hợp.

---

## Việc còn treo, gom từ các phiên

| Việc | Từ phiên | Trạng thái |
|:---|:---|:---|
| Dựng `/etc/uniqlo-auth` + tài khoản `admin` | `ab85fe7c` | Chưa — quyền root đã có, chưa chạy |
| Unit `uniqlo-auth` nghe `127.0.0.1:3082` | `ab85fe7c` | Chưa |
| nginx `auth_basic` → `auth_request` | `ab85fe7c` | Chưa |
| Hai dòng `PermitRootLogin` mâu thuẫn trong `sshd_config` | `ab85fe7c` | Chưa dọn (người dùng chọn để nguyên) |
| `deploy.ai` có `NOPASSWD: ALL`, ngang root | `ab85fe7c` | Đang chấp nhận |
| Khoá riêng không passphrase | `648657b8` | Chưa đổi — khuyến nghị quan trọng nhất |
| Mật khẩu root từng nằm trong log phiên (~60 lần) | `648657b8` | Chưa đổi |
| Thêm HSTS/CSP/`X-Frame-Options`/`X-Content-Type-Options`/`Referrer-Policy`, bỏ `X-Powered-By` | `38e31bc1` | Chưa |
| Token trong `localStorage` thay vì cookie `HttpOnly` | `38e31bc1` | Chưa |
| Phép thử "`/admin` kiểm vai trò hay chỉ kiểm token" | `38e31bc1` | Chưa chạy |
| Tier 3 chạy lại với `--n-attempts 3` | `a592658a` | Chưa — cần provider ổn định |
| `BENCHMARK.md` vẫn verdict INCOMPLETE | `a592658a` | Đúng như báo cáo: Tier 2/3 không có bằng chứng trọn vẹn |

## Ghi chú vận hành

- Phiên 1 đổi model giữa chừng 3 lần (kaiz → cy → vilao → orca); phiên 3, 5, 6 đổi approval policy
  sang `never ask`. Không phải lỗi, chỉ là dấu vết trong log.
- `reports/` và `.dsh/skills/deploy-an-toan/evals/results/` nằm trong `.gitignore` — đó là kết quả
  chạy đánh giá, không phải nội dung skill.
- `.dsh/deploy-session.json` bị ignore có chủ đích: nó ghi địa chỉ VPS và đường dẫn dự án.
