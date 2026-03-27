#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

# Prevent macOS ._* resource fork files from polluting archives
export COPYFILE_DISABLE=1

###############################################################################
# pack-sources v5.1 - DX + CI wrapper
# - Discovers ./scripts/pack-sources*
# - Runs it with captured logs
# - Produces a snapshot folder:
#     archive + manifest + INTENT/FOCUS/AI_README + reports + instructions
# - Supports: --verbose, --ci, --json, --since, --prev-manifest, --outdir
###############################################################################

# ----------------------------- defaults --------------------------------------
OUTDIR=".pack"
NAME_TAG=""
INTENT_TEXT=""
FOCUS_LIST="apps/,lib/,scripts/"
SINCE_REF=""
PREV_MANIFEST=""
ALLOW_DIRTY="0"
NON_INTERACTIVE="0"
CI_MODE="0"
VERBOSE="0"
DEBUG="0"
JSON_OUT="0"
KEEP_ROOT_OUTPUTS="0"   # if packer drops files in repo root, we normally move them into snapshot
ARTIFACT_BUNDLE="1"      # create bundle tar.gz for CI artifact upload
ARTIFACT_FORMAT="tar.gz" # or zip if you want, but tar.gz is fine

# ----------------------------- logging ---------------------------------------
ts() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }
log() { printf "[%s] %s\n" "$(ts)" "$*"; }
info() { log "ℹ️  $*"; }
ok() { log "✅ $*"; }
warn() { log "⚠️  $*" >&2; }
err() { log "❌ $*" >&2; }

die() { err "$*"; exit 1; }

vlog() {
  if [[ "$VERBOSE" == "1" ]]; then
    log "🔎 $*"
  fi
}

have() { command -v "$1" >/dev/null 2>&1; }

# ----------------------------- usage -----------------------------------------
usage() {
  cat <<'EOF'
pack-sources v5.1 (DX + CI wrapper)

Usage:
  ./scripts/pack-sources-v5.sh [options]

Core options:
  --outdir DIR            Output directory (default: .pack)
  --name TAG              Optional label appended to snapshot id
  --intent TEXT           Intent (one-liner or multi-line; if not provided, template is used)
  --focus LIST            Comma-separated focus paths (default: apps/,lib/,scripts/)
  --since REF             Git ref for change summary (e.g. origin/main, HEAD~50)
  --prev-manifest PATH    Diff against previous manifest (optional)

Modes:
  --ci                    CI mode (non-interactive, deterministic, artifact bundle)
  --non-interactive       No prompts; use defaults
  --allow-dirty           Allow dirty working tree
  --verbose               More output (progress + details)
  --debug                 Dump discovery + environment facts
  --json                  Emit machine-readable summary JSON to stdout

Output behavior:
  --keep-root-outputs     Do not move archive/manifest from repo root into snapshot dir

Examples:
  ./scripts/pack-sources-v5.sh --verbose
  ./scripts/pack-sources-v5.sh --since origin/main --verbose
  ./scripts/pack-sources-v5.sh --ci --since origin/main --json

EOF
}

# ----------------------------- parse args ------------------------------------
while [[ $# -gt 0 ]]; do
  case "$1" in
    --outdir) OUTDIR="${2:-}"; shift 2;;
    --name) NAME_TAG="${2:-}"; shift 2;;
    --intent) INTENT_TEXT="${2:-}"; shift 2;;
    --focus) FOCUS_LIST="${2:-}"; shift 2;;
    --since) SINCE_REF="${2:-}"; shift 2;;
    --prev-manifest) PREV_MANIFEST="${2:-}"; shift 2;;
    --allow-dirty) ALLOW_DIRTY="1"; shift;;
    --non-interactive) NON_INTERACTIVE="1"; shift;;
    --ci) CI_MODE="1"; NON_INTERACTIVE="1"; shift;;
    --verbose) VERBOSE="1"; shift;;
    --debug) DEBUG="1"; VERBOSE="1"; shift;;
    --json) JSON_OUT="1"; shift;;
    --keep-root-outputs) KEEP_ROOT_OUTPUTS="1"; shift;;
    --help|-h) usage; exit 0;;
    *) die "Unknown option: $1 (use --help)";;
  esac
done

# ----------------------------- pre-flight ------------------------------------
START_EPOCH="$(date +%s)"

[[ -d "./scripts" ]] || die "No ./scripts directory. Run from repo root."

have git || die "git not found."
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "Not inside a git repo."

if [[ "$ALLOW_DIRTY" != "1" ]]; then
  if [[ -n "$(git status --porcelain)" ]]; then
    die "Working tree is dirty. Commit/stash or use --allow-dirty."
  fi
fi

mkdir -p "$OUTDIR" || die "Cannot create outdir: $OUTDIR"

# ----------------------------- discover packer -------------------------------
PACK_CANDIDATES=( ./scripts/pack-sources* )
[[ -e "${PACK_CANDIDATES[0]}" ]] || die "No ./scripts/pack-sources* found."

SELF_BASENAME="$(basename "${BASH_SOURCE[0]}")"
PACK_SCRIPT=""
best_score=-1
for f in "${PACK_CANDIDATES[@]}"; do
  [[ -f "$f" ]] || continue
  base="$(basename "$f")"
  # Skip ourselves (this is the wrapper, not a packer)
  [[ "$base" == "$SELF_BASENAME" ]] && continue
  score=0
  if [[ "$base" =~ ^pack-sources-v([0-9]+)\. ]]; then
    score=$(( 1000 + 10 * BASH_REMATCH[1] ))
  elif [[ "$base" == pack-sources.sh ]]; then
    score=900
  else
    score=1
  fi
  if (( score > best_score )); then
    best_score=$score
    PACK_SCRIPT="$f"
  fi
done
[[ -n "$PACK_SCRIPT" ]] || die "Could not select a pack-sources script."

# ----------------------------- metadata --------------------------------------
TS="$(date -u +"%Y%m%d-%H%M%S")"
GIT_BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")"
GIT_SHA="$(git rev-parse --short=10 HEAD 2>/dev/null || echo "unknown")"
REPO_NAME="$(basename "$(pwd)")"

LABEL="$TS"
[[ -n "$NAME_TAG" ]] && LABEL="${LABEL}-${NAME_TAG}"
SNAP_DIR="${OUTDIR}/snapshot-${LABEL}"
mkdir -p "$SNAP_DIR"

LOG_FILE="${SNAP_DIR}/pack-sources.log"
SUMMARY_JSON="${SNAP_DIR}/summary.json"

if [[ "$DEBUG" == "1" ]]; then
  info "Debug mode on"
  info "Repo: $REPO_NAME"
  info "Branch: $GIT_BRANCH"
  info "Commit: $GIT_SHA"
  info "Packer selected: $PACK_SCRIPT"
  info "Outdir: $SNAP_DIR"
  info "CI_MODE=$CI_MODE VERBOSE=$VERBOSE JSON_OUT=$JSON_OUT"
fi

info "pack-sources v5.1 starting"
info "Repo: ${REPO_NAME} | ${GIT_BRANCH}@${GIT_SHA}"
info "Packer: ${PACK_SCRIPT}"
info "Snapshot: ${SNAP_DIR}"

# ----------------------------- run packer ------------------------------------
step_start="$(date +%s)"
info "Running packer (logs -> ${LOG_FILE})..."

set +e
if [[ -x "$PACK_SCRIPT" ]]; then
  "$PACK_SCRIPT" >"$LOG_FILE" 2>&1
  rc=$?
else
  bash "$PACK_SCRIPT" >"$LOG_FILE" 2>&1
  rc=$?
fi
set -e

step_end="$(date +%s)"
packer_secs=$((step_end - step_start))

if [[ $rc -ne 0 ]]; then
  err "Packer failed (exit $rc) after ${packer_secs}s"
  err "Last 80 lines:"
  tail -n 80 "$LOG_FILE" >&2 || true
  exit "$rc"
fi
ok "Packer finished in ${packer_secs}s"

# ----------------------------- locate outputs --------------------------------
# We assume packer emits into repo root. We grab the newest archive and manifest.
ARCHIVE="$(ls -t ./*.tar.gz 2>/dev/null | head -n 1 || true)"
[[ -n "$ARCHIVE" ]] || die "No .tar.gz archive found in repo root after packer run."

MANIFEST_CANDIDATE="$(ls -t ./*.tar.manifest.json 2>/dev/null | head -n 1 || true)"

ARCHIVE_BASENAME="$(basename "$ARCHIVE")"
MANIFEST_BASENAME=""
if [[ -n "$MANIFEST_CANDIDATE" ]]; then
  MANIFEST_BASENAME="$(basename "$MANIFEST_CANDIDATE")"
fi

if [[ "$KEEP_ROOT_OUTPUTS" == "0" ]]; then
  mv -f "$ARCHIVE" "${SNAP_DIR}/${ARCHIVE_BASENAME}"
  [[ -n "$MANIFEST_BASENAME" ]] && mv -f "$MANIFEST_CANDIDATE" "${SNAP_DIR}/${MANIFEST_BASENAME}"
  ARCHIVE_PATH="${SNAP_DIR}/${ARCHIVE_BASENAME}"
  [[ -n "$MANIFEST_BASENAME" ]] && MANIFEST_PATH="${SNAP_DIR}/${MANIFEST_BASENAME}" || MANIFEST_PATH=""
else
  ARCHIVE_PATH="$ARCHIVE"
  [[ -n "$MANIFEST_BASENAME" ]] && MANIFEST_PATH="$MANIFEST_CANDIDATE" || MANIFEST_PATH=""
fi

# ----------------------------- checksums & size ------------------------------
if have shasum; then
  ARCHIVE_SHA256="$(shasum -a 256 "$ARCHIVE_PATH" | awk '{print $1}')"
elif have sha256sum; then
  ARCHIVE_SHA256="$(sha256sum "$ARCHIVE_PATH" | awk '{print $1}')"
else
  die "Need shasum or sha256sum."
fi

ARCHIVE_BYTES="$(wc -c < "$ARCHIVE_PATH" | tr -d ' ')"
ARCHIVE_HUMAN="${ARCHIVE_BYTES}B"
if have python3; then
  ARCHIVE_HUMAN="$(python3 - <<PY
n=$ARCHIVE_BYTES
for unit in ["B","KB","MB","GB","TB"]:
  if n < 1024 or unit=="TB":
    print(f"{n:.1f}{unit}" if unit!="B" else f"{int(n)}B")
    break
  n /= 1024
PY
)"
fi

# ----------------------------- write context files ----------------------------
info "Writing AI context files..."

DEFAULT_INTENT=$'# INTENT\n\nPurpose:\n- system-level collaboration with ChatGPT\n\nCurrent pain:\n- context drift\n- repeated explanations\n- AI inferring state from logs instead of source\n\nDo NOT touch:\n- billing\n- auth\n- payments\n\nDesired outcome:\n- stable shared context\n- faster convergence\n- lower frustration\n'

if [[ -z "$INTENT_TEXT" ]]; then
  printf "%s" "$DEFAULT_INTENT" > "${SNAP_DIR}/INTENT.md"
else
  cat > "${SNAP_DIR}/INTENT.md" <<EOF
# INTENT

${INTENT_TEXT}
EOF
fi

cat > "${SNAP_DIR}/FOCUS.md" <<EOF
# FOCUS

Primary focus paths:
$(echo "$FOCUS_LIST" | tr ',' '\n' | sed 's/^/- /')

Secondary:
- test/
- docs/

Ignore unless necessary:
- _build/
- deps/
- tmp/
- experiments/
EOF

cat > "${SNAP_DIR}/AI_README.md" <<'EOF'
# AI README

This snapshot contains a full source archive plus context guides.

Rules:
- Treat the archive in this snapshot as the source of truth
- Prefer reading actual source files over inferring behavior from logs
- Avoid speculation: if something is not in the snapshot, say so explicitly
- AI-generated code should be treated as medium-trust
- Stay within the FOCUS areas unless evidence requires otherwise
EOF

# ----------------------------- optional: changelog ----------------------------
if [[ -n "$SINCE_REF" ]]; then
  if git rev-parse "$SINCE_REF" >/dev/null 2>&1; then
    info "Generating CHANGELOG_SINCE.md from $SINCE_REF..."
    {
      echo "# CHANGELOG_SINCE"
      echo
      echo "From: ${SINCE_REF}"
      echo "To:   HEAD (${GIT_SHA})"
      echo
      echo "## Diffstat"
      echo
      git diff --stat "$SINCE_REF"...HEAD
      echo
      echo "## Files changed"
      echo
      git diff --name-only "$SINCE_REF"...HEAD
    } > "${SNAP_DIR}/CHANGELOG_SINCE.md"
  else
    warn "--since ref not found: $SINCE_REF (skipping changelog)"
  fi
fi

# ----------------------------- optional: manifest diff ------------------------
if [[ -n "$PREV_MANIFEST" ]]; then
  if [[ -f "$PREV_MANIFEST" && -n "$MANIFEST_PATH" && -f "$MANIFEST_PATH" ]]; then
    info "Generating MANIFEST_DIFF.md..."
    {
      echo "# MANIFEST_DIFF"
      echo
      echo "Prev: ${PREV_MANIFEST}"
      echo "Curr: ${MANIFEST_PATH}"
      echo
      echo "## Unified diff"
      echo
      diff -u "$PREV_MANIFEST" "$MANIFEST_PATH" || true
    } > "${SNAP_DIR}/MANIFEST_DIFF.md"
  else
    warn "Cannot diff manifests (missing prev or current manifest)."
  fi
fi

# ----------------------------- snapshot report --------------------------------
info "Writing SNAPSHOT_REPORT.md..."

{
  echo "# SNAPSHOT_REPORT"
  echo
  echo "## Snapshot"
  echo "- Timestamp (UTC): ${TS}"
  echo "- Repo: ${REPO_NAME}"
  echo "- Branch: ${GIT_BRANCH}"
  echo "- Commit: ${GIT_SHA}"
  echo "- CI mode: ${CI_MODE}"
  echo
  echo "## Archive"
  echo "- File: ${ARCHIVE_BASENAME}"
  echo "- Size: ${ARCHIVE_HUMAN} (${ARCHIVE_BYTES} bytes)"
  echo "- SHA256: ${ARCHIVE_SHA256}"
  if [[ -n "$MANIFEST_PATH" ]]; then
    echo "- Manifest: $(basename "$MANIFEST_PATH")"
  else
    echo "- Manifest: (not found)"
  fi
  echo
  echo "## Logs"
  echo "- packer log: pack-sources.log"
  echo
  echo "## Next action"
  echo "Upload files listed in UPLOAD_INSTRUCTIONS.md into ChatGPT → Project → Project files."
} > "${SNAP_DIR}/SNAPSHOT_REPORT.md"

# ----------------------------- upload instructions ----------------------------
info "Writing UPLOAD_INSTRUCTIONS.md..."

{
  echo "# UPLOAD_INSTRUCTIONS"
  echo
  echo "Upload these files to: ChatGPT → Project → Project files"
  echo
  echo "- ${ARCHIVE_BASENAME}"
  [[ -n "$MANIFEST_PATH" ]] && echo "- $(basename "$MANIFEST_PATH")"
  echo "- INTENT.md"
  echo "- FOCUS.md"
  echo "- AI_README.md"
  echo "- SNAPSHOT_REPORT.md"
  [[ -f "${SNAP_DIR}/CHANGELOG_SINCE.md" ]] && echo "- CHANGELOG_SINCE.md"
  [[ -f "${SNAP_DIR}/MANIFEST_DIFF.md" ]] && echo "- MANIFEST_DIFF.md"
  echo
  echo "First message to ChatGPT:"
  echo
  echo "> Project files contain a full snapshot + INTENT and FOCUS."
  echo "> Work strictly from those sources and prefer code over logs."
} > "${SNAP_DIR}/UPLOAD_INSTRUCTIONS.md"

# ----------------------------- artifact bundle (CI) ---------------------------
BUNDLE_PATH=""
if [[ "$CI_MODE" == "1" && "$ARTIFACT_BUNDLE" == "1" ]]; then
  info "Creating artifact bundle..."
  BUNDLE_PATH="${OUTDIR}/snapshot-${LABEL}.${ARTIFACT_FORMAT}"

  # Bundle the snapshot dir contents (not the whole repo)
  (cd "$OUTDIR" && tar -czf "snapshot-${LABEL}.${ARTIFACT_FORMAT}" "snapshot-${LABEL}") || die "Failed to create bundle"

  ok "Bundle created: ${BUNDLE_PATH}"
fi

# ----------------------------- machine-readable summary -----------------------
END_EPOCH="$(date +%s)"
TOTAL_SECS=$((END_EPOCH - START_EPOCH))

# Write a local JSON summary file
cat > "$SUMMARY_JSON" <<EOF
{
  "snapshot_dir": "${SNAP_DIR}",
  "repo": "${REPO_NAME}",
  "branch": "${GIT_BRANCH}",
  "commit": "${GIT_SHA}",
  "archive": {
    "path": "${ARCHIVE_PATH}",
    "file": "${ARCHIVE_BASENAME}",
    "bytes": ${ARCHIVE_BYTES},
    "size_human": "${ARCHIVE_HUMAN}",
    "sha256": "${ARCHIVE_SHA256}"
  },
  "manifest": {
    "path": "${MANIFEST_PATH}"
  },
  "packer": {
    "script": "${PACK_SCRIPT}",
    "log": "${LOG_FILE}",
    "seconds": ${packer_secs}
  },
  "bundle": {
    "path": "${BUNDLE_PATH}"
  },
  "timing": {
    "total_seconds": ${TOTAL_SECS}
  }
}
EOF

# GitHub Actions summary, if available
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "## pack-sources snapshot"
    echo
    echo "- Repo: \`${REPO_NAME}\`"
    echo "- Branch: \`${GIT_BRANCH}\`"
    echo "- Commit: \`${GIT_SHA}\`"
    echo "- Archive: \`${ARCHIVE_BASENAME}\` (${ARCHIVE_HUMAN})"
    echo "- SHA256: \`${ARCHIVE_SHA256}\`"
    echo "- Snapshot dir: \`${SNAP_DIR}\`"
    [[ -n "$BUNDLE_PATH" ]] && echo "- Bundle: \`${BUNDLE_PATH}\`"
    echo
    echo "Open \`UPLOAD_INSTRUCTIONS.md\` in the snapshot folder to upload into ChatGPT Project files."
  } >> "$GITHUB_STEP_SUMMARY"
fi

ok "Snapshot ready in ${SNAP_DIR}"
ok "Total time: ${TOTAL_SECS}s"
info "Next: open ${SNAP_DIR}/UPLOAD_INSTRUCTIONS.md"

# Optional: print JSON to stdout for CI
if [[ "$JSON_OUT" == "1" ]]; then
  cat "$SUMMARY_JSON"
fi

