#!/bin/bash
set -euo pipefail

# BRUTAL GITLAB ENFORCEMENT INSTALLATION SCRIPT v1.0
# Classification: COSMIC CLEARANCE - ABSOLUTE DEPLOYMENT
# Authority: ARCHER SUPREME - Zero Exceptions

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${BLUE}${BOLD}🚨 BRUTAL GITLAB ENFORCEMENT - INSTALLATION${NC}"
echo "================================================="
echo ""
echo -e "${YELLOW}⚠️  WARNING: This will install BRUTAL enforcement hooks${NC}"
echo -e "${YELLOW}   All future commits will be BLOCKED without GitLab issues${NC}"
echo -e "${YELLOW}   NO BYPASSES. NO EXCEPTIONS. NO 'LATER'.${NC}"
echo ""

# Confirmation prompt
read -p "Do you want to proceed with BRUTAL enforcement installation? (yes/no): " CONFIRM
if [ "$CONFIRM" != "yes" ]; then
    echo -e "${RED}❌ Installation aborted by user${NC}"
    exit 1
fi

echo ""
echo -e "${BLUE}📋 Installation Plan:${NC}"
echo "   1. Verify environment configuration"
echo "   2. Install pre-commit hook"
echo "   3. Setup AIAD command interceptors"
echo "   4. Deploy enforcement modules"
echo "   5. Create monitoring dashboard"
echo "   6. Validate enforcement pipeline"
echo ""

# Step 1: Verify environment
echo -e "${BLUE}Step 1: Verifying Environment Configuration${NC}"
echo "=============================================="

if [ ! -f .envrc.local ]; then
    echo -e "${RED}❌ CRITICAL: .envrc.local not found${NC}"
    echo "   Please create .envrc.local with GitLab configuration"
    exit 1
fi

source .envrc.local

if [ -z "$GITLAB_TOKEN" ]; then
    echo -e "${RED}❌ CRITICAL: GITLAB_TOKEN not configured${NC}"
    echo "   Add: export GITLAB_TOKEN=\"***REMOVED***\" to .envrc.local"
    exit 1
fi

if [ -z "$GITLAB_PROJECT_ID" ]; then
    echo -e "${RED}❌ CRITICAL: GITLAB_PROJECT_ID not configured${NC}"
    echo "   Add: export GITLAB_PROJECT_ID=\"your-project\" to .envrc.local"
    exit 1
fi

# Test GitLab API connectivity
echo "🔍 Testing GitLab API connectivity..."
API_TEST=$(curl -s -w "%{http_code}" --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    "https://gitlab.com/api/v4/projects/${GITLAB_PROJECT_ID}" -o /dev/null)

if [ "$API_TEST" = "200" ]; then
    echo -e "${GREEN}✅ GitLab API connectivity verified${NC}"
else
    echo -e "${RED}❌ GitLab API test failed (HTTP $API_TEST)${NC}"
    echo "   Check your token and project ID"
    exit 1
fi

# Step 2: Install pre-commit hook
echo ""
echo -e "${BLUE}Step 2: Installing Pre-Commit Hook${NC}"
echo "==================================="

# Create .git/hooks directory if it doesn't exist
mkdir -p .git/hooks

# Backup existing pre-commit hook if it exists
if [ -f .git/hooks/pre-commit ]; then
    BACKUP_FILE=".git/hooks/pre-commit.backup.$(date +%Y%m%d_%H%M%S)"
    mv .git/hooks/pre-commit "$BACKUP_FILE"
    echo -e "${YELLOW}⚠️  Existing pre-commit hook backed up to: $BACKUP_FILE${NC}"
fi

# Install our brutal enforcement hook
cp hooks/pre-commit-gitlab-enforcer .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

echo -e "${GREEN}✅ Pre-commit hook installed${NC}"
echo "   Location: .git/hooks/pre-commit"
echo "   Mode: BRUTAL (auto-creates issues for orphaned commits)"

# Step 3: Setup environment defaults
echo ""
echo -e "${BLUE}Step 3: Configuring Enforcement Settings${NC}"
echo "========================================"

# Add enforcement settings to .envrc.local if not present
if ! grep -q "GITLAB_ENFORCEMENT_ENABLED" .envrc.local; then
    echo "" >> .envrc.local
    echo "# ===== BRUTAL GITLAB ENFORCEMENT SETTINGS =====" >> .envrc.local
    echo "export GITLAB_ENFORCEMENT_ENABLED=\"true\"" >> .envrc.local
    echo "export GITLAB_BRUTAL_MODE=\"true\"" >> .envrc.local
    echo "export GITLAB_AUTO_SYNC_ON_COMPLETION=\"true\"" >> .envrc.local
    echo "" >> .envrc.local
    echo -e "${GREEN}✅ Enforcement settings added to .envrc.local${NC}"
else
    echo -e "${GREEN}✅ Enforcement settings already configured${NC}"
fi

# Step 4: Test the hook
echo ""
echo -e "${BLUE}Step 4: Testing Enforcement Hook${NC}"
echo "================================"

echo "🧪 Testing hook with mock commit..."

# Create a test commit to verify the hook works
echo "# Test file for enforcement validation" > .enforcement_test
git add .enforcement_test

# Test hook manually (without actual commit)
if ./hooks/pre-commit-gitlab-enforcer; then
    echo -e "${GREEN}✅ Enforcement hook test passed${NC}"
    # Clean up test file
    git reset HEAD .enforcement_test
    rm -f .enforcement_test
else
    echo -e "${RED}❌ Enforcement hook test failed${NC}"
    git reset HEAD .enforcement_test
    rm -f .enforcement_test
    exit 1
fi

# Step 5: Deploy AIAD integration
echo ""
echo -e "${BLUE}Step 5: Deploying AIAD Integration${NC}"
echo "================================="

# Check if the enforcement modules were created
if [ -f apps/prismatic/lib/prismatic/gitlab/brutal_enforcer.ex ]; then
    echo -e "${GREEN}✅ BrutalEnforcer module available${NC}"
else
    echo -e "${RED}❌ BrutalEnforcer module not found${NC}"
    echo "   Expected: apps/prismatic/lib/prismatic/gitlab/brutal_enforcer.ex"
    exit 1
fi

if [ -f apps/prismatic/lib/prismatic/aiad/command_interceptor.ex ]; then
    echo -e "${GREEN}✅ CommandInterceptor module available${NC}"
else
    echo -e "${RED}❌ CommandInterceptor module not found${NC}"
    echo "   Expected: apps/prismatic/lib/prismatic/aiad/command_interceptor.ex"
    exit 1
fi

# Compile the platform to ensure new modules work
echo "🔧 Compiling platform with enforcement modules..."
if mix compile >/dev/null 2>&1; then
    echo -e "${GREEN}✅ Platform compilation successful${NC}"
else
    echo -e "${RED}❌ Platform compilation failed${NC}"
    echo "   Fix compilation errors before continuing"
    exit 1
fi

# Step 6: Create monitoring script
echo ""
echo -e "${BLUE}Step 6: Creating Monitoring Tools${NC}"
echo "================================="

cat > scripts/gitlab-enforcement-status.sh << 'EOF'
#!/bin/bash
# GitLab Enforcement Status Monitor

source .envrc.local

echo "🚨 BRUTAL GITLAB ENFORCEMENT - STATUS REPORT"
echo "============================================="
echo ""

# Check configuration
echo "📋 Configuration:"
echo "   GITLAB_ENFORCEMENT_ENABLED: ${GITLAB_ENFORCEMENT_ENABLED:-not set}"
echo "   GITLAB_BRUTAL_MODE: ${GITLAB_BRUTAL_MODE:-not set}"
echo "   GITLAB_PROJECT_ID: ${GITLAB_PROJECT_ID:-not set}"
echo "   GITLAB_TOKEN: $([ -n "$GITLAB_TOKEN" ] && echo "configured" || echo "NOT SET")"
echo ""

# Check hook installation
echo "🔧 Hook Status:"
if [ -f .git/hooks/pre-commit ]; then
    echo "   Pre-commit hook: INSTALLED"
    echo "   Hook file: .git/hooks/pre-commit"
    echo "   Executable: $([ -x .git/hooks/pre-commit ] && echo "YES" || echo "NO")"
else
    echo "   Pre-commit hook: NOT INSTALLED"
fi
echo ""

# Check recent commits compliance
echo "📊 Recent Commits Compliance:"
RECENT_COMMITS=$(git log --oneline -10 --format="%h %s")
COMPLIANT=0
TOTAL=0

while IFS= read -r commit; do
    if echo "$commit" | grep -E "(#[0-9]+|PLAT-[0-9]+|[Ii]ssue #[0-9]+)" >/dev/null; then
        echo "   ✅ $commit"
        COMPLIANT=$((COMPLIANT + 1))
    else
        echo "   ❌ $commit"
    fi
    TOTAL=$((TOTAL + 1))
done <<< "$RECENT_COMMITS"

COMPLIANCE_RATE=$((COMPLIANT * 100 / TOTAL))
echo ""
echo "📈 Compliance Rate: $COMPLIANT/$TOTAL ($COMPLIANCE_RATE%)"

if [ $COMPLIANCE_RATE -lt 80 ]; then
    echo "   🚨 WARNING: Low compliance rate detected"
    echo "   Consider retroactive issue creation for orphaned commits"
fi

echo ""
echo "🔗 Quick Links:"
echo "   GitLab Project: https://gitlab.com/$GITLAB_PROJECT_ID"
echo "   Create Issue: https://gitlab.com/$GITLAB_PROJECT_ID/-/issues/new"
echo "   View Issues: https://gitlab.com/$GITLAB_PROJECT_ID/-/issues"
EOF

chmod +x scripts/gitlab-enforcement-status.sh
echo -e "${GREEN}✅ Monitoring script created: scripts/gitlab-enforcement-status.sh${NC}"

# Step 7: Final validation
echo ""
echo -e "${BLUE}Step 7: Final Validation${NC}"
echo "========================"

# Run status check
echo "📊 Running enforcement status check..."
if ./scripts/gitlab-enforcement-status.sh | head -20; then
    echo -e "${GREEN}✅ Status check completed${NC}"
fi

echo ""
echo -e "${GREEN}${BOLD}🎉 BRUTAL GITLAB ENFORCEMENT INSTALLATION COMPLETE!${NC}"
echo "================================================="
echo ""
echo -e "${YELLOW}⚠️  IMPORTANT: Enforcement is now ACTIVE${NC}"
echo ""
echo -e "${BLUE}📋 What happens now:${NC}"
echo "   ✅ ALL commits must reference GitLab issues"
echo "   ✅ Orphaned commits will auto-create emergency issues"
echo "   ✅ Commands will be intercepted for issue creation"
echo "   ✅ Operations without issues will be BLOCKED"
echo ""
echo -e "${BLUE}🛠️  Management Commands:${NC}"
echo "   ./scripts/gitlab-enforcement-status.sh  # Check status"
echo "   export GITLAB_BRUTAL_OVERRIDE=\"EMERGENCY_\$(date +%s)\"  # 1-hour emergency bypass"
echo "   git commit --amend  # Fix commit message with issue reference"
echo ""
echo -e "${BLUE}🔗 GitLab Project:${NC}"
echo "   https://gitlab.com/$GITLAB_PROJECT_ID"
echo ""
echo -e "${GREEN}Ready for BRUTAL enforcement! 🚨${NC}"