#!/usr/bin/env bash
set -euo pipefail
# gitpack.sh — rock-solid project packer (full source, configs, tests, scripts)
# Location: <project_root>/scripts/gitpack.sh
# Runs from ANY directory; all paths resolved relative to this script.

set -Eeuo pipefail

# ---------- Colors ----------
if [ -t 1 ]; then
  BOLD=$'\e[1m'; DIM=$'\e[2m'; GRN=$'\e[32m'; YLW=$'\e[33m'; RED=$'\e[31m'; BLU=$'\e[34m'; RST=$'\e[0m'
else
  BOLD=""; DIM=""; GRN=""; YLW=""; RED=""; BLU=""; RST=""
fi
log()  { printf "%b%s%b\n" "$BLU" "$*" "$RST"; }
ok()   { printf "%b%s%b\n" "$GRN" "$*" "$RST"; }
warn() { printf "%b%s%b\n" "$YLW" "$*" "$RST" >&2; }
err()  { printf "%b%s%b\n" "$RED" "$*" "$RST" >&2; }

# ---------- Resolve script / project root (Bash & Zsh safe) ----------
_resolve_script_dir() {
  if [ "${BASH_SOURCE-}" != "" ]; then
    cd "$(dirname "${BASH_SOURCE[0]}")" && pwd; return
  fi
  if [ -n "${ZSH_VERSION-}" ]; then
    # shellcheck disable=SC2296
    local src=${(%):-%N}; [ -z "$src" ] && src=${(%):-%x}
    cd "$(dirname "$src")" && pwd; return
  fi
  cd "$(dirname "$0")" && pwd
}
SCRIPT_DIR="$(_resolve_script_dir)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${ROOT_DIR}/tmp/gitpack"

# ---------- Defaults ----------
PROFILE="full"                 # full | code | docs
NAME="prismatic"
ADD_GIT_REF=1
DRY_RUN=0
QUIET=0
LIST_ONLY=0
RUN_EXTRACT_TEST=1
WITH_PRIV_STATIC=0             # opt-in
WITH_ASSETS=0                  # opt-in (still excludes node_modules)
MAX_FILE_MB=0                  # 0 = unlimited

usage() {
  cat <<'HLP' >&2
Usage: ./scripts/gitpack.sh [options]

Profiles:
  --profile full     (default) apps, lib, config, test(s), scripts, rel, priv (sans heavy), key root files
  --profile code     apps, lib, config, test(s), scripts  (no priv/rel/docs)
  --profile docs     root *.md, docs/**/*.md, apps/*/README*.md, apps/*/lib/**/*.md

Options:
  -n, --name <base>      Archive base name (default: prismatic)
      --with-priv-static Include priv/static (off by default)
      --with-assets      Include apps/*/assets (excluding node_modules)
      --max-file-size MB Skip files larger than MB (0=unlimited)
      --no-git           Do not append current git short ref
      --no-extract-test  Skip extraction test (keeps listing check)
      --list             Only list what would be archived
      --dry-run          Show plan, do not write files
  -q,  --quiet           Minimal logging
  -h,  --help            This help

Exit codes:
  0 ok | 1 nothing-to-archive | 2 listing≠manifest | 3 extraction count mismatch | 4 tooling missing
HLP
  exit 0
}

# ---------- Args ----------
while [ $# -gt 0 ]; do
  case "$1" in
    --profile)           PROFILE="${2:-}"; shift 2 ;;
    -n|--name)           NAME="${2:-}"; shift 2 ;;
    --with-priv-static)  WITH_PRIV_STATIC=1; shift ;;
    --with-assets)       WITH_ASSETS=1; shift ;;
    --max-file-size)     MAX_FILE_MB="${2:-0}"; shift 2 ;;
    --no-git)            ADD_GIT_REF=0; shift ;;
    --no-extract-test)   RUN_EXTRACT_TEST=0; shift ;;
    --list)              LIST_ONLY=1; shift ;;
    --dry-run)           DRY_RUN=1; shift ;;
    -q|--quiet)          QUIET=1; shift ;;
    -h|--help)           usage ;;
    --)                  shift; break ;;
    *)                   err "Unknown option: $1"; usage ;;
  esac
done

# ---------- Tooling checks ----------
need(){ command -v "$1" >/dev/null 2>&1 || { err "Missing tool: $1"; exit 4; }; }
need find; need sort; need awk; need sed
# tar/zip checked later

# ---------- Git ref ----------
GITREF=""
if [ $ADD_GIT_REF -eq 1 ] && command -v git >/dev/null 2>&1; then
  if git -C "$ROOT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    ref="$(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null || true)"
    [ -n "$ref" ] && GITREF="-$ref"
  fi
fi

# ---------- Naming ----------
TS="$(date +"%Y%m%d-%H%M%S")"
BASE="${NAME}-${PROFILE}-${TS}${GITREF}"
ARCHIVE="${OUT_DIR}/${BASE}.tar.gz"
SHA="${ARCHIVE}.sha256"
MANIFEST="${OUT_DIR}/${BASE}.manifest"
SUMMARY="${OUT_DIR}/${BASE}.SUMMARY.md"
SUMMARY_JSON="${OUT_DIR}/${BASE}.summary.json"

mkdir -p "$OUT_DIR"

# ---------- Helper: add file candidates that exist ----------
add_path_list() { # $1... rel paths/globs under ROOT_DIR
  for p in "$@"; do
    [ -e "$ROOT_DIR/$p" ] && echo "$p"
  done
}

# ---------- Build file list ----------
TMP="$(mktemp)"; trap 'rm -f "$TMP" "$TMP.clean" "$TMP.arch" 2>/dev/null || true' EXIT
cd "$ROOT_DIR"

case "$PROFILE" in
  full)
    # Core directories
    for d in apps lib config scripts rel; do
      [ -d "$d" ] && find "$d" -type f -print
    done
    # tests
    for d in test tests; do
      [ -d "$d" ] && find "$d" -type f -print
    done
    # priv (selective)
    if [ -d priv ]; then
      if [ $WITH_PRIV_STATIC -eq 1 ]; then
        find priv -type f -print
      else
        find priv -type f \
          -not -path "priv/static/*" \
          -not -path "priv/static" -print
      fi
    fi
    # assets (opt-in; never include node_modules)
    if [ $WITH_ASSETS -eq 1 ] && [ -d apps ]; then
      find apps -type f -path "*/assets/*" -print
    fi
    # root files
    add_path_list \
      mix.exs mix.lock rebar.config rebar.lock \
      .tool-versions .formatter.exs .credo.exs dialyzer.* .dialyzer* \
      .gitlab-ci.yml .editorconfig Makefile Dockerfile Dockerfile.* docker-compose* \
      .env .env.* README.md LICENSE.md LICENSE >>"$TMP"
    ;;
  code)
    for d in apps lib config scripts; do
      [ -d "$d" ] && find "$d" -type f -print
    done
    for d in test tests; do
      [ -d "$d" ] && find "$d" -type f -print
    done
    add_path_list mix.exs mix.lock .formatter.exs .credo.exs .tool-versions .editorconfig >>"$TMP"
    ;;
  docs)
    find . -maxdepth 1 -type f -name "*.md" -print
    find docs -type f -name "*.md" -print 2>/dev/null || true
    find apps -mindepth 2 -maxdepth 2 -type f -iname "README*.md" -print 2>/dev/null || true
    find apps -type f -path "*/lib/*" -name "*.md" -print 2>/dev/null || true
    ;;
  *) err "Unknown profile: $PROFILE"; exit 2 ;;
esac >>"$TMP" || true

# ---------- Sanitize: dedupe + exclude junk ----------
sort -u "$TMP" -o "$TMP"

# Belt-and-suspenders excludes
grep -Ev '^(\.git/|_build/|deps/|node_modules/|\.elixir_ls/|coverage/|tmp/|tmp$|dist/|build/|priv/static/|apps/[^/]+/assets/node_modules/)' "$TMP" > "$TMP.clean" || true
mv "$TMP.clean" "$TMP"

# Enforce size limit if set
if [ "$MAX_FILE_MB" -gt 0 ]; then
  BYTES=$((MAX_FILE_MB * 1024 * 1024))
  awk -v limit="$BYTES" -v root="$ROOT_DIR" '{
    path = root "/" $0;
    cmd = "stat -c%s \"" path "\" 2>/dev/null || stat -f%z \"" path "\" 2>/dev/null";
    cmd | getline s; close(cmd);
    if ((s+0) <= limit) print $0;
  }' "$TMP" > "$TMP.clean" || true
  mv "$TMP.clean" "$TMP"
fi

COUNT="$(wc -l < "$TMP" | tr -d ' ')"
[ "$COUNT" -eq 0 ] && { err "Nothing to archive after filters."; exit 1; }

# Quick listing only
if [ $LIST_ONLY -eq 1 ]; then
  cat "$TMP"
  exit 0
fi

# ---------- Plan ----------
if [ $QUIET -ne 1 ]; then
  log "📦 ${BOLD}GitPack ($PROFILE)${RST}"
  echo "  Root      : $ROOT_DIR"
  echo "  Output    : $OUT_DIR"
  echo "  Archive   : $ARCHIVE"
  echo "  Git ref   : ${GITREF#-}"
  echo "  Files     : $COUNT"
  [ $WITH_PRIV_STATIC -eq 1 ] && echo "  + priv/static INCLUDED"
  [ $WITH_ASSETS -eq 1 ] && echo "  + apps/*/assets INCLUDED (no node_modules)"
  [ "$MAX_FILE_MB" -gt 0 ] && echo "  * max file size: ${MAX_FILE_MB} MB"
  echo "---- first 80 paths ----"; sed -n '1,80p' "$TMP"; [ "$COUNT" -gt 80 ] && echo "… (truncated)"; echo "-------------------------"
fi

[ $DRY_RUN -eq 1 ] && { warn "Dry run — no archive created."; exit 0; }

# ---------- Build artifacts ----------
cp "$TMP" "$MANIFEST"

EXCLUDES_TAR=(--exclude=".git" --exclude="_build" --exclude="deps" --exclude="node_modules" --exclude=".elixir_ls" --exclude="coverage" --exclude="tmp/gitpack" --exclude="dist" --exclude="build" --exclude="apps/*/assets/node_modules")
build_tar(){ tar -czf "$ARCHIVE" "${EXCLUDES_TAR[@]}" -T "$MANIFEST"; }
build_zip(){ <"$MANIFEST" xargs zip -q -r "${ARCHIVE%.gz}.zip" -x ".git/*" "_build/*" "deps/*" "node_modules/*" ".elixir_ls/*" "coverage/*" "tmp/gitpack/*" "dist/*" "build/*" "apps/*/assets/node_modules/*"; }

FMT="tar.gz"
if command -v tar >/dev/null 2>&1; then
  [ $QUIET -ne 1 ] && log "🧰 Building tar.gz…"
  build_tar
elif command -v zip >/dev/null 2>&1; then
  [ $QUIET -ne 1 ] && log "🧰 tar not found; building zip…"
  build_zip
  ARCHIVE="${ARCHIVE%.gz}.zip"; SHA="${ARCHIVE}.sha256"; FMT="zip"
else
  err "Neither tar nor zip available."; exit 4
fi

# ---------- Checksum ----------
if command -v shasum >/dev/null 2>&1; then
  shasum -a 256 "$ARCHIVE" > "$SHA"
elif command -v sha256sum >/dev/null 2>&1; then
  sha256sum "$ARCHIVE" > "$SHA"
else
  warn "No sha256 tool found; skipping checksum."
fi

# ---------- Self-test: listing vs manifest ----------
list_tar(){ tar -tzf "$1"; }
list_zip(){ unzip -Z1 "$1"; }

[ $QUIET -ne 1 ] && log "🧪 Self-test: listing vs manifest…"
if [ "$FMT" = "tar.gz" ]; then
  list_tar "$ARCHIVE" | sort -u > "$TMP.arch"
else
  list_zip "$ARCHIVE" | sort -u > "$TMP.arch"
fi
sed -i.bak 's#^\./##' "$TMP.arch" 2>/dev/null || true
sed -i.bak 's#^\./##' "$MANIFEST"  2>/dev/null || true

if ! diff -u "$MANIFEST" "$TMP.arch" >/dev/null; then
  err "Archive content differs from manifest."
  [ $QUIET -ne 1 ] && diff -u "$MANIFEST" "$TMP.arch" || true
  exit 2
fi
[ $QUIET -ne 1 ] && ok "Listing test passed."

# ---------- Optional extraction self-test ----------
if [ $RUN_EXTRACT_TEST -eq 1 ]; then
  [ $QUIET -ne 1 ] && log "🧪 Self-test: extraction…"
  TMPDIR="$(mktemp -d)"; trap 'rm -rf "$TMPDIR" 2>/dev/null || true' EXIT
  if [ "$FMT" = "tar.gz" ]; then
    tar -xzf "$ARCHIVE" -C "$TMPDIR"
  else
    unzip -qq "$ARCHIVE" -d "$TMPDIR" >/dev/null
  fi
  c1="$(wc -l < "$MANIFEST" | tr -d ' ')"
  c2="$(
    (cd "$TMPDIR" && find . -type f -print | sed 's#^\./##' | sort -u | wc -l) \
      | tr -d ' '
  )"
  if [ "$c1" -ne "$c2" ]; then
    err "Extraction mismatch: manifest=$c1 extracted=$c2"
    exit 3
  fi
  [ $QUIET -ne 1 ] && ok "Extraction test passed."
fi

# ---------- Summaries (JSON + Markdown) ----------
SZ="$(stat -c%s "$ARCHIVE" 2>/dev/null || stat -f%z "$ARCHIVE" 2>/dev/null || echo 0)"
head10="$(head -n 10 "$MANIFEST" | sed ':a;N;$!ba;s/\n/\\n/g')"

cat > "$SUMMARY_JSON" <<JSON
{"name":"$BASE","format":"$FMT","archive_path":"$ARCHIVE","checksum_path":"$SHA","manifest_path":"$MANIFEST","files_count":$COUNT,"size_bytes":$SZ,"gitref":"${GITREF#-}","profile":"$PROFILE","with_priv_static":$WITH_PRIV_STATIC,"with_assets":$WITH_ASSETS,"generated_at":"$TS","preview_first_10":"$head10"}
JSON

cat > "$SUMMARY" <<MD
# GitPack Summary

- **Name:** \`$BASE\`
- **Profile:** \`$PROFILE\`
- **Format:** \`$FMT\`
- **Files:** \`$COUNT\`
- **Size:** \`$SZ bytes\`
- **Git ref:** \`${GITREF#-}\`
- **Generated at:** \`$TS\`

**Paths**
- Archive: \`$ARCHIVE\`
- Checksum: \`$SHA\`
- Manifest: \`$MANIFEST\`

**Preview (first 10):**
\`\`\`
$(head -n 10 "$MANIFEST")
\`\`\`
MD

[ $QUIET -ne 1 ] && {
  ok "Archive: $ARCHIVE"
  [ -f "$SHA" ] && log "🔐 Checksum: $SHA"
  log "🧾 Manifest: $MANIFEST"
  log "📄 Summary:  $SUMMARY"
  log "📄 JSON:     $SUMMARY_JSON"
}
exit 0
