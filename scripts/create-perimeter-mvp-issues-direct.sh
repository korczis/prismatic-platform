#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# PRISMATIC PERIMETER MVP - GitLab Issues Creation Script using curl
# Creates all 15 issues for milestones 6240099, 6240100, 6240101, 6250432

set -Eeuo pipefail

# Source GitLab credentials
source ""/.env.gitlab

# Verify token is set
if [ -z "$GITLAB_TOKEN" ]; then
    echo "Error: GITLAB_TOKEN not set"
    exit 1
fi

export GITLAB_PROJECT_ID="korczis%2Fprismatic-platform"
API_URL="https://gitlab.com/api/v4/projects/$GITLAB_PROJECT_ID/issues"

echo "Creating 15 Prismatic Perimeter MVP Issues..."
echo "============================================"

# Counter for created issues
CREATED=0
ISSUES_CREATED=""

# Issue 1
echo "Creating Issue 1..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Repair broken unified risk calculation system",
    "description": "The RiskScore module has critical bugs causing inconsistent scoring. Fix calculation logic and ensure deterministic outputs for identical inputs.\n\n## Acceptance Criteria:\n- [ ] All risk score calculations return consistent results (100% reproducible)\n- [ ] Risk factors properly weighted and validated\n- [ ] Unit tests achieve 95% coverage on risk logic\n- [ ] Zero NaN or infinite values in outputs\n- [ ] Benchmarks show <50ms calculation time\n\n**Unblocks**: Unified risk score (currently BROKEN)\n\n**Required for MVP**: Core value proposition - customers need reliable risk metrics for decision making\n\n**Estimated Effort**: 12 hours\n**Priority**: P0 - Critical",
    "labels": "perimeter,mvp,audit-safe,milestone-6240099,P0",
    "milestone_id": 6240099
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Repair broken unified risk calculation system | 6240099"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 2
echo "Creating Issue 2..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Repair broken network discovery pipeline",
    "description": "Network scanning and asset discovery integration is failing silently. Restore functionality with proper error handling and validation.\n\n## Acceptance Criteria:\n- [ ] Subdomain enumeration returns valid results\n- [ ] Port scanning completes without timeouts\n- [ ] Asset correlation works correctly\n- [ ] Error states logged with actionable messages\n- [ ] Mock network data available for demos\n\n**Unblocks**: EASM Discovery (currently PARTIAL)\n\n**Required for MVP**: Primary feature - attack surface mapping is core customer need\n\n**Estimated Effort**: 10 hours\n**Priority**: P0 - Critical",
    "labels": "perimeter,mvp,audit-safe,milestone-6240099,P0",
    "milestone_id": 6240099
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Repair broken network discovery pipeline | 6240099"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 3
echo "Creating Issue 3..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Add TLS/DNS configuration assessment logic",
    "description": "Configuration checks exist but lack validation rules. Implement security standards validation for common misconfigurations.\n\n## Acceptance Criteria:\n- [ ] TLS cipher suite validation against industry standards\n- [ ] DNS configuration security checks (SPF, DMARC, DKIM)\n- [ ] Certificate validation and expiry warnings\n- [ ] Scoring rubric with clear pass/fail criteria\n- [ ] Static test data for consistent validation\n\n**Unblocks**: Config hygiene (currently PARTIAL)\n\n**Required for MVP**: Compliance officers need objective configuration assessments\n\n**Estimated Effort**: 8 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6240099,P1",
    "milestone_id": 6240099
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Add TLS/DNS configuration assessment logic | 6240099"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 4
echo "Creating Issue 4..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Repair passive CVE inference confidence scoring",
    "description": "CVE matching logic returns unreliable confidence scores. Implement proper confidence calculation based on evidence quality.\n\n## Acceptance Criteria:\n- [ ] Confidence scores between 0.0-1.0 with clear methodology\n- [ ] Evidence quality factors properly weighted\n- [ ] False positive rate documented and acceptable (<10%)\n- [ ] Mock CVE database for testing\n- [ ] Audit trail for all confidence decisions\n\n**Unblocks**: Passive CVE inference (currently PARTIAL)\n\n**Required for MVP**: Security teams need trustworthy vulnerability assessments\n\n**Estimated Effort**: 10 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6240099,P1",
    "milestone_id": 6240099
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Repair passive CVE inference confidence scoring | 6240099"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 5
echo "Creating Issue 5..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Build mock threat intelligence correlation engine",
    "description": "Create threat intelligence correlation using static/mock data sources to demonstrate capability without external dependencies.\n\n## Acceptance Criteria:\n- [ ] Mock threat intel database with 1000+ indicators\n- [ ] Correlation logic matches entities to known threats\n- [ ] Confidence scoring based on source reliability\n- [ ] JSON export of all correlations with provenance\n- [ ] Test coverage >80% for correlation logic\n\n**Unblocks**: Threat intel correlation (currently NOT STARTED)\n\n**Required for MVP**: Security analysts need threat context for risk decisions\n\n**Estimated Effort**: 12 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6240100,P1",
    "milestone_id": 6240100
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Build mock threat intelligence correlation engine | 6240100"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 6
echo "Creating Issue 6..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Implement breach exposure detection using static datasets",
    "description": "Build breach exposure assessment using historical breach data (static/anonymized) to show capability for identifying compromised credentials.\n\n## Acceptance Criteria:\n- [ ] Static breach database with sanitized test data\n- [ ] Email/domain exposure checking functionality\n- [ ] Risk scoring based on breach severity and recency\n- [ ] Evidence collection with source attribution\n- [ ] Export capability for audit purposes\n\n**Unblocks**: Breach exposure (currently NOT STARTED)\n\n**Required for MVP**: CISOs need visibility into credential compromise risk\n\n**Estimated Effort**: 10 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6240100,P1",
    "milestone_id": 6240100
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Implement breach exposure detection using static datasets | 6240100"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 7
echo "Creating Issue 7..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Create comprehensive evidence management system",
    "description": "Implement structured evidence storage with proper categorization, provenance tracking, and confidence metadata.\n\n## Acceptance Criteria:\n- [ ] Evidence schema supports multiple data types (technical, business, contextual)\n- [ ] Provenance tracking for all evidence with timestamps\n- [ ] Confidence metadata with calculation rationale\n- [ ] Chain of custody documentation\n- [ ] Query interface for evidence retrieval\n\n**Unblocks**: All evidence-based features\n\n**Required for MVP**: Auditors require complete evidence trail for compliance\n\n**Estimated Effort**: 8 hours\n**Priority**: P0 - Critical",
    "labels": "perimeter,mvp,audit-safe,milestone-6240100,P0",
    "milestone_id": 6240100
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Create comprehensive evidence management system | 6240100"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 8
echo "Creating Issue 8..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Create internal OSINT source coordination system",
    "description": "Build source management system using existing internal tools only, with proper rate limiting and error handling.\n\n## Acceptance Criteria:\n- [ ] Rate limiting prevents source overload\n- [ ] Error handling with graceful degradation\n- [ ] Source reliability scoring\n- [ ] Mock data injection for demos\n- [ ] Monitoring dashboard for source health\n\n**Unblocks**: Reliable OSINT data collection\n\n**Required for MVP**: Platform stability required for customer trust\n\n**Estimated Effort**: 6 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6240100,P1",
    "milestone_id": 6240100
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Create internal OSINT source coordination system | 6240100"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 9
echo "Creating Issue 9..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Implement NIS2/ZKB compliance requirement mapping",
    "description": "Build compliance framework that maps findings to specific regulatory requirements (NIS2, ZKB) with evidence correlation.\n\n## Acceptance Criteria:\n- [ ] NIS2 requirement database with 50+ control mappings\n- [ ] ZKB security standard mappings for financial sector\n- [ ] Gap analysis reports showing compliance status\n- [ ] Evidence linking to specific requirements\n- [ ] Export templates for audit purposes\n\n**Unblocks**: Compliance mapping (currently NOT STARTED)\n\n**Required for MVP**: Regulated customers (banks, infrastructure) need compliance validation\n\n**Estimated Effort**: 10 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6240101,P1",
    "milestone_id": 6240101
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Implement NIS2/ZKB compliance requirement mapping | 6240101"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 10
echo "Creating Issue 10..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Create actionable remediation guidance system",
    "description": "Implement remediation recommendation system using template-based approach with priority scoring and effort estimation.\n\n## Acceptance Criteria:\n- [ ] 100+ remediation templates for common findings\n- [ ] Priority scoring (Critical/High/Medium/Low) with business impact\n- [ ] Effort estimation (hours/days/weeks) for each recommendation\n- [ ] Template customization for organization-specific guidance\n- [ ] Progress tracking for remediation status\n\n**Unblocks**: Recommended remediation (currently NOT STARTED)\n\n**Required for MVP**: Security teams need actionable guidance, not just problems\n\n**Estimated Effort**: 8 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6240101,P1",
    "milestone_id": 6240101
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Create actionable remediation guidance system | 6240101"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 11
echo "Creating Issue 11..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Repair broken PDF report generation system",
    "description": "PDF generation is failing with security vulnerabilities. Implement secure report generation with proper templating and validation.\n\n## Acceptance Criteria:\n- [ ] PDF generation works without crashes or security issues\n- [ ] Professional report templates with branding options\n- [ ] Data sanitization prevents injection attacks\n- [ ] Export includes all evidence with proper formatting\n- [ ] Performance <30 seconds for typical report\n\n**Unblocks**: Audit artifact generation (currently BROKEN)\n\n**Required for MVP**: Customers need professional reports for stakeholders and auditors\n\n**Estimated Effort**: 8 hours\n**Priority**: P0 - Critical",
    "labels": "perimeter,mvp,audit-safe,milestone-6240101,P0",
    "milestone_id": 6240101
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Repair broken PDF report generation system | 6240101"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 12
echo "Creating Issue 12..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Create vendor/supplier risk assessment capability",
    "description": "Build vendor risk assessment using publicly available information and internal correlation to assess third-party risks.\n\n## Acceptance Criteria:\n- [ ] Vendor profile creation with multiple data sources\n- [ ] Risk scoring based on security posture and reputation\n- [ ] Supply chain risk indicators\n- [ ] Relationship mapping for vendor dependencies\n- [ ] Export capability for procurement teams\n\n**Unblocks**: Vendor risk (currently NOT STARTED)\n\n**Required for MVP**: Enterprise customers need third-party risk visibility\n\n**Estimated Effort**: 10 hours\n**Priority**: P2 - Medium",
    "labels": "perimeter,mvp,audit-safe,milestone-6240101,P2",
    "milestone_id": 6240101
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Create vendor/supplier risk assessment capability | 6240101"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 13
echo "Creating Issue 13..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Repair broken monitoring scheduler and alerting",
    "description": "Continuous monitoring scheduler is not functioning. Implement robust monitoring with proper state management and alerting.\n\n## Acceptance Criteria:\n- [ ] Monitoring schedules execute reliably\n- [ ] State change detection with diff reporting\n- [ ] Alerting system with configurable thresholds\n- [ ] Historical tracking of monitoring results\n- [ ] Dashboard showing monitoring status and trends\n\n**Unblocks**: Continuous monitoring (currently BROKEN)\n\n**Required for MVP**: Ongoing security posture monitoring is key differentiator\n\n**Estimated Effort**: 8 hours\n**Priority**: P0 - Critical",
    "labels": "perimeter,mvp,audit-safe,milestone-6250432,P0",
    "milestone_id": 6250432
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Repair broken monitoring scheduler and alerting | 6250432"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 14
echo "Creating Issue 14..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Create unified dashboard showing all MVP capabilities",
    "description": "Build comprehensive dashboard that demonstrates all MVP features working together in an integrated workflow.\n\n## Acceptance Criteria:\n- [ ] Single dashboard showing risk posture overview\n- [ ] Integration status for all OSINT sources\n- [ ] Evidence summary with confidence indicators\n- [ ] Compliance status dashboard with gap analysis\n- [ ] Export functionality for executive reporting\n\n**Unblocks**: Platform demonstration capability\n\n**Required for MVP**: Sales need unified demo environment showing complete platform\n\n**Estimated Effort**: 6 hours\n**Priority**: P1 - High",
    "labels": "perimeter,mvp,audit-safe,milestone-6250432,P1",
    "milestone_id": 6250432
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Create unified dashboard showing all MVP capabilities | 6250432"
else
    echo "❌ Failed. Response: $response"
fi

# Issue 15
echo "Creating Issue 15..."
response=$(curl -s -X POST "$API_URL" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    --data @- <<'EOF'
{
    "title": "Create comprehensive MVP readiness validation system",
    "description": "Build automated verification system that validates all MVP features are working correctly with test data.\n\n## Acceptance Criteria:\n- [ ] Automated test suite covering all MVP features (>90% coverage)\n- [ ] Health check endpoints for all major components\n- [ ] Performance benchmarks within acceptable ranges\n- [ ] Security scanning with zero critical vulnerabilities\n- [ ] Documentation completeness verification\n\n**Unblocks**: MVP readiness validation\n\n**Required for MVP**: Quality assurance required before customer deployment\n\n**Estimated Effort**: 4 hours\n**Priority**: P0 - Critical",
    "labels": "perimeter,mvp,audit-safe,milestone-6250432,P0",
    "milestone_id": 6250432
}
EOF
)

issue_id=$(echo "$response" | grep -o '"iid":[0-9]*' | cut -d':' -f2 | head -n1)
if [ -n "$issue_id" ]; then
    echo "✅ Created issue #$issue_id"
    CREATED=$((CREATED + 1))
    ISSUES_CREATED="$ISSUES_CREATED\n$issue_id | Create comprehensive MVP readiness validation system | 6250432"
else
    echo "❌ Failed. Response: $response"
fi

echo ""
echo "============================================"
echo "✅ Created $CREATED out of 15 MVP issues"
echo "============================================"
echo ""
echo "Issue ID | Issue Title | Milestone ID"
echo "---------|-------------|-------------"
echo -e "$ISSUES_CREATED"