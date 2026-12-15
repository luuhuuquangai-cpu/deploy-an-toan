# Kiểm sau khi phát hành

Dùng khi: vừa chuyển symlink sang bản mới, hoặc đang kiểm định kỳ một máy đang chạy.
Trả về: danh sách `HỎNG` phải sửa hoặc phải quay lui — rồi `ban-giao.md` khi sạch.

## 1. Kiểm từ ngoài vào, bằng script

```
bash scripts/kiem-tra-sau-deploy.sh https://vidu.example
```

Script kiểm đúng góc nhìn kẻ tấn công: chuyển hướng HTTP, phiên bản TLS, hạn chứng chỉ, header bảo
mật, header lộ phiên bản, 18 đường dẫn nhạy cảm, method `TRACE`, endpoint sức khoẻ. Mã thoát khác 0
khi có dòng `HỎNG`.

## 2. Kiểm từ trong ra, bằng script

```
bash scripts/kiem-tra-may-chu.sh
```

SSH, tường lửa, cổng đang nghe, user của tiến trình, quyền file bí mật, sandbox của unit, cập nhật
tự động, hẹn giờ gia hạn chứng chỉ. Chạy sau `quy-trinh.md` và mỗi tháng một lần.

## 3. Tám phép kiểm script không làm được

Phải làm tay, theo thứ tự này:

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

Dò route bằng chênh lệch 401 (có route, thiếu token) và 404 (không có route) — kỹ thuật này và hai
lỗi nữa nằm ở `lo-hong.md`.

## 4. Ba kết cục

| Kết quả | Làm gì |
|:---|:---|
| không có dòng `HỎNG` | ghi bàn giao theo `ban-giao.md` |
| có `HỎNG` mà bản mới gây ra | quay lui theo `phat-hanh.md`, rồi sửa ở máy build |
| có `HỎNG` có từ trước | ghi thành việc còn treo trong bàn giao, kèm mức ưu tiên |

Cảnh báo còn lại phải nêu kèm lý do, không giấu trong log. `HỎNG` còn treo mà báo xong là lần phát
hành sau không biết cái nào mới.
