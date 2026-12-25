# Sự cố: mất đường vào, và nghi bị chiếm

Dùng khi: mất SSH, hoặc có dấu hiệu bị chiếm ở G1 nhóm 7.
Trả về: một đường vào dự phòng, hoặc một quyết định dựng lại máy.

Hai sự cố khác nhau, hai cách xử lý khác nhau. Nhầm hai cái là mất thêm thời gian.

## 1. Mất đường vào SSH

Triệu chứng: `Permission denied (publickey)`, hoặc `Connection refused`, hoặc hết giờ.

Trước khi làm gì, trả lời ba câu, theo thứ tự:

1. **Có phiên nào còn mở không?** Terminal cũ, `tmux`/`screen` từ máy khác, phiên của đồng nghiệp.
   Một phiên còn mở là đường vào tốt nhất — dùng nó sửa `sshd_config` rồi `systemctl reload ssh`.
2. **Console của nhà cung cấp có hoạt động không?** VNC/noVNC/serial console trong panel. Phần lớn
   nhà cung cấp có, và đó là lý do `01-kham-vps.md` coi "không có console" là chặn cứng.
3. **Có cách nào khác không?** Khoá đã cấu hình trong panel (DigitalOcean "SSH Keys", Vultr, AWS
   EC2 Instance Connect), `cloud-init` chạy lại, hoặc chế độ rescue.

Bốn đường mở lại, rẻ tới đắt:

| Đường | Làm gì | Mất gì |
|:---|:---|:---|
| console | đăng nhập bằng mật khẩu root đã đặt lúc tạo máy | không |
| panel đẩy khoá | thêm khoá công khai qua panel, khởi động lại | một lần reboot |
| rescue mode | boot vào hệ tối thiểu, mount ổ, sửa `/etc/ssh/sshd_config` | downtime |
| snapshot cũ | khôi phục snapshot trước lần đổi cấu hình | dữ liệu sau snapshot |

Sửa gì khi vào được, theo đúng thứ tự này — sai thứ tự là mất đường vào lần hai:

```
sshd -T | grep -E '^(permitrootlogin|passwordauthentication|allowusers|pubkeyauthentication) '
ls -l /home/<user>/.ssh/authorized_keys
stat -c '%a %U:%G' /home/<user> /home/<user>/.ssh /home/<user>/.ssh/authorized_keys
tail -50 /var/log/auth.log        # hoặc journalctl -u ssh -n 50
```

Ba nguyên nhân thật, gặp nhiều hơn mọi nguyên nhân khác:

1. **Quyền sai.** `~/.ssh` phải `700`, `authorized_keys` phải `600`, thư mục nhà không được ghi bởi
   người khác (`group`/`other` không có `w`). `sshd` từ chối khoá mà không nói lý do.
2. **`AllowUsers` không có tên bạn.** Tắt mật khẩu xong mới thấy mình không nằm trong danh sách.
3. **SELinux/AppArmor chặn đọc tệp khoá** — `restorecon -R ~/.ssh` (RHEL) hoặc kiểm
   `aa-status` (Ubuntu).

Bài học để lần sau không lặp: mở phiên thứ hai **trước khi** đóng phiên thứ nhất, mỗi lần đổi
`sshd_config`. Đó là phép kiểm của `T2`, và nó tồn tại vì chuyện này đã xảy ra.

## 2. Nghi bị chiếm

Dấu hiệu: tiến trình chạy từ `/tmp`, `ld.so.preload` có nội dung, uid 0 thứ hai, khoá lạ, cổng lạ,
tải CPU cao bất thường, `/etc/passwd` sửa gần đây.

**Không sửa gì trước.** Sửa là xoá bằng chứng, và bằng chứng là thứ duy nhất nói được cái gì đã bị
lấy. Bảy bước, đúng thứ tự:

1. **Ghi giờ và tình trạng.** `date -u`, ai đang online, cái gì đang chạy. Chụp màn hình console
   nếu có.
2. **Cắt đường vào, không xoá máy.** Chặn IP nguồn ở tường lửa nhà cung cấp nếu biết; đổi mật khẩu
   panel; **không** `reboot` (xoá bộ nhớ, mất tiến trình đang chạy), **không** `apt upgrade`.
3. **Chụp bằng chứng ra ngoài máy.** `journalctl -b --no-pager > /tmp/ev-journal.txt`,
   `ps auxf`, `ss -lntup`, `crontab -l` mọi user, `find /etc/systemd/system -name '*.service'`,
   `authorized_keys` của mọi user, `lsof -i`. Chép ra bằng `scp` — đừng để trên máy bị chiếm.
4. **Xác định mức xâm nhập.** Có uid 0 lạ hoặc `ld.so.preload` là mức root: máy này không sửa sạch
   được. Kết luận ở bước này quyết định bước 5.
5. **Dựng máy mới, đừng dọn máy cũ.** Dọn một máy bị vào ở mức root là việc không có điểm kết thúc:
   không có danh sách đầy đủ những gì đã bị đổi.
6. **Xoay mọi bí mật đã từng nằm trên máy.** Database, JWT, API, SMTP, khoá SSH, chứng chỉ TLS nếu
   khoá riêng ở trên máy. Theo bảng ở `04-soat-repo.md` mục 4.
7. **Viết lại những gì đã biết.** Một trang: giờ phát hiện, dấu hiệu, cửa vào nghi ngờ, bí mật đã
   xoay, thời gian downtime. Trang đó là thứ dùng khi phải báo người khác.

Ba thứ **không** làm, kể cả khi trông hợp lý:

- `kill` tiến trình lạ trước khi chụp bằng chứng — mất luôn đường dẫn tới tệp và tới lệnh khởi
  động.
- Cài công cụ quét rootkit trên máy đang nghi — kết quả không đáng tin, và cài gói là ghi lên máy.
- Đổi mật khẩu rồi tiếp tục dùng máy — kẻ đã vào thường còn một đường khác.

## 3. Sau sự cố

Máy mới dựng lại theo đường `A`, và G1 chạy lại từ đầu trên máy mới. Bài học từ sự cố vào
`BAN-GIAO.md` mục 8 (cửa vào nào đã bị dùng, kiểm gì để phát hiện sớm hơn), không vào một tệp riêng
— tệp riêng sẽ không ai đọc.

Nếu sự cố xảy ra sau khi deploy xong: báo người dùng trong cùng lượt, kèm ba dòng — cái gì bị lộ,
đã xoay gì, còn gì chưa. Không chờ tới khi có kết luận đầy đủ: thời gian để lộ càng dài thì chi phí
càng lớn.
