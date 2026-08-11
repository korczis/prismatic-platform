#!/usr/bin/env bash
#
# claude_session_probe.sh — fast, READ-ONLY classifier for a Claude Code session.
#
# Given a Claude PID (or a tmux session name), this tool answers the question
# "what is this session doing RIGHT NOW?" and returns a single verdict plus a
# confidence level. It is the quick-check companion to claude_freeze_doctor.sh
# (which dumps a full forensic snapshot). This tool NEVER modifies anything.
#
# ABSOLUTE CONSTRAINTS (enforced by design):
#   - READ-ONLY. Never kills, never signals, never sends keystrokes.
#   - No secrets. Redacts $HOME, usernames, and env values from any output.
#   - macOS-native: ps, lsof, sample, pgrep, tmux (optional).
#
# Classification states (one primary verdict + confidence high/medium/low):
#   active                    — process runnable, CPU active (proxy for "working")
#   quiet_healthy             — alive, sleeping, no stall indicators
#   waiting_for_user          — parent sleeping, no busy child, no network (best-effort)
#   child_process_busy        — a non-claude child (bash/git/curl/node) is running
#   probable_pty_freeze       — CPU~0, sample dominated by TTY kevent/poll/select  -> Class C
#   probable_network_stall    — CPU~0, sample shows network wait + ESTABLISHED sock -> Class A
#   probable_runtime_deadlock — CPU>0 sustained, runnable stack, no IO wait         -> Class B
#   unknown                   — indicators inconclusive
#
# Decision precedence (transparent):
#   child_busy > network_stall > pty_freeze > runtime_deadlock > waiting_for_user
#   > quiet_healthy > active > unknown
#
# Detection limitations:
#   We cannot read the terminal pane text from a PID alone, so "waiting_for_user"
#   vs "quiet_healthy" is a heuristic (sleeping + no busy child + no network). The
#   pty-freeze verdict is likewise inferred from sample stack tokens, not from the
#   actual rendered prompt. Treat verdicts as hypotheses to confirm, not proof.

set -euo pipefail

# ----------------------------------------------------------------------------
# Defaults / globals
# ----------------------------------------------------------------------------
SAMPLE_SECS=2
OUTPUT_JSON=0
TARGET_PID=""
TMUX_SESSION=""
PROG_NAME="claude_session_probe.sh"

# ----------------------------------------------------------------------------
# Redaction: strip identity from any text we might emit.
#   - $HOME absolute path -> $HOME
#   - /Users/<name>       -> /Users/$USER
#   - /home/<name>        -> /home/$USER
#   - bare username token  -> $USER
# ----------------------------------------------------------------------------
redact() {
  local home_path user_name
  home_path="${HOME:-}"
  user_name="${USER:-$(id -un 2>/dev/null || echo user)}"
  # SC2016: the literal "$USER" in the replacement strings below is intentional;
  # we emit the token "$USER", not the expanded value.
  #
  # BSD/macOS sed has no \b word-boundary support, so the bare-username rule uses
  # an explicit delimiter class [^[:alnum:]_] on both sides (with start/end of
  # line anchors handled by the two extra alternatives) to avoid clobbering
  # substrings of larger identifiers.
  # shellcheck disable=SC2016
  sed \
    -e "s#${home_path}#\$HOME#g" \
    -e 's#/Users/[^/[:space:]]\{1,\}#/Users/$USER#g' \
    -e 's#/home/[^/[:space:]]\{1,\}#/home/$USER#g' \
    -E \
    -e "s#^${user_name}([^[:alnum:]_]|\$)#\$USER\1#g" \
    -e "s#([^[:alnum:]_])${user_name}([^[:alnum:]_])#\1\$USER\2#g" \
    -e "s#([^[:alnum:]_])${user_name}\$#\1\$USER#g"
}

# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------
usage() {
  cat <<'EOF'
Usage:
  claude_session_probe.sh <PID> [options]
  claude_session_probe.sh --tmux SESSION [options]

Classify the current state of a Claude Code session, READ-ONLY. Never kills,
signals, or sends keystrokes; redacts $HOME, usernames, and env values.

Arguments:
  <PID>                 Process ID of the claude session to probe.
  --tmux SESSION        Resolve the pane PID of a tmux session and find its
                        claude child automatically.

Options:
  --json                Emit machine-readable JSON instead of human text.
  --sample-secs N       Seconds to run `sample` for stack inspection (default 2).
  -h, --help            Show this help and exit.

Verdicts:
  active, quiet_healthy, waiting_for_user, child_process_busy,
  probable_pty_freeze (Class C), probable_network_stall (Class A),
  probable_runtime_deadlock (Class B), unknown
EOF
}

die() {
  echo "${PROG_NAME}: error: $*" >&2
  exit 2
}

have() { command -v "$1" >/dev/null 2>&1; }

# ----------------------------------------------------------------------------
# Argument parsing
# ----------------------------------------------------------------------------
parse_args() {
  if [[ $# -eq 0 ]]; then
    usage
    exit 2
  fi

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        usage
        exit 0
        ;;
      --json)
        OUTPUT_JSON=1
        shift
        ;;
      --sample-secs)
        [[ $# -ge 2 ]] || die "--sample-secs requires a value"
        SAMPLE_SECS="$2"
        shift 2
        ;;
      --tmux)
        [[ $# -ge 2 ]] || die "--tmux requires a SESSION name"
        TMUX_SESSION="$2"
        shift 2
        ;;
      --)
        shift
        ;;
      -*)
        die "unknown option: $1"
        ;;
      *)
        if [[ -n "$TARGET_PID" ]]; then
          die "unexpected extra argument: $1"
        fi
        TARGET_PID="$1"
        shift
        ;;
    esac
  done

  if [[ ! "$SAMPLE_SECS" =~ ^[0-9]+$ ]] || [[ "$SAMPLE_SECS" -lt 1 ]]; then
    die "--sample-secs must be a positive integer"
  fi
}

# ----------------------------------------------------------------------------
# Resolve a tmux session to the claude child PID of its first pane.
# Falls back to the pane PID itself if no claude child is found.
# ----------------------------------------------------------------------------
resolve_tmux_pid() {
  local session="$1" pane_pid child kids best
  have tmux || die "tmux not found but --tmux was requested"

  pane_pid="$(tmux list-panes -t "$session" -F '#{pane_pid}' 2>/dev/null | head -n1 || true)"
  [[ -n "$pane_pid" ]] || die "could not resolve a pane PID for tmux session '$session'"

  # Look for a 'claude' (or node-hosted claude) descendant of the pane shell.
  best=""
  kids="$(pgrep -P "$pane_pid" 2>/dev/null || true)"
  for child in $kids; do
    local cmd
    cmd="$(ps -p "$child" -o comm= 2>/dev/null || true)"
    case "$cmd" in
      *claude*|*node*) best="$child"; break ;;
    esac
  done

  if [[ -z "$best" ]]; then
    # No obvious claude child: probe the pane PID directly.
    best="$pane_pid"
  fi
  printf '%s\n' "$best"
}

# ----------------------------------------------------------------------------
# Indicator gathering (all read-only)
# ----------------------------------------------------------------------------
PROC_STATE=""
PROC_CPU="0.0"
PROC_MEM="0.0"
PROC_ETIME=""
HAS_BUSY_CHILD="false"
BUSY_CHILD_CMD=""
NET_ESTABLISHED="false"
SAMPLE_DOMINANT="none"

# Tokens we treat as "idle/blocked-in-kernel" waits.
IDLE_TOKENS=(kevent poll select __psynch_cvwait mach_msg_trap mach_msg2_trap workq_kernreturn read semaphore_wait)
# Tokens that suggest active network I/O wait.
NET_TOKENS=(__recvfrom recvfrom __read_nocancel connectx __connect ssl SSL_read tls boringssl nw_ Network)

gather_process() {
  local pid="$1" line
  # stat,pcpu,pmem,etime,command — single line.
  if ! line="$(ps -p "$pid" -o state=,pcpu=,pmem=,etime= 2>/dev/null)"; then
    die "no such process: $pid"
  fi
  [[ -n "$line" ]] || die "no such process: $pid"
  # shellcheck disable=SC2086 # intentional word-splitting of fixed-format ps line
  set -- $line
  PROC_STATE="${1:-?}"
  PROC_CPU="${2:-0.0}"
  PROC_MEM="${3:-0.0}"
  PROC_ETIME="${4:-?}"
}

gather_children() {
  local pid="$1" child cmd kids
  kids="$(pgrep -P "$pid" 2>/dev/null || true)"
  for child in $kids; do
    cmd="$(ps -p "$child" -o comm= 2>/dev/null || true)"
    [[ -n "$cmd" ]] || continue
    local base
    base="$(basename "$cmd")"
    # The claude process itself is frequently node; a *node* child of claude is
    # part of normal operation. We flag clearly external tool processes.
    case "$base" in
      bash|sh|zsh|git|curl|wget|node|python|python3|ruby|mix|erl|beam.smp|rg|grep|find|ssh|docker|npm|yarn|pnpm)
        local cstate
        cstate="$(ps -p "$child" -o state= 2>/dev/null || echo '?')"
        # Running (R) or uninterruptible (U) child => tool actively working.
        case "$cstate" in
          R*|U*)
            HAS_BUSY_CHILD="true"
            BUSY_CHILD_CMD="$base"
            return
            ;;
          *)
            # A sleeping shell child is normal; keep scanning but remember it
            # only if nothing busier shows up.
            [[ -z "$BUSY_CHILD_CMD" ]] && BUSY_CHILD_CMD="$base"
            ;;
        esac
        ;;
    esac
  done
}

gather_network() {
  local pid="$1" net
  have lsof || return 0
  net="$(lsof -nP -p "$pid" -i 2>/dev/null || true)"
  if printf '%s\n' "$net" | grep -q 'ESTABLISHED'; then
    NET_ESTABLISHED="true"
  fi
}

# Run a short `sample` and reduce it to a dominant wait token.
gather_sample() {
  local pid="$1" out tok count idle_hits=0 net_hits=0 runnable_hits=0
  have sample || { SAMPLE_DOMINANT="unavailable"; return 0; }

  # `sample` writes to stdout with -f /dev/stdout on macOS; it is read-only.
  out="$(sample "$pid" "$SAMPLE_SECS" -mayDie 2>/dev/null || true)"
  if [[ -z "$out" ]]; then
    SAMPLE_DOMINANT="unavailable"
    return 0
  fi

  for tok in "${IDLE_TOKENS[@]}"; do
    count="$(printf '%s\n' "$out" | grep -c "$tok" || true)"
    idle_hits=$(( idle_hits + count ))
  done
  for tok in "${NET_TOKENS[@]}"; do
    count="$(printf '%s\n' "$out" | grep -c "$tok" || true)"
    net_hits=$(( net_hits + count ))
  done

  # Heuristic for "runnable user frames": count frames that are NOT one of the
  # known kernel-wait tokens. Use total sampled frames minus idle hits.
  local total
  total="$(printf '%s\n' "$out" | grep -c '+' || true)"
  runnable_hits=$(( total - idle_hits ))
  [[ "$runnable_hits" -lt 0 ]] && runnable_hits=0

  # Choose dominant signal.
  if [[ "$net_hits" -gt 0 && "$net_hits" -ge "$idle_hits" ]]; then
    SAMPLE_DOMINANT="network"
  elif [[ "$idle_hits" -gt 0 && "$idle_hits" -ge "$runnable_hits" ]]; then
    # Distinguish a TTY/event wait from a generic sleep.
    if printf '%s\n' "$out" | grep -Eq 'kevent|poll|select'; then
      SAMPLE_DOMINANT="kevent"
    else
      SAMPLE_DOMINANT="cvwait"
    fi
  elif [[ "$runnable_hits" -gt 0 ]]; then
    SAMPLE_DOMINANT="runnable"
  else
    SAMPLE_DOMINANT="none"
  fi
}

# ----------------------------------------------------------------------------
# Classification — applies the documented precedence.
# ----------------------------------------------------------------------------
CLASSIFICATION="unknown"
CONFIDENCE="low"
RECOMMENDED=""

# CPU comparison helper without bc: compare against a threshold of 1.0%.
cpu_above_threshold() {
  # args: value threshold(int.frac as "1.0")
  awk -v v="$1" -v t="$2" 'BEGIN { exit !(v+0 > t+0) }'
}

classify() {
  local cpu_active="false" cpu_idle="false"
  if cpu_above_threshold "$PROC_CPU" "5.0"; then
    cpu_active="true"
  fi
  if ! cpu_above_threshold "$PROC_CPU" "1.0"; then
    cpu_idle="true"
  fi

  # Process state: 'R' runnable, 'S'/'I' sleeping, '+' foreground.
  local is_sleeping="false" is_runnable="false"
  case "$PROC_STATE" in
    R*) is_runnable="true" ;;
    S*|I*) is_sleeping="true" ;;
  esac

  # --- Precedence chain ---

  # 1. A real external tool child is running -> Claude waits on a tool.
  if [[ "$HAS_BUSY_CHILD" == "true" ]]; then
    CLASSIFICATION="child_process_busy"
    CONFIDENCE="high"
    RECOMMENDED="A child tool (${BUSY_CHILD_CMD:-unknown}) is running; this is normal. Wait for it to finish. If it never returns, probe the child PID directly or run freeze_doctor."
    return
  fi

  # 2. Network stall: idle CPU + sample shows network wait + ESTABLISHED socket.
  if [[ "$cpu_idle" == "true" && "$SAMPLE_DOMINANT" == "network" && "$NET_ESTABLISHED" == "true" ]]; then
    CLASSIFICATION="probable_network_stall"
    CONFIDENCE="high"
    RECOMMENDED="Class A: check network connectivity to the API endpoint and DNS; this may resolve on its own. If it persists, capture a full snapshot with claude_freeze_doctor.sh before deciding to restart (your call)."
    return
  fi
  # Weaker network signal: established socket + idle, no clear sample.
  if [[ "$cpu_idle" == "true" && "$NET_ESTABLISHED" == "true" && "$SAMPLE_DOMINANT" != "kevent" && "$SAMPLE_DOMINANT" != "runnable" ]]; then
    CLASSIFICATION="probable_network_stall"
    CONFIDENCE="medium"
    RECOMMENDED="Class A (tentative): an established connection plus idle CPU suggests a network wait. Check connectivity; capture claude_freeze_doctor.sh if it persists."
    return
  fi

  # 3. PTY freeze: idle CPU + sample dominated by TTY kevent/poll/select, no net.
  if [[ "$cpu_idle" == "true" && "$SAMPLE_DOMINANT" == "kevent" && "$NET_ESTABLISHED" == "false" ]]; then
    CLASSIFICATION="probable_pty_freeze"
    CONFIDENCE="high"
    RECOMMENDED="Class C: focus/unfocus the terminal window, or press Ctrl+O (safe, non-submitting). If it wakes, that confirms a PTY/render freeze. Do NOT press Enter or kill."
    return
  fi

  # 4. Runtime deadlock: sustained CPU + runnable stack, no IO/network wait.
  if [[ "$cpu_active" == "true" && "$is_runnable" == "true" && "$SAMPLE_DOMINANT" == "runnable" ]]; then
    CLASSIFICATION="probable_runtime_deadlock"
    CONFIDENCE="high"
    RECOMMENDED="Class B: CPU is busy on a runnable stack with no IO wait. Capture a full sample via claude_freeze_doctor.sh before any restart decision (which is your call)."
    return
  fi
  # Weaker deadlock signal: CPU active but state/sample not fully aligned.
  if [[ "$cpu_active" == "true" && "$SAMPLE_DOMINANT" == "runnable" ]]; then
    CLASSIFICATION="probable_runtime_deadlock"
    CONFIDENCE="medium"
    RECOMMENDED="Class B (tentative): elevated CPU on a runnable stack. Capture claude_freeze_doctor.sh to confirm before any restart decision (your call)."
    return
  fi

  # 5. Waiting for user: sleeping, no busy child, no network. Best-effort.
  if [[ "$is_sleeping" == "true" && "$cpu_idle" == "true" && "$HAS_BUSY_CHILD" == "false" && "$NET_ESTABLISHED" == "false" ]]; then
    CLASSIFICATION="waiting_for_user"
    CONFIDENCE="low"
    RECOMMENDED="Best-effort: the session looks idle and may be waiting for input. We cannot read the pane text from the PID, so this is a guess. Check the terminal; no action needed if a prompt is shown."
    return
  fi

  # 6. Quiet healthy: alive + sleeping, no obvious stall indicators.
  if [[ "$is_sleeping" == "true" && "$cpu_idle" == "true" ]]; then
    CLASSIFICATION="quiet_healthy"
    CONFIDENCE="medium"
    RECOMMENDED="No stall indicators. The session is alive and idle; no action needed."
    return
  fi

  # 7. Active: runnable or non-trivial CPU, nothing pathological detected.
  if [[ "$cpu_active" == "true" || "$is_runnable" == "true" ]]; then
    CLASSIFICATION="active"
    CONFIDENCE="medium"
    RECOMMENDED="The session appears to be actively working. No action needed; let it run."
    return
  fi

  # 8. Fallback.
  CLASSIFICATION="unknown"
  CONFIDENCE="low"
  RECOMMENDED="Indicators were inconclusive. Re-run with a longer --sample-secs, or capture a full snapshot via claude_freeze_doctor.sh."
}

# ----------------------------------------------------------------------------
# Output
# ----------------------------------------------------------------------------
iso_now() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }

json_escape() {
  # Escape backslash and double-quote for JSON string context.
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  printf '%s' "$s"
}

emit_json() {
  local doctor_cmd="scripts/dev/claude_freeze_doctor.sh ${TARGET_PID}"
  cat <<EOF | redact
{
  "timestamp": "$(iso_now)",
  "pid": ${TARGET_PID},
  "classification": "$(json_escape "$CLASSIFICATION")",
  "confidence": "$(json_escape "$CONFIDENCE")",
  "indicators": {
    "process_state": "$(json_escape "$PROC_STATE")",
    "cpu_pct": ${PROC_CPU},
    "mem_pct": ${PROC_MEM},
    "etime": "$(json_escape "$PROC_ETIME")",
    "has_busy_child": ${HAS_BUSY_CHILD},
    "busy_child": "$(json_escape "$BUSY_CHILD_CMD")",
    "network_established": ${NET_ESTABLISHED},
    "sample_dominant": "$(json_escape "$SAMPLE_DOMINANT")"
  },
  "recommended_next_step": "$(json_escape "$RECOMMENDED")",
  "capture_commands": ["$(json_escape "$doctor_cmd")"]
}
EOF
}

emit_human() {
  local use_color="0" c_reset="" c_bold="" c_dim="" c_verdict=""
  if [[ -t 1 ]]; then
    use_color="1"
  fi
  if [[ "$use_color" == "1" ]]; then
    c_reset=$'\033[0m'
    c_bold=$'\033[1m'
    c_dim=$'\033[2m'
    case "$CLASSIFICATION" in
      probable_*) c_verdict=$'\033[1;31m' ;;       # red
      waiting_for_user|child_process_busy) c_verdict=$'\033[1;33m' ;; # yellow
      active|quiet_healthy) c_verdict=$'\033[1;32m' ;; # green
      *) c_verdict=$'\033[1;36m' ;;                # cyan
    esac
  fi

  {
    printf '%sClaude session probe%s  %s%s%s\n' "$c_bold" "$c_reset" "$c_dim" "$(iso_now)" "$c_reset"
    printf '  pid             : %s\n' "$TARGET_PID"
    printf '  verdict         : %s%s%s (confidence: %s)\n' "$c_verdict" "$CLASSIFICATION" "$c_reset" "$CONFIDENCE"
    printf '  process_state   : %s\n' "$PROC_STATE"
    printf '  cpu_pct         : %s\n' "$PROC_CPU"
    printf '  mem_pct         : %s\n' "$PROC_MEM"
    printf '  etime           : %s\n' "$PROC_ETIME"
    printf '  has_busy_child  : %s%s\n' "$HAS_BUSY_CHILD" \
      "$([[ -n "$BUSY_CHILD_CMD" ]] && printf ' (%s)' "$BUSY_CHILD_CMD" || true)"
    printf '  network_estab.  : %s\n' "$NET_ESTABLISHED"
    printf '  sample_dominant : %s\n' "$SAMPLE_DOMINANT"
    printf '  next step       : %s\n' "$RECOMMENDED"
    printf '  full snapshot   : scripts/dev/claude_freeze_doctor.sh %s\n' "$TARGET_PID"
  } | redact
}

# ----------------------------------------------------------------------------
# Main
# ----------------------------------------------------------------------------
main() {
  parse_args "$@"

  if [[ -n "$TMUX_SESSION" ]]; then
    [[ -z "$TARGET_PID" ]] || die "provide either a PID or --tmux SESSION, not both"
    TARGET_PID="$(resolve_tmux_pid "$TMUX_SESSION")"
  fi

  [[ -n "$TARGET_PID" ]] || die "no target PID resolved"
  [[ "$TARGET_PID" =~ ^[0-9]+$ ]] || die "target PID is not numeric: $TARGET_PID"

  gather_process "$TARGET_PID"
  gather_children "$TARGET_PID"
  gather_network "$TARGET_PID"
  gather_sample "$TARGET_PID"
  classify

  if [[ "$OUTPUT_JSON" == "1" ]]; then
    emit_json
  else
    emit_human
  fi
}

main "$@"
