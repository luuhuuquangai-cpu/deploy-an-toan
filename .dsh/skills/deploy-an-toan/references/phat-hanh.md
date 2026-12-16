# Phát hành và quay lui

Dùng khi: máy đã dựng xong (B13 đạt), hoặc đang chạy bản cũ và cần đưa bản mới lên, hoặc bản vừa
phát hành hỏng và phải lùi.
Trả về: bản mới đang chạy và đã qua cổng E, hoặc bản cũ đã quay lại — rồi `kiem-sau-deploy.md`.

## 1. Năm cổng, chạy theo thứ tự, cổng nào trượt thì dừng

| Cổng | Nội dung | Trượt thì |
|:---|:---|:---|
| A | CI xanh: test, lint, audit phụ thuộc không có lỗi mức high | không tạo artifact |
| B | artifact có sha256, không chứa `.env`, `.git`, khoá | không tải lên máy chủ |
| C | sao lưu DB xong trước khi chạy migration | không chạy migration |
| D | kiểm sức khoẻ đạt sau khi chuyển symlink | tự quay lui (script làm) |
| E | kiểm bảo mật đạt sau khi phát hành | quay lui, không chờ "chắc là ổn" |

## 2. Chuẩn bị artifact (trên máy build, không phải trên production)

```
git archive --format=tar.gz --prefix= -o app-$(git rev-parse --short HEAD).tar.gz HEAD
tar -tzf app-<sha>.tar.gz | grep -E '(^|/)\.(env|git)' && echo "DỪNG: artifact có file cấm"
sha256sum app-<sha>.tar.gz
```

Build trên CI, không build trên máy chủ: máy chủ production không cần trình biên dịch, và mỗi
công cụ build trên đó là một bề mặt tấn công thêm.

## 3. Đưa lên máy chủ

```
scp app-<sha>.tar.gz app-<sha>.tar.gz.sha256 deploy@IP:/srv/app/incoming/
ssh deploy@IP
sudo -n /srv/app/bin/phat-hanh.sh
```

Lời gọi **không có tham số**, và đó không phải chuyện viết tắt: nó là điều kiện để phát hành không
cần mật khẩu root. Luật sudoers không có tham số chỉ khớp đúng lời gọi không tham số (`nang-quyen.md`
mục 12), nên `deploy` không truyền được đường dẫn khác vào script. Script tự lấy bản mới nhất trong
`/srv/app/incoming` và tự kiểm sha256 từ tệp `<artifact>.sha256` đi kèm.

`-n` cũng không phải trang trí: nó làm lệnh **thất bại thay vì treo** khi luật chưa đúng. Một lệnh
`sudo` treo chờ mật khẩu trong script tự động là kiểu hỏng tệ nhất — không có thông tin mới, chỉ có
thời gian chờ.

Đường dẫn tường minh vẫn dùng được khi người vận hành ngồi ở terminal có mật khẩu:

```
sudo /srv/app/bin/phat-hanh.sh /tmp/app-<sha>.tar.gz <sha256>
```

Script `scripts/phat-hanh.sh` (đặt ở `/srv/app/bin/`, chủ `root:root`, quyền `0750`) làm đúng
trình tự: khoá chống chạy chồng → kiểm sha256 → giải nén vào `releases/<thời điểm>` → kiểm file
cấm → `chown root:app`, `chmod` chỉ đọc → chuyển symlink → `systemctl restart` → kiểm sức khoẻ 20
lần, mỗi lần cách 2 giây → không đạt thì tự quay lui → giữ 5 bản gần nhất. Xong thì nó dọn gói vừa
dùng khỏi `/srv/app/incoming`.

Tên bản có mili giây (`2026-12-13T04-15-02-137Z`) để hai lần phát hành sát nhau không đụng tên và
vẫn sắp xếp được. Trượt kiểm sức khoẻ thì script quay lui, rồi **thoát với mã 1** — không bao giờ
in "Xong" cho một bản vừa bị bỏ. Trạng thái thật nằm ở `/srv/app/deploy.log`, mỗi dòng một sự kiện.

Biến môi trường của script: `APP_DIR` (mặc định `/srv/app`), `APP_USER` (`app`), `SERVICE` (`app`),
`HEALTH_URL` (`http://127.0.0.1:3000/healthz`), `KEEP_RELEASES` (`5`), `HEALTH_RETRIES` (`20`).
Đổi ở chỗ script gọi, đừng sửa thẳng trong script.

**Cổng nội bộ là một quyết định, không phải hằng số.** `3000` là mặc định của template và của
script; máy thật có thể dùng cổng khác, và cổng thật phải khớp ở ba chỗ: `Environment=PORT=` trong
unit, `proxy_pass` trong nginx, và `HEALTH_URL` khi gọi script. Cổng của máy này ghi ở
`/srv/app/BAN-GIAO.md` mục 2 — đọc ở đó, đừng chép từ tài liệu.

## 4. Migration và theo dõi

Migration phải tương thích ngược, sao lưu trước khi chạy; xong thì theo dõi 15 phút. Chi tiết:
`cau-hinh.md`.

Thứ tự không đổi được: **sao lưu → migration → chuyển symlink → kiểm sức khoẻ**. Sao lưu sau
migration là sao lưu một cái đã hỏng.

## 5. Quay lui

```
sudo -n /srv/app/bin/phat-hanh.sh --quay-lui
```

Một lệnh, không mật khẩu, mục tiêu dưới 30 giây. Luật sudoers cho đúng lời gọi này là dòng 2 ở
`nang-quyen.md` mục 12.

Hoặc làm tay, ba lệnh:

```
sudo ln -sfn releases/<bản trước> /srv/app/.current.tmp
sudo mv -Tf /srv/app/.current.tmp /srv/app/current
sudo systemctl restart app && curl -fsS http://127.0.0.1:3000/healthz
```

Khối làm tay này cần **mật khẩu**, và có lý do: `ln` và `mv` không nằm trong ba luật hẹp, nên chúng
không thuộc đường phát hành không mật khẩu. Đường lui không mật khẩu là lệnh `--quay-lui` ở trên —
script làm đúng hai bước symlink rồi tự kiểm sức khoẻ. Khối này chỉ dùng khi script không chạy được.

Quay lui xong phải kiểm lại bằng `scripts/kiem-tra-sau-deploy.sh` và ghi vào nhật ký phát hành:
giờ, bản bị bỏ, lý do. Bản bị bỏ giữ lại, không xoá, để còn đọc log và tái hiện.

Dữ liệu: nếu migration đã chạy và không tương thích ngược, quay lui mã sẽ hỏng dữ liệu. Lúc đó
đường lui là khôi phục bản dump ở mục 4, và phải nói rõ với người dùng là mất dữ liệu phát sinh
sau mốc dump.

## 6. Vì sao đổi symlink bằng hai bước

`ln -sfn` gỡ symlink cũ rồi tạo symlink mới: giữa hai thao tác đó, `/srv/app/current` không tồn
tại. nginx đọc đường dẫn đúng vào khoảnh khắc đó thì trả 502, và trên site có lưu lượng thì việc
này xảy ra thật.

Hai bước `ln -sfn` vào tên tạm rồi `mv -Tf` đè lên `current` chỉ có **một** lệnh chạm vào đường
dẫn thật, và `rename(2)` là thao tác nguyên tử: `current` luôn trỏ vào một bản có thật, hoặc bản
cũ, hoặc bản mới. Làm tay thì giữ đúng hai bước; bỏ `mv -Tf` là quay lại cửa sổ 502.
