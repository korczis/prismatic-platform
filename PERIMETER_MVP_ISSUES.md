# PRISMATIC PERIMETER MVP COMPLETION ISSUE PLAN

**Generated**: 2026-01-26
**Strategic Authority**: Strategic Command
**Scope**: GitLab Milestones 6240099, 6240100, 6240101, 6250432
**Goal**: MVP Readiness for Audit & Investment

## EXECUTIVE SUMMARY

**Current State**: Codebase structure exists but critical gaps prevent MVP readiness
**Target State**: Auditable, sellable MVP with evidence-based security visibility
**Constraints**: NO new features, mock data only, fix/complete existing gaps

## MILESTONE 6240099: FOUNDATION ARCHITECTURE

### Issue #1: Fix EASM Discovery Integration
**Title**: Fix broken EASM discovery - connect monitor to mock scanner
**Priority**: P0 - CRITICAL
**Effort**: 4 hours

**Current Gap**: Attack surface monitor exists but returns empty results, no connection to discovery engine

**Acceptance Criteria**:
- [ ] Monitor.discover/2 returns mock but realistic attack surface data
- [ ] Surface includes: domains, IPs, ports, services, certificates
- [ ] Data format matches industry standard (Shodan/Censys-like)
- [ ] Test coverage > 80% for discovery flow

**Implementation**:
```elixir
# apps/prismatic_perimeter/lib/prismatic_perimeter/attack_surface/monitor.ex
defp perform_discovery(domain, opts) do
  # Replace empty discovery with mock scanner
  MockScanner.scan_domain(domain, opts)
end
```

### Issue #2: Implement Config Hygiene Validation
**Title**: Add TLS/DNS configuration validation to discovery results
**Priority**: P0 - CRITICAL
**Effort**: 3 hours

**Current Gap**: No validation of discovered TLS/DNS configurations

**Acceptance Criteria**:
- [ ] TLS validation: protocol versions, cipher suites, certificate validity
- [ ] DNS validation: SPF, DKIM, DMARC, DNSSEC status
- [ ] Return structured hygiene report with specific issues
- [ ] Include compliance mappings (NIS2 Art. 21)

**Deliverable**: Hygiene report structure in discovery results

### Issue #3: Fix Evidence Chain Storage
**Title**: Connect evidence manager to all discovery/assessment operations
**Priority**: P0 - CRITICAL
**Effort**: 2 hours

**Current Gap**: Evidence manager exists but not connected to operations

**Acceptance Criteria**:
- [ ] Every discovery creates evidence record
- [ ] Every assessment links to evidence chain
- [ ] Evidence includes: source, timestamp, confidence, raw data
- [ ] Evidence retrieval by ID works

---

## MILESTONE 6240100: OSINT/EVIDENCE INTEGRATION (INTERNAL)

### Issue #4: Fix Passive CVE Inference Confidence
**Title**: Repair broken CVE confidence scoring in inference engine
**Priority**: P0 - CRITICAL
**Effort**: 3 hours

**Current Gap**: CVE inference exists but confidence calculation broken

**Acceptance Criteria**:
- [ ] Fix confidence calculation in CVE.Inference module
- [ ] Confidence based on: version certainty, patch evidence, temporal factors
- [ ] Return structured CVE findings with confidence scores
- [ ] Mock realistic CVE data (top 100 CVEs)

**Implementation Focus**:
```elixir
# apps/prismatic_perimeter/lib/prismatic_perimeter/cve/inference.ex
defp calculate_confidence(evidence) do
  # Fix broken confidence logic
end
```

### Issue #5: Implement Threat Intel Correlation
**Title**: Connect threat intelligence aggregator to mock feeds
**Priority**: P0 - CRITICAL
**Effort**: 4 hours

**Current Gap**: TI aggregator exists but returns empty correlations

**Acceptance Criteria**:
- [ ] Mock 3 TI feeds: IP reputation, domain threats, IOCs
- [ ] Correlation returns matches with confidence scores
- [ ] Time-aware correlation (fresh vs stale intel)
- [ ] Evidence chain includes TI source attribution

### Issue #6: Implement Breach Exposure Detection
**Title**: Complete breach detector with mock breach databases
**Priority**: P0 - CRITICAL
**Effort**: 4 hours

**Current Gap**: Breach detector structure exists, no actual detection

**Acceptance Criteria**:
- [ ] Mock breach database with 10 major breaches
- [ ] Domain-based breach lookup (GDPR compliant)
- [ ] Return breach summary: count, dates, data types
- [ ] Risk assessment based on breach recency/severity

---

## MILESTONE 6240101: CORE FEATURES

### Issue #7: Fix Unified Risk Score Calculation
**Title**: Repair broken risk scorer - implement weighted evidence aggregation
**Priority**: P0 - CRITICAL
**Effort**: 5 hours

**Current Gap**: UnifiedScorer exists but scoring logic broken

**Acceptance Criteria**:
- [ ] Fix weighted scoring across 7 risk factors
- [ ] Each factor: 0-10 score with evidence justification
- [ ] Overall score: 0-100 with A-F grade mapping
- [ ] Trend calculation based on historical scores
- [ ] Test with 5 diverse mock scenarios

**Risk Factors** (from code):
- Network Security (20%)
- Application Security (20%)
- Patching Cadence (15%)
- DNS/Email Security (10%)
- Threat Intel (15%)
- Compliance (10%)
- Cloud Security (10%)

### Issue #8: Implement Remediation Recommendations
**Title**: Complete remediation recommender with evidence-based guidance
**Priority**: P0 - CRITICAL
**Effort**: 4 hours

**Current Gap**: Recommender template exists, no recommendation generation

**Acceptance Criteria**:
- [ ] Generate 3-5 prioritized recommendations per assessment
- [ ] Each recommendation: title, description, effort, priority
- [ ] Link recommendations to evidence/findings
- [ ] Include compliance references (NIS2, ZKB)
- [ ] Deterministic (same findings = same recommendations)

### Issue #9: Complete Compliance Mapping
**Title**: Implement NIS2/ZKB compliance assessment with control mapping
**Priority**: P1 - HIGH
**Effort**: 6 hours

**Current Gap**: Assessor exists but no actual framework mapping

**Acceptance Criteria**:
- [ ] Map attack surface findings to NIS2 articles
- [ ] Map to ZKB 264/2025 sections
- [ ] Calculate compliance score per framework
- [ ] Generate specific compliance gaps
- [ ] Produce audit-ready compliance matrix

**Key Controls**:
- NIS2 Art. 21: Risk Management, Incident Handling, Business Continuity
- ZKB §8-11: Asset Management, Risk Management, Supply Chain
- ZKB §16-17: Vulnerability Management, NUKIB Compliance

---

## MILESTONE 6250432: MVP COMPLETION & AUDIT READINESS

### Issue #10: Fix PDF Audit Artifact Generation
**Title**: Repair PDF generator - remove security vulnerabilities, produce real PDFs
**Priority**: P0 - CRITICAL
**Effort**: 6 hours

**Current Gap**: PDF generator has critical security issues, returns HTML not PDF

**Security Fixes Required**:
- [ ] Fix template injection vulnerability (L269)
- [ ] Enable Chrome sandbox (L421)
- [ ] Implement HTML escaping
- [ ] Replace mock cryptography with placeholder signatures

**Acceptance Criteria**:
- [ ] Generate actual PDF files (not HTML)
- [ ] Include: executive summary, risk scorecard, evidence, recommendations
- [ ] Timestamp and "signature" block (mock is OK)
- [ ] No security vulnerabilities in scan

### Issue #11: Fix Continuous Monitoring Scheduler
**Title**: Repair monitoring scheduler - implement working periodic scans
**Priority**: P0 - CRITICAL
**Effort**: 4 hours

**Current Gap**: Monitoring claims continuous but doesn't actually schedule

**Acceptance Criteria**:
- [ ] Implement GenServer periodic scheduling
- [ ] Support: hourly, daily, weekly schedules
- [ ] Delta detection between scans
- [ ] Alert on significant changes (>10% risk delta)
- [ ] Persist monitoring state across restarts

### Issue #12: Implement Vendor Risk Assessment
**Title**: Add supply chain/vendor risk module with mock vendor data
**Priority**: P1 - HIGH
**Effort**: 5 hours

**Current Gap**: No vendor risk implementation despite being core feature

**Acceptance Criteria**:
- [ ] New module: PrismaticPerimeter.Vendor.RiskAssessor
- [ ] Mock vendor database (10 common vendors)
- [ ] Vendor risk inheritance model
- [ ] Aggregate vendor risks into main score
- [ ] Vendor section in audit reports

**Implementation Structure**:
```elixir
defmodule PrismaticPerimeter.Vendor.RiskAssessor do
  # Supply chain risk assessment
  # Mock vendors: AWS, Google, Microsoft, Cloudflare, etc.
  # Risk propagation: vendor_risk * dependency_criticality
end
```

### Issue #13: Add Test Coverage
**Title**: Achieve 60% test coverage for MVP modules
**Priority**: P0 - CRITICAL
**Effort**: 8 hours

**Current Gap**: 0% test coverage per security review

**Acceptance Criteria**:
- [ ] Unit tests for all public functions
- [ ] Integration tests for main flows
- [ ] Property tests for risk scoring
- [ ] Mock data fixtures for consistent testing
- [ ] Coverage report > 60%

### Issue #14: Create MVP Dashboard
**Title**: Build LiveView dashboard showing unified risk view
**Priority**: P1 - HIGH
**Effort**: 6 hours

**Current Gap**: No unified view of perimeter security

**Acceptance Criteria**:
- [ ] LiveView page at /perimeter/dashboard
- [ ] Display: risk score, grade, trend chart
- [ ] Show: top risks, recent changes, compliance status
- [ ] Real-time updates via PubSub
- [ ] Export button for audit report

### Issue #15: Performance & Stability Hardening
**Title**: Fix performance issues and add error recovery
**Priority**: P1 - HIGH
**Effort**: 4 hours

**Current Gap**: No performance testing, missing error recovery

**Acceptance Criteria**:
- [ ] Add circuit breaker to external calls
- [ ] Implement exponential backoff with jitter
- [ ] Add timeouts to all async operations
- [ ] Secure ETS tables (private/protected)
- [ ] Memory-efficient trend data (rolling window)

---

## IMPLEMENTATION SEQUENCE

### Week 1: Critical Security & Core Fixes (40 hours)
1. Issue #10: Fix PDF vulnerabilities (6h)
2. Issue #7: Fix risk scoring (5h)
3. Issue #1: Fix EASM discovery (4h)
4. Issue #4: Fix CVE confidence (3h)
5. Issue #13: Add test coverage (8h) - parallel
6. Issue #2: Config validation (3h)
7. Issue #3: Evidence chain (2h)

### Week 2: Feature Completion (35 hours)
8. Issue #5: Threat intel correlation (4h)
9. Issue #6: Breach detection (4h)
10. Issue #8: Remediation recommendations (4h)
11. Issue #11: Fix monitoring (4h)
12. Issue #12: Vendor risk (5h)
13. Issue #9: Compliance mapping (6h)

### Week 3: Dashboard & Polish (15 hours)
14. Issue #14: MVP Dashboard (6h)
15. Issue #15: Performance hardening (4h)
16. Integration testing (3h)
17. Security validation (2h)

---

## SUCCESS METRICS

### Audit Readiness Checklist
- [ ] All P0 issues resolved
- [ ] 60%+ test coverage
- [ ] Zero security vulnerabilities
- [ ] Generates valid PDF reports
- [ ] Dashboard demonstrates all features
- [ ] Mock data realistic and comprehensive

### Investor Demo Requirements
- [ ] Risk score calculation with evidence
- [ ] Compliance assessment (NIS2/ZKB)
- [ ] Threat intelligence correlation
- [ ] Vendor risk visibility
- [ ] Audit artifact generation
- [ ] Continuous monitoring active

### Technical Debt Acceptable for MVP
- Mock data instead of real integrations
- Basic UI (LiveView sufficient)
- Manual tenant management
- No advanced analytics
- Simplified alerting

---

## RISK MITIGATION

### High Risk Areas
1. **PDF Generation**: Most complex, security critical
2. **Risk Scoring**: Core value proposition
3. **Test Coverage**: Currently 0%

### Mitigation Strategy
- Start with highest risk items
- Parallel test development
- Daily progress validation
- Security review after each fix

---

## NON-GOALS (Explicitly Out of Scope)

- Real external API integrations
- Production deployment
- Multi-tenant UI
- Advanced threat hunting
- ML/AI features
- Custom compliance frameworks
- Real cryptographic signing
- Actual scanning infrastructure

---

**Review Criteria**: This plan addresses all identified gaps while staying within MVP constraints. Each issue is discrete, testable, and audit-defensible.

**Approval**: Ready for GitLab issue creation and sprint planning

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
