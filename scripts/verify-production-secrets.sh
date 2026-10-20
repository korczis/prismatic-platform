#!/bin/bash
set -euo pipefail
# =============================================================================
# Prismatic Platform - Production Secrets Verification
# =============================================================================
# Run before deployment to verify all required secrets are configured.
#
# Usage:
#   ./scripts/verify-production-secrets.sh [APP_NAME]
#
# Arguments:
#   APP_NAME - Fly.io app name (default: prismatic-prod)
#
# Exit codes:
#   0 - All required secrets verified
#   1 - Missing required secrets
#
# Created: 2025-12-14 (ARCHER SUPREME Deployment Optimization)
# =============================================================================

set -Eeuo pipefail

# Configuration
APP="${1:-prismatic-prod}"
VERBOSE="${VERBOSE:-false}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# =============================================================================
# Required Secrets (Deployment BLOCKED if missing)
# =============================================================================
REQUIRED_SECRETS=(
  "SECRET_KEY_BASE"
  "DATABASE_URL"
)

# =============================================================================
# Recommended Secrets (Warning if missing)
# =============================================================================
RECOMMENDED_SECRETS=(
  "JWT_SECRET"
  "GITLAB_TOKEN"
)

# =============================================================================
# Optional Secrets (Info if missing)
# =============================================================================
OPTIONAL_SECRETS=(
  "REDIS_URL"
  "MEILISEARCH_MASTER_KEY"
  "OPENAI_API_KEY"
  "ANTHROPIC_API_KEY"
  "STRIPE_SECRET_KEY"
  "STRIPE_WEBHOOK_SECRET"
  "SENTRY_DSN"
  "HLIDAC_STATU_API_KEY"
  "MAILGUN_API_KEY"
  "DEEPGRAM_API_KEY"
  "ASSEMBLYAI_API_KEY"
)

# =============================================================================
# Functions
# =============================================================================

print_header() {
  echo ""
  echo -e "${BLUE}=============================================================================${NC}"
  echo -e "${BLUE} Prismatic Platform - Production Secrets Verification${NC}"
  echo -e "${BLUE}=============================================================================${NC}"
  echo -e " App: ${YELLOW}${APP}${NC}"
  echo -e " Date: $(date '+%Y-%m-%d %H:%M:%S')"
  echo -e "${BLUE}=============================================================================${NC}"
  echo ""
}

check_flyctl() {
  if ! command -v flyctl &> /dev/null; then
    echo -e "${RED}ERROR: flyctl is not installed${NC}"
    echo "Install with: brew install flyctl"
    exit 1
  fi
}

check_authentication() {
  if ! flyctl auth whoami &> /dev/null; then
    echo -e "${RED}ERROR: Not authenticated with Fly.io${NC}"
    echo "Run: flyctl auth login"
    exit 1
  fi
}

get_secrets_list() {
  flyctl secrets list --app "$APP" 2>/dev/null | tail -n +2 | awk '{print $1}'
}

check_secret() {
  local secret_name="$1"
  local secrets_list="$2"

  if echo "$secrets_list" | grep -q "^${secret_name}$"; then
    return 0
  else
    return 1
  fi
}

# =============================================================================
# Main Script
# =============================================================================

print_header
check_flyctl
check_authentication

echo "Fetching secrets list from Fly.io..."
# A failing `flyctl secrets list` fails the pipeline under pipefail, and a bare
# `SECRETS_LIST=$(...)` then aborted the script under `set -e`, so the warning
# written for exactly that case never printed and no secret was reported
# missing (GitLab #2109). A failed fetch is treated as an empty list: every
# required secret is then reported missing and the script exits 1.
SECRETS_LIST=$(get_secrets_list) || SECRETS_LIST=""

if [ -z "$SECRETS_LIST" ]; then
  echo -e "${YELLOW}WARNING: No secrets found or unable to fetch secrets list${NC}"
  echo "This might indicate the app doesn't exist or you don't have access."
  echo ""
fi

MISSING_REQUIRED=()
MISSING_RECOMMENDED=()
MISSING_OPTIONAL=()
# Incremented with VAR=$((VAR + 1)): `((VERIFIED_COUNT++))` on the zero counter
# returns 1 and aborted the script under `set -e` at the first secret found.
VERIFIED_COUNT=0

# =============================================================================
# Check Required Secrets
# =============================================================================
echo ""
echo -e "${BLUE}Checking Required Secrets (deployment blocked if missing)...${NC}"
echo ""

for secret in "${REQUIRED_SECRETS[@]}"; do
  if check_secret "$secret" "$SECRETS_LIST"; then
    echo -e "  ${GREEN}[OK]${NC} $secret"
    VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
  else
    echo -e "  ${RED}[MISSING]${NC} $secret ${RED}(REQUIRED)${NC}"
    MISSING_REQUIRED+=("$secret")
  fi
done

# =============================================================================
# Check Recommended Secrets
# =============================================================================
echo ""
echo -e "${BLUE}Checking Recommended Secrets (warning if missing)...${NC}"
echo ""

for secret in "${RECOMMENDED_SECRETS[@]}"; do
  if check_secret "$secret" "$SECRETS_LIST"; then
    echo -e "  ${GREEN}[OK]${NC} $secret"
    VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
  else
    echo -e "  ${YELLOW}[MISSING]${NC} $secret (recommended)"
    MISSING_RECOMMENDED+=("$secret")
  fi
done

# =============================================================================
# Check Optional Secrets
# =============================================================================
echo ""
echo -e "${BLUE}Checking Optional Secrets (info if missing)...${NC}"
echo ""

for secret in "${OPTIONAL_SECRETS[@]}"; do
  if check_secret "$secret" "$SECRETS_LIST"; then
    echo -e "  ${GREEN}[OK]${NC} $secret"
    VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
  else
    echo -e "  ${YELLOW}[SKIP]${NC} $secret (optional)"
    MISSING_OPTIONAL+=("$secret")
  fi
done

# =============================================================================
# Summary
# =============================================================================
echo ""
echo -e "${BLUE}=============================================================================${NC}"
echo -e "${BLUE} Summary${NC}"
echo -e "${BLUE}=============================================================================${NC}"
echo ""
echo -e "  Verified secrets: ${GREEN}${VERIFIED_COUNT}${NC}"
echo -e "  Missing required: ${RED}${#MISSING_REQUIRED[@]}${NC}"
echo -e "  Missing recommended: ${YELLOW}${#MISSING_RECOMMENDED[@]}${NC}"
echo -e "  Missing optional: ${#MISSING_OPTIONAL[@]}"
echo ""

# =============================================================================
# Exit Status
# =============================================================================

if [ ${#MISSING_REQUIRED[@]} -gt 0 ]; then
  echo -e "${RED}=============================================================================${NC}"
  echo -e "${RED} DEPLOYMENT BLOCKED: Missing Required Secrets${NC}"
  echo -e "${RED}=============================================================================${NC}"
  echo ""
  echo "The following required secrets must be set before deployment:"
  echo ""
  for secret in "${MISSING_REQUIRED[@]}"; do
    echo -e "  ${RED}- $secret${NC}"
  done
  echo ""
  echo "Set secrets with:"
  echo ""
  for secret in "${MISSING_REQUIRED[@]}"; do
    echo "  flyctl secrets set ${secret}=\"your-value\" --app $APP"
  done
  echo ""
  exit 1
fi

if [ ${#MISSING_RECOMMENDED[@]} -gt 0 ]; then
  echo -e "${YELLOW}=============================================================================${NC}"
  echo -e "${YELLOW} WARNING: Missing Recommended Secrets${NC}"
  echo -e "${YELLOW}=============================================================================${NC}"
  echo ""
  echo "Consider setting these secrets for full functionality:"
  echo ""
  for secret in "${MISSING_RECOMMENDED[@]}"; do
    echo -e "  ${YELLOW}- $secret${NC}"
  done
  echo ""
fi

echo -e "${GREEN}=============================================================================${NC}"
echo -e "${GREEN} All required secrets verified - Deployment can proceed${NC}"
echo -e "${GREEN}=============================================================================${NC}"
echo ""

exit 0
