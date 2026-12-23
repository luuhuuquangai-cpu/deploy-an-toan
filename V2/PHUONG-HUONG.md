# Phương hướng V2 — đề xuất

Tài liệu này giải thích V2 khác gì bản cũ, vì sao thứ tự đổi, đã kiểm cái gì và chưa kiểm cái gì.
Nó không chép lại nội dung skill; đọc `SKILL.md` để biết cách chạy.

## 1. Vấn đề của bản cũ

Bản `deploy-an-toan` hiện tại làm tốt phần thi công: mười bốn bước, mỗi bước có lệnh và phép kiểm,
đường lui một lệnh, bàn giao hai tầng. Nhưng nó có bốn lỗ về phía **trước** khi thi công:

1. **Deploy là trung tâm, đánh giá là phụ.** B0 (chẩn đoán máy) và B0.5 (hồ sơ dự án) nằm trong
   runbook như hai bước đánh số, đọc như phần mở đầu của việc dựng máy. Người dùng hỏi "máy này có
   đủ chuẩn không" nhận được một runbook, không nhận được một kết luận.
2. **Không có chuẩn.** Không có ngưỡng tài nguyên theo lớp sản phẩm, không có điểm, không có câu
   trả lời dạng "đủ / đủ có điều kiện / chưa đủ". B0 trả `SACH`/`LA`/`NGHI_BI_CHIEM` — đó là kết
   luận về **nguồn gốc máy**, không phải về **năng lực của máy**.
3. **Không có đường dựng.** Skill giả định đường duy nhất là dựng từ đầu. Máy đang chạy app, máy
   thiếu RAM, dự án có dữ liệu cá nhân — ba tình huống cần ba đường khác nhau, và bản cũ không có
   chỗ nào để người dùng chọn.
4. **Không soát repo.** B0.5 đọc dự án để lấy hồ sơ kiến trúc (sổ bí mật, số tiến trình), không
   soát bảo mật mã nguồn: bí mật trong lịch sử git, biến lọt vào bundle client, DB mở, IDOR, dump
   trong `public/`. Đây là nhóm lỗi hay gặp nhất và bản cũ chỉ chạm tới ở một dòng "bí mật ra khỏi
   repo" trong bước B9.

## 2. V2 tổ chức lại theo hai câu hỏi

Hai mục đích của bạn trở thành hai cổng, mỗi cổng có đầu vào, phép đo, điểm và kết luận. Cổng thứ
nhất không chỉ kết luận "đủ hay không": nó kết thúc bằng một bản lựa chọn cho người dùng.

| Cổng | Câu hỏi | Sản phẩm | Chặn gì |
|:---|:---|:---|:---|
| G1 khám VPS | máy này có đủ chuẩn cho sản phẩm này không, và nếu chưa thì có những hướng nào | `BAO-CAO-VPS.md` + điểm 20 + 1 trong 5 kết luận + **bảng lựa chọn** | mọi lệnh ghi lên máy |
| G2 soát repo | code này có lộ bí mật, lộ dữ liệu, lộ người dùng không | `BAO-CAO-REPO.md` + phát hiện có mã + 1 trong 4 kết luận | đóng gói artifact |
| G3 triển khai | làm theo hướng người dùng đã chọn | bản phát hành đang chạy | — |

Thứ tự bắt buộc: **cửa → khám máy (kèm lựa chọn) → soát mã → triển khai → kiểm → bàn giao.** Người
dùng nói "đăng nhập và deploy" thì việc đầu tiên là hỏi ba câu rồi chạy script khám, không phải
`ssh` rồi `apt install`.

Không có bước "chọn đường" riêng: agent đánh giá, đưa ra các lựa chọn kèm cái giá, người dùng chọn.
Máy đủ chuẩn thì không có gì phải chọn, và bản lựa chọn vẫn nằm trong báo cáo để người dùng biết
mình đang đứng ở đâu.

## 3. Vì sao thứ tự này, không phải thứ tự cũ

Ba lý do, mỗi lý do là một kiểu hỏng đủ phổ biến để chặn trước:

1. **Ghi trước là trao bí mật cho người đang ở trong máy.** `T6` đặt `DATABASE_URL` và khoá ký vào
   `/etc/app/app.env`. Máy có uid 0 lạ thì bước đó là quà. Vì vậy khám máy phải xong trước bước ghi
   đầu tiên, kể cả trước `T1`.
2. **Deploy trước khi soát repo là phát hành bí mật đã lộ.** Khoá trong lịch sử git đã bị sao chép
   ở mọi lần clone và mọi CI. Xoay khoá sau khi deploy nghĩa là bản đã chạy bằng khoá người khác
   biết. Soát trước, xoay trước, rồi mới đóng gói.
3. **Máy thiếu chuẩn thì deploy xong vẫn hỏng, chỉ hỏng chậm hơn.** 1 GB RAM cho app + Postgres
   không hỏng lúc deploy; nó hỏng ở tuần thứ ba, khi OOM killer chọn database. Biết trước thì chọn
   đường `C`/`D` rẻ hơn nhiều so với dựng lại sau sự cố.

## 4. Mới, giữ, bỏ so với bản cũ

| Phần | Bản cũ | V2 |
|:---|:---|:---|
| Đánh giá máy | `B0` ba kết luận về nguồn gốc | `G1` mười nhóm, điểm 20, năm kết luận, có ngưỡng theo lớp sản phẩm |
| Đánh giá dự án | `B0.5` hồ sơ kiến trúc | tách đôi: `G2` soát bảo mật mã nguồn; hồ sơ kiến trúc gọn lại trong `05-trien-khai.md` |
| Chọn cách làm | không có | cuối `G1`: năm hướng `A/B/C/D` + `E` (PaaS) với bảng giá thời gian/tiền/rủi ro, để người dùng chọn |
| Điểm và kết luận | không có | có, kèm mã thoát để dùng được trong `if` |
| Bí mật đã lộ | "xoay ở B9" | nguyên tắc riêng: **xoay trước khi deploy**, kèm bảng xoay theo loại |
| Chống khoá SSH ngoài | có (`mat-duong-vao.md`) | giữ, gộp vào `08-su-co.md`, kèm bốn đường mở lại |
| Phát hành, quay lui | `phat-hanh.sh` + năm cổng | giữ nguyên script, gộp vào `T9` + kiểm đường lui ngay sau lần phát hành đầu |
| Bàn giao | tám mục | giữ tám mục, thêm sổ rủi ro có mốc sửa và năm phép kiểm tệp bàn giao |
| Số tệp | 18 tham chiếu | 9 tham chiếu, 3 script, 4 mẫu |

Cái bị cắt có chủ ý: các tệp chuyên sâu về ma trận `sudo` (`nang-quyen.md`), nginx từng dòng
(`templates.md`), và nhật ký vận hành mười việc (`van-hanh.md`). Phần cốt lõi của chúng đã nằm
trong `T1…T10`, `05-trien-khai.md` và mục 6 của `BAN-GIAO.md`; phần còn lại là kiến thức tra cứu,
không phải bước bắt buộc. Nếu cần, chép lại từ bản cũ — chúng không xung đột với V2.

## 5. Cách dùng

Skill nằm trong workspace này ở `V2/`. Hai cách cài:

**Khuyến nghị — thay bản cũ tại chỗ:**

```
cp -r V2/* ~/.dsh/skills/deploy-an-toan/
```

Giữ nguyên tên `deploy-an-toan` để trigger cũ ("deploy lên VPS", `/deploy-an-toan`) vẫn khớp. Đây
là lựa chọn đúng nếu V2 sẽ là bản duy nhất: hai bản cùng tên trong hai thư mục là cách chắc chắn
nhất để chúng lệch nhau.

**Chạy song song để so sánh:** chép thành `~/.dsh/skills/deploy-an-toan-v2/` và sửa `name:` trong
frontmatter thành `deploy-an-toan-v2`. Chỉ nên làm trong thời gian thử, rồi chọn một.

Trước khi cài, đọc `SKILL.md` mục "Bảy cổng" và chạy thử hai script trên một máy không quan trọng.

## 6. Đã kiểm gì, chưa kiểm gì

Đã kiểm, trên máy này:

| Việc | Kết quả |
|:---|:---|
| `bash -n` ba script | đạt, không lỗi cú pháp |
| `soat-repo.sh` trên thư mục mẫu 5 tệp có cài sẵn 5 lỗi | bắt đủ 5: `.env`, khoá AWS, khoá Stripe, URL DB có mật khẩu, `5432:5432`, dump, SQL ghép chuỗi, CORS `*`; kết luận `KHONG_DEPLOY`, thoát mã 30 |
| `kham-vps.sh` chạy trên Git Bash (không có `sshd`, `apt`, `ss`, systemd) | không lỗi thời gian chạy; thiếu dữ liệu thì tính 0 điểm và ra `KHONG_DU` — đúng chiều fail-closed |
| sửa lỗi phân tích `df` khi tên filesystem có dấu cách | đã sửa và chạy lại: đọc đúng 85 GB trống, 64% dùng |

Chưa kiểm:

- `kham-vps.sh` trên VPS Linux thật (Ubuntu 24.04 hoặc Debian 12). Đây là việc đầu tiên nên làm
  khi có máy: chạy, đối chiếu từng nhóm bằng tay, rồi mới tin điểm.
- `phat-hanh.sh`: giữ nguyên từ bản cũ, không sửa dòng nào. Nó đã chạy trong các phiên trước của
  bản cũ; V2 không thêm phép kiểm nào cho nó.
- Các mẫu nginx/systemd: chép nguyên từ bản cũ, chỉ thêm một khối chặn `/phpmyadmin|/backup`.

## 7. Chỗ dễ lệch, và cách giữ

| Thứ | Nằm ở đâu | Khi sửa |
|:---|:---|:---|
| bảng EOL | `02-tieu-chuan.md` mục 4 **và** `eol_thang()` trong `kham-vps.sh` | sửa cả hai; đọc lại nguồn mỗi 6 tháng |
| ngưỡng lớp sản phẩm | `02-tieu-chuan.md` mục 2 **và** `cong_theo_lop()` | sửa cả hai; ngưỡng đổi khi sản phẩm đổi hình dạng |
| danh mục bí mật | `04-soat-repo.md` mục 2 **và** các mẫu `BM-*` trong `soat-repo.sh` | thêm mẫu mới ở cả hai |
| mã thoát | `SKILL.md` **và** đầu mỗi script | đổi thì đổi cả hai, nếu không `if` của người dùng sẽ sai |

Đây là giá của việc có cả bản chữ và bản máy: một luật hai chỗ. Cách giảm: bảng trong tài liệu chỉ
giữ số và lý do, script giữ mẫu; khi lệch, script là bản chạy và tài liệu là bản giải thích.

## 8. Ba câu cần bạn chốt

1. **V2 thay bản cũ, hay chạy song song một thời gian?** Đề xuất: thay tại chỗ, giữ bản cũ trong
   git history của workspace này.
2. **Ngưỡng lớp sản phẩm có khớp thực tế bạn đang chạy không?** `L2` = 2 vCPU / 4 GB / 80 GB. Nếu
   sản phẩm thật nhẹ hơn hoặc nặng hơn, sửa bảng ở `02-tieu-chuan.md` mục 2 và `cong_theo_lop()`.
3. **Có cần bản tiếng Anh của hai báo cáo không?** Hiện toàn bộ là tiếng Việt, kể cả mã phát hiện
   (`BM-10`, `DB-01`). Mã giữ nguyên tiếng Anh được nếu cần gửi cho người ngoài.

## 9. Rủi ro của chính V2

- **Grep bắt mẫu, không hiểu ngữ cảnh.** `exec(` trong script build là báo nhầm; `password: 'admin'`
  trong test cũng vậy. Vì thế mức mặc định của các mẫu chung là `NANG`, không phải `CHAN`, và mục 7
  của `04-soat-repo.md` nói rõ phải đọc tay route, phân quyền, luồng đăng nhập.
- **Điểm 20 không thay được phán đoán.** Nó là bản tóm tắt có bằng chứng; chặn cứng mới là thứ
  quyết định, và chặn cứng nằm ở danh sách ngắn, đọc được bằng mắt.
- **Script không biết ba thứ:** máy có snapshot hay không, nhà cung cấp có console hay không, ai đã
  dùng máy trước bạn. Cả ba phải hỏi người dùng và ghi vào mục 5 của báo cáo.
