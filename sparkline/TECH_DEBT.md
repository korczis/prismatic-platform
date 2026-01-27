# Sparkline Technical Debt

## Critical: Umbrella Dependency Violations

### 1. PrismaticPerimeter Dependencies

**Severity**: CRITICAL
**Date Identified**: 2025-01-27
**Files Affected**:
- `/Users/linhnguyen/dev/prismatic-platform/apps/sparkline/lib/sparkline/perimeter/unified_scorer.ex`
- `/Users/linhnguyen/dev/prismatic-platform/apps/sparkline/lib/sparkline_web/live/perimeter_live/risk_scorecard.ex`

**Description**:
Sparkline has improper dependencies on PrismaticPerimeter modules, violating umbrella app dependency direction rules. Sparkline should not depend on other umbrella apps (except shared libraries).

**Problematic Imports**:
```elixir
# In apps/sparkline/lib/sparkline/perimeter/unified_scorer.ex:26-28
alias PrismaticPerimeter.AttackSurface
alias PrismaticPerimeter.ThreatIntelligence
alias PrismaticPerimeter.Compliance

# In apps/sparkline/lib/sparkline_web/live/perimeter_live/risk_scorecard.ex:17
alias PrismaticPerimeter.Risk.UnifiedScorer
```

**Module Usages**:
- `AttackSurface.Monitor.get_current/1` (line 387)
- `AttackSurface.Monitor.discover/1` (line 389)
- `ThreatIntelligence.Aggregator.query/1` (line 399)
- `Compliance.Assessor.assess/2` (line 407)

**Resolution Options**:
1. **Extract to shared library** (RECOMMENDED): Move shared perimeter functionality to `prismatic_perimeter_core` that both apps can depend on
2. **Create interfaces**: Define protocols/behaviours in a shared library and implement in each app
3. **Refactor architecture**: Move perimeter functionality entirely out of Sparkline if it belongs in PrismaticPerimeter

**Impact if Not Fixed**:
- Violates umbrella app architecture principles
- Creates circular dependency risks
- Makes independent deployment impossible
- Complicates testing and maintenance

**Estimated Effort**: 2-3 days
**Priority**: P1 - Must fix before production deployment

---

## Low Priority: Compilation Warnings

### 1. Unused Function Warning

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/sparkline/lib/sparkline_web/live/perimeter_live/monitoring_dashboard.ex:820`
**Issue**: Function `severity_border_color/1` is unused
**Fix**: Remove function or prefix with underscore if intended for future use

### 2. Deprecated Logger.warn

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/sparkline/lib/sparkline/perimeter/monitoring/continuous_monitor.ex:251`
**Issue**: `Logger.warn/1` is deprecated, use `Logger.warning/2` instead
**Fix**: Replace with `Logger.warning/2`

### 3. Unused Variable

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/sparkline/lib/sparkline/perimeter/monitoring/continuous_monitor.ex:331`
**Issue**: Variable "config" is unused
**Fix**: Prefix with underscore: `_config`

### 4. Pattern Match Type Violation

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/sparkline/lib/sparkline/perimeter/monitoring/continuous_monitor.ex:142`
**Issue**: Pattern will never match due to type constraints
**Fix**: Review error handling logic

---

## Tracking

All items listed here should be converted to issues in the project tracker with appropriate labels and priority assignments.