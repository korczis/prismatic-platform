#!/usr/bin/env bash
# ZERO bare-rescue ratchet — Zero Error Runtime Operations tracker
#
# Counts bare `rescue` clauses (without typed exception class) across
# `apps/*/lib/**/*.{ex,exs}` and `apps/*/test/**/*.exs`. A "bare rescue"
# is a rescue block whose first non-empty/non-comment line matches the
# pattern `e -> ...` or `_ -> ...` rather than `e in [SpecificError] -> ...`.
#
# Compares to baseline at .aiad/baselines/zero-bare-rescue.count and
# FAILS if the count has INCREASED. Allows lowering when offenders get
# typed exception classes added (forces ratchet — count can only go down).
#
# Why this exists alongside the per-file ZERO checker
# (apps/prismatic/lib/mix/tasks/check/doctrines/zero.ex):
#
#   - The ZERO mix task fires per-file on staged diffs in pre-commit
#     and BLOCKS commits that ADD new bare rescue patterns. Prevents
#     NEW violations.
#
#   - This ratchet runs the FULL TREE in CI/pre-push and tracks
#     REMEDIATION progress. As authors convert rescue->bare patterns
#     to typed `rescue e in [ArgumentError, ...]` clauses (or annotate
#     legitimate boundaries with `# ZERO:RESCUE_OK`), the baseline
#     ratchets down. Regressions caught before merge.
#
# The two enforcement layers are complementary: hook blocks new dirt,
# ratchet measures + ratchets down existing dirt.
#
# Exemption markers (mirroring zero.ex semantics):
#
#   - File-scoped: `# ZERO:EXEMPT` anywhere in the file -> entire file
#     skipped (matches Helpers.line_scoped_skip? sibling check in zero.ex).
#
#   - Line-scoped: `# ZERO:RESCUE_OK` or `# ZERO:BARE_RESCUE_OK` within
#     ±3 lines of the bare-rescue line -> that occurrence excluded.
#
# Path skips:
#   - apps/prismatic/lib/mix/tasks/check/doctrines/{zero.ex,ast/*.ex} —
#     the checker itself contains regex patterns matching bare rescue.
#
# Usage:
#   scripts/validate-zero-bare-rescue.sh           # check current vs baseline
#   scripts/validate-zero-bare-rescue.sh --update  # update baseline to current count
#   scripts/validate-zero-bare-rescue.sh --report  # dump top 30 files by bare-rescue count

set -uo pipefail

# Anchor to project root regardless of CWD (mix cmd umbrella context fix).
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [[ -n "$PROJECT_ROOT" && -d "$PROJECT_ROOT" ]]; then
  cd "$PROJECT_ROOT"
fi

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

BASELINE_FILE=".aiad/baselines/zero-bare-rescue.count"
MODE="${1:-check}"

# Self-exclusions: checker source files that legitimately reference bare-rescue
# patterns (regex literals, AST visitors, doctest fixtures). Skipping these
# avoids counting the enforcement infrastructure as violations of itself.
SELF_EXCLUSIONS_REGEX='apps/prismatic/lib/mix/tasks/check/doctrines/(zero\.ex|ast/.*\.ex)$|apps/prismatic/test/mix/tasks/check/doctrines/'

VIOLATIONS_FILE=$(mktemp)
trap 'rm -f "$VIOLATIONS_FILE"' EXIT

# Build candidate file list, then filter through awk that counts bare rescues
# while honoring file/line exemption markers. Per-file output goes to
# VIOLATIONS_FILE in `count|path` form for downstream sort/uniq.
#
# The list comes from `git ls-files`, NOT `find`. A ratchet over repository
# content must measure repository content: scanning the filesystem made the
# count depend on whatever untracked or gitignored .ex files happened to sit in
# a given working copy, so CI and developer machines disagreed and the baseline
# was unreachable locally. Observed drift was +20 from 88 such files — stray
# nested umbrella copies (apps/<app>/apps/<app>/...) plus gitignored sources
# under a `deployment/` directory. See GitLab #1919.
#
# Filter with grep rather than a `apps/**/*.ex` pathspec: `**/` in a git
# pathspec requires at least one intervening directory, so it silently drops
# files sitting directly under apps/. No such file exists today, which is
# exactly why the omission would go unnoticed until one appeared and escaped
# the ratchet.
while IFS= read -r file; do
  # File-scoped pillar exemption — matches zero.ex behaviour.
  if grep -q "ZERO:EXEMPT" "$file" 2>/dev/null; then
    continue
  fi

  # Per-file awk: detect bare-rescue with line-scoped exemption window.
  # State machine:
  #   1. On `rescue` (alone on line) -> in_rescue=1, remember line number.
  #   2. Next non-blank/non-comment line:
  #      - matches `e -> ...` / `_ -> ...` pattern -> bare rescue.
  #      - matches `e in [...]` pattern -> typed (skip).
  #   3. For bare rescue, scan ±3 lines around the rescue keyword for
  #      ZERO:RESCUE_OK or ZERO:BARE_RESCUE_OK marker.
  count=$(awk '
    BEGIN { in_rescue = 0; rescue_line = 0; bare = 0 }

    # Buffer all lines so we can do ±3 lookback/lookahead for markers
    { lines[NR] = $0 }

    /^[[:space:]]*rescue[[:space:]]*$/ {
      in_rescue = 1
      rescue_line = NR
      next
    }

    in_rescue == 1 {
      if (NF == 0) next
      if ($0 ~ /^[[:space:]]*#/) next

      # Typed rescue (allowed) — `e in [...]` or `e in Module`
      if ($0 ~ /^[[:space:]]+[a-z_][a-z_0-9]*[[:space:]]+in[[:space:]]+/) {
        in_rescue = 0
        next
      }

      # Bare rescue — `e ->` or `_ ->`
      if ($0 ~ /^[[:space:]]+(_|[a-z][a-z_0-9]*)[[:space:]]*->/) {
        is_exempt = 0
        # Check ±3 lines around the rescue keyword for marker
        for (i = rescue_line - 3; i <= rescue_line + 3; i++) {
          if (i in lines && (lines[i] ~ /ZERO:RESCUE_OK/ || lines[i] ~ /ZERO:BARE_RESCUE_OK/)) {
            is_exempt = 1
            break
          }
        }
        if (!is_exempt) bare++
      }

      in_rescue = 0
    }

    END { print bare + 0 }
  ' "$file" 2>/dev/null)

  if [[ "$count" -gt 0 ]]; then
    echo "$count|$file" >> "$VIOLATIONS_FILE"
  fi
done < <(git ls-files -- apps 2>/dev/null \
            | grep -E '\.exs?$' \
            | grep -vE '/(deps|_build|\.elixir_ls|node_modules)/' \
            | grep -vE '^apps/[^/]+/tmp/' \
            | grep -vE "$SELF_EXCLUSIONS_REGEX")

CURRENT_COUNT=$(awk -F'|' '{s+=$1} END {print s+0}' "$VIOLATIONS_FILE")
FILES_WITH_VIOLATIONS=$(wc -l < "$VIOLATIONS_FILE" | tr -d ' ')

case "$MODE" in
  --report)
    echo -e "${CYAN}=== ZERO Bare-Rescue Full Report ===${NC}"
    echo "Total bare rescues: $CURRENT_COUNT"
    echo "Files affected:     $FILES_WITH_VIOLATIONS"
    echo ""
    echo "=== Top 30 files (by bare-rescue count, descending) ==="
    sort -t'|' -k1 -rn "$VIOLATIONS_FILE" | head -30 | while IFS='|' read -r n f; do
      printf "  %4s  %s\n" "$n" "$f"
    done
    echo ""
    echo "=== Distribution by app ==="
    awk -F'|' '{
      n = split($2, parts, "/")
      if (n >= 2) print parts[1] "/" parts[2]
    }' "$VIOLATIONS_FILE" \
      | sort | uniq -c | sort -rn | head -20
    exit 0
    ;;
  --update)
    mkdir -p "$(dirname "$BASELINE_FILE")"
    echo "$CURRENT_COUNT" > "$BASELINE_FILE"
    echo -e "${GREEN}[OK]${NC} Baseline updated: $CURRENT_COUNT bare rescues across $FILES_WITH_VIOLATIONS files"
    exit 0
    ;;
  check|"")
    BASELINE=$(cat "$BASELINE_FILE" 2>/dev/null || echo "")

    echo -e "${CYAN}ZERO Bare-Rescue Ratchet${NC}"
    if [[ -z "$BASELINE" ]]; then
      echo -e "${YELLOW}  Baseline: <not set>${NC}"
      echo -e "${YELLOW}  Current:  $CURRENT_COUNT bare rescues across $FILES_WITH_VIOLATIONS files${NC}"
      echo -e "${YELLOW}  First run — set baseline with: scripts/validate-zero-bare-rescue.sh --update${NC}"
      exit 0
    fi

    echo "  Baseline: $BASELINE bare rescues"
    echo "  Current:  $CURRENT_COUNT bare rescues across $FILES_WITH_VIOLATIONS files"

    if [[ $CURRENT_COUNT -gt $BASELINE ]]; then
      DELTA=$((CURRENT_COUNT - BASELINE))
      echo ""
      echo -e "${RED}ZERO RATCHET FAILED — bare rescues INCREASED${NC}"
      echo -e "${RED}   +$DELTA bare rescue(s) added since baseline${NC}"
      echo ""
      echo "Top offending files (sample):"
      sort -t'|' -k1 -rn "$VIOLATIONS_FILE" | head -10 | while IFS='|' read -r n f; do
        printf "  %4s bare  %s\n" "$n" "$f"
      done
      echo ""
      echo "Fix options:"
      echo "  1. Type the exception:    rescue e in [ArgumentError, RuntimeError] ->"
      echo "  2. Annotate boundary:     # ZERO:RESCUE_OK - <reason> (within +/-3 lines of rescue)"
      echo "  3. Exempt entire file:    # ZERO:EXEMPT (anywhere in the file)"
      echo "  4. Update baseline:       scripts/validate-zero-bare-rescue.sh --update"
      echo "                            (only if intentional regression — RARE)"
      exit 1
    elif [[ $CURRENT_COUNT -lt $BASELINE ]]; then
      DELTA=$((BASELINE - CURRENT_COUNT))
      echo -e "${YELLOW}Bare-rescue count DECREASED (-$DELTA)${NC}"
      echo -e "${YELLOW}   Update baseline: scripts/validate-zero-bare-rescue.sh --update${NC}"
      exit 0
    else
      echo -e "${GREEN}[OK]${NC} Bare-rescue count at baseline (no regression)"
      exit 0
    fi
    ;;
  *)
    echo "Usage: $0 [check|--update|--report]"
    exit 2
    ;;
esac
