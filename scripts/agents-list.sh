#!/usr/bin/env bash
# Browse the project's Claude Code specialists.
#
# Specialists live flat in .claude/agents/ — one markdown file each, name and
# description in YAML frontmatter. There is no tier structure: an earlier
# generation split them into coordinators/ and commandos/ subdirectories, which
# encoded rank rather than capability and is gone.
#
# Usage:
#   scripts/agents-list.sh            # list every specialist with its purpose
#   scripts/agents-list.sh --stats    # count only
#   scripts/agents-list.sh <pattern>  # filter by name or description

set -Eeuo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT" || exit 2

AGENTS_DIR=".claude/agents"

if [ -t 1 ]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'; GREEN=$'\033[32m'; CYAN=$'\033[36m'; RESET=$'\033[0m'
else
  BOLD=""; DIM=""; GREEN=""; CYAN=""; RESET=""
fi

# Print the YAML frontmatter block of a markdown file.
frontmatter() {
  awk 'NR==1 && $0!="---" {exit} NR==1 {next} /^---[[:space:]]*$/ {exit} {print}' "$1"
}

fm_get() {
  frontmatter "$2" \
    | sed -n "s/^[\"']*$1[\"']*[[:space:]]*:[[:space:]]*//p" \
    | head -1 \
    | sed 's/^["'\'']//; s/["'\'']$//'
}

agent_files() {
  find "$AGENTS_DIR" -maxdepth 1 -name '*.md' -type f 2>/dev/null | sort
}

count() { agent_files | wc -l | tr -d ' '; }

case "${1:-}" in
  --stats)
    printf '%s%s specialist(s)%s in %s\n' "$BOLD$GREEN" "$(count)" "$RESET" "$AGENTS_DIR"
    exit 0
    ;;
  -h|--help)
    sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
esac

FILTER="${1:-}"

printf '%s%s specialist(s)%s\n\n' "$BOLD" "$(count)" "$RESET"

while IFS= read -r f; do
  [ -n "$f" ] || continue
  name=$(fm_get name "$f")
  desc=$(fm_get description "$f")
  [ -n "$name" ] || name="$(basename "$f" .md)"

  if [ -n "$FILTER" ]; then
    echo "$name $desc" | grep -qi -- "$FILTER" || continue
  fi

  printf '%s%-24s%s %s%s%s\n' "$CYAN" "$name" "$RESET" "$DIM" "${desc:0:96}" "$RESET"
done < <(agent_files)
