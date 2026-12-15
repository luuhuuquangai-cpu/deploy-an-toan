# Quy ước khi sửa tệp trong skill này

Dùng khi: sắp sửa một script, một template, hay một tệp tham chiếu trong skill này.
Trả về: ba việc phải giữ — 4S, kiểm cú pháp trên Windows, và hai bản skill.

## 1. Liên hệ 4S

Script trong skill này theo `4s` cấp full: mỗi script một việc (`S1`), log lỗi kèm tên module dạng
`[module.ham]` (`S4`), lỗi là giá trị trả về chứ không nuốt (`S4`), không có nhánh cho tình huống
không tồn tại. Khi sửa script: đọc `4s` trước, giữ nguyên cách đặt tên và cách log.

## 2. Kiểm cú pháp trên máy Windows

`bash -n` là phép kiểm tối thiểu, và trên Windows nó chỉ chạy được bằng Git Bash gọi trực tiếp:

```
"C:\Program Files\Git\bin\bash.exe" -n scripts/kiem-tra-may-chu.sh
```

`bash` trong `PATH` là `system32\bash.exe` (WSL) và trả `Bash/E_ACCESSDENIED`. Git Bash chạy trong
sandbox hẹp thì chết với `couldn't create signal pipe, Win32 error 5` — đó là sandbox chặn pipe,
không phải script hỏng; mở quyền cho đúng lệnh đó rồi chạy lại. Kiểm bằng tay thì ghi rõ là kiểm
bằng tay, đừng ghi "đã kiểm".

Sau khi sửa biểu thức nào trong `kiem-tra-may-chu.sh`, chạy `bash evals/kiem-thu-nopasswd.sh`: nó
kiểm đúng chuỗi mà script sẽ gặp, và bắt cả hai chiều — bỏ sót lỗi thật, và báo nhầm trên máy sạch.

## 3. Hai bản, một nguồn

Skill tồn tại ở hai chỗ cùng tên:

```
<workspace>/.dsh/skills/deploy-an-toan/    bản phát triển, có evals/ và git
~/.dsh/skills/deploy-an-toan/              bản global, dùng cho mọi dự án khác
```

Bản global được đọc lúc mở phiên, nên sửa xong mà không chép ra thì dự án khác vẫn nhận luồng cũ.
Sau mỗi đợt sửa, chép và đối chiếu hash từng tệp; đừng chép `evals/results/` (đó là kết quả chạy).
Sửa một bên rồi quên bên kia là cách làm hỏng skill trong im lặng.

## 4. Đặt tên và trỏ đường dẫn

Tên tệp nói việc, không nói số: `kiem-sau-deploy.md` chứ không `phan-4.md`. Trong tài liệu, trỏ
bằng **tên tệp**; chỉ dùng số mục cho chỗ nằm trong cùng một tệp. Số mục đổi khi tài liệu đổi, và
một con trỏ trỏ sai thứ tự còn tệ hơn không có con trỏ.
