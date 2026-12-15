# Những việc không làm

Dùng khi: đang cân nhắc một lệnh, một cách cấp quyền, hay một câu trả lời cho người dùng.
Trả về: lý do để không làm — và việc thay thế đúng, nằm ở tệp nào.

Mỗi dòng là một việc đã có người làm và đã trả giá. Cột phải là lý do, không phải lời khuyên.

## 1. Phát hành và sửa trên máy chủ

| Không làm | Vì sao |
|:---|:---|
| `git pull` trên production | mã trên máy chủ thành thứ không tái tạo được; build ở CI |
| sửa tay file trên máy chủ | lần phát hành sau xoá mất, và không ai biết đã sửa gì |
| deploy bằng root | một lỗi ở app thành toàn quyền máy |
| `chmod -R 777` để "cho nhanh" | mọi user trên máy ghi được vào mã |
| phát hành thứ chưa qua cổng A | sửa trên production là đắt nhất trong mọi cách sửa |

## 2. Tài khoản và quyền

| Không làm | Vì sao |
|:---|:---|
| tắt `PasswordAuthentication` trước khi khoá đã kiểm được bằng chính user đó | máy khoá mọi user ra ngoài, và đường mở lại chỉ còn console của nhà cung cấp |
| cấp `NOPASSWD` cho lệnh nhận tham số đường dẫn (`cat *`, `less *`, `tar *`, `find *`) | `sudo cat /etc/shadow` chạy được, nên tài khoản đó đọc được mọi tệp của root |
| đổi chủ cây web của site đang chạy sang `root` để "cho an toàn" | app mất quyền ghi vào chính thư mục của nó, và sự cố hiện ra lúc restart, không phải lúc sửa |
| dựng tầng phân quyền cho dự án một người | nhóm theo vai trò, ACL, policy SELinux tự viết: mất thời gian, và thứ duy nhất chúng cô lập là chính bạn |
| tách tài khoản giữa hai app dùng chung một database | chúng đã tin nhau qua database; tách ra không mua thêm gì mà mỗi lần thêm app lại phải nhớ thêm một user |

## 3. Bí mật và khoá

| Không làm | Vì sao |
|:---|:---|
| `.env` trong repo hoặc trong artifact | khoá vào lịch sử git thì phải coi như đã lộ, phải xoay |
| hỏi mật khẩu trong thẻ chat | mật khẩu nằm nguyên trong `~/.dsh/sessions/`, và đã vào log là phải đổi |
| nhận private key từ người dùng | khoá riêng không rời máy họ; việc cần làm chỉ là khoá công khai nằm trong `authorized_keys` |
| tạo khoá SSH hộ người dùng | khoá tạo trên máy agent là khoá họ không giữ, lần sau lại không vào được máy của chính họ |
| đưa mật khẩu vào `sshpass -p`, `echo \| ssh`, hay tham số lệnh | nằm trong lịch sử shell và trong `ps` của mọi user trên máy |
| ghi bí mật lên máy chưa chạy B0 | `/etc/app/app.env` là mật khẩu database và khoá ký; máy đang bị chiếm thì đó là quà, không phải cấu hình |
| tin lời "máy trắng, mới mua" mà không chạy B0 | VPS mua sẵn thường có bảng điều khiển, app cũ, hoặc khoá SSH của người khác |

## 4. Mạng, cổng và hạ tầng

| Không làm | Vì sao |
|:---|:---|
| mở 3306/5432/6379 ra Internet | bị quét trong vài giờ, brute force trong vài ngày |
| `docker run -p 8080:8080` không có IP | Docker ghi luật iptables riêng, ufw không chặn được |
| bật HSTS trước khi HTTPS chạy ổn | trình duyệt khoá cứng 1 năm, không có nút huỷ phía máy chủ |
| đặt `MemoryDenyWriteExecute=yes` cho Node/JVM/.NET | JIT cần bộ nhớ thực thi, app chết ngay khi khởi động |

## 5. Thẻ hỏi và bàn giao

| Không làm | Vì sao |
|:---|:---|
| đặt `root@<ip>` làm nhãn lựa chọn trong thẻ hỏi | người dùng bấm vào nhãn, nhận lại đúng chuỗi mẫu, và không có địa chỉ nào để kết nối |
| hỏi lại câu người dùng vừa bỏ trống | họ bỏ trống là đã trả lời; hỏi lại là lý do phổ biến nhất khiến họ đóng phiên |
| bàn giao bằng tám dòng chat rồi coi là xong | phiên đóng là mất; người dùng không có gì để đọc lại, và không ai biết máy đã có những gì |
| viết bàn giao bằng từ nghề mà không định nghĩa | người đọc không hiểu thì không dám đụng vào hệ thống, và lần sau vẫn phải gọi bạn |
