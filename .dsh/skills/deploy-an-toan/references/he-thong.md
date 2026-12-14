# Hệ thống của bạn là gì

Đọc file này khi bạn không biết gì về server. Bốn mục đầu trả lời "cái máy này đang chạy gì",
mục 5 là từ điển, mục 6 là ba câu hỏi hay gặp nhất. Không có lệnh nào bắt buộc phải chạy, nên
đọc lúc nào cũng được.

Con số trong file này là mặc định của skill. Bản thật của dự án bạn nằm ở `/srv/app/BAN-GIAO.md`
— file đó ghi đúng cổng, đúng đường dẫn, đúng tên miền của máy bạn.

## 1. Một khách vào web thì chuyện gì xảy ra

Bảy bước, theo đúng thứ tự. Khách không thấy bước nào trong số này, chỉ thấy trang web hiện ra.

```
Điện thoại hoặc máy tính của khách
        │  gõ https://vidu.example
        ▼
  ① DNS: hỏi "vidu.example là máy nào?" → trả về một địa chỉ IP
        │
        ▼  ② Điện thoại mở kết nối tới IP đó, cổng 443, có mã hoá
  ③ nginx: phần mềm đứng trước, nhận mọi kết nối từ Internet
        │     ├─ chặn /.env, /.git, file .sql, .zip
        │     ├─ trả file tĩnh (ảnh, css, js)
        │     └─ ghi log vào /var/log/nginx/
        ▼  ④ nginx chuyển tiếp sang cổng 3082, chỉ trong nội bộ máy
  ⑤ app của bạn (do systemd giữ chạy, dưới user riêng tên app)
        │     ├─► ⑥ PostgreSQL ở cổng 5432 — đọc ghi dữ liệu
        │     └─► ⑦ /srv/app/shared/uploads — file khách tải lên
        ▼
   app trả HTML, nginx trả về cho khách
```

Bốn câu để nhớ:

- **nginx là người gác cổng.** App của bạn không bao giờ nghe trực tiếp từ Internet. Nếu app
  chết, khách thấy lỗi 502 của nginx; nếu nginx chết, khách không vào được gì cả.
- **Cổng 3082 chỉ mở trong máy.** Từ ngoài Internet không ai gọi được vào cổng đó, kể cả bạn.
  Đây là chủ ý: mọi thứ phải đi qua nginx để còn chặn được file và header.
- **Dữ liệu nằm ở hai chỗ.** Trong database (bảng, dòng) và trên đĩa (`uploads`). Sao lưu phải
  có cả hai; chỉ sao lưu database là mất file khách tải lên.
- **Mã nguồn không sửa trên máy chủ.** Máy chủ nhận bản đóng gói từ máy bạn. Sửa tay trên máy chủ
  thì lần phát hành sau ghi đè mất, và không ai biết đã sửa gì.

## 2. Máy chủ có những "người" nào

Mỗi dòng là một tài khoản trên máy. Chúng không phải người, mà là chủ sở hữu của tiến trình và file.

| Tài khoản | Nó làm gì | Có đăng nhập được không |
|:---|:---|:---|
| `root` | toàn quyền, sửa được mọi file | chỉ khi bạn cấu hình cho phép; skill này **tắt** |
| `deploy` | bạn dùng để SSH vào và chạy lệnh quản trị | có, bằng khoá SSH |
| `app` | chạy app của bạn | không, shell bị khoá (`nologin`) |
| `www-data` | nginx đọc file và trả cho khách | không |
| `postgres` | sở hữu dữ liệu PostgreSQL | không |

Điểm quan trọng nhất: **app chạy bằng `app`, không bằng `root`.** Nếu kẻ lạ khai thác được lỗi
trong app, hắn có quyền của `app` — đọc được dữ liệu của app, và không làm gì được với phần còn
lại của máy. Chạy app bằng `root` thì một lỗi nhỏ thành toàn quyền máy chủ.

## 3. Cửa nào mở, cửa nào đóng

| Cổng | Ai vào được | Để làm gì | Mở hay đóng |
|:---|:---|:---|:---|
| 22 | chỉ bạn (khoá SSH, hoặc IP quản trị) | đăng nhập vào máy | mở |
| 80 | cả Internet | chuyển hướng sang 443, và chỗ xin chứng chỉ | mở |
| 443 | cả Internet | trang web thật, có mã hoá | mở |
| 3082 | chỉ trong máy | nginx chuyển tiếp vào app | **không** mở ra ngoài |
| 5432 | chỉ trong máy | app nối vào database | **không** mở ra ngoài |

"Chỉ trong máy" nghĩa là chương trình trên chính máy chủ gọi được, còn từ Internet thì không.
Muốn kiểm chứng: từ máy tính của bạn chạy `nc -z <IP> 5432`, phải không kết nối được. Nối được
là database đang lộ, và nó sẽ bị quét trong vài giờ.

Kiểm bằng một lệnh, ra đúng như bảng trên:

```
sudo ss -lntp
```

## 4. Mấy thư mục quan trọng

| Đường dẫn | Trong đó có gì | Ai ghi được |
|:---|:---|:---|
| `/srv/app/current` | một đường tắt (symlink) trỏ tới bản đang chạy | `root` |
| `/srv/app/releases/<thời điểm>/` | mã của từng bản, mỗi bản một thư mục | `root`, app chỉ đọc |
| `/srv/app/shared/uploads/` | file khách tải lên | `app` |
| `/etc/app/app.env` | mật khẩu DB, khoá bí mật | `root` ghi, `app` đọc |
| `/etc/nginx/sites-available/` | cấu hình site | `root` |
| `/etc/systemd/system/` | file mô tả cách khởi động app | `root` |
| `/var/log/app/` | log app tự ghi | `app` |
| `/var/log/nginx/` | log truy cập và lỗi | nginx |
| `/var/lib/app/` | dữ liệu app sinh ra khi chạy | `app` |
| `/var/backups/` | bản sao lưu database | `root` |

Hai điều đáng nhớ:

- **`releases` và `shared` tách nhau có lý do.** Phát hành bản mới là tạo thư mục mới trong
  `releases`, không đụng tới `shared`. Nhờ vậy file khách tải lên không mất khi bạn cập nhật,
  và quay lui không kéo theo dữ liệu.
- **`/srv/app/current` không phải thư mục thật.** Nó là một đường tắt. Đổi bản đang chạy là đổi
  chỗ nó trỏ tới, tức thời, không copy file nào. Kiểm bằng `readlink -f /srv/app/current`.

## 5. Từ điển

Cột giữa là nghĩa đời thường. Cột phải là điều bạn sẽ thấy hoặc phải làm, vì nghĩa mà không kèm
hậu quả thì không dùng được.

| Từ | Nghĩa đời thường | Vậy nên bạn thấy gì |
|:---|:---|:---|
| VPS | một máy tính thuê bao, chạy 24/7, bạn có toàn quyền | bạn phải tự cài mọi thứ; nhà cung cấp không cài hộ |
| IP | địa chỉ của máy trên Internet | đổi IP là đổi DNS, và mất 5–60 phút mới có hiệu lực |
| DNS | cuốn danh bạ dịch tên miền thành IP | sửa DNS xong chưa thấy đổi ngay là bình thường |
| bản ghi A | một dòng trong DNS: tên → IP | thiếu dòng này thì domain không trỏ về máy bạn |
| cổng (port) | số hiệu cửa của một dịch vụ trên máy | một máy có nhiều cửa; mở nhầm cửa là mở nhầm dịch vụ |
| HTTPS / TLS | kênh mã hoá giữa trình duyệt và máy chủ | không có nó, mật khẩu người dùng đi qua Internet dạng đọc được |
| chứng chỉ | giấy chứng nhận domain thuộc về bạn, có hạn | hết hạn là trình duyệt chặn; tự gia hạn nên bạn ít khi thấy |
| Let's Encrypt, certbot | nơi phát chứng chỉ miễn phí và công cụ tự gia hạn | chứng chỉ sống 90 ngày; hỏng gia hạn thì 90 ngày sau mới biết |
| nginx | phần mềm nhận kết nối từ Internet rồi chia việc | app có sống mà nginx cấu hình sai thì khách vẫn thấy lỗi |
| reverse proxy | nginx đứng trước app, chuyển tiếp request vào | app không lộ ra Internet; mọi request đi qua một chỗ để chặn |
| webroot | thư mục nginx coi là gốc của trang | đặt file bí mật vào đây là file đó tải được từ Internet |
| systemd | chương trình của hệ điều hành giữ các dịch vụ chạy | app chết thì nó tự bật lại; reboot máy là app tự lên |
| unit / file service | một file mô tả: chạy cái gì, bằng user nào, chết thì sao | sửa file này rồi phải `daemon-reload` mới có tác dụng |
| journal, `journalctl` | sổ ghi sự kiện của hệ điều hành | log app nằm ở đây, không nằm trong thư mục dự án |
| user hệ thống | tài khoản chỉ để chạy một dịch vụ, không đăng nhập được | app bị chiếm thì thiệt hại dừng ở quyền của user đó |
| khoá SSH | một cặp file: khoá riêng giữ ở máy bạn, khoá công khai đặt trên máy chủ | mất khoá riêng là mất đường vào; khoá công khai lộ thì không sao |
| passphrase | mật khẩu bảo vệ chính file khoá riêng | có nó thì mỗi phiên mới phải mở khoá một lần, gõ sai ba lần là bị hỏi lại |
| `ssh-agent` | chương trình giữ khoá đã mở trong bộ nhớ của phiên làm việc | đóng máy là agent quên; lệnh `ssh-add` để nạp lại |
| `authorized_keys` | danh sách khoá công khai được phép vào máy chủ | mỗi dòng là một người vào được; đọc file này là biết ai có cửa |
| quyền file | ai được đọc, ghi, chạy một file | đặt sai là app không đọc được file cấu hình, và lỗi hiện ra lúc khởi động |
| symlink | một đường tắt trỏ sang chỗ khác | đổi bản đang chạy là đổi đường tắt, không copy file |
| bản phát hành (release) | một thư mục mã đã đóng gói, không sửa sau khi tạo | mỗi lần deploy là một thư mục mới, bản cũ còn đó để quay lui |
| artifact | file nén chứa mã, đã build ở máy bạn | máy chủ không build, chỉ giải nén; nên máy chủ không cần trình biên dịch |
| deploy | đưa bản mới lên máy chủ và cho nó chạy | thường mất vài giây, không phải downtime nếu làm đúng |
| quay lui (rollback) | trả về bản trước khi bản mới hỏng | một lệnh, dưới 30 giây; nhưng dữ liệu đã đổi thì không quay lui được |
| kiểm sức khoẻ | gọi một địa chỉ nội bộ xem app còn sống | trả 200 trong 3 giây là sống; đây là điều kiện để giữ bản mới |
| migration | đoạn lệnh sửa cấu trúc database | chạy một lần, không chạy lại; luôn sao lưu trước |
| sao lưu, dump | bản chụp dữ liệu tại một thời điểm | có file dump chưa đủ; phải thử phục hồi mới biết nó dùng được |
| phục hồi (restore) | đổ bản sao lưu trở lại database | làm được hay không là thứ duy nhất chứng minh sao lưu có giá trị |
| biến môi trường, `.env` | chỗ để mật khẩu và cấu hình, tách khỏi mã | để trong repo là mật khẩu vào lịch sử git, phải đổi hết |
| tường lửa, ufw | danh sách cửa được mở | mặc định chặn hết; mở đúng ba cổng như mục 3 |
| fail2ban | tự chặn IP đăng nhập sai nhiều lần | bạn không thấy gì cho tới khi bị chặn nhầm và phải gỡ |
| sandbox (systemd) | bộ giới hạn quyền của app ở mức hệ điều hành | app chỉ ghi được vài thư mục; ghi chỗ khác là lỗi ngay |
| logrotate | tự cắt log cũ để đĩa không đầy | đĩa đầy là app chết; đây là thứ âm thầm giữ nó không đầy |

## 6. Khoá SSH: thứ duy nhất bạn phải tự giữ

Một cặp khoá là hai file, và chúng không giống nhau về mức độ nguy hiểm:

- `id_ed25519` — khoá **riêng**. Là chìa khoá. Không gửi cho ai, không dán vào chat, không copy
  lên máy chủ.
- `id_ed25519.pub` — khoá **công khai**. Là ổ khoá treo trước cửa. Đây là thứ được đặt vào
  `~/.ssh/authorized_keys` trên máy chủ.

Treo thêm ổ khoá trước cửa thì vô hại. Đưa chìa cho người khác là mất nhà. Đó là toàn bộ khác biệt
giữa hai file.

| Việc | Hậu quả |
|:---|:---|
| mất file `id_ed25519` | không vào được máy chủ nữa; phải vào bằng bảng điều khiển nhà cung cấp để cài khoá mới |
| dán `id_ed25519` vào chat, email, ảnh chụp | ai đọc được cũng vào được máy chủ; xoá dòng đó khỏi `authorized_keys` ngay, và tạo cặp khoá mới |
| đặt passphrase cho khoá | mỗi phiên làm việc mới phải gõ một lần; quên passphrase vẫn đổi được, khoá không mất |
| nghi máy mình bị nhiễm | coi như khoá riêng đã lộ: tạo cặp mới, cài lên, xoá cặp cũ khỏi mọi `authorized_keys` |

Muốn biết mình đang dùng khoá nào cho một máy:

```
ssh -v <user>@<host> 2>&1 | grep -Ei 'offering|identity file'
```

Dòng `Offering public key:` là khoá đang được đưa ra; dòng `Server accepts key:` là khoá được nhận.
Hai dòng này trả lời câu "khoá của tôi ở đâu" chính xác hơn mọi lần đoán.

## 7. Ba câu hỏi hay gặp nhất
**"Tôi muốn sửa một chữ trên web thì sửa ở đâu?"**
Ở máy của bạn, rồi phát hành bản mới. Không sửa file trên máy chủ: bản phát hành sau ghi đè, và
không ai còn biết máy đang chạy mã gì. Nếu bản sửa chỉ là nội dung trong database thì sửa qua
trang quản trị của app.

**"File khách tải lên nằm ở đâu, cập nhật web có mất không?"**
`/srv/app/shared/uploads/`. Không mất: thư mục này nằm ngoài bản phát hành. Nhưng nó chỉ được
sao lưu nếu bạn sao lưu cả thư mục, không chỉ database.

**"Máy chủ khởi động lại thì web có tự lên không?"**
Có. systemd bật app cùng hệ điều hành, vì unit đã `enable`. Kiểm bằng `systemctl is-enabled app`,
phải ra `enabled`. Không tự lên chỉ khi unit chưa enable, hoặc app thoát ngay vì thiếu file cấu
hình — lúc đó `systemctl status app` nói lý do.
