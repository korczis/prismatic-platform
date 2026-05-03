#!/usr/bin/env bash
# triage-deploy-failure.sh
#
# Interactive helper that classifies the most recent failed run of
# .github/workflows/deploy-promo.yml and emits concrete, copy-pasteable
# remediation commands.
#
# Background: 10+ runs have failed at "Setup SSH for deploy repo" because
# secret PROMO_DEPLOY_SSH_KEY is unset. `gh run view --log-failed` output
# is verbose and easy to misread. This script auto-discovers the latest
# failure, parses the failed step name, maps it to a known failure mode,
# and prints structured triage so the operator does not need to click
# through the GitHub UI.
#
# Usage:
#   bash scripts/triage-deploy-failure.sh [RUN_ID]
#
# If RUN_ID is omitted, the most recent FAILED run of deploy-promo.yml is
# auto-discovered. Pass an explicit RUN_ID to triage an older run.
#
# Exit codes:
#   0  — analysis printed (or no failures found)
#   1  — gh CLI missing or unauthenticated
#   2  — workflow not found / parse error
#
# Doctrine: ZERO (no bare rescues — strict bash with set -uo pipefail),
# CZE (Czech rationale + English technical body), HYGIENE (single file,
# no orphan helpers).

set -uo pipefail

WORKFLOW="deploy-promo.yml"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ---------- color helpers (only when stdout is a tty) ----------
if [[ -t 1 ]]; then
  C_RED=$'\e[31m'; C_GRN=$'\e[32m'; C_YLW=$'\e[33m'
  C_BLU=$'\e[34m'; C_BLD=$'\e[1m'; C_RST=$'\e[0m'
else
  C_RED=""; C_GRN=""; C_YLW=""; C_BLU=""; C_BLD=""; C_RST=""
fi

print_header() {
  printf '%s================================================================%s\n' "$C_BLD" "$C_RST"
  printf '%s  Promo Deploy Triage  -  %s%s\n' "$C_BLD" "$1" "$C_RST"
  printf '%s================================================================%s\n' "$C_BLD" "$C_RST"
}

# ---------- pre-flight ----------
if ! command -v gh >/dev/null 2>&1; then
  printf '%sERR%s gh CLI not found in PATH. Install: brew install gh\n' "$C_RED" "$C_RST" >&2
  exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  printf '%sERR%s gh not authenticated. Run: gh auth login\n' "$C_RED" "$C_RST" >&2
  exit 1
fi

# ---------- discover run ----------
RUN_ID="${1:-}"

if [[ -z "$RUN_ID" ]]; then
  printf '%sINFO%s Searching for latest failed run of %s ...\n' "$C_BLU" "$C_RST" "$WORKFLOW"
  RUN_ID=$(gh run list \
    --workflow="$WORKFLOW" \
    --limit=1 \
    --status=failure \
    --json databaseId \
    --jq '.[0].databaseId // empty' 2>/dev/null)

  if [[ -z "$RUN_ID" ]]; then
    printf '%sOK%s No recent failures of %s. Nothing to triage.\n' "$C_GRN" "$C_RST" "$WORKFLOW"
    exit 0
  fi
fi

# ---------- fetch run metadata ----------
RUN_JSON=$(gh run view "$RUN_ID" \
  --json databaseId,conclusion,status,url,createdAt,event,headSha,headBranch,jobs 2>/dev/null)

if [[ -z "$RUN_JSON" ]]; then
  printf '%sERR%s Could not fetch run %s (not found or no permission)\n' "$C_RED" "$C_RST" "$RUN_ID" >&2
  exit 2
fi

RUN_URL=$(printf '%s' "$RUN_JSON" | jq -r '.url // "n/a"')
RUN_CONCLUSION=$(printf '%s' "$RUN_JSON" | jq -r '.conclusion // "unknown"')
RUN_CREATED=$(printf '%s' "$RUN_JSON" | jq -r '.createdAt // "n/a"')
RUN_EVENT=$(printf '%s' "$RUN_JSON" | jq -r '.event // "n/a"')
RUN_SHA=$(printf '%s' "$RUN_JSON" | jq -r '.headSha // "n/a"' | cut -c1-12)
RUN_BRANCH=$(printf '%s' "$RUN_JSON" | jq -r '.headBranch // "n/a"')

# First failed step across all jobs (typically only 1 job for promo deploy).
FAILED_STEP=$(printf '%s' "$RUN_JSON" | jq -r '
  [.jobs[]
    | .steps[]
    | select(.conclusion == "failure")
    | .name] | .[0] // ""')

JOB_ID=$(printf '%s' "$RUN_JSON" | jq -r '
  [.jobs[]
    | select(any(.steps[]; .conclusion == "failure"))
    | .databaseId] | .[0] // empty')

# ---------- classify ----------
CATEGORY="UNKNOWN"
SEVERITY="UNKNOWN"
ETA="unknown"
REMEDIATION=""
ROOT_CAUSE=""

case "$FAILED_STEP" in
  "Verify SSH secret configured (pre-flight)"|"Setup SSH for deploy repo")
    CATEGORY="SSH_SECRET_MISSING_OR_INVALID"
    SEVERITY="BLOCKING"
    ETA="5-10 min (one-time provisioning)"
    ROOT_CAUSE="Repository secret PROMO_DEPLOY_SSH_KEY is unset, empty, or malformed."
    REMEDIATION=$(cat <<'EOF'
1) Generate ed25519 deploy keypair (locally):
   ssh-keygen -t ed25519 -f /tmp/promo_deploy -N '' -C 'prismatic-promo deploy bot'

2) Add PUBLIC key to deploy repo with WRITE access:
   gh ssh-key add /tmp/promo_deploy.pub --type signing --title 'promo-deploy' \
     --repo prismatic-reality-com/prismatic-promo
   # OR via UI (CHECK 'Allow write access' checkbox):
   # https://github.com/prismatic-reality-com/prismatic-promo/settings/keys/new

3) Add PRIVATE key as repo secret on this repo:
   gh secret set PROMO_DEPLOY_SSH_KEY \
     --repo korczis/prismatic-platform \
     < /tmp/promo_deploy

4) Discard local key files:
   shred -u /tmp/promo_deploy /tmp/promo_deploy.pub 2>/dev/null || \
     rm -f /tmp/promo_deploy /tmp/promo_deploy.pub

5) Re-run workflow:
   gh workflow run deploy-promo.yml --repo korczis/prismatic-platform

Convenience wrapper (if it exists):
   bash scripts/provision-promo-deploy-key.sh
EOF
    )
    ;;

  "Validate internal links (zola check)")
    CATEGORY="ZOLA_INTERNAL_LINK_BROKEN"
    SEVERITY="BLOCKING"
    ETA="5-15 min"
    ROOT_CAUSE="Broken @/ ref or anchor inside sites/promo/content/ (or symlinked apps/prismatic_web/priv/content/)."
    REMEDIATION=$(cat <<'EOF'
1) Reproduce locally (fastest path):
   cd sites/promo && zola check --skip-external-links

2) Auto-fix common @/ ref typos:
   mix promo.fix_links

3) Validate anchors (#section IDs):
   mix promo.check_anchors

4) Inspect the failed run log for exact link:
   gh run view RUN_ID --log-failed --job=JOB_ID | grep -E '(error|broken|404)'

5) Common patterns:
   - @/glossary/foo.md     -> file does not exist
   - @/page.md#missing-id  -> anchor target removed
   - relative ../../path   -> not supported by Zola
EOF
    )
    ;;

  "Verify subpath links present (multi-page)")
    CATEGORY="SUBPATH_HREF_FORMAT_MISMATCH"
    SEVERITY="BLOCKING"
    ETA="10-30 min"
    ROOT_CAUSE="Built HTML missing subpath-prefixed hrefs (e.g. base_url misconfigured, or minify_html toggled changing href format)."
    REMEDIATION=$(cat <<'EOF'
1) Verify base_url in config.toml:
   grep -E '^base_url' sites/promo/config.toml
   # Should match: https://prismatic-reality-com.github.io/prismatic-promo

2) Build locally and inspect actual hrefs:
   cd sites/promo && zola build
   grep -oE 'href=[^ >]+' public/lab/index.html | head -20

3) Check minify_html setting (toggling changes quote style):
   grep -E 'minify_html' sites/promo/config.toml

4) Inspect failed run log for which page failed and href count:
   gh run view RUN_ID --log-failed --job=JOB_ID | grep -E '(FAIL|OK):'
EOF
    )
    ;;

  "Build and force-push to deploy repo")
    CATEGORY="DEPLOY_REPO_PUSH_REJECTED"
    SEVERITY="BLOCKING"
    ETA="5-10 min"
    ROOT_CAUSE="git push rejected: deploy key lacks write access OR deploy repo settings disallow force-push."
    REMEDIATION=$(cat <<'EOF'
1) Verify deploy key has write access:
   Open: https://github.com/prismatic-reality-com/prismatic-promo/settings/keys
   Confirm 'promo-deploy' key has WRITE checkbox enabled.

2) Verify branch protection allows force-push (if main is protected):
   Open: https://github.com/prismatic-reality-com/prismatic-promo/settings/branches
   Either remove protection on main, OR add deploy bot to bypass list.

3) Test SSH locally with the deploy key:
   GIT_SSH_COMMAND='ssh -i /path/to/promo_deploy -o IdentitiesOnly=yes' \
     git ls-remote git@github.com:prismatic-reality-com/prismatic-promo.git

4) Inspect exact rejection reason:
   gh run view RUN_ID --log-failed --job=JOB_ID | grep -E '(rejected|denied|403|permission)'
EOF
    )
    ;;

  "Verify live site responds")
    CATEGORY="CDN_PROPAGATION_OR_PUSH_NO_OP"
    SEVERITY="ADVISORY"
    ETA="5 min wait, OR investigate"
    ROOT_CAUSE="Live URL returned non-200 within 30 retries x 10s. Either GitHub Pages CDN is propagating slowly OR force-push silently no-op'd."
    REMEDIATION=$(cat <<'EOF'
1) Wait 5 min then probe manually:
   curl -sSL -o /dev/null -w '%{http_code}\n' \
     https://prismatic-reality-com.github.io/prismatic-promo/

2) Verify deploy repo HEAD updated recently:
   gh api repos/prismatic-reality-com/prismatic-promo/commits/main \
     --jq '.commit.committer.date + " " + .sha'

3) Check Pages build status on deploy repo:
   gh api repos/prismatic-reality-com/prismatic-promo/pages/builds \
     --jq '.[0] | {status, error: .error.message, created_at}'

4) If consistently failing > 1 hour: re-run workflow:
   gh workflow run deploy-promo.yml --repo korczis/prismatic-platform
EOF
    )
    ;;

  "Install npm dependencies"|"Build TailwindCSS"|"Install Zola"|"Setup Node.js"|"Checkout source")
    CATEGORY="INFRA_TRANSIENT"
    SEVERITY="TRANSIENT"
    ETA="2 min (just re-run)"
    ROOT_CAUSE="GitHub Actions infrastructure flake: npm registry, apt, runner image, or git clone hiccup. Workflow already retries npm install once internally."
    REMEDIATION=$(cat <<'EOF'
1) Re-run failed jobs only (cheapest):
   gh run rerun RUN_ID --failed --repo korczis/prismatic-platform

2) If repeated failures, check status pages:
   - https://www.githubstatus.com/
   - https://status.npmjs.org/

3) Full re-run (if --failed insufficient):
   gh run rerun RUN_ID --repo korczis/prismatic-platform
EOF
    )
    ;;

  "Smoke-test top broken-ref targets (advisory)")
    CATEGORY="FALSE_POSITIVE_ADVISORY"
    SEVERITY="NONE"
    ETA="0 min"
    ROOT_CAUSE="This step is intentionally advisory (exit 0 always). If it shows as 'failure' the workflow file has been modified."
    REMEDIATION=$(cat <<'EOF'
1) Inspect workflow diff:
   git log -p .github/workflows/deploy-promo.yml | head -100

2) Restore exit 0 contract per workflow comment:
   '# Advisory only - exit 0 always. Ratchet enforces no NEW breakage.'
EOF
    )
    ;;

  "")
    CATEGORY="NO_FAILED_STEP_FOUND"
    SEVERITY="UNKNOWN"
    ETA="manual investigation"
    ROOT_CAUSE="Run conclusion is failure but no individual step is marked failed. Likely cancelled, timed out, or job-level error."
    REMEDIATION=$(cat <<'EOF'
1) Open run in browser:
   gh run view RUN_ID --web

2) Check job-level error:
   gh run view RUN_ID --log | head -50
EOF
    )
    ;;

  *)
    CATEGORY="UNKNOWN_STEP"
    SEVERITY="MANUAL"
    ETA="manual investigation"
    ROOT_CAUSE="Failed step not in known catalog. Update this script's case statement."
    REMEDIATION=$(cat <<EOF
1) Inspect step output:
   gh run view $RUN_ID --log-failed --job=$JOB_ID

2) After diagnosing, add new case branch to scripts/triage-deploy-failure.sh
   so the next operator does not have to repeat the investigation.
EOF
    )
    ;;
esac

# ---------- emit triage ----------
print_header "Run #$RUN_ID"

printf '%sRun ID%s        %s\n' "$C_BLD" "$C_RST" "$RUN_ID"
printf '%sURL%s           %s\n' "$C_BLD" "$C_RST" "$RUN_URL"
printf '%sConclusion%s    %s%s%s\n' "$C_BLD" "$C_RST" "$C_RED" "$RUN_CONCLUSION" "$C_RST"
printf '%sCreated%s       %s\n' "$C_BLD" "$C_RST" "$RUN_CREATED"
printf '%sEvent%s         %s\n' "$C_BLD" "$C_RST" "$RUN_EVENT"
printf '%sBranch / SHA%s  %s @ %s\n' "$C_BLD" "$C_RST" "$RUN_BRANCH" "$RUN_SHA"
printf '\n'
printf '%sFailed Step%s   %s%s%s\n' "$C_BLD" "$C_RST" "$C_YLW" "${FAILED_STEP:-<none>}" "$C_RST"
printf '%sCategory%s      %s\n' "$C_BLD" "$C_RST" "$CATEGORY"
printf '%sSeverity%s      %s\n' "$C_BLD" "$C_RST" "$SEVERITY"
printf '%sETA%s           %s\n' "$C_BLD" "$C_RST" "$ETA"
printf '\n'
printf '%sRoot cause%s\n' "$C_BLD" "$C_RST"
printf '  %s\n' "$ROOT_CAUSE"
printf '\n'
printf '%sRemediation%s\n' "$C_BLD" "$C_RST"
# substitute placeholders so user can copy-paste verbatim
printf '%s\n' "$REMEDIATION" \
  | sed -e "s/RUN_ID/$RUN_ID/g" \
        -e "s/JOB_ID/${JOB_ID:-<job-id>}/g" \
  | sed 's/^/  /'
printf '\n'
printf '%sFurther inspection%s\n' "$C_BLD" "$C_RST"
printf '  gh run view %s --log-failed --job=%s\n' "$RUN_ID" "${JOB_ID:-<job-id>}"
printf '  gh run view %s --web\n' "$RUN_ID"
printf '\n'
