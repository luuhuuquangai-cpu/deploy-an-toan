#!/usr/bin/env bash
#
# kiem-thu-nopasswd.sh — kiểm thử hai biểu thức trong scripts/kiem-tra-may-chu.sh.
#
#   bash evals/kiem-thu-nopasswd.sh
#
# Chạy được trên mọi máy có bash: không cần root, không cần Linux, không đụng máy chủ.
# Vì sao có tệp này: hai biểu thức dưới đây quyết định script báo HỎNG hay bỏ sót. Báo nhầm làm
# người vận hành quen với dòng HỎNG (và bỏ qua dòng thật); bỏ sót thì luật `NOPASSWD: cat *` nằm
# im, mà nó tương đương quyền root. Sửa biểu thức nào thì chạy lại tệp này.

set -uo pipefail

loi=0
ta() { printf 'ĐẠT   %s\n' "$*"; }
hong() { loi=$((loi + 1)); printf 'HỎNG  %s\n' "$*"; }

# --- 1. NOPASSWD: ALL ---
luat_all='deploy ALL=(ALL) NOPASSWD: ALL'
grep -qE 'NOPASSWD:[[:space:]]*ALL[[:space:]]*$' <<<"$luat_all" &&
  ta "bắt được NOPASSWD: ALL" || hong "bỏ sót NOPASSWD: ALL"

luat_hep='deploy ALL=(root) NOPASSWD: /usr/local/sbin/du-an-deploy'
grep -qE 'NOPASSWD:[[:space:]]*ALL[[:space:]]*$' <<<"$luat_hep" &&
  hong "báo nhầm NOPASSWD: ALL cho luật hẹp" || ta "không báo nhầm luật hẹp thành ALL"

# --- 2. Lệnh nhận tham số đường dẫn ---
nguy_hai='NOPASSWD[^#]*(^|[^a-z])(cat|less|more|head|tail|awk|sed|grep|find|tar|cp|mv|install|chmod|chown|env|vi|vim|nano)([[:space:]]|\*|$)'

while IFS= read -r mau; do
  [[ -z "$mau" ]] && continue
  grep -qE "$nguy_hai" <<<"$mau" &&
    ta "bắt được: $mau" || hong "bỏ sót: $mau"
done <<'MAU'
deploy ALL=(ALL) NOPASSWD: /bin/cat *
deploy ALL=(ALL) NOPASSWD: /usr/bin/tar xzf *
deploy ALL=(root) NOPASSWD: /usr/bin/find /opt -name *
deploy ALL=(ALL) NOPASSWD: /bin/systemctl cat app
MAU

while IFS= read -r mau; do
  [[ -z "$mau" ]] && continue
  grep -qE "$nguy_hai" <<<"$mau" &&
    hong "báo nhầm: $mau" || ta "không báo nhầm: $mau"
done <<'SACH'
deploy ALL=(root) NOPASSWD: /usr/local/sbin/du-an-deploy
deploy ALL=(ALL) NOPASSWD: /bin/systemctl restart app, /bin/systemctl reload nginx
deploy ALL=(ALL) NOPASSWD: /usr/bin/journalctl -u app
SACH

# --- 3. Xung đột chỉ thị sshd ---
mau_sshd=$'PermitRootLogin no\nPermitRootLogin yes'
dem="$(awk '{ print tolower($2) }' <<<"$mau_sshd" | sort -u | wc -l)"
[[ "$dem" -eq 2 ]] && ta "bắt được PermitRootLogin mâu thuẫn (2 giá trị)" ||
  hong "không bắt được xung đột PermitRootLogin, dem=$dem"

mot_gia_tri=$'PasswordAuthentication no\nPasswordAuthentication no'
dem="$(awk '{ print tolower($2) }' <<<"$mot_gia_tri" | sort -u | wc -l)"
[[ "$dem" -eq 1 ]] && ta "một giá trị lặp lại thì không báo xung đột" ||
  hong "báo nhầm xung đột khi hai dòng cùng giá trị, dem=$dem"

printf '\nTổng: %d lỗi\n' "$loi"
[[ "$loi" -eq 0 ]] || exit 1
