#!/usr/bin/env bash
#
# chan-doan-may.sh — đọc một máy chủ lạ rồi kết luận nó có đủ an toàn để đặt bí mật lên không.
#
#   scp chan-doan-may.sh <user>@<host>:/tmp/
#   ssh -t <user>@<host> 'sudo bash /tmp/chan-doan-may.sh'
#
# CHỈ ĐỌC. Không cài gói, không tạo thư mục, không sửa tệp, không đổi cấu hình, không khởi động lại
# gì. Chạy hai lần liền phải ra cùng kết quả và máy không đổi trạng thái.
#
# Khác với kiem-tra-may-chu.sh: script kia chấm điểm một máy do skill này dựng nên, nên nó giả định
# /srv/app, service app và /etc/app/app.env đã tồn tại. Script này đọc máy chưa biết là gì, nên không
# giả định gì cả, và không chấm điểm — nó chỉ liệt kê và cảnh báo.
#
# Mã thoát: 0 = SẠCH, 1 = LẠ, 2 = NGHI BỊ CHIẾM, 3 = không chạy được vì thiếu quyền.

set -uo pipefail

SO_LA=0
SO_NGHI=0

thong_tin() { printf 'INFO  %s\n' "$*"; }
canh()      { SO_LA=$((SO_LA + 1));   printf 'LA    %s\n' "$*"; }
nghi()      { SO_NGHI=$((SO_NGHI + 1)); printf 'NGHI  %s\n' "$*"; }
muc()       { printf '\n--- %s ---\n' "$*"; }

[[ "$(id -u)" -eq 0 ]] || {
  printf 'Cần chạy bằng root: sudo bash %s\n' "$0" >&2
  exit 3
}

# 1. Danh tính máy: biết đang nói chuyện với cái gì trước khi nói tiếp.
kiem_danh_tinh() {
  muc "1. Danh tính máy"
  local os_name
  os_name="$( . /etc/os-release 2>/dev/null; printf '%s' "${PRETTY_NAME:-không rõ}" )"
  thong_tin "hệ điều hành: $os_name"
  thong_tin "kernel: $(uname -r)"
  thong_tin "uptime: $(uptime -p 2>/dev/null || uptime)"
  thong_tin "ảo hoá: $(systemd-detect-virt 2>/dev/null || echo không rõ)"
  thong_tin "CPU: $(nproc) lõi"
  thong_tin "RAM: $(free -m 2>/dev/null | awk '/^Mem:/ {print $2 " MB, còn " $7 " MB"}')"
  local ngay_cai
  ngay_cai="$(stat -c '%y' /var/log/installer 2>/dev/null || echo không rõ)"
  thong_tin "dấu vết cài đặt: $ngay_cai"
}

# 2. Ai vào được máy này. Một khoá lạ trong authorized_keys là cửa hậu có sẵn.
kiem_nguoi_vao() {
  muc "2. Ai vào được"
  local uid0
  uid0="$(awk -F: '$3 == 0 {print $1}' /etc/passwd | tr '\n' ' ')"
  if [[ "$(awk -F: '$3 == 0' /etc/passwd | wc -l)" -gt 1 ]]; then
    nghi "có nhiều tài khoản uid 0: $uid0 — chỉ root được có uid 0"
  else
    thong_tin "tài khoản uid 0: $uid0"
  fi

  local co_shell
  co_shell="$(awk -F: '$3 >= 1000 && $3 < 65534 && $7 !~ /(nologin|false|sync)$/ {print $1}' /etc/passwd | tr '\n' ' ')"
  thong_tin "user thường đăng nhập được: ${co_shell:-không có}"
  thong_tin "nhóm sudo: $(getent group sudo 2>/dev/null | cut -d: -f4)"

  local f home n quyen
  for home in /root /home/*; do
    f="$home/.ssh/authorized_keys"
    [[ -f "$f" ]] || continue
    n="$(grep -cE '^[^#[:space:]]' "$f" 2>/dev/null)"
    quyen="$(stat -c '%a %U:%G' "$f" 2>/dev/null)"
    thong_tin "authorized_keys $f: ${n:-0} khoá, quyền $quyen"
    if grep -qE '^[^#]*command=' "$f" 2>/dev/null; then
      canh "$f có khoá kèm command= — khoá này chạy một lệnh cố định, xác nhận với chủ máy"
    fi
  done

  local dang_nhap
  dang_nhap="$(last -n 8 -w 2>/dev/null | head -n 8)"
  if [[ -n "$dang_nhap" ]]; then
    thong_tin "lần đăng nhập gần nhất:"
    printf '%s\n' "$dang_nhap" | sed 's/^/        /'
  fi
}

# 3. Cái gì đang chạy. Cổng 80/443 đã bị ai giữ là thứ sẽ đụng nginx.
kiem_dang_chay() {
  muc "3. Đang chạy gì"
  local so_unit
  so_unit="$(systemctl list-units --type=service --state=running --no-legend 2>/dev/null | wc -l)"
  thong_tin "service đang chạy: $so_unit"
  systemctl list-units --type=service --state=running --no-legend 2>/dev/null |
    awk '{print $1}' | head -n 40 | sed 's/^/        /'

  local hong
  hong="$(systemctl --failed --no-legend 2>/dev/null | awk '{print $1}' | tr '\n' ' ')"
  [[ -n "$hong" ]] && canh "service ở trạng thái failed: $hong"

  thong_tin "cổng đang nghe (không tính loopback):"
  local dong dia_chi
  while IFS= read -r dong; do
    dia_chi="$(awk '{print $4}' <<<"$dong")"
    case "$dia_chi" in
      127.0.0.1:*|\[::1\]:*|*%lo:*) continue ;;
    esac
    thong_tin "        $dia_chi"
    case "${dia_chi##*:}" in
      22|80|443) : ;;
      *) canh "cổng ${dia_chi##*:} nghe ra ngoài loopback — sẽ đụng hoặc đang lộ" ;;
    esac
  done < <(ss -lntH 2>/dev/null)
}

# 4. Cái gì tự chạy. Cron là chỗ kinh điển để cài lại sau khi máy bị chiếm.
kiem_tu_chay() {
  muc "4. Cái gì tự chạy"
  local f
  for f in /var/spool/cron/crontabs/* /var/spool/cron/* /etc/crontab; do
    [[ -f "$f" ]] || continue
    thong_tin "crontab: $f"
    grep -vE '^\s*(#|$)' "$f" 2>/dev/null | head -n 10 | sed 's/^/        /'
    if grep -qE '(curl|wget)[^|]*\|[[:space:]]*(bash|sh)' "$f" 2>/dev/null; then
      nghi "$f có dòng tải mã từ mạng rồi chạy ngay — dấu hiệu cài lại phổ biến nhất"
    fi
    if grep -qE '(base64[[:space:]]+-d|/dev/tcp/|python[0-9.]*[[:space:]]+-c)' "$f" 2>/dev/null; then
      nghi "$f có lệnh mã hoá hoặc kết nối thô — đọc kỹ trước khi tin máy này"
    fi
  done

  for f in /etc/cron.d/*; do
    [[ -f "$f" ]] || continue
    thong_tin "cron.d: $f"
  done

  local timer
  timer="$(systemctl list-timers --all --no-legend 2>/dev/null |
    awk '{for (i = 1; i <= NF; i++) if ($i ~ /\.timer$/) {print $i; break}}' | tr '\n' ' ')"
  thong_tin "timer: ${timer:-không có}"

  [[ -x /etc/rc.local ]] && canh "/etc/rc.local tồn tại và chạy được — đọc nội dung"
}

# 5. Dấu hiệu bị chiếm. Đây là nhóm quyết định có được đặt bí mật lên máy hay không.
kiem_dau_hieu_chiem() {
  muc "5. Dấu hiệu bị chiếm"

  if [[ -s /etc/ld.so.preload ]]; then
    nghi "/etc/ld.so.preload có nội dung: $(head -c 200 /etc/ld.so.preload) — thư viện chèn vào mọi tiến trình"
  else
    thong_tin "/etc/ld.so.preload trống hoặc không có"
  fi

  local tien_trinh
  tien_trinh="$(ps -eo pid,user,args --no-headers 2>/dev/null |
    awk '$3 ~ /^\/(tmp|dev\/shm|var\/tmp)\// {print $1 " " $2 " " $3}' | head -n 10)"
  if [[ -n "$tien_trinh" ]]; then
    nghi "tiến trình chạy từ thư mục tạm: $(printf '%s' "$tien_trinh" | tr '\n' ';')"
  else
    thong_tin "không có tiến trình chạy từ /tmp, /dev/shm, /var/tmp"
  fi

  local setuid
  setuid="$(find /tmp /var/tmp /dev/shm /home /opt /srv -xdev -type f -perm -4000 2>/dev/null | head -n 10)"
  if [[ -n "$setuid" ]]; then
    nghi "file setuid nằm ngoài thư mục hệ thống: $(printf '%s' "$setuid" | tr '\n' ' ')"
  else
    thong_tin "không có file setuid lạ ngoài thư mục hệ thống"
  fi

  local da_xoa
  da_xoa="$(ls -l /proc/*/exe 2>/dev/null | grep -c 'deleted' || true)"
  if [[ "${da_xoa:-0}" -gt 0 ]]; then
    canh "$da_xoa tiến trình đang chạy từ binary đã bị xoá — thường là sau khi nâng cấp gói, nhưng cũng là dấu hiệu thay binary"
  fi

  local miner
  miner="$(ps -eo args --no-headers 2>/dev/null |
    grep -Ei 'xmrig|kdevtmpfsi|kinsing|minerd|stratum\+tcp' | grep -v grep | head -n 5)"
  [[ -n "$miner" ]] && nghi "tiến trình giống đào tiền mã hoá: $(printf '%s' "$miner" | tr '\n' ';')"

  local so_sai
  so_sai="$(journalctl -u ssh -u sshd --since '-7 days' 2>/dev/null | grep -c 'Failed password' || true)"
  if [[ "${so_sai:-0}" -gt 500 ]]; then
    canh "$so_sai lần đăng nhập SSH sai trong 7 ngày — máy đang bị dò, chưa chắc đã vào được"
  else
    thong_tin "đăng nhập SSH sai trong 7 ngày: ${so_sai:-0}"
  fi
}

# 6. Cái gì đã có sẵn sẽ đụng với việc mình sắp làm.
kiem_dung_do() {
  muc "6. Đã có gì sẵn"
  if [[ -d /etc/nginx/sites-enabled ]]; then
    local site
    site="$(ls -1 /etc/nginx/sites-enabled 2>/dev/null | tr '\n' ' ')"
    thong_tin "nginx site đang bật: ${site:-không có}"
    [[ -n "$site" ]] && canh "đã có site nginx — xác nhận site nào được giữ trước khi thêm site mới"
  else
    thong_tin "chưa có nginx"
  fi

  local db
  db="$(systemctl list-units --type=service --no-legend 2>/dev/null |
    grep -Eo '(postgresql|mysql|mariadb|redis-server|mongod)[^ ]*' | tr '\n' ' ')"
  [[ -n "$db" ]] && canh "có sẵn database/dịch vụ dữ liệu: $db — không đụng tới dữ liệu của người khác"

  [[ -d /srv/app ]] && canh "/srv/app đã tồn tại — có thể là bản cài cũ, xác nhận trước khi ghi đè"
  [[ -d /etc/app ]] && canh "/etc/app đã tồn tại — kiểm /etc/app/app.env cũ trước khi thay"

  local web_root
  for web_root in /var/www /srv/www /opt/app; do
    [[ -d "$web_root" ]] && thong_tin "thư mục web có sẵn: $web_root ($(ls -1 "$web_root" 2>/dev/null | head -n 5 | tr '\n' ' '))"
  done
}

# 7. Tài nguyên. Đầy đĩa là app chết sau ba tuần, và không ai nhớ ra để kiểm.
kiem_tai_nguyen() {
  muc "7. Tài nguyên"
  thong_tin "đĩa: $(df -h / 2>/dev/null | awk 'NR == 2 {print $4 " còn trống trên " $2 " (" $5 " đã dùng)"}')"
  thong_tin "inode: $(df -i / 2>/dev/null | awk 'NR == 2 {print $4 " còn trống (" $5 " đã dùng)"}')"

  local phan_tram
  phan_tram="$(df --output=pcent / 2>/dev/null | tail -n 1 | tr -dc '0-9')"
  if [[ -n "$phan_tram" ]] && [[ "$phan_tram" -ge 85 ]]; then
    canh "đĩa đã dùng ${phan_tram}% — kiểm cái gì đang chiếm chỗ trước khi thêm bản phát hành"
  fi
}

printf 'Chẩn đoán máy chủ — chỉ đọc, không thay đổi gì\n'
printf 'Chạy lúc: %s\n' "$(date -Is)"

kiem_danh_tinh
kiem_nguoi_vao
kiem_dang_chay
kiem_tu_chay
kiem_dau_hieu_chiem
kiem_dung_do
kiem_tai_nguyen

printf '\n=== Kết luận ===\n'
printf 'dấu hiệu bị chiếm: %d, điều cần xác nhận: %d\n' "$SO_NGHI" "$SO_LA"

if ((SO_NGHI > 0)); then
  printf 'KET_LUAN=NGHI_BI_CHIEM\n'
  printf 'Không ghi gì lên máy này. Chuyển references/su-co.md (xử lý sự cố) trước mọi việc khác.\n'
  exit 2
fi

if ((SO_LA > 0)); then
  printf 'KET_LUAN=LA\n'
  printf 'Máy không có dấu hiệu bị chiếm, nhưng có thứ chưa rõ nguồn gốc.\n'
  printf 'Báo từng dòng LA cho người dùng và hỏi trước khi ghi.\n'
  exit 1
fi

printf 'KET_LUAN=SACH\n'
printf 'Máy không có dấu hiệu bất thường. Được phép dựng máy theo B1.\n'
exit 0
