#!/usr/bin/env bash
#
# claude_freeze_doctor.sh — READ-ONLY forensic snapshot collector for Claude Code freezes (macOS).
#
# When a Claude Code pane appears frozen, run this from ANOTHER terminal to capture a
# point-in-time forensic snapshot of the suspected process(es). The script never modifies
# files in the target's workspace, never kills processes, and never sends signals or keystrokes.
# All collected text is redacted: environment VALUES, $HOME, and the username are stripped.
#
# Usage:
#   scripts/dev/claude_freeze_doctor.sh [PID] [flags]
#
# Flags:
#   --sample-secs N    Duration (seconds) for `sample` profiling. Default: 5.
#   --with-spindump    Also run `spindump` (SLOW, requires sudo). Opt-in.
#   --with-fs-usage    Also run `fs_usage` for a few seconds (requires sudo). Opt-in.
#   --out DIR          Override the output directory.
#   -h, --help         Show this help.
#
# Exit codes:
#   0  snapshot written
#   2  usage error
#   3  no target process found
#
set -euo pipefail

# Several printf format strings intentionally contain literal backticks and `$HOME`/`$USER`
# text that must appear verbatim in the generated Markdown/notes (documentation content,
# not shell expansions). Those specific blocks carry scoped `# shellcheck disable=SC2016`.

readonly TOOL_VERSION="1.0.0"

# ---------------------------------------------------------------------------
# Defaults / configuration
# ---------------------------------------------------------------------------
SAMPLE_SECS=5
WITH_SPINDUMP=0
WITH_FS_USAGE=0
OUT_OVERRIDE=""
TARGET_PIDS=()

# Resolve repo root from this script's location (scripts/dev/ -> repo root).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
readonly SCRIPT_DIR REPO_ROOT

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
usage() {
  sed -n '3,30p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

log() { printf '%s\n' "$*" >&2; }

# have CMD -> 0 if command exists
have() { command -v "$1" >/dev/null 2>&1; }

# Redaction filter. Reads stdin, writes redacted stdout.
#   - $HOME absolute path        -> $HOME
#   - the running username       -> $USER
#   - KEY=value (env dumps)      -> KEY=[REDACTED]   (handled separately for env files)
# This is intentionally conservative: it only rewrites the literal home path and the
# literal username, so it cannot corrupt unrelated content.
redact() {
  # Use awk for literal (non-regex) substitution to avoid escaping pitfalls in paths.
  awk -v home="${HOME}" -v user="${USER:-}" '
    {
      line = $0
      if (home != "") { gsub_literal(home, "$HOME") }
      if (user != "") { gsub_literal(user, "$USER") }
      print result_line()
    }
    function gsub_literal(needle, repl,    out, idx) {
      out = ""
      while ((idx = index(line, needle)) > 0) {
        out = out substr(line, 1, idx - 1) repl
        line = substr(line, idx + length(needle))
      }
      line = out line
    }
    function result_line() { return line }
  '
}

# Append a redacted section to a file (header + command output).
section() {
  local outfile="$1" header="$2"; shift 2
  {
    printf '\n===== %s =====\n' "${header}"
    if [[ "$1" == "--" ]]; then shift; fi
    if have "$1"; then
      "$@" 2>&1 || printf '[non-zero exit: %s]\n' "$1"
    else
      printf '[command not available: %s]\n' "$1"
    fi
  } 2>&1 | redact >>"${outfile}" || true
}

# Run a command with a wall-clock cap (no coreutils `timeout` on stock macOS).
# bounded SECS -- CMD ARGS... : runs CMD in background, kills it after SECS.
bounded() {
  local secs="$1"; shift
  if [[ "$1" == "--" ]]; then shift; fi
  "$@" &
  local pid=$!
  local waited=0
  while kill -0 "${pid}" 2>/dev/null; do
    if (( waited >= secs )); then
      kill "${pid}" 2>/dev/null || true
      wait "${pid}" 2>/dev/null || true
      return 0
    fi
    sleep 1
    waited=$(( waited + 1 ))
  done
  wait "${pid}" 2>/dev/null || true
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --sample-secs)
      [[ $# -ge 2 ]] || { log "error: --sample-secs needs a value"; exit 2; }
      SAMPLE_SECS="$2"; shift 2 ;;
    --with-spindump) WITH_SPINDUMP=1; shift ;;
    --with-fs-usage) WITH_FS_USAGE=1; shift ;;
    --out)
      [[ $# -ge 2 ]] || { log "error: --out needs a value"; exit 2; }
      OUT_OVERRIDE="$2"; shift 2 ;;
    --) shift; break ;;
    -*) log "error: unknown flag: $1"; usage; exit 2 ;;
    *)
      if [[ "$1" =~ ^[0-9]+$ ]]; then
        TARGET_PIDS+=("$1")
      else
        log "error: PID must be numeric, got: $1"; exit 2
      fi
      shift ;;
  esac
done

if ! [[ "${SAMPLE_SECS}" =~ ^[0-9]+$ ]]; then
  log "error: --sample-secs must be a non-negative integer"; exit 2
fi

# ---------------------------------------------------------------------------
# Target discovery
# ---------------------------------------------------------------------------
# Auto-detect if no PID was supplied. Match the native `claude` binary as well as
# node processes whose command line references claude (Claude Code historically ran on node).
if [[ ${#TARGET_PIDS[@]} -eq 0 ]]; then
  declare -a discovered=()
  self_pid=$$
  parent_pid=${PPID:-0}
  while IFS= read -r pid; do
    [[ -z "${pid}" ]] && continue
    # Never snapshot ourselves or our shell parent (noise).
    [[ "${pid}" == "${self_pid}" ]] && continue
    [[ "${pid}" == "${parent_pid}" ]] && continue
    discovered+=("${pid}")
  done < <(pgrep -f 'claude' 2>/dev/null | sort -u || true)

  if [[ ${#discovered[@]} -eq 0 ]]; then
    log "No 'claude' processes found via 'pgrep -f claude'."
    log "Pass a PID explicitly, e.g.: $(basename "$0") <PID>"
    exit 3
  fi
  TARGET_PIDS=("${discovered[@]}")
  log "Auto-detected ${#TARGET_PIDS[@]} candidate PID(s): ${TARGET_PIDS[*]}"
fi

# Validate that each target PID is currently alive.
declare -a LIVE_PIDS=()
for pid in "${TARGET_PIDS[@]}"; do
  if kill -0 "${pid}" 2>/dev/null; then
    LIVE_PIDS+=("${pid}")
  else
    log "warning: PID ${pid} is not running; skipping"
  fi
done
if [[ ${#LIVE_PIDS[@]} -eq 0 ]]; then
  log "error: none of the requested PIDs are running"
  exit 3
fi

# ---------------------------------------------------------------------------
# Output directory
# ---------------------------------------------------------------------------
UTC_ISO="$(date -u +%Y%m%dT%H%M%SZ)"
LOCAL_ISO="$(date +%Y-%m-%dT%H:%M:%S%z)"
if [[ -n "${OUT_OVERRIDE}" ]]; then
  OUT_DIR="${OUT_OVERRIDE}/${UTC_ISO}"
else
  OUT_DIR="${REPO_ROOT}/.claude/runtime/claude-freeze-diagnostics/snapshots/${UTC_ISO}"
fi
mkdir -p "${OUT_DIR}"
readonly OUT_DIR UTC_ISO LOCAL_ISO

log "Collecting snapshot -> ${OUT_DIR}"

# ---------------------------------------------------------------------------
# metadata.txt
# ---------------------------------------------------------------------------
{
  printf 'claude_freeze_doctor snapshot\n'
  printf 'tool_version: %s\n' "${TOOL_VERSION}"
  printf 'timestamp_utc: %s\n' "${UTC_ISO}"
  printf 'timestamp_local: %s\n' "${LOCAL_ISO}"
  printf 'target_pids: %s\n' "${LIVE_PIDS[*]}"
  printf 'invoking_tty: %s\n' "$(tty 2>/dev/null || true)"
  printf 'invoking_pid: %s\n' "$$"
  printf 'hostname: %s\n' "$(hostname -s 2>/dev/null || echo '[unknown]')"
  printf 'os: %s\n' "$(sw_vers -productVersion 2>/dev/null || uname -sr)"
  printf 'arch: %s\n' "$(uname -m)"
  printf 'sample_secs: %s\n' "${SAMPLE_SECS}"
  printf 'with_spindump: %s\n' "${WITH_SPINDUMP}"
  printf 'with_fs_usage: %s\n' "${WITH_FS_USAGE}"
} 2>&1 | redact >"${OUT_DIR}/metadata.txt" || true

# ---------------------------------------------------------------------------
# process-tree.txt — claude/node processes + ancestry of targets
# ---------------------------------------------------------------------------
{
  printf '# Full ps listing filtered to claude/node\n'
  # Header line + matching rows. grep -E may exit 1 if no match; tolerate it.
  ps -axo pid,ppid,pgid,sid,stat,pcpu,pmem,etime,command 2>/dev/null \
    | { grep -E 'PID|[c]laude|[n]ode' || true; }
  printf '\n# Target process ancestry (PID -> PPID chain)\n'
  for pid in "${LIVE_PIDS[@]}"; do
    printf '## target %s\n' "${pid}"
    cur="${pid}"
    guard=0
    while [[ -n "${cur}" && "${cur}" != "0" && ${guard} -lt 32 ]]; do
      ps -p "${cur}" -o pid,ppid,stat,command 2>/dev/null | tail -n +2 || true
      cur="$(ps -p "${cur}" -o ppid= 2>/dev/null | tr -d ' ' || true)"
      guard=$(( guard + 1 ))
    done
    printf '\n'
  done
} 2>&1 | redact >"${OUT_DIR}/process-tree.txt" || true

# ---------------------------------------------------------------------------
# process-detail.txt — per-PID detailed ps
# ---------------------------------------------------------------------------
: >"${OUT_DIR}/process-detail.txt"
for pid in "${LIVE_PIDS[@]}"; do
  section "${OUT_DIR}/process-detail.txt" "PID ${pid}" -- \
    ps -p "${pid}" -o pid,ppid,stat,pcpu,pmem,rss,vsz,etime,command
done

# ---------------------------------------------------------------------------
# children.txt — direct children per target
# ---------------------------------------------------------------------------
{
  for pid in "${LIVE_PIDS[@]}"; do
    printf '===== children of %s =====\n' "${pid}"
    kids="$(pgrep -P "${pid}" 2>/dev/null || true)"
    if [[ -z "${kids}" ]]; then
      printf '(no child processes)\n'
    else
      # Show details for each child.
      while IFS= read -r kid; do
        [[ -z "${kid}" ]] && continue
        ps -p "${kid}" -o pid,ppid,stat,pcpu,command 2>/dev/null | tail -n +2 || true
      done <<<"${kids}"
    fi
    printf '\n'
  done
} 2>&1 | redact >"${OUT_DIR}/children.txt" || true

# ---------------------------------------------------------------------------
# open-files.txt — lsof per PID, with FD count summary (FD-exhaustion check)
# ---------------------------------------------------------------------------
{
  for pid in "${LIVE_PIDS[@]}"; do
    printf '===== open files for PID %s =====\n' "${pid}"
    if have lsof; then
      lsof_out="$(lsof -nP -p "${pid}" 2>/dev/null || true)"
      total_fds="$(printf '%s\n' "${lsof_out}" | tail -n +2 | grep -c . || true)"
      printf '# total open FDs: %s\n' "${total_fds:-0}"
      printf '# FD type breakdown:\n'
      printf '%s\n' "${lsof_out}" | tail -n +2 | awk '{print $5}' \
        | sort | uniq -c | sort -rn || true
      printf '\n# filtered listing (TTY/PTY/TCP/UDP/PIPE/socket/REG):\n'
      printf '%s\n' "${lsof_out}" | { grep -E 'COMMAND|CHR|PIPE|TCP|UDP|unix|sock|KQUEUE|REG' || true; }
    else
      printf '[lsof not available]\n'
    fi
    printf '\n'
  done
} 2>&1 | redact >"${OUT_DIR}/open-files.txt" || true

# ---------------------------------------------------------------------------
# network.txt — network sockets + connection states
# ---------------------------------------------------------------------------
{
  for pid in "${LIVE_PIDS[@]}"; do
    printf '===== network sockets for PID %s =====\n' "${pid}"
    if have lsof; then
      net_out="$(lsof -nP -p "${pid}" -i 2>/dev/null || true)"
      if [[ -z "${net_out}" ]]; then
        printf '(no network sockets)\n'
      else
        printf '%s\n' "${net_out}"
        printf '\n# connection-state summary:\n'
        printf 'ESTABLISHED: %s\n' "$(printf '%s\n' "${net_out}" | grep -c 'ESTABLISHED' || true)"
        printf 'CLOSE_WAIT:  %s\n' "$(printf '%s\n' "${net_out}" | grep -c 'CLOSE_WAIT' || true)"
        printf 'LISTEN:      %s\n' "$(printf '%s\n' "${net_out}" | grep -c 'LISTEN' || true)"
      fi
    else
      printf '[lsof not available]\n'
    fi
    printf '\n'
  done
  printf '===== system netstat (tcp, no DNS) =====\n'
  netstat -anp tcp 2>/dev/null | { grep -E 'Proto|ESTABLISHED|CLOSE_WAIT' || true; } | head -50 || true
} 2>&1 | redact >"${OUT_DIR}/network.txt" || true

# ---------------------------------------------------------------------------
# sample.txt — KEY freeze-classification signal
# ---------------------------------------------------------------------------
# `sample` works without sudo for processes owned by the current user. For other users'
# processes it requires elevation; we note that in the file rather than prompting.
{
  for pid in "${LIVE_PIDS[@]}"; do
    printf '===== sample %s for %ss =====\n' "${pid}" "${SAMPLE_SECS}"
    if have sample; then
      if [[ "${SAMPLE_SECS}" -eq 0 ]]; then
        printf '[sample skipped: --sample-secs 0]\n'
      else
        sample "${pid}" "${SAMPLE_SECS}" -mayDie 2>&1 \
          || printf '[sample failed for PID %s — may require sudo for another user'\''s process]\n' "${pid}"
      fi
    else
      printf '[sample not available]\n'
    fi
    printf '\n'
  done
} 2>&1 | redact >"${OUT_DIR}/sample.txt" || true

# ---------------------------------------------------------------------------
# tty-state.txt — stty of the INVOKING terminal (with documented limitation)
# ---------------------------------------------------------------------------
# shellcheck disable=SC2016  # literal `stty` / `$HOME` text is documentation, not expansion
{
  printf '# LIMITATION: This is the stty state of the terminal running this DIAGNOSTIC,\n'
  printf '# not the frozen Claude Code pane. macOS does not expose another tty'\''s termios\n'
  printf '# from an unrelated terminal. If the frozen pane left the terminal in a bad mode\n'
  printf '# (e.g. -echo, raw), inspect it there with `stty -a` or reset with `stty sane`.\n\n'
  if [[ -t 0 ]] || [[ -t 1 ]]; then
    stty -a 2>&1 || printf '[stty failed]\n'
  else
    printf '[no controlling tty for this diagnostic process]\n'
  fi
} 2>&1 | redact >"${OUT_DIR}/tty-state.txt" || true

# ---------------------------------------------------------------------------
# system-state.txt — host-level resource picture
# ---------------------------------------------------------------------------
SYS="${OUT_DIR}/system-state.txt"
: >"${SYS}"
section "${SYS}" "uptime" -- uptime
section "${SYS}" "vm.loadavg" -- sysctl vm.loadavg
{
  printf '\n===== vm_stat (head) =====\n'
  vm_stat 2>&1 | head -20 || printf '[vm_stat failed]\n'
} 2>&1 | redact >>"${SYS}" || true
{
  printf '\n===== cpu / memory sysctl =====\n'
  sysctl -n hw.physicalcpu_max hw.logicalcpu_max hw.memsize 2>&1 \
    | { paste -d' ' <(printf 'physicalcpu_max:\nlogicalcpu_max:\nmemsize_bytes:\n') - || cat; } || true
} 2>&1 | redact >>"${SYS}" || true
{
  printf '\n===== thermal (pmset -g therm) =====\n'
  # NOTE: `pmset -g thermlog` STREAMS forever — we use the snapshot form `-g therm`.
  pmset -g therm 2>&1 || printf '[pmset therm unavailable]\n'
} 2>&1 | redact >>"${SYS}" || true
{
  printf '\n===== memory pressure (bounded 3s) =====\n'
  if have memory_pressure; then
    bounded 3 -- memory_pressure 2>&1 || printf '[memory_pressure bounded/failed]\n'
  else
    printf '[memory_pressure not available]\n'
  fi
} 2>&1 | redact >>"${SYS}" || true

# ---------------------------------------------------------------------------
# env-redacted.txt — which env KEYS are set (NEVER values)
# ---------------------------------------------------------------------------
# macOS `ps eww` only reveals env for processes owned by the current user. We extract
# only the KEY names and force every value to [REDACTED]. We never print any value.
# shellcheck disable=SC2016  # literal `ps eww` text is documentation, not expansion
{
  printf '# Environment variable KEYS only. Values are ALWAYS [REDACTED].\n'
  printf '# macOS `ps eww` exposes env only for the current user'\''s own processes.\n\n'
  for pid in "${LIVE_PIDS[@]}"; do
    printf '===== env keys for PID %s =====\n' "${pid}"
    # ps eww -p PID -o command prints argv then env as KEY=VALUE tokens.
    raw="$(ps eww -p "${pid}" -o command= 2>/dev/null || true)"
    if [[ -z "${raw}" ]]; then
      printf '[no env accessible — likely owned by another user]\n'
    else
      # Tokenize on whitespace; keep only KEY=... tokens; print KEY=[REDACTED].
      # This guarantees no value is ever emitted.
      printf '%s\n' "${raw}" | tr ' ' '\n' \
        | { grep -E '^[A-Za-z_][A-Za-z0-9_]*=' || true; } \
        | sed -E 's/^([A-Za-z_][A-Za-z0-9_]*)=.*/\1=[REDACTED]/' \
        | sort -u
    fi
    printf '\n'
  done
} 2>&1 | redact >"${OUT_DIR}/env-redacted.txt" || true

# ---------------------------------------------------------------------------
# Optional: spindump (SLOW, sudo)
# ---------------------------------------------------------------------------
if [[ "${WITH_SPINDUMP}" -eq 1 ]]; then
  log "WARNING: --with-spindump runs the system spindump (slow; will prompt for sudo)."
  {
    for pid in "${LIVE_PIDS[@]}"; do
      printf '===== spindump %s (3s) =====\n' "${pid}"
      if have spindump; then
        sudo spindump "${pid}" 3 -stdout 2>&1 \
          || printf '[spindump failed for %s — needs sudo / SIP allowances]\n' "${pid}"
      else
        printf '[spindump not available]\n'
      fi
      printf '\n'
    done
  } 2>&1 | redact >"${OUT_DIR}/spindump.txt" || true
fi

# ---------------------------------------------------------------------------
# Optional: fs_usage (sudo)
# ---------------------------------------------------------------------------
if [[ "${WITH_FS_USAGE}" -eq 1 ]]; then
  log "WARNING: --with-fs-usage traces filesystem/syscall activity for 5s (requires sudo)."
  {
    pid_csv="$(IFS=,; echo "${LIVE_PIDS[*]}")"
    printf '===== fs_usage (5s) for PIDs %s =====\n' "${pid_csv}"
    if have fs_usage; then
      # fs_usage runs until killed; bound it to 5s.
      bounded 5 -- sudo fs_usage -w -f filesys "${LIVE_PIDS[@]}" 2>&1 \
        || printf '[fs_usage failed — needs sudo]\n'
    else
      printf '[fs_usage not available]\n'
    fi
  } 2>&1 | redact >"${OUT_DIR}/fs-usage.txt" || true
fi

# ---------------------------------------------------------------------------
# SUMMARY.md — heuristic classification HINT (not a verdict)
# ---------------------------------------------------------------------------
# Derive simple indicators from the freshly collected files.
core_count="$(sysctl -n hw.logicalcpu_max 2>/dev/null || echo 0)"
loadavg_1="$(sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}')"
[[ -z "${loadavg_1}" ]] && loadavg_1="0"

num_targets=${#LIVE_PIDS[@]}

# Aggregate per-PID indicators.
total_cpu=0
any_established=0
any_close_wait=0
any_kevent=0
any_psynch=0
any_poll=0
any_runnable=0
any_tty_in_sample=0
nonclaude_child=0
parent_sleeping=0
max_fds=0

for pid in "${LIVE_PIDS[@]}"; do
  cpu="$(ps -p "${pid}" -o pcpu= 2>/dev/null | tr -d ' ' || echo 0)"
  [[ -z "${cpu}" ]] && cpu=0
  # integer compare on the whole-number part
  cpu_int="${cpu%.*}"
  [[ -z "${cpu_int}" ]] && cpu_int=0
  total_cpu=$(( total_cpu + cpu_int ))

  stat="$(ps -p "${pid}" -o stat= 2>/dev/null | tr -d ' ' || echo '')"
  case "${stat}" in
    S*|I*) parent_sleeping=1 ;;
    R*) any_runnable=1 ;;
  esac

  # children that are not claude/node
  while IFS= read -r kid; do
    [[ -z "${kid}" ]] && continue
    kcmd="$(ps -p "${kid}" -o comm= 2>/dev/null || true)"
    if [[ -n "${kcmd}" && "${kcmd}" != *claude* && "${kcmd}" != *node* ]]; then
      nonclaude_child=1
    fi
  done < <(pgrep -P "${pid}" 2>/dev/null || true)

  # Socket states scoped to THIS target only (authoritative — avoids the
  # system-wide netstat fallback in network.txt polluting the heuristic).
  if have lsof; then
    pid_net="$(lsof -nP -p "${pid}" -i 2>/dev/null || true)"
    if printf '%s\n' "${pid_net}" | grep -q 'ESTABLISHED'; then any_established=1; fi
    if printf '%s\n' "${pid_net}" | grep -q 'CLOSE_WAIT'; then any_close_wait=1; fi
  fi
done

# Parse collected sample/open-files for stack signals.
if grep -qiE 'kevent' "${OUT_DIR}/sample.txt" 2>/dev/null; then any_kevent=1; fi
if grep -qiE '__psynch|psynch_cvwait|pthread_cond' "${OUT_DIR}/sample.txt" 2>/dev/null; then any_psynch=1; fi
if grep -qiE '\bpoll\b|select\b|__select' "${OUT_DIR}/sample.txt" 2>/dev/null; then any_poll=1; fi
# Match actual tty/pty device paths, not the literal "TTY" column header.
if grep -qE '/dev/tty|/dev/pty|ttys[0-9]' "${OUT_DIR}/open-files.txt" 2>/dev/null; then any_tty_in_sample=1; fi

# Resource-pressure flags.
load_int="${loadavg_1%.*}"
[[ -z "${load_int}" ]] && load_int=0
resource_pressure=0
if [[ "${core_count}" -gt 0 && "${load_int}" -gt $(( core_count * 2 )) ]]; then resource_pressure=1; fi
if [[ "${num_targets}" -ge 4 ]]; then resource_pressure=1; fi

# Build a ranked list of class hints.
declare -a hints=()
declare -a indicators=()

cpu_near_zero=0
if [[ "${total_cpu}" -le 2 ]]; then cpu_near_zero=1; fi

if [[ "${cpu_near_zero}" -eq 1 && "${any_established}" -eq 1 && ( "${any_kevent}" -eq 1 || "${any_poll}" -eq 1 ) ]]; then
  hints+=("Class A — API / network / SSE stall: process is idle, parked in an event wait, while holding a live remote connection.")
fi
if [[ "${cpu_near_zero}" -eq 1 && "${any_established}" -eq 0 && ( "${any_kevent}" -eq 1 || "${any_tty_in_sample}" -eq 1 ) ]]; then
  hints+=("Class C — PTY / input wake stall: idle, parked in an event wait, no live remote socket; likely waiting on terminal input/redraw.")
fi
if [[ "${any_runnable}" -eq 1 || "${total_cpu}" -ge 50 ]]; then
  hints+=("Class B — runtime deadlock / busy loop: process is on-CPU or runnable, suggesting a tight loop or lock contention in the runtime.")
fi
if [[ "${nonclaude_child}" -eq 1 && "${parent_sleeping}" -eq 1 ]]; then
  hints+=("Class E — waiting for a child tool: a non-claude child process is running while the parent sleeps (blocked on a spawned tool/command).")
fi
if [[ "${resource_pressure}" -eq 1 ]]; then
  hints+=("Class F — resource pressure: high load average relative to cores and/or many concurrent claude PIDs.")
fi
if [[ "${any_close_wait}" -eq 1 ]]; then
  hints+=("Class A/G — half-open sockets: CLOSE_WAIT connections present; a dropped/half-closed connection the app has not torn down.")
fi
if [[ ${#hints[@]} -eq 0 ]]; then
  hints+=("Inconclusive — collected indicators did not match a known class cleanly. Review sample.txt and process-detail.txt manually.")
fi

# Raw indicator ledger (transparency).
indicators+=("aggregate_cpu_percent=${total_cpu} (near-zero<=2: ${cpu_near_zero})")
indicators+=("logical_cores=${core_count}, loadavg_1m=${loadavg_1}, resource_pressure=${resource_pressure}")
indicators+=("target_pid_count=${num_targets}")
indicators+=("tcp_ESTABLISHED_present=${any_established}, tcp_CLOSE_WAIT_present=${any_close_wait}")
indicators+=("sample_has_kevent=${any_kevent}, sample_has_psynch/cond=${any_psynch}, sample_has_poll/select=${any_poll}")
indicators+=("any_runnable_target=${any_runnable}, any_sleeping_target=${parent_sleeping}")
indicators+=("nonclaude_child_running=${nonclaude_child}")
indicators+=("tty/pty_fds_present=${any_tty_in_sample}")

# shellcheck disable=SC2016  # literal backtick filenames are Markdown code spans, not expansion
{
  printf '# Claude Code Freeze — Classification HINT\n\n'
  printf '> **This is a HINT generated by simple heuristics over the collected snapshot, NOT a verdict.**\n'
  printf '> Always confirm against `sample.txt` (stack), `process-detail.txt`, and `network.txt`.\n\n'
  printf -- '- **Snapshot:** `%s`\n' "${UTC_ISO}"
  printf -- '- **Targets:** %s\n\n' "${LIVE_PIDS[*]}"

  printf '## Suggested freeze class(es)\n\n'
  for h in "${hints[@]}"; do
    printf -- '- %s\n' "${h}"
  done

  printf '\n## Raw indicators keyed off\n\n'
  for i in "${indicators[@]}"; do
    printf -- '- `%s`\n' "${i}"
  done

  printf '\n## Class reference\n\n'
  printf -- '- **A** API / network / SSE stall (idle + event-wait + live socket)\n'
  printf -- '- **B** Runtime deadlock / busy loop (on-CPU / runnable)\n'
  printf -- '- **C** PTY / input wake stall (idle + event-wait, no socket)\n'
  printf -- '- **E** Waiting for a spawned tool (non-claude child running, parent sleeps)\n'
  printf -- '- **F** Resource pressure (load >> cores, many PIDs, low memory)\n'
  printf -- '- **G** Half-open / leaked sockets (CLOSE_WAIT present)\n'

  printf '\n## Next commands to inspect\n\n'
  printf -- '1. `less %s`  — stack of the wait (the decisive signal)\n' "sample.txt"
  printf -- '2. `less %s`  — CPU%%, state, RSS per target\n' "process-detail.txt"
  printf -- '3. `less %s`  — ESTABLISHED / CLOSE_WAIT sockets\n' "network.txt"
} 2>&1 | redact >"${OUT_DIR}/SUMMARY.md" || true

# ---------------------------------------------------------------------------
# Human stdout summary
# ---------------------------------------------------------------------------
printf '\n'
printf 'Snapshot saved to:\n  %s\n\n' "${OUT_DIR/${HOME}/\$HOME}"
printf 'Classification HINT (not a verdict):\n'
for h in "${hints[@]}"; do
  printf '  - %s\n' "${h}"
done
printf '\nTop 3 files to inspect next:\n'
printf '  1. %s\n' "${OUT_DIR/${HOME}/\$HOME}/sample.txt"
printf '  2. %s\n' "${OUT_DIR/${HOME}/\$HOME}/process-detail.txt"
printf '  3. %s\n' "${OUT_DIR/${HOME}/\$HOME}/network.txt"
printf '\nFull heuristic: %s\n' "${OUT_DIR/${HOME}/\$HOME}/SUMMARY.md"

exit 0
