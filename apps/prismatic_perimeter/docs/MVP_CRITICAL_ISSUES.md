# MVP CRITICAL ISSUES - READY FOR GITLAB

## Issue #1: Fix Unified Risk Score Calculation
**Priority**: P0 - CRITICAL
**Milestone**: 6240101
**Labels**: bug, critical, mvp, risk-scoring
**Assignee**: @supreme-commander

### Description
The UnifiedScorer module has critical bugs causing inconsistent scoring. The weighted scoring logic across 7 risk factors is broken, returning NaN and infinite values.

### Current Behavior
- Risk scores are inconsistent for identical inputs
- NaN values appearing in calculations
- Weighting logic not properly applied
- No trend calculation working

### Expected Behavior
- Deterministic scoring (same input = same output)
- Risk factors properly weighted (Network 20%, App 20%, Patching 15%, DNS 10%, TI 15%, Compliance 10%, Cloud 10%)
- Overall score 0-100 with A-F grade mapping
- Trend calculation based on historical scores

### Acceptance Criteria
- [ ] Fix weighted scoring across 7 risk factors
- [ ] Each factor returns 0-10 score with evidence
- [ ] Overall score 0-100 with grade mapping
- [ ] Trend calculation working
- [ ] Test with 5 diverse scenarios
- [ ] Zero NaN or infinite values
- [ ] <50ms calculation time

### Technical Details
```elixir
# File: lib/prismatic_perimeter/risk/unified_scorer.ex
# Lines: Review calculate_score/1 function
# Issue: Division by zero, missing nil checks
```

---

## Issue #2: Fix PDF Security Vulnerabilities
**Priority**: P0 - CRITICAL
**Milestone**: 6250432
**Labels**: security, critical, mvp, pdf-generation
**Assignee**: @security-commander

### Description
PDF generator has critical security vulnerabilities including template injection and disabled Chrome sandbox. Currently returns HTML instead of PDF.

### Security Vulnerabilities
1. Template injection vulnerability (L269)
2. Chrome sandbox disabled (L421)
3. Missing HTML escaping
4. Mock cryptography using real crypto functions

### Acceptance Criteria
- [ ] Fix template injection vulnerability
- [ ] Enable Chrome sandbox
- [ ] Implement proper HTML escaping
- [ ] Generate actual PDF files (not HTML)
- [ ] Include executive summary, scorecard, evidence
- [ ] Add timestamp and signature block (mock OK)
- [ ] Pass security scan with zero vulnerabilities
- [ ] <30 second generation time

### Technical Details
```elixir
# File: lib/prismatic_perimeter/reporting/pdf_generator.ex
# Critical lines: 269, 421
# Security scan required after fix
```

---

## Issue #3: Fix Continuous Monitoring Scheduler
**Priority**: P0 - CRITICAL
**Milestone**: 6250432
**Labels**: bug, critical, mvp, monitoring
**Assignee**: @monitoring-commander

### Description
Monitoring claims continuous operation but doesn't actually schedule periodic scans. GenServer implementation incomplete.

### Current Behavior
- No automatic scheduling occurs
- State not persisted across restarts
- No delta detection between scans
- Alerting system non-functional

### Expected Behavior
- Automatic periodic scanning (hourly/daily/weekly)
- State persistence across restarts
- Delta detection with configurable thresholds
- Alert on >10% risk changes

### Acceptance Criteria
- [ ] Implement GenServer periodic scheduling
- [ ] Support hourly, daily, weekly schedules
- [ ] Delta detection between scans
- [ ] Alert on significant changes (>10% delta)
- [ ] Persist monitoring state
- [ ] Dashboard shows monitoring status
- [ ] Test with 3 different schedules

### Technical Details
```elixir
# File: lib/prismatic_perimeter/monitoring/continuous_monitor.ex
# Issue: Missing Process.send_after/3 implementation
# Need: ETS/DETS for state persistence
```

---

## Issue #4: Implement Threat Intelligence Correlation
**Priority**: P1 - HIGH
**Milestone**: 6240100
**Labels**: feature, mvp, threat-intelligence
**Assignee**: @delta-force

### Description
TI aggregator exists but returns empty correlations. Need to connect to mock threat feeds and implement correlation logic.

### Requirements
- Mock 3 TI feeds (IP reputation, domain threats, IOCs)
- Correlation with confidence scoring
- Time-aware correlation (fresh vs stale)
- Evidence chain with source attribution

### Acceptance Criteria
- [ ] Create mock TI database (1000+ indicators)
- [ ] Implement correlation logic
- [ ] Confidence scoring based on source reliability
- [ ] Time decay for stale intelligence
- [ ] JSON export with provenance
- [ ] Test coverage >80%

### Technical Details
```elixir
# File: lib/prismatic_perimeter/threat_intelligence/aggregator.ex
# Need: Mock data in priv/mock_data/threat_intel.json
```

---

## Issue #5: Complete NIS2/ZKB Compliance Mapping
**Priority**: P1 - HIGH
**Milestone**: 6240101
**Labels**: feature, mvp, compliance
**Assignee**: @compliance-commander

### Description
Assessor structure exists but no actual framework mapping implemented. Critical for regulated industry sales.

### Requirements
- Map findings to NIS2 articles
- Map to ZKB 264/2025 sections
- Calculate compliance scores
- Generate audit-ready matrix

### Acceptance Criteria
- [ ] NIS2 requirement database (50+ controls)
- [ ] ZKB mapping for financial sector
- [ ] Gap analysis reports
- [ ] Evidence linking to requirements
- [ ] Export templates for auditors
- [ ] Compliance score calculation
- [ ] Test with 3 sample assessments

### Key Controls to Map
- NIS2 Art. 21: Risk Management, Incident Handling
- ZKB §8-11: Asset Management, Risk Management
- ZKB §16-17: Vulnerability Management, NUKIB

### Technical Details
```elixir
# File: lib/prismatic_perimeter/compliance/assessor.ex
# Need: Compliance database in priv/compliance/
```

---

## Issue #6: Build MVP Dashboard
**Priority**: P1 - HIGH
**Milestone**: 6250432
**Labels**: feature, mvp, ui, dashboard
**Assignee**: @ui-commander

### Description
No unified view of perimeter security exists. Need LiveView dashboard demonstrating all MVP capabilities.

### Requirements
- Single dashboard with risk overview
- Real-time updates via PubSub
- Integration status for all sources
- Export functionality

### Acceptance Criteria
- [ ] LiveView page at /perimeter/dashboard
- [ ] Display risk score, grade, trend
- [ ] Show top risks, recent changes
- [ ] Compliance status section
- [ ] Real-time updates working
- [ ] Export button for reports
- [ ] Responsive design
- [ ] <2s page load time

### Technical Details
```elixir
# New file: lib/prismatic_perimeter_web/live/dashboard_live.ex
# Router: Add live "/perimeter/dashboard", DashboardLive
```

---

## Execution Priority

### Day 1 - Critical Blockers
1. Fix Risk Scoring (5h)
2. Fix PDF Security (6h)

### Day 2 - Core Features
3. Fix Monitoring (4h)
4. Threat Intel (4h)
5. Compliance Mapping (6h)

### Day 3 - Polish & Demo
6. MVP Dashboard (6h)
7. Test Coverage (8h)
8. Integration Testing (3h)

---

## Success Metrics
- All P0 issues resolved
- 60%+ test coverage achieved
- Zero security vulnerabilities
- Dashboard fully functional
- All tests passing
- Quality score maintained at 100/100

---

*Strategic Command Authority*
*MVP Sprint Execution Plan*
*Ready for GitLab Import*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
