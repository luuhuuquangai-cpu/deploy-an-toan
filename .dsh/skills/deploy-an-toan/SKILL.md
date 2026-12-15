---
name: deploy-an-toan
description: >
  Securely deploy a web app to a Linux VPS. Always ask for the VPS address, auth method and
  project path before any plan or command. nginx, TLS, systemd, hardening, security headers,
  blocked files and backup dumps with curl checks, atomic release with one-command rollback,
  health check, incident response. Use for production deployment of Python/Node/Go/PHP apps,
  VPS setup, nginx config, server hardening, failing health check, rolling back, or auditing
  files and headers that must not be public. /deploy-an-toan.
metadata:
  author: Jax
  tags:
    - deploy
    - nginx
    - systemd
    - hardening
---

# Deploy an toàn

Một lần deploy chỉ xong khi đủ năm thứ: bản mới chạy đúng, kiểm bảo mật đạt, đường lui chỉ một
lệnh, người vận hành biết máy đang chạy bản nào, và **`/srv/app/BAN-GIAO.md` tồn tại** — một tệp
mà người không biết gì về server đọc là hiểu máy này chạy gì và tự làm được mười việc thường ngày.
Thiếu một thứ là chưa xong.

Skill này viết cho hai người đọc khác nhau, và hai người đó cần hai thứ khác nhau:

| Người đọc | Cần gì | Đọc ở đâu |
|:---|:---|:---|
| agent | thứ tự bước, lệnh, phép kiểm | file này, mục 4 |
| người vận hành | máy này là gì, tự làm được gì | `references/he-thong.md`, `references/van-hanh.md`, và `/srv/app/BAN-GIAO.md` |

Thứ tự không đổi được: đóng bề mặt trước, chạy app sau, kiểm chứng cuối. Đưa app lên máy chưa
đóng bề mặt là mở cửa trước rồi mới lắp khoá.

## Instructions

**Làm ngay khi vào skill:** gọi `ask_user_question` với ba câu ở mục 2 — địa chỉ VPS, cổng vào (khoá, mật khẩu, hay chưa có gì), dự án cần đẩy. **Không trình bày kế hoạch, không liệt kê bước, không chạy lệnh** trước khi có ba câu trả lời. Mỗi môi trường là một cấu hình khác nhau; đoán thì deploy sai.

Khi người dùng hỏi file và header nào không được công khai, hoặc xin lệnh curl kiểm tra, nạp skill rồi đọc mục 3 và `scripts/kiem-tra-sau-deploy.sh`.

Đây là quy trình, không phải danh sách gợi ý. Đọc theo thứ tự, làm xong bước nào kiểm bước đó:

1. Mục 1–2: hỏi ba câu, kiểm câu trả lời, dò khoá, mở phiên làm việc. Chưa có địa chỉ VPS thật
   thì dừng. Xong thì chạy B0 (mục 2.6) — chỉ đọc, và là thứ quyết định chế độ.
2. Mục 3: bảng 18 lỗi bị can thiệp từ ngoài, và chốt ở tầng nào. Đọc trước khi dựng máy.
3. Mục 4–5: dựng máy theo runbook `B1…B13`, mỗi bước có lệnh, phép kiểm, và ai làm. Bước nào
   chưa đạt phép kiểm thì không đi tiếp.
4. Mục 6: phát hành qua năm cổng A–E, dùng `scripts/phat-hanh.sh`.
5. Mục 7–8: kiểm bảo mật bắt buộc, rồi mới coi là xong. Quay lui khi kiểm trượt.
6. Mục 9–10: xử lý sự cố, và những việc không được làm.
7. Mục 11: tệp kèm.
8. Mục 12: bàn giao hai tầng — tám dòng trong chat, và `/srv/app/BAN-GIAO.md` ghi ra hai chỗ.
   Đây là bước cuối, không phải bước phụ: người dùng đọc tệp đó để hiểu máy, không đọc lại chat.
9. Mục 13: ràng buộc 4S khi sửa script.

Lệnh nào cũng có phép kiểm đi kèm. Phép kiểm là thứ quyết định đã xong hay chưa, không phải cảm
giác chắc là ổn.

## 0. Từ dùng trong skill này

| Từ | Nghĩa chốt |
|:---|:---|
| bản phát hành | một thư mục mã đã build xong, không sửa sau khi tạo: `/srv/app/releases/<thời điểm>` |
| chuyển symlink | đổi `/srv/app/current` sang bản mới; tức thời, không copy, không gián đoạn |
| kiểm sức khoẻ | gọi endpoint nội bộ, phải trả 200 trong 3 giây; đây là điều kiện để giữ bản mới |
| đường lui | chuyển symlink về bản trước, restart, kiểm lại; mục tiêu dưới 30 giây |
| bề mặt tấn công | mọi cổng, đường dẫn, header, file mà người ngoài chạm tới được |
| bí mật | khoá, mật khẩu, token: chỉ tồn tại trên máy chủ, không tồn tại trong repo hay artifact |

Sáu từ trên là từ nội bộ, dùng giữa agent với tài liệu. Từ dùng với người dùng là bộ khác:
`references/he-thong.md` mục 5 có bảng từ điển viết bằng lời đời thường. Nói hoặc viết cho người
dùng thì dùng bộ đó, không dùng bảng này.

## 1. Chọn chế độ

Chế độ suy ra từ **kết quả B0** (mục 2.6), không suy ra từ lời người dùng mô tả máy. Người mua VPS
thường nhận một máy đã có bảng điều khiển, một app cũ, hoặc một khoá SSH họ không biết — "máy
trắng, mới mua" là điều phải kiểm, không phải điều phải tin.

| Kết quả B0 | Máy đang thế nào | Chế độ | Đọc mục |
|:---|:---|:---|:---|
| `SACH` | không có app nào | dựng máy | 4 → 5 → 6 → 7 |
| `SACH` hoặc `LA` đã rõ | có app của bạn, cần đưa bản mới | phát hành, rồi đóng bề mặt | 5 → 6 → 7, rồi 4 |
| `LA` chưa rõ | có app không phải của bạn | dừng, báo cáo, hỏi | không đi tiếp |
| `NGHI_BI_CHIEM` | có dấu hiệu bị chiếm | sự cố | 9, và **không ghi gì lên máy** |
| "kiểm tra có an toàn không", "audit" | — | kiểm tra | 2.6 + 7 + `scripts/kiem-tra-may-chu.sh` |
| "bị hack", "nghi xâm nhập", "web lạ" | — | sự cố | 9, không làm gì khác trước |

B0 chạy trước mọi thứ ghi và chỉ đọc, nên nó chỉ mất hai phút. Đóng bề mặt mất ba mươi phút nên
vẫn được phép hoãn — nhưng chỉ hoãn sau khi B0 nói máy không có dấu hiệu bị chiếm.

Máy chưa chẩn đoán mà đã nhận `/etc/app/app.env` là máy đã nhận mật khẩu database và khoá ký. Nếu
nó đang bị chiếm thì thứ vừa đặt lên là quà, không phải cấu hình.

## 2. Cổng `HOI` — hỏi ngay, hỏi một lần, bằng thẻ

Vào skill là **gọi `ask_user_question` trước mọi lệnh khác**. Đây là thứ người dùng thấy: một thẻ
ba câu hỏi trong giao diện. Ba câu, một lần gọi, không hỏi lẻ từng câu, không hỏi lại câu đã có
câu trả lời.

| `id` | `header` | `question` | `options` |
|:---|:---|:---|:---|
| `vps` | Địa chỉ VPS | "VPS cần đẩy lên là địa chỉ nào? Gõ `user@ip`, thêm `:cổng` nếu SSH khác 22. Ví dụ: `deploy@198.51.100.10`" | **không có** — ô trả lời tự do |
| `cong_vao` | Cổng vào | "Bạn vào máy này bằng gì? Chưa rõ thì chọn `Chưa biết` — tôi dò khoá trên máy bạn rồi báo lại." | `Khoá SSH có sẵn` — đã có khoá, tôi tự dò đường dẫn · `Mật khẩu` — dùng một lần để cài khoá rồi thôi · `Chưa biết` — tôi dò `~/.ssh` rồi báo lại |
| `du_an` | Dự án cần đẩy | "Đẩy dự án nào lên? Gõ đường dẫn tuyệt đối tới thư mục dự án, hoặc chọn thư mục đang mở." | `Dùng thư mục đang mở` — chính workspace này · **hoặc gõ** một đường dẫn khác |

**Mật khẩu không nằm trong thẻ.** Không có ô nào để người dùng dán mật khẩu vào chat: thứ gõ vào
thẻ nằm nguyên trong log phiên ở `~/.dsh/sessions/`, và mật khẩu đã vào log là mật khẩu phải đổi.
Đường mật khẩu ở mục 2.4 là đường dự phòng có cảnh báo, không phải đường mặc định.

Câu `vps` **không được có `options`**. Đặt `root@<ip>` làm nhãn lựa chọn là bẫy đã thử và đã hỏng:
người dùng bấm vào nhãn, hệ thống trả về đúng chuỗi `root@<ip>`, và agent có một "địa chỉ" không
kết nối được. Lựa chọn chỉ dùng cho câu hỏi có sẵn đáp án cố định; câu cần giá trị thật thì để
trống cho người dùng gõ.

### 2.0 Câu trả lời không dùng được

Kiểm từng giá trị trước khi dùng, và coi là **thiếu** nếu rơi vào một trong ba trường hợp:

- chứa `<` hoặc `>` — người dùng bấm vào chỗ mẫu chứ chưa gõ địa chỉ thật
- rỗng, hoặc chỉ có `ip`, `host`, `user`, `đường dẫn`
- `cong_vao` là chuỗi ngoài ba lựa chọn — không đoán ý, coi như `Chưa biết` và dò khoá

Giá trị không dùng được thì **không hỏi lại bằng thẻ thứ hai**. Nói một câu đúng thứ còn thiếu và
dừng:
```
Thiếu địa chỉ thật: câu trả lời là "root@<ip>". Gõ lại giúp tôi, ví dụ: root@198.51.100.10
```
Không đoán IP, không tự chọn thư mục, không lấy IP của máy đang chạy thay cho VPS.

Bỏ trống không phải là đồng ý. Không có `vps` thì không có gì để kết nối, và im lặng không phải
là "cứ làm đi".

### 2.1 Xử lý câu trả lời

1. **Kiểm ba câu trả lời bằng script, đừng tự tách chuỗi bằng mắt:**
   ```
   bash scripts/kiem-tra-dau-vao.sh --vps "<vps>" --du-an "<du_an>" --xac-thuc "<cong_vao>" --thu-muc-mo "$HOME"
   ```
   Ra `KET_QUA=du-thong-tin` và các dòng `USER=`, `HOST=`, `CONG=`, `DU_AN=` thì mới đi tiếp.
   Dòng `KHOA_SSH=<n>` là số khoá công khai đếm được trong `~/.ssh` — chỉ để biết nên dò tiếp hay
   chuyển thẳng sang tình huống D ở mục 2.3.
   Ra `KET_QUA=thieu-thong-tin` kèm dòng `KHONG_DUNG` thì đọc lý do, nói lại một câu, dừng.
   Script bắt đúng ba kiểu hỏng hay gặp: chuỗi mẫu còn nguyên (`root@<ip>`), đường dẫn không có
   thật, và cổng ngoài dải 1–65535. Không có `user@` thì nó tự đặt `deploy` và in dòng `MAC_DINH`
   để bạn nói lại với người dùng.
2. **Dò khoá rồi kết nối, theo thứ tự ở mục 2.2 và 2.3.** Không đoán đường dẫn khoá, không thử
   mật khẩu để "xem có vào được không": mục 2.2 dò khoá có sẵn, mục 2.3 thử kết nối và phân loại
   lỗi thành một trong bốn tình huống. Tình huống nào cũng có đường đi tiếp; không có đường nào
   là "hỏi lại câu vừa trả lời".
3. **Đường dẫn dự án:** script đã kiểm thư mục có thật và in đường dẫn tuyệt đối. Vẫn phải xem nó
   có phải dự án không: có tệp khai báo phụ thuộc (package.json, pyproject.toml, go.mod, composer.json), hoặc
   index.html. Không có gì trong số đó thì hỏi lại đường dẫn, đừng đóng gói thư mục cha.
4. **Ghi phiên, không ghi bí mật:** lưu tệp phiên vào đường dẫn đã có trong `.gitignore`. Không có
   mật khẩu, không có khoá riêng tư. Lần chạy sau thấy tệp thì hiện lại và hỏi **một** câu xác
   nhận, không hỏi lại ba câu. Nội dung tệp:
   ```
   vps=deploy@198.51.100.10:22
   cong_vao=khoa
   can_huong_dan=khong
   du_an=/duong/dan/du-an
   che_do=dung-may
   mo_luc=2026-12-13T14:02:11+07:00
   buoc_da_xong=B1,B2,B3
   buoc_dang_lam=B4
   bang_chung=B2:sshd -T ra no/no/no; B3:ufw dung 4 luat
   quyet_dinh=cong_noi_bo=3082; giu_ban=5; mui_gio=Asia/Saigon; domain=vidu.example
   ```
   Ba dòng `buoc_da_xong`, `bang_chung`, `quyet_dinh` là bắt buộc, không phải tuỳ chọn: phiên đứt
   giữa lúc dựng máy mà thiếu chúng thì lần sau chạy lại bước đã xong và ăn lỗi `user already
   exists`, còn người dùng thì không biết cái nào đã làm rồi. Cập nhật ngay khi bước đó xong, một
   dòng, không để dồn tới cuối phiên.

   `cong_vao` ghi tình huống A–D ở mục 2.3, không ghi lời người dùng chọn. `can_huong_dan=co` khi
   người dùng ở tình huống C hoặc D, hoặc khi họ hỏi ngược lại một khái niệm cơ bản. Dòng này là
   thứ để lần sau không phải dò lại từ đầu, và để biết phiên đó cần kèm người dùng ở mức nào.

5. **Chẩn đoán máy trước khi ghi bất cứ thứ gì:** chạy B0 ở mục 2.6, đọc kết luận, **rồi mới**
   chọn chế độ theo bảng ở mục 1. Chưa có kết luận B0 thì chưa có chế độ, và tuyệt đối chưa ghi gì
   lên máy.

### 2.2 Dò khoá: khoá ở đâu, khoá nào, dùng được không

"Khoá SSH có sẵn" không phải câu trả lời dùng được: nó không nói khoá nào, ở đâu, có passphrase
không, và `~/.ssh/config` có ghi đè gì không. Agent tự dò, không hỏi người dùng đường dẫn.

```
ls -la ~/.ssh/                                              # Windows: C:\Users\<tên>\.ssh
ssh -G <host> | grep -Ei '^(identityfile|port|user|proxyjump|hostname) '
ssh-add -l 2>&1
```

Ba thứ phải đọc ra, và cả ba đều đổi cách kết nối:

1. **Khoá nào có mặt** — private key (`id_ed25519`, `id_rsa`, tên khác) và `.pub` đi kèm.
2. **Cấu hình ghi đè gì** — `ssh -G` in ra giá trị cuối cùng sau khi đọc `~/.ssh/config`. Cổng ở
   đây **thắng** cổng trong câu trả lời `vps`. Lệch nhau thì nói một dòng và dùng cổng của `ssh -G`.
3. **Agent đang giữ khoá nào** — `ssh-add -l` rỗng nghĩa là khoá có passphrase sẽ không dùng được ở
   chế độ `BatchMode`.

Không có `~/.ssh`, hoặc không có private key nào: chuyển thẳng mục 2.3, tình huống C hoặc D. Không
đoán, không tạo khoá hộ.

### 2.3 Bốn tình huống, và khi nào phải kèm người dùng

Thử kết nối bằng khoá vừa dò, `IdentitiesOnly=yes` để không thử nhầm khoá khác:

```
ssh -o BatchMode=yes -o IdentitiesOnly=yes -i <khoá> -o ConnectTimeout=8 -p <cổng> <user>@<host> \
  'id; lsb_release -ds 2>/dev/null; uname -r'
```

| # | Tình huống | Dấu hiệu | Agent làm | Kèm người dùng |
|:--|:---|:---|:---|:---|
| A | có khoá, dùng được | lệnh trên trả `uid=` và tên máy | đi tiếp mục 2.6 | không |
| B | có khoá, agent chưa nạp | `Permission denied (publickey)` và `ssh-add -l` rỗng | đưa **một** lệnh `ssh-add` | một câu, không phải bài giảng |
| C | có mật khẩu, chưa có khoá | chọn `Mật khẩu`, hoặc không khoá nào vào được | đưa lệnh `ssh-copy-id` để người dùng tự chạy | có, ba dòng |
| D | chưa có gì | chọn `Chưa biết`, `~/.ssh` rỗng | hướng dẫn tạo khoá rồi cài lên | **có, đầy đủ** |

"Kèm người dùng" nghĩa là mỗi lần một lệnh: đưa đúng một khối để dán, chờ họ dán kết quả, rồi mới
đi bước sau. Không đưa cả quy trình mười lệnh rồi hỏi "xong chưa".

Hai luật không đổi được:

- **Khoá riêng không bao giờ rời máy người dùng.** Người dùng dán private key vào chat thì từ chối,
  một dòng, không thương lượng. Việc duy nhất cần làm là khoá công khai nằm trong
  `~/.ssh/authorized_keys` của máy chủ.
- **Không tạo khoá hộ.** Khoá tạo trên máy agent là khoá người dùng không giữ, và lần sau họ lại
  không vào được máy của chính họ.

Lệnh cho từng tình huống, đưa nguyên khối để người dùng dán:

```
# B — khoá có passphrase, nạp vào agent rồi thử lại
ssh-add ~/.ssh/<khoá>

# C — người dùng tự chạy trong terminal của họ, mật khẩu không đi qua chat
ssh-copy-id -p <cổng> <user>@<host>

# D — chưa có khoá: tạo mới, rồi cài lên máy chủ
ssh-keygen -t ed25519 -C "<ghi chú>" -f ~/.ssh/id_ed25519
```

Tình huống C xong thì người dùng dán lại đúng dòng cuối (`Number of key(s) added: 1`), agent kiểm
lại bằng `BatchMode` rồi đi tiếp. Tình huống D mà chưa có mật khẩu thì khoá công khai được cài qua
bảng điều khiển của nhà cung cấp — đó là bước duy nhất trong skill này người dùng phải làm ở giao
diện web.

### 2.4 Mật khẩu: đường dự phòng, có cảnh báo

Chỉ dùng khi tình huống C mà người dùng không chạy được `ssh-copy-id` — máy họ không có OpenSSH
client, hoặc họ không mở được terminal.

Trước khi nhận, nói đúng một câu: mật khẩu gõ vào đây sẽ nằm trong log phiên ở
`~/.dsh/sessions/`, và nên đổi sau khi khoá đã cài xong. Người dùng đồng ý thì mới hỏi.

Sau đó vẫn theo ba luật cũ:

- Không đưa mật khẩu vào tham số lệnh (`sshpass -p '...'`, `echo '...' | ssh`): nó nằm trong lịch
  sử shell và trong `ps` của mọi user trên máy đang chạy lệnh.
- Không ghi mật khẩu vào file nào, kể cả file phiên, kể cả deploy.log, kể cả câu trả lời cho
  người dùng. Nhắc lại mật khẩu trong báo cáo cũng là rò rỉ.
- `BatchMode` phải bật ở mọi lệnh `ssh` sau bước này. Nó làm lệnh **thất bại thay vì treo** chờ gõ
  mật khẩu — treo im lặng là kiểu hỏng tệ nhất trong một script tự động.

Cài khoá xong mà vẫn vào được bằng mật khẩu là chưa xong: phải tắt `PasswordAuthentication` theo
B2, rồi kiểm lại. Mật khẩu sai: báo một dòng, xin lại **một** lần; sai lần nữa thì dừng, đề nghị
dùng khoá SSH hoặc vào bằng bảng điều khiển của nhà cung cấp.

### 2.5 Hồ sơ cấu hình

Bảng mười ô và giá trị mặc định: `references/cau-hinh.md`. Không dồn vào thẻ hỏi.

Khi người dùng hỏi những câu dưới đây, đọc `references/he-thong.md` mục 2 rồi trả lời bằng ngôn ngữ
của họ, không bằng tên tài khoản suông:

- "có cần tách tài khoản, tách nhóm không?" — luật là một tài khoản cho một ranh giới tin cậy,
  không phải một tài khoản cho một service. Tách khi hai bên không được đọc dữ liệu của nhau;
  không tách khi chúng vốn dùng chung một database;
- "app chạy bằng user nào?" — bằng `app`, không bao giờ bằng `root`, và nói kèm hậu quả: một lỗi
  trong app thành sự cố nhỏ thay vì mất máy;
- "có cần làm thêm X cho an toàn không?" — trả lời theo thứ tự ưu tiên ở mục 2.6 của tệp đó, và nói
  thẳng cái nào không đáng làm ở quy mô một người.

Không tự thêm tầng phân quyền mà người dùng không hỏi. Một dự án của một người cần đúng `root`,
`deploy`, `app`, và hai nhóm có sẵn.

### 2.6 B0 — chẩn đoán máy, chỉ đọc

Chạy trước **mọi** bước ghi, kể cả trước B1. Đưa script lên máy rồi chạy bằng root:

```
scp scripts/chan-doan-may.sh <user>@<host>:/tmp/
ssh -t <user>@<host> 'sudo bash /tmp/chan-doan-may.sh'
```

Script chỉ đọc: không cài gói, không tạo thư mục, không sửa tệp, không đổi cấu hình, không khởi
động lại gì. Nó không giả định `/srv/app` hay service `app` tồn tại — đó là điểm khác với
`scripts/kiem-tra-may-chu.sh`, script kia chấm điểm một máy do skill này dựng nên.

Bảy nhóm nó in ra:

| Nhóm | Kiểm gì | Vì sao phải biết trước |
|:--|:---|:---|
| 1 | bản phân phối, kernel, RAM, ảo hoá, ngày cài | biết đang nói chuyện với máy nào |
| 2 | user có shell, nhóm sudo, `authorized_keys` của mọi user | một khoá lạ ở đây là cửa hậu, và mình đang định thêm khoá thứ hai |
| 3 | unit đang chạy, unit lỗi, cổng đang nghe | biết ai đang giữ 80/443 trước khi dựng nginx |
| 4 | cron của mọi user, `/etc/cron.d`, timer | chỗ kinh điển để cài lại sau khi bị chiếm |
| 5 | dấu hiệu bị chiếm: tiến trình chạy từ `/tmp`, setuid lạ, uid 0 thứ hai, `ld.so.preload`, đào tiền mã hoá | nhóm quyết định có được đặt bí mật lên máy hay không |
| 6 | site nginx đang bật, database có sẵn, `/srv/app` có sẵn | biết cái gì sẽ đụng nhau |
| 7 | dung lượng đĩa và inode | đầy đĩa là app chết sau ba tuần, và không ai nhớ ra để kiểm |

Ba kết luận, mỗi kết luận mở một đường khác nhau:

| Kết luận | Nghĩa | Được làm gì |
|:---|:---|:---|
| `SACH` | không có dấu hiệu bị chiếm, không có app lạ | dựng máy theo B1…B13 |
| `LA` | có app hoặc user chưa rõ nguồn gốc | dừng, báo từng dòng, hỏi trước khi ghi |
| `NGHI_BI_CHIEM` | có dấu hiệu ở nhóm 5 | **không ghi gì lên máy**, chuyển mục 9 |

Luật tuyệt đối: mã thoát khác 0 thì **không** chạy B1. Kết luận `NGHI_BI_CHIEM` mà vẫn đặt
`/etc/app/app.env` lên máy là trao mật khẩu database và khoá ký cho người đang ở trong máy. Máy bị
chiếm ở mức root thì không sửa được cho sạch — dựng máy mới, đừng deploy lên máy cũ.

Ghi kết luận vào tệp phiên (`bang_chung=B0:SACH ...`) cùng vài con số đã đọc, để lần sau không phải
chạy lại và để biết máy đã đổi gì giữa hai phiên.

## 3. Hai mươi lỗi hay bị can thiệp từ ngoài

Bảng đầy đủ 20 dòng nằm ở `references/lo-hong-va-su-co.md`: mỗi dòng nói kẻ ngoài làm được gì,
chốt ở tầng nào, và kiểm bằng lệnh gì. Đọc bảng đó khi dựng máy (mục 4), khi kiểm sau deploy
(mục 7), và khi truy nguyên sự cố.

Ba nhóm đáng nhớ nhất, vì chúng là cửa vào của phần lớn vụ việc:

- thứ nằm trong webroot mà không nên nằm đó: `.git/`, `.env`, `*.bak`, `*.sql`, `*.zip`
- thứ chạy được mà không nên chạy được: tệp người dùng upload, mã app chạy bằng root
- thứ nghe ra ngoài mà không nên nghe ra ngoài: DB, Redis, cổng nội bộ, cổng quản trị

## 4. Dựng máy từ số 0 — runbook B1…B13

Mười ba bước, đúng thứ tự này. Mỗi bước ghi bốn thứ: ai làm, lệnh, phép kiểm, hỏng thì đọc ở đâu.
Bước nào chưa đạt phép kiểm thì không sang bước sau. Mã bước được dùng lại ở các tài liệu khác,
nên không đổi số.

| Ký hiệu | Nghĩa |
|:---|:---|
| `agent` | agent tự chạy bằng user `deploy`, không cần thêm quyền |
| `root` | phải qua `sudo`; đây là quyền của máy, không phải quyền của agent |
| `bạn` | người dùng phải làm: mua tên miền, trỏ DNS, mở quyền truy cập, xác nhận |

`sudo` trong phiên SSH không có TTY sẽ đòi mật khẩu rồi treo tới hết giờ. Gặp cảnh đó thì dùng
`ssh -t` để có TTY, hoặc xin một luật `NOPASSWD` hẹp đúng lệnh cần. Không lặp lại lệnh treo để
"thử lại" — mỗi lần treo là một lần chờ vô ích và không có thông tin mới.

Trước khi chọn cách nâng quyền nào, đọc `references/nang-quyen.md`: ba tầng quyền (khoá SSH ≠ `sudo`
≠ quyền file), bốn đường từ hẹp tới rộng, và vì sao `NOPASSWD` cho `cat *` tương đương quyền root.

**B1 — Tạo user vận hành, cấm root đăng nhập.** `root`

```
adduser --disabled-password --gecos "" deploy
usermod -aG sudo deploy
```

Kiểm: `id deploy` có nhóm `sudo`.
Hỏng: `adduser` báo user đã tồn tại nghĩa là phiên trước đã làm bước này. Đọc `buoc_da_xong`
trong tệp phiên trước khi làm lại.

`--disabled-password` là lựa chọn **có hậu quả**: tài khoản không có mật khẩu trong `/etc/shadow`,
nên `sudo` hỏi mật khẩu và mọi mật khẩu đều sai — kể cả mật khẩu root. Phải chọn một trong hai, và
nói ra với người dùng ngay ở bước này: hoặc đặt mật khẩu cho tài khoản (`passwd deploy`), hoặc đi
đường không cần `sudo` (nhóm ghi, hoặc `NOPASSWD` hẹp). Bốn đường và giá của từng đường:
`references/nang-quyen.md`.

**B2 — Khoá SSH bằng khoá, tắt mật khẩu.** `bạn` + `root`

Bước này là bước duy nhất trong skill có thể **khoá mọi người ra ngoài máy**. Thứ tự không đổi được:

1. `ssh-copy-id` khoá công khai cho user sẽ dùng, từ máy của bạn.
2. Kiểm bằng đúng khoá đó, đúng user đó:
   `ssh -o BatchMode=yes -o IdentitiesOnly=yes -i ~/.ssh/<khoá> deploy@IP 'id'` phải ra `uid=`.
   **Chưa ra `uid=` thì dừng, chưa được làm bước 3.**
3. Mở một phiên SSH thứ hai, để nguyên.
4. Đặt `/etc/ssh/sshd_config.d/00-hardening.conf` (mẫu: `templates/ssh-hardening.conf`), rồi:

```
sshd -t && systemctl reload ssh
sshd -T | grep -Ei '^(passwordauthentication|permitrootlogin|kbdinteractiveauthentication|allowusers)'
```

5. Mở phiên **thứ ba** bằng khoá sau khi reload. Ra được `uid=` thì mới đóng phiên cũ.

Kiểm: ba dòng đầu ra `no`, `no`, `no`, và `allowusers` có tên user của bạn.

Hỏng: `sshd -t` báo lỗi là cấu hình chưa được nạp, nên phiên hiện tại vẫn an toàn — sửa file rồi
chạy lại, đừng reload bằng `systemctl restart` khi `-t` còn đỏ.

Hỏng nặng hơn, và đã xảy ra thật: tắt `PasswordAuthentication` khi khoá **chưa** nằm trong
`authorized_keys`. Dấu hiệu là `Permission denied (publickey)` cho mọi user, và
`BadAuthenticationType: allowed types: ['publickey']` khi thử bằng mật khẩu. Lúc đó không còn đường
vào qua SSH — đọc `references/mat-duong-vao.md` trước khi làm bất cứ gì khác.

**B3 — Đóng tường lửa, mặc định chặn vào.** `root`

```
ufw default deny incoming
ufw default allow outgoing
ufw allow from <IP quản trị> to any port 22 proto tcp
ufw allow 80,443/tcp
ufw enable
```

Kiểm: `ufw status verbose` ra `Default: deny (incoming), allow (outgoing)` và đúng bốn luật.
Hỏng: bật `ufw enable` qua SSH mà quên luật 22 là tự khoá mình ra ngoài. Cổng 22 mở cho mọi IP
khi IP quản trị động, nhưng phải làm B4 trước khi mở rộng như vậy.

**B4 — fail2ban cho SSH.** `root`

```
apt install -y fail2ban
printf '[sshd]\nenabled = true\nmaxretry = 4\nfindtime = 10m\nbantime = 1h\n' \
  > /etc/fail2ban/jail.d/sshd.local
systemctl enable --now fail2ban
```

Kiểm: `fail2ban-client status sshd` có mục `Currently banned`.
Hỏng: dịch vụ tên `ssh` hay `sshd` khác nhau giữa các bản Ubuntu. `systemctl list-units --type=service
| grep -i ssh` để biết tên thật, rồi sửa `[sshd]` cho khớp.

**B5 — Cập nhật bảo mật tự động.** `root`

```
apt install -y unattended-upgrades
dpkg-reconfigure -plow unattended-upgrades
```

Kiểm: `apt-config dump APT::Periodic::Unattended-Upgrade` ra `"1"`. Đặt
`Unattended-Upgrade::Automatic-Reboot "false"` và tự hẹn giờ khởi động lại, vì reboot tự động
giữa đêm làm app chết mà không ai biết.

**B6 — Đồng hồ.** `root`

```
timedatectl set-ntp true
```

Kiểm: `timedatectl show -p NTPSynchronized --value` ra `yes`. Lệch giờ làm chứng chỉ và
chữ ký token sai, và làm log không đối chiếu được.

**B7 — Cài gói tối thiểu.** `root`

nginx, runtime, `curl`, `fail2ban`, `unattended-upgrades`, `certbot`. Không cài trình biên dịch,
không cài `git` nếu không cần kéo mã trên máy chủ.
Hỏng: mỗi gói thêm là một bề mặt thêm. Thấy mình đang cài `build-essential` để "cho chắc" là dấu
hiệu build đang chạy sai chỗ — build ở máy bạn hoặc ở CI.

**B8 — Tạo user app và cây thư mục.** `root`

`--user-group` là bắt buộc: thiếu nó thì trên máy có `USERGROUPS_ENAB no`, nhóm `app` không được
tạo và mọi lệnh `-g app` ngay dưới sẽ hỏng.

```
useradd --system --user-group --home-dir /srv/app --shell /usr/sbin/nologin app
install -d -o root -g app -m 0755 /srv/app /srv/app/releases
install -d -o app  -g app -m 0750 /srv/app/shared /srv/app/shared/uploads /var/lib/app
install -d -o app  -g adm -m 0750 /var/log/app
install -d -o root -g app -m 0755 /etc/app
```

Kiểm: `getent group app` phải có; `ls -ld /srv/app /srv/app/releases /etc/app` đúng chủ và
quyền như trên.
Hỏng: `install -d` trên thư mục đã tồn tại thì không đổi chủ cũ. Muốn sửa quyền đã lỡ đặt thì
`chown`/`chmod` tường minh, đừng chạy lại `install -d` rồi tưởng đã đổi.

**B9 — Bí mật ra khỏi repo, vào file.** `root`

```
install -o root -g app -m 0640 /dev/null /etc/app/app.env
```

Nội dung file là các dòng `KHOÁ=giá_trị`. Kiểm: `stat -c '%a %U:%G' /etc/app/app.env` ra
`640 root:app`; `git -C <repo> grep -nE 'SECRET|PASSWORD|PRIVATE KEY'` không ra gì.
Hỏng: ghi bằng `cat > /etc/app/app.env` sẽ bị từ chối hoặc để lại file `root:root 0600`, và app
đọc không được. Dùng `sudo install -m 0640 -o root -g app /tmp/app.env /etc/app/app.env` để đặt
đúng chủ trong một lệnh.

**B10 — Dựng nginx giai đoạn 1, chỉ cổng 80, rồi xin chứng chỉ.** `root`

Phải theo thứ tự này: `certbot --webroot` cần đọc được file thử qua cổng 80, mà khối TLS thì chưa
dựng được vì chưa có chứng chỉ. Vì vậy cổng 80 trước, chứng chỉ sau, TLS cuối.

```
sudo install -o root -g root -m 0644 templates/nginx-giai-doan-1.conf \
  /etc/nginx/sites-available/app.conf
sudo ln -sfn /etc/nginx/sites-available/app.conf /etc/nginx/sites-enabled/app.conf
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t && sudo systemctl reload nginx
```

Kiểm giai đoạn 1 trước khi xin chứng chỉ — bỏ qua bước này là chờ 10 phút rồi mới thấy lỗi
`unauthorized` khó hiểu:

```
install -d /var/www/html/.well-known/acme-challenge
echo phe-thu >/var/www/html/.well-known/acme-challenge/phe-thu
curl -s http://vidu.example/.well-known/acme-challenge/phe-thu    # phải in ra: phe-thu
```

Ra đúng `phe-thu` thì mới xin chứng chỉ:

```
certbot certonly --webroot -w /var/www/html \
  -d vidu.example -d www.vidu.example --agree-tos -m admin@example.com
certbot renew --dry-run
```

Kiểm: `openssl s_client -connect vidu.example:443 -servername vidu.example </dev/null 2>/dev/null \
| openssl x509 -noout -enddate` ra ngày hết hạn còn hơn 60 ngày; `renew --dry-run` chạy sạch;
`systemctl list-timers | grep certbot` có mục.
Hỏng: `curl` không ra `phe-thu` thì **dừng**, đừng xin chứng chỉ. Nguyên nhân thường là DNS chưa
trỏ về máy này, hoặc `server_name` trong file không khớp tên miền đang gọi.

**B11 — Đặt cấu hình nginx đầy đủ.** `root`

Từ `templates/nginx-site.conf`, sửa `server_name`, đường dẫn chứng chỉ, cổng nội bộ. Lúc này
chứng chỉ đã có nên khối 443 nạp được.

```
sudo install -o root -g root -m 0644 templates/nginx-site.conf \
  /etc/nginx/sites-available/app.conf
sudo nginx -t && sudo systemctl reload nginx
```

Kiểm: `nginx -t` ra `syntax is ok` và `test is successful`. Lỗi thì **không** reload, vì reload
với cấu hình hỏng làm sập site đang chạy.

**B12 — Đặt unit systemd.** `root`

Từ `templates/app.service` vào `/etc/systemd/system/app.service`.

```
sudo install -o root -g root -m 0644 templates/app.service /etc/systemd/system/app.service
sudo systemctl daemon-reload && sudo systemctl enable --now app
systemctl status app --no-pager
```

Kiểm: `active (running)`, và `ps -o user= -p $(systemctl show -p MainPID --value app)` ra
`app`, không phải `root`.
Hỏng: app thoát ngay với `status=226/NAMESPACE` hoặc `EPERM` là sandbox chặt hơn app cần. Nới
từng dòng trong unit, mỗi lần một dòng, rồi `daemon-reload` và `restart`. Đừng bỏ cả khối sandbox
rồi để đó.

**B13 — Kiểm lần cuối bằng script.** `agent`

```
bash scripts/kiem-tra-may-chu.sh
bash scripts/kiem-tra-sau-deploy.sh https://vidu.example
```

Cả hai phải không còn dòng `HỎNG`.
Hỏng: script exit khác 0 khi có dòng `HỎNG`. Sửa đúng chỗ nó chỉ, chạy lại, đừng chuyển sang
bước sau với một dòng `HỎNG` còn treo.

Bước này xong thì chuyển sang mục 12 để ghi bàn giao. Chưa có `/srv/app/BAN-GIAO.md` là chưa
xong, kể cả khi mười ba bước trên đã đạt hết.

## 5. Cấu trúc thư mục và quyền

Cây thư mục, chủ và quyền: `references/cau-hinh.md`. Nguyên tắc: mã do root sở hữu, app chỉ
đọc; thư mục app ghi được nằm ngoài `current`.

**Máy đã có app thì không dựng lại `/srv/app`.** VPS mua sẵn, hoặc máy đang chạy site thật, thường
có `/opt/<dự án>` với chủ là user dịch vụ và unit `User=<user-dịch-vụ>`. Khi gặp cấu trúc đó: không
đổi chủ cây web (app phải là chủ để app ghi được), không di chuyển sang `/srv/app` giữa chừng (đường
lui và bàn giao đang trỏ vào đường dẫn cũ), và cấp quyền ghi bằng **nhóm + `setgid`** thay vì cấp
root. Công thức bốn dòng và cách kiểm: `references/nang-quyen.md` mục 9.

## 6. Phát hành

### 6.0 Năm cổng, chạy theo thứ tự, cổng nào trượt thì dừng

| Cổng | Nội dung | Trượt thì |
|:---|:---|:---|
| A | CI xanh: test, lint, audit phụ thuộc không có lỗi mức high | không tạo artifact |
| B | artifact có sha256, không chứa `.env`, `.git`, khoá | không tải lên máy chủ |
| C | sao lưu DB xong trước khi chạy migration | không chạy migration |
| D | kiểm sức khoẻ đạt sau khi chuyển symlink | tự quay lui (script làm) |
| E | kiểm bảo mật đạt sau khi phát hành | quay lui, không chờ "chắc là ổn" |

### 6.1 Chuẩn bị artifact (trên máy build, không phải trên production)

```
git archive --format=tar.gz --prefix= -o app-$(git rev-parse --short HEAD).tar.gz HEAD
tar -tzf app-<sha>.tar.gz | grep -E '(^|/)\.(env|git)' && echo "DỪNG: artifact có file cấm"
sha256sum app-<sha>.tar.gz
```

Build trên CI, không build trên máy chủ: máy chủ production không cần trình biên dịch, và mỗi
công cụ build trên đó là một bề mặt tấn công thêm.

### 6.2 Đưa lên máy chủ

```
scp app-<sha>.tar.gz deploy@IP:/tmp/
ssh deploy@IP
sudo /srv/app/bin/phat-hanh.sh /tmp/app-<sha>.tar.gz <sha256>
```

Script `scripts/phat-hanh.sh` (đặt ở `/srv/app/bin/`, chủ `root:root`, quyền `0750`) làm đúng
trình tự: khoá chống chạy chồng → kiểm sha256 → giải nén vào `releases/<thời điểm>` → kiểm file
cấm → `chown root:app`, `chmod` chỉ đọc → chuyển symlink → `systemctl restart` → kiểm sức khoẻ 20
lần, mỗi lần cách 2 giây → không đạt thì tự quay lui → giữ 5 bản gần nhất.

Tên bản có mili giây (`2026-12-13T04-15-02-137Z`) để hai lần phát hành sát nhau không đụng tên và
vẫn sắp xếp được. Trượt kiểm sức khoẻ thì script quay lui, rồi **thoát với mã 1** — không bao giờ
in "Xong" cho một bản vừa bị bỏ. Trạng thái thật nằm ở `/srv/app/deploy.log`, mỗi dòng một sự kiện.

### 6.3 Migration và theo dõi

Migration phải tương thích ngược, sao lưu trước khi chạy; xong thì theo dõi 15 phút. Chi tiết:
`references/cau-hinh.md`.

## 7. Kiểm sau deploy (bắt buộc)

```
bash scripts/kiem-tra-sau-deploy.sh https://vidu.example
```

Script kiểm từ bên ngoài, đúng góc nhìn kẻ tấn công: chuyển hướng HTTP, phiên bản TLS, hạn chứng
chỉ, header bảo mật, header lộ phiên bản, 18 đường dẫn nhạy cảm, method `TRACE`, endpoint sức khoẻ.
Mã thoát khác 0 khi có dòng `HỎNG`.

Script không kiểm được những thứ sau, phải làm tay:

1. Đăng nhập, xem `Set-Cookie` có đủ `Secure`, `HttpOnly`, `SameSite`.
2. Upload một file sai loại, xem app từ chối hay nhận.
3. Gửi payload path traversal vào mọi tham số nhận đường dẫn, thử đọc tệp hệ thống.
4. Gửi một URL do người dùng nhập vào tính năng tải nội dung từ xa, phải bị chặn ở dải nội bộ.
5. Gọi một endpoint với token `alg:none` hoặc token hết hạn.
6. Đọc log 5xx: không có stack trace, không có chuỗi kết nối, không có token.
7. Xem token phiên được lưu ở đâu: mở DevTools → Application → Local Storage và Cookies. Token nằm
   trong `localStorage` nghĩa là mọi lỗ XSS đọc được nó, không có `HttpOnly` che.
8. Kiểm cổng quản trị kiểm **vai trò** hay chỉ kiểm **có token**: đăng nhập một tài khoản thường
   rồi gọi một endpoint `/admin`. Trả 200 là cổng chỉ kiểm token, và không cần đánh cắp gì để vào.
   Dò route bằng chênh lệch 401 (có route, thiếu token) và 404 (không có route).

Kiểm máy chủ từ bên trong bằng `scripts/kiem-tra-may-chu.sh`: SSH, tường lửa, cổng đang nghe, user
của tiến trình, quyền file bí mật, sandbox của unit, cập nhật tự động, hẹn giờ gia hạn chứng chỉ.

## 8. Quay lui

```
sudo /srv/app/bin/phat-hanh.sh --quay-lui
```

Hoặc làm tay, ba lệnh:

```
sudo ln -sfn releases/<bản trước> /srv/app/.current.tmp
sudo mv -Tf /srv/app/.current.tmp /srv/app/current
sudo systemctl restart app && curl -fsS http://127.0.0.1:3000/healthz
```

Quay lui xong phải kiểm lại bằng `scripts/kiem-tra-sau-deploy.sh` và ghi vào nhật ký phát hành:
giờ, bản bị bỏ, lý do. Bản bị bỏ giữ lại, không xoá, để còn đọc log và tái hiện.

Dữ liệu: nếu migration đã chạy và không tương thích ngược, quay lui mã sẽ hỏng dữ liệu. Lúc đó
đường lui là khôi phục bản dump ở 6.3, và phải nói rõ với người dùng là mất dữ liệu phát sinh
sau mốc dump.

## 9. Sự cố: nghi bị xâm nhập

Mục tiêu 15 phút đầu là giữ bằng chứng và cắt đường vào, không phải dọn dẹp. Bảy bước đầy đủ nằm
ở cuối `references/lo-hong-va-su-co.md`.

Ba việc không được đảo thứ tự:

1. Ghi giờ và mọi lệnh mình chạy — không có timeline thì không truy được gì.
2. Cắt đường vào nhưng **không xoá, không kill**: chụp `ps`, `ss -lntup`, cron, `authorized_keys`,
   `journalctl` trước đã.
3. Xoay mọi bí mật từng nằm trên máy, đổi ở nơi cấp chứ không chỉ trên máy.

Máy đã bị vào ở mức root thì không sửa được cho sạch: dựng máy mới từ ảnh gốc, phát hành bản đã
biết là sạch, chuyển DNS.

## 10. Những việc không làm

| Không làm | Vì sao |
|:---|:---|
| `git pull` trên production | mã trên máy chủ thành thứ không tái tạo được; build ở CI |
| sửa tay file trên máy chủ | lần phát hành sau xoá mất, và không ai biết đã sửa gì |
| deploy bằng root | một lỗi ở app thành toàn quyền máy |
| `chmod -R 777` để "cho nhanh" | mọi user trên máy ghi được vào mã |
| `.env` trong repo hoặc trong artifact | khoá vào lịch sử git thì phải coi như đã lộ, phải xoay |
| mở 3306/5432/6379 ra Internet | bị quét trong vài giờ, brute force trong vài ngày |
| `docker run -p 8080:8080` không có IP | Docker ghi luật iptables riêng, ufw không chặn được |
| bật HSTS trước khi HTTPS chạy ổn | trình duyệt khoá cứng 1 năm, không có nút huỷ phía máy chủ |
| đặt `MemoryDenyWriteExecute=yes` cho Node/JVM/.NET | JIT cần bộ nhớ thực thi, app chết ngay khi khởi động |
| phát hành thứ chưa qua cổng A | sửa trên production là đắt nhất trong mọi cách sửa |
| đặt `root@<ip>` làm nhãn lựa chọn trong thẻ hỏi | người dùng bấm vào nhãn, nhận lại đúng chuỗi mẫu, và không có địa chỉ nào để kết nối |
| đưa mật khẩu vào `sshpass -p`, `echo | ssh`, hay tham số lệnh | nằm trong lịch sử shell và trong `ps` của mọi user trên máy |
| hỏi lại câu người dùng vừa bỏ trống | họ bỏ trống là đã trả lời; hỏi lại là lý do phổ biến nhất khiến họ đóng phiên |
| bàn giao bằng tám dòng chat rồi coi là xong | phiên đóng là mất; người dùng không có gì để đọc lại, và không ai biết máy đã có những gì |
| viết bàn giao bằng từ nghề mà không định nghĩa | người đọc không hiểu thì không dám đụng vào hệ thống, và lần sau vẫn phải gọi bạn |
| ghi bí mật lên máy chưa chạy B0 | `/etc/app/app.env` là mật khẩu database và khoá ký; máy đang bị chiếm thì đó là quà, không phải cấu hình |
| tin lời "máy trắng, mới mua" mà không chạy B0 | VPS mua sẵn thường có bảng điều khiển, app cũ, hoặc khoá SSH của người khác |
| hỏi mật khẩu trong thẻ chat | mật khẩu nằm nguyên trong `~/.dsh/sessions/`, và đã vào log là phải đổi |
| nhận private key từ người dùng | khoá riêng không rời máy họ; việc cần làm chỉ là khoá công khai nằm trong `authorized_keys` |
| tạo khoá SSH hộ người dùng | khoá tạo trên máy agent là khoá họ không giữ, lần sau lại không vào được máy của chính họ |
| dựng tầng phân quyền cho dự án một người | nhóm theo vai trò, ACL, policy SELinux tự viết: mất thời gian, và thứ duy nhất chúng cô lập là chính bạn |
| tách tài khoản giữa hai app dùng chung một database | chúng đã tin nhau qua database; tách ra không mua thêm gì mà mỗi lần thêm app lại phải nhớ thêm một user |
| tắt `PasswordAuthentication` trước khi khoá đã kiểm được bằng chính user đó | máy khoá mọi user ra ngoài, và đường mở lại chỉ còn console của nhà cung cấp |
| cấp `NOPASSWD` cho lệnh nhận tham số đường dẫn (`cat *`, `less *`, `tar *`, `find *`) | `sudo cat /etc/shadow` chạy được, nên tài khoản đó đọc được mọi tệp của root |
| đổi chủ cây web của site đang chạy sang `root` để "cho an toàn" | app mất quyền ghi vào chính thư mục của nó, và sự cố hiện ra lúc restart, không phải lúc sửa |

## 11. Tệp kèm

| Tệp | Dùng khi nào |
|:---|:---|
| `references/he-thong.md` | mục 1 của bàn giao; khi người dùng hỏi "cái này là gì": sơ đồ đường đi của request, cổng, user, và bảng từ điển đời thường |
| `references/van-hanh.md` | mục 3 của bàn giao; khi người dùng hỏi họ tự làm được gì: mười việc kèm lệnh, kết quả đúng, và khi nào phải gọi người |
| `references/ban-giao.md` | ở mục 12, trước khi báo xong: mẫu tám mục, luật viết, năm phép kiểm bàn giao |
| `references/lo-hong-va-su-co.md` | bảng 20 lỗi và trình tự xử lý sự cố (mục 3, 7, 9) |
| `references/nang-quyen.md` | trước khi chọn cách cấp quyền ở B1, B2, B9 và mục 5: ba tầng quyền, bốn đường nâng quyền, `NOPASSWD` hẹp, nhóm + `setgid`, máy đã có app |
| `references/mat-duong-vao.md` | trước khi sửa `sshd` ở B2, và khi đã mất đường vào: console/noVNC, panel SSH key, cloud-init, sửa tài khoản đang dùng |
| `references/cau-hinh.md` | hồ sơ cấu hình, cây thư mục, migration, theo dõi sau phát hành |
| `templates/nginx-giai-doan-1.conf` | giai đoạn 1 ở B10: chỉ cổng 80, có chỗ cho ACME, chưa có TLS |
| `templates/nginx-site.conf` | giai đoạn 2 ở B11, sau khi đã có chứng chỉ; sửa ba chỗ: `server_name`, đường dẫn chứng chỉ, cổng nội bộ |
| `templates/app.service` | đặt ở `/etc/systemd/system/app.service`, sửa `Description`, `ExecStart`, `EnvironmentFile` |
| `templates/ssh-hardening.conf` | đặt ở `/etc/ssh/sshd_config.d/00-hardening.conf`, sửa `AllowUsers` |
| `scripts/phat-hanh.sh` | phát hành: `phat-hanh.sh <artifact.tar.gz> [sha256]`, quay lui: `phat-hanh.sh --quay-lui` |
| `scripts/chan-doan-may.sh` | B0 ở mục 2.6: đọc máy lạ trước khi ghi bất cứ thứ gì, kết luận `SACH` / `LA` / `NGHI_BI_CHIEM` |
| `scripts/kiem-tra-sau-deploy.sh` | sau mỗi lần phát hành, kiểm từ ngoài vào |
| `scripts/kiem-tra-may-chu.sh` | kiểm cấu hình máy chủ từ bên trong, chạy sau mục 4 và mỗi tháng |
| `scripts/kiem-tra-dau-vao.sh` | ngay sau thẻ hỏi ở mục 2: kiểm `vps` và `du_an` có dùng được thật không, tách ra `USER`/`HOST`/`CONG` |

Biến môi trường của `phat-hanh.sh`: `APP_DIR` (mặc định `/srv/app`), `APP_USER` (`app`),
`SERVICE` (`app`), `HEALTH_URL` (`http://127.0.0.1:3000/healthz`), `KEEP_RELEASES` (`5`),
`HEALTH_RETRIES` (`20`). Đổi ở `/etc/systemd/system` hay script gọi, đừng sửa thẳng trong script.

### 11.1 Phạm vi kiểm chứng

Đã kiểm gì và chưa kiểm gì: `references/kiem-chung.md`. Đọc trước khi tin vào kết quả.

## Examples

Ba tình huống thường gặp, và việc đầu tiên phải làm ở mỗi tình huống.

**VPS trắng, chưa có gì.** Người dùng nói "đưa web của tôi lên VPS này". Hỏi ba câu ở mục 2, chạy
`kiem-tra-dau-vao.sh`, dò khoá rồi kết nối (mục 2.2–2.3), chạy B0 (mục 2.6) và đọc kết luận. Chỉ
khi B0 trả `SACH` mới đi runbook từ B1. "Máy trắng" là điều phải kiểm, không phải điều phải tin.
Xong B13 thì ghi bàn giao theo mục 12 — người dùng đọc tệp đó, không đọc lại chat.

**Máy đang chạy, cần đưa bản mới.** Hỏi ba câu, dò khoá, kết nối, rồi chạy B0 trước. B0 trả `LA`
mà app trên máy không phải của bạn thì dừng và hỏi. B0 sạch thì kiểm máy đã qua mục 4 chưa bằng
`scripts/kiem-tra-may-chu.sh`, đóng gói artifact ở máy build, `scp` lên, chạy `phat-hanh.sh` với
sha256. Trượt kiểm sức khoẻ thì script tự quay lui và thoát mã 1 — không phải chạy lại tay.

**Nghi bị xâm nhập.** Không sửa gì trước. Ghi giờ, cắt đường vào, chụp `ps`/`ss`/cron/
`authorized_keys`/`journalctl`, rồi mới xoay bí mật. Máy đã bị vào ở mức root thì dựng máy mới;
sửa máy bị chiếm là việc không có điểm kết thúc.

## 12. Bàn giao

Bàn giao có hai tầng. Tầng thứ hai mới là tầng tính là đã xong — tầng thứ nhất chỉ để đọc nhanh.

### 12.1 Tầng chat — tám dòng

Để người dùng quét nhanh ngay trong phiên, đúng tám dòng:

```
VPS:                 deploy@198.51.100.10:22
Dự án đã đẩy:        /path/to/du-an → /srv/app
Tên miền:            vidu.example
Bản đang chạy:       2026-12-13T04-15-02-137Z (sha256 <8 ký tự đầu>)
Cổng mở:             22 (chỉ IP quản trị), 80, 443
Bí mật:              /etc/app/app.env, 640 root:app
Đường lui:           sudo /srv/app/bin/phat-hanh.sh --quay-lui
Kiểm bảo mật:        scripts/kiem-tra-sau-deploy.sh — 0 HỎNG, <n> CẢNH BÁO
```

Cảnh báo còn lại phải nêu kèm lý do, không giấu trong log.

### 12.2 Tầng tệp — `/srv/app/BAN-GIAO.md`

Tám mục theo mẫu `references/ban-giao.md`, ghi ra **hai chỗ** cùng nội dung:

```
/srv/app/BAN-GIAO.md      trên máy chủ, root:root 0644
<dự án>/BAN-GIAO.md       trong repo, để đọc được khi máy chủ không vào được
```

Đây là thứ còn lại sau khi phiên chat đóng. Người đọc không biết gì về server: không biết nginx là
gì, không biết `systemctl` là gì. Tệp này là chỗ duy nhất trả lời "máy này đang chạy gì, tôi tự
làm được gì, việc gì phải gọi ai".

Ba mục không được để mờ:

- **Mục 2 — đã đặt gì lên máy.** Mỗi dòng một đường dẫn kèm chủ:quyền, để làm gì, kiểm bằng gì,
  và **gỡ bằng gì**. Thiếu cột gỡ thì người nhận không dám dọn, và hệ thống thành thứ không ai
  dám đụng.
- **Mục 5 — tám phép kiểm người dùng tự chạy.** Phép kiểm 8 là đăng nhập, tải một file lên, rồi
  thấy file đó trên đĩa. Đây là phép duy nhất chứng minh hệ thống dùng được thật.
- **Mục 6 — sao lưu, kèm ngày thử phục hồi gần nhất.** Chưa thử phục hồi thì ghi đúng là chưa
  thử. Đây là mục hay bị ghi "có" nhất mà thực tế chưa ai làm.

Ba phép kiểm bắt buộc trước khi báo xong:

```
test -f /srv/app/BAN-GIAO.md && echo co                      # phải ra: co
grep -c '^## ' /srv/app/BAN-GIAO.md                          # phải ra: 8
grep -n '<' /srv/app/BAN-GIAO.md | head                       # phải rỗng: không còn chỗ mẫu
```

Còn dấu `<` nghĩa là còn chỗ chưa điền, và bàn giao chưa xong. Hai phép kiểm còn lại — số dòng
bảng ở mục 2, và app đọc được file bí mật bằng quyền thật của nó — ở `references/ban-giao.md`.

### 12.3 Phiên làm việc

Ghi phiên ở tệp phiên (không chứa mật khẩu) để lần sau chỉ cần xác nhận một câu, và để phiên đứt
giữa lúc dựng máy không phải làm lại từ B1.

Dòng "Dự án đã đẩy" không chỉ là thông tin: nó là thứ duy nhất chứng minh đúng thư mục nào đã lên
máy nào, và là chỗ để lần ra khi hai dự án cùng tên nằm trên một VPS.

## 13. Quy ước khi sửa

Đọc `references/quy-uoc.md` trước khi sửa script.
