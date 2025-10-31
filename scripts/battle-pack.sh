#!/usr/bin/env bash
# Prismatic Battle Pack — robust, portable archiver (macOS/Linux)
set -Eeuo pipefail
IFS=$'\n\t'; LC_ALL=C

# ───────── Defaults
PROJECT_NAME_DEFAULT="prismatic-platform"
OUTDIR_DEFAULT="archives"
FORMAT_DEFAULT="zip"   # zip | tar.gz
WITH_DATA=false
WITH_LOGS=false
GIT_CHECK=true
DRY_RUN=false
CUSTOM_NAME=""
VERIFY_PATH=""
DEBUG=false

# ───────── CLI
usage() {
  cat <<'EOF'
Prismatic Battle Pack
Create a reproducible, versioned archive with a manifest and SHA256 checksum.

Usage:
  battle-pack.sh [options]

Options:
  --name <str>        Custom project name prefix (default: prismatic-platform)
  --outdir <path>     Output directory (default: archives)
  --format <f>        zip | tar.gz (default: zip)
  --with-data         Include ./data/
  --with-logs         Include logs under apps/*/logs and prismatic_web/logs
  --no-git-check      Do not require a clean git working tree
  --dry-run           Show what would be archived; do not create files
  --verify <archive>  Verify integrity & list of an existing archive
  --debug             Print detailed progress
  -h | --help         Show help
EOF
}

OUTDIR="$OUTDIR_DEFAULT"; FORMAT="$FORMAT_DEFAULT"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) CUSTOM_NAME="${2:?}"; shift 2 ;;
    --outdir) OUTDIR="${2:?}"; shift 2 ;;
    --format) FORMAT="${2:?}"; shift 2 ;;
    --with-data) WITH_DATA=true; shift ;;
    --with-logs) WITH_LOGS=true; shift ;;
    --no-git-check) GIT_CHECK=false; shift ;;
    --dry-run) DRY_RUN=true; shift ;;
    --verify) VERIFY_PATH="${2:?}"; shift 2 ;;
    --debug) DEBUG=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[ERR] Unknown argument: $1"; usage; exit 2 ;;
  esac
done

# ───────── Helpers
now_iso() { date -u +"%Y%m%dT%H%M%SZ"; }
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

hr() { printf '%s\n' "===================================================================================================================="; }

# ───────── Verify mode
if [[ -n "$VERIFY_PATH" ]]; then
  [[ -f "$VERIFY_PATH" ]] || { echo "[ERR] Archive not found: $VERIFY_PATH"; exit 1; }
  echo "[INFO] Verifying: $VERIFY_PATH"
  if [[ "$VERIFY_PATH" == *.zip ]]; then
    command -v unzip >/dev/null || { echo "[ERR] unzip required"; exit 1; }
    unzip -t "$VERIFY_PATH" >/dev/null && echo "[OK] ZIP integrity OK."
    echo "[INFO] Listing (top 50):"; unzip -l "$VERIFY_PATH" | sed -n '1,55p'
  else
    command -v tar >/dev/null || { echo "[ERR] tar required"; exit 1; }
    tar -tzf "$VERIFY_PATH" >/dev/null && echo "[OK] TAR.GZ integrity OK."
    echo "[INFO] Listing (top 50):"; tar -tzf "$VERIFY_PATH" | head -n 50
  fi
  if command -v shasum >/dev/null 2>&1; then
    echo "[INFO] SHA256: $(shasum -a 256 "$VERIFY_PATH" | awk '{print $1}')"
  elif command -v sha256sum >/dev/null 2>&1; then
    echo "[INFO] SHA256: $(sha256sum "$VERIFY_PATH" | awk '{print $1}')"
  fi
  exit 0
fi

# ───────── Header
TITLE="${CUSTOM_NAME:-$PROJECT_NAME_DEFAULT}"
STAMP="$(now_iso)"; GIT_HASH="$(git_short)"; GIT_BRANCH="$(git_branch)"
ARCHIVE_DIR="$OUTDIR"
ARCHIVE_BASENAME="${TITLE}-${STAMP}-${GIT_HASH}"
ARCHIVE_PATH_ZIP="${ARCHIVE_DIR}/${ARCHIVE_BASENAME}.zip"
ARCHIVE_PATH_TGZ="${ARCHIVE_DIR}/${ARCHIVE_BASENAME}.tar.gz"

hr
printf "  PRISMATIC BATTLE PACK  •  %s  •  branch: %s  •  commit: %s\n" "$STAMP" "$GIT_BRANCH" "$GIT_HASH"
hr

# ───────── Git hygiene
if $GIT_CHECK; then
  if git_dirty; then
    echo "[ERR] Git working tree is not clean. Commit/stash or use --no-git-check."
    exit 1
  fi
  echo "[OK] Git working tree is clean."
else
  echo "[WARN] Skipping git cleanliness check (--no-git-check)."
fi

# ───────── Include / exclude model (arrays)
DIR_INCLUDES=(
  "./config" "./lib" "./priv" "./scripts" "./apps" "./docs" "./examples" "./escript" "./deploy"
)
FILE_GLOBS=(
  "./AGENTS.md" "./CHANGELOG.md" "./LICENSE"* "./README"* "./justfile"
  "./Dockerfile"* "./docker-compose"*.yml "./deploy.sh"
  "./flowbite_landing_components.ex" "./fix_"*.sh "./fix_"*.py
)
$WITH_DATA && DIR_INCLUDES+=("./data")
$WITH_LOGS && DIR_INCLUDES+=("./apps"/*/logs "./apps/prismatic_web/logs")

# Patterns to exclude (shell patterns, not regex)
EXCLUDE_PATTERNS=(
  "./.git/*" "./.git"
  "./_build/*" "./_build"
  "./deps/*" "./deps"
  "./node_modules/*" "./node_modules"
  "./tmp/*" "./tmp"
  "./apps/"*"/tmp/*" "./apps/"*"/tmp"
  "./apps/"*"/assets/node_modules/*" "./apps/"*"/assets/node_modules"
  "./*.dump" "./erl_crash.dump" "./*.beam"
  "./archives/*" "./archives"
  "./benchmarks/output/*"
  "./.DS_Store" "./*/.DS_Store"
)

$DEBUG && {
  echo "[DBG] DIR_INCLUDES: ${#DIR_INCLUDES[@]}"
  printf '       - %s\n' "${DIR_INCLUDES[@]}"
  echo "[DBG] FILE_GLOBS:   ${#FILE_GLOBS[@]}"
  printf '       - %s\n' "${FILE_GLOBS[@]}"
  echo "[DBG] EXCLUDES:     ${#EXCLUDE_PATTERNS[@]}"
  printf '       - %s\n' "${EXCLUDE_PATTERNS[@]}"
}

# ───────── Gather files (no eval; safe find + glob)
shopt -s nullglob dotglob globstar

declare -a CANDIDATES=()
# Collect from directories; each dir may be literal or globbed (e.g., ./apps/*/logs)
for root in "${DIR_INCLUDES[@]}"; do
  for expanded in $root; do
    [[ -e "$expanded" ]] || continue
    if [[ -d "$expanded" ]]; then
      while IFS= read -r -d '' f; do CANDIDATES+=("$f"); done < <(find "$expanded" -type f -print0)
    elif [[ -f "$expanded" ]]; then
      CANDIDATES+=("$expanded")
    fi
  done
done
# Collect file globs
for g in "${FILE_GLOBS[@]}"; do
  for f in $g; do [[ -f "$f" ]] && CANDIDATES+=("$f"); done
done

$DEBUG && echo "[DBG] Candidates before exclude: ${#CANDIDATES[@]}"

# Deduplicate early (by path string)
# macOS sort lacks -z reliably; paths with newlines are exotic; acceptable tradeoff.
mapfile -t CANDIDATES < <(printf '%s\n' "${CANDIDATES[@]}" | sort -u)

# Exclude by shell patterns
FILES=()
is_excluded() {
  local p="$1"
  for pat in "${EXCLUDE_PATTERNS[@]}"; do
    if [[ "$p" == $pat ]]; then return 0; fi
  done
  return 1
}
for p in "${CANDIDATES[@]}"; do
  # normalize leading ./ for consistency
  [[ "$p" != ./* ]] && p="./${p}"
  if ! is_excluded "$p"; then FILES+=("${p#./}"); fi
done

TOTAL_FILES="${#FILES[@]}"
if (( TOTAL_FILES == 0 )); then
  echo "[ERR] No files matched include/exclude rules. Adjust your selection."
  echo "Include roots:"; printf '  - %s\n' "${DIR_INCLUDES[@]}"
  echo "File globs:";   printf '  - %s\n' "${FILE_GLOBS[@]}"
  echo "Excludes:";     printf '  - %s\n' "${EXCLUDE_PATTERNS[@]}"
  exit 1
fi

echo "[OK] Files found: ${TOTAL_FILES}"
$DEBUG && { printf '  %s\n' "${FILES[@]:0:50}"; [[ $TOTAL_FILES -gt 50 ]] && echo "  …"; }

if $DRY_RUN; then
  echo "[DRY-RUN] Preview (first 50 shown):"
  printf '  %s\n' "${FILES[@]:0:50}"
  echo "[DRY-RUN] Nothing written."; exit 0
fi

# ───────── Prepare outdir & manifest
mkdir -p "$ARCHIVE_DIR"
MANIFEST="$(mktemp -t prismatic_manifest.XXXXXX)"
cat > "$MANIFEST" <<EOF
Prismatic Battle Pack Manifest
==============================
Project     : ${TITLE}
Timestamp   : ${STAMP} (UTC)
Git Branch  : ${GIT_BRANCH}
Git Commit  : ${GIT_HASH}
Format      : ${FORMAT}
With data   : ${WITH_DATA}
With logs   : ${WITH_LOGS}

Included directories:
$(printf '  - %s\n' "${DIR_INCLUDES[@]}")

Included file globs:
$(printf '  - %s\n' "${FILE_GLOBS[@]}")

Excluded patterns:
$(printf '  - %s\n' "${EXCLUDE_PATTERNS[@]}")

Files total : ${TOTAL_FILES}
EOF

# ───────── Create archive
echo "[INFO] Creating archive (${FORMAT})…"
ARCHIVE_PATH=""
case "$FORMAT" in
  zip)
    ARCHIVE_PATH="$ARCHIVE_PATH_ZIP"
    cp "$MANIFEST" "./BATTLE_MANIFEST.txt"
    [[ -f "$ARCHIVE_PATH" ]] && rm -f "$ARCHIVE_PATH"
    zip -q -X "$ARCHIVE_PATH" "BATTLE_MANIFEST.txt"
    rm -f "./BATTLE_MANIFEST.txt"
    printf '%s\n' "${FILES[@]}" | zip -q -X -@ "$ARCHIVE_PATH"
    ;;
  tar.gz|tgz)
    ARCHIVE_PATH="$ARCHIVE_PATH_TGZ"
    cp "$MANIFEST" "./BATTLE_MANIFEST.txt"
    tar -czf "$ARCHIVE_PATH" "BATTLE_MANIFEST.txt" $(printf ' %q' "${FILES[@]}")
    rm -f "./BATTLE_MANIFEST.txt"
    ;;
  *)
    rm -f "$MANIFEST"; echo "[ERR] Unknown format: $FORMAT"; exit 2 ;;
esac
rm -f "$MANIFEST"
[[ -f "$ARCHIVE_PATH" ]] || { echo "[ERR] Archive was not created."; exit 1; }

# ───────── Checksum & stats
CHECKSUM="$(sha256_file "$ARCHIVE_PATH")"
SIZE_BYTES="$(stat -f%z "$ARCHIVE_PATH" 2>/dev/null || stat -c%s "$ARCHIVE_PATH")"
SIZE_HUMAN="$(human_size "$SIZE_BYTES")"

# ───────── Footer
hr
printf "Output file : %s\n" "$ARCHIVE_PATH"
printf "Size        : %s (%s bytes)\n" "$SIZE_HUMAN" "$SIZE_BYTES"
printf "SHA256      : %s\n" "$CHECKSUM"
printf "Files       : %s\n" "$TOTAL_FILES"
hr
echo "Done. Safe to ship."

