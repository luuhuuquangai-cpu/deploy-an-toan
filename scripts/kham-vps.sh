#!/usr/bin/env bash
#
# kham-vps.sh — G1: khám sức khoẻ VPS, chỉ đọc, in bảng điểm 20 và một kết luận.
#
#   sudo bash kham-vps.sh [--lop L0|L1|L2|L3|L4] [--ten-mien ten.mien]
#
# Chỉ đọc: không cài gói, không tạo thư mục, không sửa tệp, không khởi động lại gì.
#
# Mã thoát:
#   0  DU_TIEU_CHUAN      10 DAT_CO_DIEU_KIEN    20 CHUA_DU
#   30 KHONG_DU           40 NGHI_BI_CHIEM        5  MAY_TRANG
#   2  lỗi, chưa có kết luận
#
# Ngưỡng từng lớp sản phẩm và nghĩa từng nhóm: references/02-tieu-chuan.md.
# Bảng EOL dưới đây là bản máy đọc của bảng ở mục 4 tệp đó; sửa một chỗ phải sửa cả hai.
#
# shortcut: L300 file dài hơn 300 dòng vì mười nhóm là mười hàm nhỏ của cùng một việc (khám máy
# chỉ đọc) cộng một hàm nhận dạng máy trắng; tách khi có nhóm thứ mười một, hoặc khi một nhóm cần
# chạy dưới quyền khác root.

set -uo pipefail

LOP="L2"
LOP_CHOT=0
TEN_MIEN=""
MAY_TRANG="khong"
MT_BANG_CHUNG=""

declare -a DIEM=([1]=0 [2]=0 [3]=0 [4]=0 [5]=0 [6]=0 [7]=0 [8]=0 [9]=0 [10]=0)
declare -a LY_DO=([1]="" [2]="" [3]="" [4]="" [5]="" [6]="" [7]="" [8]="" [9]="" [10]="")
HARD=0
NGHI=0
declare -a CHAN_LIST=()

gio() { date -u +%FT%TZ; }
ghi() { printf '%s\n' "$*"; }
muc() { printf '\n== %s\n' "$*"; }
loi() { printf '%s [khamVps.%s] LỖI: %s\n' "$(gio)" "$1" "$2" >&2; }
co() { command -v "$1" >/dev/null 2>&1; }
diem() {
  DIEM[$1]=$2
  LY_DO[$1]=$3
  printf 'DIEM_NHOM_%s=%s (%s)\n' "$1" "$2" "$3"
}
chan_cung() {
  HARD=1
  CHAN_LIST+=("$1")
  printf 'CHAN_CUNG=%s\n' "$1"
}

eol_thang() {
  # Debian dùng mốc LTS (chỉ bảo mật); Ubuntu dùng mốc hỗ trợ chuẩn.
  case "$1:$2" in
    ubuntu:26.04) echo 2031-05 ;;
    ubuntu:24.04) echo 2029-05 ;;
    ubuntu:22.04) echo 2027-04 ;;
    ubuntu:20.04) echo 2025-05 ;;
    debian:13) echo 2028-06 ;;
    debian:12) echo 2028-06 ;;
    debian:11) echo 2026-08 ;;
    rhel:10 | rocky:10 | almalinux:10) echo 2035-05 ;;
    rhel:9 | rocky:9 | almalinux:9) echo 2032-05 ;;
    rhel:8 | rocky:8 | almalinux:8) echo 2029-05 ;;
    amzn:2023) echo 2029-06 ;;
    amzn:2) echo 2026-06 ;;
    *) echo "" ;;
  esac
}

cong_theo_lop() {
  case "$LOP" in
    L0) MIN_CPU=1; MIN_RAM=1024; MIN_DISK=10; MIN_SWAP=0 ;;
    L1) MIN_CPU=2; MIN_RAM=2048; MIN_DISK=40; MIN_SWAP=2048 ;;
    L2) MIN_CPU=2; MIN_RAM=4096; MIN_DISK=80; MIN_SWAP=4096 ;;
    L3) MIN_CPU=4; MIN_RAM=8192; MIN_DISK=160; MIN_SWAP=4096 ;;
    L4) MIN_CPU=4; MIN_RAM=8192; MIN_DISK=200; MIN_SWAP=4096 ;;
    *) loi nhapLop "lop khong hop le: $LOP"; exit 2 ;;
  esac
}

nhom1_nhan_dang() {
  muc "nhom 1: nhan dang va vong doi"
  local os_id="" os_ver="" os_name="" thang_con=""
  if [[ -r /etc/os-release ]]; then
    os_id="$(. /etc/os-release && printf '%s' "${ID:-}")"
    os_ver="$(. /etc/os-release && printf '%s' "${VERSION_ID:-}")"
    os_name="$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-}")"
  fi
  ghi "OS=${os_name:-khong-doc-duoc}"
  ghi "OS_ID=$os_id"
  ghi "KERNEL=$(uname -r)"
  ghi "ARCH=$(uname -m)"
  ghi "VIRT=$(systemd-detect-virt 2>/dev/null || echo unknown)"
  ghi "UPTIME_NGAY=$(awk '{printf "%d", $1 / 86400}' /proc/uptime 2>/dev/null || echo 0)"

  local eol moc
  eol="$(eol_thang "$os_id" "$os_ver")"
  if [[ -z "$eol" ]]; then
    ghi "EOL=can-doi-chieu"
    diem 1 0 "khong co bang EOL cho $os_id $os_ver; doi chieu 02-tieu-chuan.md muc 4"
    chan_cung "OS $os_id $os_ver khong doi chieu duoc moc het ho tro"
    return
  fi
  moc="$(date -d "$eol-01" +%s 2>/dev/null || echo 0)"
  thang_con=$(((moc - $(date +%s)) / 2592000))
  ghi "EOL=$eol (con $thang_con thang)"
  if ((thang_con <= 0)); then
    diem 1 0 "OS het ho tro tu $eol"
    chan_cung "OS het ho tro tu $eol"
    return
  fi
  if ((thang_con < 6)); then
    diem 1 1 "OS chi con $thang_con thang ho tro"
    return
  fi
  diem 1 2 "OS con $thang_con thang ho tro, kien truc $(uname -m)"
}

nhom2_tai_nguyen() {
  muc "nhom 2: tai nguyen so voi $LOP"
  local cpu mem_mb avail_mb swap_mb disk_free_gb disk_use inode_pct nhieu=0 ly=""
  cpu="$(nproc 2>/dev/null || echo 0)"
  mem_mb="$(awk '/^MemTotal:/{printf "%d", $2 / 1024}' /proc/meminfo)"
  avail_mb="$(awk '/^MemAvailable:/{printf "%d", $2 / 1024}' /proc/meminfo)"
  swap_mb="$(awk '/^SwapTotal:/{printf "%d", $2 / 1024}' /proc/meminfo)"

  # Cột cuối là mount point (có thể chứa dấu cách), nên đếm từ cuối lên: NF-2 là còn trống,
  # NF-1 là phần trăm đã dùng. Đọc theo $4/$5 sẽ sai trên filesystem có dấu cách trong tên.
  local line
  line="$(df -P / | awk 'NR==2{n=NF; printf "%d %s", $(n-2) / 1048576, $(n-1)}')"
  disk_free_gb="${line%% *}"
  disk_use="${line##* }"
  disk_use="${disk_use%\%}"
  inode_pct="$(df -Pi / | awk 'NR==2{n=NF; print $(n-1)}')"
  inode_pct="${inode_pct%\%}"
  [[ "$inode_pct" =~ ^[0-9]+$ ]] || inode_pct=0
  [[ "$disk_use" =~ ^[0-9]+$ ]] || disk_use=0

  ghi "CPU=$cpu (can $MIN_CPU)"
  ghi "RAM_MB=$mem_mb (can $MIN_RAM), RAM_TRONG_MB=$avail_mb"
  ghi "SWAP_MB=$swap_mb (can $MIN_SWAP)"
  ghi "DIA_TRONG_GB=$disk_free_gb (can $MIN_DISK), DUNG=$disk_use"
  ghi "INODE_DUNG=$inode_pct%"
  ghi "LOAD1=$(awk '{print $1}' /proc/loadavg)"

  ((cpu < MIN_CPU)) && { nhieu=$((nhieu + 1)); ly+="cpu; "; }
  ((mem_mb < MIN_RAM)) && { nhieu=$((nhieu + 2)); ly+="ram; "; chan_cung "RAM ${mem_mb}MB duoi nguong $LOP (${MIN_RAM}MB)"; }
  ((disk_free_gb < MIN_DISK)) && { nhieu=$((nhieu + 1)); ly+="dia; "; }
  ((swap_mb < MIN_SWAP)) && { nhieu=$((nhieu + 1)); ly+="swap; "; }

  if ((disk_free_gb < 5 || disk_use >= 80 || inode_pct >= 90)); then
    diem 2 0 "dia: ${disk_free_gb}GB trong, dung ${disk_use}, inode ${inode_pct}%"
    chan_cung "dia gan day: ${disk_free_gb}GB trong, inode ${inode_pct}%"
    return
  fi
  if ((nhieu == 0)) && ((avail_mb * 100 / (mem_mb > 0 ? mem_mb : 1) >= 25)); then
    diem 2 2 "du tai nguyen cho $LOP, RAM trong ${avail_mb}MB"
  elif ((nhieu == 0)); then
    diem 2 1 "du nguong nhung RAM trong thap: ${avail_mb}MB"
  else
    diem 2 0 "thieu: $ly"
  fi
}

nhom3_duong_vao() {
  muc "nhom 3: duong vao"
  local t="" permit_root="" pass_auth="" kbd="" allow="" uid0="" keys="" np="" shell_users=""
  t="$(sshd -T 2>/dev/null)"
  if [[ -z "$t" ]]; then
    ghi "SSHD=khong-doc-duoc"
    diem 3 0 "khong doc duoc cau hinh sshd"
    chan_cung "khong doc duoc cau hinh sshd de danh gia duong vao"
    return
  fi
  permit_root="$(awk '$1 == "permitrootlogin" {print $2}' <<<"$t")"
  pass_auth="$(awk '$1 == "passwordauthentication" {print $2}' <<<"$t")"
  kbd="$(awk '$1 == "kbdinteractiveauthentication" {print $2}' <<<"$t")"
  allow="$(awk '$1 == "allowusers" {$1 = ""; sub(/^ /, ""); print}' <<<"$t")"
  uid0="$(awk -F: '$3 == 0 {printf "%s ", $1}' /etc/passwd)"
  np="$(passwd -S -a 2>/dev/null | awk '$2 == "NP" {printf "%s ", $1}')"
  shell_users="$(awk -F: '$7 !~ /(nologin|false)$/ {print $1}' /etc/passwd)"

  ghi "PERMITROOTLOGIN=$permit_root"
  ghi "PASSWORDAUTH=$pass_auth KBD=$kbd"
  ghi "ALLOWUSERS=${allow:-<khong-dat>}"
  ghi "UID0=$uid0"
  ghi "TAI_KHOAN_KHONG_MAT_KHAU=${np:-<khong-co>}"

  local u home f so_khoa
  for u in $shell_users; do
    home="$(getent passwd "$u" | cut -d: -f6)"
    f="$home/.ssh/authorized_keys"
    if [[ -r "$f" ]]; then
      so_khoa="$(grep -cE '^(ssh-|ecdsa-|sk-)' "$f" 2>/dev/null || echo 0)"
      keys+="$u:$so_khoa "
      ghi "KHOA=$u so=$so_khoa sua=$(stat -c %y "$f" 2>/dev/null | cut -d. -f1)"
    fi
  done
  ghi "TONG_KHOA=${keys:-<khong-co>}"

  local so_uid0
  so_uid0="$(wc -w <<<"$uid0")"
  if ((so_uid0 > 1)); then
    diem 3 0 "co uid 0 thu hai: $uid0"
    chan_cung "co uid 0 thu hai: $uid0"
    return
  fi
  if [[ "$permit_root" == "yes" && "$pass_auth" == "yes" ]]; then
    diem 3 0 "root dang nhap duoc bang mat khau"
    chan_cung "root dang nhap duoc bang mat khau"
    return
  fi
  if [[ "$permit_root" == "no" && "$pass_auth" == "no" && -n "$keys" ]]; then
    diem 3 2 "khoa cong khai, khong mat khau, root tat"
  else
    diem 3 1 "con duong vao rong: root=$permit_root password=$pass_auth"
  fi
}

nhom4_be_mat() {
  muc "nhom 4: be mat mang"
  local public="" fw="unknown" docker="" db_public=""
  if ! co ss; then
    diem 4 0 "khong co lenh ss, khong doc duoc cong dang nghe"
    return
  fi
  public="$(ss -lntH 2>/dev/null | awk '{print $4}' | grep -vE '^(127\.|\[::1\]|::1)' | sort -u | tr '\n' ' ')"
  ghi "CONG_CONG_KHAI=${public:-<khong-co>}"

  local ufw_out=""
  if co ufw; then
    ufw_out="$(ufw status 2>/dev/null | head -2)"
    case "$ufw_out" in
      *"Status: active"*) fw="active" ;;
      *) fw="inactive" ;;
    esac
  elif co firewall-cmd; then
    fw="$(firewall-cmd --state 2>/dev/null || echo unknown)"
  elif co nft; then
    fw="$(nft list ruleset 2>/dev/null | grep -c 'hook input' | awk '{print ($1 > 0) ? "active" : "inactive"}')"
  fi
  ghi "TUONG_LUA=$fw"

  if co docker; then
    docker="$(docker ps --format '{{.Names}} {{.Ports}}' 2>/dev/null | head -5)"
    ghi "DOCKER=${docker:-<khong-co-container>}"
  fi

  db_public="$(tr ' ' '\n' <<<"$public" | grep -E ':(5432|3306|6379|27017|9200|9200|11211|5672|15672|2375)$' | tr '\n' ' ')"
  if [[ -n "$db_public" ]]; then
    ghi "DB_CONG_KHAI=$db_public"
    diem 4 0 "dich vu du lieu nghe ra ngoai: $db_public"
    chan_cung "dich vu du lieu nghe ra ngoai: $db_public"
    return
  fi
  if [[ "$fw" != "active" ]]; then
    diem 4 0 "khong co tuong lua (hoac khong doc duoc)"
    chan_cung "khong co tuong lua"
    return
  fi

  local thua=""
  thua="$(tr ' ' '\n' <<<"$public" | sed -n 's/.*:\([0-9][0-9]*\)$/\1/p' | sort -u | grep -vE '^(22|80|443)$' | tr '\n' ' ')"
  if [[ -n "$thua" ]]; then
    diem 4 1 "tuong lua bat nhung con cong thua: $thua"
  else
    diem 4 2 "tuong lua bat, chi 22/80/443"
  fi
}

nhom5_va_loi() {
  muc "nhom 5: va loi"
  local inst=0 sec=0 held=0 unattended="" reboot_req=no
  if co apt-get; then
    local sim
    sim="$(timeout 90 apt-get -s dist-upgrade 2>/dev/null)"
    inst="$(printf '%s\n' "$sim" | grep -c '^Inst')"
    sec="$(printf '%s\n' "$sim" | grep '^Inst' | grep -ci 'security')"
    held="$(apt-mark showhold 2>/dev/null | wc -l)"
  elif co dnf; then
    local out
    out="$(timeout 90 dnf -q check-update 2>/dev/null)"
    inst="$(printf '%s\n' "$out" | grep -c '^[a-zA-Z0-9]')"
    sec="$inst"
  fi
  # systemctl in "disabled"/"not-found" ra stdout và trả mã khác 0; không cắt dòng thì giá trị
  # thành hai dòng và lý do CAN_SUA bị vỡ.
  unattended="$(systemctl is-enabled unattended-upgrades 2>/dev/null | head -1)"
  [[ -z "$unattended" ]] && unattended="unknown"
  [[ -f /var/run/reboot-required ]] && reboot_req=yes

  ghi "GOI_CHO=$inst BAO_MAT=$sec GIU_LAI=$held"
  ghi "CAP_NHAT_TU_DONG=$unattended"
  ghi "CAN_REBOOT=$reboot_req"
  ghi "KERNEL_DANG_CHAY=$(uname -r) KERNEL_DA_CAI=$(ls -1 /boot/vmlinuz-* 2>/dev/null | sed 's/.*vmlinuz-//' | sort -V | tail -1)"

  if [[ "$unattended" != "enabled" ]]; then
    diem 5 0 "cap nhat bao mat tu dong khong bat ($unattended)"
    return
  fi
  if ((sec > 0)) || [[ "$reboot_req" == "yes" ]]; then
    diem 5 1 "con $sec goi bao mat, reboot=$reboot_req"
    return
  fi
  diem 5 2 "cap nhat tu dong bat, khong con goi bao mat"
}

nhom6_du_lieu() {
  muc "nhom 6: dich vu du lieu"
  local svc state=""
  if ! co ss; then
    diem 6 0 "khong co lenh ss, khong doc duoc cong du lieu"
    return
  fi
  for svc in postgresql mysql mariadb redis-server mongod; do
    state="$(systemctl is-active "$svc" 2>/dev/null || true)"
    [[ "$state" == "active" ]] && ghi "SERVICE=$svc active"
  done
  local cong="" nghe_ra_ngoai=""
  cong="$(ss -lntH 2>/dev/null | awk '{print $4}' | grep -E ':(5432|3306|6379|27017|9200)$' | sort -u | tr '\n' ' ')"
  nghe_ra_ngoai="$(tr ' ' '\n' <<<"$cong" | grep -vE '^(127\.|\[::1\])' | tr '\n' ' ')"
  ghi "CONG_DU_LIEU=$cong"
  ghi "REDIS_REQUIREPASS=$(grep -cE '^\s*requirepass\s+\S+' /etc/redis/redis.conf 2>/dev/null || echo khong-doc-duoc)"

  if [[ -z "$cong" ]]; then
    diem 6 2 "khong co dich vu du lieu nao dang chay"
    return
  fi
  if [[ -n "$nghe_ra_ngoai" ]]; then
    diem 6 0 "du lieu nghe ra ngoai: $nghe_ra_ngoai"
    chan_cung "du lieu nghe ra ngoai: $nghe_ra_ngoai"
    return
  fi
  diem 6 1 "du lieu chi nghe localhost nhung can kiem xac thuc"
}

nhom7_dau_hieu() {
  muc "nhom 7: dau hieu bi chiem"
  local preload="" setuid_tmp="" units_tmp="" deleted=0 tmp_exe="" uid0="" manh=0
  [[ -s /etc/ld.so.preload ]] && preload="$(head -3 /etc/ld.so.preload)"
  setuid_tmp="$(find /tmp /dev/shm /var/tmp -xdev -perm -4000 -type f 2>/dev/null | head -5)"
  units_tmp="$(grep -rlE '^ExecStart=.*(/tmp/|/dev/shm/)' /etc/systemd/system 2>/dev/null | head -5)"
  deleted="$(ls -l /proc/[0-9]*/exe 2>/dev/null | grep -c 'deleted')"
  local p t
  for p in /proc/[0-9]*/exe; do
    t="$(readlink "$p" 2>/dev/null)" || continue
    case "$t" in
      /tmp/* | /dev/shm/* | /var/tmp/*) tmp_exe+="$p -> $t; " ;;
    esac
  done
  uid0="$(awk -F: '$3 == 0 && $1 != "root" {printf "%s ", $1}' /etc/passwd)"

  ghi "LD_PRELOAD=${preload:-<rong>}"
  ghi "SETUID_TMP=${setuid_tmp:-<khong-co>}"
  ghi "TIEN_TRINH_TU_TMP=${tmp_exe:-<khong-co>}"
  ghi "UNIT_TU_TMP=${units_tmp:-<khong-co>}"
  ghi "EXE_DA_XOA=$deleted"
  ghi "UID0_LA=${uid0:-<khong-co>}"
  ghi "CRON_MOI=$(crontab -l 2>/dev/null | grep -vE '^\s*(#|$)' | wc -l) dong cua root"

  [[ -n "$preload" ]] && manh=1
  [[ -n "$setuid_tmp" ]] && manh=1
  [[ -n "$units_tmp" ]] && manh=1
  [[ -n "$uid0" ]] && manh=1
  ((deleted > 0)) && manh=1

  if ((manh == 1)); then
    NGHI=1
    diem 7 0 "co dau hieu khong giai thich duoc — doc tung dong o tren"
    return
  fi
  if [[ -n "$tmp_exe" ]]; then
    diem 7 1 "co tien trinh chay tu thu muc tam, can giai thich"
    return
  fi
  diem 7 2 "khong thay dau hieu bi chiem"
}

nhom8_nhat_ky() {
  muc "nhom 8: nhat ky va dong ho"
  local ntp="" persist=no logrotate=no storage=""
  ntp="$(timedatectl show -p NTPSynchronized --value 2>/dev/null || echo unknown)"
  [[ -d /var/log/journal ]] && persist=yes
  [[ -d /etc/logrotate.d ]] && logrotate=yes
  storage="$(grep -E '^\s*Storage=' /etc/systemd/journald.conf 2>/dev/null | tail -1)"
  ghi "NTP=$ntp"
  ghi "JOURNAL_PERSIST=$persist STORAGE=${storage:-<mac-dinh>}"
  ghi "JOURNAL_DUNG=$(journalctl --disk-usage 2>/dev/null | tail -1)"
  ghi "LOGROTATE=$logrotate"
  ghi "DUNG_LUONG_VAR_LOG=$(du -sh /var/log 2>/dev/null | cut -f1)"

  if [[ "$ntp" != "yes" ]]; then
    diem 8 0 "dong ho chua dong bo (NTP=$ntp)"
    return
  fi
  if [[ "$persist" == "yes" && "$logrotate" == "yes" ]]; then
    diem 8 2 "NTP dong bo, journal giu qua reboot"
  else
    diem 8 1 "NTP dong bo, journal khong giu qua reboot hoac thieu logrotate"
  fi
}

nhom9_sao_luu() {
  muc "nhom 9: sao luu va phuc hoi"
  local job="" cron="" tools=""
  job="$(systemctl list-timers --all 2>/dev/null | grep -Ei 'backup|restic|borg|dump' | head -5)"
  cron="$( { crontab -l 2>/dev/null; ls /etc/cron.d 2>/dev/null; } | grep -Ei 'backup|restic|borg|pg_dump|mysqldump' | head -5)"
  tools="$(command -v restic borg rclone 2>/dev/null | tr '\n' ' ')"
  ghi "TIMER=${job:-<khong-co>}"
  ghi "CRON=${cron:-<khong-co>}"
  ghi "CONG_CU=${tools:-<khong-co>}"

  if [[ -z "$job" && -z "$cron" ]]; then
    diem 9 0 "khong thay job sao luu nao"
    return
  fi
  diem 9 1 "co job sao luu; chua xac nhan duoc ban sao nam ngoai may va da thu khoi phuc"
  ghi "HOI_NGUOI_DUNG=ban sao luu nam o dau, da thu khoi phuc lan nao"
}

nhom10_tls() {
  muc "nhom 10: nen cho TLS va ten mien"
  local cong="" certbot=no ip="" dns="chua-kiem" busy=""
  cong="$(ss -lntH 2>/dev/null | awk '{print $4}' | grep -oE ':(80|443)$' | sort -u | tr '\n' ' ')"
  co certbot && certbot=yes
  ip="$(curl -m 3 -fsS https://api.ipify.org 2>/dev/null || echo khong-doc-duoc)"
  ghi "CONG_80_443_DANG_NGHE=${cong:-<trong>}"
  ghi "CERTBOT=$certbot"
  ghi "IP_CONG_KHAI=$ip"

  if [[ -n "$TEN_MIEN" ]] && co dig; then
    local a
    a="$(dig +short A "$TEN_MIEN" 2>/dev/null | head -1)"
    [[ "$a" == "$ip" ]] && dns="khop" || dns="khong-khop(${a:-khong-co-A})"
    ghi "DNS_$TEN_MIEN=$dns"
  fi

  if [[ -n "$cong" ]] && ! systemctl is-active --quiet nginx 2>/dev/null; then
    busy="co dich vu la giu cong: $cong"
  fi
  if [[ -n "$busy" ]]; then
    diem 10 0 "$busy"
    return
  fi
  local dat=0
  [[ "$certbot" == "yes" ]] && dat=$((dat + 1))
  [[ "$dns" == "khop" ]] && dat=$((dat + 1))
  [[ -z "$cong" ]] && dat=$((dat + 1))
  case "$dat" in
    3) diem 10 2 "certbot co, DNS khop, 80/443 trong" ;;
    2) diem 10 1 "dat $dat/3 dieu kien TLS" ;;
    *) diem 10 0 "chua du nen cho TLS (dat $dat/3)" ;;
  esac
}

nhan_dien_may_trang() {
  # Máy trắng: chưa có app, chưa có dịch vụ nào ngoài sshd, chỉ tài khoản mặc định, mới dựng.
  # Chỉ đọc. Không quyết định thay kết luận; nó chỉ nói "chặn cứng này là chuyện của máy mới".
  muc "may trang: dau hieu"
  local bc="" dich_vu="" user_la="" uptime_ngay="0" s
  local -a ung_vien=(nginx apache2 httpd caddy docker postgresql mysql mariadb redis-server mongod)
  for s in "${ung_vien[@]}"; do
    systemctl is-active --quiet "$s" 2>/dev/null && dich_vu+="$s "
  done
  [[ -n "$dich_vu" ]] && bc+="dich-vu-dang-chay:$dich_vu; "
  [[ -d /srv/app ]] && bc+="co-/srv/app; "
  [[ -e /etc/app/app.env ]] && bc+="co-/etc/app/app.env; "
  if [[ -d /var/www ]] && [[ -n "$(find /var/www -mindepth 1 -maxdepth 1 ! -name html -print -quit 2>/dev/null)" ]]; then
    bc+="co-noi-dung-khac-html-trong-/var/www; "
  fi
  uptime_ngay="$(awk '{printf "%d", $1 / 86400}' /proc/uptime 2>/dev/null || echo 0)"
  ((uptime_ngay > 7)) && bc+="uptime-${uptime_ngay}-ngay; "
  user_la="$(awk -F: '$3 >= 1000 && $3 < 65534 && $7 !~ /(nologin|false)$/ &&
    $1 !~ /^(ubuntu|debian|admin|centos|rocky|almalinux|alma|ec2-user|azureuser|opc|fedora|cloud-user|bitnami)$/ {printf "%s ", $1}' /etc/passwd)"
  [[ -n "$user_la" ]] && bc+="user-tu-tao:$user_la; "
  MT_BANG_CHUNG="${bc:-khong-co}"
  if [[ -z "$bc" ]]; then
    MAY_TRANG="co"
  else
    MAY_TRANG="khong"
  fi
  ghi "MAY_TRANG=$MAY_TRANG"
  ghi "MAY_TRANG_BANG_CHUNG=$MT_BANG_CHUNG"
  ghi "MAY_TRANG_UPTIME_NGAY=$uptime_ngay"
}

chan_may_trang_giai_thich() {
  # Đúng khi mọi chặn cứng đều là thứ một máy mới chưa có. Chặn cứng khác (OS hết hỗ trợ, RAM,
  # đĩa, uid 0, dịch vụ dữ liệu nghe ra ngoài) thì giữ nguyên: máy trắng không xoá được mấy lỗi đó.
  local c
  ((${#CHAN_LIST[@]} == 0)) && return 0
  for c in "${CHAN_LIST[@]}"; do
    case "$c" in
      "root dang nhap duoc bang mat khau" | "khong co tuong lua") ;;
      *) return 1 ;;
    esac
  done
  return 0
}

ket_luan() {
  local i tong=0 co_khong=0 ma=20 ten=""
  for i in 1 2 3 4 5 6 7 8 9 10; do
    tong=$((tong + DIEM[i]))
    ((DIEM[i] == 0)) && co_khong=1
  done
  muc "bang diem"
  ghi "nhom 1  nhan dang, vong doi          ${DIEM[1]}/2"
  ghi "nhom 2  tai nguyen ($LOP)             ${DIEM[2]}/2"
  ghi "nhom 3  duong vao                     ${DIEM[3]}/2"
  ghi "nhom 4  be mat mang                   ${DIEM[4]}/2"
  ghi "nhom 5  va loi                        ${DIEM[5]}/2"
  ghi "nhom 6  dich vu du lieu               ${DIEM[6]}/2"
  ghi "nhom 7  dau hieu bi chiem             ${DIEM[7]}/2"
  ghi "nhom 8  nhat ky va dong ho            ${DIEM[8]}/2"
  ghi "nhom 9  sao luu va phuc hoi           ${DIEM[9]}/2"
  ghi "nhom 10 nen cho TLS va ten mien       ${DIEM[10]}/2"
  ghi "TONG=$tong/20"

  if ((NGHI == 1)); then
    ma=40
    ten="NGHI_BI_CHIEM"
  elif ((HARD == 1)) && { [[ "$MAY_TRANG" != "co" ]] || ! chan_may_trang_giai_thich; }; then
    ma=30
    ten="KHONG_DU"
  elif [[ "$MAY_TRANG" == "co" ]] && ((tong < 14)) && chan_may_trang_giai_thich; then
    ma=5
    ten="MAY_TRANG"
  elif ((tong >= 18 && co_khong == 0)); then
    ma=0
    ten="DU_TIEU_CHUAN"
  elif ((tong >= 14 && DIEM[3] > 0 && DIEM[4] > 0 && DIEM[5] > 0 && DIEM[6] > 0)); then
    ma=10
    ten="DAT_CO_DIEU_KIEN"
  else
    ma=20
    ten="CHUA_DU"
  fi

  muc "ket luan"
  ghi "KET_LUAN=$ten"
  ghi "DIEM=$tong/20"
  ghi "LOP=$LOP"
  if ((${#CHAN_LIST[@]} > 0)); then
    local c
    for c in "${CHAN_LIST[@]}"; do ghi "CHAN=$c"; done
  else
    ghi "CHAN=khong-co"
  fi
  if [[ "$ten" == "MAY_TRANG" ]]; then
    ghi "CACH_XU_LY=bao danh sach thay doi cho nguoi dung (references/09-thay-doi-tren-may.md),"
    ghi "CACH_XU_LY=xac nhan xong moi chay T1..T10"
  fi
  for i in 1 2 3 4 5 6 7 8 9 10; do
    ((DIEM[i] < 2)) && ghi "CAN_SUA=nhom$i: ${LY_DO[i]}"
  done
  return "$ma"
}

main() {
  while (($# > 0)); do
    case "$1" in
      --lop)
        [[ $# -ge 2 ]] || { loi main "--lop can gia tri"; exit 2; }
        LOP="$2"
        LOP_CHOT=1
        shift 2
        ;;
      --ten-mien)
        [[ $# -ge 2 ]] || { loi main "--ten-mien can gia tri"; exit 2; }
        TEN_MIEN="$2"
        shift 2
        ;;
      *)
        loi main "tham so khong hop le: $1"
        exit 2
        ;;
    esac
  done

  cong_theo_lop
  ghi "KHAM_VPS $(gio)"
  ghi "HOST=$(hostname -f 2>/dev/null || hostname)"
  [[ $EUID -ne 0 ]] && ghi "CANH_BAO=chay bang root de doc du du lieu; thieu du lieu se tinh 0 diem"
  ((LOP_CHOT == 0)) && ghi "CANH_BAO=khong truyen --lop, dang danh gia theo L2"

  nhom1_nhan_dang
  nhom2_tai_nguyen
  nhom3_duong_vao
  nhom4_be_mat
  nhom5_va_loi
  nhom6_du_lieu
  nhom7_dau_hieu
  nhom8_nhat_ky
  nhom9_sao_luu
  nhom10_tls
  nhan_dien_may_trang

  ket_luan
}

main "$@"
