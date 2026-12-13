#!/usr/bin/env bash
#
# kiem-tra-sau-deploy.sh — kiểm bảo mật từ ngoài vào, đúng góc nhìn kẻ tấn công đang quét.
#
#   bash kiem-tra-sau-deploy.sh https://vidu.example
#   bash kiem-tra-sau-deploy.sh https://vidu.example --suc-khoe /health
#
# Mã thoát 1 khi có ít nhất một dòng HỎNG. CẢNH không làm hỏng lần chạy.
# Chạy trên máy của bạn, không cần quyền root, không cần ở trên máy chủ.

set -uo pipefail

BASE="${1:-}"
DUONG_DAN_SUC_KHOE="/healthz"
if [[ "${2:-}" == "--suc-khoe" ]]; then
  DUONG_DAN_SUC_KHOE="${3:-/healthz}"
fi

if [[ -z "$BASE" ]]; then
  printf 'Dùng: %s https://vidu.example [--suc-khoe /healthz]\n' "$0" >&2
  exit 2
fi
BASE="${BASE%/}"
HOSTPORT="${BASE#*://}"
HOSTPORT="${HOSTPORT%%/*}"
HOST="${HOSTPORT%%:*}"
if [[ "$HOSTPORT" == *:* ]]; then
  DIA_CHI_TLS="$HOSTPORT"
else
  DIA_CHI_TLS="$HOST:443"
fi

DAT=0
HONG=0
CANH=0

dat()  { DAT=$((DAT + 1));  printf 'ĐẠT   %s\n' "$*"; }
hong() { HONG=$((HONG + 1)); printf 'HỎNG  %s\n' "$*"; }
canh() { CANH=$((CANH + 1)); printf 'CẢNH  %s\n' "$*"; }

# Cần: curl, openssl. Thiếu thì dừng trước khi báo cáo rỗng.
for lenh in curl openssl; do
  command -v "$lenh" >/dev/null 2>&1 || {
    printf 'Thiếu lệnh bắt buộc: %s\n' "$lenh" >&2
    exit 2
  }
done

HEADERS="$(curl -sSI --max-time 8 "$BASE/" 2>/dev/null | tr -d '\r')"
if [[ -z "$HEADERS" ]]; then
  # Chưa phân biệt được nguyên nhân bằng đầu ra rỗng; hỏi lại curl lấy đúng mã lỗi.
  loi_curl="$(curl -sS -o /dev/null --max-time 8 "$BASE/" 2>&1 || true)"
  if grep -qiE 'certificate|SSL|self.signed|expired' <<<"$loi_curl"; then
    printf 'HỎNG  chứng chỉ TLS không hợp lệ: %s\n' "$(grep -oiE 'certificate[^,]*' <<<"$loi_curl" | head -1)"
    printf '      Trình duyệt sẽ chặn site theo đúng cách này. Sửa chứng chỉ trước khi kiểm tiếp.\n'
  else
    printf 'HỎNG  không kết nối được tới %s — kiểm DNS, tường lửa, nginx (%s)\n' "$BASE" "${loi_curl:-không có phản hồi}"
  fi
  exit 1
fi

header_gia_tri() {
  grep -i -m1 "^$1:" <<<"$HEADERS" | cut -d: -f2- | sed 's/^ *//'
}

kiem_chuyen_huong() {
  local ket_qua ma url
  if [[ "$BASE" != https://* ]]; then
    canh "đang kiểm bằng HTTP, bỏ qua phép kiểm chuyển hướng và TLS"
    return 0
  fi
  ket_qua="$(curl -sS -o /dev/null --max-time 8 -w '%{http_code} %{redirect_url}' "${BASE/https:\/\//http:\/\/}/" 2>/dev/null)"
  ma="${ket_qua%% *}"
  url="${ket_qua#* }"
  if [[ "$ma" =~ ^30[1278]$ && "$url" == https://* ]]; then
    dat "HTTP chuyển hướng sang HTTPS ($ma)"
  else
    hong "HTTP không chuyển hướng sang HTTPS (mã $ma) — người dùng đi qua kênh không mã hoá"
  fi
}

# Bắt tay với một phiên bản giao thức cụ thể. Trả 0 khi máy chủ thật sự nhận phiên bản đó.
# Chỉ dựa vào "lệnh openssl chạy xong" là sai: OpenSSL 3 từ chối phía client trước khi tới máy chủ,
# nên phải đọc dòng Cipher/Protocol của lần bắt tay.
bat_tay() {
  local phien_ban="$1" ra
  ra="$(openssl s_client -connect "$DIA_CHI_TLS" -servername "$HOST" "$phien_ban" </dev/null 2>&1)"
  grep -qiE 'no protocols available|handshake failure|alert protocol version|wrong version number|no cipher match|Cipher is \(NONE\)' <<<"$ra" && return 1
  grep -qE '^(New,|.*Cipher is )' <<<"$ra" || return 1
  return 0
}

kiem_tls() {
  local ra
  [[ "$BASE" == https://* ]] || return 0

  if bat_tay -tls1_1; then
    hong "máy chủ vẫn nhận TLS 1.0/1.1 — hạ chuẩn giao thức, dễ bị chặn hạ cấp"
  else
    dat "TLS 1.0/1.1 bị từ chối"
  fi

  if bat_tay -tls1_2; then
    dat "TLS 1.2 bắt tay được"
  else
    hong "TLS 1.2 không bắt tay được — cấu hình chứng chỉ hoặc giao thức sai"
  fi

  ra="$(openssl s_client -connect "$DIA_CHI_TLS" -servername "$HOST" </dev/null 2>/dev/null |
    openssl x509 -checkend 1209600 -noout 2>&1)"
  if grep -q 'will not expire' <<<"$ra"; then
    dat "chứng chỉ còn hạn trên 14 ngày"
  elif grep -q 'will expire' <<<"$ra"; then
    hong "chứng chỉ hết hạn trong 14 ngày tới — gia hạn trước khi nó tự chết"
  else
    hong "không đọc được chứng chỉ của máy chủ"
  fi
}

kiem_header() {
  local hsts hop le ba
  hsts="$(header_gia_tri strict-transport-security)"
  if [[ -n "$hsts" ]]; then
    hop="$(grep -oiE 'max-age=[0-9]+' <<<"$hsts" | head -1 | cut -d= -f2)"
    le="${hop:-0}"
    if [[ "$le" -ge 15552000 ]]; then
      dat "HSTS có max-age=$le"
    else
      canh "HSTS max-age=$le, nhỏ hơn 180 ngày (15552000)"
    fi
  else
    hong "thiếu Strict-Transport-Security — trình duyệt vẫn cho phép hạ cấp về HTTP"
  fi

  if [[ "$(header_gia_tri x-content-type-options)" == *nosniff* ]]; then
    dat "X-Content-Type-Options: nosniff"
  else
    hong "thiếu X-Content-Type-Options: nosniff — trình duyệt tự đoán kiểu file, dễ bị chèn mã"
  fi

  ba="$(header_gia_tri x-frame-options)"
  if [[ -n "$ba" || "$(header_gia_tri content-security-policy)" == *frame-ancestors* ]]; then
    dat "chặn nhúng iframe (X-Frame-Options hoặc CSP frame-ancestors)"
  else
    hong "thiếu X-Frame-Options và CSP frame-ancestors — trang bị nhúng vào site khác để lừa bấm"
  fi

  if [[ -n "$(header_gia_tri content-security-policy)" ]]; then
    dat "có Content-Security-Policy"
  else
    canh "thiếu Content-Security-Policy — XSS không có lớp chặn thứ hai"
  fi

  if [[ -n "$(header_gia_tri referrer-policy)" ]]; then
    dat "có Referrer-Policy"
  else
    canh "thiếu Referrer-Policy — URL nội bộ rò rỉ sang site bên ngoài"
  fi

  if grep -qiE '^server:.*[0-9]+\.[0-9]+' <<<"$HEADERS"; then
    hong "header Server lộ số phiên bản ($(header_gia_tri server)) — bật server_tokens off"
  else
    dat "header Server không lộ số phiên bản"
  fi

  if [[ -n "$(header_gia_tri x-powered-by)" ]]; then
    hong "có header X-Powered-By ($(header_gia_tri x-powered-by)) — tắt ở app hoặc proxy_hide_header"
  else
    dat "không có X-Powered-By"
  fi
}

kiem_duong_dan() {
  local duong_dan ma
  for duong_dan in \
    /.git/HEAD /.git/config /.env /.env.local /.env.production \
    /config.php.bak /wp-config.php.bak /backup.zip /db.sql /dump.sql \
    /.DS_Store /server-status /actuator/env /phpinfo.php /composer.lock; do
    ma="$(curl -sS -o /dev/null --max-time 8 -w '%{http_code}' "$BASE$duong_dan" 2>/dev/null)"
    case "$ma" in
      200) hong "$duong_dan trả 200 — tải được từ ngoài" ;;
      401|403|404|410) dat "$duong_dan bị chặn ($ma)" ;;
      *) canh "$duong_dan trả $ma — xem tay" ;;
    esac
  done
}

kiem_method() {
  local ma
  ma="$(curl -sS -o /dev/null --max-time 8 -w '%{http_code}' -X TRACE "$BASE/" 2>/dev/null)"
  case "$ma" in
    405|400|501) dat "method TRACE bị từ chối ($ma)" ;;
    *) hong "method TRACE trả $ma — tắt method lạ ở nginx" ;;
  esac
}

kiem_suc_khoe() {
  local ma
  ma="$(curl -sS -o /dev/null --max-time 8 -w '%{http_code}' "$BASE$DUONG_DAN_SUC_KHOE" 2>/dev/null)"
  case "$ma" in
    200) dat "endpoint $DUONG_DAN_SUC_KHOE trả 200" ;;
    404) canh "endpoint $DUONG_DAN_SUC_KHOE trả 404 — đặt đúng đường dẫn bằng --suc-khoe" ;;
    *) hong "endpoint $DUONG_DAN_SUC_KHOE trả $ma" ;;
  esac
}

printf 'Kiểm %s (TLS %s)\n\n' "$BASE" "$DIA_CHI_TLS"
kiem_suc_khoe
kiem_chuyen_huong
kiem_tls
kiem_header
kiem_duong_dan
kiem_method

printf '\nTổng: %d đạt, %d hỏng, %d cảnh báo\n' "$DAT" "$HONG" "$CANH"
if [[ "$HONG" -gt 0 ]]; then
  printf 'Kết luận: CHƯA ĐẠT. Sửa hết dòng HỎNG rồi chạy lại.\n'
  exit 1
fi
printf 'Kết luận: ĐẠT.\n'
