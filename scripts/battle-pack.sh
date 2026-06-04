#!/usr/bin/env bash
set -euo pipefail
# Prismatic Battle Pack — enterprise archiver (macOS/Linux)
# v3.2 "mycelial-heartbeat"
# Deterministic, non-destructive, CI-friendly artifact packer with SBOM, hashes,
# optional encryption/signature, chunking, strict verification, and live progress.
set -Eeuo pipefail
IFS=$'\n\t'; LC_ALL=C

# ===== Defaults =====
PROJECT_NAME_DEFAULT="prismatic-platform"
OUTDIR_DEFAULT="archives"
FORMAT_DEFAULT="zip"           # zip | tar.gz | tar.zst
WITH_DATA=false
WITH_LOGS=false
WITH_SBOM=true
WITH_GIT=true
GIT_CHECK=true
DRY_RUN=false
CUSTOM_NAME=""
VERIFY_PATH=""
DEBUG=false
LOG_LEVEL="INFO"               # DEBUG | INFO | WARN | ERR
ENCRYPT_TOOL="none"            # none | age | openssl
ENCRYPT_RECIPIENT=""
SPLIT_MB=0
SIGN_TOOL="none"               # none | openssl | minisign
OPENSSL_SIGN_KEY=""
MINISIGN_KEY=""
EXTRA_INCLUDE=()
EXTRA_EXCLUDE=()
INCLUDE_FROM_FILE=""
EXCLUDE_FROM_FILE=""
ROOTS=()
TRACKED_ONLY=false
KEEP_STAGE=false
GZIP_LEVEL=6
PROGRESS=false                 # --progress prints heartbeats
STAGE_TIMEOUT=0                # 0 = no timeout (seconds)
COPY_PAR=0                     # 0 = auto; >0 = xargs -P N
SYFT_TIMEOUT=120               # seconds

# ===== Usage =====
usage() {
  cat <<'EOF'
Prismatic Battle Pack — enterprise archiver
Deterministic repo packer with staging, SBOM, hashes, encryption/signature, chunking,
strict verification, and live progress.

Usage:
  battle-pack.sh [options]

General:
  --name <str>             Project name (default: prismatic-platform)
  --outdir <path>          Output directory (default: archives)
  --format <f>             zip | tar.gz | tar.zst (default: zip)
  --dry-run                Show what would be archived; do not create files
  --debug                  Shorthand for --log-level DEBUG
  --log-level <lvl>        DEBUG | INFO | WARN | ERR (default: INFO)
  --progress               Print periodic heartbeats during long steps
  --keep-stage             Preserve staging directory on exit (for debugging)

Selection:
  --roots <path>           Override include roots (repeatable; disables defaults)
  --include <glob>         Additional include (repeatable)
  --exclude <glob>         Additional exclude (repeatable)
  --include-from <file>    File with includes (one per line)
  --exclude-from <file>    File with excludes (one per line)
  --tracked-only           Use 'git ls-files' for selection

Content:
  --with-data              Include ./data/
  --with-logs              Include ./apps/*/logs and ./apps/prismatic_web/logs
  --no-sbom                Disable SBOM snapshot
  --no-git-meta            Do not include lightweight git metadata files

Hygiene:
  --no-git-check           Allow dirty working tree

Security:
  --encrypt age <pub>      Encrypt artifact with age to <pub>
  --encrypt openssl        Encrypt with OpenSSL AES-256 (env: BATTLE_PACK_PASSWORD)
  --sign openssl <pem>     Sign SHA256 digest via openssl (writes .sig)
  --sign minisign <key>    Sign via minisign (writes .minisig)
  --split <MB>             Split artifact into MB-sized chunks

Compression:
  --gzip-level <1..9>      gzip level for tar.gz (default: 6)

Performance / timeouts:
  --stage-timeout <s>      Timeout for staging copy (0 = no timeout)
  --copy-par <N>           Parallel copy fanout for slow-path (xargs -P N)
                           (env COPY_PAR also supported)
  (env PACK_NO_RSYNC=1 to force slow-path cp)
  (env PACK_PV=1 to force pv piping if installed)
  (env PACK_SYFT_TIMEOUT=<s> to override syft timeout)

Verify:
  --verify <archive>       Verify integrity and list first 100 entries

Examples:
  ./battle-pack.sh --format tar.gz --no-sbom --progress
  ./battle-pack.sh --tracked-only --format tar.zst --progress --gzip-level 9
  ./battle-pack.sh --encrypt age age1xyz... --split 200
EOF
}

# ===== Logging =====
ts() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }
lvl_num() { case "$1" in DEBUG) echo 10;; INFO) echo 20;; WARN) echo 30;; ERR) echo 40;; *) echo 20;; esac; }
log() {
  local lvl="$1"; shift || true
  local want; want=$(lvl_num "$LOG_LEVEL"); local have; have=$(lvl_num "$lvl")
  (( have < want )) && return 0
  printf '[%s] %-5s %s\n' "$(ts)" "$lvl" "$*" >&2
}
die() { log ERR "$*"; exit 1; }

# ===== Helpers =====
git_short() { git rev-parse --short HEAD 2>/dev/null || echo "nogit"; }
git_branch() { git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "nogit"; }
git_dirty() { [[ -n "$(git status --porcelain 2>/dev/null || true)" ]]; }
sha256_file() {
  local f="$1"
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$f" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$f" | awk '{print $1}'
  else openssl dgst -sha256 "$f" | awk '{print $2}'; fi
}
human_size() {
  local s=$1; local u=(B KB MB GB TB); local i=0
  while (( s>1024 && i<${#u[@]}-1 )); do s=$(( (s+512)/1024 )); ((i++)); done
  echo "${s} ${u[$i]}"
}
exists() { [[ -e "$1" ]]; }
timeout_cmd() {
  local sec="$1"; shift
  if (( sec<=0 )); then "$@"; return; fi
  if command -v timeout >/dev/null 2>&1; then timeout --preserve-status "$sec" "$@"
  elif command -v gtimeout >/dev/null 2>&1; then gtimeout "$sec" "$@"
  else "$@"; fi
}

# Heartbeat
heartbeat_start() {
  $PROGRESS || return 0
  local tag="$1" ; shift || true
  HEARTBEAT_TAG="$tag"
  HEARTBEAT_PID=$(
    sh -c 't="$1"; while :; do printf "[%s] INFO  %s … still working\n" "$(date -u +%FT%TZ)" "$t" >&2; sleep 2; done' sh "$tag" &
    echo $!
  )
}
heartbeat_stop() {
  $PROGRESS || return 0
  if [[ -n "${HEARTBEAT_PID:-}" ]]; then kill "${HEARTBEAT_PID}" 2>/dev/null || true; HEARTBEAT_PID=""; fi
}

# ===== CLI parse =====
OUTDIR="$OUTDIR_DEFAULT"; FORMAT="$FORMAT_DEFAULT"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) CUSTOM_NAME="${2:?}"; shift 2 ;;
    --outdir) OUTDIR="${2:?}"; shift 2 ;;
    --format) FORMAT="${2:?}"; shift 2 ;;
    --with-data) WITH_DATA=true; shift ;;
    --with-logs) WITH_LOGS=true; shift ;;
    --no-sbom) WITH_SBOM=false; shift ;;
    --no-git-meta) WITH_GIT=false; shift ;;
    --no-git-check) GIT_CHECK=false; shift ;;
    --dry-run) DRY_RUN=true; shift ;;
    --debug) DEBUG=true; LOG_LEVEL="DEBUG"; shift ;;
    --log-level) LOG_LEVEL="${2:?}"; shift 2 ;;
    --progress) PROGRESS=true; shift ;;
    --keep-stage) KEEP_STAGE=true; shift ;;
    --include) EXTRA_INCLUDE+=("${2:?}"); shift 2 ;;
    --exclude) EXTRA_EXCLUDE+=("${2:?}"); shift 2 ;;
    --include-from) INCLUDE_FROM_FILE="${2:?}"; shift 2 ;;
    --exclude-from) EXCLUDE_FROM_FILE="${2:?}"; shift 2 ;;
    --roots) ROOTS+=("${2:?}"); shift 2 ;;
    --tracked-only) TRACKED_ONLY=true; shift ;;
    --encrypt)
      ENCRYPT_TOOL="${2:?}"; shift 2
      if [[ "$ENCRYPT_TOOL" == "age" ]]; then ENCRYPT_RECIPIENT="${1:?}"; shift 1; fi
      ;;
    --sign)
      SIGN_TOOL="${2:?}"; shift 2
      case "$SIGN_TOOL" in
        openssl) OPENSSL_SIGN_KEY="${1:?}"; shift 1 ;;
        minisign) MINISIGN_KEY="${1:?}"; shift 1 ;;
        *) die "Unsupported --sign tool: $SIGN_TOOL" ;;
      esac
      ;;
    --split) SPLIT_MB="${2:?}"; shift 2 ;;
    --verify) VERIFY_PATH="${2:?}"; shift 2 ;;
    --gzip-level) GZIP_LEVEL="${2:?}"; shift 2 ;;
    --stage-timeout) STAGE_TIMEOUT="${2:?}"; shift 2 ;;
    --copy-par) COPY_PAR="${2:?}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) die "Unknown argument: $1" ;;
  esac
done
(( GZIP_LEVEL >=1 && GZIP_LEVEL <=9 )) || GZIP_LEVEL=6
[[ -n "${PACK_SYFT_TIMEOUT:-}" ]] && SYFT_TIMEOUT="${PACK_SYFT_TIMEOUT}"
[[ -n "${COPY_PAR:-}" && "$COPY_PAR" != "0" ]] && COPY_PAR="$COPY_PAR"

# ===== Verify mode =====
if [[ -n "$VERIFY_PATH" ]]; then
  exists "$VERIFY_PATH" || die "Archive not found: $VERIFY_PATH"
  log INFO "Verifying: $VERIFY_PATH"
  case "$VERIFY_PATH" in
    *.zip)
      command -v unzip >/dev/null || die "unzip required"
      unzip -t "$VERIFY_PATH" >/dev/null && log INFO "ZIP integrity OK"
      echo "---- Listing (top 100) ----"; unzip -l "$VERIFY_PATH" | sed -n '1,100p'
      ;;
    *.tar.gz|*.tgz|*.tar.zst|*.tzst)
      command -v tar >/dev/null || die "tar required"
      if [[ "$VERIFY_PATH" == *.tar.zst || "$VERIFY_PATH" == *.tzst ]]; then
        command -v zstd >/dev/null || die "zstd required"
        zstd -tq "$VERIFY_PATH" && log INFO "ZST integrity OK"
        echo "---- Listing (top 100) ----"
        zstd -dc "$VERIFY_PATH" | tar -tv 2>/dev/null | head -n 100
      else
        tar -tzf "$VERIFY_PATH" >/dev/null && log INFO "TGZ integrity OK"
        echo "---- Listing (top 100) ----"
        tar -tzf "$VERIFY_PATH" | head -n 100
      fi
      ;;
    *) die "Unsupported verify file: $VERIFY_PATH" ;;
  esac
  log INFO "SHA256: $(sha256_file "$VERIFY_PATH")"
  exit 0
fi

# ===== Header/Hygiene =====
TITLE="${CUSTOM_NAME:-$PROJECT_NAME_DEFAULT}"
STAMP="$(date -u +"%Y%m%dT%H%M%SZ")"; GIT_HASH="$(git_short)"; GIT_BRANCH="$(git_branch)"
ARCHIVE_DIR="$OUTDIR"; mkdir -p "$ARCHIVE_DIR"
ARCHIVE_BASENAME="${TITLE}-${STAMP}-${GIT_BRANCH}-${GIT_HASH}"

log INFO "PRISMATIC BATTLE PACK  •  $STAMP  •  branch=$GIT_BRANCH  •  commit=$GIT_HASH"
if $GIT_CHECK; then
  if git_dirty; then die "Git working tree is not clean. Commit/stash or use --no-git-check."; fi
  log INFO "Git working tree is clean."
else
  log WARN "Skipping git cleanliness check (--no-git-check)."
fi

# ===== Selection =====
shopt -s nullglob dotglob globstar
if (( ${#ROOTS[@]} )); then DIR_INCLUDES=( "${ROOTS[@]}" ); else
  DIR_INCLUDES=( "./config" "./lib" "./priv" "./scripts" "./apps" "./docs" "./examples" "./escript" "./deploy" )
fi
$WITH_DATA && DIR_INCLUDES+=("./data")
$WITH_LOGS && DIR_INCLUDES+=("./apps"/*/logs "./apps/prismatic_web/logs")
for inc in "${EXTRA_INCLUDE[@]:-}"; do DIR_INCLUDES+=("$inc"); done
if [[ -n "$INCLUDE_FROM_FILE" ]]; then
  while IFS= read -r line; do [[ -z "$line" || "$line" =~ ^# ]] && continue; DIR_INCLUDES+=("$line"); done < "$INCLUDE_FROM_FILE"
fi
EXCLUDE_PATTERNS=(
  "./.git" "./.git/*"
  "./_build" "./_build/*"
  "./deps" "./deps/*"
  "./node_modules" "./node_modules/*"
  "./tmp" "./tmp/*"
  "./apps/"*"/tmp" "./apps/"*"/tmp/*"
  "./apps/"*"/assets/node_modules" "./apps/"*"/assets/node_modules/*"
  "./*.dump" "./erl_crash.dump" "./*.beam"
  "./archives" "./archives/*"
  "./.DS_Store" "./*/.DS_Store"
  "./**/*.swp" "./**/*.swo"
)
for ex in "${EXTRA_EXCLUDE[@]:-}"; do EXCLUDE_PATTERNS+=("$ex"); done
[[ -n "$EXCLUDE_FROM_FILE" ]] && while IFS= read -r line; do [[ -z "$line" || "$line" =~ ^# ]] && continue; EXCLUDE_PATTERNS+=("$line"); done < "$EXCLUDE_FROM_FILE"

declare -a CANDIDATES=()
probe_count=0
if $TRACKED_ONLY; then
  command -v git >/dev/null 2>&1 || die "--tracked-only requires git"
  log INFO "Selecting git-tracked files"
  if (( ${#DIR_INCLUDES[@]} )); then
    while IFS= read -r f; do CANDIDATES+=("${f#./}"); done < <(git ls-files -- "${DIR_INCLUDES[@]}" 2>/dev/null || true)
  else
    while IFS= read -r f; do CANDIDATES+=("${f#./}"); done < <(git ls-files 2>/dev/null || true)
  fi
  probe_count=${#DIR_INCLUDES[@]}
else
  for root in "${DIR_INCLUDES[@]}"; do
    matched=false
    for expanded in $root; do
      [[ -e "$expanded" ]] || continue
      matched=true
      if [[ -d "$expanded" ]]; then
        while IFS= read -r -d '' f; do CANDIDATES+=("${f#./}"); done < <(find "$expanded" -type f -print0)
      elif [[ -f "$expanded" ]]; then
        CANDIDATES+=("${expanded#./}")
      fi
    done
    $matched && ((probe_count++)) || log DEBUG "Include root had no matches: $root"
  done
fi

mapfile -t CANDIDATES < <(printf '%s\n' "${CANDIDATES[@]}" | sort -u)
# shellcheck disable=SC2053
is_excluded() { local p="./$1"; for pat in "${EXCLUDE_PATTERNS[@]}"; do [[ "$p" == $pat ]] && return 0; done; return 1; }
FILES=(); for p in "${CANDIDATES[@]}"; do is_excluded "$p" || FILES+=("$p"); done

TOTAL_FILES="${#FILES[@]}"
if (( TOTAL_FILES == 0 )); then
  echo "[ERR] No files matched include/exclude rules."
  echo "Include roots:"; printf '  - %s\n' "${DIR_INCLUDES[@]}"
  echo "Excludes:";     printf '  - %s\n' "${EXCLUDE_PATTERNS[@]}"
  $TRACKED_ONLY && echo "Note: --tracked-only filters to git-tracked files."
  exit 2
fi

log INFO "Files selected: $TOTAL_FILES"
$DRY_RUN && { log INFO "[DRY-RUN] Nothing written."; exit 0; }

# ===== Staging (repro-safe) =====
TMPROOT="$(mktemp -d -t prismatic_pack.XXXXXX)"; STAGE="$TMPROOT/stage"; META="$TMPROOT/meta"
mkdir -p "$STAGE" "$META"

# Manifests
MANIFEST_TXT="$META/BATTLE_MANIFEST.txt"; MANIFEST_JSON="$META/BATTLE_MANIFEST.json"
cat >"$MANIFEST_TXT" <<EOF
Prismatic Battle Pack Manifest
==============================
Project     : ${TITLE}
Timestamp   : ${STAMP} (UTC)
Git Branch  : ${GIT_BRANCH}
Git Commit  : ${GIT_HASH}
Format      : ${FORMAT}
With data   : ${WITH_DATA}
With logs   : ${WITH_LOGS}
With SBOM   : ${WITH_SBOM}
With GIT    : ${WITH_GIT}
Determinism : staged normalization (no source mutation)
Tracked-only: ${TRACKED_ONLY}
Files total : ${TOTAL_FILES}
EOF
printf '{\n  "project":"%s",\n  "timestamp":"%s",\n  "git_branch":"%s",\n  "git_commit":"%s",\n  "format":"%s",\n  "with_data":%s,\n  "with_logs":%s,\n  "with_sbom":%s,\n  "with_git":%s,\n  "tracked_only":%s,\n  "files_total":%s\n}\n' \
  "$TITLE" "$STAMP" "$GIT_BRANCH" "$GIT_HASH" "$FORMAT" "$WITH_DATA" "$WITH_LOGS" "$WITH_SBOM" "$WITH_GIT" "$TRACKED_ONLY" "$TOTAL_FILES" \
  > "$MANIFEST_JSON"

if $WITH_GIT; then
  GIT_META="$META/GIT_META.txt"
  { echo "# GIT META"; echo "branch: $GIT_BRANCH"; echo "commit: $GIT_HASH"; echo "remote:"; git remote -v 2>/dev/null || true;
    echo; echo "status --porcelain:"; git status --porcelain 2>/dev/null || true; } > "$GIT_META"
fi

LISTFILE="$TMPROOT/files.list"; printf '%s\n' "${FILES[@]}" > "$LISTFILE"

# Staging copy with timeout + fallback
stage_copy_rsync() {
  local src="./" dst="$STAGE/"
  local from="$TMPROOT/rsync.from"; awk '{print "./"$0}' "$LISTFILE" > "$from"
  log INFO "Staging via rsync (${TOTAL_FILES} files)"
  heartbeat_start "staging(rsync)"
  timeout_cmd "$STAGE_TIMEOUT" rsync -a --files-from="$from" "$src" "$dst"
  local rc=$?; heartbeat_stop; return $rc
}
stage_copy_slow() {
  log INFO "Staging via cp (${TOTAL_FILES} files)${COPY_PAR:+ with -P $COPY_PAR}"
  heartbeat_start "staging(cp)"
  if (( COPY_PAR > 0 )) && command -v xargs >/dev/null 2>&1; then
    # parallel copy; careful with spaces
    <"$LISTFILE" sed 's/.*/"&"/' | xargs -I{} -P "$COPY_PAR" sh -c '
      f=$1; d="$2/$(dirname "$f")"; mkdir -p "$d"; cp -p "$f" "$2/$f"
    ' _ {} "$STAGE"
  else
    while IFS= read -r f; do mkdir -p "$STAGE/$(dirname "$f")"; cp -p "$f" "$STAGE/$f"; done < "$LISTFILE"
  fi
  heartbeat_stop
}

if [[ -z "${PACK_NO_RSYNC:-}" ]] && command -v rsync >/dev/null 2>&1; then
  if ! stage_copy_rsync; then
    log WARN "rsync path failed or timed out; falling back to slow copy"
    stage_copy_slow
  fi
else
  stage_copy_slow
fi

# Normalize metadata in stage
log INFO "Normalizing timestamps/permissions in stage"
heartbeat_start "normalize"
REF_TS="197001010000.00"
while IFS= read -r -d '' f; do
  touch -h -t "$REF_TS" "$f" 2>/dev/null || true
  if [[ -x "$f" ]]; then chmod 755 "$f"; else chmod 644 "$f"; fi
done < <(find "$STAGE" -type f -print0)
heartbeat_stop

mkdir -p "$STAGE/.prismatic-meta"
cp "$MANIFEST_TXT" "$MANIFEST_JSON" "$STAGE/.prismatic-meta/"
if $WITH_GIT; then cp "$GIT_META" "$STAGE/.prismatic-meta/"; fi

# SBOM
if $WITH_SBOM; then
  SBOM_TXT="$META/SBOM.txt"; SBOM_JSON="$META/SBOM.json"; SBOM_SPDX="$META/SBOM.spdx.json"
  log INFO "Generating SBOM snapshot"
  {
    echo "# SBOM snapshot @ $STAMP"
    echo "## Umbrella apps detected:"; find apps -maxdepth 2 -name mix.exs -print 2>/dev/null | sed 's/^/- /'
    echo; echo "## Elixir deps (mix deps.tree)"
    if command -v mix >/dev/null 2>&1; then MIX_ENV=prod mix deps.tree || echo "(mix deps.tree failed)"; else echo "(mix not available)"; fi
    echo; echo "## Lockfiles"; find . -maxdepth 4 -name mix.lock -o -name package-lock.json -o -name yarn.lock -o -name pnpm-lock.yaml 2>/dev/null
  } > "$SBOM_TXT"
  { printf '{\n  "timestamp":"%s",\n  "git_branch":"%s",\n  "git_commit":"%s",\n  "apps":[\n' "$STAMP" "$GIT_BRANCH" "$GIT_HASH"
    i=0; while IFS= read -r app; do [[ $i -gt 0 ]] && printf ',\n'; printf '    {"path":"%s"}' "$app"; ((i++));
    done < <(find apps -maxdepth 2 -name mix.exs -print 2>/dev/null | sort); printf '\n  ]\n}\n'; } > "$SBOM_JSON"
  if command -v syft >/dev/null 2>&1; then
    log INFO "syft detected, producing SPDX JSON (timeout ${SYFT_TIMEOUT}s)"
    heartbeat_start "syft"
    if ! timeout_cmd "$SYFT_TIMEOUT" syft -q "dir:$STAGE" -o "spdx-json=$SBOM_SPDX"; then
      log WARN "syft exceeded ${SYFT_TIMEOUT}s or failed; continuing"
    fi
    heartbeat_stop
    [[ -s "$SBOM_SPDX" ]] && cp "$SBOM_SPDX" "$STAGE/.prismatic-meta/"
  fi
  cp "$SBOM_TXT" "$SBOM_JSON" "$STAGE/.prismatic-meta/"
fi

# ===== Bundle =====
ARCHIVE_RAW_ZIP="${ARCHIVE_DIR}/${ARCHIVE_BASENAME}.zip"
ARCHIVE_RAW_TGZ="${ARCHIVE_DIR}/${ARCHIVE_BASENAME}.tar.gz"
ARCHIVE_RAW_TZST="${ARCHIVE_DIR}/${ARCHIVE_BASENAME}.tar.zst"
ARCHIVE_RAW=""

case "$FORMAT" in
  zip)
    command -v zip >/dev/null || die "zip required"
    ARCHIVE_RAW="$ARCHIVE_RAW_ZIP"; rm -f "$ARCHIVE_RAW" 2>/dev/null || true
    log INFO "Creating ZIP (deterministic -X)"
    heartbeat_start "zip"
    ( cd "$STAGE" && TZ=UTC zip -q -X -r "$ARCHIVE_RAW" . )
    heartbeat_stop
    ;;
  tar.gz|tgz)
    command -v tar >/dev/null || die "tar required"
    ARCHIVE_RAW="$ARCHIVE_RAW_TGZ"; rm -f "$ARCHIVE_RAW" 2>/dev/null || true
    if tar --version 2>/dev/null | grep -qi 'gnu'; then
      log INFO "Creating TAR.GZ (gnu tar --sort=name --mtime=1970-01-01)"
      heartbeat_start "tar.gz"
      # Show checkpoints every ~5000 entries if available
      ( cd "$STAGE" && GZIP="-${GZIP_LEVEL}" tar --mtime="1970-01-01" --sort=name --owner=0 --group=0 --numeric-owner \
          --checkpoint=5000 --checkpoint-action=echo="[$(ts)] INFO  tar.gz … %u files packed" \
          -czf "$ARCHIVE_RAW" . )
      heartbeat_stop
    else
      log INFO "Creating TAR.GZ (bsd tar)"
      heartbeat_start "tar.gz"
      if command -v pv >/dev/null 2>&1 && [[ "${PACK_PV:-}" == "1" ]]; then
        total=$( (cd "$STAGE" && du -sk . | awk '{print $1*1024}') )
        ( cd "$STAGE" && tar -cf - . | pv -s "$total" | gzip -"${GZIP_LEVEL}" > "$ARCHIVE_RAW" )
      else
        ( cd "$STAGE" && GZIP="-${GZIP_LEVEL}" tar -czf "$ARCHIVE_RAW" . )
      fi
      heartbeat_stop
    fi
    ;;
  tar.zst|tzst)
    command -v tar >/dev/null || die "tar required"
    command -v zstd >/dev/null || die "zstd required for tar.zst"
    ARCHIVE_RAW="$ARCHIVE_RAW_TZST"; rm -f "$ARCHIVE_RAW" 2>/dev/null || true
    if tar --version 2>/dev/null | grep -qi 'gnu'; then
      log INFO "Creating TAR.ZST (gnu tar | zstd -19)"
      heartbeat_start "tar.zst"
      ( cd "$STAGE" && tar --mtime="1970-01-01" --sort=name --owner=0 --group=0 --numeric-owner -cf - . | zstd -q -19 -o "$ARCHIVE_RAW" )
      heartbeat_stop
    else
      log INFO "Creating TAR.ZST (bsd tar | zstd -19)"
      heartbeat_start "tar.zst"
      ( cd "$STAGE" && tar -cf - . | zstd -q -19 -o "$ARCHIVE_RAW" )
      heartbeat_stop
    fi
    ;;
  *) die "Unknown format: $FORMAT" ;;
esac
[[ -f "$ARCHIVE_RAW" ]] || die "Archive not created."

# ===== Encryption =====
ARCHIVE_FINAL="$ARCHIVE_RAW"
if [[ "$ENCRYPT_TOOL" != "none" ]]; then
  case "$ENCRYPT_TOOL" in
    age)
      command -v age >/dev/null || die "age required"
      [[ -n "$ENCRYPT_RECIPIENT" ]] || die "Provide recipient public key for age"
      ARCHIVE_FINAL="${ARCHIVE_RAW}.age"
      log INFO "Encrypting with age"
      heartbeat_start "encrypt(age)"; age -q -r "$ENCRYPT_RECIPIENT" -o "$ARCHIVE_FINAL" "$ARCHIVE_RAW"; heartbeat_stop
      rm -f "$ARCHIVE_RAW"
      ;;
    openssl)
      command -v openssl >/dev/null || die "openssl required"
      : "${BATTLE_PACK_PASSWORD:?Set BATTLE_PACK_PASSWORD for openssl encryption}"
      ARCHIVE_FINAL="${ARCHIVE_RAW}.enc"
      log INFO "Encrypting with OpenSSL AES-256 (PBKDF2)"
      heartbeat_start "encrypt(ssl)"; openssl enc -aes-256-cbc -md sha256 -pbkdf2 -salt \
        -pass env:BATTLE_PACK_PASSWORD -in "$ARCHIVE_RAW" -out "$ARCHIVE_FINAL"; heartbeat_stop
      rm -f "$ARCHIVE_RAW"
      ;;
    *) die "Unsupported --encrypt tool: $ENCRYPT_TOOL" ;;
  esac
fi

# ===== Signature =====
SIG_FILES=()
case "$SIGN_TOOL" in
  openssl)
    [[ -n "$OPENSSL_SIGN_KEY" && -f "$OPENSSL_SIGN_KEY" ]] || die "--sign openssl requires PEM key"
    DIGEST="$(sha256_file "$ARCHIVE_FINAL")"; echo -n "$DIGEST" > "$ARCHIVE_FINAL.sha256"
    openssl dgst -sha256 -sign "$OPENSSL_SIGN_KEY" -out "$ARCHIVE_FINAL.sig" "$ARCHIVE_FINAL"
    SIG_FILES+=("$ARCHIVE_FINAL.sha256" "$ARCHIVE_FINAL.sig"); log INFO "Signed (openssl)"
    ;;
  minisign)
    command -v minisign >/dev/null || die "minisign not installed"
    [[ -n "$MINISIGN_KEY" ]] || die "--sign minisign requires <key>"
    minisign -S -s "$MINISIGN_KEY" -m "$ARCHIVE_FINAL" -x "$ARCHIVE_FINAL.minisig" -q
    SIG_FILES+=("$ARCHIVE_FINAL.minisig"); log INFO "Signed (minisign)"
    ;;
  none) ;;
  *) die "Unsupported --sign tool: $SIGN_TOOL" ;;
esac

# ===== Split =====
SPLIT_OUTPUT=()
if (( SPLIT_MB > 0 )); then
  command -v split >/dev/null || die "split required"
  base="${ARCHIVE_FINAL##*/}" ; dir="${ARCHIVE_FINAL%/*}" ; prefix="${dir}/${base}."
  log INFO "Splitting into ${SPLIT_MB}MB chunks"
  heartbeat_start "split"; split -b "${SPLIT_MB}m" -d -a 3 "$ARCHIVE_FINAL" "$prefix"; heartbeat_stop
  rm -f "$ARCHIVE_FINAL"; mapfile -t SPLIT_OUTPUT < <(ls -1 "${prefix}"*); ARCHIVE_FINAL="${SPLIT_OUTPUT[0]}"
fi

# ===== Artifact index =====
ARTIFACT_INDEX="${ARCHIVE_DIR}/${ARCHIVE_BASENAME}.artifact-index.json"
{
  printf '{\n  "project":"%s",\n  "timestamp":"%s",\n  "git_branch":"%s",\n  "git_commit":"%s",\n  "format":"%s",\n' \
    "$TITLE" "$STAMP" "$GIT_BRANCH" "$GIT_HASH" "$FORMAT"
  if (( SPLIT_MB > 0 )); then
    printf '  "chunks":[\n'
    for i in "${!SPLIT_OUTPUT[@]}"; do f="${SPLIT_OUTPUT[$i]}"; [[ $i -gt 0 ]] && printf ',\n'
      printf '    {"path":"%s","sha256":"%s","size":%s}' "$f" "$(sha256_file "$f")" "$(stat -f%z "$f" 2>/dev/null || stat -c%s "$f")"
    done
    printf '\n  ],\n'
  else
    printf '  "file":{"path":"%s","sha256":"%s","size":%s},\n' "$ARCHIVE_FINAL" "$(sha256_file "$ARCHIVE_FINAL")" "$(stat -f%z "$ARCHIVE_FINAL" 2>/dev/null || stat -c%s "$ARCHIVE_FINAL")"
  fi
  printf '  "signature_files":[\n'
  for i in "${!SIG_FILES[@]}"; do f="${SIG_FILES[$i]}"; [[ $i -gt 0 ]] && printf ',\n'
    printf '    {"path":"%s","sha256":"%s"}' "$f" "$(sha256_file "$f")"
  done
  printf '\n  ],\n  "files_declared_total":%s\n}\n' "$TOTAL_FILES"
} > "$ARTIFACT_INDEX"

# ===== Footer =====
log INFO "Artifacts:"
if (( SPLIT_MB > 0 )); then
  for part in "${SPLIT_OUTPUT[@]}"; do sz="$(stat -f%z "$part" 2>/dev/null || stat -c%s "$part")"
    echo "  - $part  |  $(human_size "$sz")  |  SHA256=$(sha256_file "$part")"
  done
else
  SIZE_BYTES="$(stat -f%z "$ARCHIVE_FINAL" 2>/dev/null || stat -c%s "$ARCHIVE_FINAL")"
  echo "  - $ARCHIVE_FINAL  |  $(human_size "$SIZE_BYTES")  |  SHA256=$(sha256_file "$ARCHIVE_FINAL")"
fi
for s in "${SIG_FILES[@]}"; do echo "  - $s  |  SHA256=$(sha256_file "$s")"; done
echo "  - $ARTIFACT_INDEX"

# Self-verify counts (best-effort)
decl="$TOTAL_FILES"; actual=0
case "$FORMAT" in
  zip) actual="$(unzip -l "${ARCHIVE_DIR}/${ARCHIVE_BASENAME}".*.zip 2>/dev/null | awk 'END {print $2+0}')" || true ;;
  tar.gz|tgz) actual="$(tar -tzf "${ARCHIVE_DIR}/${ARCHIVE_BASENAME}".*.tar.gz 2>/dev/null | wc -l | awk '{print $1}')" || true ;;
  tar.zst|tzst) actual="$(zstd -dc "${ARCHIVE_DIR}/${ARCHIVE_BASENAME}".*.tar.zst 2>/dev/null | tar -tv 2>/dev/null | wc -l | awk '{print $1}')" || true ;;
esac
[[ -n "$actual" && "$actual" -gt 0 ]] && log INFO "Declared files: $decl  |  Archive entries: $actual (includes meta)"

# Cleanup
if $KEEP_STAGE || [[ -n "${BP_KEEP_STAGE:-}" ]]; then
  log WARN "Keeping stage at: $STAGE"
  trap 'rm -rf "$TMPROOT/meta" || true' EXIT
else
  trap 'rm -rf "$TMPROOT"' EXIT
fi
log INFO "Done. Ship it."

