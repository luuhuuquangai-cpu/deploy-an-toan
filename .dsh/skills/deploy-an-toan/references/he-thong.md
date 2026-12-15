# Máy chủ của bạn là gì — đọc từ số 0

<!-- shortcut: L300 việc của tệp này là giải thích máy cho người chưa biết gì; lời giải thích cho
     người mới cần nhiều chữ hơn bản kỹ thuật, tách tệp khi có người đọc thứ hai cần bản không giải thích -->

Tệp này viết cho người **chưa từng chạm vào máy chủ**. Không cần biết lập trình, không cần biết
gõ lệnh. Bạn đọc hết tệp này là hiểu cái máy đang chạy gì, ai làm gì trên đó, và chỗ nào là chỗ
nguy hiểm.

Cách đọc:

- Từ nào lạ thì đọc tiếp trong ngoặc — lần đầu xuất hiện, từ đó luôn được giải thích ngay tại chỗ.
- Con số trong tệp này là **mặc định của skill**. Con số thật của máy bạn nằm ở
  `/srv/app/BAN-GIAO.md`: cổng thật, đường dẫn thật, tên miền thật. Hai tệp khác nhau thì tin
  `BAN-GIAO.md`.
- Không có lệnh nào bắt buộc phải chạy. Tệp này để hiểu, không phải để làm theo.

## 1. Một khách vào web thì chuyện gì xảy ra

Khách gõ địa chỉ web vào điện thoại. Bảy bước xảy ra trong khoảng một phần tư giây. Khách không
thấy bước nào, chỉ thấy trang hiện ra. Bạn cần biết bảy bước này vì **khi web hỏng, chỗ hỏng luôn
là một trong bảy bước đó**, và biết bước nào thì biết phải xem ở đâu.

```
Điện thoại hoặc máy tính của khách
        │  gõ https://vidu.example
        ▼
   ① DNS — cuốn danh bạ của Internet:
        hỏi "vidu.example là máy nào?" → trả lời một địa chỉ IP
        │
        ▼  ② Máy khách mở kết nối tới IP đó, qua cổng 443, có mã hoá
   ③ nginx — phần mềm đứng trước, nhận mọi kết nối từ Internet
        │     ├─ chặn các file không được công khai: /.env, /.git, file .sql, .zip
        │     ├─ trả thẳng ảnh, css, js (không cần app làm gì)
        │     └─ ghi lại mọi lượt vào /var/log/nginx/
        ▼  ④ nginx chuyển tiếp vào app, qua cổng 3000, chỉ trong nội bộ máy
   ⑤ app — chương trình của bạn, do systemd giữ chạy, dưới tài khoản tên app
        │     ├─► ⑥ database — PostgreSQL ở cổng 5432 (mặc định của skill này)
        │     └─► ⑦ /srv/app/shared/uploads — file khách tải lên
        ▼
   app trả HTML, nginx trả về cho điện thoại của khách
```

Bốn câu để nhớ, và mỗi câu ứng với một chỗ hay hỏng:

- **nginx là người gác cổng.** App của bạn không bao giờ nghe trực tiếp từ Internet. Nếu app chết,
  khách thấy lỗi 502 của nginx; nếu nginx chết, khách không vào được gì cả.
- **Cổng 3000 chỉ mở trong máy.** Từ Internet không ai gọi được vào cổng đó, kể cả bạn. Đây là chủ
  ý: mọi thứ phải đi qua nginx thì mới chặn được file và header.
- **Dữ liệu nằm ở hai chỗ.** Trong database (bảng, dòng) và trên đĩa (`uploads`). Sao lưu phải có
  cả hai; chỉ sao lưu database là mất file khách tải lên.
- **Mã nguồn không sửa trên máy chủ.** Máy chủ chỉ nhận bản đóng gói từ máy bạn. Sửa tay trên máy
  chủ thì lần phát hành sau ghi đè mất, và không ai biết đã sửa gì.

Nếu web hỏng, đọc theo thứ tự này: trình duyệt báo gì (bước ②), nginx còn sống không (③), app còn
sống không (⑤). `references/van-hanh.md` việc 1 có bảng tra mã lỗi.

## 2. Tài khoản trên máy: ai làm gì, và khi nào cần thêm người

"Tài khoản" ở đây không phải người. Nó là **cái thẻ ra vào** gắn cho một chương trình: chương trình
chạy dưới thẻ nào thì chỉ mở được những cửa mà thẻ đó mở được, không hơn.

Máy có sẵn ba thẻ (`root`, `www-data`, `postgres`), và skill này tạo thêm hai thẻ: `deploy` và `app`:

| Tài khoản | Nó làm gì | Đăng nhập được không | Nếu thẻ này bị kẻ xấu lấy |
|:---|:---|:---|:---|
| `root` | toàn quyền, sửa được mọi file | chỉ khi bạn cho phép; skill này **tắt** | mất cả máy |
| `deploy` | bạn dùng để vào máy và chạy lệnh quản trị | có, bằng khoá SSH | kẻ đó quản trị được máy |
| `app` | chạy app của bạn | không, cửa đăng nhập bị khoá (`nologin`) | chỉ file của app, không `sudo` |
| `www-data` | nginx đọc file và trả cho khách | không | chỉ file nginx đọc được |
| `postgres` | sở hữu dữ liệu database | không | toàn bộ database |

### 2.1 Câu quan trọng nhất trong cả tệp: app chạy bằng `app`, không bằng `root`

Đây là câu đáng nhớ hơn mọi câu khác, và hậu quả của nó đo được:

- **App chạy bằng `root`:** một lỗi trong app thành toàn quyền máy. Kẻ khai thác đọc được mọi file,
  cài được lệnh chạy định kỳ, thay được nginx, và dùng máy bạn làm bàn đạp tấn công chỗ khác.
- **App chạy bằng `app`:** kẻ đó có đúng thư mục của app. Không `sudo`, không cửa đăng nhập, không
  đụng được nginx, không đụng được app khác trên cùng máy.

Bạn mất một buổi tối thay vì mất máy. Giá của việc này là hai dòng trong file mô tả cách khởi động:

```ini
User=app
Group=app
```

Vì sao điều này quan trọng hơn với app do AI viết: code viết nhanh thường chưa được rà kỹ chỗ nhận
dữ liệu từ người dùng, mà đó đúng là điều kiện để một lỗ đọc file hay một câu SQL nối chuỗi thành
lỗ thật. Không phải vì AI viết dở, mà vì tốc độ viết luôn nhanh hơn tốc độ rà. Xác suất có lỗ cao
hơn thì tài khoản `app` có giá trị cao hơn, không phải thấp hơn.

### 2.2 "Nhóm" là gì, và bạn cần mấy nhóm

Nhóm (group) không phải tài khoản thứ hai. Nó là cách **cấp cùng một quyền cho nhiều tài khoản một
lúc**: file thuộc nhóm `www-data` thì mọi chương trình chạy bằng `www-data` đọc được.

Bạn cần đúng hai nhóm, và cả hai tự có sau khi tạo tài khoản `app`:

| Nhóm | Ai ở trong | Để làm gì |
|:---|:---|:---|
| `app` | chỉ tài khoản `app` | app ghi được vào thư mục upload của chính nó |
| `www-data` | nginx | nginx đọc được danh sách tài khoản của khu vực có mật khẩu (`0640 root:www-data`) |

Không cần tạo nhóm nào khác. Lệnh `useradd --system --user-group app` sinh luôn nhóm `app` cùng
tên — đó là lý do lệnh có tham số `--user-group`.

### 2.3 Khi nào cần thêm tài khoản, khi nào không

Luật một dòng: **một tài khoản cho một ranh giới tin cậy, không phải một tài khoản cho một service.**

Ranh giới tin cậy là chỗ mà hai bên **không được phép đọc dữ liệu của nhau**. Nếu chúng vốn đã đọc
chung một database thì chúng đã ở cùng một ranh giới, và tách tài khoản không mua thêm gì.

| Tình huống | Tách tài khoản? | Vì sao |
|:---|:---|:---|
| hai app của bạn, chung một database | không | chúng đã tin nhau qua database dùng chung |
| app của khách A cạnh app của khách B | **có** | dữ liệu hai khách không được đọc lẫn nhau, và đây là điều bạn phải nói được với khách |
| app của khách cạnh app cá nhân của bạn | **có** | một lỗ ở app cá nhân không được kéo theo dữ liệu khách |
| một app, nhiều thành phần (web + worker) | không | cùng một hệ thống, chỉ khác cách khởi động |
| bản cũ và bản mới trong lúc chuyển | không | cùng tài khoản, khác thư mục phát hành |

Nếu bạn làm dự án cho khách, tách tài khoản không còn là lựa chọn kỹ thuật mà là một dòng trong
cam kết: *dữ liệu của khách này không đọc được bằng app của khách kia*. Đó là thứ bạn phải làm
được, không phải thứ bạn cân nhắc.

Nếu tất cả là dự án của chính bạn: một tài khoản `app` cho tất cả là đủ, và thêm tài khoản chỉ để
cho đẹp thì đừng thêm.

### 2.4 Tách tài khoản **không** cứu được gì

Nói rõ bốn chỗ để bạn không mua nhầm bảo hiểm:

- **Không cứu dữ liệu khỏi SQL injection.** Tài khoản database của app vẫn xoá được bảng của chính
  nó — đó là quyền của nó, đúng theo thiết kế. Chỉ có sao lưu mới cứu.
- **Không giấu được bí mật khỏi kẻ đã chiếm app.** App phải đọc được `/etc/app/app.env`, nên kẻ
  chiếm được app cũng đọc được. Tách tài khoản giới hạn **phạm vi**, không giấu **nội dung**.
- **Không thay cho việc vá lỗ hổng phụ thuộc.** App cũ ba năm vẫn là app cũ ba năm, dù chạy dưới
  tài khoản nào.
- **Không chặn được leo thang đặc quyền ở nhân máy.** Nó biến "root ngay" thành "root sau, nếu hắn
  đủ kiên nhẫn". Vẫn đáng làm, nhưng không phải tường thành.

### 2.5 Những thứ không đáng làm ở quy mô một người

Đây là chỗ nghi thức ăn thời gian mà không mua gì:

- nhóm riêng cho từng vai trò (người đọc, người deploy, người kiểm) — bạn là người duy nhất, không
  có ai để phân biệt;
- mỗi app một nginx worker riêng — không cô lập được gì, worker vẫn chạy cùng một tài khoản;
- tự viết policy SELinux hoặc AppArmor — mất một ngày, và bạn sẽ tắt nó lần đầu app không khởi
  động được;
- Docker "để cô lập" — thêm một tầng phải cập nhật, và `-p 8080:8080` không có IP là bỏ qua tường
  lửa hoàn toàn;
- một tài khoản cho mỗi lập trình viên — bạn là lập trình viên duy nhất;
- tài khoản cho từng phiên bản phần mềm — phiên bản là thư mục, không phải người.

### 2.6 Nếu chỉ có một buổi cho phần an toàn

Làm theo đúng thứ tự này. Con số là thời gian một lần, không phải mỗi lần deploy.

| # | Việc | Thời gian | Cứu được gì |
|:--|:---|:---|:---|
| 1 | sao lưu database và thư mục upload, **và đã thử phục hồi một lần** | 20 phút | chính bạn: migration sai, xoá nhầm, app ghi đè dữ liệu |
| 2 | app chạy bằng `app`, mã chỉ đọc, upload ngoài webroot | 10 phút | một lỗ trong app thành sự cố nhỏ thay vì mất máy |
| 3 | không có `.env` trong repo hay trong artifact | 5 phút | khoá vào lịch sử git là khoá đã lộ, phải xoay hết |
| 4 | SSH chỉ bằng khoá, tường lửa, fail2ban | 15 phút | dò mật khẩu và quét cổng |
| 5 | tách tài khoản theo ranh giới tin cậy | 10 phút mỗi ranh giới | dữ liệu khách này không lọt sang khách kia |
| 6 | mọi thứ còn lại | sau, hoặc không bao giờ | — |

Việc 1 đứng trên việc 2 vì lý do rất thực tế: tách tài khoản không cứu bạn khỏi lỗi của chính mình,
mà ở quy mô này lỗi của chính mình xảy ra thường xuyên hơn bị tấn công rất nhiều. Và một bản sao
lưu chưa thử phục hồi thì không phải bản sao lưu — nó chỉ là một file nằm đó.

## 3. Cửa nào mở, cửa nào đóng

Máy chủ giống một toà nhà có nhiều cửa, mỗi cửa đánh một số gọi là **cổng** (port). Một dịch vụ
nghe ở cổng nào thì chỉ vào được dịch vụ đó qua cổng đó. Mở nhầm cửa là mở nhầm dịch vụ.

| Cổng | Ai vào được | Để làm gì | Mở hay đóng |
|:---|:---|:---|:---|
| 22 | chỉ bạn (khoá SSH, hoặc IP quản trị) | đăng nhập vào máy | mở |
| 80 | cả Internet | chuyển hướng sang 443, và chỗ xin chứng chỉ | mở |
| 443 | cả Internet | trang web thật, có mã hoá | mở |
| 3000 | chỉ trong máy | nginx chuyển tiếp vào app | **không** mở ra ngoài |
| 5432 | chỉ trong máy | app nối vào database | **không** mở ra ngoài |

Bảng này là những cổng **skill này mở**, không phải bản kiểm kê máy bạn: dự án chạy thêm dịch vụ
khác (mail, worker, game server) thì máy mở thêm cổng, và điều đó không sai. Điều sai là cổng nội
bộ (3000, 5432) hở ra Internet.

"Chỉ trong máy" nghĩa là chương trình trên chính máy chủ gọi được, còn từ Internet thì không. Muốn
kiểm chứng: từ máy tính của bạn chạy `nc -z <IP> 5432`, phải **không** kết nối được. Nối được là
database đang lộ, và nó sẽ bị quét trong vài giờ.

Kiểm bằng một lệnh, so với bảng trên:

```
sudo ss -lntp
```

## 4. Mấy thư mục quan trọng

Đường dẫn bắt đầu bằng `/` là đường dẫn tính từ gốc của ổ đĩa trên máy chủ. Bạn không cần nhớ hết,
chỉ cần nhớ **dữ liệu thật nằm ở đâu** và **chỗ nào không được xoá**.

| Đường dẫn | Trong đó có gì | Ai ghi được |
|:---|:---|:---|
| `/srv/app/current` | một đường tắt trỏ tới bản đang chạy | `root` |
| `/srv/app/releases/<thời điểm>/` | mã của từng bản, mỗi bản một thư mục | `root`, app chỉ đọc |
| `/srv/app/shared/uploads/` | file khách tải lên | `app` |
| `/srv/app/bin/phat-hanh.sh` | script phát hành và quay lui | `root` |
| `/srv/app/deploy.log` | nhật ký từng lần phát hành | `root`, quyền `0644` nên bạn đọc được |
| `/etc/app/app.env` | mật khẩu database, khoá bí mật | `root` ghi, `app` đọc |
| `/etc/nginx/sites-available/` | cấu hình site | `root` |
| `/etc/systemd/system/` | file mô tả cách khởi động app | `root` |
| `/var/log/app/` | log app tự ghi | `app` |
| `/var/log/nginx/` | log truy cập và lỗi | nginx |
| `/var/lib/app/` | dữ liệu app sinh ra khi chạy | `app` |
| `/var/backups/` | bản sao lưu database | `root` |

Hai điều đáng nhớ:

- **`releases` và `shared` tách nhau có lý do.** Phát hành bản mới là tạo thư mục mới trong
  `releases`, không đụng tới `shared`. Nhờ vậy file khách tải lên không mất khi bạn cập nhật, và
  quay lui không kéo theo dữ liệu.
- **`/srv/app/current` không phải thư mục thật.** Nó là một **đường tắt** (symlink): một cái tên
  trỏ sang chỗ khác. Đổi bản đang chạy là đổi chỗ nó trỏ tới, tức thời, không copy file nào. Kiểm
  bằng `readlink -f /srv/app/current`.

## 5. Từ điển

Cột giữa là nghĩa đời thường. Cột phải là điều bạn sẽ thấy hoặc phải làm, vì nghĩa mà không kèm
hậu quả thì không dùng được. Từ nào chưa gặp thì bỏ qua — quay lại khi gặp.

**Máy, tên miền, kết nối**

| Từ | Nghĩa đời thường | Vậy nên bạn thấy gì |
|:---|:---|:---|
| VPS | một máy tính thuê bao, chạy 24/7, bạn có toàn quyền | bạn phải tự cài mọi thứ; nhà cung cấp không cài hộ |
| IP | địa chỉ của máy trên Internet | đổi IP là đổi DNS, và mất 5–60 phút mới có hiệu lực |
| DNS | cuốn danh bạ dịch tên miền thành IP | sửa DNS xong chưa thấy đổi ngay là bình thường |
| bản ghi A | một dòng trong DNS: tên → IP | thiếu dòng này thì tên miền không trỏ về máy bạn |
| cổng (port) | số hiệu cửa của một dịch vụ trên máy | một máy có nhiều cửa; mở nhầm cửa là mở nhầm dịch vụ |
| HTTPS / TLS | kênh mã hoá giữa trình duyệt và máy chủ | không có nó, mật khẩu người dùng đi qua Internet dạng đọc được |
| chứng chỉ | giấy chứng nhận tên miền thuộc về bạn, có hạn | hết hạn là trình duyệt chặn; tự gia hạn nên bạn ít khi thấy |
| Let's Encrypt, certbot | nơi phát chứng chỉ miễn phí và công cụ tự gia hạn | chứng chỉ sống 90 ngày; hỏng gia hạn thì 90 ngày sau mới biết |

**Phần mềm trên máy**

| Từ | Nghĩa đời thường | Vậy nên bạn thấy gì |
|:---|:---|:---|
| nginx | phần mềm nhận kết nối từ Internet rồi chia việc | app có sống mà nginx cấu hình sai thì khách vẫn thấy lỗi |
| reverse proxy | nginx đứng trước app, chuyển tiếp request vào | app không lộ ra Internet; mọi request đi qua một chỗ để chặn |
| webroot | thư mục nginx coi là gốc của trang | đặt file bí mật vào đây là file đó tải được từ Internet |
| systemd | chương trình của hệ điều hành giữ các dịch vụ chạy | app chết thì nó tự bật lại; khởi động lại máy là app tự lên |
| unit / file service | một file mô tả: chạy cái gì, bằng tài khoản nào, chết thì sao | sửa file này rồi phải `daemon-reload` mới có tác dụng |
| journal, `journalctl` | sổ ghi sự kiện của hệ điều hành | log app nằm ở đây, không nằm trong thư mục dự án |
| user hệ thống | tài khoản chỉ để chạy một dịch vụ, không đăng nhập được | app bị chiếm thì thiệt hại dừng ở quyền của tài khoản đó |
| sandbox (systemd) | bộ giới hạn quyền của app ở mức hệ điều hành | app chỉ ghi được vài thư mục; ghi chỗ khác là lỗi ngay |
| tường lửa, ufw | danh sách cửa được mở | mặc định chặn hết; mở đúng ba cổng như mục 3 |
| fail2ban | tự chặn IP đăng nhập sai nhiều lần | bạn không thấy gì cho tới khi bị chặn nhầm và phải gỡ |
| logrotate | tự cắt log cũ để đĩa không đầy | đĩa đầy là app chết; đây là thứ âm thầm giữ nó không đầy |

**Phát hành và dữ liệu**

| Từ | Nghĩa đời thường | Vậy nên bạn thấy gì |
|:---|:---|:---|
| bản phát hành (release) | một thư mục mã đã đóng gói, không sửa sau khi tạo | mỗi lần deploy là một thư mục mới, bản cũ còn đó để quay lui |
| artifact | file nén chứa mã, đã build ở máy bạn | máy chủ không build, chỉ giải nén; nên máy chủ không cần trình biên dịch |
| deploy | đưa bản mới lên máy chủ và cho nó chạy | thường mất vài giây, không phải downtime nếu làm đúng |
| quay lui (rollback) | trả về bản trước khi bản mới hỏng | một lệnh, dưới 30 giây; nhưng dữ liệu đã đổi thì không quay lui được |
| kiểm sức khoẻ | gọi một địa chỉ nội bộ xem app còn sống | trả 200 trong 3 giây là sống; đây là điều kiện để giữ bản mới |
| migration | đoạn lệnh sửa cấu trúc database | chạy một lần, không chạy lại; luôn sao lưu trước |
| sao lưu, dump | bản chụp dữ liệu tại một thời điểm | có file dump chưa đủ; phải thử phục hồi mới biết nó dùng được |
| phục hồi (restore) | đổ bản sao lưu trở lại database | làm được hay không là thứ duy nhất chứng minh sao lưu có giá trị |
| biến môi trường, `.env` | chỗ để mật khẩu và cấu hình, tách khỏi mã | để trong repo là mật khẩu vào lịch sử git, phải đổi hết |
| symlink | một đường tắt trỏ sang chỗ khác | đổi bản đang chạy là đổi đường tắt, không copy file |
| quyền file | ai được đọc, ghi, chạy một file | đặt sai là app không đọc được file cấu hình, và lỗi hiện ra lúc khởi động |

**Khoá và đăng nhập**

| Từ | Nghĩa đời thường | Vậy nên bạn thấy gì |
|:---|:---|:---|
| khoá SSH | một cặp file: khoá riêng giữ ở máy bạn, khoá công khai đặt trên máy chủ | mất khoá riêng là mất đường vào; khoá công khai lộ thì không sao |
| passphrase | mật khẩu bảo vệ chính file khoá riêng | có nó thì mỗi phiên mới phải mở khoá một lần, gõ sai ba lần là bị hỏi lại |
| `ssh-agent` | chương trình giữ khoá đã mở trong bộ nhớ của phiên làm việc | đóng máy là agent quên; lệnh `ssh-add` để nạp lại |
| `authorized_keys` | danh sách khoá công khai được phép vào máy chủ | mỗi dòng là một người vào được; đọc file này là biết ai có cửa |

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

## 7. Bốn câu hỏi hay gặp nhất

**"Tôi muốn sửa một chữ trên web thì sửa ở đâu?"**
Ở máy của bạn, rồi phát hành bản mới. Không sửa file trên máy chủ: bản phát hành sau ghi đè, và
không ai còn biết máy đang chạy mã gì. Nếu chữ đó nằm trong database (bài viết, sản phẩm) thì sửa
qua trang quản trị của app, không cần phát hành.

**"File khách tải lên nằm ở đâu, cập nhật web có mất không?"**
`/srv/app/shared/uploads/`. Không mất: thư mục này nằm ngoài bản phát hành. Nhưng nó chỉ được sao
lưu nếu bạn sao lưu cả thư mục, không chỉ database.

**"Máy chủ khởi động lại thì web có tự lên không?"**
Có. systemd bật app cùng hệ điều hành, vì unit đã `enable`. Kiểm bằng `systemctl is-enabled app`,
phải ra `enabled`. Không tự lên chỉ khi unit chưa enable, hoặc app thoát ngay vì thiếu file cấu
hình — lúc đó `systemctl status app` nói lý do.

**"Tôi không biết gõ lệnh ở đâu."**
Mở terminal trên máy bạn (Windows: PowerShell hoặc Windows Terminal), rồi gõ
`ssh deploy@<IP máy chủ>`. Đó là bước "đăng nhập vào máy chủ"; sau đó mọi lệnh trong
`references/van-hanh.md` gõ tiếp ở dòng nhắc lệnh đó. Tệp kia mở đầu bằng đúng phần này.
