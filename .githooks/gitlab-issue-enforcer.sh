#!/usr/bin/env bash

# GITLAB ISSUE ENFORCER v1.0
# Automatic GitLab sync on commit
# Classification: ARCHER SUPREME - ENTERPRISE INTEGRATION
# Date: 2025-12-11

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}🔗 GITLAB ISSUE ENFORCER v1.0${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Check if GitLab integration is enabled
GITLAB_ENABLED="${GITLAB_ENABLED:-true}"
GITLAB_AUTO_SYNC="${GITLAB_AUTO_SYNC:-true}"
GITLAB_TOKEN="${GITLAB_TOKEN:-}"

if [ "$GITLAB_ENABLED" != "true" ]; then
    echo -e "${YELLOW}⚠️  GitLab integration disabled, skipping...${NC}"
    exit 0
fi

if [ -z "$GITLAB_TOKEN" ]; then
    echo -e "${YELLOW}⚠️  GITLAB_TOKEN not set, skipping sync...${NC}"
    echo -e "${YELLOW}   Run: ./scripts/setup-gitlab-enforcement.sh${NC}"
    exit 0
fi

if [ "$GITLAB_AUTO_SYNC" != "true" ]; then
    echo -e "${YELLOW}⚠️  Auto-sync disabled, skipping...${NC}"
    exit 0
fi

echo -e "${BLUE}🔍 Checking for completed issues to sync...${NC}"

# Check if mix command is available
if ! command -v mix &> /dev/null; then
    echo -e "${YELLOW}⚠️  mix command not found, skipping GitLab sync${NC}"
    exit 0
fi

# Run GitLab sync in dry-run mode first
echo -e "${BLUE}📋 Running dry-run sync to preview changes...${NC}"
if mix issues sync gitlab --dry-run 2>/dev/null; then
    # If dry-run succeeds, do actual sync
    echo -e "${BLUE}🚀 Syncing issues to GitLab...${NC}"
    if mix issues sync gitlab 2>/dev/null; then
        echo -e "${GREEN}✅ GitLab sync completed successfully${NC}"
    else
        echo -e "${YELLOW}⚠️  GitLab sync encountered issues (non-blocking)${NC}"
    fi
else
    echo -e "${YELLOW}⚠️  No issues to sync or sync unavailable${NC}"
fi

echo -e "${GREEN}✅ GitLab enforcement check complete${NC}"
exit 0
