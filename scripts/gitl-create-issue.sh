#!/usr/bin/env bash
# =============================================================================
# scripts/gitl-create-issue.sh
# =============================================================================
# 🇨🇿 Friction-free vytvoření GitLab issue + návrat #NNN do schránky.
#    Když GITL hook v3.0.0 zablokuje commit kvůli chybějícímu #NNN, spusťte
#    tento skript. Vytvoří issue podle GITL doktríny (type/scope/priority/
#    milestone/assignee), vypíše `#NNN` na stdout a zkopíruje "Refs: #NNN"
#    do clipboardu pro paste do commit message.
#
# Usage:
#   scripts/gitl-create-issue.sh "fix promo CTA alignment"
#   scripts/gitl-create-issue.sh -t "title" -l type/fix -l scope/promo -p P1
#   scripts/gitl-create-issue.sh --from-commit-msg .git/COMMIT_EDITMSG
#   scripts/gitl-create-issue.sh --dry-run -t "title"
#
# Doctrine: GITL v3.0.0, SEAL, ZERO, CZE
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_TYPE="${GITL_DEFAULT_TYPE:-type/chore}"
DEFAULT_PRIORITY="${GITL_DEFAULT_PRIORITY:-priority/P2}"
DEFAULT_ASSIGNEE="${GITL_DEFAULT_ASSIGNEE:-@me}"
DEFAULT_MILESTONE="${GITL_DEFAULT_MILESTONE:-}"

C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_YEL=$'\033[1;33m'
C_BLU=$'\033[0;34m'; C_RST=$'\033[0m'
log()  { printf '%s[INFO]%s %s\n' "$C_BLU" "$C_RST" "$*" >&2; }
ok()   { printf '%s[ OK ]%s %s\n' "$C_GREEN" "$C_RST" "$*" >&2; }
warn() { printf '%s[WARN]%s %s\n' "$C_YEL" "$C_RST" "$*" >&2; }
err()  { printf '%s[FAIL]%s %s\n' "$C_RED" "$C_RST" "$*" >&2; }

preflight() {
  command -v glab >/dev/null 2>&1 || { err "glab not installed (brew install glab)"; exit 10; }
  command -v git  >/dev/null 2>&1 || { err "git not installed"; exit 10; }
  git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || { err "not a git repo: $REPO_ROOT"; exit 11; }
  local origin
  origin="$(git -C "$REPO_ROOT" remote get-url origin 2>/dev/null || true)"
  [[ "$origin" == *gitlab* ]] || { err "origin not on gitlab: $origin"; exit 12; }
  glab auth status >/dev/null 2>&1 \
    || { err "glab not authenticated. Run: glab auth login --hostname gitlab.com"; exit 13; }
}

# Path-prefix → scope label (single label emitted; longest match wins).
detect_scope() {
  local files
  files="$(git -C "$REPO_ROOT" diff --cached --name-only 2>/dev/null || true)"
  [[ -z "$files" ]] && { echo "scope/core"; return; }
  case "$files" in
    *apps/prismatic_promo/*|*sites/promo/*)               echo "scope/web" ;;
    *sites/docs/*|*docs/*)                                 echo "scope/doctrine" ;;
    *apps/prismatic_quantum*|*quantum*)                    echo "scope/quantum" ;;
    *apps/prismatic_osint*|*osint*)                        echo "scope/osint" ;;
    *apps/prismatic_cer*|*cer/*)                           echo "scope/security" ;;
    *apps/prismatic_academy*)                              echo "scope/academy" ;;
    *apps/prismatic_storage*)                              echo "scope/storage" ;;
    *apps/prismatic_api*|*apps/prismatic_web*)             echo "scope/web" ;;
    *.gitlab-ci*|*scripts/*|*.git/hooks/*|*Dockerfile*)    echo "scope/infrastructure" ;;
    *test/*|*_test.exs|*spec/*)                            echo "scope/testing" ;;
    *.aiad/*|*policies/*)                                  echo "scope/doctrine" ;;
    *) echo "scope/core" ;;
  esac
}

resolve_milestone() {
  [[ -n "$DEFAULT_MILESTONE" ]] && { echo "$DEFAULT_MILESTONE"; return; }
  glab api "projects/:id/milestones?state=active&per_page=1" 2>/dev/null \
    | grep -oE '"title":"[^"]+"' | head -1 | cut -d'"' -f4
}

copy_clipboard() {
  local txt="$1"
  if   command -v pbcopy  >/dev/null 2>&1; then printf '%s' "$txt" | pbcopy
  elif command -v xclip   >/dev/null 2>&1; then printf '%s' "$txt" | xclip -selection clipboard
  elif command -v wl-copy >/dev/null 2>&1; then printf '%s' "$txt" | wl-copy
  else
    warn "no clipboard tool found (pbcopy/xclip/wl-copy) — paste '$txt' manually"
    return 1
  fi
  ok "Copied '$txt' to clipboard"
}

TITLE=""; LABELS=(); PRIORITY=""; MILESTONE=""; ASSIGNEE="$DEFAULT_ASSIGNEE"
BODY=""; FROM_MSG=""; DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -t|--title)        TITLE="$2"; shift 2 ;;
    -l|--label)        LABELS+=("$2"); shift 2 ;;
    -p|--priority)     PRIORITY="priority/$2"; shift 2 ;;
    -m|--milestone)    MILESTONE="$2"; shift 2 ;;
    -a|--assignee)     ASSIGNEE="$2"; shift 2 ;;
    -b|--body)         BODY="$2"; shift 2 ;;
    --from-commit-msg) FROM_MSG="$2"; shift 2 ;;
    --dry-run)         DRY_RUN=1; shift ;;
    -h|--help)         sed -n '/^# Usage:/,/^# Doctrine:/p' "$0" | sed 's/^# \?//'; exit 0 ;;
    -*)                err "unknown flag: $1"; exit 2 ;;
    *)                 [[ -z "$TITLE" ]] && TITLE="$1" || { err "unexpected arg: $1"; exit 2; }
                       shift ;;
  esac
done

if [[ -n "$FROM_MSG" ]]; then
  [[ -f "$FROM_MSG" ]] || { err "commit-msg file not found: $FROM_MSG"; exit 2; }
  TITLE="$(grep -v '^#' "$FROM_MSG" | sed '/./,$!d' | head -1)"
  BODY="$(grep -v '^#' "$FROM_MSG"  | sed '/./,$!d' | tail -n +3)"
fi
[[ -z "$TITLE" ]]  && { err "title required (positional or -t)"; exit 2; }
(( ${#TITLE} <= 100 )) || { err "title >100 chars (GITL §2 issue structure)"; exit 2; }

preflight

# Defaults: type, scope (auto-detect), priority, milestone
declare -A HAS_PFX
for l in "${LABELS[@]}"; do HAS_PFX["${l%%/*}"]=1; done
[[ -z "${HAS_PFX[type]:-}"  ]] && LABELS+=("$DEFAULT_TYPE")
[[ -z "${HAS_PFX[scope]:-}" ]] && LABELS+=("$(detect_scope)")
[[ -z "$PRIORITY" && -z "${HAS_PFX[priority]:-}" ]] && PRIORITY="$DEFAULT_PRIORITY"
[[ -n "$PRIORITY" ]] && LABELS+=("$PRIORITY")
[[ -z "$MILESTONE" ]] && MILESTONE="$(resolve_milestone || true)"
[[ -z "$BODY"      ]] && BODY=$'## Summary\n'"$TITLE"$'\n\n## Acceptance Criteria\n- [ ] Implementation complete\n- [ ] Tests pass\n- [ ] Doctrine compliance verified'

LABEL_CSV="$(IFS=,; echo "${LABELS[*]}")"

if (( DRY_RUN )); then
  printf 'DRY-RUN\n  title: %s\n  labels: %s\n  milestone: %s\n  assignee: %s\n' \
    "$TITLE" "$LABEL_CSV" "${MILESTONE:-<none>}" "$ASSIGNEE" >&2
  exit 0
fi

log "Creating issue: $TITLE"
GLAB_ARGS=(issue create --title "$TITLE" --description "$BODY" --label "$LABEL_CSV" --assignee "$ASSIGNEE")
[[ -n "$MILESTONE" ]] && GLAB_ARGS+=(--milestone "$MILESTONE")

set +e
URL="$(glab "${GLAB_ARGS[@]}" 2>&1 | tee /dev/stderr | grep -oE 'https://[^[:space:]]+/(issues|work_items)/[0-9]+' | tail -1)"
RC=$?
set -e
[[ $RC -eq 0 && -n "$URL" ]] || { err "glab issue create failed (rc=$RC, network/auth?)"; exit 20; }

NUM="${URL##*/}"
REF="#${NUM}"
ok "Issue created: $URL"
copy_clipboard "Refs: $REF" || true
printf '%s\n' "$REF"
