# Vào cửa: từ ba câu trả lời tới phiên SSH đầu tiên

Dùng khi: `SKILL.md` vừa đưa thẻ ba câu, hoặc phiên trước đã có tệp phiên và chỉ cần xác nhận.
Trả về: một lệnh `ssh` chạy được, cộng tệp phiên ghi lại đã làm gì — rồi `chan-doan-may.md` (B0).

## 1. Câu trả lời không dùng được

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

Bỏ trống không phải là đồng ý. Không có `vps` thì không có gì để kết nối, và im lặng không phải là
"cứ làm đi".

## 2. Xử lý câu trả lời

1. **Kiểm ba câu trả lời bằng script, đừng tự tách chuỗi bằng mắt:**

   ```
   bash scripts/kiem-tra-dau-vao.sh --vps "<vps>" --du-an "<du_an>" --xac-thuc "<cong_vao>" --thu-muc-mo "$HOME"
   ```

   Ra `KET_QUA=du-thong-tin` và các dòng `USER=`, `HOST=`, `CONG=`, `DU_AN=` thì mới đi tiếp.
   Dòng `KHOA_SSH=<n>` là số khoá công khai đếm được trong `~/.ssh` — chỉ để biết nên dò tiếp hay
   chuyển thẳng sang tình huống D ở mục 4.
   Ra `KET_QUA=thieu-thong-tin` kèm dòng `KHONG_DUNG` thì đọc lý do, nói lại một câu, dừng.

   Script bắt đúng ba kiểu hỏng hay gặp: chuỗi mẫu còn nguyên (`root@<ip>`), đường dẫn không có
   thật, và cổng ngoài dải 1–65535. Không có `user@` thì nó tự đặt `deploy` và in dòng `MAC_DINH`
   để bạn nói lại với người dùng.
2. **Dò khoá rồi kết nối, theo thứ tự mục 3 và 4.** Không đoán đường dẫn khoá, không thử mật khẩu
   để "xem có vào được không": mục 3 dò khoá có sẵn, mục 4 thử kết nối và phân loại lỗi thành một
   trong bốn tình huống. Tình huống nào cũng có đường đi tiếp; không có đường nào là "hỏi lại câu
   vừa trả lời".
3. **Đường dẫn dự án:** script đã kiểm thư mục có thật và in đường dẫn tuyệt đối. Vẫn phải xem nó
   có phải dự án không: có tệp khai báo phụ thuộc (package.json, pyproject.toml, go.mod,
   composer.json), hoặc index.html. Không có gì trong số đó thì hỏi lại đường dẫn, đừng đóng gói
   thư mục cha.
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
   quyet_dinh=cong_noi_bo=3000; giu_ban=5; mui_gio=Asia/Saigon; domain=vidu.example
   ```

   Ba dòng `buoc_da_xong`, `bang_chung`, `quyet_dinh` là bắt buộc, không phải tuỳ chọn: phiên đứt
   giữa lúc dựng máy mà thiếu chúng thì lần sau chạy lại bước đã xong và ăn lỗi `user already
   exists`, còn người dùng thì không biết cái nào đã làm rồi. Cập nhật ngay khi bước đó xong, một
   dòng, không để dồn tới cuối phiên.

   `cong_vao` ghi tình huống A–D ở mục 4, không ghi lời người dùng chọn. `can_huong_dan=co` khi
   người dùng ở tình huống C hoặc D, hoặc khi họ hỏi ngược lại một khái niệm cơ bản. Dòng này là
   thứ để lần sau không phải dò lại từ đầu, và để biết phiên đó cần kèm người dùng ở mức nào.
5. **Chẩn đoán máy trước khi ghi bất cứ thứ gì:** chạy B0 ở `chan-doan-may.md`, đọc kết luận,
   **rồi mới** chọn chế độ theo bảng ở `SKILL.md`. Chưa có kết luận B0 thì chưa có chế độ, và tuyệt
   đối chưa ghi gì lên máy.

## 3. Dò khoá: khoá ở đâu, khoá nào, dùng được không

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

Không có `~/.ssh`, hoặc không có private key nào: chuyển thẳng mục 4, tình huống C hoặc D. Không
đoán, không tạo khoá hộ.

## 4. Bốn tình huống, và khi nào phải kèm người dùng

Thử kết nối bằng khoá vừa dò, `IdentitiesOnly=yes` để không thử nhầm khoá khác:

```
ssh -o BatchMode=yes -o IdentitiesOnly=yes -i <khoá> -o ConnectTimeout=8 -p <cổng> <user>@<host> \
  'id; lsb_release -ds 2>/dev/null; uname -r'
```

| # | Tình huống | Dấu hiệu | Agent làm | Kèm người dùng |
|:--|:---|:---|:---|:---|
| A | có khoá, dùng được | lệnh trên trả `uid=` và tên máy | đi tiếp `chan-doan-may.md` | không |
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
diện web. Bốn cách mở lại khi đã mất đường vào: `mat-duong-vao.md`.

## 5. Mật khẩu: đường dự phòng, có cảnh báo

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

Cài khoá xong mà vẫn vào được bằng mật khẩu là chưa xong: phải tắt `PasswordAuthentication` theo B2
trong `quy-trinh.md`, rồi kiểm lại. Mật khẩu sai: báo một dòng, xin lại **một** lần; sai lần nữa
thì dừng, đề nghị dùng khoá SSH hoặc vào bằng bảng điều khiển của nhà cung cấp.

## 6. Hồ sơ cấu hình

Bảng mười ô và giá trị mặc định: `cau-hinh.md`. Không dồn vào thẻ hỏi.

Khi người dùng hỏi những câu dưới đây, đọc `he-thong.md` mục 2 rồi trả lời bằng ngôn ngữ của họ,
không bằng tên tài khoản suông:

- "có cần tách tài khoản, tách nhóm không?" — luật là một tài khoản cho một ranh giới tin cậy,
  không phải một tài khoản cho một service. Tách khi hai bên không được đọc dữ liệu của nhau;
  không tách khi chúng vốn dùng chung một database;
- "app chạy bằng user nào?" — bằng `app`, không bao giờ bằng `root`, và nói kèm hậu quả: một lỗi
  trong app thành sự cố nhỏ thay vì mất máy;
- "có cần làm thêm X cho an toàn không?" — trả lời theo thứ tự ưu tiên ở mục 2.6 của
  `he-thong.md`, và nói thẳng cái nào không đáng làm ở quy mô một người.

Không tự thêm tầng phân quyền mà người dùng không hỏi. Một dự án của một người cần đúng `root`,
`deploy`, `app`, và hai nhóm có sẵn.
