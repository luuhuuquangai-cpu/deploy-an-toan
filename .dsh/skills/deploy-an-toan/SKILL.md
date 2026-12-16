---
name: deploy-an-toan
description: >
  Securely deploy a web app to a Linux VPS. Always ask for the VPS address, auth method and
  project path before any plan or command. nginx, TLS, systemd, hardening, security headers,
  blocked files and backup dumps with curl checks, atomic release with one-command rollback,
  health check, incident response. Use for production deployment of Python/Node/Go/PHP apps,
  VPS setup, nginx config, server hardening, failing health check, rolling back, deciding whether
  an admin panel runs in its own process or inside the web app, or auditing files and headers that
  must not be public. /deploy-an-toan.
metadata:
  author: Jax
  tags:
    - deploy
    - nginx
    - systemd
    - hardening
---

# Deploy an toàn

Một lần deploy chỉ xong khi đủ sáu thứ: bản mới chạy đúng, kiểm bảo mật đạt, đường lui chỉ một
lệnh, người vận hành biết máy đang chạy bản nào, **phát hành không cần mật khẩu root**, và
**`/srv/app/BAN-GIAO.md` tồn tại** — một tệp mà người không biết gì về server đọc là hiểu máy này
chạy gì và tự làm được mười việc thường ngày. Thiếu một thứ là chưa xong.

Thứ tự không đổi được: **đóng bề mặt trước, chạy app sau, kiểm chứng cuối.** Đưa app lên máy chưa
đóng bề mặt là mở cửa trước rồi mới lắp khoá.

Root là chuyện của giai đoạn dựng máy, không phải của đời sống hằng ngày. Mười ba trong mười bốn
bước dựng máy cần root, và điều đó không tránh được — `/etc` là `root:root 0755` nên mọi thứ tạo mới
trong đó đều bắt buộc root. Cái tránh được là **root vĩnh viễn**: nếu sau khi dựng máy xong mà mỗi
lần phát hành vẫn phải có mật khẩu root thì đó là lỗi thiết kế, và B12.5 là bước sửa nó.

Skill này có hai người đọc, và hai người đó cần hai thứ khác nhau:

| Người đọc | Cần gì | Đọc ở đâu |
|:---|:---|:---|
| agent | thứ tự bước, lệnh, phép kiểm | tệp này, rồi các tệp ở mục 2 |
| người vận hành | máy này là gì, tự làm được gì | `references/he-thong.md`, `references/van-hanh.md`, `/srv/app/BAN-GIAO.md` |

## Instructions

Đây là quy trình, không phải danh sách gợi ý. Sáu mục dưới đây là thứ tự làm việc; chi tiết nằm ở
tệp tham chiếu, và mục 2 nói tệp nào ứng với việc nào.

### 1. Việc đầu tiên: cổng `HOI`

Vào skill là **gọi `ask_user_question` trước mọi lệnh khác** — một thẻ, ba câu, một lần gọi. Không
trình bày kế hoạch, không liệt kê bước, không chạy lệnh trước khi có ba câu trả lời. Mỗi môi trường
là một cấu hình khác nhau; đoán thì deploy sai.

Ngoại lệ duy nhất: tệp phiên của phiên trước đã có thì hỏi **một** câu xác nhận, không hỏi lại ba
câu — chi tiết ở `references/vao-cua.md`.

| `id` | `header` | `question` | `options` |
|:---|:---|:---|:---|
| `vps` | Địa chỉ VPS | "VPS cần đẩy lên là địa chỉ nào? Gõ `user@ip`, thêm `:cổng` nếu SSH khác 22. Ví dụ: `deploy@198.51.100.10`" | **không có** — ô trả lời tự do |
| `cong_vao` | Cổng vào | "Bạn vào máy này bằng gì? Chưa rõ thì chọn `Chưa biết` — tôi dò khoá trên máy bạn rồi báo lại." | `Khoá SSH có sẵn` — đã có khoá, tôi tự dò đường dẫn · `Mật khẩu` — dùng một lần để cài khoá rồi thôi · `Chưa biết` — tôi dò `~/.ssh` rồi báo lại |
| `du_an` | Dự án cần đẩy | "Đẩy dự án nào lên? Gõ đường dẫn tuyệt đối tới thư mục dự án, hoặc chọn thư mục đang mở." | `Dùng thư mục đang mở` — chính workspace này · **hoặc gõ** một đường dẫn khác |

Hai luật của thẻ, cả hai đều đã hỏng thật khi làm khác:

- **Câu `vps` không được có `options`.** Đặt `root@<ip>` làm nhãn lựa chọn là bẫy: người dùng bấm
  vào nhãn, hệ thống trả về đúng chuỗi `root@<ip>`, và agent có một "địa chỉ" không kết nối được.
  Lựa chọn chỉ dùng cho câu có sẵn đáp án cố định.
- **Mật khẩu không nằm trong thẻ.** Không có ô nào để người dùng dán mật khẩu vào chat: thứ gõ vào
  thẻ nằm nguyên trong log phiên ở `~/.dsh/sessions/`, và mật khẩu đã vào log là phải đổi.

Câu trả lời không dùng được (còn `<`, rỗng, chỉ có `ip`) thì nói một câu đúng thứ còn thiếu và
dừng — không hỏi lại bằng thẻ thứ hai, không đoán. Phần còn lại của cổng này: `references/vao-cua.md`.

### 2. Bản đồ: việc nào đọc tệp nào

Trỏ bằng **tên tệp**, không bằng số mục: số mục đổi khi tài liệu đổi, tên tệp thì không.

| Việc | Tệp | Trong đó có gì |
|:---|:---|:---|
| Hỏi, kiểm câu trả lời, dò khoá, bốn tình huống kết nối, mật khẩu dự phòng, tệp phiên | `references/vao-cua.md` | từ ba câu trả lời tới phiên SSH đầu tiên |
| B0 — chẩn đoán máy lạ, chỉ đọc | `references/chan-doan-may.md` | bảy nhóm kiểm, ba kết luận `SACH`/`LA`/`NGHI_BI_CHIEM` |
| B0.5 — chẩn đoán dự án, và bản tư vấn kiến trúc để người dùng duyệt | `references/ho-so-du-an.md` | hồ sơ dự án, sáu ranh giới tin cậy, sổ bí mật, kế hoạch quyền, quyết định tách hay ghép khu quản trị, cổng duyệt |
| Dựng máy từ số 0 | `references/quy-trinh.md` | runbook `B1…B13`, mỗi bước lệnh + phép kiểm + hỏng thì đọc đâu |
| Phát hành và quay lui | `references/phat-hanh.md` | năm cổng A–E, artifact, symlink, `--quay-lui` |
| Kiểm sau khi phát hành | `references/kiem-sau-deploy.md` | hai script, tám phép kiểm tay, ba kết cục |
| Sự cố: nghi bị xâm nhập | `references/su-co.md` | bảy bước giữ bằng chứng, cắt đường vào, xoay bí mật |
| Hai mươi hai lỗi bị can thiệp từ ngoài | `references/lo-hong.md` | mỗi dòng: kẻ ngoài làm gì, chốt ở đâu, kiểm bằng gì |
| Việc không được làm | `references/khong-lam.md` | 25 dòng, xếp theo nhóm, kèm hậu quả |
| Bàn giao hai tầng | `references/ban-giao.md` | tám dòng trong chat, mẫu tám mục, năm phép kiểm |
| Quyền: khoá ≠ `sudo` ≠ quyền file | `references/nang-quyen.md` | bốn đường nâng quyền, `NOPASSWD` hẹp, nhóm + `setgid`, máy đã có app |
| Đã mất đường vào SSH | `references/mat-duong-vao.md` | console/noVNC, panel SSH key, cloud-init, sửa tài khoản đang dùng |
| Hồ sơ cấu hình, cây thư mục, migration | `references/cau-hinh.md` | mười ô cấu hình, quyền từng đường dẫn, mốc "15 phút yên tĩnh" |
| Người vận hành: máy này là gì | `references/he-thong.md` | đường đi của một request, tài khoản, từ điển đời thường |
| Người vận hành: mười việc tự làm | `references/van-hanh.md` | lệnh, kết quả đúng, khi nào phải gọi người |
| Đã kiểm gì, chưa kiểm gì | `references/kiem-chung.md` | đọc trước khi tin bất kỳ con số nào |
| Quy ước khi sửa script | `references/quy-uoc.md` | 4S, kiểm cú pháp trên Windows, hai bản skill |

### 3. Thứ tự chạy

1. **Cổng `HOI`** (mục 1) → `scripts/kiem-tra-dau-vao.sh` kiểm ba câu trả lời → dò khoá → kết nối.
   Chi tiết: `references/vao-cua.md`.
2. **B0, chỉ đọc.** Chạy trước mọi bước ghi, kể cả trước B1. Chi tiết: `references/chan-doan-may.md`.
3. **B0.5, chỉ đọc.** Hồ sơ dự án thành một bản tư vấn kiến trúc, và người dùng duyệt. Bước này chốt
   bí mật, số tiến trình, việc tách khu quản trị và chiều mở — bốn thứ phải biết trước khi ghi dòng
   đầu tiên.
   Chi tiết: `references/ho-so-du-an.md`.
4. **Chọn chế độ theo kết luận B0** — bảng ở mục 4. Không suy chế độ từ lời người dùng mô tả máy.
5. **Dựng máy `B1…B13`**, hoặc phát hành nếu máy đã dựng xong. Mục 5 là danh sách kiểm.
6. **Kiểm sau phát hành** từ ngoài và từ trong, rồi mới coi là xong. `references/kiem-sau-deploy.md`.
7. **Bàn giao hai tầng**: tám dòng trong chat, và `/srv/app/BAN-GIAO.md` ghi ra hai chỗ.
   `references/ban-giao.md`.

Lệnh nào cũng có phép kiểm đi kèm. Phép kiểm là thứ quyết định đã xong hay chưa, không phải cảm
giác chắc là ổn. Nghi máy bị chiếm thì dừng mọi bước khác và sang `references/su-co.md` ngay.

### 4. Chọn chế độ theo kết luận B0

"Kiểm tra có an toàn không", "audit", "bị hack", "nghi xâm nhập" cũng là đường vào bảng này.

| Kết quả B0 | Máy đang thế nào | Chế độ | Đọc |
|:---|:---|:---|:---|
| `SACH` | không có app nào | dựng máy | `references/quy-trinh.md` → `references/phat-hanh.md` → `references/kiem-sau-deploy.md` |
| `SACH` hoặc `LA` đã rõ | có app của bạn, cần đưa bản mới | phát hành, rồi đóng bề mặt | `references/phat-hanh.md`, rồi `references/quy-trinh.md` |
| `LA` chưa rõ | có app không phải của bạn | dừng, báo cáo, hỏi | không đi tiếp |
| `NGHI_BI_CHIEM` | có dấu hiệu bị chiếm | sự cố | `references/su-co.md`, và **không ghi gì lên máy** |
| "kiểm tra có an toàn không", "audit" | — | kiểm tra | `references/chan-doan-may.md` + `references/kiem-sau-deploy.md` |
| "bị hack", "nghi xâm nhập", "web lạ" | — | sự cố | `references/su-co.md`, không làm gì khác trước |

B0 chạy trước mọi thứ ghi và chỉ đọc, nên nó chỉ mất hai phút. Đóng bề mặt mất ba mươi phút nên
vẫn được phép hoãn — nhưng chỉ hoãn sau khi B0 nói máy không có dấu hiệu bị chiếm.

### 5. Runbook `B1…B13` — danh sách kiểm

Đúng thứ tự này. Bước nào chưa đạt phép kiểm thì không sang bước sau. Lệnh, phép kiểm và đường xử
lý khi hỏng: `references/quy-trinh.md`.

| Bước | Việc | Ai |
|:---|:---|:---|
| B0.5 | Hồ sơ dự án, sáu ranh giới, sổ bí mật, kế hoạch quyền — người dùng duyệt trước khi ghi | `agent` |
| B1 | Tạo user vận hành: nhánh có mật khẩu (`B1a`) hoặc không mật khẩu (`B1b`), chọn trước khi chạy | `root` |
| B2 | Khoá SSH bằng khoá, tắt mật khẩu — bước duy nhất có thể khoá mọi người ra ngoài | `bạn` + `root` |
| B3 | Đóng tường lửa, mặc định chặn vào | `root` |
| B4 | fail2ban cho SSH | `root` |
| B5 | Cập nhật bảo mật tự động | `root` |
| B6 | Đồng hồ NTP | `root` |
| B7 | Cài gói tối thiểu | `root` |
| B8 | Tạo user `app` và cây thư mục, gồm `/srv/app/incoming` | `root` |
| B9 | Bí mật ra khỏi repo, vào `/etc/app/app.env` `0640`, theo sổ bí mật ở B0.5 | `root` |
| B10 | nginx giai đoạn 1, chỉ cổng 80, rồi xin chứng chỉ | `root` |
| B11 | nginx đầy đủ, có TLS | `root` |
| B12 | Unit systemd cho app, chạy bằng `app` | `root` |
| B12.5 | Hạ quyền: gỡ `NOPASSWD: ALL` tạm, đặt ba luật hẹp, kiểm bằng chính `deploy` | `root` |
| B13 | Kiểm lần cuối bằng hai script | `agent` |

B13 xong thì chuyển sang bàn giao. Chưa có `/srv/app/BAN-GIAO.md` là chưa xong, kể cả khi mười bốn
bước trên đã đạt hết.

B0.5 không phải bước của runbook dựng máy: nó chạy trên máy bạn, trước khi có gì được ghi lên máy
chủ, và nó có cổng duyệt riêng. Nó nằm trong bảng này vì bỏ nó là bỏ bốn quyết định mà B8, B9, B11,
B12 đang chờ.

### 6. Bốn luật không đổi

1. **Không ghi gì lên máy chưa chạy B0.** `/etc/app/app.env` là mật khẩu database và khoá ký; máy
   đang bị chiếm thì đó là quà, không phải cấu hình.
2. **Khoá riêng và mật khẩu không bao giờ vào chat**, không vào tệp nào, không vào tham số lệnh.
   Khoá riêng không rời máy người dùng; khoá SSH không do agent tạo hộ.
3. **Phép kiểm quyết định, không phải cảm giác.** Bước chưa đạt phép kiểm thì không đi tiếp, và
   "xong" không phải khi máy chạy mà khi tệp bàn giao tồn tại.
4. **Root là chuyện của lúc dựng máy, và phải có bước hạ xuống.** Không để `NOPASSWD: ALL` nằm lại
   trên máy; không dùng `sudo` cho việc phát hành khi đã có đường hẹp. Bước hạ quyền là `B12.5`, và
   nó có phép kiểm: `sudo -n -u root true` phải trả về khác `0`.

## Từ dùng trong skill này

Sáu từ nội bộ, dùng giữa agent với tài liệu:

| Từ | Nghĩa chốt |
|:---|:---|
| bản phát hành | một thư mục mã đã build xong, không sửa sau khi tạo: `/srv/app/releases/<thời điểm>` |
| chuyển symlink | đổi `/srv/app/current` sang bản mới; tức thời, không copy, không gián đoạn |
| kiểm sức khoẻ | gọi endpoint nội bộ, phải trả 200 trong 3 giây; đây là điều kiện để giữ bản mới |
| đường lui | chuyển symlink về bản trước, restart, kiểm lại; mục tiêu dưới 30 giây |
| bề mặt tấn công | mọi cổng, đường dẫn, header, file mà người ngoài chạm tới được |
| bí mật | khoá, mật khẩu, token: chỉ tồn tại trên máy chủ, không tồn tại trong repo hay artifact |

Ba từ của bước B0.5, dùng khi nói về kiến trúc:

| Từ | Nghĩa chốt |
|:---|:---|
| ranh giới tin cậy | một chỗ dữ liệu đi từ nơi kém tin hơn sang nơi tin hơn; mỗi ranh giới phải có một chốt và một phép kiểm |
| sổ bí mật | danh sách mọi bí mật của dự án, mỗi dòng bốn câu: ai đọc, đọc lúc nào, xoay thế nào, lộ thì sao |
| kế hoạch quyền | bảng việc nào cần root, việc nào đi đường hẹp, việc nào không cần gì — kèm bước hạ quyền |

Từ dùng với người dùng là bộ khác: `references/he-thong.md` mục 5 có bảng từ điển viết bằng lời
đời thường. Nói hoặc viết cho người dùng thì dùng bộ đó, không dùng bảng này.

## Tệp kèm

**Tài liệu tham chiếu:** bảng ở mục 2 liệt kê mười bảy tệp trong `references/`; tệp thứ mười tám,
`references/templates.md`, chỉ dẫn cho bốn tệp mẫu ở dưới.

**Mẫu cấu hình** — bốn tệp, chép ra máy chủ rồi sửa chỗ đánh dấu; chi tiết từng dòng và lệnh kiểm
ở `references/templates.md`:

| Tệp | Đích trên máy chủ |
|:---|:---|
| `templates/nginx-giai-doan-1.conf` | `/etc/nginx/sites-available/app.conf`, tạm, chỉ cổng 80 |
| `templates/nginx-site.conf` | `/etc/nginx/sites-available/app.conf`, sau khi đã có chứng chỉ |
| `templates/app.service` | `/etc/systemd/system/app.service` |
| `templates/ssh-hardening.conf` | `/etc/ssh/sshd_config.d/00-hardening.conf` |

**Script** — mỗi tệp một việc, chạy được nguyên trạng:

| Tệp | Việc |
|:---|:---|
| `scripts/kiem-tra-dau-vao.sh` | mục 1: kiểm ba câu trả lời có dùng được thật không, tách `USER`/`HOST`/`CONG` |
| `scripts/chan-doan-may.sh` | B0: đọc máy lạ, kết luận `SACH` / `LA` / `NGHI_BI_CHIEM`, không ghi gì |
| `scripts/phat-hanh.sh` | phát hành: `phat-hanh.sh` (không tham số, lấy bản mới nhất trong `/srv/app/incoming`) hoặc `phat-hanh.sh <artifact.tar.gz> [sha256]`; quay lui `--quay-lui` |
| `scripts/kiem-tra-sau-deploy.sh` | sau mỗi lần phát hành: kiểm từ ngoài vào |
| `scripts/kiem-tra-may-chu.sh` | kiểm cấu hình máy từ bên trong, chạy sau `references/quy-trinh.md` và mỗi tháng |

## Examples

Ba tình huống thường gặp, và việc đầu tiên phải làm ở mỗi tình huống.

**VPS trắng, chưa có gì.** Người dùng nói "đưa web của tôi lên VPS này". Hỏi ba câu ở mục 1, chạy
`kiem-tra-dau-vao.sh`, dò khoá rồi kết nối, chạy B0 và đọc kết luận. Trong lúc đó chạy B0.5 trên máy
bạn để có bản tư vấn kiến trúc, và chốt với người dùng trước khi ghi bất cứ gì. Chỉ khi B0 trả `SACH`
và bản tư vấn đã duyệt mới đi runbook từ B1. "Máy trắng" là điều phải kiểm, không phải điều phải tin.
Xong B13 rồi B12.5 thì ghi bàn giao theo `references/ban-giao.md` — người dùng đọc tệp đó, không đọc
lại chat.

**Máy đang chạy, cần đưa bản mới.** Hỏi ba câu, dò khoá, kết nối, rồi chạy B0 trước. B0 trả `LA`
mà app trên máy không phải của bạn thì dừng và hỏi. B0 sạch thì kiểm máy đã qua
`references/quy-trinh.md` chưa bằng `scripts/kiem-tra-may-chu.sh`, rồi hỏi một câu về kiến trúc: bản
mới có thêm tiến trình, thêm bí mật, hay thêm dịch vụ ngoài nào không — ba thứ đó đổi cách dựng máy
chứ không đổi nội dung bản phát hành. Đóng gói artifact ở máy build, `scp` cả tệp `.sha256` vào
`/srv/app/incoming`, rồi `sudo -n /srv/app/bin/phat-hanh.sh` không tham số. Trượt kiểm sức khoẻ thì
script tự quay lui và thoát mã 1 — không phải chạy lại tay.

**Nghi bị xâm nhập.** Không sửa gì trước. Ghi giờ, cắt đường vào, chụp `ps`/`ss`/cron/
`authorized_keys`/`journalctl`, rồi mới xoay bí mật. Máy đã bị vào ở mức root thì dựng máy mới; sửa
máy bị chiếm là việc không có điểm kết thúc. Chi tiết: `references/su-co.md`.
