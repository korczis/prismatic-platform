#!/usr/bin/env bash
# Provision PROMO_DEPLOY_SSH_KEY secret for the deploy-promo.yml workflow.
#
# One-shot interactive helper. Generates an ed25519 SSH keypair, prompts the
# operator to paste the public half into the deploy repo's Deploy keys UI
# (with write access), then stores the private half as the PROMO_DEPLOY_SSH_KEY
# secret on the source repo so .github/workflows/deploy-promo.yml can push.
#
# Idempotent: aborts cleanly if the secret already exists, so accidental
# re-runs cannot invalidate a working live deployment by rotating the key.
#
# Source repo: korczis/prismatic-platform           (workflow lives here)
# Deploy repo: prismatic-reality-com/prismatic-promo (force-push target)
#
# Usage: ./scripts/provision-promo-deploy-key.sh

set -euo pipefail

SOURCE_REPO="${SOURCE_REPO:-korczis/prismatic-platform}"
DEPLOY_REPO="${DEPLOY_REPO:-prismatic-reality-com/prismatic-promo}"
SECRET_NAME="${SECRET_NAME:-PROMO_DEPLOY_SSH_KEY}"
KEY_TITLE="${KEY_TITLE:-prismatic-platform deploy-promo workflow ($(date +%Y-%m-%d))}"

# ---------------------------------------------------------------------------
# Color helpers (mirrors style of sibling sites/promo/scripts/* helpers).
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[0;33m'
    BLUE='\033[0;34m'
    BOLD='\033[1m'
    NC='\033[0m'
else
    RED='' GREEN='' YELLOW='' BLUE='' BOLD='' NC=''
fi

red()    { printf '%b%s%b\n' "$RED"    "$*" "$NC"; }
green()  { printf '%b%s%b\n' "$GREEN"  "$*" "$NC"; }
yellow() { printf '%b%s%b\n' "$YELLOW" "$*" "$NC"; }
blue()   { printf '%b%s%b\n' "$BLUE"   "$*" "$NC"; }
bold()   { printf '%b%s%b\n' "$BOLD"   "$*" "$NC"; }

abort() { red "ERROR: $*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Pre-flight.
# ---------------------------------------------------------------------------
preflight() {
    bold "==> Pre-flight checks"

    # Required tools.
    local missing=()
    for bin in gh ssh-keygen; do
        command -v "$bin" >/dev/null 2>&1 || missing+=("$bin")
    done
    if (( ${#missing[@]} > 0 )); then
        abort "Required tools not found: ${missing[*]}"
    fi
    green "  - tools available: gh, ssh-keygen"

    # gh auth.
    if ! gh auth status >/dev/null 2>&1; then
        abort "gh CLI not authenticated. Run: gh auth login"
    fi
    green "  - gh CLI authenticated"

    # Source repo access (need admin to write secrets).
    if ! gh api "repos/${SOURCE_REPO}" --jq '.permissions' >/dev/null 2>&1; then
        abort "Cannot read repo metadata for ${SOURCE_REPO} via gh"
    fi
    local src_admin
    src_admin=$(gh api "repos/${SOURCE_REPO}" --jq '.permissions.admin' 2>/dev/null || echo "false")
    if [[ "$src_admin" != "true" ]]; then
        yellow "  - WARNING: you may lack admin on ${SOURCE_REPO} (admin=$src_admin); secret write may fail"
    else
        green "  - admin on ${SOURCE_REPO} (can write secrets)"
    fi

    # Deploy repo access (need admin/maintain to add deploy keys; we still
    # let the user proceed because they may add the key via web UI even if gh
    # cannot enumerate it — but warn loudly).
    if ! gh api "repos/${DEPLOY_REPO}" --jq '.permissions' >/dev/null 2>&1; then
        yellow "  - WARNING: cannot read ${DEPLOY_REPO} via gh (private repo or not in your scope?)"
    else
        local dep_push dep_admin
        dep_push=$(gh api "repos/${DEPLOY_REPO}" --jq '.permissions.push' 2>/dev/null || echo "false")
        dep_admin=$(gh api "repos/${DEPLOY_REPO}" --jq '.permissions.admin' 2>/dev/null || echo "false")
        if [[ "$dep_admin" == "true" ]]; then
            green "  - admin on ${DEPLOY_REPO} (can add deploy keys)"
        elif [[ "$dep_push" == "true" ]]; then
            yellow "  - push on ${DEPLOY_REPO} but NOT admin; deploy-key add likely fails — escalate access first"
        else
            yellow "  - WARNING: no push on ${DEPLOY_REPO} (push=$dep_push, admin=$dep_admin)"
        fi
    fi

    # Secret already configured?
    if gh api "repos/${SOURCE_REPO}/actions/secrets" --jq '.secrets[].name' 2>/dev/null \
        | grep -Fxq "$SECRET_NAME"; then
        green ""
        green "  Secret ${SECRET_NAME} is ALREADY configured on ${SOURCE_REPO}."
        yellow "  Nothing to do. To rotate, delete it first:"
        yellow "    gh secret delete ${SECRET_NAME} --repo ${SOURCE_REPO}"
        yellow "  ...also remove the matching public key from ${DEPLOY_REPO}/settings/keys"
        yellow "  before re-running this script (otherwise the old key stays live)."
        exit 0
    fi
    green "  - secret ${SECRET_NAME} not yet configured (proceeding)"
    echo
}

# ---------------------------------------------------------------------------
# Keypair generation.
# ---------------------------------------------------------------------------
KEY_PATH=""
generate_keypair() {
    bold "==> Generating ed25519 keypair"
    KEY_PATH="${TMPDIR:-/tmp}/promo_deploy_$$"
    if [[ -e "$KEY_PATH" || -e "${KEY_PATH}.pub" ]]; then
        abort "Stale temp keypair at ${KEY_PATH}* — remove it and retry"
    fi
    ssh-keygen \
        -t ed25519 \
        -f "$KEY_PATH" \
        -N '' \
        -q \
        -C "deploy@prismatic-promo $(date +%Y-%m-%d)"
    green "  - keypair written: ${KEY_PATH} (private), ${KEY_PATH}.pub (public)"
    echo
}

# ---------------------------------------------------------------------------
# Cleanup trap (always runs, even on failure / Ctrl-C).
# ---------------------------------------------------------------------------
cleanup() {
    if [[ -n "${KEY_PATH:-}" ]]; then
        if command -v shred >/dev/null 2>&1; then
            shred -u "$KEY_PATH" "${KEY_PATH}.pub" 2>/dev/null || true
        fi
        rm -f "$KEY_PATH" "${KEY_PATH}.pub" 2>/dev/null || true
    fi
}
trap cleanup EXIT INT TERM

# ---------------------------------------------------------------------------
# Interactive: prompt operator to add the public key on GitHub.
# ---------------------------------------------------------------------------
interactive_add_public_key() {
    bold "==> Add public key to ${DEPLOY_REPO}"
    echo
    yellow "  1. Open this URL in your browser:"
    blue   "       https://github.com/${DEPLOY_REPO}/settings/keys/new"
    echo
    yellow "  2. Use this title (suggested):"
    blue   "       ${KEY_TITLE}"
    echo
    yellow "  3. Paste the following PUBLIC key into the 'Key' field:"
    echo
    bold   "  ----------------------------- PUBLIC KEY -----------------------------"
    cat    "${KEY_PATH}.pub"
    bold   "  ----------------------------------------------------------------------"
    echo
    red    "  4. CRITICAL: TICK the 'Allow write access' checkbox."
    yellow "     Without write access the workflow CANNOT force-push the built site."
    echo
    yellow "  5. Click 'Add key'."
    echo
    read -rp "Press ENTER once the public key is added (or Ctrl-C to abort)... " _ack
    echo
}

# ---------------------------------------------------------------------------
# Best-effort verification that the deploy key landed.
# ---------------------------------------------------------------------------
verify_deploy_key() {
    bold "==> Verifying deploy key on ${DEPLOY_REPO}"
    if ! gh api "repos/${DEPLOY_REPO}/keys" --jq '.[].title' >/dev/null 2>&1; then
        yellow "  - cannot list deploy keys via gh (insufficient scope or repo privacy)"
        yellow "  - skipping verification; proceeding on trust"
        echo
        return 0
    fi
    if gh api "repos/${DEPLOY_REPO}/keys" --jq '.[].title' 2>/dev/null \
        | grep -Fxq "${KEY_TITLE}"; then
        green "  - deploy key '${KEY_TITLE}' found"
    else
        yellow "  - WARNING: deploy key titled '${KEY_TITLE}' not found"
        yellow "    (may be added under a different title — manual check recommended at"
        yellow "     https://github.com/${DEPLOY_REPO}/settings/keys )"
    fi
    echo
}

# ---------------------------------------------------------------------------
# Store the private key as a secret on the source repo.
# ---------------------------------------------------------------------------
store_secret() {
    bold "==> Storing private key as ${SECRET_NAME} on ${SOURCE_REPO}"
    if ! gh secret set "$SECRET_NAME" --repo "$SOURCE_REPO" < "$KEY_PATH"; then
        abort "gh secret set failed (likely missing admin on ${SOURCE_REPO})"
    fi
    green "  - secret ${SECRET_NAME} written"
    echo
}

# ---------------------------------------------------------------------------
# Confirm secret exists post-write.
# ---------------------------------------------------------------------------
verify_secret() {
    bold "==> Verifying secret"
    if gh api "repos/${SOURCE_REPO}/actions/secrets" --jq '.secrets[].name' 2>/dev/null \
        | grep -Fxq "$SECRET_NAME"; then
        green "  - confirmed: ${SECRET_NAME} present on ${SOURCE_REPO}"
    else
        abort "Secret ${SECRET_NAME} not visible after write"
    fi
    echo
}

# ---------------------------------------------------------------------------
# Optional: trigger first deploy.
# ---------------------------------------------------------------------------
maybe_trigger_deploy() {
    bold "==> Trigger first deploy?"
    local confirm
    read -rp "Run 'gh workflow run deploy-promo.yml --repo ${SOURCE_REPO}' now? [y/N]: " confirm
    case "${confirm:-N}" in
        y|Y|yes|YES)
            if gh workflow run deploy-promo.yml --repo "$SOURCE_REPO" 2>/dev/null; then
                green "  - workflow dispatched"
                echo
                yellow "  Watch progress with:"
                blue   "    gh run watch --repo ${SOURCE_REPO}"
                blue   "    gh run list --workflow=deploy-promo.yml --repo ${SOURCE_REPO} --limit 5"
            else
                yellow "  - workflow_dispatch failed (workflow may not be on default branch yet)"
                yellow "    Push a commit touching sites/promo/** to trigger via push event."
            fi
            ;;
        *)
            yellow "  - skipped; trigger later with:"
            blue   "      gh workflow run deploy-promo.yml --repo ${SOURCE_REPO}"
            ;;
    esac
    echo
}

# ---------------------------------------------------------------------------
# Main.
# ---------------------------------------------------------------------------
main() {
    bold "================================================================"
    bold " Prismatic Promo - SSH Deploy Key Provisioner"
    bold "================================================================"
    echo "  Source repo: ${SOURCE_REPO}"
    echo "  Deploy repo: ${DEPLOY_REPO}"
    echo "  Secret name: ${SECRET_NAME}"
    echo "  Key title:   ${KEY_TITLE}"
    echo

    preflight
    generate_keypair
    interactive_add_public_key
    verify_deploy_key
    store_secret
    verify_secret
    maybe_trigger_deploy

    green "================================================================"
    green " Provisioning complete."
    green "================================================================"
}

main "$@"
