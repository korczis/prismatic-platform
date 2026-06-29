#!/usr/bin/env bash
# claude_tmux_guardian.sh — OBSERVE-ONLY tmux pane watcher for unattended Claude Code sessions.
#
# This is Tool 3 of the Claude Code freeze-diagnostics tooling. It watches a tmux
# pane for output, detects silence (pane content unchanged for N seconds), captures
# the pane buffer to a local file on silence, and appends structured JSON-Lines events.
#
# DEFAULT MODE = OBSERVE-ONLY. It NEVER sends keys, NEVER submits input, NEVER touches
# the watched session unless you EXPLICITLY opt in to "safe poke" by exporting
# CLAUDE_GUARDIAN_ENABLE_SAFE_POKE=1. Even then it only sends a single non-submitting
# control key (C-o). See --help for the full key-safety rationale.
#
# Usage:
#   scripts/dev/claude_tmux_guardian.sh --session SESSION[:WINDOW.PANE]
#   scripts/dev/claude_tmux_guardian.sh SESSION[:WINDOW.PANE]   # positional
#
# Privacy: pane captures are user terminal output and may contain arbitrary on-screen
# data. Captures are stored LOCALLY ONLY and $HOME / username are redacted. Do not
# share captures without review. See --help.

set -Eeuo pipefail

# ============================================================================
# Constants & configuration
# ============================================================================

SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"

# Defaults (overridable via flags)
TARGET=""                       # tmux target: SESSION[:WINDOW.PANE]
SILENCE_SECS=30                 # no-change duration before a "silence" event
POLL_SECS=2                     # how often to sample the pane
MAX_RUNTIME=0                   # 0 = run until interrupted
CAPTURE_ON_SILENCE=1            # capture pane buffer when silence crossed
OUT_FILE="${PROJECT_DIR}/.claude/runtime/claude-freeze-diagnostics/events.jsonl"
MAX_POKES=5                     # max safe-pokes per session (safe-poke mode only)

# Safe-poke is OFF unless this env var is exactly "1".
SAFE_POKE_ENABLED=0
if [[ "${CLAUDE_GUARDIAN_ENABLE_SAFE_POKE:-0}" == "1" ]]; then
  SAFE_POKE_ENABLED=1
fi

# The ONLY key we will ever send in safe-poke mode. Non-submitting by design.
SAFE_POKE_KEY="C-o"

# Runtime state
SNAPSHOT_DIR=""
START_EPOCH=0
POKES_SENT=0
LAST_HASH=""
LAST_CHANGE_EPOCH=0
SILENT=0                        # 1 while a silence episode is active
SILENCE_LOGGED_FOR=0            # poke rate-limit gate within one silence episode

# ============================================================================
# Output helpers (stderr — never pollutes the JSONL on stdout-less design)
# ============================================================================

err()  { printf 'ERROR: %s\n'   "$*" >&2; }
warn() { printf 'WARN: %s\n'    "$*" >&2; }
info() { printf '%s\n'          "$*" >&2; }

# ============================================================================
# Redaction — strip $HOME and username from any captured text (Rules 1-2 of
# the freeze-diagnostics redaction policy).
# ============================================================================

redact() {
  # Reads stdin, writes redacted text to stdout.
  # Replace absolute $HOME paths with the literal token $HOME, then bare username.
  local home="${HOME:-}"
  local user="${USER:-}"
  if [[ -z "${user}" ]]; then
    user="$(id -un 2>/dev/null || true)"
  fi
  local sed_args=()
  if [[ -n "${home}" ]]; then
    # Escape sed-special chars in the home path before building the expression.
    local esc_home
    esc_home="$(printf '%s' "${home}" | sed -e 's/[\/&]/\\&/g')"
    sed_args+=(-e "s/${esc_home}/\$HOME/g")
  fi
  if [[ -n "${user}" ]]; then
    local esc_user
    esc_user="$(printf '%s' "${user}" | sed -e 's/[\/&]/\\&/g')"
    sed_args+=(-e "s/${esc_user}/\$USER/g")
  fi
  if [[ ${#sed_args[@]} -gt 0 ]]; then
    sed "${sed_args[@]}"
  else
    cat
  fi
}

# ============================================================================
# JSON-safe string escaping (RFC 8259). We never interpolate pane content into
# JSON — only short, controlled values (paths, keys, numbers, booleans).
# ============================================================================

json_escape() {
  # Escape a single string for embedding inside JSON double quotes.
  local s="$1"
  s="${s//\\/\\\\}"   # backslash
  s="${s//\"/\\\"}"   # double quote
  s="${s//	/\\t}"    # literal tab
  # Strip any other control chars defensively (newlines should not appear here).
  s="$(printf '%s' "${s}" | tr -d '\000-\010\013\014\016-\037')"
  printf '%s' "${s}"
}

now_utc() {
  date -u +%Y-%m-%dT%H:%M:%SZ
}

# ============================================================================
# Event emission — append one JSON object per line to OUT_FILE.
# emit_event EVENT key1 val1 key2 val2 ...
# Values are emitted as JSON strings UNLESS they are pure integers or the
# literals true/false/null, which are emitted bare (so numbers/bools are valid).
# ============================================================================

emit_event() {
  local event="$1"; shift
  local line ts
  ts="$(now_utc)"
  line="{\"ts\":\"${ts}\",\"event\":\"$(json_escape "${event}")\""
  while [[ $# -gt 0 ]]; do
    local k="$1"; local v="$2"; shift 2
    local jk
    jk="$(json_escape "${k}")"
    if [[ "${v}" =~ ^-?[0-9]+$ ]] || [[ "${v}" == "true" || "${v}" == "false" || "${v}" == "null" ]]; then
      line+=",\"${jk}\":${v}"
    else
      line+=",\"${jk}\":\"$(json_escape "${v}")\""
    fi
  done
  line+="}"
  printf '%s\n' "${line}" >> "${OUT_FILE}"
}

# ============================================================================
# tmux helpers
# ============================================================================

capture_pane_raw() {
  # Print the visible pane content for TARGET. Returns non-zero on failure.
  tmux capture-pane -p -t "${TARGET}" 2>/dev/null
}

pane_hash() {
  # Stable content hash of the current pane. Empty on capture failure.
  local content
  if ! content="$(capture_pane_raw)"; then
    printf ''
    return 1
  fi
  printf '%s' "${content}" | cksum | awk '{print $1 "-" $2}'
}

pane_pid() {
  tmux display-message -p -t "${TARGET}" '#{pane_pid}' 2>/dev/null || printf ''
}

# ============================================================================
# Capture pane buffer to a timestamped, redacted file. Echoes the (relative)
# path on success, empty on failure.
# ============================================================================

capture_to_file() {
  local stamp content rel_path abs_path
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  abs_path="${SNAPSHOT_DIR}/guardian-capture-${stamp}.txt"
  if ! content="$(capture_pane_raw)"; then
    printf ''
    return 1
  fi
  {
    printf '# guardian pane capture\n'
    printf '# ts_utc: %s\n' "$(now_utc)"
    printf '# target: %s\n' "$(printf '%s' "${TARGET}" | redact)"
    # shellcheck disable=SC2016  # literal token text, intentional (no expansion)
    printf '# NOTE: pane content below is user terminal output; redacted ($HOME/$USER) and local-only.\n'
    printf -- '---\n'
    printf '%s\n' "${content}" | redact
  } > "${abs_path}"
  # Return a path relative to the repo root for clean JSON.
  rel_path="${abs_path#"${PROJECT_DIR}/"}"
  printf '%s' "${rel_path}"
}

# ============================================================================
# Safe-poke — ONLY reached when SAFE_POKE_ENABLED=1. Sends a single C-o (no
# Enter, no submit). Rate-limited + capped. Logs poke_sent / poke_result.
# ============================================================================

attempt_safe_poke() {
  if [[ "${SAFE_POKE_ENABLED}" -ne 1 ]]; then
    return 0
  fi
  if [[ "${POKES_SENT}" -ge "${MAX_POKES}" ]]; then
    return 0
  fi

  local before after woke
  before="$(pane_hash || true)"
  emit_event "poke_sent" "key" "${SAFE_POKE_KEY}" "poke_number" "$((POKES_SENT + 1))"
  # Send the single non-submitting control key. NO Enter / C-m / C-j ever.
  if ! tmux send-keys -t "${TARGET}" "${SAFE_POKE_KEY}" 2>/dev/null; then
    emit_event "poke_result" "key" "${SAFE_POKE_KEY}" "woke" "false" "error" "send_keys_failed"
    return 0
  fi
  POKES_SENT=$((POKES_SENT + 1))
  # Give the pane a poll interval to react, then re-sample.
  sleep "${POLL_SECS}"
  after="$(pane_hash || true)"
  if [[ -n "${after}" && "${after}" != "${before}" ]]; then
    woke="true"
  else
    woke="false"
  fi
  emit_event "poke_result" "key" "${SAFE_POKE_KEY}" "woke" "${woke}"
}

# ============================================================================
# Shutdown handling — emit a stop event, never forward signals to the session.
# ============================================================================

STOP_REASON="signal"
shutdown() {
  emit_event "stop" "reason" "${STOP_REASON}" "pokes_sent" "${POKES_SENT}"
  exit 0
}

# ============================================================================
# Help
# ============================================================================

print_help() {
  cat <<EOF
${SCRIPT_NAME} — OBSERVE-ONLY tmux pane watcher for unattended Claude Code sessions

USAGE
  ${SCRIPT_NAME} --session SESSION[:WINDOW.PANE] [options]
  ${SCRIPT_NAME} SESSION[:WINDOW.PANE] [options]      # positional target

OPTIONS
  --session TARGET        tmux target (SESSION, SESSION:WINDOW, or SESSION:WINDOW.PANE)
  --silence-secs N        silence threshold in seconds before a "silence" event (default: ${SILENCE_SECS})
  --poll-secs N           how often to sample the pane, seconds (default: ${POLL_SECS})
  --max-runtime SECS      auto-stop after SECS (default: 0 = run until Ctrl-C)
  --capture-on-silence    capture pane buffer on silence (default: ON)
  --no-capture-on-silence disable pane capture on silence
  --max-pokes N           max safe-pokes per session, safe-poke mode only (default: ${MAX_POKES})
  --out FILE              JSON-Lines event log (default: .claude/runtime/claude-freeze-diagnostics/events.jsonl)
  -h, --help              this help

DEFAULT BEHAVIOUR: OBSERVE-ONLY
  By default this tool sends NOTHING to the watched pane. It only reads the pane
  with 'tmux capture-pane -p', hashes the content, and logs events. It will never
  submit input, interrupt, or close your Claude Code session.

SAFE-POKE (OPT-IN ONLY)
  Safe-poke is DISABLED unless you export this environment variable:

      export CLAUDE_GUARDIAN_ENABLE_SAFE_POKE=1

  When enabled, on a silence threshold the tool sends a SINGLE non-submitting
  control key ('C-o') via 'tmux send-keys' — NO Enter — then re-samples to log
  whether the pane changed. It is rate-limited (at most once per silence episode)
  and capped at --max-pokes total per session. Every poke is logged.

  KEY SAFETY RATIONALE (which keys are allowed vs forbidden):

    ALLOWED:
      C-o     The user reports this wakes a frozen Claude TUI. In Claude's TUI it
              behaves as a redraw/wake (non-submitting). This is the ONLY key the
              tool will ever send.

    FORBIDDEN (the tool will NEVER send these):
      Enter / C-m / C-j   Would SUBMIT the current prompt. Catastrophic for an
                          unattended session — could execute unintended input.
      C-d                 Sends EOF — could close the REPL / end the session.
      C-c                 SIGINT — would interrupt/kill in-progress work.
      Escape / Esc        Could CANCEL the current selection or input mode.
      printable chars     Would INJECT characters into the prompt buffer.

  Even gentle-looking alternatives (e.g. Escape) are treated as unsafe because
  they can cancel state. C-o is the sole sanctioned poke.

PRIVACY / DATA HANDLING
  Pane captures are raw user terminal output and MAY CONTAIN SENSITIVE ON-SCREEN
  DATA (tokens, paths, code, secrets that happen to be visible). Captures are:
    * stored LOCALLY ONLY (never transmitted),
    * written under snapshots/guardian-captures/ relative to the output dir,
    * redacted for \$HOME and your username before being written.
  Pane content is NEVER interpolated into the JSON event log — only the capture
  file path is recorded. Review captures before sharing them.

EXIT / SIGNALS
  Ctrl-C (SIGINT) or SIGTERM triggers a clean shutdown: a "stop" event is emitted
  and the tool exits. Signals are NOT forwarded to the watched session.

EVENT LOG
  JSON-Lines (.jsonl), one object per line, UTC timestamps. Event types:
    start, silence, activity, poke_sent, poke_result, stop, capture_error
EOF
}

# ============================================================================
# Argument parsing
# ============================================================================

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --session)
        [[ $# -ge 2 ]] || { err "--session requires a value"; exit 2; }
        TARGET="$2"; shift 2 ;;
      --silence-secs)
        [[ $# -ge 2 ]] || { err "--silence-secs requires a value"; exit 2; }
        SILENCE_SECS="$2"; shift 2 ;;
      --poll-secs)
        [[ $# -ge 2 ]] || { err "--poll-secs requires a value"; exit 2; }
        POLL_SECS="$2"; shift 2 ;;
      --max-runtime)
        [[ $# -ge 2 ]] || { err "--max-runtime requires a value"; exit 2; }
        MAX_RUNTIME="$2"; shift 2 ;;
      --max-pokes)
        [[ $# -ge 2 ]] || { err "--max-pokes requires a value"; exit 2; }
        MAX_POKES="$2"; shift 2 ;;
      --capture-on-silence)
        CAPTURE_ON_SILENCE=1; shift ;;
      --no-capture-on-silence)
        CAPTURE_ON_SILENCE=0; shift ;;
      --out)
        [[ $# -ge 2 ]] || { err "--out requires a value"; exit 2; }
        OUT_FILE="$2"; shift 2 ;;
      -h|--help)
        print_help; exit 0 ;;
      --)
        shift; break ;;
      -*)
        err "Unknown option: $1"; print_help; exit 2 ;;
      *)
        if [[ -z "${TARGET}" ]]; then
          TARGET="$1"; shift
        else
          err "Unexpected argument: $1"; exit 2
        fi ;;
    esac
  done
}

validate_args() {
  if [[ -z "${TARGET}" ]]; then
    err "No tmux target given. Use --session SESSION[:WINDOW.PANE] or pass it positionally."
    print_help
    exit 2
  fi
  local n
  for n in SILENCE_SECS POLL_SECS MAX_RUNTIME MAX_POKES; do
    local val="${!n}"
    if ! [[ "${val}" =~ ^[0-9]+$ ]]; then
      err "${n} must be a non-negative integer (got: ${val})"
      exit 2
    fi
  done
  if [[ "${POLL_SECS}" -lt 1 ]]; then
    err "--poll-secs must be >= 1"
    exit 2
  fi
  if [[ "${SILENCE_SECS}" -lt 1 ]]; then
    err "--silence-secs must be >= 1"
    exit 2
  fi
}

# ============================================================================
# Preflight checks
# ============================================================================

preflight() {
  if ! command -v tmux >/dev/null 2>&1; then
    err "tmux is not installed or not on PATH."
    err "Install it (e.g. 'brew install tmux') and re-run. This tool requires tmux."
    exit 3
  fi
  if ! tmux has-session -t "${TARGET%%:*}" 2>/dev/null; then
    err "tmux session not found for target: ${TARGET}"
    err "List sessions with: tmux list-sessions"
    exit 4
  fi
  # Confirm the full target (window.pane) actually resolves to a pane.
  if ! tmux display-message -p -t "${TARGET}" '#{pane_id}' >/dev/null 2>&1; then
    err "tmux target does not resolve to a valid pane: ${TARGET}"
    err "Check window/pane indices with: tmux list-panes -t ${TARGET%%:*}"
    exit 4
  fi
}

# ============================================================================
# Setup output + snapshot dirs
# ============================================================================

setup_dirs() {
  local out_dir
  out_dir="$(dirname "${OUT_FILE}")"
  mkdir -p "${out_dir}"
  SNAPSHOT_DIR="${out_dir}/snapshots/guardian-captures"
  mkdir -p "${SNAPSHOT_DIR}"
  # Touch the log so appends always succeed.
  : >> "${OUT_FILE}"
}

# ============================================================================
# Main watch loop
# ============================================================================

main_loop() {
  local mode pid hash now silent_for
  if [[ "${SAFE_POKE_ENABLED}" -eq 1 ]]; then
    mode="safe_poke"
  else
    mode="observe_only"
  fi

  START_EPOCH="$(date +%s)"
  pid="$(pane_pid)"
  [[ -n "${pid}" ]] || pid="0"

  emit_event "start" \
    "session" "${TARGET}" \
    "pane_pid" "${pid}" \
    "mode" "${mode}" \
    "silence_secs" "${SILENCE_SECS}" \
    "poll_secs" "${POLL_SECS}" \
    "capture_on_silence" "$([[ "${CAPTURE_ON_SILENCE}" -eq 1 ]] && echo true || echo false)" \
    "max_pokes" "$([[ "${mode}" == "safe_poke" ]] && echo "${MAX_POKES}" || echo 0)"

  if [[ "${mode}" == "safe_poke" ]]; then
    warn "SAFE-POKE ENABLED — will send '${SAFE_POKE_KEY}' (no Enter) up to ${MAX_POKES}x on silence."
  else
    info "Observe-only mode. No keys will be sent. Watching '${TARGET}'."
  fi

  LAST_HASH="$(pane_hash || true)"
  LAST_CHANGE_EPOCH="${START_EPOCH}"
  SILENT=0
  SILENCE_LOGGED_FOR=0

  while true; do
    sleep "${POLL_SECS}"

    now="$(date +%s)"

    # Auto-stop on max runtime.
    if [[ "${MAX_RUNTIME}" -gt 0 && $((now - START_EPOCH)) -ge "${MAX_RUNTIME}" ]]; then
      STOP_REASON="max_runtime"
      shutdown
    fi

    hash="$(pane_hash || true)"

    if [[ -z "${hash}" ]]; then
      # Pane vanished or capture failed; log once and keep trying.
      emit_event "capture_error" "detail" "pane_capture_failed"
      continue
    fi

    if [[ "${hash}" != "${LAST_HASH}" ]]; then
      # Content changed.
      if [[ "${SILENT}" -eq 1 ]]; then
        silent_for=$((now - LAST_CHANGE_EPOCH))
        emit_event "activity" "was_silent_secs" "${silent_for}"
      fi
      LAST_HASH="${hash}"
      LAST_CHANGE_EPOCH="${now}"
      SILENT=0
      SILENCE_LOGGED_FOR=0
      continue
    fi

    # Content unchanged since last sample.
    silent_for=$((now - LAST_CHANGE_EPOCH))
    if [[ "${silent_for}" -ge "${SILENCE_SECS}" && "${SILENT}" -eq 0 ]]; then
      # Crossed the silence threshold for the first time this episode.
      SILENT=1
      local capture_path=""
      if [[ "${CAPTURE_ON_SILENCE}" -eq 1 ]]; then
        capture_path="$(capture_to_file || true)"
      fi
      if [[ -n "${capture_path}" ]]; then
        emit_event "silence" "silent_for_secs" "${silent_for}" "capture" "${capture_path}"
      else
        emit_event "silence" "silent_for_secs" "${silent_for}"
      fi
      # Safe-poke once per silence episode (rate-limit gate).
      if [[ "${SILENCE_LOGGED_FOR}" -eq 0 ]]; then
        SILENCE_LOGGED_FOR=1
        attempt_safe_poke
      fi
    fi
  done
}

# ============================================================================
# Entrypoint
# ============================================================================

main() {
  parse_args "$@"
  validate_args
  preflight
  setup_dirs

  trap 'STOP_REASON="signal"; shutdown' INT TERM

  main_loop
}

main "$@"
