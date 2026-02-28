# PRISMATIC PERIMETER MVP - COMPLETE ISSUE PLAN

**Document Version**: 1.0.0
**Date**: 2026-01-25
**Status**: READY FOR EXECUTION
**Authority**: Strategic Command + Tactical Command

---

## EXECUTIVE SUMMARY

This document provides a complete, exhaustive issue plan for completing the Prismatic Perimeter MVP, strictly scoped to milestones 6240099, 6240100, 6240101, and 6250432.

**Total Issues**: 15 issues across 4 milestones
**Estimated Effort**: 90 hours of focused development
**MVP Readiness**: YES - sellable after completion

### Strategic Constraints

✅ **NO new features** - only fix/complete existing gaps
✅ **NO external integrations** - mock/stub data only
✅ **MVP READINESS goal** - not feature completeness
✅ **Audit-safe language** - visibility, evidence, mapping
✅ **Follow PERIMETER_MVP.md boundaries** strictly

---

## MILESTONE 6240099 — FOUNDATION ARCHITECTURE

### Issue 1: Fix Core Risk Scoring Engine

**Title**: Repair broken unified risk calculation system

**Description**: The RiskScore module has critical bugs causing inconsistent scoring. Fix calculation logic and ensure deterministic outputs for identical inputs.

**Acceptance Criteria**:
- [ ] All risk score calculations return consistent results (100% reproducible)
- [ ] Risk factors properly weighted and validated
- [ ] Unit tests achieve 95% coverage on risk logic
- [ ] Zero NaN or infinite values in outputs
- [ ] Benchmarks show <50ms calculation time

**Unblocks**: Unified risk score (currently BROKEN)

**Required for MVP**: Core value proposition - customers need reliable risk metrics for decision making

**Estimated Effort**: 12 hours
**Priority**: P0 - Critical

---

### Issue 2: Fix EASM Discovery Integration

**Title**: Repair broken network discovery pipeline

**Description**: Network scanning and asset discovery integration is failing silently. Restore functionality with proper error handling and validation.

**Acceptance Criteria**:
- [ ] Subdomain enumeration returns valid results
- [ ] Port scanning completes without timeouts
- [ ] Asset correlation works correctly
- [ ] Error states logged with actionable messages
- [ ] Mock network data available for demos

**Unblocks**: EASM Discovery (currently PARTIAL)

**Required for MVP**: Primary feature - attack surface mapping is core customer need

**Estimated Effort**: 10 hours
**Priority**: P0 - Critical

---

### Issue 3: Implement Configuration Hygiene Validation

**Title**: Add TLS/DNS configuration assessment logic

**Description**: Configuration checks exist but lack validation rules. Implement security standards validation for common misconfigurations.

**Acceptance Criteria**:
- [ ] TLS cipher suite validation against industry standards
- [ ] DNS configuration security checks (SPF, DMARC, DKIM)
- [ ] Certificate validation and expiry warnings
- [ ] Scoring rubric with clear pass/fail criteria
- [ ] Static test data for consistent validation

**Unblocks**: Config hygiene (currently PARTIAL)

**Required for MVP**: Compliance officers need objective configuration assessments

**Estimated Effort**: 8 hours
**Priority**: P1 - High

---

### Issue 4: Fix CVE Confidence Calculation

**Title**: Repair passive CVE inference confidence scoring

**Description**: CVE matching logic returns unreliable confidence scores. Implement proper confidence calculation based on evidence quality.

**Acceptance Criteria**:
- [ ] Confidence scores between 0.0-1.0 with clear methodology
- [ ] Evidence quality factors properly weighted
- [ ] False positive rate documented and acceptable (<10%)
- [ ] Mock CVE database for testing
- [ ] Audit trail for all confidence decisions

**Unblocks**: Passive CVE inference (currently PARTIAL)

**Required for MVP**: Security teams need trustworthy vulnerability assessments

**Estimated Effort**: 10 hours
**Priority**: P1 - High

---

## MILESTONE 6240100 — OSINT / EVIDENCE INTEGRATION

### Issue 5: Implement Static Threat Intelligence Correlation

**Title**: Build mock threat intelligence correlation engine

**Description**: Create threat intelligence correlation using static/mock data sources to demonstrate capability without external dependencies.

**Acceptance Criteria**:
- [ ] Mock threat intel database with 1000+ indicators
- [ ] Correlation logic matches entities to known threats
- [ ] Confidence scoring based on source reliability
- [ ] JSON export of all correlations with provenance
- [ ] Test coverage >80% for correlation logic

**Unblocks**: Threat intel correlation (currently NOT STARTED)

**Required for MVP**: Security analysts need threat context for risk decisions

**Estimated Effort**: 12 hours
**Priority**: P1 - High

---

### Issue 6: Create Breach Exposure Assessment Module

**Title**: Implement breach exposure detection using static datasets

**Description**: Build breach exposure assessment using historical breach data (static/anonymized) to show capability for identifying compromised credentials.

**Acceptance Criteria**:
- [ ] Static breach database with sanitized test data
- [ ] Email/domain exposure checking functionality
- [ ] Risk scoring based on breach severity and recency
- [ ] Evidence collection with source attribution
- [ ] Export capability for audit purposes

**Unblocks**: Breach exposure (currently NOT STARTED)

**Required for MVP**: CISOs need visibility into credential compromise risk

**Estimated Effort**: 10 hours
**Priority**: P1 - High

---

### Issue 7: Build Evidence Schema and Storage

**Title**: Create comprehensive evidence management system

**Description**: Implement structured evidence storage with proper categorization, provenance tracking, and confidence metadata.

**Acceptance Criteria**:
- [ ] Evidence schema supports multiple data types (technical, business, contextual)
- [ ] Provenance tracking for all evidence with timestamps
- [ ] Confidence metadata with calculation rationale
- [ ] Chain of custody documentation
- [ ] Query interface for evidence retrieval

**Unblocks**: All evidence-based features

**Required for MVP**: Auditors require complete evidence trail for compliance

**Estimated Effort**: 8 hours
**Priority**: P0 - Critical

---

### Issue 8: Implement OSINT Source Management

**Title**: Create internal OSINT source coordination system

**Description**: Build source management system using existing internal tools only, with proper rate limiting and error handling.

**Acceptance Criteria**:
- [ ] Rate limiting prevents source overload
- [ ] Error handling with graceful degradation
- [ ] Source reliability scoring
- [ ] Mock data injection for demos
- [ ] Monitoring dashboard for source health

**Unblocks**: Reliable OSINT data collection

**Required for MVP**: Platform stability required for customer trust

**Estimated Effort**: 6 hours
**Priority**: P1 - High

---

## MILESTONE 6240101 — CORE FEATURES

### Issue 9: Create Compliance Mapping Framework

**Title**: Implement NIS2/ZKB compliance requirement mapping

**Description**: Build compliance framework that maps findings to specific regulatory requirements (NIS2, ZKB) with evidence correlation.

**Acceptance Criteria**:
- [ ] NIS2 requirement database with 50+ control mappings
- [ ] ZKB security standard mappings for financial sector
- [ ] Gap analysis reports showing compliance status
- [ ] Evidence linking to specific requirements
- [ ] Export templates for audit purposes

**Unblocks**: Compliance mapping (currently NOT STARTED)

**Required for MVP**: Regulated customers (banks, infrastructure) need compliance validation

**Estimated Effort**: 10 hours
**Priority**: P1 - High

---

### Issue 10: Build Remediation Recommendation Engine

**Title**: Create actionable remediation guidance system

**Description**: Implement remediation recommendation system using template-based approach with priority scoring and effort estimation.

**Acceptance Criteria**:
- [ ] 100+ remediation templates for common findings
- [ ] Priority scoring (Critical/High/Medium/Low) with business impact
- [ ] Effort estimation (hours/days/weeks) for each recommendation
- [ ] Template customization for organization-specific guidance
- [ ] Progress tracking for remediation status

**Unblocks**: Recommended remediation (currently NOT STARTED)

**Required for MVP**: Security teams need actionable guidance, not just problems

**Estimated Effort**: 8 hours
**Priority**: P1 - High

---

### Issue 11: Fix Audit Artifact Generation

**Title**: Repair broken PDF report generation system

**Description**: PDF generation is failing with security vulnerabilities. Implement secure report generation with proper templating and validation.

**Acceptance Criteria**:
- [ ] PDF generation works without crashes or security issues
- [ ] Professional report templates with branding options
- [ ] Data sanitization prevents injection attacks
- [ ] Export includes all evidence with proper formatting
- [ ] Performance <30 seconds for typical report

**Unblocks**: Audit artifact generation (currently BROKEN)

**Required for MVP**: Customers need professional reports for stakeholders and auditors

**Estimated Effort**: 8 hours
**Priority**: P0 - Critical

---

### Issue 12: Implement Vendor Risk Assessment

**Title**: Create vendor/supplier risk assessment capability

**Description**: Build vendor risk assessment using publicly available information and internal correlation to assess third-party risks.

**Acceptance Criteria**:
- [ ] Vendor profile creation with multiple data sources
- [ ] Risk scoring based on security posture and reputation
- [ ] Supply chain risk indicators
- [ ] Relationship mapping for vendor dependencies
- [ ] Export capability for procurement teams

**Unblocks**: Vendor risk (currently NOT STARTED)

**Required for MVP**: Enterprise customers need third-party risk visibility

**Estimated Effort**: 10 hours
**Priority**: P2 - Medium

---

## MILESTONE 6250432 — MVP COMPLETION & AUDIT READINESS

### Issue 13: Fix Continuous Monitoring System

**Title**: Repair broken monitoring scheduler and alerting

**Description**: Continuous monitoring scheduler is not functioning. Implement robust monitoring with proper state management and alerting.

**Acceptance Criteria**:
- [ ] Monitoring schedules execute reliably
- [ ] State change detection with diff reporting
- [ ] Alerting system with configurable thresholds
- [ ] Historical tracking of monitoring results
- [ ] Dashboard showing monitoring status and trends

**Unblocks**: Continuous monitoring (currently BROKEN)

**Required for MVP**: Ongoing security posture monitoring is key differentiator

**Estimated Effort**: 8 hours
**Priority**: P0 - Critical

---

### Issue 14: Build MVP Integration Dashboard

**Title**: Create unified dashboard showing all MVP capabilities

**Description**: Build comprehensive dashboard that demonstrates all MVP features working together in an integrated workflow.

**Acceptance Criteria**:
- [ ] Single dashboard showing risk posture overview
- [ ] Integration status for all OSINT sources
- [ ] Evidence summary with confidence indicators
- [ ] Compliance status dashboard with gap analysis
- [ ] Export functionality for executive reporting

**Unblocks**: Platform demonstration capability

**Required for MVP**: Sales need unified demo environment showing complete platform

**Estimated Effort**: 6 hours
**Priority**: P1 - High

---

### Issue 15: Implement MVP Verification Checklist

**Title**: Create comprehensive MVP readiness validation system

**Description**: Build automated verification system that validates all MVP features are working correctly with test data.

**Acceptance Criteria**:
- [ ] Automated test suite covering all MVP features (>90% coverage)
- [ ] Health check endpoints for all major components
- [ ] Performance benchmarks within acceptable ranges
- [ ] Security scanning with zero critical vulnerabilities
- [ ] Documentation completeness verification

**Unblocks**: MVP readiness validation

**Required for MVP**: Quality assurance required before customer deployment

**Estimated Effort**: 4 hours
**Priority**: P0 - Critical

---

## IMPLEMENTATION TIMELINE

### Week 1 (40 hours): Foundation + Critical Fixes
- Issue 1: Risk Scoring Engine (12h)
- Issue 2: EASM Discovery (10h)
- Issue 7: Evidence Schema (8h)
- Issue 11: Audit Artifacts (8h)
- Issue 13: Monitoring System (8h)

### Week 2 (35 hours): Feature Completion
- Issue 3: Config Hygiene (8h)
- Issue 4: CVE Confidence (10h)
- Issue 5: Threat Intel (12h)
- Issue 6: Breach Exposure (10h)
- Issue 9: Compliance Mapping (10h)

### Week 3 (15 hours): Integration + Polish
- Issue 8: OSINT Management (6h)
- Issue 10: Remediation Engine (8h)
- Issue 12: Vendor Risk (10h)
- Issue 14: MVP Dashboard (6h)
- Issue 15: Verification (4h)

**Total Estimated Effort**: 90 hours

---

## FINAL SUMMARY

### Is MVP sellable after these issues?

**YES** - The platform provides a complete External Attack Surface Management (EASM) and security assessment solution.

### What exact claims are safe to make?

1. **"Complete Attack Surface Visibility"**
   Automated discovery and cataloging of internet-facing assets

2. **"Evidence-Based Risk Assessment"**
   Deterministic risk scoring with full audit trail and provenance

3. **"Regulatory Compliance Mapping"**
   Direct mapping to NIS2 and ZKB requirements with gap analysis

4. **"Actionable Security Recommendations"**
   Prioritized remediation guidance with effort estimation

5. **"Professional Audit Documentation"**
   Compliance-ready PDF reports with evidence correlation

6. **"Continuous Security Monitoring"**
   Automated monitoring with change detection and alerting

7. **"Third-Party Risk Assessment"**
   Vendor security posture evaluation and supply chain visibility

### What is explicitly deferred until post-MVP?

1. **Real External API Integrations**
   Live threat intelligence feeds, commercial vulnerability databases

2. **Advanced Machine Learning**
   Behavioral analytics, anomaly detection, predictive modeling

3. **Active Security Testing**
   Penetration testing, exploitation validation, vulnerability scanning

4. **Advanced Threat Hunting**
   Dark web monitoring, advanced persistent threat correlation

5. **Automated Remediation**
   Auto-patching, configuration fixes, infrastructure changes

6. **Multi-Language Support**
   Currently English-only for MVP

7. **Mobile Applications**
   Web dashboard only for MVP

8. **Advanced Integration Platform**
   Complex workflow automation, SIEM integration, SOAR connectivity

---

## STRATEGIC POSITIONING

This MVP enables immediate sales to enterprise customers needing EASM capabilities, particularly those in regulated industries requiring compliance validation.

**Key Differentiators**:
- Evidence-based methodology with full audit trail
- Compliance-ready documentation (NIS2/ZKB)
- Internal OSINT without external dependencies
- Vendor risk assessment capabilities
- Continuous monitoring with change detection

**Target Customers**:
- Financial institutions (banks, insurance)
- Critical infrastructure operators
- Regulated enterprises (NIS2 compliance required)
- Enterprises with vendor risk management needs

---

## QUALITY ASSURANCE

Every issue in this plan:
- ✅ Can be completed in isolation
- ✅ Has objective acceptance criteria
- ✅ Produces testable artifacts
- ✅ Uses audit-safe language
- ✅ Maps directly to identified gaps

**Audit Readiness**: All issues designed for review by security auditors, compliance officers, and investors.

---

**Document Authority**: Strategic Command | Tactical Command
**Classification**: MVP DELIVERY PLAN
**Distribution**: Platform Architecture, Product Management, Engineering
**Next Review**: After Week 1 completion

---

*"In MVP delivery, precision is paramount. Every issue is scoped for audit defensibility and customer value."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
