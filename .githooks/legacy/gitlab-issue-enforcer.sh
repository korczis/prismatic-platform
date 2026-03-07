#!/usr/bin/env bash
set -euo pipefail

# GITLAB ISSUE ENFORCER v2.0
# Automatic GitLab sync on commit with AIAD enforcement
# Classification: ARCHER SUPREME - ENTERPRISE INTEGRATION
# Date: 2025-12-11
# Update: Added .envrc.local loading for AIAD compliance

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}🔗 GITLAB ISSUE ENFORCER v2.0 (AIAD COMPLIANT)${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Load environment variables from .envrc.local (CRITICAL)
if [ -f ".envrc.local" ]; then
    echo -e "${BLUE}📋 Loading environment from .envrc.local...${NC}"
    set -a
    source .envrc.local 2>/dev/null || true
    set +a
fi

# Get variables (with defaults)
GITLAB_ENABLED="${GITLAB_ENABLED:-true}"
GITLAB_AUTO_SYNC="${GITLAB_AUTO_SYNC:-true}"
GITLAB_TOKEN="${GITLAB_TOKEN:-}"
GITLAB_PROJECT_ID="${GITLAB_PROJECT_ID:-korczis/prismatic-platform}"

# Debug output
echo -e "${BLUE}📊 GitLab Configuration:${NC}"
echo -e "   GITLAB_ENABLED: ${GITLAB_ENABLED}"
echo -e "   GITLAB_AUTO_SYNC: ${GITLAB_AUTO_SYNC}"
echo -e "   GITLAB_PROJECT_ID: ${GITLAB_PROJECT_ID}"
echo -e "   GITLAB_TOKEN: ${GITLAB_TOKEN:0:10}... (${#GITLAB_TOKEN} chars)"

if [ "$GITLAB_ENABLED" != "true" ]; then
    echo -e "${YELLOW}⚠️  GitLab integration disabled (GITLAB_ENABLED != true)${NC}"
    exit 0
fi

if [ -z "$GITLAB_TOKEN" ]; then
    echo -e "${YELLOW}⚠️  GITLAB_TOKEN not set${NC}"
    echo -e "${YELLOW}   Configure in .envrc.local:${NC}"
    echo -e "${YELLOW}   export GITLAB_TOKEN=\"glpat-xxx...\"${NC}"
    exit 0
fi

if [ "$GITLAB_AUTO_SYNC" != "true" ]; then
    echo -e "${YELLOW}⚠️  Auto-sync disabled (GITLAB_AUTO_SYNC != true)${NC}"
    exit 0
fi

echo -e "${BLUE}🔍 Checking for issues to sync...${NC}"

# Check if mix command is available
if ! command -v mix &> /dev/null; then
    echo -e "${YELLOW}⚠️  mix command not found, skipping GitLab sync${NC}"
    exit 0
fi

# Export variables for mix task
export GITLAB_TOKEN
export GITLAB_PROJECT_ID
export GITLAB_ENABLED
export GITLAB_AUTO_SYNC

# Run GitLab sync
echo -e "${BLUE}🚀 Syncing issues to GitLab...${NC}"
if timeout 30 mix issues sync gitlab 2>&1; then
    echo -e "${GREEN}✅ GitLab sync completed successfully${NC}"
else
    EXIT_CODE=$?
    if [ $EXIT_CODE -eq 124 ]; then
        echo -e "${YELLOW}⚠️  GitLab sync timed out (30s) - will retry next commit${NC}"
    else
        echo -e "${YELLOW}⚠️  GitLab sync encountered issues (exit code: $EXIT_CODE)${NC}"
        echo -e "${YELLOW}   This is non-blocking - commit will proceed${NC}"
    fi
fi

echo -e "${GREEN}✅ GitLab enforcement check complete${NC}"
exit 0
