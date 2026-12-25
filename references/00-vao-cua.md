# G0 — vào cửa

Dùng khi: người dùng vừa yêu cầu một việc liên quan tới VPS.
Trả về: một phiên SSH mở được, và tệp trạng thái có ba giá trị đã kiểm.

Cổng này có ba câu hỏi và bốn tình huống kết nối. Nó chạy trước G1, và G1 chạy trước mọi lệnh ghi.

## 1. Ba câu, một lần gọi

**Gọi `ask_user_question` trước mọi lệnh khác** — một thẻ, ba câu. Không trình bày kế hoạch trước,
không chạy `ssh` trước, không suy địa chỉ từ README hay từ tên thư mục.

| `id` | `header` | `question` | `options` |
|:---|:---|:---|:---|
| `vps` | Địa chỉ VPS | "VPS cần đẩy lên là địa chỉ nào? Gõ `user@ip`, thêm `:cổng` nếu SSH khác 22. Ví dụ: `deploy@198.51.100.10`" | **không có** |
| `cong_vao` | Cổng vào | "Bạn vào máy này bằng gì? Chưa rõ thì chọn `Chưa biết` — tôi dò khoá trên máy bạn rồi báo lại." | `Khoá SSH có sẵn` · `Mật khẩu` · `Chưa biết` |
| `du_an` | Dự án cần đẩy | "Đẩy dự án nào lên? Gõ đường dẫn tuyệt đối tới thư mục dự án, hoặc chọn thư mục đang mở." | `Dùng thư mục đang mở` · hoặc gõ đường dẫn |

Vì sao câu `vps` không có lựa chọn: đặt `root@<ip>` làm nhãn biến một câu hỏi mở thành một nút
bấm, hệ thống trả về đúng chuỗi nhãn, và agent nhận một địa chỉ chưa từng được người dùng xác
nhận. Lựa chọn chỉ dùng cho câu có sẵn đáp án cố định.

Vì sao không có ô mật khẩu: thứ gõ vào thẻ nằm nguyên trong log phiên ở `~/.dsh/sessions/`.
Mật khẩu vào log là mật khẩu phải đổi, và đổi thì mất một vòng làm việc.

## 2. Đọc câu trả lời

Tách chuỗi `[user@]host[:port]`. Luật kiểm, theo đúng thứ tự:

| Kiểm | Không đạt thì |
|:---|:---|
| không rỗng, không còn `<`, `>`, dấu cách | hỏi lại **một** câu đúng thứ còn thiếu, rồi dừng |
| có `@`; thiếu `@` thì hỏi user (mặc định **không** lấy `root`) | một câu |
| host là IPv4, IPv6 trong `[]`, hoặc tên miền có dấu chấm | một câu |
| cổng, nếu có, là số 1–65535 | một câu |
| đường dẫn dự án tồn tại và là thư mục | một câu, kèm đường dẫn đã tìm thấy |

Không hỏi lại bằng thẻ thứ hai: thẻ thứ hai là vòng thứ hai cho cùng một thông tin, và người dùng
đã trả lời một lần. Nói đúng thứ còn thiếu rồi dừng.

Ví dụ hợp lệ: `deploy@198.51.100.10`, `ubuntu@203.0.113.7:2222`, `deploy@[2001:db8::1]`.

## 3. Dò khoá trên máy bạn

Chạy trước khi hỏi lại người dùng, vì câu trả lời nằm trên đĩa:

```
ls -1 ~/.ssh/*.pub 2>/dev/null
ls -1 ~/.ssh/id_* 2>/dev/null | grep -v '\.pub$'
ssh -G <host> 2>/dev/null | grep -i '^identityfile'
```

- Có `~/.ssh/*.pub` và tệp riêng tương ứng → tình huống `A`.
- `ssh -G` chỉ ra `IdentityFile` khác mặc định (ví dụ `~/.ssh/<tên>_ed25519`) → dùng đúng tệp đó,
  đừng đoán theo tên.
- Không có khoá nào → hỏi người dùng có muốn tạo một khoá mới **trên máy họ** hay không. Agent
  không tạo khoá hộ: khoá riêng không rời máy người dùng, và khoá do agent tạo là khoá agent giữ.

Kiểm kết nối, luôn có thời hạn và không tương tác:

```
ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new \
    -i ~/.ssh/<tệp> -p <cổng> <user>@<host> 'id; hostname'
```

`BatchMode=yes` biến "hỏi mật khẩu" thành lỗi ngay, thay vì treo chờ. Treo là kiểu hỏng tệ nhất:
không có thông tin, chỉ có thời gian trôi.

## 4. Bốn tình huống kết nối

| Tình huống | Dấu hiệu | Làm gì |
|:---|:---|:---|
| `A` khoá có sẵn, vào được | lệnh trên trả `uid=…` trong 8 giây | sang G1 |
| `B` chỉ có mật khẩu | `Permission denied (publickey)` | người dùng tự chạy `ssh-copy-id -i ~/.ssh/<tệp>.pub -p <cổng> <user>@<host>` trong terminal của họ; agent **không** nhận mật khẩu, **không** chạy lệnh có mật khẩu trong tham số |
| `C` khoá đúng nhưng cổng khác | `Connection refused` ở 22 | hỏi cổng, thử lại; không quét cổng |
| `D` không vào được bằng cách nào | hết ba cách trên | dừng, nói rõ đang thiếu gì: khoá, cổng, hay quyền vào console của nhà cung cấp |

Tình huống `B` có một biến thể hay gặp: máy chủ đã tắt `PasswordAuthentication` từ trước, và người
dùng chỉ còn console của nhà cung cấp. Đọc `08-su-co.md` mục 1 — đừng thử mật khẩu ba lần, mỗi lần
là một dòng `Failed password` trong log và một lần fail2ban đếm.

## 5. Tệp trạng thái

Mọi kết luận của các cổng sau ghi vào **một** tệp, không rải vào chat:

```
reports/<host>/trang-thai.txt
```

Mỗi dòng một khoá, ghi khi có kết quả, không ghi dự đoán:

```
luc=2026-12-23T20:40+07:00
vps=deploy@198.51.100.10:22
du_an=/home/me/du-an/web
g1=DU_TIEU_CHUAN diem=18/20 luc=2026-12-23T20:47+07:00
g2=SUA_TRUOC chan=0 nang=3 luc=2026-12-23T20:52+07:00
huong=A ly_do=may-moi ngay=2026-12-23
may_trang=xac-nhan
ban_dang_chay=2026-12-23T21-10-00Z
```

Vì sao một tệp: lần sau mở lại máy, câu hỏi đầu tiên là "máy này đã khám chưa, khám lúc nào", và
câu trả lời phải đọc được mà không phải lục lại phiên chat. Dòng `g1=` cũ hơn 7 ngày thì khám lại
trước khi deploy: máy đổi giữa hai phiên, và bản khám cũ không biết điều đó.

## 6. Khi nào bỏ qua cổng này

Chỉ một trường hợp: người dùng yêu cầu rõ ràng một việc **không chạm máy chủ** — soát một repo,
đọc một cấu hình, giải thích một lỗi. Khi đó không hỏi địa chỉ, chạy thẳng G2 hoặc trả lời câu hỏi.

Người dùng nói "deploy" mà không nói máy nào thì vẫn là ba câu. "Deploy" là việc chạm máy chủ, và
cổng này là cổng duy nhất hỏi được.

## 7. Kiểm

- Thẻ có đúng ba câu, câu `vps` không có `options`, không có ô mật khẩu.
- Phiên SSH thử bằng `BatchMode=yes` trả `uid=` trong 8 giây.
- `reports/<host>/trang-thai.txt` có ít nhất `vps=`, `du_an=`, `luc=`.

Thiếu dòng nào thì chưa sang G1.
