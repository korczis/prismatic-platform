#!/usr/bin/env bash
# safe-zola-build.sh — bounded, observable, fail-fast Zola build wrapper.
#
# 🇨🇿 Záměr: zabránit 8GB+ memory peakům, zombie procesům a rekurzi výstupu.
#            Žádný unbounded `zola serve`. Žádné `&` bez trapu. Žádné nekonečné
#            smyčky. Každý krok je ohraničený (ulimit, timeout) a logovaný.
#
# Usage:
#   sites/promo/scripts/safe-zola-build.sh                    # default: target=github, output=public
#   TARGET=canonical sites/promo/scripts/safe-zola-build.sh
#   OUTPUT_DIR=public-test BASE_URL=http://localhost:8787 \
#     sites/promo/scripts/safe-zola-build.sh
#
# Environment:
#   TARGET            Deploy target preset (github|canonical|fly|gitlab|local). Default: github.
#   BASE_URL          Direct override (skips targets.sh resolution).
#   OUTPUT_DIR        Output directory under sites/promo/. Default: public.
#   STRATEGY          fast|thorough — fast skips post-build link check. Default: fast.
#   ZOLA_MEM_LIMIT_MB Peak RSS budget in MB. Default: 4096 (advisory; soft signal).
#   ZOLA_TIMEOUT_SEC  Hard wall-clock cap for the build. Default: 1800
#                     (full builds with 8000+ pages take ~700s; 600s timeout
#                     was killing builds mid-write, producing silent partial
#                     output dirs with ~1100 of 8188 expected pages).
#   FORCE             1 = kill any stale repo-local Zola before starting. Default: 0 (refuse).
#   QUIET             1 = suppress stage banners. Default: 0.
#   RAYON_NUM_THREADS Cap parallelism in Zola's rendering pool. Default: 1.
#                     Why: per session memory feedback_zola_oom_concurrent_sessions.md,
#                     unconstrained parallelism produces 8-14 GB peak RSS and OOM-kills
#                     at ~1200/4366 pages on 16 GB systems. Setting RAYON_NUM_THREADS=1
#                     keeps peak RSS to ~1.3 GB at the cost of 25-30 min vs 5-10 min
#                     wall clock. Build success > build speed. Override to N>1 only
#                     when the runner has confirmed >8 GB free RAM AND nothing else
#                     concurrent (no other zola, no parallel mix tasks).
#
# Exit codes:
#   0   build succeeded, output verified, no orphans
#   2   stale repo-local Zola process active and FORCE != 1
#   3   build timed out (ZOLA_TIMEOUT_SEC exceeded)
#   4   build failed (zola returned non-zero)
#   5   output verification failed (no HTML produced)
#   6   peak memory exceeded ZOLA_MEM_LIMIT_MB (advisory; build succeeded)
#   7   recursion detected (output dir nested under static/ or content/)
#   8   deny-terms gate triggered (build output contains confidential strings;
#       see sites/promo/.deny-terms — added after the 2026-05-06 incident)

set -Eeuo pipefail

# ───────────────────────────────────────────────────────────────────────────
# Locate paths
# ───────────────────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO_DIR="$(dirname "$SCRIPT_DIR")"
REPO_ROOT="$(cd "$PROMO_DIR/../.." && pwd)"

# shellcheck source=targets.sh
source "$SCRIPT_DIR/targets.sh"

# ───────────────────────────────────────────────────────────────────────────
# Configuration (with defaults)
# ───────────────────────────────────────────────────────────────────────────
TARGET="${TARGET:-github}"
OUTPUT_DIR="${OUTPUT_DIR:-public}"
STRATEGY="${STRATEGY:-fast}"

# Resolve $OUTPUT_DIR to an absolute path. When OUTPUT_DIR is absolute (e.g.
# /private/tmp/prismatic-promo-fresh from deploy-to-github-pages.sh), prefixing
# it with $PROMO_DIR produces a malformed path with `//` that bash treats as
# the relative path $PROMO_DIR/<absolute-tail>, which doesn't exist and trips
# verify_output() with a spurious "verification failed" — even after a
# successful build (rc=0) and successful git push. Discovered 2026-05-04.
resolve_out_abs() {
    case "$OUTPUT_DIR" in
        /*) echo "$OUTPUT_DIR" ;;
        *)  echo "$PROMO_DIR/$OUTPUT_DIR" ;;
    esac
}
ZOLA_MEM_LIMIT_MB="${ZOLA_MEM_LIMIT_MB:-4096}"
ZOLA_TIMEOUT_SEC="${ZOLA_TIMEOUT_SEC:-1800}"
FORCE="${FORCE:-0}"
QUIET="${QUIET:-0}"

# Memory-safe default: single-threaded rendering caps RSS at ~1.3 GB instead
# of the 8-14 GB peak observed with unconstrained parallelism on this content
# set. Export to child zola process. Caller can override (e.g. on a CI box
# with confirmed headroom) by setting RAYON_NUM_THREADS=N before invoking.
export RAYON_NUM_THREADS="${RAYON_NUM_THREADS:-1}"

if [[ -n "${BASE_URL:-}" ]]; then
    : # explicit override; use as-is
elif [[ "$TARGET" == "local" ]]; then
    BASE_URL=""
else
    BASE_URL="$(resolve_base_url "$TARGET")"
fi

# ───────────────────────────────────────────────────────────────────────────
# Logging helpers
# ───────────────────────────────────────────────────────────────────────────
log() {
    [[ "$QUIET" == "1" ]] || echo "[safe-zola-build] $*" >&2
}

die() {
    local code="$1"; shift
    echo "[safe-zola-build] FATAL: $*" >&2
    exit "$code"
}

# ───────────────────────────────────────────────────────────────────────────
# State (mutable, used by trap)
# ───────────────────────────────────────────────────────────────────────────
ZOLA_PID=""
MONITOR_PID=""
PEAK_RSS_KB=0
START_EPOCH=0

cleanup() {
    local exit_code=$?

    # Release the deploy advisory lock first so any waiting pre-push can proceed.
    if [[ -n "${DEPLOY_LOCK:-}" && -f "$DEPLOY_LOCK" ]]; then
        rm -f "$DEPLOY_LOCK" 2>/dev/null || true
    fi

    # Reap monitor first (it watches zola)
    if [[ -n "$MONITOR_PID" ]] && kill -0 "$MONITOR_PID" 2>/dev/null; then
        kill "$MONITOR_PID" 2>/dev/null || true
        wait "$MONITOR_PID" 2>/dev/null || true
    fi

    # If our tracked zola PID is still alive, terminate it gracefully
    if [[ -n "$ZOLA_PID" ]] && kill -0 "$ZOLA_PID" 2>/dev/null; then
        log "Cleanup: terminating zola pid=$ZOLA_PID (TERM)"
        kill -TERM "$ZOLA_PID" 2>/dev/null || true
        for _ in 1 2 3 4 5; do
            kill -0 "$ZOLA_PID" 2>/dev/null || break
            sleep 1
        done
        if kill -0 "$ZOLA_PID" 2>/dev/null; then
            log "Cleanup: zola pid=$ZOLA_PID still alive after TERM, sending KILL"
            kill -KILL "$ZOLA_PID" 2>/dev/null || true
        fi
        wait "$ZOLA_PID" 2>/dev/null || true
    fi

    # Defense-in-depth: scan for any repo-local zola we may have missed
    # (e.g. PID we forgot to track, child of timeout(1) wrapper, etc.).
    if command -v pgrep >/dev/null 2>&1; then
        local stragglers
        stragglers="$(list_repo_local_zola_pids 2>/dev/null || true)"
        if [[ -n "$stragglers" ]]; then
            log "Cleanup: found untracked repo-local zola pids: $stragglers"
            for p in $stragglers; do
                kill -TERM "$p" 2>/dev/null || true
            done
            sleep 2
            for p in $stragglers; do
                kill -0 "$p" 2>/dev/null && kill -KILL "$p" 2>/dev/null || true
            done
        fi
    fi

    return "$exit_code"
}
trap cleanup EXIT INT TERM HUP

# ───────────────────────────────────────────────────────────────────────────
# Repo-scoped stale-process guard
# Only matches zola processes whose CWD is inside this repo. macOS/Linux portable.
# ───────────────────────────────────────────────────────────────────────────
list_repo_local_zola_pids() {
    local pids=""
    # Find all zola pids, then filter by CWD via lsof or /proc.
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
        if [[ -n "$cwd" && "$cwd" == "$REPO_ROOT"* ]]; then
            pids+="$pid "
        fi
    done
    echo "$pids" | sed 's/[[:space:]]*$//'
}

guard_stale_processes() {
    local stale
    stale="$(list_repo_local_zola_pids)"
    if [[ -z "$stale" ]]; then
        log "Stale-process guard: no repo-local zola processes — proceeding."
        return 0
    fi

    log "Stale-process guard: detected repo-local zola pids: $stale"

    if [[ "$FORCE" != "1" ]]; then
        echo "[safe-zola-build] REFUSING to start: stale repo-local zola process(es) active: $stale" >&2
        echo "[safe-zola-build] Pass FORCE=1 to terminate them first, OR investigate manually:" >&2
        for pid in $stale; do
            echo "  pid=$pid  ps -o pid,etime,rss,command -p $pid" >&2
        done
        die 2 "stale zola processes refuse-to-overlap (FORCE=0)"
    fi

    log "FORCE=1: terminating stale repo-local zola pids."
    for pid in $stale; do
        log "  kill -TERM $pid"
        kill -TERM "$pid" 2>/dev/null || true
    done
    sleep 2
    for pid in $stale; do
        if kill -0 "$pid" 2>/dev/null; then
            log "  kill -KILL $pid (did not respond to TERM)"
            kill -KILL "$pid" 2>/dev/null || true
        fi
    done
}

# ───────────────────────────────────────────────────────────────────────────
# Recursion guard — refuse to build if output would be ingested as input
# ───────────────────────────────────────────────────────────────────────────
guard_recursion() {
    local out_abs="$(resolve_out_abs)"

    # Reject output paths nested inside content/, static/, or templates/
    case "$out_abs" in
        "$PROMO_DIR/content"/*|"$PROMO_DIR/static"/*|"$PROMO_DIR/templates"/*)
            die 7 "OUTPUT_DIR=$OUTPUT_DIR resolves under content/static/templates — would cause recursion."
            ;;
    esac

    # Refuse if static/ contains a directory named like an output dir
    if find "$PROMO_DIR/static" -maxdepth 2 -type d -name 'public*' 2>/dev/null | grep -q .; then
        die 7 "static/ contains a public* subdirectory — would be re-ingested. Move it out of static/."
    fi

    # Strip nested .git from static/ + content/ before zola copies them.
    # A nested .git becomes a gitlink (mode 160000) when the deploy script
    # runs `git add .` on the build output, which crashes GH Pages Checkout
    # with exit 128 ("fatal: No url found for submodule path").
    local nested_git_dirs
    nested_git_dirs=$(find "$PROMO_DIR/static" "$PROMO_DIR/content" -name ".git" -type d 2>/dev/null)
    if [[ -n "$nested_git_dirs" ]]; then
        log "Stripping nested .git directories (would crash GH Pages Checkout):"
        echo "$nested_git_dirs" | sed 's|^|  |' >&2
        echo "$nested_git_dirs" | xargs rm -rf 2>/dev/null || true
    fi

    # Warn (not fatal) if static/cases/* contains tarballs or huge archives
    local huge_archives
    huge_archives="$(find "$PROMO_DIR/static" -type f \( -name '*.tar.gz' -o -name '*.zip' -o -name '*.tgz' \) -size +1M 2>/dev/null | head -5)"
    if [[ -n "$huge_archives" ]]; then
        log "WARN: static/ contains large archives that will be copied verbatim into $OUTPUT_DIR:"
        echo "$huge_archives" | sed 's|^|  |' >&2
    fi
}

# ───────────────────────────────────────────────────────────────────────────
# Memory monitor — samples RSS of zola pid every 1s, records peak.
# Writes peak into $PEAK_RSS_FILE so parent can read it after wait.
# ───────────────────────────────────────────────────────────────────────────
PEAK_RSS_FILE=""

monitor_memory() {
    local pid="$1"
    local out_file="$2"
    local peak=0
    while kill -0 "$pid" 2>/dev/null; do
        local rss
        rss="$(ps -o rss= -p "$pid" 2>/dev/null | awk '{print $1+0}' || echo 0)"
        if [[ "$rss" -gt "$peak" ]]; then
            peak="$rss"
            echo "$peak" > "$out_file"
        fi
        sleep 1
    done
}

# ───────────────────────────────────────────────────────────────────────────
# Run zola build (single invocation, bounded by timeout & ulimit)
# ───────────────────────────────────────────────────────────────────────────
run_build() {
    cd "$PROMO_DIR"

    # Clean output dir before build. Refuse paths outside an allowlist to
    # protect against accidental rm -rf / when OUTPUT_DIR is empty/malicious.
    # Allowlist: under PROMO_DIR (default `public`) OR scratch prefixes used
    # by deploy-to-github-pages.sh (/tmp/, /private/tmp/, /var/folders/ for
    # macOS mktemp). Anything else is rejected. Discovered 2026-05-04: the
    # original PROMO_DIR-only guard broke the deploy chain because
    # deploy-to-github-pages.sh sets DEPLOY_DIR=/private/tmp/prismatic-promo-fresh.
    local out_abs="$(resolve_out_abs)"
    if [[ -z "$out_abs" || "$out_abs" == "/" ]]; then
        die 7 "Refusing: resolved OUTPUT_DIR is empty or root ('$out_abs')."
    fi
    # Reject path-traversal: bash glob matches prefix literally, so a value like
    # '/tmp/../etc' would pass '/tmp/*' but rm -rf would target /etc. Reject any
    # '..' segment before the case statement runs.
    if [[ "$out_abs" == *"/../"* || "$out_abs" == *"/.." || "$out_abs" == "../"* ]]; then
        die 7 "Refusing: OUTPUT_DIR contains path traversal ('..') — '$out_abs'."
    fi
    case "$out_abs" in
        "$PROMO_DIR"/*) ;;
        /tmp/*|/private/tmp/*|/var/folders/*) ;;
        *) die 7 "Resolved OUTPUT_DIR='$out_abs' is outside the allowlist (PROMO_DIR, /tmp, /private/tmp, /var/folders). Refusing." ;;
    esac
    if [[ -d "$out_abs" ]]; then
        log "Cleaning previous output: $out_abs"
        rm -rf "$out_abs"
    elif [[ -e "$out_abs" ]]; then
        die 7 "OUTPUT_DIR exists but is not a directory: $out_abs"
    fi

    # Soft RSS limit via ulimit -v (virtual memory in KB).
    # Note: macOS ignores ulimit -v (no swap accounting); Linux honors it.
    # We set it as a defense-in-depth signal, not the only guard.
    local mem_limit_kb=$((ZOLA_MEM_LIMIT_MB * 1024))
    ulimit -v "$mem_limit_kb" 2>/dev/null || log "ulimit -v unsupported on this platform; relying on monitor + timeout"

    PEAK_RSS_FILE="$(mktemp -t safe-zola-peak.XXXXXX)"
    echo 0 > "$PEAK_RSS_FILE"

    # Concurrent-mix detection: pre-push hooks (mix compile, quality gates) and
    # zola build compete for memory on macOS with ≤24GB RAM. If kernel jetsam
    # fires, zola (largest non-essential) gets SIGKILL'd silently. Warn + write
    # an advisory lockfile so a human / hook can choose to defer.
    DEPLOY_LOCK="${DEPLOY_LOCK:-/tmp/.zola-deploy.lock}"
    echo "$$" > "$DEPLOY_LOCK"
    log "Wrote deploy lock: $DEPLOY_LOCK (pid $$)"
    if command -v pgrep >/dev/null 2>&1; then
        local mix_pids
        mix_pids="$(pgrep -lf 'mix (compile|check\.|quality|truth\.)' 2>/dev/null | head -3 || true)"
        if [[ -n "$mix_pids" ]]; then
            log "WARNING: mix tasks already running — concurrent memory pressure may SIGKILL zola:"
            echo "$mix_pids" | while read -r ln; do log "  $ln"; done
        fi
    fi

    log "Starting zola build:"
    log "  target=$TARGET  base_url=${BASE_URL:-<empty>}  output=$OUTPUT_DIR"
    log "  timeout=${ZOLA_TIMEOUT_SEC}s  mem_limit=${ZOLA_MEM_LIMIT_MB}MB  strategy=$STRATEGY"
    log "  rayon_threads=$RAYON_NUM_THREADS (lower = lower peak RSS, slower wall clock)"
    log "  ⚠️  AVOID running 'git push' / 'mix compile' / 'mix test' during this build"
    log "      (concurrent mix tasks cause OOM jetsam kills on macOS, see DEPLOY_LOCK)"

    START_EPOCH="$(date +%s)"

    # Compose zola args. --force lets zola write into an existing OUTPUT_DIR
    # (deploy-to-github-pages.sh pre-creates it via mkdir).
    local zola_args=(build --force --output-dir "$OUTPUT_DIR")
    if [[ -n "$BASE_URL" ]]; then
        zola_args=(build --force --base-url "$BASE_URL" --output-dir "$OUTPUT_DIR")
    fi

    # Run zola directly so $ZOLA_PID is the actual zola PID (not a timeout(1)
    # wrapper PID — that indirection breaks both monitor RSS sampling and the
    # cleanup trap, since trap only kills $ZOLA_PID and would miss the real
    # zola child of the timeout wrapper).
    zola "${zola_args[@]}" &
    ZOLA_PID=$!

    # Background memory monitor — samples actual zola RSS every 1s.
    monitor_memory "$ZOLA_PID" "$PEAK_RSS_FILE" &
    MONITOR_PID=$!

    # Bash-side timeout watchdog. Always active (no reliance on timeout(1)).
    # Records timeout fire into a flag file so post-wait classification knows
    # the build was killed by us, not by upstream zola error.
    local timeout_flag
    timeout_flag="$(mktemp -t safe-zola-timeout.XXXXXX)"
    (
        sleep "$ZOLA_TIMEOUT_SEC"
        if kill -0 "$ZOLA_PID" 2>/dev/null; then
            echo "TIMEOUT" > "$timeout_flag"
            log "WATCHDOG: ${ZOLA_TIMEOUT_SEC}s exceeded — TERM zola pid=$ZOLA_PID"
            kill -TERM "$ZOLA_PID" 2>/dev/null || true
            # Grace period before SIGKILL
            for _ in 1 2 3 4 5 6 7 8 9 10; do
                kill -0 "$ZOLA_PID" 2>/dev/null || break
                sleep 1
            done
            if kill -0 "$ZOLA_PID" 2>/dev/null; then
                log "WATCHDOG: zola did not exit after TERM — KILL"
                kill -KILL "$ZOLA_PID" 2>/dev/null || true
            fi
        fi
    ) &
    local watchdog_pid=$!

    local rc=0
    wait "$ZOLA_PID" || rc=$?

    # Watchdog and monitor will exit naturally once zola is gone; reap them.
    if kill -0 "$watchdog_pid" 2>/dev/null; then
        kill "$watchdog_pid" 2>/dev/null || true
        wait "$watchdog_pid" 2>/dev/null || true
    fi
    if kill -0 "$MONITOR_PID" 2>/dev/null; then
        kill "$MONITOR_PID" 2>/dev/null || true
        wait "$MONITOR_PID" 2>/dev/null || true
    fi
    MONITOR_PID=""
    ZOLA_PID=""

    # Defense-in-depth: if any repo-local zola survived (e.g. spawned child),
    # kill it now. Direct zola is single-process, but be paranoid.
    local survivors
    survivors="$(list_repo_local_zola_pids)"
    if [[ -n "$survivors" ]]; then
        log "Post-wait: surviving repo-local zola pids — terminating: $survivors"
        for p in $survivors; do
            kill -TERM "$p" 2>/dev/null || true
        done
        sleep 2
        for p in $survivors; do
            kill -0 "$p" 2>/dev/null && kill -KILL "$p" 2>/dev/null || true
        done
    fi

    local was_timeout=0
    if [[ -s "$timeout_flag" ]]; then
        was_timeout=1
    fi
    rm -f "$timeout_flag"

    PEAK_RSS_KB="$(cat "$PEAK_RSS_FILE" 2>/dev/null || echo 0)"
    rm -f "$PEAK_RSS_FILE"
    PEAK_RSS_FILE=""

    local end_epoch
    end_epoch="$(date +%s)"
    local duration=$((end_epoch - START_EPOCH))
    local peak_mb=$((PEAK_RSS_KB / 1024))

    log "Build finished: rc=$rc duration=${duration}s peak_rss=${peak_mb}MB timeout_fired=$was_timeout"

    # rc 143 = SIGTERM (our watchdog); 137 = SIGKILL (also our watchdog grace exhausted)
    if [[ "$was_timeout" == "1" || "$rc" == "143" || "$rc" == "137" ]]; then
        die 3 "build TIMED OUT after ${ZOLA_TIMEOUT_SEC}s (peak ${peak_mb}MB)"
    fi
    if [[ "$rc" != "0" ]]; then
        die 4 "zola build failed with exit code $rc (peak ${peak_mb}MB after ${duration}s)"
    fi
}

# ───────────────────────────────────────────────────────────────────────────
# Verify output
# ───────────────────────────────────────────────────────────────────────────
verify_output() {
    local out_abs="$(resolve_out_abs)"
    if [[ ! -d "$out_abs" ]]; then
        die 5 "verification failed: $out_abs does not exist"
    fi
    if [[ ! -f "$out_abs/index.html" ]]; then
        die 5 "verification failed: $out_abs/index.html missing"
    fi
    local html_count
    html_count="$(find "$out_abs" -name '*.html' -type f | wc -l | tr -d ' ')"
    if [[ "$html_count" -lt 10 ]]; then
        die 5 "verification failed: only $html_count HTML files in $out_abs (expected ≥10)"
    fi

    # Recursion sanity: refuse if public/public exists (Zola re-ingested its own output)
    if [[ -d "$out_abs/$OUTPUT_DIR" ]]; then
        die 7 "RECURSION DETECTED: $out_abs/$OUTPUT_DIR exists. Output was ingested as input."
    fi

    local total_size
    total_size="$(/usr/bin/du -sh "$out_abs" 2>/dev/null | awk '{print $1}')"
    log "Output verified: $html_count HTML files, total size $total_size"
}

# ───────────────────────────────────────────────────────────────────────────
# Post-build orphan check
# ───────────────────────────────────────────────────────────────────────────
post_build_orphan_check() {
    local orphans
    orphans="$(list_repo_local_zola_pids)"
    if [[ -n "$orphans" ]]; then
        log "WARN: post-build orphan zola processes detected: $orphans — terminating."
        for pid in $orphans; do
            kill -TERM "$pid" 2>/dev/null || true
        done
        sleep 1
        for pid in $orphans; do
            kill -KILL "$pid" 2>/dev/null || true
        done
        die 4 "orphan zola processes existed after build (now killed) — investigate"
    fi
    log "Post-build check: no orphan zola processes."
}

# ───────────────────────────────────────────────────────────────────────────
# Deny-terms gate — refuse to ship a build whose rendered output contains
# any confidential string from sites/promo/.deny-terms. Added after the
# 2026-05-06 incident in which two confidential DD case directories
# (DD-REDACTED-REDACTED-2026-04-21, 2026-04-28-kellner-cluster-amalar) ended up
# serving on https://prismatic-reality-com.github.io/prismatic-promo/ — see
# GitLab issue #1631 for the postmortem.
#
# The denylist is one regex per line, consumed via `grep -E -f`. Empty lines
# and lines starting with `#` are ignored. The scan covers HTML/XML/JSON/JS
# under $out_abs and skips binaries (-I) — limited to text artifacts that
# Pages actually serves.
#
# To allow a flagged term temporarily (e.g., it appears in a glossary entry
# explaining the term itself), set DENY_TERMS_BYPASS=1 — the gate logs the
# violation and continues. CI must NEVER set this; reserved for ad-hoc
# local builds where the operator has visually confirmed safety.
# ───────────────────────────────────────────────────────────────────────────
scan_for_confidential_terms() {
    local out_abs
    out_abs="$(resolve_out_abs)"
    local denylist="$PROMO_DIR/.deny-terms"

    # NDA gate (2026-12-01): the owner's denylist outside the repository, matched across
    # separators and diacritics, plus a refusal of any case dashboard. A publishing build
    # (the github target, or any CI build) fails closed without that denylist. No bypass.
    local require=""
    if [[ "$TARGET" == "github" || -n "${CI:-}" ]]; then require="--require"; fi
    command -v node >/dev/null 2>&1 || die 8 "NDA gate needs node; refusing to ship unscanned output"
    node "$SCRIPT_DIR/nda-scan-output.mjs" "$out_abs" $require \
        || die 8 "NDA gate triggered — build names an investigated subject or ships a case"

    if [[ ! -f "$denylist" ]]; then
        log "Deny-terms gate: no $denylist file found — gate skipped."
        return 0
    fi

    # Strip comments + blank lines into a temporary pattern file. `grep -E -f`
    # treats every non-empty line as an alternation, so we don't have to glue
    # them with `|` ourselves.
    local pattern_file
    pattern_file="$(mktemp -t deny-terms.XXXXXX)"
    # shellcheck disable=SC2064 — we want $pattern_file expanded NOW for trap.
    trap "rm -f '$pattern_file'" RETURN
    grep -vE '^\s*(#|$)' "$denylist" > "$pattern_file" || true

    local pattern_count
    pattern_count="$(wc -l < "$pattern_file" | tr -d ' ')"
    if [[ "$pattern_count" -eq 0 ]]; then
        log "Deny-terms gate: $denylist has no active patterns — gate skipped."
        return 0
    fi

    log "Deny-terms gate: scanning $out_abs for $pattern_count forbidden pattern(s)..."

    # -r recursive, -I skip binary, -l list files, -E extended regex, -f patterns,
    # --include limits to served text formats so we don't spend minutes grepping
    # vendor JS bundles or images.
    local hits
    hits="$(grep -rIlE \
        --include='*.html' --include='*.xml' --include='*.json' \
        --include='*.js' --include='*.txt' --include='*.md' \
        -f "$pattern_file" "$out_abs" 2>/dev/null || true)"

    if [[ -z "$hits" ]]; then
        log "Deny-terms gate: ✅ output clean (no forbidden patterns matched)."
        return 0
    fi

    local hit_count
    hit_count="$(echo "$hits" | wc -l | tr -d ' ')"

    log "═══════════════════════════════════════════════════════════════════"
    log "🚨 DENY-TERMS GATE TRIGGERED"
    log "$hit_count file(s) in $out_abs match a pattern from"
    log "$denylist:"
    echo "$hits" | head -20 | sed 's|^|  |' >&2
    if [[ "$hit_count" -gt 20 ]]; then
        log "  ...and $((hit_count - 20)) more (showing first 20)"
    fi
    log "═══════════════════════════════════════════════════════════════════"

    if [[ "${DENY_TERMS_BYPASS:-0}" == "1" ]]; then
        log "DENY_TERMS_BYPASS=1 — gate violations logged but build continues."
        log "  This bypass MUST NOT be used in CI. Verify each hit manually."
        return 0
    fi

    log "To inspect a hit:"
    log "  grep -EHn -f $denylist <file-from-list-above>"
    log "If the term is legitimate (e.g., glossary entry about the term), edit"
    log "$denylist to make the regex more specific, then rebuild."
    log "If the term must not ship, remove it from sources and rebuild."
    die 8 "deny-terms gate triggered — refusing to ship $hit_count contaminated file(s)"
}

# ───────────────────────────────────────────────────────────────────────────
# Optional: post-build internal-link check (STRATEGY=thorough)
# ───────────────────────────────────────────────────────────────────────────
maybe_link_check() {
    [[ "$STRATEGY" != "thorough" ]] && return 0
    log "STRATEGY=thorough — running zola check --skip-external-links"
    cd "$PROMO_DIR"
    local timeout_bin=""
    command -v timeout >/dev/null 2>&1 && timeout_bin="timeout"
    command -v gtimeout >/dev/null 2>&1 && timeout_bin="gtimeout"
    if [[ -n "$timeout_bin" ]]; then
        "$timeout_bin" --kill-after=10s 120s zola check --skip-external-links
    else
        zola check --skip-external-links
    fi
}

# ───────────────────────────────────────────────────────────────────────────
# Main
# ───────────────────────────────────────────────────────────────────────────
main() {
    log "═══════════════════════════════════════════════════════════════════"
    log "safe-zola-build.sh — repo=$REPO_ROOT"
    log "═══════════════════════════════════════════════════════════════════"

    guard_recursion
    guard_stale_processes
    run_build
    verify_output
    scan_for_confidential_terms
    maybe_link_check
    post_build_orphan_check

    local peak_mb=$((PEAK_RSS_KB / 1024))
    log "═══════════════════════════════════════════════════════════════════"
    log "✅ safe-zola-build complete: peak=${peak_mb}MB target=$TARGET output=$OUTPUT_DIR"
    log "═══════════════════════════════════════════════════════════════════"

    # Advisory exit if peak exceeded budget
    if [[ "$peak_mb" -gt "$ZOLA_MEM_LIMIT_MB" ]]; then
        log "ADVISORY: peak ${peak_mb}MB exceeded budget ${ZOLA_MEM_LIMIT_MB}MB"
        exit 6
    fi
}

case "${1:-}" in
    -h|--help)
        sed -n '2,40p' "$0"
        exit 0
        ;;
    *)
        main "$@"
        ;;
esac
