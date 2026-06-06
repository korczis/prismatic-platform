#!/usr/bin/env bash
set -euo pipefail

# GITLAB ENFORCEMENT SETUP v1.0
# Automatic GitLab issue tracking enforcement
# Classification: ARCHER SUPREME - ENTERPRISE INTEGRATION
# Date: 2025-12-11

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}🔗 GITLAB ENFORCEMENT SETUP v1.0${NC}"
echo -e "${CYAN}   Classification: ARCHER SUPREME - ENTERPRISE INTEGRATION${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# Check for .envrc.local
if [ ! -f ".envrc.local" ]; then
    echo -e "${RED}❌ .envrc.local not found${NC}"
    echo -e "${YELLOW}   Create .envrc.local from .envrc.local.example${NC}"
    exit 1
fi

# Check for GITLAB_TOKEN
if ! grep -q "GITLAB_TOKEN=" .envrc.local 2>/dev/null; then
    echo -e "${YELLOW}⚠️  GITLAB_TOKEN not found in .envrc.local${NC}"
    echo -e "${BLUE}   Adding GitLab configuration template...${NC}"

    cat >> .envrc.local << 'EOF'

# =====================================================
# GITLAB ISSUE TRACKING (ARCHER SUPREME - 2025-12-11)
# =====================================================
# Bidirectional issue synchronization with GitLab
# Docs: docs/GITLAB_ISSUE_TRACKING.md
export GITLAB_TOKEN=""
export GITLAB_PROJECT_ID="prismatic/platform"
export GITLAB_ENABLED="true"
export GITLAB_AUTO_SYNC="true"
export GITLAB_AUTO_SYNC_ON_COMPLETION="true"
# export GITLAB_API_BASE="https://gitlab.com/api/v4"
# export GITLAB_SYNC_INTERVAL="300000"
EOF

    echo -e "${GREEN}✅ GitLab configuration added to .envrc.local${NC}"
fi

# Check if token is set
GITLAB_TOKEN=$(grep "GITLAB_TOKEN=" .envrc.local | cut -d'"' -f2 || echo "")

if [ -z "$GITLAB_TOKEN" ]; then
    echo -e "${YELLOW}⚠️  GITLAB_TOKEN is empty${NC}"
    echo -e "${BLUE}   Please set your GitLab Personal Access Token in .envrc.local${NC}"
    echo -e "${BLUE}   Required scopes: api, read_repository, write_repository${NC}"
    echo ""
    echo -e "${CYAN}   Steps to get token:${NC}"
    echo -e "${CYAN}   1. Go to GitLab > Settings > Access Tokens${NC}"
    echo -e "${CYAN}   2. Create token with 'api' scope${NC}"
    echo -e "${CYAN}   3. Add to .envrc.local: export GITLAB_TOKEN=\"glpat-xxx\"${NC}"
    echo -e "${CYAN}   4. Run: direnv allow${NC}"
else
    echo -e "${GREEN}✅ GITLAB_TOKEN is configured${NC}"
fi

# Install GitLab enforcement hook
echo ""
echo -e "${BLUE}📦 Installing GitLab enforcement hook...${NC}"

# Create the GitLab enforcement hook
mkdir -p .githooks
cat > .githooks/gitlab-issue-enforcer.sh << 'HOOK_EOF'
#!/usr/bin/env bash

# GITLAB ISSUE ENFORCER v1.0
# Automatic GitLab sync on commit
# Classification: ARCHER SUPREME - ENTERPRISE INTEGRATION

set -Eeuo pipefail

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
HOOK_EOF

chmod +x .githooks/gitlab-issue-enforcer.sh
echo -e "${GREEN}✅ Created .githooks/gitlab-issue-enforcer.sh${NC}"

# Check if GitLab hook is already in pre-commit
if grep -q "gitlab-issue-enforcer" .githooks/pre-commit 2>/dev/null; then
    echo -e "${GREEN}✅ GitLab enforcement already in pre-commit hook${NC}"
else
    echo -e "${BLUE}📝 Adding GitLab enforcement to pre-commit hook...${NC}"

    # Create backup
    cp .githooks/pre-commit ".githooks/pre-commit.backup.$(date +%Y%m%d%H%M%S)"

    # Add GitLab phase before the final authorization
    sed -i '' '/ARCHER SUPREME v5.0 AUTHORIZATION GRANTED/i\
# PHASE 5: GITLAB ISSUE SYNC (ARCHER SUPREME - 2025-12-11)\
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"\
echo "🔗 PHASE 5: GITLAB ISSUE SYNC"\
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"\
\
if [ -f "./.githooks/gitlab-issue-enforcer.sh" ]; then\
    ./.githooks/gitlab-issue-enforcer.sh\
    # GitLab sync is non-blocking - failures don'\''t stop commit\
    echo "✅ PHASE 5 COMPLETE: GitLab issue sync processed"\
else\
    echo "⚠️  GitLab enforcer not found, skipping..."\
fi\
echo ""\
\
' .githooks/pre-commit

    echo -e "${GREEN}✅ GitLab enforcement added to pre-commit hook${NC}"
fi

# Update authorization message to include GitLab
if grep -q "Zero warnings + DX quality + session hygiene + quality gates" .githooks/pre-commit 2>/dev/null; then
    sed -i '' 's/Zero warnings + DX quality + session hygiene + quality gates/Zero warnings + DX quality + session hygiene + quality gates + GitLab sync/g' .githooks/pre-commit
fi

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ GITLAB ENFORCEMENT SETUP COMPLETE${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "${BLUE}📋 Next Steps:${NC}"
echo -e "${CYAN}   1. Set GITLAB_TOKEN in .envrc.local${NC}"
echo -e "${CYAN}   2. Run: direnv allow${NC}"
echo -e "${CYAN}   3. Test sync: mix issues sync gitlab --dry-run${NC}"
echo -e "${CYAN}   4. Commits will now auto-sync issues to GitLab${NC}"
echo ""
echo -e "${BLUE}📖 Documentation:${NC}"
echo -e "${CYAN}   docs/GITLAB_ISSUE_TRACKING.md${NC}"
echo ""
