#!/usr/bin/env bash
# manual_deploy.sh — DEPRECATED legacy shim → safe-zola-build + canonical deploy script.
#
# 🇨🇿 Předchozí verze tohoto skriptu volala přímo `zola build` (řádek 16) bez
#     timeout, traps nebo memory limits — což byla jedna z příčin 8GB+ peaků
#     a zombie procesů popsaných v sites/promo/docs/OPERATIONS_ZOLA.md.
#
# Nyní deleguje na canonical deploy pipeline:
#   1. sites/promo/scripts/deploy-to-github-pages.sh — orchestrace s timing reportem
#   2. která interně volá memory-efficient-build.sh (legacy shim)
#   3. která deleguje na safe-zola-build.sh (bounded, observable, fail-fast)
#
# Pro běžný deploy preferujte:
#   just deploy-promo-safe github
# Pro CI:
#   .github/workflows/deploy-promo.yml (uses same pipeline)

set -Eeuo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_SCRIPT="$REPO_ROOT/sites/promo/scripts/deploy-to-github-pages.sh"

if [[ ! -x "$DEPLOY_SCRIPT" ]]; then
    echo "[manual_deploy] FATAL: missing $DEPLOY_SCRIPT" >&2
    exit 1
fi

echo "[manual_deploy] DEPRECATED — delegating to canonical deploy pipeline."
echo "[manual_deploy] Recommended: just deploy-promo-safe github"
echo ""

exec bash "$DEPLOY_SCRIPT"
