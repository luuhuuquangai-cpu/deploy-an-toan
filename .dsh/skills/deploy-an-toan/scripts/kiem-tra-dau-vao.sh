#!/usr/bin/env bash
#
# kiem-tra-dau-vao.sh — kiểm ba câu trả lời của cổng HOI trước khi dùng.
#
#   bash kiem-tra-dau-vao.sh --vps "deploy@198.51.100.10:2222" --du-an "/srv/www/app"
#   bash kiem-tra-dau-vao.sh --vps "root@<ip>" --du-an "."
#
# In ra các dòng KEY=VALUE dùng được, và mã thoát 1 kèm lý do nếu có giá trị không dùng được.
# Không kiểm mật khẩu: script không nhận mật khẩu, để nó không bao giờ đi qua tham số lệnh.
# --thu-muc-mo là tuỳ chọn: truyền $HOME để script đếm số khoá công khai trong ~/.ssh.

set -uo pipefail

VPS=""
DU_AN=""
XAC_THUC=""
THU_MUC_MO=""

trong() { [[ -z "${1// /}" ]]; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --vps)      VPS="${2:-}"; shift 2 ;;
    --du-an)    DU_AN="${2:-}"; shift 2 ;;
    --xac-thuc) XAC_THUC="${2:-}"; shift 2 ;;
    --thu-muc-mo) THU_MUC_MO="${2:-}"; shift 2 ;;
    *) echo "tham số lạ: $1" >&2; exit 2 ;;
  esac
done

LOI=0
bao_loi() { printf 'KHONG_DUNG  %s — %s\n' "$1" "$2"; LOI=1; }

# Chặn placeholder: người dùng bấm vào chỗ mẫu trong thẻ hỏi.
if trong "$VPS"; then
  bao_loi vps "chưa có địa chỉ. Gõ user@ip, ví dụ deploy@198.51.100.10"
elif [[ "$VPS" == *"<"* || "$VPS" == *">"* ]]; then
  bao_loi vps "còn là chỗ mẫu ($VPS). Gõ địa chỉ thật, ví dụ root@198.51.100.10"
else
  PHAN_USER="${VPS%@*}"
  PHAN_HOST="${VPS#*@}"
  PHAN_CONG="22"
  if [[ "$VPS" != *"@"* ]]; then
    PHAN_USER="deploy"
    PHAN_HOST="$VPS"
    echo "MAC_DINH  user=deploy — câu trả lời không có user@, đã mặc định"
  fi
  if [[ "$PHAN_HOST" == *:* ]]; then
    PHAN_CONG="${PHAN_HOST##*:}"
    PHAN_HOST="${PHAN_HOST%%:*}"
  fi
  if ! [[ "$PHAN_HOST" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ || "$PHAN_HOST" =~ ^[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
    bao_loi vps "host không giống IP hay tên miền: $PHAN_HOST"
  fi
  if ! [[ "$PHAN_CONG" =~ ^[0-9]+$ ]] || ((PHAN_CONG < 1 || PHAN_CONG > 65535)); then
    bao_loi vps "cổng không hợp lệ: $PHAN_CONG"
  fi
  if ((LOI == 0)); then
    printf 'USER=%s\nHOST=%s\nCONG=%s\n' "$PHAN_USER" "$PHAN_HOST" "$PHAN_CONG"
  fi
fi

if trong "$DU_AN"; then
  bao_loi du_an "chưa có đường dẫn dự án"
elif [[ "$DU_AN" == "." || "$DU_AN" == "Du an cua toi" ]]; then
  bao_loi du_an "chỉ là chỗ mẫu ($DU_AN). Gõ đường dẫn tuyệt đối tới thư mục dự án"
elif [[ ! -d "$DU_AN" ]]; then
  bao_loi du_an "không phải thư mục có thật: $DU_AN"
else
  DU_AN_THAT="$(cd "$DU_AN" && pwd)"
  printf 'DU_AN=%s\n' "$DU_AN_THAT"
fi

case "$XAC_THUC" in
  ""|"Khoá SSH có sẵn"|"Chưa biết"|"Mật khẩu")
    printf 'XAC_THUC=%s\n' "${XAC_THUC:-Chưa biết}"
    ;;
  *)
    bao_loi xac_thuc "giá trị lạ: $XAC_THUC"
    ;;
esac

if ((LOI > 0)); then
  printf 'KET_QUA=thieu-thong-tin\n'
  exit 1
fi

# Có khoá hay không chỉ là thông tin; đăng nhập thật vẫn phải thử bằng ssh BatchMode.
if [[ -n "$THU_MUC_MO" && -d "$THU_MUC_MO/.ssh" ]]; then
  so_khoa="$(find "$THU_MUC_MO/.ssh" -maxdepth 1 -name '*.pub' 2>/dev/null | wc -l)"
  printf 'KHOA_SSH=%s\n' "$so_khoa"
fi

printf 'KET_QUA=du-thong-tin\n'
