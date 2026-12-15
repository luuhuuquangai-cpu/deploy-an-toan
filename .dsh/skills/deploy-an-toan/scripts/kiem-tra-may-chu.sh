#!/usr/bin/env bash
#
# kiem-tra-may-chu.sh — kiểm cấu hình máy chủ từ bên trong. Chạy bằng root trên chính máy chủ.
#
#   sudo bash kiem-tra-may-chu.sh
#   sudo APP_ENV_FILE=/etc/app/app.env bash kiem-tra-may-chu.sh
#
# Mã thoát 1 khi có dòng HỎNG. CẢNH không làm hỏng lần chạy.
# Đây là phần bổ sung cho kiem-tra-sau-deploy.sh: script kia nhìn từ ngoài, script này nhìn từ trong.

set -uo pipefail

ENV_FILE="${APP_ENV_FILE:-/etc/app/app.env}"
APP_DIR="${APP_DIR:-/srv/app}"
APP_USER="${APP_USER:-app}"
SERVICE="${SERVICE:-app}"

DAT=0
HONG=0
CANH=0

dat()  { DAT=$((DAT + 1));  printf 'ĐẠT   %s\n' "$*"; }
hong() { HONG=$((HONG + 1)); printf 'HỎNG  %s\n' "$*"; }
canh() { CANH=$((CANH + 1)); printf 'CẢNH  %s\n' "$*"; }

[[ "$(id -u)" -eq 0 ]] || { printf 'Cần chạy bằng root: sudo bash %s\n' "$0" >&2; exit 2; }

kiem_ssh() {
  local cau_hinh
  if [[ ! -f /etc/ssh/sshd_config ]]; then
    canh "không thấy /etc/ssh/sshd_config — bỏ qua phép kiểm SSH"
    return 0
  fi
  cau_hinh="$(sshd -T 2>/dev/null)" || { canh "sshd -T hỏng, không đọc được cấu hình"; return 0; }

  grep -qx 'passwordauthentication no' <<<"$cau_hinh" &&
    dat "SSH không cho đăng nhập bằng mật khẩu" ||
    hong "SSH vẫn cho đăng nhập bằng mật khẩu — brute force chỉ là vấn đề thời gian"
  grep -qx 'permitrootlogin no' <<<"$cau_hinh" &&
    dat "SSH cấm root đăng nhập trực tiếp" ||
    hong "SSH vẫn cho root đăng nhập (PermitRootLogin)"
  grep -qx 'kbdinteractiveauthentication no' <<<"$cau_hinh" &&
    dat "SSH tắt xác thực tương tác dạng mật khẩu" ||
    canh "SSH còn bật KbdInteractiveAuthentication, có thể dùng để dò mật khẩu"
}

kiem_tuong_lua() {
  local trang_thai
  if command -v ufw >/dev/null 2>&1; then
    trang_thai="$(ufw status verbose 2>/dev/null)"
    grep -q 'Status: active' <<<"$trang_thai" &&
      dat "ufw đang bật" ||
      hong "ufw chưa bật — mọi cổng app đang nghe đều lộ ra Internet"
    grep -qE 'Default: deny \(incoming\)' <<<"$trang_thai" &&
      dat "ufw mặc định chặn chiều vào" ||
      hong "ufw không mặc định chặn chiều vào"
  elif command -v nft >/dev/null 2>&1; then
    # Chép ra biến trước rồi mới grep: `nft | grep -q` dưới pipefail có thể trả 141 (SIGPIPE)
    # dù đã khớp, và máy có luật chặn vẫn bị báo là không có.
    luat_nft="$(nft list ruleset 2>/dev/null)"
    grep -q 'drop' <<<"$luat_nft" &&
      dat "nftables có luật chặn" ||
      hong "nftables chưa có luật chặn nào"
  else
    hong "không thấy ufw lẫn nftables — máy không có tường lửa"
  fi
}

kiem_cong_nghe() {
  local dong dia_chi cong hien_lo
  hien_lo=""
  while IFS= read -r dong; do
    dia_chi="$(awk '{print $4}' <<<"$dong")"
    cong="${dia_chi##*:}"
    case "$dia_chi" in
      127.0.0.1:*|\[::1\]:*) continue ;;
    esac
    case "$cong" in
      22|80|443) continue ;;
    esac
    hien_lo+="$dia_chi "
  done < <(ss -lntH 2>/dev/null)

  if [[ -z "$hien_lo" ]]; then
    dat "không có cổng lạ nghe ra ngoài loopback (ngoài 22/80/443)"
  else
    hong "cổng nghe ra ngoài loopback: $hien_lo — bind về 127.0.0.1 hoặc chặn ở tường lửa"
  fi
}

kiem_tien_trinh() {
  local pid user
  pid="$(systemctl show -p MainPID --value "$SERVICE" 2>/dev/null)"
  if [[ -z "$pid" || "$pid" == "0" ]]; then
    hong "unit $SERVICE không chạy — không kiểm được user của tiến trình"
    return 0
  fi
  user="$(ps -o user= -p "$pid" 2>/dev/null | tr -d ' ')"
  if [[ "$user" == "root" ]]; then
    hong "tiến trình $SERVICE chạy bằng root — một lỗi ở app thành toàn quyền máy"
  else
    dat "tiến trình $SERVICE chạy bằng user $user"
  fi

  grep -q '^NoNewPrivileges=yes' <<<"$(systemctl show "$SERVICE" -p NoNewPrivileges 2>/dev/null)" &&
    dat "$SERVICE có NoNewPrivileges" ||
    canh "$SERVICE thiếu NoNewPrivileges trong unit"
  [[ "$(systemctl show "$SERVICE" -p ProtectSystem --value 2>/dev/null)" == "strict" ]] &&
    dat "$SERVICE có ProtectSystem=strict" ||
    canh "$SERVICE không đặt ProtectSystem=strict — app ghi được vào mã của chính nó"
}

kiem_quyen_file() {
  local quyen
  if [[ -f "$ENV_FILE" ]]; then
    quyen="$(stat -c '%a %U:%G' "$ENV_FILE")"
    case "$quyen" in
      "640 root:$APP_USER"|"600 root:root") dat "file bí mật $ENV_FILE: $quyen" ;;
      *) hong "file bí mật $ENV_FILE có quyền $quyen — phải là 640 root:$APP_USER" ;;
    esac
  else
    canh "không thấy file bí mật $ENV_FILE — kiểm lại đường dẫn"
  fi

  if [[ -d "$APP_DIR" ]]; then
    local mo mo_thu_muc
    mo="$(find "$APP_DIR" -xdev -type f -perm -0002 -print 2>/dev/null | head -5)"
    [[ -z "$mo" ]] &&
      dat "không có file ghi được bởi mọi user trong $APP_DIR" ||
      hong "file ai cũng ghi được: $(echo "$mo" | tr '\n' ' ')"

    # Thư mục 777 hay bị bỏ sót vì mắt chỉ nhìn file, mà nó mới là chỗ nguy hiểm:
    # ai ghi được vào thư mục phục vụ thì thay được cả nội dung site.
    mo_thu_muc="$(find "$APP_DIR" -xdev -type d -perm -0002 -print 2>/dev/null | head -5)"
    [[ -z "$mo_thu_muc" ]] &&
      dat "không có thư mục ai cũng ghi được trong $APP_DIR" ||
      hong "thư mục ai cũng ghi được: $(echo "$mo_thu_muc" | tr '\n' ' ') — hạ về 775 rồi đặt setgid"
  fi
}

kiem_sshd_xung_dot() {
  # sshd lấy giá trị ĐẦU TIÊN gặp được, mà sshd_config.d/*.conf được Include ở đầu tệp chính.
  # Vì vậy hai dòng mâu thuẫn ở hai tệp không làm sshd -t đỏ: nó lặng lẽ chọn một bên.
  local khoa dong dem
  for khoa in PermitRootLogin PasswordAuthentication; do
    dong="$(grep -rhsE "^[[:space:]]*${khoa}[[:space:]]+" \
      /etc/ssh/sshd_config /etc/ssh/sshd_config.d/ 2>/dev/null)"
    if [[ -z "$dong" ]]; then
      canh "$khoa không được đặt ở đâu cả — đang dùng mặc định của sshd"
      continue
    fi
    dem="$(awk '{ print tolower($2) }' <<<"$dong" | sort -u | wc -l)"
    [[ "$dem" -eq 1 ]] && continue
    hong "$khoa có hơn một giá trị trong cấu hình ($(awk '{ print $2 }' <<<"$dong" | sort -u | tr '\n' ' ')) — dọn còn một dòng"
  done
}

kiem_nopasswd() {
  local luat dong
  luat="$(grep -rhE '^[^#]*NOPASSWD' /etc/sudoers /etc/sudoers.d/ 2>/dev/null)"
  if [[ -z "$luat" ]]; then
    dat "không có luật NOPASSWD nào trên máy"
    return 0
  fi

  grep -qE 'NOPASSWD:[[:space:]]*ALL[[:space:]]*$' <<<"$luat" &&
    canh "có luật NOPASSWD: ALL — tài khoản đó mạnh ngang root, phải ghi vào bàn giao"

  # Lệnh nhận tham số đường dẫn thì NOPASSWD không còn là "một lệnh": `sudo cat /etc/shadow` khớp
  # `cat *` và chạy bằng root.
  dong="$(grep -nE 'NOPASSWD[^#]*(^|[^a-z])(cat|less|more|head|tail|awk|sed|grep|find|tar|cp|mv|install|chmod|chown|env|vi|vim|nano)([[:space:]]|\*|$)' <<<"$luat" | head -5)"
  if [[ -z "$dong" ]]; then
    dat "không có NOPASSWD cho lệnh đọc/ghi tệp tuỳ ý"
  else
    hong "NOPASSWD cho lệnh nhận tham số đường dẫn (đọc được /etc/shadow): $(echo "$dong" | tr '\n' ' ')"
  fi
}

kiem_cap_nhat() {
  local gia_tri
  gia_tri="$(apt-config dump APT::Periodic::Unattended-Upgrade 2>/dev/null | grep -oE '"[0-9]+"' | tr -d '"')"
  if [[ "${gia_tri:-0}" -ge 1 ]]; then
    dat "cập nhật bảo mật tự động đang bật"
  else
    hong "chưa bật cập nhật bảo mật tự động — lỗ hổng đã vá vẫn nằm trên máy"
  fi

  hen_gio="$(systemctl list-timers --all 2>/dev/null)"
  grep -qi 'certbot' <<<"$hen_gio" &&
    dat "có hẹn giờ gia hạn chứng chỉ" ||
    hong "không thấy hẹn giờ certbot — chứng chỉ sẽ hết hạn trong im lặng"

  grep -q 'Automatic-Reboot "false"' /etc/apt/apt.conf.d/* 2>/dev/null &&
    dat "cập nhật tự động không reboot giữa chừng" ||
    canh "không rõ chính sách reboot tự động; kiểm Unattended-Upgrade::Automatic-Reboot"
}

kiem_thoi_gian() {
  [[ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null)" == "yes" ]] &&
    dat "đồng hồ đã đồng bộ NTP" ||
    hong "đồng hồ chưa đồng bộ — chứng chỉ và token sẽ sai giờ"
}

printf 'Kiểm máy chủ: service=%s user=%s dir=%s env=%s\n\n' "$SERVICE" "$APP_USER" "$APP_DIR" "$ENV_FILE"
kiem_ssh
kiem_sshd_xung_dot
kiem_tuong_lua
kiem_cong_nghe
kiem_tien_trinh
kiem_quyen_file
kiem_nopasswd
kiem_cap_nhat
kiem_thoi_gian

printf '\nTổng: %d đạt, %d hỏng, %d cảnh báo\n' "$DAT" "$HONG" "$CANH"
if [[ "$HONG" -gt 0 ]]; then
  printf 'Kết luận: CHƯA ĐẠT. Sửa hết dòng HỎNG rồi chạy lại.\n'
  exit 1
fi
printf 'Kết luận: ĐẠT.\n'
