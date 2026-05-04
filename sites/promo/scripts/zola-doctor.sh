#!/usr/bin/env bash
# zola-doctor.sh — diagnostic for promo Zola build health.
#
# 🇨🇿 Reportuje stav buildu: aktivní zola procesy (globálně + repo-local),
#            velikosti content/static/public, největší soubory, detekce
#            rekurzivního výstupu, paměťový limit, verze Zola.
#            Bezpečné — nemodifikuje nic.
#
# Usage:
#   sites/promo/scripts/zola-doctor.sh
#   sites/promo/scripts/zola-doctor.sh --json   # machine-readable output

# Note: deliberately NOT using `set -o pipefail` here because the doctor
# uses many `<cmd> | head -N` patterns where the upstream command receives
# SIGPIPE when head closes early. Pipefail would treat that as failure and
# abort the report mid-way. We use defensive `|| true` everywhere else.
set -Eeuo

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO_DIR="$(dirname "$SCRIPT_DIR")"
REPO_ROOT="$(cd "$PROMO_DIR/../.." && pwd)"

JSON_OUT=0
[[ "${1:-}" == "--json" ]] && JSON_OUT=1

# ───────────────────────────────────────────────────────────────────────────
# Helpers
# ───────────────────────────────────────────────────────────────────────────
hr() { echo "═══════════════════════════════════════════════════════════════════"; }

dir_size_h() {
    local d="$1"
    [[ -d "$d" ]] || { echo "(missing)"; return; }
    /usr/bin/du -sh "$d" 2>/dev/null | awk '{print $1}'
}

dir_size_kb() {
    local d="$1"
    [[ -d "$d" ]] || { echo 0; return; }
    /usr/bin/du -sk "$d" 2>/dev/null | awk '{print $1}'
}

list_repo_local_zola_pids() {
    local pids=""
    local all_pids
    all_pids="$(pgrep -x zola 2>/dev/null || true)"
    [[ -z "$all_pids" ]] && { echo ""; return 0; }
    for pid in $all_pids; do
        local cwd=""
        if [[ -r "/proc/$pid/cwd" ]]; then
            cwd="$(readlink "/proc/$pid/cwd" 2>/dev/null || true)"
        elif command -v lsof >/dev/null 2>&1; then
            cwd="$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | awk '/^n/{print substr($0,2)}' | head -1)"
        fi
        [[ -n "$cwd" && "$cwd" == "$REPO_ROOT"* ]] && pids+="$pid "
    done
    echo "$pids" | sed 's/[[:space:]]*$//'
}

# ───────────────────────────────────────────────────────────────────────────
# Collect facts
# ───────────────────────────────────────────────────────────────────────────
collect() {
    ZOLA_VERSION="$(zola --version 2>/dev/null | head -1 || echo 'NOT INSTALLED')"
    NODE_VERSION="$(node --version 2>/dev/null || echo 'NOT INSTALLED')"

    ALL_ZOLA_PIDS="$(pgrep -x zola 2>/dev/null | tr '\n' ' ' | sed 's/[[:space:]]*$//' || true)"
    REPO_ZOLA_PIDS="$(list_repo_local_zola_pids)"

    CONTENT_SIZE="$(dir_size_h "$PROMO_DIR/content")"
    STATIC_SIZE="$(dir_size_h "$PROMO_DIR/static")"
    PUBLIC_SIZE="$(dir_size_h "$PROMO_DIR/public")"

    MD_COUNT="$(find -L "$PROMO_DIR/content" -type f -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
    HTML_COUNT=0
    [[ -d "$PROMO_DIR/public" ]] && HTML_COUNT="$(find "$PROMO_DIR/public" -type f -name '*.html' 2>/dev/null | wc -l | tr -d ' ')"

    # Find ALL public-prefixed dirs at top of promo (potential leftovers)
    LEFTOVER_DIRS=""
    while IFS= read -r d; do
        [[ -z "$d" ]] && continue
        local base
        base="$(basename "$d")"
        local size
        size="$(dir_size_h "$d")"
        LEFTOVER_DIRS+="$base|$size"$'\n'
    done < <(find "$PROMO_DIR" -maxdepth 1 -type d -name 'public*' 2>/dev/null)

    # Recursive output detection: public/public, static/public, etc.
    RECURSION_FOUND=""
    if [[ -d "$PROMO_DIR/public/public" ]]; then RECURSION_FOUND+="public/public "; fi
    if find "$PROMO_DIR/static" -maxdepth 2 -type d -name 'public*' 2>/dev/null | grep -q .; then
        RECURSION_FOUND+="static/public* "
    fi
    if find "$PROMO_DIR/content" -maxdepth 3 -type d -name 'public*' 2>/dev/null | grep -q .; then
        RECURSION_FOUND+="content/public* "
    fi

    # Largest 20 files in static/ (these get copied verbatim into output)
    LARGEST_STATIC="$(find "$PROMO_DIR/static" -type f -exec /usr/bin/du -k {} + 2>/dev/null | sort -rn | head -20)"

    # Mem limits (current shell)
    MEM_LIMIT_V="$(ulimit -v 2>/dev/null || echo unlimited)"
    MEM_LIMIT_M="$(ulimit -m 2>/dev/null || echo unlimited)"

    # Free memory (best-effort, platform-aware)
    FREE_MEM_MB=unknown
    if command -v vm_stat >/dev/null 2>&1; then
        # macOS — sum free + inactive pages × pagesize.
        # `vm_stat` first line: "Mach Virtual Memory Statistics: (page size of 16384 bytes)"
        local vm_first_line
        vm_first_line="$(/usr/bin/vm_stat 2>/dev/null | sed -n '1p' || echo '')"
        local pagesize=4096
        if [[ "$vm_first_line" =~ page\ size\ of\ ([0-9]+) ]]; then
            pagesize="${BASH_REMATCH[1]}"
        fi
        local free_pages inactive_pages
        free_pages="$(/usr/bin/vm_stat 2>/dev/null | awk '/Pages free/ {gsub(/\./,"",$3); print $3+0}' || echo 0)"
        inactive_pages="$(/usr/bin/vm_stat 2>/dev/null | awk '/Pages inactive/ {gsub(/\./,"",$3); print $3+0}' || echo 0)"
        if [[ "$free_pages" =~ ^[0-9]+$ && "$inactive_pages" =~ ^[0-9]+$ ]]; then
            FREE_MEM_MB=$(( (free_pages + inactive_pages) * pagesize / 1024 / 1024 ))
        fi
    elif [[ -r /proc/meminfo ]]; then
        FREE_MEM_MB="$(awk '/^MemAvailable/ {print int($2/1024)}' /proc/meminfo 2>/dev/null || echo unknown)"
    fi
}

# ───────────────────────────────────────────────────────────────────────────
# Render report
# ───────────────────────────────────────────────────────────────────────────
render_text() {
    hr
    echo "🩺  ZOLA DOCTOR — Promo Build Health Diagnostic"
    hr
    echo "Repo:  $REPO_ROOT"
    echo "Promo: $PROMO_DIR"
    echo
    echo "─── Tool versions"
    echo "  zola:  $ZOLA_VERSION"
    echo "  node:  $NODE_VERSION"
    echo
    echo "─── Active Zola processes"
    if [[ -z "$ALL_ZOLA_PIDS" ]]; then
        echo "  global: (none)"
    else
        echo "  global pids: $ALL_ZOLA_PIDS"
    fi
    if [[ -z "$REPO_ZOLA_PIDS" ]]; then
        echo "  repo-local: (none)  ✅"
    else
        echo "  repo-local pids: $REPO_ZOLA_PIDS  ⚠️"
        for pid in $REPO_ZOLA_PIDS; do
            ps -o pid,etime,rss,command -p "$pid" 2>/dev/null | sed 's/^/    /' || true
        done
    fi
    echo
    echo "─── Content sizes"
    echo "  content/  $CONTENT_SIZE   ($MD_COUNT markdown files)"
    echo "  static/   $STATIC_SIZE"
    echo "  public/   $PUBLIC_SIZE   ($HTML_COUNT HTML files)"
    echo
    echo "─── Output directories under sites/promo/"
    if [[ -z "$LEFTOVER_DIRS" ]]; then
        echo "  (none)"
    else
        echo "$LEFTOVER_DIRS" | awk -F'|' 'NF==2 {printf "  %-32s  %s\n", $1, $2}'
    fi
    echo
    echo "─── Recursion detection"
    if [[ -z "$RECURSION_FOUND" ]]; then
        echo "  (none) ✅"
    else
        echo "  ⚠️  FOUND: $RECURSION_FOUND"
        echo "  Action: remove these directories — they will cause memory blowup."
    fi
    echo
    echo "─── Largest 20 files in static/ (copied verbatim into every build)"
    if [[ -z "$LARGEST_STATIC" ]]; then
        echo "  (static/ missing or empty)"
    else
        echo "$LARGEST_STATIC" | awk '{printf "  %8d KB  %s\n", $1, $2}'
    fi
    echo
    echo "─── Memory environment"
    echo "  ulimit -v (virtual KB): $MEM_LIMIT_V"
    echo "  ulimit -m (RSS KB):     $MEM_LIMIT_M"
    echo "  free memory (MB):       $FREE_MEM_MB"
    echo
    hr

    # Top-level summary verdict
    local issues=0
    [[ -n "$REPO_ZOLA_PIDS" ]] && issues=$((issues+1))
    [[ -n "$RECURSION_FOUND" ]] && issues=$((issues+1))
    if [[ "$issues" -eq 0 ]]; then
        echo "✅ HEALTHY — no zombie processes, no recursion, ready to build."
    else
        echo "⚠️  $issues issue(s) detected — review above before next build."
    fi
    hr
    return "$issues"
}

render_json() {
    cat <<JSON
{
  "repo": "$REPO_ROOT",
  "promo": "$PROMO_DIR",
  "zola_version": "$ZOLA_VERSION",
  "node_version": "$NODE_VERSION",
  "global_zola_pids": "$ALL_ZOLA_PIDS",
  "repo_local_zola_pids": "$REPO_ZOLA_PIDS",
  "sizes": {
    "content": "$CONTENT_SIZE",
    "static": "$STATIC_SIZE",
    "public": "$PUBLIC_SIZE"
  },
  "counts": {
    "markdown_files": $MD_COUNT,
    "html_files": $HTML_COUNT
  },
  "recursion_found": "$RECURSION_FOUND",
  "free_memory_mb": "$FREE_MEM_MB",
  "ulimit_virtual_kb": "$MEM_LIMIT_V"
}
JSON
}

# ───────────────────────────────────────────────────────────────────────────
# Main
# ───────────────────────────────────────────────────────────────────────────
collect
if [[ "$JSON_OUT" == "1" ]]; then
    render_json
    exit 0
else
    render_text
fi
