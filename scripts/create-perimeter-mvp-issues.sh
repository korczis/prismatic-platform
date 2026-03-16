#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# PRISMATIC PERIMETER MVP - GitLab Issues Creation Script
# Creates all 15 issues for milestones 6240099, 6240100, 6240101, 6250432

set -Eeuo pipefail

# Source GitLab credentials
source ""/.env.gitlab

# Verify token is set
if [ -z "$GITLAB_TOKEN" ]; then
    echo "Error: GITLAB_TOKEN not set"
    exit 1
fi

export GITLAB_PROJECT_ID="korczis/prismatic-platform"

echo "Creating 15 Prismatic Perimeter MVP Issues..."
echo "============================================"

# MILESTONE 6240099 - Foundation Architecture

# Issue 1
mix gitlab.issues create \
  --title "Repair broken unified risk calculation system" \
  --description "The RiskScore module has critical bugs causing inconsistent scoring. Fix calculation logic and ensure deterministic outputs for identical inputs.

## Acceptance Criteria:
- [ ] All risk score calculations return consistent results (100% reproducible)
- [ ] Risk factors properly weighted and validated
- [ ] Unit tests achieve 95% coverage on risk logic
- [ ] Zero NaN or infinite values in outputs
- [ ] Benchmarks show <50ms calculation time

**Unblocks**: Unified risk score (currently BROKEN)

**Required for MVP**: Core value proposition - customers need reliable risk metrics for decision making

**Estimated Effort**: 12 hours
**Priority**: P0 - Critical" \
  --labels "perimeter,mvp,audit-safe,milestone-6240099,P0" \
  --milestone_id 6240099

# Issue 2
mix gitlab.issues create \
  --title "Repair broken network discovery pipeline" \
  --description "Network scanning and asset discovery integration is failing silently. Restore functionality with proper error handling and validation.

## Acceptance Criteria:
- [ ] Subdomain enumeration returns valid results
- [ ] Port scanning completes without timeouts
- [ ] Asset correlation works correctly
- [ ] Error states logged with actionable messages
- [ ] Mock network data available for demos

**Unblocks**: EASM Discovery (currently PARTIAL)

**Required for MVP**: Primary feature - attack surface mapping is core customer need

**Estimated Effort**: 10 hours
**Priority**: P0 - Critical" \
  --labels "perimeter,mvp,audit-safe,milestone-6240099,P0" \
  --milestone_id 6240099

# Issue 3
mix gitlab.issues create \
  --title "Add TLS/DNS configuration assessment logic" \
  --description "Configuration checks exist but lack validation rules. Implement security standards validation for common misconfigurations.

## Acceptance Criteria:
- [ ] TLS cipher suite validation against industry standards
- [ ] DNS configuration security checks (SPF, DMARC, DKIM)
- [ ] Certificate validation and expiry warnings
- [ ] Scoring rubric with clear pass/fail criteria
- [ ] Static test data for consistent validation

**Unblocks**: Config hygiene (currently PARTIAL)

**Required for MVP**: Compliance officers need objective configuration assessments

**Estimated Effort**: 8 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6240099,P1" \
  --milestone_id 6240099

# Issue 4
mix gitlab.issues create \
  --title "Repair passive CVE inference confidence scoring" \
  --description "CVE matching logic returns unreliable confidence scores. Implement proper confidence calculation based on evidence quality.

## Acceptance Criteria:
- [ ] Confidence scores between 0.0-1.0 with clear methodology
- [ ] Evidence quality factors properly weighted
- [ ] False positive rate documented and acceptable (<10%)
- [ ] Mock CVE database for testing
- [ ] Audit trail for all confidence decisions

**Unblocks**: Passive CVE inference (currently PARTIAL)

**Required for MVP**: Security teams need trustworthy vulnerability assessments

**Estimated Effort**: 10 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6240099,P1" \
  --milestone_id 6240099

# MILESTONE 6240100 - OSINT / Evidence Integration

# Issue 5
mix gitlab.issues create \
  --title "Build mock threat intelligence correlation engine" \
  --description "Create threat intelligence correlation using static/mock data sources to demonstrate capability without external dependencies.

## Acceptance Criteria:
- [ ] Mock threat intel database with 1000+ indicators
- [ ] Correlation logic matches entities to known threats
- [ ] Confidence scoring based on source reliability
- [ ] JSON export of all correlations with provenance
- [ ] Test coverage >80% for correlation logic

**Unblocks**: Threat intel correlation (currently NOT STARTED)

**Required for MVP**: Security analysts need threat context for risk decisions

**Estimated Effort**: 12 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6240100,P1" \
  --milestone_id 6240100

# Issue 6
mix gitlab.issues create \
  --title "Implement breach exposure detection using static datasets" \
  --description "Build breach exposure assessment using historical breach data (static/anonymized) to show capability for identifying compromised credentials.

## Acceptance Criteria:
- [ ] Static breach database with sanitized test data
- [ ] Email/domain exposure checking functionality
- [ ] Risk scoring based on breach severity and recency
- [ ] Evidence collection with source attribution
- [ ] Export capability for audit purposes

**Unblocks**: Breach exposure (currently NOT STARTED)

**Required for MVP**: CISOs need visibility into credential compromise risk

**Estimated Effort**: 10 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6240100,P1" \
  --milestone_id 6240100

# Issue 7
mix gitlab.issues create \
  --title "Create comprehensive evidence management system" \
  --description "Implement structured evidence storage with proper categorization, provenance tracking, and confidence metadata.

## Acceptance Criteria:
- [ ] Evidence schema supports multiple data types (technical, business, contextual)
- [ ] Provenance tracking for all evidence with timestamps
- [ ] Confidence metadata with calculation rationale
- [ ] Chain of custody documentation
- [ ] Query interface for evidence retrieval

**Unblocks**: All evidence-based features

**Required for MVP**: Auditors require complete evidence trail for compliance

**Estimated Effort**: 8 hours
**Priority**: P0 - Critical" \
  --labels "perimeter,mvp,audit-safe,milestone-6240100,P0" \
  --milestone_id 6240100

# Issue 8
mix gitlab.issues create \
  --title "Create internal OSINT source coordination system" \
  --description "Build source management system using existing internal tools only, with proper rate limiting and error handling.

## Acceptance Criteria:
- [ ] Rate limiting prevents source overload
- [ ] Error handling with graceful degradation
- [ ] Source reliability scoring
- [ ] Mock data injection for demos
- [ ] Monitoring dashboard for source health

**Unblocks**: Reliable OSINT data collection

**Required for MVP**: Platform stability required for customer trust

**Estimated Effort**: 6 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6240100,P1" \
  --milestone_id 6240100

# MILESTONE 6240101 - Core Features

# Issue 9
mix gitlab.issues create \
  --title "Implement NIS2/ZKB compliance requirement mapping" \
  --description "Build compliance framework that maps findings to specific regulatory requirements (NIS2, ZKB) with evidence correlation.

## Acceptance Criteria:
- [ ] NIS2 requirement database with 50+ control mappings
- [ ] ZKB security standard mappings for financial sector
- [ ] Gap analysis reports showing compliance status
- [ ] Evidence linking to specific requirements
- [ ] Export templates for audit purposes

**Unblocks**: Compliance mapping (currently NOT STARTED)

**Required for MVP**: Regulated customers (banks, infrastructure) need compliance validation

**Estimated Effort**: 10 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6240101,P1" \
  --milestone_id 6240101

# Issue 10
mix gitlab.issues create \
  --title "Create actionable remediation guidance system" \
  --description "Implement remediation recommendation system using template-based approach with priority scoring and effort estimation.

## Acceptance Criteria:
- [ ] 100+ remediation templates for common findings
- [ ] Priority scoring (Critical/High/Medium/Low) with business impact
- [ ] Effort estimation (hours/days/weeks) for each recommendation
- [ ] Template customization for organization-specific guidance
- [ ] Progress tracking for remediation status

**Unblocks**: Recommended remediation (currently NOT STARTED)

**Required for MVP**: Security teams need actionable guidance, not just problems

**Estimated Effort**: 8 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6240101,P1" \
  --milestone_id 6240101

# Issue 11
mix gitlab.issues create \
  --title "Repair broken PDF report generation system" \
  --description "PDF generation is failing with security vulnerabilities. Implement secure report generation with proper templating and validation.

## Acceptance Criteria:
- [ ] PDF generation works without crashes or security issues
- [ ] Professional report templates with branding options
- [ ] Data sanitization prevents injection attacks
- [ ] Export includes all evidence with proper formatting
- [ ] Performance <30 seconds for typical report

**Unblocks**: Audit artifact generation (currently BROKEN)

**Required for MVP**: Customers need professional reports for stakeholders and auditors

**Estimated Effort**: 8 hours
**Priority**: P0 - Critical" \
  --labels "perimeter,mvp,audit-safe,milestone-6240101,P0" \
  --milestone_id 6240101

# Issue 12
mix gitlab.issues create \
  --title "Create vendor/supplier risk assessment capability" \
  --description "Build vendor risk assessment using publicly available information and internal correlation to assess third-party risks.

## Acceptance Criteria:
- [ ] Vendor profile creation with multiple data sources
- [ ] Risk scoring based on security posture and reputation
- [ ] Supply chain risk indicators
- [ ] Relationship mapping for vendor dependencies
- [ ] Export capability for procurement teams

**Unblocks**: Vendor risk (currently NOT STARTED)

**Required for MVP**: Enterprise customers need third-party risk visibility

**Estimated Effort**: 10 hours
**Priority**: P2 - Medium" \
  --labels "perimeter,mvp,audit-safe,milestone-6240101,P2" \
  --milestone_id 6240101

# MILESTONE 6250432 - MVP Completion & Audit Readiness

# Issue 13
mix gitlab.issues create \
  --title "Repair broken monitoring scheduler and alerting" \
  --description "Continuous monitoring scheduler is not functioning. Implement robust monitoring with proper state management and alerting.

## Acceptance Criteria:
- [ ] Monitoring schedules execute reliably
- [ ] State change detection with diff reporting
- [ ] Alerting system with configurable thresholds
- [ ] Historical tracking of monitoring results
- [ ] Dashboard showing monitoring status and trends

**Unblocks**: Continuous monitoring (currently BROKEN)

**Required for MVP**: Ongoing security posture monitoring is key differentiator

**Estimated Effort**: 8 hours
**Priority**: P0 - Critical" \
  --labels "perimeter,mvp,audit-safe,milestone-6250432,P0" \
  --milestone_id 6250432

# Issue 14
mix gitlab.issues create \
  --title "Create unified dashboard showing all MVP capabilities" \
  --description "Build comprehensive dashboard that demonstrates all MVP features working together in an integrated workflow.

## Acceptance Criteria:
- [ ] Single dashboard showing risk posture overview
- [ ] Integration status for all OSINT sources
- [ ] Evidence summary with confidence indicators
- [ ] Compliance status dashboard with gap analysis
- [ ] Export functionality for executive reporting

**Unblocks**: Platform demonstration capability

**Required for MVP**: Sales need unified demo environment showing complete platform

**Estimated Effort**: 6 hours
**Priority**: P1 - High" \
  --labels "perimeter,mvp,audit-safe,milestone-6250432,P1" \
  --milestone_id 6250432

# Issue 15
mix gitlab.issues create \
  --title "Create comprehensive MVP readiness validation system" \
  --description "Build automated verification system that validates all MVP features are working correctly with test data.

## Acceptance Criteria:
- [ ] Automated test suite covering all MVP features (>90% coverage)
- [ ] Health check endpoints for all major components
- [ ] Performance benchmarks within acceptable ranges
- [ ] Security scanning with zero critical vulnerabilities
- [ ] Documentation completeness verification

**Unblocks**: MVP readiness validation

**Required for MVP**: Quality assurance required before customer deployment

**Estimated Effort**: 4 hours
**Priority**: P0 - Critical" \
  --labels "perimeter,mvp,audit-safe,milestone-6250432,P0" \
  --milestone_id 6250432

echo ""
echo "============================================"
echo "✅ All 15 MVP issues created successfully!"
echo "============================================"

# List the created issues
echo ""
echo "Verifying created issues:"
mix gitlab.issues list --labels "perimeter,mvp" --per_page 15