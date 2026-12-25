#!/usr/bin/env bash
#
# soat-repo.sh — G2: soát repo trước khi deploy, chỉ đọc.
#
#   bash soat-repo.sh [--mang] [<thư-mục-dự-án>]
#
# Chỉ đọc: không sửa tệp, không xoay khoá, không git rm, không commit.
# --mang: thêm bước gọi mạng (npm audit / pip-audit / composer audit). Không có cờ này thì không ra mạng.
#
# Mã thoát: 0 AN_TOAN · 10 SUA_TRUOC · 30 KHONG_DEPLOY · 2 CHUA_SOAT_DUOC
#
# Danh mục mẫu và cách đọc từng nhóm: references/04-soat-repo.md.

set -uo pipefail

MANG=0
ROOT="."
CHAN_N=0
NANG_N=0
THUONG_N=0
GHI_N=0

EXCL=(
  --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=vendor
  --exclude-dir=dist --exclude-dir=build --exclude-dir=.next --exclude-dir=target
  --exclude-dir=coverage --exclude-dir=.venv --exclude-dir=__pycache__
  --exclude='*.map' --exclude='*.min.js' --exclude='package-lock.json'
  --exclude='pnpm-lock.yaml' --exclude='yarn.lock' --exclude='*.lock' --exclude='*.min.css'
)

loi() { printf '[soatRepo.%s] LỖI: %s\n' "$1" "$2" >&2; }
ghi() { printf '%s\n' "$*"; }
muc() { printf '\n== %s\n' "$*"; }
co() { command -v "$1" >/dev/null 2>&1; }

bao() {
  printf '%s|%s|%s|%s\n' "$1" "$2" "$3" "$4"
  case "$1" in
    CHAN) CHAN_N=$((CHAN_N + 1)) ;;
    NANG) NANG_N=$((NANG_N + 1)) ;;
    THUONG) THUONG_N=$((THUONG_N + 1)) ;;
    GHI_NHAN) GHI_N=$((GHI_N + 1)) ;;
  esac
}

# In mỗi dòng khớp thành một phát hiện, tối đa 20 dòng mỗi mẫu.
quet() {
  local pat="$1" ma="$2" muc="$3" mo="$4" loc="${5:-}" hits dong f rest l text n=0
  hits="$(grep -rInE --binary-files=without-match "${EXCL[@]}" -e "$pat" "$ROOT" 2>/dev/null | head -20)"
  [[ -z "$hits" ]] && return 0
  while IFS= read -r dong; do
    f="${dong%%:*}"
    f="${f#"$ROOT"/}"
    rest="${dong#*:}"
    l="${rest%%:*}"
    text="${rest#*:}"
    if [[ -n "$loc" ]]; then
      case "$text" in
        *process.env* | *os.environ* | *changeme* | *example* | *EXAMPLE* | *your-* | *xxx* | *XXX* | *placeholder* | *'<'* | *'${'*) continue ;;
      esac
    fi
    n=$((n + 1))
    bao "$muc" "$ma" "$f:$l" "$mo"
    ((n >= 5)) && { bao "$muc" "$ma" "$f" "… còn dòng khớp nữa trong cùng mẫu (đã cắt)"; break; }
  done <<<"$hits"
}

kiem_runtime() {
  local v="" major=""
  if [[ -f "$ROOT/.nvmrc" ]]; then v="$(tr -d 'v \n' <"$ROOT/.nvmrc")"; fi
  if [[ -z "$v" && -f "$ROOT/package.json" ]]; then
    v="$(grep -oE '"node"[[:space:]]*:[[:space:]]*"[^"]+"' "$ROOT/package.json" 2>/dev/null | grep -oE '[0-9]+' | head -1)"
  fi
  if [[ -n "$v" ]]; then
    major="${v%%.*}"
    ghi "RUNTIME_NODE=$v"
    case "$major" in
      14 | 16 | 18 | 20) bao CHAN "PT-02" ".nvmrc/package.json" "Node $major đã hết hỗ trợ — nâng trước khi deploy" ;;
    esac
  fi
  if [[ -f "$ROOT/pyproject.toml" || -f "$ROOT/requirements.txt" || -f "$ROOT/runtime.txt" ]]; then
    v="$(grep -hoE 'python_requires[[:space:]]*=[[:space:]]*"[^"]+"|python-[0-9.]+' "$ROOT/pyproject.toml" "$ROOT/runtime.txt" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)"
    [[ -n "$v" ]] || v="$(grep -hoE '^python_version[[:space:]]*=[[:space:]]*"[0-9.]+"' "$ROOT/pyproject.toml" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)"
    if [[ -n "$v" ]]; then
      ghi "RUNTIME_PYTHON=$v"
      case "$v" in
        3.8 | 3.9 | 3.10) bao CHAN "PT-03" "pyproject.toml" "Python $v đã hết hỗ trợ" ;;
      esac
    fi
  fi
  if [[ -f "$ROOT/composer.json" ]]; then
    v="$(grep -oE '"php"[[:space:]]*:[[:space:]]*"[^"]+"' "$ROOT/composer.json" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)"
    if [[ -n "$v" ]]; then
      ghi "RUNTIME_PHP=$v"
      case "$v" in
        7.* | 8.0 | 8.1) bao CHAN "PT-04" "composer.json" "PHP $v đã hết hỗ trợ" ;;
        8.2) bao NANG "PT-04" "composer.json" "PHP 8.2 hết hỗ trợ 12/2026 — nâng ở bản sau" ;;
      esac
    fi
  fi
}

kiem_audit() {
  ((MANG == 1)) || return 0
  local out=""
  if co npm && [[ -f "$ROOT/package-lock.json" ]]; then
    out="$(cd "$ROOT" && timeout 120 npm audit --json --omit=dev 2>/dev/null)"
    local high crit
    high="$(printf '%s' "$out" | grep -oE '"high":[0-9]+' | head -1 | cut -d: -f2)"
    crit="$(printf '%s' "$out" | grep -oE '"critical":[0-9]+' | head -1 | cut -d: -f2)"
    ghi "AUDIT_NPM high=${high:-0} critical=${crit:-0}"
    if [[ "${crit:-0}" != "0" ]]; then bao CHAN "PT-10" "package-lock.json" "$crit lỗi critical trong phụ thuộc"; fi
    if [[ "${high:-0}" != "0" ]]; then bao NANG "PT-11" "package-lock.json" "$high lỗi high trong phụ thuộc"; fi
  fi
  if co pip-audit && [[ -f "$ROOT/requirements.txt" ]]; then
    local n
    n="$(cd "$ROOT" && timeout 120 pip-audit -f json 2>/dev/null | grep -c '"id"')"
    ghi "AUDIT_PIP=$n"
    ((n > 0)) && bao NANG "PT-12" "requirements.txt" "$n lỗ hổng đã biết trong phụ thuộc"
  fi
  if co composer && [[ -f "$ROOT/composer.lock" ]]; then
    local n
    n="$(cd "$ROOT" && timeout 120 composer audit --format=json 2>/dev/null | grep -c '"advisoryId"')"
    ghi "AUDIT_COMPOSER=$n"
    ((n > 0)) && bao NANG "PT-13" "composer.lock" "$n advisory trong phụ thuộc"
  fi
}

main() {
  local arg
  for arg in "$@"; do
    case "$arg" in
      --mang) MANG=1 ;;
      -*) loi main "tham so khong hop le: $arg"; exit 2 ;;
      *) ROOT="$arg" ;;
    esac
  done
  [[ -d "$ROOT" ]] || { loi main "khong phai thu muc: $ROOT"; exit 2; }
  ROOT="$(cd "$ROOT" && pwd)"

  ghi "SOAT_REPO $(date -u +%FT%TZ)"
  ghi "ROOT=$ROOT"
  local so_tep=0
  so_tep="$(find "$ROOT" -type f -not -path '*/.git/*' -not -path '*/node_modules/*' -not -path '*/vendor/*' 2>/dev/null | wc -l)"
  ghi "SO_TEP=$so_tep"
  if ((so_tep == 0)); then
    loi main "thu muc rong hoac khong doc duoc"
    ghi "KET_LUAN=CHUA_SOAT_DUOC"
    exit 2
  fi
  local GIT=""
  if [[ -d "$ROOT/.git" ]] && co git; then GIT="$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null || true)"; fi
  ghi "GIT=${GIT:-<khong-phai-repo>}"

  # 1. Bi mat trong tep dang theo doi
  muc "nhom 1: bi mat trong tep"
  local ten
  for ten in .env .env.local .env.production .env.prod .npmrc .pypirc id_rsa id_ed25519 kubeconfig credentials.json; do
    if [[ -f "$ROOT/$ten" ]]; then
      case "$ten" in
        .env | .env.local | .env.production | .env.prod) bao CHAN "BM-01" "$ten" "tep .env nam trong thu muc du an — kiem tra da bi track chua" ;;
        *) bao CHAN "BM-02" "$ten" "tep ten co dinh chua bi mat" ;;
      esac
    fi
  done
  if [[ -n "$GIT" ]]; then
    local tracked
    tracked="$(git -C "$ROOT" ls-files 2>/dev/null | grep -E '(^|/)\.env$|\.pem$|\.key$|\.p12$|id_rsa|id_ed25519|credentials\.json|service-account.*\.json$|\.kdbx$|terraform\.tfstate' | head -10)"
    [[ -n "$tracked" ]] && while IFS= read -r ten; do bao CHAN "BM-03" "$ten" "bi mat dang duoc git theo doi"; done <<<"$tracked"
  fi

  quet '(AKIA|ASIA)[0-9A-Z]{16}' "BM-10" CHAN "khoa AWS trong ma nguon"
  quet '-----BEGIN [A-Z ]*PRIVATE KEY-----' "BM-11" CHAN "khoa rieng trong ma nguon"
  quet 'sk_live_[0-9A-Za-z]{16,}' "BM-12" CHAN "khoa Stripe live trong ma nguon"
  quet 'gh[pousr]_[0-9A-Za-z]{30,}|github_pat_[0-9A-Za-z_]{30,}' "BM-13" CHAN "token GitHub trong ma nguon"
  quet 'glpat-[0-9A-Za-z_-]{20,}' "BM-13" CHAN "token GitLab trong ma nguon"
  quet 'xox[baprs]-[0-9A-Za-z-]{10,}' "BM-14" CHAN "token Slack trong ma nguon"
  quet 'AIza[0-9A-Za-z_-]{35}' "BM-15" CHAN "khoa Google API trong ma nguon"
  quet 'SG\.[0-9A-Za-z_-]{22}' "BM-16" CHAN "khoa SendGrid trong ma nguon"
  quet '(postgres|postgresql|mysql|mongodb|redis|amqp)://[^[:space:]/]+:[^[:space:]/]+@' "BM-17" CHAN "URL ket noi co mat khau trong ma nguon"
  quet 'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}' "BM-18" NANG "chuoi giong JWT trong ma nguon" loc
  quet 'service_role' "BM-19" CHAN "khoa Supabase service_role — bo qua moi RLS"
  quet '(password|passwd|secret|token|api[_-]?key|access[_-]?key)[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{12,}["'"'"']' "BM-20" NANG "gan bi mat truc tiep trong ma nguon" loc

  # 2. Bi mat trong lich su git
  muc "nhom 2: lich su git"
  if [[ -n "$GIT" ]]; then
    local hist
    hist="$(git -C "$ROOT" log --all --diff-filter=D --name-only --pretty=format: 2>/dev/null |
      sort -u | grep -E '\.env|\.pem$|\.key$|id_rsa|credentials|service-account|\.sql$|\.dump$' | head -10)"
    [[ -n "$hist" ]] && while IFS= read -r ten; do bao CHAN "LS-01" "$ten" "tep bi mat tung co trong lich su git — coi nhu da lo"; done <<<"$hist"
    local pat n
    for pat in 'BEGIN RSA PRIVATE KEY' 'AKIA' 'sk_live_'; do
      n="$(timeout 30 git -C "$ROOT" log --all --max-count=300 -S"$pat" --oneline 2>/dev/null | wc -l)"
      ((n > 0)) && bao CHAN "LS-02" "git log" "co $n commit tung chua '$pat' — xoay khoa truoc khi deploy"
    done
  else
    ghi "BO_QUA=khong phai repo git, khong doc duoc lich su"
  fi

  # 3. Biet lo vao bundle client
  muc "nhom 3: bien moi truong trong bundle client"
  local bien
  bien="$(grep -rhoE '(NEXT_PUBLIC|VITE|REACT_APP|NUXT_PUBLIC|PUBLIC|EXPO_PUBLIC)_[A-Z0-9_]+' "${EXCL[@]}" "$ROOT" 2>/dev/null | sort -u |
    grep -E 'SECRET|KEY|TOKEN|PASSWORD|SERVICE_ROLE|PRIVATE|CREDENTIAL' | head -10)"
  [[ -n "$bien" ]] && while IFS= read -r ten; do bao CHAN "CB-01" "$ten" "bien co tien to cong khai va ten giong bi mat — se vao JavaScript"; done <<<"$bien"

  # 4. Lo database
  muc "nhom 4: database"
  quet '^[[:space:]]*-[[:space:]]*"?([0-9]+:)?(5432|3306|6379|27017|9200)("|:)' "DB-01" CHAN "cong DB publish ra ngoai trong compose"
  quet "listen_addresses[[:space:]]*=[[:space:]]*'\\*'" "DB-02" CHAN "Postgres nghe moi interface"
  quet 'bind-address[[:space:]]*=[[:space:]]*0\.0\.0\.0' "DB-02" CHAN "MySQL nghe moi interface"
  quet 'pg_hba.*[[:space:]]trust' "DB-03" CHAN "pg_hba dat trust — khong can mat khau"
  quet 'synchronize[[:space:]]*:[[:space:]]*true' "DB-04" NANG "ORM tu dong doi schema khi chay"
  quet '^(bind 0\.0\.0\.0|protected-mode no)' "DB-05" CHAN "Redis mo ra ngoai"
  quet 'sslmode=disable' "DB-06" NANG "ket noi DB khong TLS"
  local dump
  dump="$(find "$ROOT" -maxdepth 4 -type f \( -name '*.sql' -o -name '*.dump' -o -name '*.sqlite' -o -name '*.db' -o -name '*.bak' \) -not -path '*/.git/*' 2>/dev/null | head -10)"
  [[ -n "$dump" ]] && while IFS= read -r ten; do bao CHAN "DB-07" "${ten#"$ROOT"/}" "tep du lieu/backup nam trong du an"; done <<<"$dump"

  # 5. Lo du lieu nguoi dung
  muc "nhom 5: du lieu nguoi dung"
  quet '(console\.(log|info|debug)|logger\.(info|debug)|print|puts)[^;]*(req\.body|request\.data|request\.POST|params\[:password\]|Authorization)' "DL-01" NANG "log ghi du lieu nguoi dung hoac token" loc
  quet '(DEBUG[[:space:]]*=[[:space:]]*True|APP_DEBUG[[:space:]]*=[[:space:]]*true|debug[[:space:]]*:[[:space:]]*true)' "DL-02" NANG "che do debug — kiem lai gia tri o production" loc
  quet '(err\.stack|traceback\.format_exc|e\.getStackTrace)' "DL-03" NANG "loi tra stack trace ra client" loc
  quet 'express\.static\(process\.cwd\(\)\)|sendFile\(__dirname' "DL-04" NANG "phuc vu ca thu muc du an, gom tep an" loc

  # 6. Loi hong code
  muc "nhom 6: loi hong trong code"
  quet '"(SELECT|INSERT|UPDATE|DELETE)[^"]*"[[:space:]]*\+|f"(SELECT|INSERT|UPDATE|DELETE)[^"]*\{' "LH-01" NANG "SQL ghep chuoi — kiem tra co tham so hoa khong" loc
  quet '(child_process\.exec|execSync|shell=True|Runtime\.getRuntime\(\)\.exec|system\()' "LH-02" NANG "chay lenh he thong — kiem du lieu vao" loc
  quet 'pickle\.loads|yaml\.load\(|unserialize\(|ObjectInputStream' "LH-03" NANG "deserialize du lieu khong tin cay" loc
  quet 'verify=False|rejectUnauthorized:[[:space:]]*false|NODE_TLS_REJECT_UNAUTHORIZED' "LH-04" NANG "tat kiem chung chi TLS" loc
  quet '(createHash\(["'"'"']md5|hashlib\.md5|sha1\()' "LH-05" NANG "hash yeu — neu dung cho mat khau thi la CHAN" loc
  quet 'algorithms[[:space:]]*:[[:space:]]*\[[^]]*none' "LH-06" CHAN "JWT chap nhan alg none"
  quet "origin[[:space:]]*:[[:space:]]*['\"]\\*['\"]" "LH-07" NANG "CORS mo cho moi origin — kiem credentials" loc
  quet 'Math\.random\(\)|random\.random\(\)' "LH-08" NANG "ngau nhien khong an toan — khong dung cho token" loc
  quet '(eval|new Function)\(' "LH-09" NANG "eval voi du lieu vao" loc
  quet 'path\.join\([^)]*req\.|os\.path\.join\([^)]*request\.' "LH-10" NANG "noi duong dan tu request — path traversal" loc
  quet '(fetch|axios|requests\.get|http\.get)\([^)]*(req\.query|request\.args|req\.body)' "LH-11" NANG "goi URL tu nguoi dung — SSRF, chan 169.254.169.254" loc

  # 7. Phu thuoc va runtime
  muc "nhom 7: phu thuoc va runtime"
  local lock=""
  [[ -f "$ROOT/package-lock.json" ]] && lock+="package-lock.json "
  [[ -f "$ROOT/pnpm-lock.yaml" ]] && lock+="pnpm-lock.yaml "
  [[ -f "$ROOT/yarn.lock" ]] && lock+="yarn.lock "
  [[ -f "$ROOT/poetry.lock" || -f "$ROOT/uv.lock" || -f "$ROOT/requirements.txt" ]] && lock+="python "
  [[ -f "$ROOT/composer.lock" ]] && lock+="composer.lock "
  [[ -f "$ROOT/go.sum" ]] && lock+="go.sum "
  ghi "LOCKFILE=${lock:-<khong-co>}"
  [[ -z "$lock" ]] && bao NANG "PT-01" "goc du an" "khong co lockfile — moi lan build ra mot bo phu thuoc khac"
  kiem_runtime
  kiem_audit

  # 8. Thu khong nen len production
  muc "nhom 8: thu khong nen len production"
  local xau
  xau="$(find "$ROOT" -maxdepth 3 \( -name '.git' -o -name '*.log' -o -name '.DS_Store' \) -not -path '*/.git/*' 2>/dev/null | head -10)"
  [[ -n "$xau" ]] && while IFS= read -r ten; do bao THUONG "AH-01" "${ten#"$ROOT"/}" "tep khong nen co trong ban phat hanh"; done <<<"$xau"
  if [[ -d "$ROOT/dist" || -d "$ROOT/build" ]]; then
    local bando
    bando="$(find "$ROOT/dist" "$ROOT/build" -name '*.map' -type f 2>/dev/null | head -3)"
    [[ -n "$bando" ]] && while IFS= read -r ten; do bao THUONG "AH-02" "${ten#"$ROOT"/}" "source map cong khai"; done <<<"$bando"
  fi

  # 9. Cau hinh trien khai
  muc "nhom 9: cau hinh trien khai"
  if [[ -f "$ROOT/Dockerfile" ]]; then
    quet '^USER[[:space:]]+root' "CF-01" NANG "Dockerfile chay bang root" loc
    quet '^FROM[^:]*(:[[:space:]]*(latest|$))' "CF-02" THUONG "image khong ghim phien bản" loc
  fi
  [[ -f "$ROOT/.env.example" ]] || bao NANG "CF-03" "goc du an" "khong co .env.example — deploy se thieu bien ma khong biet"
  quet '0\.0\.0\.0:[0-9]+' "CF-04" NANG "app bind 0.0.0.0 — phai la 127.0.0.1" loc
  [[ -f "$ROOT/healthz" || -f "$ROOT/src/healthz.js" || -f "$ROOT/app/healthz.py" ]] || ghi "HEALTHZ=chua-thay; kiem tra route /healthz"

  # ket luan
  muc "ket luan"
  ghi "TONG=CHAN:$CHAN_N NANG:$NANG_N THUONG:$THUONG_N GHI_NHAN:$GHI_N"
  local ma=0 ten=""
  if ((CHAN_N > 0)); then
    ma=30
    ten="KHONG_DEPLOY"
  elif ((NANG_N > 0)); then
    ma=10
    ten="SUA_TRUOC"
  else
    ten="AN_TOAN"
  fi
  ghi "KET_LUAN=$ten"
  ghi "GHI_CHU=chi soat phan co the doc tu ma nguon; route, phan quyen va luong dang nhap phai doc tay"
  return "$ma"
}

main "$@"
