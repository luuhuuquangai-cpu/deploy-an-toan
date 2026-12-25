---
name: deploy-an-toan
version: 2
description: >
  Đánh giá trước, triển khai sau. Khám sức khoẻ VPS (tài nguyên, bề mặt, vá lỗi, dấu hiệu bị
  chiếm), chấm điểm theo lớp sản phẩm, kết luận máy có đủ chuẩn để deploy không, rồi tư vấn bốn
  đường dựng máy để người dùng chọn. Soát repo trước khi đẩy: bí mật trong code và trong lịch sử
  git, lộ database, lộ dữ liệu người dùng, lỗ hổng code, phụ thuộc lỗi thời. Chỉ triển khai sau
  khi hai cổng đánh giá có kết luận. Dùng khi người dùng nói "deploy lên VPS", "đăng nhập rồi
  deploy", "khám vps", "vps có đủ chuẩn không", "soát repo", "code có an toàn không", "có lộ bí
  mật không", "kiểm tra trước khi deploy", "audit bảo mật", "/deploy-an-toan".
metadata:
  author: Jax
  tags:
    - deploy
    - vps
    - audit
    - secrets
    - hardening
---

# Deploy an toàn — V2

Người dùng nói "đăng nhập và deploy" thì việc đầu tiên là **khám môi trường**, không phải gõ lệnh
cài đặt. Máy chưa khám là máy chưa biết ai đang ở trong; repo chưa soát là chưa biết đang đẩy cái
gì lên. Hai câu đó trả lời xong mới được ghi dòng đầu tiên lên máy chủ.

Skill này có hai mục đích, và chúng là hai cổng chặn, không phải hai lời khuyên:

1. **Khám VPS** — máy này đang là gì, đủ tài nguyên chưa, bề mặt đóng chưa, có dấu hiệu bị chiếm
   không, và **đủ chuẩn để deploy sản phẩm này chưa**. Báo cáo kết thúc bằng một bản lựa chọn: năm
   hướng sửa, mỗi hướng có cái giá, để người dùng chọn.
2. **Soát repo** — code này viết có an toàn không, có lộ bí mật, lộ database, lộ dữ liệu người
   dùng không, và cái gì phải sửa trước khi bản phát hành đầu tiên chạy.

Thứ tự không đổi được: **cửa → khám máy → soát mã → triển khai → kiểm → bàn giao.** Bản lựa chọn
nằm trong báo cáo khám, không phải một bước riêng phải đi qua.
Đổi thứ tự là mở cửa trước rồi mới lắp khoá. Hai kiểu hỏng dưới đây đều qua được phép kiểm "site
trả 200" và chỉ bị hai cổng đầu bắt: một bản phát hành đẩy kèm `dump.sql` nằm trong `public/`, và
một máy còn khoá SSH của người dùng trước trong `authorized_keys`. G1 và G2 tồn tại vì hai kiểu
đó, không phải vì một danh sách kiểm cho đẹp.

## Một lần giao việc xong khi đủ sáu thứ

1. **Báo cáo khám VPS** có điểm, kết luận, và danh sách việc phải sửa (hoặc "không có").
2. **Báo cáo soát repo** có phát hiện, mức độ, và kết luận.
3. **Bản lựa chọn đã tới tay người dùng.** Máy đủ chuẩn thì không có gì phải chọn; máy chưa đủ
   thì người dùng đã nói hướng xử lý, hoặc đã nói dừng.
4. Sản phẩm chạy, kiểm sức khoẻ đạt, kiểm bảo mật từ ngoài đạt.
5. Đường lui một lệnh, **đã thử một lần**, không phải "chắc là được".
6. `BAN-GIAO.md` tồn tại, trong đó có sổ bí mật và **sổ rủi ro đã chấp nhận**.

Thiếu thứ nào là chưa xong, kể cả khi site đã trả 200.

## Sáu cổng

| Cổng | Việc | Ghi lên máy chủ | Đọc ở đâu |
|:---|:---|:---|:---|
| `G0` | Hỏi ba câu: địa chỉ, cổng vào, dự án | không | `references/00-vao-cua.md` |
| `G1` | Khám VPS, chấm điểm 20, ra kết luận, kèm bản lựa chọn | không | `references/01-kham-vps.md`, `02-tieu-chuan.md`, `03-lua-chon.md` |
| `G2` | Soát repo, chỉ đọc, ra danh sách phát hiện | không | `references/04-soat-repo.md` |
| `G3` | Triển khai `T1…T10` | có | `references/05-trien-khai.md` |
| `G4` | Kiểm sau phát hành, từ ngoài và từ trong | không | `references/06-kiem-sau.md` |
| `G5` | Bàn giao hai tầng | có | `references/07-ban-giao.md` |

G1 và G2 chạy được song song: G1 đọc máy chủ, G2 đọc máy bạn. Cái chặn là kết luận, không phải
thứ tự chạy: **không có `G3` khi G1 hoặc G2 chưa ra kết luận.**

Nghi máy đã bị chiếm thì dừng mọi cổng khác, sang `references/08-su-co.md`, và **không ghi gì lên
máy**: `/etc/app/app.env` là mật khẩu database và khoá ký, đặt nó lên máy đang có người lạ là quà.

## G0 — ba câu, trước mọi lệnh

Vào skill là gọi `ask_user_question` **trước mọi lệnh khác**: một thẻ, ba câu, một lần gọi. Không
trình bày kế hoạch trước, không chạy `ssh` trước, không đoán theo tên dự án.

| `id` | Câu | Lựa chọn |
|:---|:---|:---|
| `vps` | "VPS cần đẩy lên là địa chỉ nào? Gõ `user@ip`, thêm `:cổng` nếu SSH khác 22. Ví dụ: `deploy@198.51.100.10`" | **không có** — ô trả lời tự do |
| `cong_vao` | "Bạn vào máy này bằng gì? Chưa rõ thì chọn `Chưa biết`." | `Khoá SSH có sẵn` · `Mật khẩu` · `Chưa biết` |
| `du_an` | "Đẩy dự án nào lên? Gõ đường dẫn tuyệt đối tới thư mục dự án, hoặc chọn thư mục đang mở." | `Dùng thư mục đang mở` · hoặc gõ đường dẫn khác |

Hai luật của thẻ, cả hai đã hỏng thật khi làm khác:

- **Câu `vps` không được có `options`.** Đặt `root@<ip>` làm nhãn lựa chọn là bẫy: người dùng bấm
  nhãn, hệ thống trả về đúng chuỗi đó, và agent có một "địa chỉ" không kết nối được.
- **Mật khẩu không nằm trong thẻ.** Không có ô nào để dán mật khẩu: thứ gõ vào thẻ nằm nguyên
  trong log phiên ở `~/.dsh/sessions/`, và mật khẩu đã vào log là phải đổi.

Câu trả lời không dùng được (rỗng, còn `<`, chỉ có `ip`) thì nói một câu đúng thứ còn thiếu rồi
dừng. Chi tiết phân tích địa chỉ, dò khoá, bốn tình huống kết nối: `references/00-vao-cua.md`.

## G1 — khám VPS

Chạy `scripts/kham-vps.sh` bằng root, **chỉ đọc**: không cài gói, không tạo thư mục, không sửa
tệp, không khởi động lại gì. Nó đọc mười nhóm, in bảng điểm 20, và ra một trong năm kết luận.

| Kết luận | Nghĩa | Được làm gì |
|:---|:---|:---|
| `DU_TIEU_CHUAN` | ≥ 18/20, không nhóm nào 0 | dựng máy hoặc phát hành theo `05-trien-khai.md` |
| `DAT_CO_DIEU_KIEN` | 14–17, không nhóm trọng yếu nào 0 | sửa danh sách ngắn (≤ 60 phút) rồi đi tiếp |
| `CHUA_DU` | dưới 14, hoặc tài nguyên dưới ngưỡng lớp sản phẩm | đưa lựa chọn `C`/`D` ở `03-lua-chon.md` |
| `KHONG_DU` | chặn cứng: OS hết hỗ trợ, đĩa gần đầy, uid 0 lạ, không có đường vào dự phòng | dựng lại máy, hoặc dừng |
| `NGHI_BI_CHIEM` | có dấu hiệu bị chiếm | `08-su-co.md`, **không ghi gì lên máy** |
| `MAY_TRANG` | máy mới dựng: không app, không dịch vụ ngoài `sshd`, chặn cứng chỉ là thứ máy mới chưa có | báo danh sách thay đổi, chờ một câu xác nhận, rồi `05-trien-khai.md` |

Điểm chỉ để tóm tắt; **chặn cứng quyết định một mình**. Máy 20/20 mà `authorized_keys` có một
khoá không ai nhận là `KHONG_DU`. Ô "không xác định được" tính 0 điểm, không tính điểm cao: không
biết không phải là an toàn.

Máy vừa tạo từ ảnh nhà cung cấp thường ra 6–10/20 vì chưa có tường lửa, chưa bật cập nhật tự
động, chưa có sao lưu. Đó là `MAY_TRANG`, không phải máy hỏng, và cũng không phải lý do dựng lại
máy: bỏ bảng năm hướng, đưa **danh sách thay đổi** rồi hỏi một câu. Danh sách, mẫu thông báo, cái
gì không lùi được: `references/09-thay-doi-tren-may.md`.

Tiêu chuẩn theo lớp sản phẩm, công thức tính đĩa và RAM, bảng hết hỗ trợ: `references/02-tieu-chuan.md`.

**Phần cuối của báo cáo là bản lựa chọn**, không phải một cổng riêng: năm hướng, mỗi hướng ghi cái
sửa được, thời gian, cái mất đi, và cái không sửa được. Máy đủ chuẩn thì bảng vẫn nằm trong báo
cáo nhưng không có câu hỏi nào chặn đường; máy chưa đủ thì hỏi **một** câu, nêu hệ quả nếu không
chọn. Skill nêu một dòng ý kiến; quyết định là của người dùng, kể cả khi họ chọn hướng rẻ hơn mức
máy cần. `references/03-lua-chon.md`.

## G2 — soát repo

Chạy `scripts/soat-repo.sh` trong thư mục dự án, **chỉ đọc**. Chín nhóm, mỗi phát hiện có mã và
mức độ:

| Mức | Nghĩa | Được làm gì |
|:---|:---|:---|
| `CHAN` | lộ bí mật đang sống, database mở ra internet, auth bị bỏ qua, debug bật ở production | **không deploy** cho tới khi sửa và xoay |
| `NANG` | thiếu rate limit ở đăng nhập, hash yếu, CORS mở, log chứa dữ liệu cá nhân | sửa trước, hoặc chấp nhận bằng văn bản |
| `THUONG` | cấu hình xấu, chưa tới mức lộ | sửa ở bản sau |
| `GHI_NHAN` | đã biết, chấp nhận | ghi vào sổ rủi ro ở `BAN-GIAO.md` |

Kết luận: `AN_TOAN` (không `CHAN`, không `NANG`) · `SUA_TRUOC` (có `NANG`) · `KHONG_DEPLOY` (có
`CHAN`). Chín nhóm, danh mục mẫu bí mật, cách đọc lịch sử git, bảng ánh xạ "phát hiện → đổi gì ở
bước triển khai": `references/04-soat-repo.md`.

Một bí mật đã vào lịch sử git thì **coi như đã lộ**: xoá khỏi code không đủ, phải xoay khoá trước
khi bản mới chạy. Đây là lý do G2 đứng trước G3 chứ không phải sau.

## G3 — triển khai

Mười bước, đúng thứ tự, bước nào chưa đạt phép kiểm thì không sang bước sau. Lệnh, phép kiểm,
hỏng thì đọc đâu: `references/05-trien-khai.md`.

Trước `T1` trên một máy chưa từng dựng: người dùng đã nhận thông báo và đã trả lời, tệp trạng thái
có `may_trang=xac-nhan` hoặc `may_trang=dong-be-mat`. Chưa có dòng đó thì `T1` chưa được chạy.

| Bước | Việc | Ai |
|:---|:---|:---|
| `T1` | Tài khoản vận hành `deploy` + khoá công khai, kiểm bằng phiên thứ hai | root |
| `T2` | Khoá SSH: tắt mật khẩu, tắt root, `AllowUsers`, fail2ban | root |
| `T3` | Tường lửa mặc định chặn vào; chỉ 22/80/443 | root |
| `T4` | Vá lỗi + cập nhật tự động + đồng hồ NTP | root |
| `T5` | Gói tối thiểu, user `app`, cây `/srv/app` gồm `incoming` | root |
| `T6` | Bí mật vào `/etc/app/app.env` `0640 root:app`; xoay cái đã lộ ở G2 | root |
| `T7` | nginx cổng 80 → chứng chỉ → cấu hình đầy đủ có TLS và chặn tệp | root |
| `T8` | Unit systemd chạy bằng `app`, có giới hạn tài nguyên | root |
| `T9` | Đóng gói artifact ở máy bạn, `sha256`, phát hành, kiểm sức khoẻ, quay lui | deploy |
| `T10` | Hạ quyền: luật sudo hẹp, bỏ `NOPASSWD: ALL`, kiểm bằng chính `deploy` | root |

Bước `T2` là bước duy nhất có thể khoá mọi người ra ngoài. Luật: mở phiên thứ hai thành công
**trước khi** đóng phiên đang mở, mỗi lần.

## G4 và G5 — kiểm rồi bàn giao

`G4` kiểm từ ngoài (mười hai phép `curl`) và từ trong (`ss`, quyền tệp, log, đĩa, điểm hardening).
Ba kết cục: giữ bản mới, quay lui, hoặc dừng và gọi người. `references/06-kiem-sau.md`.

`G5` ghi hai tầng: tám dòng trong chat, và `/srv/app/BAN-GIAO.md` — người không biết gì về server
đọc là biết máy này chạy gì, dữ liệu nằm đâu, và làm được mười việc thường ngày.
`references/07-ban-giao.md`.

## Bốn luật không đổi

1. **Không ghi gì lên máy chưa khám xong.** G1 chạy trước mọi bước ghi, kể cả trước `T1`. Máy
   đang bị chiếm thì bí mật đặt lên là quà, không phải cấu hình.
2. **Bí mật không vào chat, không vào repo, không vào artifact, không vào tham số lệnh.** Bí mật
   đã lộ thì **xoay trước** khi deploy; xoá khỏi code là dọn dấu vết, không phải sửa lỗi.
3. **Phép kiểm quyết định, không phải cảm giác.** Điểm, mã thoát, `curl` trả gì, `ss` thấy gì —
   đó là thứ nói đã xong hay chưa. "Chắc là ổn" không phải kết luận.
4. **Đánh giá trước, deploy sau, không có ngoại lệ "khách đang chờ".** Người dùng bỏ qua được một
   phát hiện, nhưng phải bằng một dòng ghi vào sổ rủi ro, không bằng im lặng.

## Từ dùng trong skill này

| Từ | Nghĩa chốt |
|:---|:---|
| khám máy | đọc máy chủ bằng script chỉ đọc, ra điểm 20 và một kết luận |
| soát mã | đọc repo bằng script chỉ đọc, ra danh sách phát hiện có mã và mức |
| chuẩn | ba lớp: đủ tài nguyên cho lớp sản phẩm, bề mặt đã đóng, có đường lùi |
| lớp sản phẩm | `L0` trang tĩnh … `L4` nhiều tenant; quyết định ngưỡng tài nguyên |
| đường dựng | một trong bốn cách đưa máy từ trạng thái hiện tại tới trạng thái đủ chuẩn |
| chặn cứng | điều kiện mà điểm số không cứu được; gặp là dừng |
| bản phát hành | thư mục mã đã build xong, không sửa sau khi tạo: `/srv/app/releases/<thời điểm>` |
| đường lui | chuyển symlink về bản trước, khởi động lại, kiểm sức khoẻ; dưới 30 giây |
| sổ rủi ro | danh sách rủi ro người dùng đã biết và chấp nhận, mỗi dòng một lý do và một mốc sửa |

## Tệp kèm

**Tài liệu tham chiếu:** mười tệp, mỗi tệp một việc.

| Tệp | Việc |
|:---|:---|
| `references/00-vao-cua.md` | ba câu, phân tích địa chỉ, dò khoá, bốn tình huống kết nối, tệp trạng thái |
| `references/01-kham-vps.md` | mười nhóm kiểm, lệnh, cách đọc, mẫu báo cáo |
| `references/02-tieu-chuan.md` | định nghĩa "đủ chuẩn", ngưỡng theo lớp sản phẩm, công thức đĩa/RAM, chặn cứng |
| `references/03-lua-chon.md` | bản lựa chọn: năm hướng, bảng giá, resize, chuyển database, khi nào hỏi |
| `references/04-soat-repo.md` | chín nhóm soát, danh mục bí mật, lịch sử git, ánh xạ sang bước triển khai |
| `references/05-trien-khai.md` | `T1…T10`: lệnh, phép kiểm, hỏng thì đọc đâu |
| `references/06-kiem-sau.md` | mười hai phép kiểm ngoài, tám phép kiểm trong, ba kết cục |
| `references/07-ban-giao.md` | `BAN-GIAO.md` tám mục, tám dòng chat, sổ rủi ro, nhịp kiểm lại |
| `references/08-su-co.md` | mất đường vào, và bảy bước khi nghi bị chiếm |
| `references/09-thay-doi-tren-may.md` | máy trắng: thông báo trước, bảng thay đổi `T1…T10`, cái gì không lùi được |

**Script** — chỉ đọc trừ `phat-hanh.sh`, chạy được nguyên trạng:

| Tệp | Việc | Mã thoát |
|:---|:---|:---|
| `scripts/kham-vps.sh` | G1: khám máy, in điểm và kết luận | `0` đủ · `10` có điều kiện · `20` chưa đủ · `30` không đủ · `40` nghi bị chiếm · `5` máy trắng · `2` lỗi |
| `scripts/soat-repo.sh` | G2: soát repo, in phát hiện và kết luận | `0` an toàn · `10` sửa trước · `30` không deploy · `2` lỗi |
| `scripts/phat-hanh.sh` | T9: phát hành bản mới trong `/srv/app/incoming`, `--quay-lui` | `0` xong · `1` hỏng, đã quay lui |

**Mẫu cấu hình** — bốn tệp, chép ra máy chủ rồi sửa chỗ đánh dấu:

| Tệp | Đích trên máy chủ |
|:---|:---|
| `templates/nginx-giai-doan-1.conf` | `/etc/nginx/sites-available/app.conf`, tạm, chỉ cổng 80 |
| `templates/nginx-site.conf` | `/etc/nginx/sites-available/app.conf`, sau khi có chứng chỉ |
| `templates/app.service` | `/etc/systemd/system/app.service` |
| `templates/ssh-hardening.conf` | `/etc/ssh/sshd_config.d/00-hardening.conf` |

## Ví dụ

**"Deploy web của tôi lên VPS này."** G0 ba câu, dò khoá, kết nối. G1 chạy trước, chỉ đọc, ra
`DAT_CO_DIEU_KIEN` kèm ba việc (bật cập nhật tự động, đóng cổng 8080, tạo đường vào dự phòng).
G2 chạy song song trên máy bạn, ra `KHONG_DEPLOY` vì `.env` có khoá thanh toán sống trong lịch sử
git. Báo cáo G1 kết thúc bằng bảng lựa chọn: ba việc của máy, và năm hướng kèm cái giá. Người dùng
chọn `A`; agent ghi `huong=A`. Xoay khoá trước, dựng máy, phát hành, kiểm, bàn giao.

**"Máy đang chạy, đẩy bản mới."** G1 trước; kết luận `DAT_CO_DIEU_KIEN`. G2 thấy `DEBUG=True`
trong cấu hình mặc định và một route `/api/users/:id` không kiểm chủ sở hữu → hai phát hiện `CHAN`.
Không deploy. Sửa, phát hành lại, kiểm, bàn giao. Nếu người dùng muốn đẩy ngay thì đó là một dòng
trong sổ rủi ro, có tên người chấp nhận và mốc sửa — không phải im lặng.

**"Khám con VPS này có ổn không."** Chỉ G1, không G0 đầy đủ (không có dự án để đẩy): hỏi địa chỉ
và cổng vào, chạy script, trình báo cáo kèm bản lựa chọn. Không hỏi "chọn hướng nào" vì người
dùng chỉ hỏi để biết; không ghi gì lên máy, không đề nghị deploy khi chưa được yêu cầu.
