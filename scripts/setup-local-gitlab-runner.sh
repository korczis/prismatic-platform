#!/usr/bin/env bash
# =============================================================================
# scripts/setup-local-gitlab-runner.sh
# =============================================================================
# 🇨🇿 Idempotentní instalátor lokálního GitLab Runner pro prismatic-platform.
#    Po prvním spuštění (s tokenem z gitlab.com/korczis/prismatic-platform/-/settings/ci_cd)
#    zaregistruje runner s Docker executorem, nastaví limity vhodné pro Apple Silicon
#    a spustí ho přes brew services. Konzumace GitLab.com compute minutes klesne
#    na 0 (joby běží na vlastním stroji).
#
# Usage:
#   scripts/setup-local-gitlab-runner.sh                 # interactive prompt for token
#   GITLAB_RUNNER_TOKEN=glrt-xxx scripts/setup-local-gitlab-runner.sh
#   scripts/setup-local-gitlab-runner.sh --status        # show current state, no-op
#   scripts/setup-local-gitlab-runner.sh --tune          # apply tuned config.toml
#   scripts/setup-local-gitlab-runner.sh --unregister    # tear down (prompts)
#
# Doctrine: ZERO (no bare-rescue), SEAL (no hardcoded secrets), CZE (CZ summary)
# =============================================================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNNER_NAME="${GITLAB_RUNNER_NAME:-prismatic-local-mac}"
RUNNER_DESC="${GITLAB_RUNNER_DESCRIPTION:-prismatic-platform local runner ($(hostname -s))}"
GITLAB_URL="${GITLAB_URL:-https://gitlab.com/}"
TAG_LIST="${GITLAB_RUNNER_TAGS:-saas-linux-medium-amd64,local,mac-arm64,prismatic-local}"
DEFAULT_IMAGE="${GITLAB_RUNNER_IMAGE:-elixir:1.17-otp-27}"
CONFIG_FILE="${HOME}/.gitlab-runner/config.toml"
TEMPLATE_FILE="${REPO_ROOT}/.gitlab-runner/config.toml.template"

C_RED=$'\033[0;31m'
C_GREEN=$'\033[0;32m'
C_YELLOW=$'\033[1;33m'
C_BLUE=$'\033[0;34m'
C_RESET=$'\033[0m'

log()   { printf '%s[INFO]%s  %s\n' "$C_BLUE"  "$C_RESET" "$*"; }
ok()    { printf '%s[ OK ]%s  %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf '%s[WARN]%s  %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
err()   { printf '%s[FAIL]%s  %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

require() {
  command -v "$1" >/dev/null 2>&1 || { err "Missing required command: $1"; exit 1; }
}

cmd_status() {
  log "Local GitLab Runner status report"
  echo
  if command -v gitlab-runner >/dev/null 2>&1; then
    ok "gitlab-runner: $(gitlab-runner --version | head -1)"
  else
    warn "gitlab-runner not installed (brew install gitlab-runner)"
  fi
  if command -v gitlab-ci-local >/dev/null 2>&1; then
    ok "gitlab-ci-local: $(gitlab-ci-local --version 2>/dev/null || echo unknown)"
  else
    warn "gitlab-ci-local not installed (brew install gitlab-ci-local)"
  fi
  if command -v glab >/dev/null 2>&1; then
    ok "glab: $(glab --version | head -1)"
  else
    warn "glab not installed (brew install glab)"
  fi
  # ROUND-2 FIX: docker info can hang indefinitely if daemon is stuck (post-OOM,
  # post-heavy-cleanup). Hard 5s timeout prevents --status from becoming useless.
  if timeout 5 docker info >/dev/null 2>&1; then
    ok "docker daemon: reachable"
  elif command -v colima >/dev/null 2>&1; then
    warn "docker daemon: unreachable or hung (start/restart Colima: colima start)"
  else
    warn "docker daemon: unreachable or hung (install Colima: brew install colima docker docker-compose && colima start)"
  fi
  echo
  if [[ -f "$CONFIG_FILE" ]]; then
    ok "Runner config: $CONFIG_FILE"
    grep -E '^(name|url|executor|run_untagged)' "$CONFIG_FILE" | sed 's/^/    /'
  else
    warn "Runner config missing: $CONFIG_FILE  (not registered yet)"
  fi
  echo
  if command -v brew >/dev/null 2>&1; then
    brew services list 2>/dev/null | grep -E '^gitlab-runner' | sed 's/^/    /' || warn "brew services: gitlab-runner not listed"
  fi
}

cmd_register() {
  log "Verifying prerequisites"
  require brew
  require docker
  require gitlab-runner

  # Hard 5s timeout — docker info can hang indefinitely on stuck daemons
  if ! timeout 5 docker info >/dev/null 2>&1; then
    err "Docker daemon not reachable or hung. Start Colima first: colima start"
    exit 2
  fi
  ok "All prerequisites present"

  local token="${GITLAB_RUNNER_TOKEN:-}"
  if [[ -z "$token" ]]; then
    cat <<-EOF

  $C_YELLOW== GitLab Runner Authentication Token ==$C_RESET

  1. Open: https://gitlab.com/korczis/prismatic-platform/-/settings/ci_cd
  2. Expand 'Runners' section → click 'New project runner'
  3. Set:
       Tags: $TAG_LIST
       ✓ Run untagged jobs   (so default jobs without tags also picked up)
       Operating systems: Linux
  4. Click 'Create runner' → COPY the glrt-... token (shown only once!)

EOF
    read -r -p "Paste runner authentication token (glrt-...): " token
    echo
  fi

  if [[ ! "$token" =~ ^glrt- ]]; then
    err "Token must start with 'glrt-'. Got: ${token:0:8}..."
    exit 3
  fi

  # CRITICAL FIX #1: Idempotency — abort if a runner with this description is already
  # in config.toml. Prevents duplicate [[runners]] blocks (which would compete for jobs
  # and silently double effective concurrency). Anchor to TOML key for robustness against
  # whitespace variations introduced by manual config edits.
  if [[ -f "$CONFIG_FILE" ]] && grep -qF "name = \"$RUNNER_DESC\"" "$CONFIG_FILE"; then
    err "Runner '$RUNNER_DESC' already present in $CONFIG_FILE."
    err "Use --unregister to tear down all, or set GITLAB_RUNNER_DESCRIPTION to a unique value."
    exit 4
  fi

  log "Registering runner '$RUNNER_DESC' with $GITLAB_URL"
  gitlab-runner register \
    --non-interactive \
    --url "$GITLAB_URL" \
    --token "$token" \
    --executor "docker" \
    --docker-image "$DEFAULT_IMAGE" \
    --docker-privileged="false" \
    --docker-volumes "/cache" \
    --docker-volumes "/var/run/docker.sock:/var/run/docker.sock" \
    --description "$RUNNER_DESC"
  # NOTE: With glrt-* authentication tokens (GitLab 15.6+), tag-list / run-untagged /
  # locked / access-level / maximum-timeout / paused / maintenance-note are SERVER-SIDE
  # config — set them when creating the runner in GitLab UI, NOT here.
  # See: https://docs.gitlab.com/ci/runners/new_creation_workflow/

  ok "Runner registered. Config written to: $CONFIG_FILE"

  # CRITICAL FIX #2: `gitlab-runner register` always writes `concurrent = 1`. Update
  # in-place rather than the previous (always-no-op) "append-if-missing" guard.
  # Whitespace-tolerant regex handles `concurrent=2` / `concurrent =  2` variants.
  log "Tuning runner concurrency (target = 2 for 16 GB Apple Silicon)"
  if grep -qE '^concurrent[[:space:]]*=' "$CONFIG_FILE"; then
    sed -i.bak -E 's/^concurrent[[:space:]]*=[[:space:]]*.*/concurrent = 2/' "$CONFIG_FILE"
    rm -f "${CONFIG_FILE}.bak"
  else
    printf 'concurrent = 2\n' >> "$CONFIG_FILE"
  fi
  # Verify it actually took effect (defensive: catch any edge case where sed silently no-ops)
  if ! grep -qE '^concurrent[[:space:]]*=[[:space:]]*2[[:space:]]*$' "$CONFIG_FILE"; then
    warn "concurrent != 2 after tuning — check $CONFIG_FILE manually"
  else
    ok "concurrent = 2 set in $CONFIG_FILE (edit further with: just runner-tune)"
  fi

  log "Starting gitlab-runner service via brew"
  if brew services list 2>/dev/null | grep -qE '^gitlab-runner.*started'; then
    brew services restart gitlab-runner >/dev/null
    ok "gitlab-runner service restarted"
  else
    brew services start gitlab-runner >/dev/null
    ok "gitlab-runner service started"
  fi

  echo
  ok "Setup complete. Verify with:  gitlab-runner verify  &&  gitlab-runner list"
  echo
  cat <<-EOF
  $C_BLUE Next steps:$C_RESET
    • Push any commit → runner will pick up jobs from gitlab.com queue
    • Tail logs:     glab ci trace
    • Local-only:    just ci-local <job-name>     (no push, no minutes)
    • Tear down:     scripts/setup-local-gitlab-runner.sh --unregister

EOF
}

cmd_tune() {
  if [[ ! -f "$CONFIG_FILE" ]]; then
    err "No config to tune. Register first: scripts/setup-local-gitlab-runner.sh"
    exit 1
  fi
  log "Opening config.toml for editing (preserve [[runners]].token!)"
  # ROUND-2 FIX: check editor exit; don't restart on discard/abort to avoid loading broken config
  set +e
  ${EDITOR:-vi} "$CONFIG_FILE"
  local editor_rc=$?
  set -e
  if [[ $editor_rc -ne 0 ]]; then
    warn "Editor exited non-zero (rc=$editor_rc) — config NOT reloaded"
    return
  fi
  # ROUND-2 FIX: brew may not exist on Linux dev machines; warn instead of crashing
  if command -v brew >/dev/null 2>&1; then
    brew services restart gitlab-runner
    ok "Config tuned + brew service restarted"
  else
    warn "brew not found — restart gitlab-runner manually (e.g. systemctl restart gitlab-runner)"
  fi
}

cmd_unregister() {
  log "Listing currently registered runners"
  gitlab-runner list 2>&1 | tail -20
  echo
  read -r -p "Unregister ALL local runners? [y/N] " confirm
  if [[ "$confirm" =~ ^[Yy]$ ]]; then
    gitlab-runner unregister --all-runners
    # HIGH FIX #4: surface brew-stop failure instead of swallowing it (false success)
    if command -v brew >/dev/null 2>&1; then
      if ! brew services stop gitlab-runner 2>/dev/null; then
        warn "brew services stop failed (wrong user / not brew-managed). Stop manually:"
        warn "  launchctl bootout gui/$(id -u)/homebrew.mxcl.gitlab-runner"
      fi
    fi
    ok "All runners unregistered (verify with: gitlab-runner list)"
  else
    warn "Aborted (no changes)"
  fi
}

main() {
  case "${1:-register}" in
    --status|status)         cmd_status ;;
    --tune|tune)             cmd_tune ;;
    --unregister|unregister) cmd_unregister ;;
    --help|-h|help)
      sed -n '/^# Usage:/,/^# Doctrine:/p' "$0" | sed 's/^# \?//'
      ;;
    *)                       cmd_register ;;
  esac
}

main "$@"
