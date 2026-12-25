#!/usr/bin/env bash
#
# phat-hanh.sh — đưa một bản phát hành lên máy chủ, kiểm sức khoẻ, tự quay lui nếu hỏng.
#
#   sudo /srv/app/bin/phat-hanh.sh                                # không tham số: bản mới nhất trong incoming
#   sudo /srv/app/bin/phat-hanh.sh <artifact.tar.gz> [sha256]     # đường dẫn tường minh
#   sudo /srv/app/bin/phat-hanh.sh --quay-lui
#
# Đặt ở /srv/app/bin/, chủ root:root, quyền 0750. Chạy bằng root trên máy chủ.
# Biến môi trường: APP_DIR, APP_USER, SERVICE, HEALTH_URL, KEEP_RELEASES, HEALTH_RETRIES.
#
# Chế độ không tham số tồn tại vì luật sudoers: một luật không có tham số chỉ khớp đúng lời gọi
# không tham số, nên `deploy` chạy được việc phát hành mà không truyền được đường dẫn khác vào
# (nang-quyen.md mục 12).
#
# Hai chế độ nằm chung một file vì dùng chung khoá, kiểm sức khoẻ và cách dọn bản cũ; tách ra sẽ
# phải chép ba luật đó sang hai chỗ.
# shortcut: S1 file làm hai chế độ (phát hành, quay lui), tách khi có thêm chế độ thứ ba.

set -euo pipefail

readonly GOC="${APP_DIR:-/srv/app}"
readonly USER_APP="${APP_USER:-app}"
readonly DICH_VU="${SERVICE:-app}"
readonly URL_SUC_KHOE="${HEALTH_URL:-http://127.0.0.1:3000/healthz}"
readonly GIU_LAI="${KEEP_RELEASES:-5}"
readonly SO_LAN_THU="${HEALTH_RETRIES:-20}"
readonly THU_MUC_BAN="$GOC/releases"
readonly THU_MUC_CHO="$GOC/incoming"
readonly KHOA_FILE="/var/lock/phat-hanh.lock"
readonly NHAT_KY="$GOC/deploy.log"

BAN_TRUOC=""
TAM_DANG_DUNG=""
ARTIFACT_CHO=""
SHA_CHO=""

# Một phép kiểm trượt giữa lúc giải nén phải bỏ lại thư mục tạm; dọn ở trap để lần từ chối sau
# không để lại bản nửa vời nằm trong /srv/app.
don_tam() {
  if [[ -n "$TAM_DANG_DUNG" && -d "$TAM_DANG_DUNG" ]]; then
    rm -rf -- "$TAM_DANG_DUNG"
  fi
  return 0
}
trap don_tam EXIT

gio() { date -u +%FT%TZ; }
ghi() { printf '%s %s\n' "$(gio)" "$*"; }
ghi_loi() {
  local ham="$1"
  shift
  printf '%s [deploy.phatHanh.%s] LỖI: %s\n' "$(gio)" "$ham" "$*" >&2
}
chet() {
  local ham="$1"
  shift
  ghi_loi "$ham" "$*"
  exit 1
}
# Người vận hành đọc file này bằng `tail` mà không có sudo (van-hanh.md việc 8), nên quyền phải là
# 0644 và không được phụ thuộc umask của người chạy — umask 0027 cho ra 0640 root:root, và lệnh
# `tail` đó chết với Permission denied.
nhat_ky() {
  if [[ ! -e "$NHAT_KY" ]]; then
    install -m 0644 /dev/null "$NHAT_KY" || chet nhatKy "không tạo được $NHAT_KY"
  else
    chmod 0644 "$NHAT_KY" || chet nhatKy "không đặt được quyền 0644 cho $NHAT_KY"
  fi
  printf '%s %s\n' "$(gio)" "$*" >>"$NHAT_KY"
}

kiem_cong_cu() {
  local lenh
  for lenh in tar sha256sum curl systemctl flock find; do
    command -v "$lenh" >/dev/null 2>&1 || chet kiemCongCu "thiếu lệnh: $lenh"
  done
  [[ -d "$THU_MUC_BAN" ]] || chet kiemCongCu "không thấy thư mục phát hành: $THU_MUC_BAN"
  id "$USER_APP" >/dev/null 2>&1 || chet kiemCongCu "không có user: $USER_APP"
  systemctl cat "$DICH_VU" >/dev/null 2>&1 || chet kiemCongCu "không có unit systemd: $DICH_VU"
}

giu_khoa() {
  exec 9>"$KHOA_FILE" || chet giuKhoa "không mở được $KHOA_FILE"
  flock -n 9 || chet giuKhoa "đang có một lần phát hành khác chạy; chờ nó xong"
}

# Không nhận tham số nghĩa là phải tự quyết định phát hành cái gì, và quyết định đó không được dựa
# vào thứ người gọi đặt vào: tệp sha256 đi kèm là bắt buộc, không có thì từ chối. Thiếu nó, chế độ
# này thành "cài bất kỳ gói nào có trong incoming", kể cả gói bị sửa sau khi kiểm.
chon_artifact_cho() {
  local tep="" dong
  if [[ -d "$THU_MUC_CHO" ]]; then
    tep="$(find "$THU_MUC_CHO" -mindepth 1 -maxdepth 1 -type f -name '*.tar.gz' \
      -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
  fi
  [[ -n "$tep" ]] || chet chonArtifactCho "không có artifact nào trong $THU_MUC_CHO; đặt <tên>.tar.gz và <tên>.tar.gz.sha256"
  [[ -f "$tep.sha256" ]] || chet chonArtifactCho "thiếu $tep.sha256; chế độ không tham số không nhận artifact không có sha256"
  dong="$(head -1 -- "$tep.sha256")"
  [[ "$dong" =~ ^[0-9a-f]{64} ]] || chet chonArtifactCho "$tep.sha256 không bắt đầu bằng sha256 hợp lệ"
  ARTIFACT_CHO="$tep"
  SHA_CHO="${dong:0:64}"
  ghi "[deploy.phatHanh.chonArtifactCho] dùng $ARTIFACT_CHO sha256 $SHA_CHO"
}

kiem_artifact() {
  local duong_dan="$1"
  local sha_mong_doi="${2:-}"
  local sha_that
  [[ -f "$duong_dan" ]] || chet kiemArtifact "không thấy file: $duong_dan"
  [[ -s "$duong_dan" ]] || chet kiemArtifact "file rỗng: $duong_dan"
  sha_that="$(sha256sum "$duong_dan" | cut -d' ' -f1)"
  if [[ -n "$sha_mong_doi" && "$sha_that" != "$sha_mong_doi" ]]; then
    chet kiemArtifact "sha256 lệch — mong đợi $sha_mong_doi, thực tế $sha_that"
  fi
  ghi "[deploy.phatHanh.kiemArtifact] sha256 $sha_that"
}

giai_nen() {
  local artifact="$1"
  local ten="$2"
  local tam
  tam="$GOC/.tmp-$ten"
  rm -rf -- "$tam"
  mkdir -p -- "$tam" || chet giaiNen "không tạo được $tam"
  TAM_DANG_DUNG="$tam"
  tar -xzf "$artifact" -C "$tam" --no-same-owner --no-same-permissions ||
    chet giaiNen "giải nén hỏng: $artifact"
  [[ -n "$(ls -A "$tam")" ]] || chet giaiNen "artifact rỗng sau khi giải nén"
  kiem_file_cam "$tam"
  mv -T -- "$tam" "$THU_MUC_BAN/$ten" || chet giaiNen "không chuyển được sang $THU_MUC_BAN/$ten"
  TAM_DANG_DUNG=""
  ghi "[deploy.phatHanh.giaiNen] tạo bản $ten"
}

kiem_file_cam() {
  local thu_muc="$1"
  local thay
  thay="$(find "$thu_muc" -maxdepth 4 \( -name '.env' -o -name '.env.*' -o -name '.git' \
    -o -name '*.pem' -o -name 'id_rsa*' -o -name '*.p12' -o -name '*.key' \) -print | head -5)"
  [[ -z "$thay" ]] || chet kiemFileCam "artifact có file cấm: $(echo "$thay" | tr '\n' ' ')"
  thay="$(grep -rIlE 'BEGIN [A-Z ]*PRIVATE KEY|aws_secret_access_key|-----BEGIN OPENSSH' "$thu_muc" | head -5 || true)"
  [[ -z "$thay" ]] || chet kiemFileCam "artifact có nội dung giống khoá: $(echo "$thay" | tr '\n' ' ')"
}

dat_quyen() {
  local duong_dan="$1"
  chown -R "root:$USER_APP" "$duong_dan" || chet datQuyen "chown hỏng: $duong_dan"
  chmod -R u=rwX,g=rX,o= "$duong_dan" || chet datQuyen "chmod hỏng: $duong_dan"
}

chuyen_symlink() {
  local ten="$1"
  BAN_TRUOC=""
  if [[ -L "$GOC/current" ]]; then
    BAN_TRUOC="$(basename -- "$(readlink -- "$GOC/current")")"
  fi
  ln -sfn "releases/$ten" "$GOC/.current.tmp" || chet chuyenSymlink "không tạo được symlink tạm"
  mv -Tf -- "$GOC/.current.tmp" "$GOC/current" || chet chuyenSymlink "không đổi được current"
  ghi "[deploy.phatHanh.chuyenSymlink] current -> releases/$ten (trước: ${BAN_TRUOC:-không có})"
}

khoi_dong_lai() {
  if ! systemctl restart "$DICH_VU"; then
    ghi_loi khoiDongLai "systemctl restart $DICH_VU hỏng"
    return 1
  fi
  if ! systemctl is-active --quiet "$DICH_VU"; then
    ghi_loi khoiDongLai "unit $DICH_VU không ở trạng thái active"
    return 1
  fi
  return 0
}

kiem_suc_khoe() {
  local lan
  for ((lan = 1; lan <= SO_LAN_THU; lan++)); do
    if curl -fsS --max-time 3 -o /dev/null "$URL_SUC_KHOE"; then
      ghi "[deploy.phatHanh.kiemSucKhoe] đạt ở lần $lan"
      return 0
    fi
    sleep 2
  done
  ghi_loi kiemSucKhoe "không đạt sau $SO_LAN_THU lần: $URL_SUC_KHOE"
  return 1
}

ban_ke_truoc() {
  local hien_tai=""
  if [[ -L "$GOC/current" ]]; then
    hien_tai="$(basename -- "$(readlink -- "$GOC/current")")"
  fi
  find "$THU_MUC_BAN" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' |
    grep -vxF "${hien_tai:-__khong__}" | sort -r | head -1 || true
}

quay_lui() {
  local dich="$1"
  local ly_do="$2"
  [[ -n "$dich" && -d "$THU_MUC_BAN/$dich" ]] || chet quayLui "không có bản để quay lui"
  ghi "[deploy.phatHanh.quayLui] quay lui về $dich — lý do: $ly_do"
  chuyen_symlink "$dich"
  khoi_dong_lai || chet quayLui "không khởi động lại được $DICH_VU sau khi quay lui về $dich"
  if kiem_suc_khoe; then
    nhat_ky "QUAY_LUI ve=$dich ly_do=$ly_do ket_qua=dat"
    ghi "Đã quay lui về $dich và bản đó chạy được."
  else
    nhat_ky "QUAY_LUI ve=$dich ly_do=$ly_do ket_qua=hong"
    chet quayLui "bản $dich cũng không đạt kiểm sức khoẻ; cần người vào xem ngay"
  fi
}

don_ban_cu() {
  local giu="$GIU_LAI"
  local hien_tai="" danh_sach cu
  [[ -L "$GOC/current" ]] && hien_tai="$(basename -- "$(readlink -- "$GOC/current")")"
  if [[ "$giu" -lt 2 ]]; then
    giu=2
  fi
  danh_sach="$(find "$THU_MUC_BAN" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -r || true)"
  cu="$(printf '%s\n' "$danh_sach" | tail -n +"$((giu + 1))")"
  [[ -n "$cu" ]] || return 0
  while IFS= read -r ten_cu; do
    [[ -z "$ten_cu" || "$ten_cu" == "$hien_tai" ]] && continue
    rm -rf -- "${THU_MUC_BAN:?}/$ten_cu"
    ghi "[deploy.phatHanh.donBanCu] xoá bản cũ $ten_cu"
  done <<<"$cu"
}

phat_hanh() {
  local artifact="${1:-}"
  local sha="${2:-}"
  local ten
  [[ -n "$artifact" ]] || chet phatHanh "thiếu đường dẫn artifact. Dùng: phat-hanh.sh (không tham số, lấy từ $THU_MUC_CHO) hoặc phat-hanh.sh <artifact.tar.gz> [sha256]"
  kiem_cong_cu
  giu_khoa
  kiem_artifact "$artifact" "$sha"
  # Tên bản theo mili giây: hai lần phát hành sát nhau vẫn khác tên, và vẫn sắp xếp được.
  ten="$(date -u +%Y-%m-%dT%H-%M-%S-%3NZ)"
  [[ ! -e "$THU_MUC_BAN/$ten" ]] || chet phatHanh "bản $ten đã tồn tại; chờ một giây rồi chạy lại"
  giai_nen "$artifact" "$ten"
  dat_quyen "$THU_MUC_BAN/$ten"
  chuyen_symlink "$ten"
  if ! khoi_dong_lai || ! kiem_suc_khoe; then
    nhat_ky "PHAT_HANH ban=$ten ket_qua=hong"
    quay_lui "${BAN_TRUOC}" "bản mới không qua kiểm sức khoẻ"
    # quay_lui trả về khi bản trước đã chạy lại được: bản mới đã bị bỏ, không được báo thành công.
    chet phatHanh "bản $ten bị bỏ; đang chạy lại ${BAN_TRUOC:-bản cũ}. Xem log rồi sửa trước khi phát hành lại"
  fi
  don_ban_cu
  nhat_ky "PHAT_HANH ban=$ten sha256=$(sha256sum "$artifact" | cut -d' ' -f1) ket_qua=dat"
  # Bản trong thư mục nhận đã thành bản phát hành; giữ lại là để lần chạy không tham số sau phát
  # hành lại đúng gói cũ mà không ai gọi tới.
  if [[ "$artifact" == "$THU_MUC_CHO/"* ]]; then
    rm -f -- "$artifact" "$artifact.sha256"
    ghi "[deploy.phatHanh.donThuMucCho] đã dọn $artifact"
  fi
  ghi "Xong: $ten đang chạy. Quay lui: $0 --quay-lui"
}

main() {
  case "${1:-}" in
    --quay-lui)
      kiem_cong_cu
      giu_khoa
      quay_lui "$(ban_ke_truoc)" "yêu cầu thủ công"
      ;;
    "")
      kiem_cong_cu
      chon_artifact_cho
      phat_hanh "$ARTIFACT_CHO" "$SHA_CHO"
      ;;
    *)
      phat_hanh "$@"
      ;;
  esac
}

main "$@"
