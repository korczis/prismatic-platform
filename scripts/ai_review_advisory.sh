#!/usr/bin/env bash
set -euo pipefail

#
# AI Review — Advisory Second-Opinion Layer
#
# This is NOT the commit gate. scripts/ai_review.sh + aiad-commit-gate.sh remain
# the sole blocking reviewer (Claude only), exactly as required by
# docs/ai-review/ENFORCEMENT_CONTRACT.md: that contract forbids any
# "advisory block" / "soft fail" state inside the commit-creating path, so a
# second provider cannot be wired into its pass/fail decision without either
# violating the contract's fail-closed design or making OpenAI/Gemini outages
# capable of blocking a commit — which is exactly what this script must never
# do.
#
# This script is a parallel, opt-in, ADVISORY-ONLY path: it asks one or more
# providers (claude, openai, gemini) for a second opinion on the same diff the
# gate already reviewed, prints/records their findings, and always exits 0
# except on a pure usage error (bad CLI args). Provider unavailability,
# exhausted quota, rate limits, timeouts, and malformed responses are all
# reported as an explicit "unavailable" outcome — never as a block, and never
# silently upgraded to "no issues found".
#
# Author: Tomáš Korcak (korczis)
# Version: 1.0.0
# License: GHL
#

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly PARSER="$SCRIPT_DIR/ai_review_parser.sh"

# ----------------------------------------------------------------------------
# Configuration (env-overridable; safe defaults; no key => provider inert)
# ----------------------------------------------------------------------------

REVIEW_CACHE_DIR="${AI_REVIEW_ADVISORY_CACHE_DIR:-$PROJECT_ROOT/.cache/ai_review_advisory}"
REPORT_DIR="${AI_REVIEW_ADVISORY_REPORT_DIR:-$PROJECT_ROOT/.aiad/reports/advisory-review}"
REPORT_JSON="$REPORT_DIR/latest.json"

# One provider-neutral request budget. Deliberately smaller than the blocking
# gate's Claude budget (scripts/ai_review.sh default 600s): this is a second
# opinion, not the gate of record, and must not become the slow part of a
# commit. Per-provider override still exists for anyone genuinely reviewing a
# huge diff.
ADVISORY_TIMEOUT="${PRISMATIC_AI_REVIEW_ADVISORY_TIMEOUT:-45}"
ADVISORY_MAX_OUTPUT_TOKENS="${PRISMATIC_AI_REVIEW_ADVISORY_MAX_OUTPUT_TOKENS:-2000}"
ADVISORY_MAX_DIFF_SIZE="${PRISMATIC_AI_REVIEW_ADVISORY_MAX_DIFF_SIZE:-40000}"

readonly ADVISORY_TIMEOUT ADVISORY_MAX_OUTPUT_TOKENS ADVISORY_MAX_DIFF_SIZE

OPENAI_MODEL="${PRISMATIC_OPENAI_REVIEW_MODEL:-gpt-4o-mini}"
GEMINI_MODEL="${PRISMATIC_GEMINI_REVIEW_MODEL:-gemini-2.5-flash}"
readonly OPENAI_MODEL GEMINI_MODEL

readonly STAGED_REF=":staged"

# Session-local circuit breaker: once a provider is classified as
# quota_exhausted or authentication_error within THIS process, it is not
# retried within the same invocation. Nothing here persists across commits —
# an operator topping up credits or fixing a key must not need to clear any
# on-disk state. Multiple providers/attempts in one run share this file so a
# --providers claude,openai,openai (pathological, but not our job to prevent)
# still only burns one openai call after the first exhaustion.
COOLDOWN_FILE=""

# ----------------------------------------------------------------------------
# Logging (stderr only — stdout is reserved for the final JSON summary)
# ----------------------------------------------------------------------------

_log() {
  local level="$1"; shift
  printf '[%s] [ai-review-advisory] [%s] %s\n' "$(date -u +%FT%TZ)" "$level" "$*" >&2
}
info()  { _log INFO  "$@"; }
warn()  { _log WARN  "$@"; }
error() { _log ERROR "$@"; }
debug() { [[ "${DEBUG:-}" == "1" ]] && _log DEBUG "$@" || true; }

# ----------------------------------------------------------------------------
# Shared error taxonomy
#
# Every provider adapter must translate its native failure into exactly one of
# these. Nothing above this layer branches on a provider name.
# ----------------------------------------------------------------------------
#   missing_api_key        no credential configured — provider is inert, not broken
#   authentication_error   401/403 style — key present but rejected
#   quota_exhausted         429 with billing/quota semantics, or explicit balance=0
#   rate_limited            429 without quota semantics (transient)
#   timeout                  exceeded ADVISORY_TIMEOUT
#   network_error            DNS/connect/TLS failure below the HTTP layer
#   server_error             5xx from the provider
#   invalid_request          4xx that is not auth/quota/rate-limit (e.g. bad model)
#   malformed_response       200 but body did not parse into a verdict
#   unexpected_error         anything else (non-zero curl exit not covered above)

# ----------------------------------------------------------------------------
# Diff collection — collected ONCE, shared by every provider in this run.
#
# Deliberately duplicated (not sourced) from scripts/ai_review.sh: that script
# runs its own `main "$@"` unconditionally at file scope with no
# BASH_SOURCE-guard, so sourcing it here would execute the blocking gate's CLI
# as a side effect of loading a library function. Small, stable logic; not
# worth adding a guard to a script whose contract-referenced behavior must not
# change for this mission.
# ----------------------------------------------------------------------------

get_diff() {
  local commit_hash="$1"
  local max_size="$2"
  local diff_output diff_rc=0

  if [[ "$commit_hash" == "$STAGED_REF" ]]; then
    diff_output=$(git diff --cached 2>/dev/null) || diff_rc=$?
  else
    diff_output=$(git show --format="" "$commit_hash" 2>/dev/null) || diff_rc=$?
  fi

  if [[ $diff_rc -ne 0 ]]; then
    return 1
  fi

  local diff_size=${#diff_output}
  if [[ $diff_size -gt $max_size ]]; then
    diff_output=$(printf '%s' "$diff_output" | head -c "$max_size")
    diff_output="${diff_output}

[TRUNCATED - diff exceeds ${max_size} char advisory limit]"
  fi

  printf '%s' "$diff_output"
}

get_changed_files() {
  local commit_hash="$1"
  if [[ "$commit_hash" == "$STAGED_REF" ]]; then
    git diff --cached --name-only 2>/dev/null || true
  else
    git diff-tree --no-commit-id --name-only -r "$commit_hash" 2>/dev/null || true
  fi
}

# One canonical prompt, shared by every provider. Semantically identical to
# scripts/ai_review.sh's generate_review_prompt (same policy: no bikeshedding,
# same P0/P1/P2 taxonomy, same JSON contract) so findings from every provider
# land in the one Finding schema ai_review_parser.sh already knows how to
# read. This is an ADVISORY request: the prompt says so, so a model does not
# imply its answer can block anything.
build_prompt() {
  local diff_content="$1" changed_files="$2"

  cat <<EOF
# Advisory Code Review (second opinion — non-blocking)

You are providing an ADVISORY second opinion on a code change. Your review
does not block or approve anything by itself; a separate deterministic gate
already governs whether this change may be committed. Focus only on:
- Correctness issues
- Edge cases not handled
- Regression risks
- Test completeness gaps
- Security vulnerabilities
- Performance cliffs

Blocker taxonomy (advisory only, for triage — not enforcement):
- P0: Correctness/Security
- P1: Regression/Test gaps
- P2: Maintainability

**Changed Files:**
\`\`\`
$changed_files
\`\`\`

**Diff:**
\`\`\`diff
$diff_content
\`\`\`

Return ONLY a valid JSON object, no other text, in exactly this shape:

\`\`\`json
{
  "review_status": "PASS|WARNING|FAIL",
  "summary": "Brief summary",
  "findings": [
    {
      "severity": "P0|P1|P2",
      "category": "correctness|regression|security|performance|tests|maintainability",
      "file": "filename",
      "line": "line_number_or_null",
      "message": "Clear description",
      "suggestion": "Specific fix recommendation"
    }
  ],
  "decision": {
    "allow_merge": true,
    "requires_override": false,
    "reasoning": "This is an advisory-only review; it never blocks a merge"
  }
}
\`\`\`

The "decision" object is REQUIRED but purely informational here — this review
never blocks anything, so always set allow_merge=true and
requires_override=false regardless of findings. No findings = "PASS" status.
Return ONLY the JSON.
EOF
}

# ----------------------------------------------------------------------------
# Deadline runner — same rationale as scripts/ai_review.sh: GNU `timeout`
# depends on SIGALRM, which does not reliably arrive inside this hook chain
# (see scripts/ai_review.sh:404-419 for the measured incident). A sleep/kill-0
# watchdog does not depend on signal delivery.
# ----------------------------------------------------------------------------

_kill_tree() {
  local pid="$1" sig="${2:-TERM}" child
  for child in $(pgrep -P "$pid" 2>/dev/null); do
    _kill_tree "$child" "$sig"
  done
  kill "-${sig}" "$pid" 2>/dev/null || true
}

run_with_deadline() {
  local out_file="$1" seconds="$2"
  shift 2

  "$@" > "$out_file" 2>&1 &
  local child=$!

  local waited=0
  while kill -0 "$child" 2>/dev/null; do
    if [[ $waited -ge $seconds ]]; then
      _kill_tree "$child" TERM
      local grace=0
      while kill -0 "$child" 2>/dev/null && [[ $grace -lt 5 ]]; do
        sleep 1
        grace=$((grace + 1))
      done
      _kill_tree "$child" KILL
      wait "$child" 2>/dev/null || true
      return 124
    fi
    sleep 1
    waited=$((waited + 1))
  done

  local rc=0
  wait "$child" || rc=$?
  return "$rc"
}

# ----------------------------------------------------------------------------
# Cooldown (session-local, process-scoped via a run-specific temp file — NOT
# persisted across invocations, so a credential top-up or key fix needs no
# manual reset). Read/write helpers keyed by provider name.
# ----------------------------------------------------------------------------

cooldown_mark() {
  local provider="$1" reason="$2"
  [[ -n "$COOLDOWN_FILE" ]] || return 0
  printf '%s %s\n' "$provider" "$reason" >> "$COOLDOWN_FILE"
}

cooldown_check() {
  local provider="$1"
  [[ -n "$COOLDOWN_FILE" && -f "$COOLDOWN_FILE" ]] || return 1
  grep -q "^${provider} " "$COOLDOWN_FILE" 2>/dev/null
}

cooldown_reason() {
  local provider="$1"
  [[ -n "$COOLDOWN_FILE" && -f "$COOLDOWN_FILE" ]] || return 1
  grep "^${provider} " "$COOLDOWN_FILE" 2>/dev/null | head -1 | cut -d' ' -f2-
}

# ----------------------------------------------------------------------------
# Provider: claude — reuses the existing CLI invocation contract (--tools "",
# --strict-mcp-config, --effort low) so the advisory call is bound by the same
# "pure function of the diff" invariant as the blocking gate. Deliberately
# independent of scripts/ai_review.sh's own call (no shared cache keys) so
# Claude's advisory opinion is a genuinely separate invocation, not a reuse of
# the gate's verdict.
# ----------------------------------------------------------------------------

provider_claude_available() {
  command -v claude >/dev/null 2>&1 || [[ -n "${ANTHROPIC_API_KEY:-}" ]]
}

provider_claude_call() {
  local prompt="$1"
  local out_file err_rc=0

  if ! command -v claude >/dev/null 2>&1; then
    echo "missing_api_key"
    return 1
  fi

  out_file="$REVIEW_CACHE_DIR/claude_stdout.txt"
  local prompt_file="$REVIEW_CACHE_DIR/claude_prompt.txt"
  printf '%s' "$prompt" > "$prompt_file"

  local rc=0
  run_with_deadline "$out_file" "$ADVISORY_TIMEOUT" \
    claude -p --model sonnet --tools "" --strict-mcp-config --effort low < "$prompt_file" || rc=$?

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    echo "timeout"
    return 1
  fi
  if [[ $rc -ne 0 ]]; then
    echo "unexpected_error"
    return 1
  fi

  cat "$out_file"
}

# ----------------------------------------------------------------------------
# Provider: openai — Chat Completions, JSON-mode response format.
# ----------------------------------------------------------------------------

provider_openai_available() {
  [[ -n "${OPENAI_API_KEY:-}" ]]
}

# Classifies an OpenAI HTTP status + body into the shared taxonomy. Printed on
# stdout; caller captures it.
_classify_openai_error() {
  local http_code="$1" body="$2"
  local err_type
  err_type=$(printf '%s' "$body" | jq -r '.error.type // .error.code // empty' 2>/dev/null || true)

  case "$http_code" in
    401|403) echo "authentication_error" ;;
    429)
      # OpenAI distinguishes rate limiting from billing/quota exhaustion in
      # .error.type / .error.code — insufficient_quota is a wallet being
      # empty, not a burst; retrying it is pointless.
      case "$err_type" in
        insufficient_quota|billing_hard_limit_reached) echo "quota_exhausted" ;;
        *) echo "rate_limited" ;;
      esac
      ;;
    5*) echo "server_error" ;;
    400|404) echo "invalid_request" ;;
    000) echo "network_error" ;;
    *) echo "unexpected_error" ;;
  esac
}

provider_openai_call() {
  local prompt="$1"
  local payload resp_file="$REVIEW_CACHE_DIR/openai_response.json"

  payload=$(jq -n \
    --arg model "$OPENAI_MODEL" \
    --arg content "$prompt" \
    --argjson max_tokens "$ADVISORY_MAX_OUTPUT_TOKENS" \
    '{
      model: $model,
      max_tokens: $max_tokens,
      response_format: {type: "json_object"},
      messages: [{role: "user", content: $content}]
    }')

  local rc=0
  run_with_deadline "$resp_file" "$ADVISORY_TIMEOUT" \
    curl -sS --max-time "$ADVISORY_TIMEOUT" \
      -o "${resp_file}.body" -w '%{http_code}' \
      -H "Content-Type: application/json" \
      -H "Authorization: Bearer ${OPENAI_API_KEY}" \
      -d "$payload" \
      "https://api.openai.com/v1/chat/completions" || rc=$?

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    echo "timeout"
    return 1
  fi

  local http_code body
  http_code=$(cat "$resp_file" 2>/dev/null || echo "000")
  # curl's own transport failure (DNS, connect refused, TLS) exits non-zero
  # with no HTTP code at all — that is network_error, distinct from a
  # same-process bug the "000" branch below also has to catch.
  if [[ $rc -ne 0 && ( -z "$http_code" || "$http_code" == "000" ) ]]; then
    echo "network_error"
    return 1
  fi

  body=$(cat "${resp_file}.body" 2>/dev/null || echo "")

  if [[ "$http_code" != "200" ]]; then
    _classify_openai_error "$http_code" "$body"
    return 1
  fi

  local text
  text=$(jq -r '.choices[0].message.content // empty' <<< "$body" 2>/dev/null || true)
  if [[ -z "$text" ]]; then
    echo "malformed_response"
    return 1
  fi

  printf '%s' "$text"
}

# ----------------------------------------------------------------------------
# Provider: gemini — generateContent, matching scripts/check-gemini.sh's
# existing endpoint/model conventions and GEMINI_API_KEY.
# ----------------------------------------------------------------------------

provider_gemini_available() {
  [[ -n "${GEMINI_API_KEY:-}" ]]
}

_classify_gemini_error() {
  local http_code="$1" body="$2"
  local status
  status=$(printf '%s' "$body" | jq -r '.error.status // empty' 2>/dev/null || true)

  case "$http_code" in
    401|403) echo "authentication_error" ;;
    429)
      case "$status" in
        RESOURCE_EXHAUSTED) echo "quota_exhausted" ;;
        *) echo "rate_limited" ;;
      esac
      ;;
    5*) echo "server_error" ;;
    400|404) echo "invalid_request" ;;
    000) echo "network_error" ;;
    *) echo "unexpected_error" ;;
  esac
}

provider_gemini_call() {
  local prompt="$1"
  local payload resp_file="$REVIEW_CACHE_DIR/gemini_response.json"

  payload=$(jq -n \
    --arg text "$prompt" \
    --argjson max_tokens "$ADVISORY_MAX_OUTPUT_TOKENS" \
    '{
      contents: [{parts: [{text: $text}]}],
      generationConfig: {maxOutputTokens: $max_tokens, responseMimeType: "application/json"}
    }')

  # Key goes in a header, not the URL query string: a query-string key can end
  # up echoed in curl's own verbose/error output, proxy access logs, or shell
  # history in a way a header is far less likely to. Google's API accepts
  # x-goog-api-key as an equivalent to ?key=... for this purpose.
  local rc=0
  run_with_deadline "$resp_file" "$ADVISORY_TIMEOUT" \
    curl -sS --max-time "$ADVISORY_TIMEOUT" \
      -o "${resp_file}.body" -w '%{http_code}' \
      -H "Content-Type: application/json" \
      -H "x-goog-api-key: ${GEMINI_API_KEY}" \
      -d "$payload" \
      "https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent" || rc=$?

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    echo "timeout"
    return 1
  fi

  local http_code body
  http_code=$(cat "$resp_file" 2>/dev/null || echo "000")
  if [[ $rc -ne 0 && ( -z "$http_code" || "$http_code" == "000" ) ]]; then
    echo "network_error"
    return 1
  fi

  body=$(cat "${resp_file}.body" 2>/dev/null || echo "")

  if [[ "$http_code" != "200" ]]; then
    _classify_gemini_error "$http_code" "$body"
    return 1
  fi

  local text
  text=$(jq -r '.candidates[0].content.parts[0].text // empty' <<< "$body" 2>/dev/null || true)
  if [[ -z "$text" ]]; then
    echo "malformed_response"
    return 1
  fi

  printf '%s' "$text"
}

# ----------------------------------------------------------------------------
# Per-provider dispatch + retry policy (centralized — no adapter loops).
#
# Retry policy (mission-specified, minimal by design):
#   timeout / network_error / server_error → 1 retry
#   rate_limited                            → 1 retry
#   quota_exhausted / authentication_error  → 0 retries, cooldown for this run
#   invalid_request / malformed_response    → 0 retries
# ----------------------------------------------------------------------------

# Writes the result to $3 (a caller-provided temp file) as either:
#   ok\n<raw response text, may span multiple lines>
# or:
#   unavailable\n<error_class>
#
# A file, not a stdout line, because provider responses are multi-line JSON —
# any newline- or tab-delimited stream format would be corrupted by the
# payload itself (observed directly: OpenAI's pretty-printed JSON response
# split across multiple bogus "records" when this used one `\t`-joined line
# per provider).
run_provider() {
  local provider="$1" prompt="$2" out_file="$3"
  local available_fn="provider_${provider}_available"
  local call_fn="provider_${provider}_call"

  if cooldown_check "$provider"; then
    local reason
    reason=$(cooldown_reason "$provider")
    { printf 'unavailable\n'; printf '%s' "$reason"; } > "$out_file"
    return 0
  fi

  if ! "$available_fn"; then
    { printf 'unavailable\n'; printf '%s' "missing_api_key"; } > "$out_file"
    return 0
  fi

  local attempt=1 max_attempts=2 result error_class rc
  while [[ $attempt -le $max_attempts ]]; do
    rc=0
    result=$("$call_fn" "$prompt") || rc=$?

    if [[ $rc -eq 0 ]]; then
      { printf 'ok\n'; printf '%s' "$result"; } > "$out_file"
      return 0
    fi

    error_class="$result"

    case "$error_class" in
      quota_exhausted|authentication_error)
        cooldown_mark "$provider" "$error_class"
        { printf 'unavailable\n'; printf '%s' "$error_class"; } > "$out_file"
        return 0
        ;;
      invalid_request|malformed_response|missing_api_key)
        { printf 'unavailable\n'; printf '%s' "$error_class"; } > "$out_file"
        return 0
        ;;
      timeout|network_error|server_error|rate_limited)
        if [[ $attempt -ge $max_attempts ]]; then
          { printf 'unavailable\n'; printf '%s' "$error_class"; } > "$out_file"
          return 0
        fi
        warn "$provider: $error_class (attempt ${attempt}/${max_attempts}) — retrying once"
        attempt=$((attempt + 1))
        continue
        ;;
      *)
        { printf 'unavailable\n'; printf '%s' "unexpected_error"; } > "$out_file"
        return 0
        ;;
    esac
  done
}

# Normalizes one provider's raw text response into canonical findings.
#
# Tries the shared schema-extraction the blocking gate already relies on
# (ai_review_parser.sh extract-json — handles prose-wrapped / fenced JSON) for
# a response carrying the full Claude-shaped schema including "decision".
# Falls back to a lenient direct JSON parse requiring only "findings" (or no
# findings key at all, treated as none) — this is an ADVISORY layer, so a
# provider that returns valid JSON without the (here-meaningless) "decision"
# object must still normalize instead of being reported as malformed.
normalize_findings() {
  local provider="$1" raw_response="$2"
  local extracted

  if ! extracted=$("$PARSER" extract-json <<< "$raw_response" 2>/dev/null); then
    # Lenient fallback: any single balanced JSON object with at least a
    # recognizable shape. Reject prose/fenced-only text here — that class of
    # malformed output legitimately reports as malformed_response.
    if ! extracted=$(jq -c '.' <<< "$raw_response" 2>/dev/null); then
      printf '{"provider":"%s","status":"unavailable","error_class":"malformed_response","findings":[]}' "$provider"
      return 0
    fi
  fi

  jq -c --arg provider "$provider" \
    '{
      provider: $provider,
      status: "ok",
      review_status: (.review_status // "PASS"),
      summary: (.summary // ""),
      findings: [(.findings // [])[] | {
        severity: (.severity // "P2"),
        category: (.category // "unknown"),
        file: (.file // null),
        line: (.line // null),
        message: (.message // ""),
        suggestion: (.suggestion // null),
        provider: $provider
      }]
    }' <<< "$extracted" 2>/dev/null \
    || printf '{"provider":"%s","status":"unavailable","error_class":"malformed_response","findings":[]}' "$provider"
}

# ----------------------------------------------------------------------------
# Main
# ----------------------------------------------------------------------------

show_help() {
  cat <<EOF
AI Review — Advisory Second-Opinion Layer (non-blocking)

USAGE:
    $0 [OPTIONS]

OPTIONS:
    -h, --help                 Show this help
    --providers LIST            Comma-separated: claude,openai,gemini (default: openai,gemini)
    --commit HASH                Review a specific commit (default: HEAD)
    --staged                     Review the staged index
    -v, --verbose                Enable debug logging

This script NEVER blocks a commit or push. It always exits 0 unless given
invalid arguments. Provider unavailability (missing key, quota exhausted,
rate limited, timeout, network/server error, malformed response) is reported
as an explicit "unavailable" outcome per provider — never silently treated as
"no issues found", and never a reason to fail this script's own exit code.

ENVIRONMENT VARIABLES:
    OPENAI_API_KEY, GEMINI_API_KEY, ANTHROPIC_API_KEY   Provider credentials.
                                                          Absence => that
                                                          provider is inert.
    PRISMATIC_AI_REVIEW_ADVISORY_ENABLED=1               Required for the
                                                          pre-commit hook slot
                                                          to run this at all.
    PRISMATIC_OPENAI_REVIEW_MODEL       (default: gpt-4o-mini)
    PRISMATIC_GEMINI_REVIEW_MODEL       (default: gemini-2.5-flash)
    PRISMATIC_AI_REVIEW_ADVISORY_TIMEOUT             Per-provider-call budget in
                                                       seconds (default: 45)
    PRISMATIC_AI_REVIEW_ADVISORY_MAX_OUTPUT_TOKENS   Cap on response size
                                                       (default: 2000)
    PRISMATIC_AI_REVIEW_ADVISORY_MAX_DIFF_SIZE       Cap on diff chars sent
                                                       (default: 40000)
EOF
}

main() {
  local commit_hash="HEAD"
  local providers_csv="${PRISMATIC_AI_REVIEW_ADVISORY_PROVIDERS:-openai,gemini}"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help) show_help; exit 0 ;;
      --providers) providers_csv="$2"; shift 2 ;;
      --commit) commit_hash="$2"; shift 2 ;;
      --staged) commit_hash="$STAGED_REF"; shift ;;
      -v|--verbose) export DEBUG=1; shift ;;
      *)
        error "Unknown argument: $1"
        exit 64
        ;;
    esac
  done

  mkdir -p "$REVIEW_CACHE_DIR" "$REPORT_DIR"
  COOLDOWN_FILE="$(mktemp "${TMPDIR:-/tmp}/ai_review_advisory_cooldown.XXXXXX")"
  # Raw provider HTTP response bodies (openai_response.json[.body],
  # gemini_response.json[.body]) are written to $REVIEW_CACHE_DIR by the
  # provider_*_call functions for the duration of a single invocation only.
  # Nothing above this layer needs them after the run completes, and if a
  # provider ever echoed request metadata back in an error body, leaving them
  # on disk indefinitely would be the only way that could persist beyond this
  # process. Cleaned on every exit path, not just success.
  trap 'rm -f "$COOLDOWN_FILE" "$REVIEW_CACHE_DIR"/*_response.json "$REVIEW_CACHE_DIR"/*_response.json.body "$REVIEW_CACHE_DIR"/claude_stdout.txt "$REVIEW_CACHE_DIR"/claude_prompt.txt' EXIT

  command -v jq >/dev/null 2>&1 || { error "jq is required"; exit 0; }
  [[ -x "$PARSER" ]] || { error "ai_review_parser.sh not found/executable"; exit 0; }

  local diff_content changed_files
  if ! diff_content=$(get_diff "$commit_hash" "$ADVISORY_MAX_DIFF_SIZE"); then
    warn "Could not read diff for $commit_hash — nothing to review"
    printf '{"status":"skipped","reason":"no_diff","providers":[]}\n'
    exit 0
  fi

  if [[ -z "$diff_content" ]]; then
    info "No changes to review"
    printf '{"status":"skipped","reason":"empty_diff","providers":[]}\n'
    exit 0
  fi

  changed_files=$(get_changed_files "$commit_hash")
  local prompt
  prompt=$(build_prompt "$diff_content" "$changed_files")

  IFS=',' read -ra providers <<< "$providers_csv"

  local summary_entries="[]"
  local provider_out
  for provider in "${providers[@]}"; do
    provider="$(echo "$provider" | xargs)"
    case "$provider" in
      claude|openai|gemini) ;;
      *) warn "Unknown provider '$provider' — skipping"; continue ;;
    esac
    info "Requesting advisory review from: $provider"

    provider_out=$(mktemp)
    run_provider "$provider" "$prompt" "$provider_out"

    local status payload
    status=$(head -n1 "$provider_out")
    payload=$(tail -n +2 "$provider_out")
    rm -f "$provider_out"

    local entry
    if [[ "$status" == "ok" ]]; then
      entry=$(normalize_findings "$provider" "$payload")
    else
      entry=$(jq -c -n --arg provider "$provider" --arg error_class "$payload" \
        '{provider: $provider, status: "unavailable", error_class: $error_class, findings: []}')
    fi
    summary_entries=$(jq -c --argjson e "$entry" '. + [$e]' <<< "$summary_entries")

    local findings_count
    findings_count=$(jq '(.findings // []) | length' <<< "$entry" 2>/dev/null || echo 0)
    if [[ "$status" == "ok" ]]; then
      info "$provider: ok (${findings_count} finding(s))"
    else
      info "$provider: unavailable ($payload)"
    fi
  done

  local report
  report=$(jq -c -n \
    --arg ts "$(date -u +%FT%TZ)" \
    --arg commit "$commit_hash" \
    --argjson providers "$summary_entries" \
    '{ts: $ts, commit: $commit, status: "completed", providers: $providers}')

  printf '%s\n' "$report" > "$REPORT_JSON"
  printf '%s\n' "$report"

  # Advisory layer never blocks. The only non-zero exits above this line are
  # usage errors (exit 64, before any provider call).
  exit 0
}

main "$@"
