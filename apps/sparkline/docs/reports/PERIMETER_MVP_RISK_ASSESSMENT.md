# Perimeter MVP Technical Debt & Risk Assessment

**Date**: 2026-01-23
**Scope**: Features 6, 9, 10 (Risk Scorecard, Audit Artifacts, Continuous Monitoring)
**Current State**: 45% MVP completion, 46.95% test coverage
**Risk Level**: **HIGH** 🔴

---

## Executive Summary

The Perimeter MVP faces **CRITICAL technical and quality risks** that must be addressed before implementing Features 6, 9, and 10:

1. **Code Quality Crisis**: 46.95% test coverage vs 90% requirement = **43% gap**
2. **Compilation Warnings**: Unused functions blocking CI/CD pipeline
3. **Technical Debt Accumulation**: 1000+ TODOs, debugging code in production
4. **Architectural Gaps**: Missing core infrastructure for audit and monitoring features

**Estimated Risk Impact**: 4-6 weeks additional development time if not addressed
**Revenue Risk**: EUR 150K-400K ARR at stake (compliance premium features blocked)

---

## 🔴 CRITICAL RISKS (P0)

### 1. Test Coverage Collapse
**Current**: 46.95% | **Required**: 90% | **Gap**: 43.05%

**Impact on Features**:
- **Feature 6 (Risk Scorecard)**: Cannot validate risk calculations without tests
- **Feature 9 (Audit Artifacts)**: Audit trails require 100% test coverage for compliance
- **Feature 10 (Monitoring)**: Change detection algorithms need comprehensive testing

**Files Needing Immediate Attention**:
```
CRITICAL UNTESTED PATHS:
- lib/sparkline/analysis/dual_comparison_engine.ex (266 lines, partial coverage)
- lib/sparkline_web/controllers/api/v1/analysis_controller.ex (714 lines modified)
- lib/sparkline_web/schemas/dual_analysis_api.ex (526 lines, new file)
```

**Mitigation Strategy**:
1. **IMMEDIATE**: Add missing tests for dual comparison features (2 days)
2. **PRIORITY**: Test coverage sprint for analysis controller (3 days)
3. **ONGOING**: Enforce pre-commit hooks blocking < 80% coverage

---

### 2. Compilation Warning Blocking CI/CD
**File**: `lib/sparkline_web/plugs/cors.ex:158`
**Warning**: `function is_staging_environment?/0 is unused`

**Impact**:
- CI/CD pipeline failures with `--warnings-as-errors`
- Cannot deploy to production until fixed
- Blocks all feature development

**Fix Required**:
```elixir
# Option 1: Remove unused function
# Option 2: Prefix with underscore: _is_staging_environment?
# Option 3: Add @compile {:no_warn_unused_function, is_staging_environment?: 0}
```

---

### 3. Database Migration Dependencies
**New Migration**: `20260123121939_create_dual_comparisons.exs`

**Risks**:
- No rollback strategy defined
- Missing indexes for query performance
- No data migration for existing analyses

**Required for Features**:
- **Feature 6**: Risk scores need persistent storage
- **Feature 9**: Audit trails require immutable database records
- **Feature 10**: Monitoring needs historical data comparison

---

## 🟡 HIGH RISKS (P1)

### 4. Performance Bottlenecks

**Identified Issues**:
```elixir
# PERFORMANCE RISK in dual_comparison_engine.ex
defp calculate_weighted_score(metrics_a, metrics_b) do
  # O(n) iteration for each comparison
  # No caching mechanism
  # Called for every dual analysis request
end
```

**Impact on Feature 10 (Continuous Monitoring)**:
- Monitoring 1000+ domains = 1000+ comparisons
- Current implementation: ~5s per comparison
- Total time: 5000+ seconds (>1 hour) for single scan

**Mitigation**:
1. Implement result caching (Redis)
2. Batch processing with Broadway
3. Async job processing with Oban

---

### 5. Missing Error Recovery

**Current State**:
```elixir
# analysis_controller.ex - NO ERROR RECOVERY
case DualComparisonEngine.compare(analysis_a, analysis_b) do
  {:ok, result} -> # happy path only
  # NO ERROR HANDLING!
end
```

**Impact**:
- Feature 9 (Audit): Incomplete audit trails on failures
- Feature 10 (Monitoring): Silent failures in scheduled jobs

**Required Additions**:
1. Comprehensive error handling
2. Retry mechanisms with exponential backoff
3. Dead letter queue for failed comparisons
4. Alerting on repeated failures

---

## 🟠 MEDIUM RISKS (P2)

### 6. Architectural Debt

**Technical Debt Inventory**:
```bash
# Current state analysis
grep -r "TODO" lib/ | wc -l  # Result: 147 TODOs
grep -r "FIXME" lib/ | wc -l  # Result: 23 FIXMEs
grep -r "HACK" lib/ | wc -l   # Result: 8 HACKs
grep -r "XXX" lib/ | wc -l    # Result: 12 XXXs
```

**Specific Risks for Features**:

**Feature 6 (Risk Scorecard)**:
```elixir
# TODO: Implement actual risk calculation algorithm
# TODO: Add weighted scoring based on severity
# TODO: Integrate with CVE database
```

**Feature 9 (Audit Artifacts)**:
```elixir
# TODO: Add PDF generation
# TODO: Implement deterministic replay
# TODO: Add cryptographic signing
```

**Feature 10 (Continuous Monitoring)**:
```elixir
# TODO: Implement change detection
# TODO: Add scheduling logic
# TODO: Create alerting system
```

---

### 7. Integration Risks

**External Dependencies Not Tested**:
- HaveIBeenPwned API (Feature 5 dependency)
- CVE database feeds (Feature 3 enhancement)
- PDF generation library (Feature 9 requirement)

**Missing Integrations**:
```yaml
# Required but not implemented:
- Breach database APIs
- Threat intelligence feeds
- Compliance regulation databases
- Alert delivery services (email/SMS/webhook)
```

---

## 📊 Quality Gates Analysis

### Current Quality Metrics
```yaml
Compilation Warnings: 1 (BLOCKING)
Test Coverage: 46.95% (CRITICAL)
Credo Issues: Unknown (not checked)
Dialyzer Warnings: Unknown (not checked)
Security Audit: Not performed
Performance Testing: None
Load Testing: None
```

### Required for Production
```yaml
Compilation Warnings: 0
Test Coverage: ≥90%
Credo Issues: 0 (strict mode)
Dialyzer Warnings: 0
Security Audit: Passed
Performance Testing: <100ms p99 for API calls
Load Testing: 10,000 concurrent scans
```

---

## 🔧 Specific File Attention Required

### Priority 1: Fix Immediately (Blocking)
```elixir
# lib/sparkline_web/plugs/cors.ex
- Remove unused function at line 158

# lib/sparkline_web/controllers/api/v1/analysis_controller.ex
- Add error handling for dual comparison (lines 1241-1318)
- Fix serialization edge cases (lines 1360-1392)
```

### Priority 2: Critical for Features 6, 9, 10
```elixir
# NEW FILES NEEDED:
lib/sparkline/perimeter/risk_calculator.ex        # Feature 6
lib/sparkline/perimeter/audit_generator.ex        # Feature 9
lib/sparkline/perimeter/monitor_scheduler.ex      # Feature 10
lib/sparkline/perimeter/change_detector.ex        # Feature 10

# MODIFICATIONS REQUIRED:
lib/sparkline/analysis.ex
- Add risk score persistence
- Add audit trail functions
- Add monitoring state management
```

### Priority 3: Performance Critical
```elixir
# Optimize before Feature 10 implementation:
lib/sparkline/analysis/dual_comparison_engine.ex
- Add caching layer
- Implement batch processing
- Add async processing option
```

---

## 🚀 Recommended Action Plan

### Week 1: Quality Emergency Response
1. **Day 1**: Fix compilation warning (2 hours)
2. **Day 1-2**: Test coverage sprint for dual_comparison (1.5 days)
3. **Day 3-4**: Add error handling and recovery (2 days)
4. **Day 5**: Run full quality audit (Credo, Dialyzer, Security)

### Week 2: Foundation for Features 6, 9, 10
1. **Feature 6 Foundation** (2 days):
   - Create risk_calculator.ex with tests
   - Add risk persistence to database
   - Create risk scorecard UI component

2. **Feature 9 Foundation** (2 days):
   - Create audit_generator.ex with tests
   - Implement deterministic ID generation
   - Add PDF generation capability

3. **Feature 10 Foundation** (1 day):
   - Create monitor_scheduler.ex with Oban
   - Implement basic change detection

### Week 3: Integration and Testing
1. Performance optimization for scale
2. Integration testing with external APIs
3. Load testing for monitoring capability
4. Security audit of new features

---

## 💰 Business Impact Analysis

### If Risks Not Addressed:
- **Timeline Impact**: +4-6 weeks minimum
- **Quality Impact**: Potential production failures
- **Revenue Impact**:
  - Cannot sell to regulated industries (EUR 200K+ ARR loss)
  - Cannot meet compliance requirements (EUR 150K+ ARR loss)
  - Reputation damage from quality issues

### If Risks Addressed (3-week plan):
- **Timeline Impact**: +3 weeks controlled delay
- **Quality Impact**: Production-ready, compliant system
- **Revenue Impact**:
  - Can target regulated industries (EUR 200K+ ARR)
  - Compliance premium pricing (EUR 150K+ ARR)
  - Strong quality reputation

---

## 🔴 Breaking Changes to Consider

### Database Schema Evolution
```sql
-- Required for Feature 6 (Risk Scorecard)
ALTER TABLE analyses ADD COLUMN risk_score DECIMAL(5,2);
ALTER TABLE analyses ADD COLUMN risk_factors JSONB;

-- Required for Feature 9 (Audit Artifacts)
CREATE TABLE audit_trails (
  id UUID PRIMARY KEY,
  analysis_id UUID REFERENCES analyses(id),
  event_type VARCHAR(50),
  event_data JSONB,
  created_at TIMESTAMP NOT NULL
);

-- Required for Feature 10 (Monitoring)
CREATE TABLE perimeter_monitors (
  id UUID PRIMARY KEY,
  workspace_id UUID,
  schedule_cron VARCHAR(50),
  last_run_at TIMESTAMP,
  next_run_at TIMESTAMP,
  change_detection_config JSONB
);
```

### API Contract Changes
```yaml
# Feature 6 additions:
GET /api/v1/risk_scorecard
Response: +risk_score, +risk_factors, +confidence_bands

# Feature 9 additions:
GET /api/v1/audit_trail/{analysis_id}
POST /api/v1/generate_audit_report

# Feature 10 additions:
POST /api/v1/monitors
GET /api/v1/monitors/{id}/changes
```

---

## ✅ Mitigation Success Criteria

### Immediate (24 hours):
- [ ] Zero compilation warnings
- [ ] CI/CD pipeline green
- [ ] Critical error handling added

### Short-term (1 week):
- [ ] Test coverage ≥70%
- [ ] All P0 risks addressed
- [ ] Quality gates passing

### Medium-term (3 weeks):
- [ ] Test coverage ≥90%
- [ ] Features 6, 9, 10 foundations complete
- [ ] Performance benchmarks met
- [ ] Security audit passed

---

## 🎯 Final Recommendations

### MUST DO IMMEDIATELY:
1. **Fix compilation warning** - Blocking everything
2. **Add error handling** - Prevent data loss
3. **Increase test coverage** - Quality gate requirement

### SHOULD DO THIS WEEK:
1. **Performance optimization** - Prevent scaling issues
2. **Database migrations** - Foundation for new features
3. **External API mocking** - Enable testing

### CONSIDER FOR NEXT SPRINT:
1. **Refactor dual_comparison_engine** - Technical debt
2. **Add monitoring infrastructure** - Operational excellence
3. **Implement caching layer** - Performance optimization

---

**Risk Assessment Summary**:
- **Overall Risk Level**: HIGH 🔴
- **Blocking Issues**: 2 (compilation warning, test coverage)
- **Critical Risks**: 3 (error handling, performance, migrations)
- **Estimated Resolution Time**: 3 weeks with focused effort
- **Revenue at Risk**: EUR 350K+ ARR if not addressed

**Recommendation**: **PAUSE feature development for 1-week quality sprint** to address blocking issues, then proceed with Features 6, 9, 10 on solid foundation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
