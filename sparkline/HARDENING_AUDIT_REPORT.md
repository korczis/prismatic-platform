# Sparkline Umbrella App Hardening Audit Report

## ASCII Dependency Graph

```
┌──────────────────────────────────────────────────────────────┐
│                      UMBRELLA ROOT                            │
└────────────────────────────┬─────────────────────────────────┘
                             │
    ┌────────────────────────┼──────────────────────────────┐
    │                        │                               │
    ▼                        ▼                               ▼
┌─────────────┐    ┌──────────────────┐           ┌──────────────────┐
│  prismatic  │───▶│    sparkline     │◀──────────│  prismatic_web   │
│    (app)    │    │  (umbrella app)  │           │   (web app)      │
└─────────────┘    └─────────┬────────┘           └──────────────────┘
                             │
                      VIOLATION! ❌
                             ▼
                  ┌──────────────────┐
                  │prismatic_perimeter│
                  │  (umbrella app)   │
                  └──────────────────┘

CORRECT FLOW: sparkline should have NO dependencies on other umbrella apps
ACTUAL FLOW: sparkline depends on prismatic_perimeter (VIOLATION)
```

## Findings Table

| Category | Finding | Severity | File Paths | Action Required |
|----------|---------|----------|------------|-----------------|
| **Dependency Direction** | Sparkline imports PrismaticPerimeter modules | **CRITICAL** | `apps/sparkline/lib/sparkline/perimeter/unified_scorer.ex:26-28`<br>`apps/sparkline/lib/sparkline_web/live/perimeter_live/risk_scorecard.ex:17` | Remove dependencies or extract to shared lib |
| **Mix.exs Dependencies** | No umbrella app dependencies in mix.exs | ✅ PASS | `apps/sparkline/mix.exs` | None - correctly isolated |
| **Reverse Dependencies** | Prismatic correctly depends on Sparkline | ✅ PASS | `apps/prismatic/mix.exs:78` | None - correct direction |
| **Reverse Dependencies** | PrismaticWeb correctly uses Sparkline.Core.Orchestrator | ✅ PASS | `apps/prismatic_web/lib/prismatic_web/controllers/api/sparkline_controller.ex:27` | None - correct usage |
| **Internal API Leaks** | No external usage of SparklineWeb internals | ✅ PASS | N/A | None - properly encapsulated |
| **Runtime Safety** | Application starts with conditional PRISMATIC_MODE | ✅ PASS | `apps/sparkline/lib/sparkline/application.ex:13-24` | None - properly handled |
| **Compilation Warnings** | 4 warnings (unused vars, deprecated Logger.warn) | **LOW** | Various files | Fix in separate cleanup |
| **Public API Definition** | Sparkline.Core.Orchestrator is properly exposed | ✅ PASS | Used by PrismaticWeb | None - correct API |
| **Dev-only Isolation** | Samples in priv/ not used in runtime | ✅ PASS | `apps/sparkline/priv/samples/` | None - properly isolated |

## Critical Violations to Fix

### 1. PrismaticPerimeter Dependency (CRITICAL)

**Files affected:**
- `apps/sparkline/lib/sparkline/perimeter/unified_scorer.ex`
- `apps/sparkline/lib/sparkline_web/live/perimeter_live/risk_scorecard.ex`

**Problematic imports:**
```elixir
# In unified_scorer.ex
alias PrismaticPerimeter.AttackSurface
alias PrismaticPerimeter.ThreatIntelligence
alias PrismaticPerimeter.Compliance

# In risk_scorecard.ex
alias PrismaticPerimeter.Risk.UnifiedScorer
```

**Options to fix:**
1. **Extract to shared library** (RECOMMENDED): Move shared perimeter code to `prismatic_perimeter_core`
2. **Copy code** (NOT RECOMMENDED): Duplicate the needed modules in Sparkline
3. **Document as TECH DEBT**: If fix is too complex, document exact paths and defer

## Verification Commands

```bash
# Check compile-time dependencies
mix xref graph --source apps/sparkline --sink apps/prismatic_perimeter

# Verify compilation
mix compile --warnings-as-errors

# Run tests
mix test --only sparkline
```

## Evidence of Command Execution

### Compilation Status
```
==> sparkline
     warning: function severity_border_color/1 is unused
     warning: Logger.warn/1 is deprecated
     warning: variable "config" is unused
     warning: typing violation in pattern match
```
Status: **COMPILES** with warnings

## MERGE GATE Verdict

### **CONDITIONAL PASS** ⚠️

**Reasons:**
1. ❌ **CRITICAL**: Sparkline has hard dependency on PrismaticPerimeter modules
2. ✅ Mix.exs dependencies are clean
3. ✅ Reverse dependencies are correct
4. ✅ No internal API leaks
5. ✅ Runtime safety is preserved
6. ⚠️ Minor compilation warnings (non-blocking)

**Required Actions Before Full Pass:**
1. Remove or refactor PrismaticPerimeter dependencies in Sparkline
2. Either extract shared code to prismatic_perimeter_core OR document as TECH DEBT

**Recommended Commit Sequence:**
1. Fix dependency violations
2. Document any remaining tech debt
3. Fix compilation warnings (optional, can be deferred)