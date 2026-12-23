# G2 — soát repo

Dùng khi: đã có thư mục dự án trên máy bạn, và trước khi bản phát hành đầu tiên được đóng gói.
Trả về: `reports/<dự-án>/BAO-CAO-REPO.md`, một dòng `g2=`, và một kết luận trong ba.

Câu hỏi cổng này trả lời: **code này viết có an toàn không; có lộ bí mật, lộ database, lộ dữ liệu
người dùng không; cái gì phải sửa trước khi nó chạy trên internet.**

Cổng này chỉ đọc. Nó không sửa code, không xoay khoá, không `git rm` gì. Phát hiện là để người dùng
quyết, và sửa là việc khác có yêu cầu riêng.

## 1. Chạy

```
bash V2/scripts/soat-repo.sh <thư-mục-dự-án>            # chỉ đọc, không gọi mạng
bash V2/scripts/soat-repo.sh --mang <thư-mục-dự-án>     # thêm npm audit / pip-audit / composer audit
```

Mã thoát: `0` an toàn · `10` sửa trước · `30` không deploy · `2` không soát được.

Script bắt phần cơ học. Phần còn lại — đọc route, đọc model, đọc luồng đăng nhập — là việc của
agent, và không có script nào thay được. Một repo không có chuỗi `password` nào vẫn có thể cho phép
đăng nhập bằng `?user=admin`.

## 2. Chín nhóm

| # | Nhóm | Câu hỏi | Mức nặng nhất có thể |
|:--|:---|:---|:---|
| 1 | Bí mật trong tệp đang theo dõi | có khoá, mật khẩu, token nằm trong code không | `CHAN` |
| 2 | Bí mật trong lịch sử git | có cái nào đã từng nằm trong repo rồi bị xoá không | `CHAN` |
| 3 | Bí mật lọt vào bundle client | biến môi trường nào đang bị nhúng vào JavaScript gửi cho trình duyệt | `CHAN` |
| 4 | Lộ database | DB có nghe ra ngoài, có dump trong thư mục công khai, có tài khoản rộng quyền | `CHAN` |
| 5 | Lộ dữ liệu người dùng | dữ liệu cá nhân có đi vào log, API, export, thông báo lỗi | `NANG` |
| 6 | Lỗ hổng code | injection, IDOR, upload, xác thực, phiên | `CHAN` |
| 7 | Phụ thuộc và runtime | có lockfile, runtime còn hỗ trợ, CVE đã biết | `CHAN` |
| 8 | Thứ không nên lên production | `.git`, `node_modules`, dump, seed dữ liệu thật | `NANG` |
| 9 | Cấu hình triển khai | biến môi trường, health check, cổng, quyền tiến trình | `CHAN` |

### Nhóm 1 — bí mật trong tệp đang theo dõi

Đọc: `git ls-files`, rồi quét nội dung. Danh mục dưới đây là thứ phải tìm, không phải thứ phải
nhớ:

| Dạng | Ví dụ đầu chuỗi | Nghĩa |
|:---|:---|:---|
| khoá AWS | `AKIA`, `ASIA` + 16 ký tự hoa/số | mở được S3/EC2 của chủ khoá |
| khoá riêng | `-----BEGIN … PRIVATE KEY-----` | SSH, TLS, ký JWT; lộ là mất danh tính |
| Stripe | `sk_live_`, `sk_test_` | `sk_live` chuyển được tiền |
| GitHub | `ghp_`, `github_pat_`, `gho_` | đọc/ghi repo, có thể là toàn bộ tổ chức |
| GitLab | `glpat-` | như trên |
| Slack | `xoxb-`, `xoxp-` | đọc tin nhắn, gửi tin |
| Google | `AIza` + 35 ký tự | tuỳ API, có thể tốn tiền |
| SendGrid | `SG.` + 22 | gửi mail dưới tên miền của bạn |
| Shopify | `shpat_`, `shpca_` | đọc đơn, sửa sản phẩm |
| URL có mật khẩu | `postgres://user:pass@`, `mysql://`, `mongodb+srv://`, `redis://:pass@` | vào thẳng database |
| JWT | `eyJhbGciOi…` (3 phần, phần giữa dài) | phiên của ai đó, hoặc khoá ký |
| Supabase | `service_role` | bỏ qua mọi RLS, đọc cả bảng |
| Firebase | `"type": "service_account"` | toàn quyền project |
| `.npmrc` | `//registry.npmjs.org/:_authToken=` | đăng được gói dưới tên bạn |

Gán biến cũng là bí mật, kể cả khi giá trị không khớp mẫu nào:

```
(password|passwd|secret|token|api[_-]?key|apikey|access[_-]?key|private[_-]?key|client[_-]?secret)
\s*[:=]\s*["']?[A-Za-z0-9_\-+/=]{12,}
```

Loại trừ để khỏi báo nhầm: giá trị là `${…}`, `process.env…`, `os.environ…`, `changeme`,
`example`, `xxx`, `your-…`, `placeholder`, hoặc một chuỗi toàn chữ thường không có số.

Một bí mật trong tệp đang theo dõi là `CHAN` khi nó **còn sống** (khoá thật, không phải mẫu). Cách
xác định sống: thử một lệnh chỉ đọc của dịch vụ đó (AWS `sts get-caller-identity`, Stripe
`balance`), hoặc hỏi người dùng. Không thử bằng lệnh ghi, không thử bằng lệnh tốn tiền.

### Nhóm 2 — bí mật trong lịch sử git

Repo sạch hôm nay vẫn có thể đã từng chứa `.env`. Ba lệnh, theo thứ tự rẻ tới đắt:

```
git log --all --diff-filter=D --name-only --pretty=format: | sort -u | grep -E '\.env|\.pem|\.key|id_rsa|credentials|service-account|\.sql|\.dump'
git rev-list --all --objects | awk '{print $2}' | grep -E '\.env(\..*)?$' | sort -u
git log --all --max-count=300 -S'BEGIN RSA PRIVATE KEY' --oneline
git log --all --max-count=300 -S'AKIA' --oneline
```

Luật: **bí mật đã vào lịch sử thì coi như đã lộ.** Repo private không cứu: mọi người từng clone,
mọi bản backup, mọi CI từng chạy đều có bản sao. Việc phải làm là xoay khoá, không phải viết lại
lịch sử.

Viết lại lịch sử (`git filter-repo`, BFG) là việc riêng, chỉ làm sau khi đã xoay, và chỉ khi người
dùng yêu cầu: nó đổi mọi commit hash, làm hỏng mọi nhánh đang mở, và không lấy lại được bản sao ở
nơi khác.

`.gitignore` không sửa được quá khứ. Nó chỉ có tác dụng từ commit tiếp theo.

### Nhóm 3 — bí mật lọt vào bundle client

Đây là nhóm bị bỏ sót nhiều nhất, vì code nhìn sạch: biến nằm trong `.env`, không nằm trong code.
Nhưng framework nào cũng có tiền tố biến "công khai", và biến có tiền tố đó **được nhúng thẳng vào
JavaScript gửi cho trình duyệt**.

| Framework | Tiền tố công khai | Hệ quả |
|:---|:---|:---|
| Next.js | `NEXT_PUBLIC_` | giá trị nằm trong chunk, đọc được bằng `view-source` |
| Vite | `VITE_` | như trên |
| Create React App | `REACT_APP_` | như trên |
| Nuxt | `NUXT_PUBLIC_`, `runtimeConfig.public` | như trên |
| SvelteKit | `PUBLIC_` | như trên |
| Expo | `EXPO_PUBLIC_` | như trên |
| Angular | `environment.ts` | tệp này được build vào bundle |
| Laravel | `VITE_` trong `.env` | như trên |

Kiểm: tìm biến có tiền tố công khai mà tên nghe như bí mật (`SECRET`, `KEY`, `TOKEN`, `PASSWORD`,
`SERVICE_ROLE`, `PRIVATE`); rồi tìm chính giá trị đó trong `dist/`, `build/`, `.next/`, `public/`.
Một giá trị `NEXT_PUBLIC_STRIPE_SECRET` là `CHAN` dù nó "chỉ là biến môi trường".

Biến công khai hợp lệ: URL API công khai, mã khoá công khai (Stripe `pk_`), region, tên ứng dụng.
Mọi thứ khác phải ở server.

### Nhóm 4 — lộ database

Đọc: `docker-compose*.yml`, `Dockerfile`, `.env*`, `config/*`, `ormconfig`, `prisma/schema.prisma`,
`settings.py`, `application*.yml`, và mọi tệp `.sql`/`.sqlite`/`.dump` trong repo.

| Dấu hiệu | Nghĩa | Mức |
|:---|:---|:---|
| `ports: ["5432:5432"]` (hoặc `3306`, `6379`, `27017`, `9200`) | DB mở ra mọi interface | `CHAN` |
| `listen_addresses = '*'` + `pg_hba` `trust`/`0.0.0.0/0` | không mật khẩu, không giới hạn IP | `CHAN` |
| Redis không `requirepass`, bind `0.0.0.0` | ai cũng đọc/ghi được cache và session | `CHAN` |
| `mysql` với `root` không mật khẩu, `bind-address = 0.0.0.0` | như trên | `CHAN` |
| `synchronize: true` (TypeORM), `AUTOCOMMIT` (Sequelize), `db.create_all()` trong code chạy production | schema tự đổi, có thể mất cột | `NANG` |
| app kết nối bằng `postgres`/`root`/`sa` | một lỗi SQL là mất cả cụm | `NANG` |
| `*.sql`, `*.dump`, `*.sqlite`, `backup.zip` trong repo hoặc trong `public/` | dữ liệu thật, tải được bằng một URL | `CHAN` |
| `sslmode=disable` với DB ở ngoài máy | mật khẩu DB đi trên đường | `NANG` |
| không có migration, schema dựng tay | lần deploy sau không biết DB đang ở đâu | `NANG` |

Kiểm thêm từ ngoài, sau khi deploy: `curl -sI https://<domain>/backup.sql`,
`/.env`, `/db.sqlite3`, `/dump.sql`, `/.git/config`. Nếu trả `200` là `CHAN` — và đây là lý do
`T7` chặn tệp ở tầng nginx chứ không tin vào việc "không ai biết đường dẫn".

### Nhóm 5 — lộ dữ liệu người dùng

Nhóm này không làm sập site. Nó làm lộ người dùng, và người dùng không báo lại.

| Dấu hiệu | Vì sao nguy hiểm | Mức |
|:---|:---|:---|
| log ghi `req.body`, `request.data`, header `Authorization` | mật khẩu và token nằm trong tệp log, log bị chép đi khắp nơi | `NANG` |
| lỗi trả stack trace hoặc câu SQL | lộ schema, lộ đường dẫn, lộ tên bảng | `NANG` |
| `DEBUG = True` / `APP_DEBUG=true` / `NODE_ENV=development` làm mặc định | trang lỗi tương tác, có khi RCE | `CHAN` |
| đăng nhập/đăng ký/quên mật khẩu trả "email không tồn tại" | liệt kê được toàn bộ người dùng | `NANG` |
| `GET /api/users/:id` không kiểm chủ sở hữu (IDOR) | đổi `id` là đọc được người khác | `CHAN` |
| route `/api/users`, `/admin/users`, GraphQL `users` không phân quyền | lộ cả bảng | `CHAN` |
| export CSV/Excel không giới hạn quyền và không ghi log | tải cả database bằng một cú click | `NANG` |
| `/metrics`, `/debug/vars`, `/actuator/env`, `/server-status` công khai | lộ biến môi trường, lộ phiên bản | `NANG` |
| phân trang không giới hạn (`limit` từ query) | `?limit=1000000` là một lần dump | `NANG` |
| thông báo lỗi chứa email/số điện thoại của người khác | lộ dữ liệu qua thông báo | `NANG` |
| JWT chứa email, số điện thoại, role mà không cần | token nằm trong localStorage, XSS là lộ hết | `NANG` |
| ảnh/tệp tải lên phục vụ từ cùng tên miền, không kiểm loại | SVG/HTML tải lên = XSS lưu trữ | `NANG` |
| `SELECT *` trên bảng có cột bí mật, trả nguyên object ra API | lộ hash mật khẩu, token | `NANG` |
| nhiều tenant mà query không có `tenant_id` | tenant A đọc dữ liệu tenant B | `CHAN` |

Cách kiểm IDOR không cần đọc hết code: tìm mọi route có `:id`/`{id}`, rồi mở handler của nó, tìm
điều kiện `where` có `user_id`/`tenant_id`/`owner_id`. Không có điều kiện nào ngoài `id` là IDOR.
Đây là phép đọc 30 giây cho mỗi route, và là phép kiểm đáng làm nhất trong cả nhóm.

### Nhóm 6 — lỗ hổng code

| Dạng | Mẫu tìm | Bản đúng |
|:---|:---|:---|
| SQL injection | `"SELECT … " +`, `f"SELECT …{`, `` `SELECT … ${` ``, `query("… " + req` | tham số hoá: `$1`, `?`, `:name`, ORM có bind |
| command injection | `exec(`, `shell=True`, `child_process.exec(`, `Runtime.exec(`, `system(` với biến từ request | `execFile`/`spawn` với mảng tham số, không qua shell |
| eval | `eval(`, `new Function(`, `setTimeout("…")` với chuỗi | không dùng; parser thay thế |
| deserialize | `pickle.loads`, `yaml.load(` không `SafeLoader`, `unserialize(`, `ObjectInputStream` | `yaml.safe_load`, JSON, `allowed_classes` |
| path traversal | `send_file(req.query…)`, `os.path.join(base, req…)`, `open(req…)`, `readFile(req…)` | `path.resolve` rồi kiểm `startsWith(base)` |
| SSRF | `fetch(req.query.url)`, `requests.get(req.body.url)` | danh sách tên miền cho phép; chặn `169.254.169.254` |
| open redirect | `res.redirect(req.query.next)` | chỉ cho đường dẫn nội bộ, bắt đầu bằng `/` |
| hash mật khẩu yếu | `md5(`, `sha1(`, `sha256(` cho mật khẩu, `crypt(` không salt | bcrypt cost ≥ 12, argon2id, scrypt |
| JWT không kiểm | `verify=False`, `algorithms: ['none']`, `jwt.decode(token)` không khoá | verify với thuật toán cố định, khoá từ env |
| CORS mở | `origin: '*'` + `credentials: true`, `Access-Control-Allow-Origin: *` | danh sách origin, `credentials` chỉ với origin cụ thể |
| cookie phiên | thiếu `HttpOnly`, `Secure`, `SameSite`; phiên 30 ngày không xoay | cả ba cờ; xoay token khi đăng nhập |
| CSRF | form POST không token, API dùng cookie mà không kiểm `Origin` | token CSRF hoặc `SameSite=Lax` + kiểm Origin |
| rate limit | không có ở `/login`, `/register`, `/reset` | 5 lần/phút/IP, khoá tạm theo tài khoản |
| upload | không giới hạn loại/kích thước, lưu trong thư mục web, tên do người dùng đặt | allowlist loại, đổi tên ngẫu nhiên, lưu ngoài webroot, ép `Content-Disposition` |
| template injection | render chuỗi từ người dùng bằng engine (Jinja, EJS, Twig) | render template cố định, truyền dữ liệu qua biến |
| mass assignment | `User.create(req.body)`, `update(req.body)` | allowlist trường |
| TLS tắt kiểm | `verify=False`, `rejectUnauthorized: false`, `NODE_TLS_REJECT_UNAUTHORIZED=0` | bật lại; nếu cert tự ký thì thêm CA, không tắt kiểm |
| tiền mã hoá | `Math.random()`, `rand()` cho token | `crypto.randomBytes(32)`, `secrets.token_urlsafe` |

Mỗi dòng trong bảng là một mẫu grep được. Script bắt mẫu; agent đọc ngữ cảnh để loại báo nhầm —
`exec(` trong một script build không phải lỗ hổng, `exec(` nhận `req.body.cmd` thì là.

### Nhóm 7 — phụ thuộc và runtime

Đọc: `package.json` (`engines`), `.nvmrc`, `pyproject.toml`/`runtime.txt`, `composer.json`, và
lockfile (`package-lock.json`, `pnpm-lock.yaml`, `yarn.lock`, `poetry.lock`, `uv.lock`,
`composer.lock`, `go.sum`).

| Phát hiện | Mức |
|:---|:---|
| không có lockfile | `NANG` — mỗi lần build ra một bộ phụ thuộc khác |
| runtime hết hỗ trợ (bảng ở `02-tieu-chuan.md` mục 4) | `CHAN` |
| `--mang` chạy `npm audit`/`pip-audit`/`composer audit` có lỗi `high`/`critical` | `CHAN` cho lỗi có bản vá |
| phụ thuộc ghim `latest`/`*` | `NANG` |
| gói không còn bảo trì, dùng cho việc bảo mật | `NANG` |
| `postinstall` chạy script từ gói lạ | `NANG` |

### Nhóm 8 — thứ không nên lên production

| Có gì | Vì sao | Mức |
|:---|:---|:---|
| `.git/` trong thư mục phục vụ | tải được toàn bộ lịch sử, gồm cả `.env` cũ | `CHAN` |
| `node_modules/` trong artifact | hàng trăm MB, và có thể chứa script cài | `THUONG` |
| `.map` (source map) công khai | đọc được mã nguồn gốc | `THUONG` |
| seed/fixture có email, số điện thoại thật | dữ liệu người thật lên môi trường mới | `NANG` |
| `*.log`, `.DS_Store`, `dump.sql` | lộ đường dẫn, lộ dữ liệu | `NANG` |
| `.idea/`, `.vscode/`, `terraform.tfstate` | lộ hạ tầng, lộ khoá | `NANG` |
| test chạy trên DB production | xoá dữ liệu thật | `NANG` |

### Nhóm 9 — cấu hình triển khai

| Kiểm | Đạt khi | Mức nếu sai |
|:---|:---|:---|
| biến môi trường | mọi bí mật đọc từ env; `.env.example` liệt kê **đủ tên** biến, không có giá trị thật | `CHAN` nếu thiếu tên (deploy sẽ thiếu biến) |
| health check | có `/healthz` trả 200 không auth, không gọi dịch vụ ngoài | `NANG` |
| cổng | app đọc `PORT` từ env, mặc định nghe `127.0.0.1` | `CHAN` nếu hardcode `0.0.0.0` |
| dữ liệu ghi ra | upload/log/cache nằm ngoài thư mục mã | `CHAN` nếu ghi trong thư mục mã (mất khi deploy) |
| tiến trình | chạy được bằng lệnh rõ ràng, không `npm start` gọi `dev` | `NANG` |
| quyền | Dockerfile không chạy `root`, unit systemd không `User=root` | `NANG` |
| migrate | có lệnh migrate riêng, chạy được trước khi start | `NANG` |

## 3. Mức và kết luận

| Mức | Nghĩa | Xử lý |
|:---|:---|:---|
| `CHAN` | lộ bí mật đang sống, DB/dữ liệu mở, xác thực bị bỏ qua, debug ở production | sửa, xoay, soát lại — rồi mới deploy |
| `NANG` | lộ một phần, thiếu phòng vệ, cấu hình xấu | sửa trước, hoặc ghi sổ rủi ro có mốc |
| `THUONG` | chưa tới mức lộ | bản sau |
| `GHI_NHAN` | đã biết, chấp nhận | vào sổ rủi ro |

```
AN_TOAN       0 CHAN, 0 NANG
SUA_TRUOC     0 CHAN, ≥ 1 NANG
KHONG_DEPLOY  ≥ 1 CHAN
CHUA_SOAT_DUOC không có mã nguồn, hoặc repo không đọc được
```

`CHUA_SOAT_DUOC` không phải `AN_TOAN`. Repo chỉ có tệp build, hoặc là submodule rỗng, thì chưa biết
gì, và chưa biết thì không kết luận.

## 4. Xoay bí mật — làm trước khi deploy

Xoá khỏi code là dọn dấu vết. Bí mật đã lộ thì **tạo mới và vô hiệu cái cũ**, theo thứ tự này:

| Loại | Việc | Kiểm |
|:---|:---|:---|
| khoá AWS | tạo access key mới, gắn policy hẹp, **deactivate** key cũ, xem CloudTrail 7 ngày | `aws sts get-caller-identity` bằng key cũ phải hỏng |
| khoá Stripe | roll key trong dashboard, cập nhật webhook secret | thanh toán thử ở chế độ test |
| mật khẩu DB | `ALTER USER … PASSWORD '…'`, cập nhật `/etc/app/app.env`, restart | app trả 200; `psql` bằng mật khẩu cũ hỏng |
| khoá ký JWT | đổi `JWT_SECRET`, mọi phiên cũ mất hiệu lực | token cũ trả 401 |
| mật khẩu SMTP/API | roll ở nhà cung cấp | gửi một mail thử |
| khoá SSH | xoá dòng tương ứng khỏi `authorized_keys`, `sshd -T` | không đăng nhập được bằng khoá cũ |
| khoá riêng TLS | cấp lại chứng chỉ | `openssl x509 -noout -dates` |

Sau khi xoay: ghi vào sổ bí mật (`BAN-GIAO.md` mục 3) **ngày xoay**, và nếu bí mật từng nằm trong
repo thì ghi cả ngày phát hiện. Sổ không có ngày là sổ không dùng được.

## 5. Ánh xạ: phát hiện đổi gì ở bước triển khai

| Phát hiện | Đổi gì |
|:---|:---|
| bí mật trong code hoặc lịch sử | `T6` ghi bản **mới** vào `/etc/app/app.env`; không tái sử dụng giá trị cũ |
| DB nghe `0.0.0.0` | `T3` chỉ mở 22/80/443; DB về `127.0.0.1`; xoay mật khẩu DB |
| dump trong `public/` | `T7` chặn đuôi tệp + chuyển dump ra ngoài webroot + xoay mật khẩu DB |
| debug bật mặc định | `T8` đặt `APP_ENV=production`, `DEBUG=false` trong `app.env` |
| upload ghi trong thư mục mã | `T5` tạo `/srv/app/shared/uploads`; sửa cấu hình trỏ ra đó |
| admin chung app | `T7` vhost riêng chặn IP; `T8` unit thứ hai nếu cần |
| không có `/healthz` | `T9` không phát hành được: thêm endpoint trước |
| log chứa dữ liệu cá nhân | `T8` tắt log body; ghi vào sổ rủi ro nếu chưa sửa |
| thiếu lockfile | build bằng `npm ci` sẽ hỏng; chốt lockfile trước khi đóng gói |

## 6. Báo cáo

`reports/<dự-án>/BAO-CAO-REPO.md`:

```markdown
# Soát repo <tên> — <ngày>

Kết luận: <AN_TOAN|SUA_TRUOC|KHONG_DEPLOY|CHUA_SOAT_DUOC>
CHAN: <n> · NANG: <n> · THUONG: <n> · GHI_NHAN: <n>

## 1. Chặn deploy
| Mã | Vị trí | Phát hiện | Sửa thế nào | Kiểm lại bằng gì |
|:---|:---|:---|:---|:---|

## 2. Sửa trước khi deploy
<bảng như trên>

## 3. Đã xoay bí mật
| Bí mật | Xoay lúc | Kiểm |
|:---|:---|:---|

## 4. Ghi nhận, không sửa
<bảng: rủi ro, lý do chấp nhận, mốc sửa>

## 5. Chưa soát được
<phần không đọc được: mã biên dịch, dịch vụ ngoài, cấu hình trên máy chủ>
```

## 7. Tám chỗ hay sai

| Sai | Dấu hiệu | Sửa |
|:---|:---|:---|
| "repo private nên khoá trong code không sao" | có `AKIA…` trong tệp theo dõi | private chỉ giảm người thấy, không giảm số bản sao |
| xoá `.env` khỏi code rồi coi là xong | lịch sử vẫn còn, khoá vẫn sống | xoay trước, xoá sau |
| coi biến môi trường là bí mật | `NEXT_PUBLIC_…` lọt vào bundle | chỉ bí mật ở server; tiền tố công khai là công khai |
| bỏ qua lịch sử git vì "repo mới" | `git log` có 1 commit nhưng có 3 nhánh | `--all`, và `rev-list --objects` |
| tin `AN_TOAN` khi script không chạy được | thoát mã 2 nhưng báo cáo ghi an toàn | `CHUA_SOAT_DUOC` là kết luận riêng |
| chỉ soát code, không soát cấu hình | app sạch, `docker-compose` mở 5432 | nhóm 4 và 9 |
| sửa code luôn trong cổng soát | diff xuất hiện giữa phiên | cổng này chỉ đọc; sửa là việc riêng |
| coi lỗi `THUONG` là không cần ghi | báo cáo không có mục 4 | mọi phát hiện đều vào báo cáo, kể cả đã chấp nhận |
