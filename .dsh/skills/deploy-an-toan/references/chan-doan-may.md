# B0 — chẩn đoán máy, chỉ đọc

Dùng khi: đã có phiên SSH (tình huống A ở `vao-cua.md`) và **chưa ghi gì** lên máy.
Trả về: một trong ba kết luận `SACH` / `LA` / `NGHI_BI_CHIEM`, kèm chế độ làm việc.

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
| `SACH` | không có dấu hiệu bị chiếm, không có app lạ | dựng máy theo `quy-trinh.md` |
| `LA` | có app hoặc user chưa rõ nguồn gốc | dừng, báo từng dòng, hỏi trước khi ghi |
| `NGHI_BI_CHIEM` | có dấu hiệu ở nhóm 5 | **không ghi gì lên máy**, chuyển `su-co.md` |

Luật tuyệt đối: mã thoát khác 0 thì **không** chạy B1. Kết luận `NGHI_BI_CHIEM` mà vẫn đặt
`/etc/app/app.env` lên máy là trao mật khẩu database và khoá ký cho người đang ở trong máy. Máy bị
chiếm ở mức root thì không sửa được cho sạch — dựng máy mới, đừng deploy lên máy cũ.

Ghi kết luận vào tệp phiên (`bang_chung=B0:SACH ...`) cùng vài con số đã đọc, để lần sau không phải
chạy lại và để biết máy đã đổi gì giữa hai phiên.

Chưa chạy `bash -n` và chưa chạy lần nào trên máy thật — đọc `kiem-chung.md` trước khi tin nó.
