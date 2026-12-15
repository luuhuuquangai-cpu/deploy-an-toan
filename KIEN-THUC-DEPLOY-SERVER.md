# Kiến thức deploy server — bản đồ, không chép lại

Tệp này là **bản đồ** kiến thức deploy của workspace này: chủ đề nào nằm ở đâu, và những gì chỉ
workspace này biết. Tài liệu gốc là skill `deploy-an-toan`; tệp này không chép lại nội dung của nó,
vì hai bản của cùng một luật là cách chắc chắn nhất để hai bản lệch nhau.

Đọc `TONG-HOP-SESSION.md` để biết kiến thức này đến từ phiên nào.

## 1. Nội dung gốc nằm ở đâu

| Chủ đề | Tệp | Nói gì |
|:---|:---|:---|
| Điều kiện "xong", thứ tự bất biến, bảng việc↔tệp, chọn chế độ theo B0, danh sách kiểm `B1…B13` | `SKILL.md` | bản đồ của cả skill: đọc ở đây trước, rồi đi theo tệp |
| Hỏi ba câu, dò khoá, bốn tình huống kết nối, mật khẩu dự phòng, tệp phiên | `references/vao-cua.md` | từ câu trả lời tới phiên SSH đầu tiên |
| B0 — chẩn đoán máy lạ, chỉ đọc | `references/chan-doan-may.md` | bảy nhóm kiểm, ba kết luận `SACH`/`LA`/`NGHI_BI_CHIEM` |
| Runbook dựng máy `B1…B13`, máy đã có app | `references/quy-trinh.md` | mỗi bước: ai làm, lệnh, phép kiểm, hỏng thì đọc đâu |
| Phát hành năm cổng A–E, artifact, symlink, quay lui | `references/phat-hanh.md` | trình tự script làm, và vì sao đổi symlink bằng hai bước |
| Kiểm sau phát hành, tám phép kiểm tay | `references/kiem-sau-deploy.md` | hai script và ba kết cục |
| Sự cố: nghi bị xâm nhập | `references/su-co.md` | bảy bước giữ bằng chứng, cắt đường vào, xoay bí mật |
| 20 lỗi bị can thiệp từ ngoài, dò route | `references/lo-hong.md` | mỗi dòng: kẻ ngoài làm gì, chốt ở đâu, kiểm bằng lệnh gì |
| Những việc không làm | `references/khong-lam.md` | 25 dòng, xếp theo nhóm, kèm hậu quả |
| Ba tầng quyền, bốn đường nâng quyền, `NOPASSWD` hẹp, nhóm + `setgid`, máy đã có app | `references/nang-quyen.md` | cơ chế; trả lời "có khoá sao vẫn hỏi mật khẩu" |
| Mất đường vào, console/noVNC, panel SSH key, cloud-init, sửa tài khoản đang dùng | `references/mat-duong-vao.md` | giữ cửa thứ hai trước khi siết, và bốn cách mở lại |
| Cây thư mục và quyền, hồ sơ cấu hình, migration, theo dõi sau phát hành | `references/cau-hinh.md` | mười ô cấu hình còn lại, và mốc "15 phút yên tĩnh" |
| Máy này là gì, viết cho người không biết server | `references/he-thong.md` | đường đi của một request, tài khoản, từ điển đời thường |
| Mười việc người vận hành tự làm | `references/van-hanh.md` | lệnh, kết quả đúng, khi nào phải gọi người |
| Bàn giao hai tầng: tám dòng chat, mẫu tám mục, năm phép kiểm | `references/ban-giao.md` | thứ còn lại sau khi phiên chat đóng |
| Đã kiểm gì, chưa kiểm gì | `references/kiem-chung.md` | đọc trước khi tin bất kỳ con số nào |
| Quy ước khi sửa script, kiểm cú pháp trên Windows, hai bản skill, cách trỏ đường dẫn | `references/quy-uoc.md` | để lần sửa sau không làm hỏng |
| Bốn tệp mẫu và đích của chúng trên máy chủ | `references/templates.md` | chép, sửa, kiểm bằng lệnh nào |

## 2. Trình tự, một dòng mỗi bước

1. Hỏi ba câu (địa chỉ VPS, cổng vào, dự án) — trước mọi lệnh.
2. Dò khoá, phân loại kết nối thành A/B/C/D.
3. **B0 chẩn đoán máy, chỉ đọc** → `SACH` / `LA` / `NGHI_BI_CHIEM`. `NGHI_BI_CHIEM` thì không ghi gì.
4. Dựng máy `B1…B13`, bước nào chưa đạt phép kiểm thì không đi tiếp.
5. Phát hành qua năm cổng A–E, kiểm sức khoẻ, tự quay lui nếu trượt.
6. Kiểm bảo mật từ ngoài và từ trong; 8 phép kiểm tay.
7. Bàn giao hai tầng: tám dòng trong chat, và `BAN-GIAO.md` ghi ra hai chỗ.

Thứ tự không đổi được: **đóng bề mặt → chạy app → kiểm chứng**. Và B0 trước mọi thứ ghi.

## 3. Những gì chỉ workspace này biết

Đây là phần không suy ra được từ tài liệu chung: kết quả đo trên máy thật, tháng 12/2026.

**Máy đích:** Ubuntu 24.04 (noble), OpenSSH 9.6p1, nginx trước Express. Ba site cùng một VPS
(`uniqlo`, `nodeflow`, `tool`), mỗi site một user dịch vụ riêng trong `/opt/<dự án>`.

**Bề mặt đo được từ ngoài:** chỉ 22/80/443 mở; quét 80 cổng thường gặp (3306, 6379, 8080, 10000,
2083, 27017…) không có cổng nào. SSH chỉ nhận khoá — thử bốn user đều trả
`Permission denied (publickey)`, không có `password` trong danh sách phương thức. TLS 1.3, chứng
chỉ Let's Encrypt cho tên miền gốc, còn 68 ngày. Không lộ `.git`, `.env`, `backup.zip`: mọi đường
dẫn lạ trả đúng trang chủ.

**Ba chỗ đã hỏng thật, và cách chúng hỏng:**

1. **Tự khoá SSH ngoài.** Tắt `PasswordAuthentication` trước khi khoá công khai nằm trong
   `authorized_keys`. Không user nào vào được, kể cả root. Đường mở lại duy nhất là console của nhà
   cung cấp. → thành `references/mat-duong-vao.md`.
2. **Tài khoản tạo bằng `--disabled-password` nhưng vẫn cấp `(ALL:ALL) ALL`.** `sudo` hỏi mật khẩu,
   và không có mật khẩu nào đúng; `su - root` là đường duy nhất. "Full quyền" không có nghĩa là
   "không cần xác thực". → thành `references/nang-quyen.md` mục 2.
3. **`NOPASSWD` cho `cat *`.** Trông vô hại nhưng `sudo cat /etc/shadow` khớp luật đó và chạy bằng
   root. → thành dòng kiểm mới trong `scripts/kiem-tra-may-chu.sh`, và mục 7 của `nang-quyen.md`.

**Hai chỗ gần hỏng, đã chặn:** `dist` của một site để `777` (ai trên máy cũng ghi được vào thư mục
nginx phục vụ) → hạ `775`; và hai dòng `PermitRootLogin` mâu thuẫn ở hai tệp `sshd` khác nhau, nơi
`sshd -t` không báo gì vì OpenSSH lấy giá trị đầu tiên gặp được.

**Lớp đăng nhập của một site (audit từ ngoài, chưa vào trong):** router `/api/v1/admin/*` tồn tại
và chặn cả cụm bằng 401 trước khi xét đường dẫn; 5 loại token giả (`alg:none`, HS256 khoá rỗng,
rác, hết hạn) đều bị từ chối; CORS không phản chiếu origin lạ; bundle frontend không có chuỗi
`admin` nào. Nhưng token phiên nằm trong `localStorage`, và chưa ai trả lời được câu "cổng admin
kiểm vai trò hay chỉ kiểm có token". Đó là hai việc còn treo, ghi ở `TONG-HOP-SESSION.md`.

## 4. Ba câu hỏi người mới hay hỏi, và câu trả lời đúng tầng

- **"Máy có khoá rồi, sao vẫn hỏi mật khẩu?"** Khoá chỉ mở cửa `sshd`. Từ user thường lên root đi
  qua PAM và `/etc/shadow`, nơi khoá SSH không có giá trị. → `nang-quyen.md` mục 2.
- **"Tôi full quyền, sao không ghi được vào thư mục web?"** Ghi file cần quyền trên file (hoặc trên
  thư mục cha khi tạo mới), không liên quan tới `sudo`. → `nang-quyen.md` mục 1.
- **"Cấp root cho nhanh thì sao?"** Thì ai giữ private key cũng là root, và nếu khoá không có
  passphrase thì "ai giữ" nghĩa là "ai copy được một tệp 399 byte". → `nang-quyen.md` mục 11.

## 5. Thứ tự ưu tiên khi chỉ có một buổi

Việc nào mua được nhiều nhất trên mỗi phút, xếp theo thứ tự này — chi tiết và lý do ở
`references/he-thong.md` mục 2.6:

1. App chạy bằng user riêng, không bằng root.
2. SSH chỉ nhận khoá, **và** có một cửa thứ hai đã kiểm trước khi tắt mật khẩu.
3. Bí mật ra khỏi repo, vào `/etc` với `0640`.
4. Tường lửa mặc định chặn vào.
5. Cập nhật bảo mật tự động, và đồng hồ NTP.
6. Bàn giao ra tệp, có cột "gỡ bằng gì".

Còn lại — ACL, nhóm theo vai trò, SELinux tự viết, container cho một dự án một người — là nghi
thức, và thứ duy nhất chúng cô lập là chính bạn.
