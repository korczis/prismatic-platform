#!/usr/bin/env bash
# claude-tooling-lint.sh — validate the Claude Code control plane.
#
# Checks the ACTIVE Claude surface only (CLAUDE.md, AGENTS.md, .claude/skills,
# .claude/agents, .claude/rules, .claude/commands, .claude/hooks, .claude/settings*.json).
# Historical material under .claude/session-context*, .claude/archives, .claude/reports
# is deliberately out of scope — it is a record, not a control plane.
#
# Usage:
#   scripts/claude-tooling-lint.sh            # human-readable, exits 1 on any ERROR
#   scripts/claude-tooling-lint.sh --warn-only
#   scripts/claude-tooling-lint.sh --only branding
#   scripts/claude-tooling-lint.sh --list
#
# Exit codes: 0 = clean (warnings allowed), 1 = at least one ERROR, 2 = usage error.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT" || exit 2

WARN_ONLY=0
ONLY=""
ERRORS=0
WARNINGS=0

CHECKS="claudemd skills agents agentrefs rules commands models tools branding dangling collisions settings"

usage() {
  cat <<'EOF'
claude-tooling-lint.sh — validate the Claude Code control plane

  --warn-only     report findings but always exit 0
  --only <check>  run a single check
  --list          list available checks
  -h, --help      this text
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --warn-only) WARN_ONLY=1 ;;
    --only) shift; ONLY="${1:-}" ;;
    --list) echo "$CHECKS" | tr ' ' '\n'; exit 0 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

# ---------------------------------------------------------------- reporting --

if [ -t 1 ]; then
  C_RED=$'\033[31m'; C_YEL=$'\033[33m'; C_GRN=$'\033[32m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'
else
  C_RED=""; C_YEL=""; C_GRN=""; C_DIM=""; C_OFF=""
fi

err()  { printf '%sERROR%s   %s\n' "$C_RED" "$C_OFF" "$*"; ERRORS=$((ERRORS + 1)); }
warn() { printf '%sWARN%s    %s\n' "$C_YEL" "$C_OFF" "$*"; WARNINGS=$((WARNINGS + 1)); }
ok()   { printf '%sok%s      %s\n' "$C_GRN" "$C_OFF" "$*"; }
head_() { printf '\n%s── %s %s\n' "$C_DIM" "$*" "$C_OFF"; }

should_run() { [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]; }

# ------------------------------------------------------------------ helpers --

# Print the YAML frontmatter block of a markdown file (between the first two ---).
frontmatter() {
  awk 'NR==1 && $0!="---" {exit} NR==1 {next} /^---[[:space:]]*$/ {exit} {print}' "$1"
}

# Read a scalar frontmatter key. Tolerates `key: v`, `"key": v`, quoted values.
# Note: `\?` is a GNU sed extension and silently fails on BSD sed, so use `*` on a
# character class instead — this script has to run on macOS and Linux alike.
fm_get() {
  frontmatter "$2" \
    | sed -n "s/^[\"']*$1[\"']*[[:space:]]*:[[:space:]]*//p" \
    | head -1 \
    | sed 's/^["'\'']//; s/["'\'']$//; s/[[:space:]]*$//'
}

active_md_files() {
  { [ -f CLAUDE.md ] && echo CLAUDE.md
    [ -f AGENTS.md ] && echo AGENTS.md
    find .claude/skills -name '*.md' -type f 2>/dev/null
    find .claude/agents -name '*.md' 2>/dev/null
    find .claude/rules -name '*.md' -type f 2>/dev/null
    find .claude/commands -name '*.md' -type f 2>/dev/null
  } | sort -u
}

# Real Claude Code tool names (2.1.x).
VALID_TOOLS="Bash Read Write Edit Glob Grep Agent WebFetch WebSearch NotebookEdit TodoWrite Skill SlashCommand Artifact AskUserQuestion KillShell BashOutput ListMcpResources ReadMcpResource ExitPlanMode Monitor SendMessage TaskOutput TaskStop"

# Model values that are acceptable in project configuration. Prefer aliases so the
# configuration follows model upgrades instead of pinning a model that will age out.
VALID_MODELS="inherit best fable opus sonnet haiku opusplan"

# Claude Code built-in slash commands a custom skill must not shadow.
BUILTIN_COMMANDS="doctor debug verify review code-review security-review batch loop goal context compact tasks background fork agents skills hooks workflows init memory model config permissions mcp resume rewind usage export help clear plan login logout status cost vim terminal-setup ide"

# Terminology that must not appear in the ACTIVE control plane. Behaviour is migrated, not the
# branding. NMND is deliberately absent: it names a real check in `mix check.doctrines`, so the
# acronym is a technical identifier — only the slogan it used to expand to was removed.
# Real domain terms (Supreme Court / Nejvyšší soud, OSINT, Prismatic…) are never in this list.
BANNED_TERMS="archer supreme cosmic legendary mycelial mycelialize delta-force navy-seal green-beret blitzkrieg commando 'no mercy' 'no doubts' 'war room' 'supreme commander' 'supreme coordinator'"

BRANDING_ALLOWLIST_RE='^(\.claude/(archives|session-context|session-context-archive|reports)/|docs/development/claude-code-tooling\.md$|scripts/claude-tooling-lint\.sh$|\.claude/MIGRATION_MAP\.md$|\.claude/MIGRATION_TODO\.md$)'

# ================================================================== CLAUDE.md ==

check_claudemd() {
  head_ "CLAUDE.md"
  local max=200
  if [ ! -f CLAUDE.md ]; then err "CLAUDE.md is missing"; return; fi

  local lines; lines=$(wc -l < CLAUDE.md | tr -d ' ')
  if [ "$lines" -gt "$max" ]; then
    err "CLAUDE.md is $lines lines (budget: $max) — always-loaded context must stay small"
  else
    ok "CLAUDE.md is $lines lines (budget: $max)"
  fi

  # Volatile statistics rot. Flag hardcoded counts that the repository can answer itself.
  local stats
  stats=$(grep -nE '[0-9]{2,3}[[:space:]]*(umbrella )?apps|[0-9]{3,}[[:space:]]*(agents|commands|source files|tests)|[0-9]{1,3}[[:space:]]*[0-9]{3}[[:space:]]*(zdrojových|source)' CLAUDE.md 2>/dev/null | head -10)
  if [ -n "$stats" ]; then
    warn "CLAUDE.md contains hardcoded counts that will rot; prefer a command that computes them:"
    printf '        %s\n' "$stats"
  else
    ok "no hardcoded platform statistics detected"
  fi

  # `../../../` from a repo-root file resolves above the repository.
  local esc
  esc=$(grep -nE '\]\(\.\./\.\./\.\.' CLAUDE.md 2>/dev/null | head -20)
  if [ -n "$esc" ]; then
    err "CLAUDE.md has link(s) escaping the repository root via ../../../ :"
    printf '        %s\n' "$esc"
  else
    ok "no links escape the repository root"
  fi
}

# ===================================================================== skills ==

check_skills() {
  head_ "skills"
  [ -d .claude/skills ] || { warn ".claude/skills does not exist"; return; }

  local total=0 missing_desc=0 bad_fm=0
  local names_file descs_file
  names_file=$(mktemp); descs_file=$(mktemp)

  while IFS= read -r f; do
    total=$((total + 1))
    if ! head -1 "$f" | grep -q '^---[[:space:]]*$'; then
      err "$f: no YAML frontmatter"; bad_fm=$((bad_fm + 1)); continue
    fi
    local name desc
    name=$(fm_get name "$f"); desc=$(fm_get description "$f")
    local dir; dir=$(basename "$(dirname "$f")")

    [ -n "$name" ] || { err "$f: frontmatter has no 'name'"; bad_fm=$((bad_fm + 1)); }
    if [ -n "$name" ] && [ "$name" != "$dir" ]; then
      err "$f: name '$name' does not match directory '$dir'"
    fi
    if [ -z "$desc" ]; then
      err "$f: frontmatter has no 'description' — the model cannot route to it"
      missing_desc=$((missing_desc + 1))
    elif [ "${#desc}" -lt 25 ]; then
      warn "$f: description is only ${#desc} chars — too vague to discriminate"
    fi

    [ -n "$name" ] && echo "$name" >> "$names_file"
    [ -n "$desc" ] && printf '%s\t%s\n' "$(echo "$desc" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9 ' | tr -s ' ')" "$f" >> "$descs_file"
  done < <(find .claude/skills -name SKILL.md -type f 2>/dev/null | sort)

  local dupes
  dupes=$(sort "$names_file" | uniq -d)
  if [ -n "$dupes" ]; then
    err "duplicate skill names: $(echo "$dupes" | tr '\n' ' ')"
  else
    ok "$total skills, no duplicate names"
  fi

  # Identical descriptions make routing a coin flip.
  local dupdesc
  dupdesc=$(cut -f1 "$descs_file" | sort | uniq -d | head -10)
  if [ -n "$dupdesc" ]; then
    err "skills share identical descriptions (routing cannot discriminate):"
    while IFS= read -r d; do
      [ -n "$d" ] || continue
      printf '        %s\n' "$(grep -F "$d" "$descs_file" | cut -f2 | tr '\n' ' ')"
    done <<< "$dupdesc"
  else
    ok "no two skills share an identical description"
  fi

  [ "$missing_desc" -eq 0 ] && ok "every skill has a description"
  rm -f "$names_file" "$descs_file"
}

# ===================================================================== agents ==

check_agents() {
  head_ "agents"
  [ -d .claude/agents ] || { warn ".claude/agents does not exist"; return; }

  local symlinks
  symlinks=$(find .claude/agents -type l 2>/dev/null | wc -l | tr -d ' ')
  if [ "$symlinks" -gt 0 ]; then
    err ".claude/agents contains $symlinks symlink(s) — specialists must be real files, not a mirrored catalog"
  else
    ok "no symlinked agents"
  fi

  local total=0 names_file
  names_file=$(mktemp)
  while IFS= read -r f; do
    case "$f" in *_TEMPLATE*|*README*|*REGISTRY*) continue ;; esac
    total=$((total + 1))
    if ! head -1 "$f" | grep -q '^---[[:space:]]*$'; then
      err "$f: no YAML frontmatter"; continue
    fi
    local name desc tools
    name=$(fm_get name "$f"); desc=$(fm_get description "$f"); tools=$(fm_get tools "$f")
    [ -n "$name" ] || err "$f: frontmatter has no 'name'"
    if [ -z "$desc" ]; then
      err "$f: frontmatter has no 'description' — the model cannot route to it"
    elif [ "${#desc}" -lt 40 ]; then
      warn "$f: description is ${#desc} chars — too vague for automatic routing"
    fi
    # A reviewer that can write is not a reviewer. Trust the agent's own claim rather
    # than guessing from its name: if the description says read-only, hold it to that.
    # Bash counts as write capability — `sh -c 'rm -rf x'` needs no Edit tool.
    if echo "$desc" | grep -qiE 'read-only'; then
      if echo "$tools" | grep -qE '\b(Write|Edit|NotebookEdit)\b'; then
        err "$f: declares read-only but holds write tools ($tools)"
      fi
      if echo "$tools" | grep -qE '\bBash\b'; then
        err "$f: declares read-only but holds Bash, which is write capability ($tools)"
      fi
    fi

    # Reject frontmatter keys that do not exist in Claude Code, so a typo fails loudly
    # instead of being silently ignored.
    while IFS= read -r key; do
      case "$key" in
        name|description|tools|disallowedTools|model|permissionMode|maxTurns|skills) ;;
        mcpServers|hooks|memory|background|effort|isolation|color|initialPrompt) ;;
        '') ;;
        *) err "$f: unknown agent frontmatter key '$key'" ;;
      esac
    done < <(frontmatter "$f" | sed -n 's/^\([a-zA-Z_][a-zA-Z0-9_-]*\)[[:space:]]*:.*/\1/p')
    [ -n "$name" ] && echo "$name" >> "$names_file"
  done < <(find .claude/agents -maxdepth 2 -name '*.md' -type f 2>/dev/null | sort)

  local dupes; dupes=$(sort "$names_file" | uniq -d)
  [ -n "$dupes" ] && err "duplicate agent names: $(echo "$dupes" | tr '\n' ' ')" || ok "$total agents, no duplicate names"

  if [ "$total" -gt 25 ]; then
    err "$total project subagents — above the 25 ceiling; each additional agent must justify a separate context"
  else
    ok "$total project subagents (ceiling: 25)"
  fi
  rm -f "$names_file"
}

# ====================================================================== rules ==

check_rules() {
  head_ "rules"
  if [ ! -d .claude/rules ]; then
    warn ".claude/rules does not exist — path-scoped guidance has nowhere to live"
    return
  fi
  local total=0
  while IFS= read -r f; do
    total=$((total + 1))
    head -1 "$f" | grep -q '^---[[:space:]]*$' || { err "$f: no YAML frontmatter"; continue; }
    local desc scope
    desc=$(fm_get description "$f")
    scope=$(frontmatter "$f" | grep -cE '^[[:space:]]*(paths|globs|appliesTo|scope)[[:space:]]*:')
    [ -n "$desc" ] || err "$f: frontmatter has no 'description'"
    [ "$scope" -gt 0 ] || warn "$f: no path scoping key — an unscoped rule is always-loaded context"
    local lines; lines=$(wc -l < "$f" | tr -d ' ')
    [ "$lines" -gt 120 ] && warn "$f: $lines lines — rules should be short and enforceable"
  done < <(find .claude/rules -name '*.md' -type f 2>/dev/null | sort)
  ok "$total rule file(s)"
}

# =================================================================== commands ==

check_commands() {
  head_ "commands"
  [ -d .claude/commands ] || { ok ".claude/commands does not exist (skills are the command surface)"; return; }
  local json
  json=$(find .claude/commands -name '*.json' -type f 2>/dev/null)
  if [ -n "$json" ]; then
    err "Claude Code does not load .json commands; these files are inert:"
    printf '        %s\n' $json
  else
    ok "no obsolete .json command definitions"
  fi
}

# ===================================================================== models ==

check_models() {
  head_ "models"
  local found=0
  while IFS= read -r f; do
    head -1 "$f" | grep -q '^---[[:space:]]*$' || continue
    local m; m=$(fm_get model "$f")
    [ -n "$m" ] || continue
    found=$((found + 1))
    if echo "$m" | grep -qE '[0-9]{8}$|^claude-[0-9]|^claude-(sonnet|opus|haiku)-[0-9]'; then
      err "$f: pinned dated model '$m' — use an alias so configuration follows model upgrades"
    elif ! echo " $VALID_MODELS " | grep -q " $m "; then
      err "$f: unknown model value '$m' (valid: $VALID_MODELS)"
    fi
  done < <(active_md_files)
  [ "$found" -eq 0 ] && ok "no model pins in active tooling (everything inherits)" || ok "$found model binding(s) checked"
}

# ====================================================================== tools ==

check_tools() {
  head_ "tools"
  local legacy
  legacy=$(grep -rlE '\bTask\b[[:space:]]*(tool|,)|allowed-tools:.*\bTask\b|tools:.*\bTask\b' \
            CLAUDE.md AGENTS.md .claude/skills .claude/agents .claude/rules .claude/commands 2>/dev/null \
          | grep -vE "$BRANDING_ALLOWLIST_RE" | sort -u)
  if [ -n "$legacy" ]; then
    err "legacy 'Task' tool referenced (current Claude Code uses 'Agent') in $(echo "$legacy" | wc -l | tr -d ' ') file(s):"
    printf '        %s\n' $(echo "$legacy" | head -15)
  else
    ok "no legacy 'Task' tool references"
  fi

  local bad=0
  while IFS= read -r f; do
    head -1 "$f" | grep -q '^---[[:space:]]*$' || continue
    local list
    list=$(fm_get tools "$f"; fm_get allowed-tools "$f"; fm_get disallowed-tools "$f")
    [ -n "$list" ] || continue
    for t in $(echo "$list" | tr ',' ' '); do
      t="${t%%(*}"; t=$(echo "$t" | tr -d ' "'"'"'')
      [ -n "$t" ] || continue
      case "$t" in mcp__*|\*) continue ;; esac
      if ! echo " $VALID_TOOLS " | grep -q " $t "; then
        err "$f: unknown tool name '$t'"; bad=$((bad + 1))
      fi
    done
  done < <(active_md_files)
  [ "$bad" -eq 0 ] && ok "all declared tool names are real"
}

# =================================================================== branding ==

check_branding() {
  head_ "branding"
  local hits=0
  for term in archer supreme cosmic legendary mycelial mycelialize delta-force navy-seal green-beret blitzkrieg commando; do
    local found
    found=$(grep -rniE "\b$term" CLAUDE.md AGENTS.md .claude/skills .claude/agents .claude/rules .claude/commands .claude/hooks 2>/dev/null \
            | grep -viE 'supreme court|nejvyšší soud|nejvyssi soud' \
            | cut -d: -f1 | grep -vE "$BRANDING_ALLOWLIST_RE" | sort -u)
    if [ -n "$found" ]; then
      local n; n=$(echo "$found" | wc -l | tr -d ' ')
      err "banned term '$term' in $n active file(s): $(echo "$found" | head -5 | tr '\n' ' ')"
      hits=$((hits + n))
    fi
  done
  [ "$hits" -eq 0 ] && ok "active control plane is free of branded terminology"
}

# =================================================================== dangling ==

check_dangling() {
  head_ "dangling references"
  local dangling=0 checked=0
  while IFS= read -r f; do
    local dir; dir=$(dirname "$f")
    while IFS= read -r target; do
      [ -n "$target" ] || continue
      # A leading `/` is an application route (e.g. /developers/), not a filesystem path.
      # Those belong to the web app's link checker, not to this one.
      case "$target" in http*|mailto:*|\#*|/*|'') continue ;; esac
      target="${target%%#*}"; target="${target%%\?*}"
      [ -n "$target" ] || continue
      checked=$((checked + 1))
      if [ ! -e "$target" ] && [ ! -e "$dir/$target" ]; then
        err "$f → missing target: $target"
        dangling=$((dangling + 1))
      fi
    done < <(grep -oE '\]\([^)]+\)' "$f" 2>/dev/null | sed 's/^](//; s/)$//')
  done < <(active_md_files)
  [ "$dangling" -eq 0 ] && ok "$checked link target(s) checked, none dangling"
}

# ============================================================== agent-refs ==

# A skill that names an agent which does not exist sends the model after a
# specialist it cannot resolve. This is easy to introduce by renaming agents and
# forgetting the prose that referenced them, so check it rather than trusting care.
check_agentrefs() {
  head_ "agent references"
  [ -d .claude/agents ] || { warn ".claude/agents does not exist"; return; }

  local known missing=0
  known=$(find .claude/agents -maxdepth 1 -name '*.md' -exec basename {} .md \; 2>/dev/null | sort -u)

  # Agent types the harness supplies; a skill may legitimately name these.
  local builtin="general-purpose Explore Plan claude statusline-setup"

  local suffixes='(primary|specialists?|scribe|commander|coordinator|supreme|scout|executor|commandos?|expert|operative|guru)'

  while IFS= read -r pair; do
    [ -n "$pair" ] || continue
    local f="${pair%%|*}" n="${pair##*|}"
    echo "$known" | grep -qx "$n" && continue
    echo " $builtin " | grep -q " $n " && continue
    err "$f references agent '$n', which has no file in .claude/agents/"
    missing=$((missing + 1))
  done < <(
    for f in $(find .claude/skills .claude/rules -name '*.md' -type f 2>/dev/null) CLAUDE.md AGENTS.md; do
      [ -f "$f" ] || continue
      grep -oE "[a-z][a-z0-9]*(-[a-z0-9]+)*-$suffixes" "$f" 2>/dev/null \
        | sort -u | sed "s|^|$f\||"
    done | sort -u
  )

  [ "$missing" -eq 0 ] && ok "every referenced agent exists"
}

# ================================================================= collisions ==

check_collisions() {
  head_ "built-in collisions"
  local hits=0
  for d in .claude/skills/*/; do
    [ -d "$d" ] || continue
    local n; n=$(basename "$d")
    if echo " $BUILTIN_COMMANDS " | grep -q " $n "; then
      err "skill '/$n' shadows a Claude Code built-in — delete, rename, or justify in docs/development/claude-code-tooling.md"
      hits=$((hits + 1))
    fi
  done
  [ "$hits" -eq 0 ] && ok "no skill shadows a built-in command"
}

# =================================================================== settings ==

check_settings() {
  head_ "settings"
  if [ -f .claude/settings.local.json ] && git ls-files --error-unmatch .claude/settings.local.json >/dev/null 2>&1; then
    err ".claude/settings.local.json is tracked in git — local settings must not be committed"
  else
    ok "settings.local.json is not tracked"
  fi

  for s in .claude/settings.json .claude/settings.local.json; do
    [ -f "$s" ] || continue
    if command -v python3 >/dev/null 2>&1; then
      python3 -c "import json,sys; json.load(open('$s'))" 2>/dev/null \
        && ok "$s is valid JSON" || err "$s is not valid JSON"
    fi
    grep -qE '"Bash\(\.\*\)"|"Bash\(\*\)"' "$s" 2>/dev/null \
      && err "$s grants blanket shell access (Bash(.*)) — narrow it"
    grep -qiE '"(api[_-]?key|token|secret|password)"[[:space:]]*:' "$s" 2>/dev/null \
      && err "$s appears to contain a credential"
    while IFS= read -r p; do
      [ -n "$p" ] && warn "$s contains a user-specific absolute path: $p"
    done < <(grep -oE '/Users/[a-zA-Z0-9_.-]+' "$s" 2>/dev/null | sort -u)
    # A permission entry for a command that no longer exists is dead configuration.
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      [ -d ".claude/skills/$c" ] || warn "$s: dead SlashCommand permission for a skill that no longer exists: /$c"
    done < <(grep -oE '"SlashCommand\(/[a-z0-9-]+' "$s" 2>/dev/null | sed 's/.*(\///' | sort -u)
  done
}

# ======================================================================= main ==

printf '%sClaude tooling lint%s  —  %s\n' "$C_DIM" "$C_OFF" "$REPO_ROOT"

for c in $CHECKS; do
  should_run "$c" && "check_$c"
done

printf '\n%s────────────%s\n' "$C_DIM" "$C_OFF"
printf 'errors: %d   warnings: %d\n' "$ERRORS" "$WARNINGS"

if [ "$ERRORS" -gt 0 ] && [ "$WARN_ONLY" -eq 0 ]; then
  exit 1
fi
exit 0
