---
name: Platform Scalability Renaissance Enforcement Policy
version: 1.0.0
type: architecture-policy
domain: platform-scalability
authority_level: cosmic_clearance
compliance_frameworks: [3nl, nmnd, nwb, fllm, m5m, nclb, tach, zero, perf, seal, deps, docs, otel]
created: 2026-03-13
related_adr: ADR-001-platform-scalability-renaissance
---

# Platform Scalability Renaissance — Doktrína architektonické renesance (Platform Scalability Renaissance Enforcement Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika definuje pět kritických architektonických intervencí pro Prismatic Platform, které zajišťují škálovatelnost na úrovni 92 umbrella aplikací bez progresivního zhroucení do chaosu. Architektonická renesance je nutná, protože platforma roste organicky — přidávají se nové domény, agenti, příkazy, OSINT zdroje — a bez disciplíny by každý nový kus kódu zhoršoval celkovou kvalitu.

Pět intervencí: testovací koordinace (centralizovaný `TestCoordinator` místo decentralizovaných test setupů), supervisní stratifikace (jasné supervisor stromy s definovanými restart strategiemi pro každou doménu), boundary enforcement (každá umbrella aplikace má jasně definované veřejné rozhraní a nesahá do interních modulů jiných aplikací), telemetry standardization (jednotné `:telemetry` schema napříč všemi GenServers), a code generation governance (AI-generovaný kód musí projít stejnými quality gates jako lidsky napsaný kód).

V praxi politika znamená: pokud přidáš nový umbrella app, musí mít vlastní `application/2` callback, vlastní top-level supervisor, vlastní telemetry events s konzistentním namespacem, vlastní API module jako single point of entry. Cross-app volání jdou jen přes API moduly, nikdy přes interní moduly.

Politika je vázána na ADR-001 (Architecture Decision Record č. 1) a slouží jako zastřešující reference pro všechny ostatní pilíře — TACH testuje, ZERO chrání běh, SEAL chrání bezpečnost, ale platform-scalability dává tomu všemu konzistentní strukturní kontext, ve kterém ty pilíře dávají smysl.

## Original English specification

## Overview

This policy enforces the **5 Critical Architectural Interventions** outlined in ADR-001 to prevent regression and ensure permanent doctrine compliance across the Prismatic Platform.

## Scope

**Universal Application**: All 141 umbrella apps, 546 agents, 225 commands, test infrastructure, database configurations, memory management, and NCLB validation systems.

## Enforcement Levels

| Level | Authority | Scope | Auto-Fix |
|-------|-----------|-------|----------|
| **COSMIC CLEARANCE** | ARCHER SUPREME | Platform-wide architecture | NO |
| **ULTIMATE** | Database/Test Infrastructure | App-specific configs | YES |
| **SUPREME** | Documentation/Memory | File-level changes | YES |
| **MANDATORY** | Code Quality | Function-level | YES |

---

## Policy Rules

### **Rule 1: Test Infrastructure Parallelization** (COSMIC CLEARANCE)

#### 1.1 Database Pool Configuration
```bash
# ENFORCEMENT: All test configurations MUST use TestCoordinator
VIOLATION: Using hardcoded pool_size in test_helper.exs
REQUIRED: Prismatic.TestCoordinator.optimal_pool_size()

# Example violation:
pool_size: 10  # ❌ VIOLATION

# Required implementation:
pool_size: Prismatic.TestCoordinator.optimal_pool_size()  # ✅ COMPLIANT
```

#### 1.2 Test Partition Isolation
```bash
# ENFORCEMENT: All test databases MUST be partition-aware
VIOLATION: Single test database for all partitions
REQUIRED: Partition-specific database naming

# Example violation:
database: "prismatic_test"  # ❌ VIOLATION

# Required implementation:
database: Prismatic.TestCoordinator.partition_database_name()  # ✅ COMPLIANT
```

#### 1.3 M5M Test Execution Compliance
```bash
# ENFORCEMENT: Test execution time MUST be <5 minutes
VIOLATION: Test suite execution >300 seconds
REQUIRED: <300s total execution time with 8-way parallelization

# Validation command:
mix test --max-time 300
```

**Auto-Enforcement**: `scripts/validate-test-parallelization.sh`

---

### **Rule 2: Supervision Tree Health** (COSMIC CLEARANCE)

#### 2.1 Application Dependency Declaration
```elixir
# ENFORCEMENT: All applications MUST declare explicit dependencies
# VIOLATION: Implicit dependency assumptions
defmodule MyApp.Application do
  use Application

  # ❌ VIOLATION: No dependency declaration
  def start(_type, _args) do
    children = [SomeGenServer]
    Supervisor.start_link(children, strategy: :one_for_one)
  end
end

# ✅ REQUIRED: Explicit dependency registration
defmodule MyApp.Application do
  use Application
  use Prismatic.HealthOrchestrator.DependencyDeclaration

  @dependencies [:prismatic, :some_other_app]

  def start(_type, _args) do
    Prismatic.HealthOrchestrator.register_app(__MODULE__, @dependencies)
    # ... rest of startup
  end
end
```

#### 2.2 GenServer Health Monitoring
```elixir
# ENFORCEMENT: All GenServers MUST implement health checks
# VIOLATION: GenServer without health_check/0 callback

# ❌ VIOLATION: No health monitoring
defmodule MyGenServer do
  use GenServer
  # Missing health_check implementation
end

# ✅ REQUIRED: Health check implementation
defmodule MyGenServer do
  use GenServer
  use Prismatic.HealthOrchestrator.HealthReporting

  def health_check do
    %{
      status: :healthy,
      last_activity: @last_activity,
      memory_usage: Process.info(self(), :memory)
    }
  end
end
```

**Auto-Enforcement**: `scripts/validate-supervision-health.sh`

---

### **Rule 3: Database Configuration Consolidation** (ULTIMATE)

#### 3.1 Single Source of Truth
```elixir
# ENFORCEMENT: All database configs MUST use ConfigConsolidator
# VIOLATION: Hardcoded database configuration values

# ❌ VIOLATION: Direct configuration
config :my_app, MyApp.Repo,
  pool_size: 10,
  queue_target: 500

# ✅ REQUIRED: Consolidated configuration
config :my_app, MyApp.Repo,
  Prismatic.ConfigConsolidator.consolidated_database_config()
```

#### 3.2 Environment-Specific Overrides
```elixir
# ENFORCEMENT: Environment overrides MUST be justified with comments
# VIOLATION: Unexplained configuration deviations

# ❌ VIOLATION: No justification
config :special_app, SpecialApp.Repo,
  pool_size: 100  # Why is this different?

# ✅ REQUIRED: Justified override
config :special_app, SpecialApp.Repo,
  # Override: Heavy analytics workload requires larger pool
  # NCLB Evidence: Load testing shows 100 connections needed for 99.9% uptime
  pool_size: 100
```

**Auto-Enforcement**: `scripts/validate-database-config.sh`

---

### **Rule 4: Memory Management Lifecycle** (SUPREME)

#### 4.1 Memory File Size Limits
```bash
# ENFORCEMENT: MEMORY.md MUST be ≤200 lines
VIOLATION: MEMORY.md exceeds 200 lines
REQUIRED: Automatic archival to .pack/snapshots/

# Validation:
wc -l MEMORY.md  # Must return ≤200
```

#### 4.2 Session Context Compression
```bash
# ENFORCEMENT: Session contexts >100KB MUST be compressed
VIOLATION: .claude/session-context/ files >100KB uncompressed
REQUIRED: Automatic compression to .pack/snapshots/

# Validation:
find .claude/session-context/ -size +100k -name "*.md"  # Must return empty
```

#### 4.3 M5M Memory Operations
```bash
# ENFORCEMENT: Memory archival operations MUST complete <5 minutes
VIOLATION: Archival operations >300 seconds
REQUIRED: Sub-300s memory lifecycle operations

# Validation:
timeout 300 ./scripts/archive-memory.sh  # Must complete without timeout
```

**Auto-Enforcement**: `scripts/validate-memory-lifecycle.sh`

---

### **Rule 5: NCLB Continuous Validation** (SUPREME)

#### 5.1 Evidence Collection Coverage
```elixir
# ENFORCEMENT: All platform claims MUST have evidence collection
# VIOLATION: Claims in documentation without corresponding evidence collection

# Required evidence collection for each claim:
claims_evidence_mapping = %{
  "546 agents" => &Prismatic.EvidenceEngine.count_aiad_agents/0,
  "225 commands" => &Prismatic.EvidenceEngine.count_aiad_commands/0,
  "140 apps" => &Prismatic.EvidenceEngine.count_umbrella_apps/0,
  "2.7M LOC" => &Prismatic.EvidenceEngine.count_lines_of_code/0,
  "100/100 Quality" => &Prismatic.EvidenceEngine.calculate_quality_score/0
}
```

#### 5.2 Documentation Synchronization
```bash
# ENFORCEMENT: Documentation claims MUST match evidence <5% drift
VIOLATION: >5% difference between claimed and actual metrics
REQUIRED: Automated documentation updates when drift detected

# Example validation:
claimed_agents = 539
actual_agents = Prismatic.EvidenceEngine.count_aiad_agents()
drift = abs(claimed_agents - actual_agents) / claimed_agents
assert drift < 0.05, "Agent count drift: #{drift * 100}%"
```

#### 5.3 Continuous Validation Interval
```bash
# ENFORCEMENT: Evidence collection MUST run every ≤10 seconds
VIOLATION: Evidence refresh interval >10 seconds
REQUIRED: Sub-10s validation cycles

# Validation:
EVIDENCE_INTERVAL=10000  # 10 seconds maximum
```

**Auto-Enforcement**: `scripts/validate-nclb-continuous.sh`

---

## Validation Commands

### **Primary Validation**
```bash
# Complete renaissance compliance validation
just validate-platform-renaissance

# Individual component validation
just validate-test-parallelization    # Rule 1
just validate-supervision-health      # Rule 2
just validate-database-config        # Rule 3
just validate-memory-lifecycle       # Rule 4
just validate-nclb-continuous        # Rule 5
```

### **Continuous Integration Gates**
```bash
# Pre-commit hooks (mandatory)
.githooks/pre-commit.d/60-platform-renaissance

# CI/CD gates (blocking)
.github/workflows/platform-renaissance-validation.yml
```

### **Emergency Violation Detection**
```bash
# Real-time monitoring (production)
mix platform.renaissance.monitor

# Violation reporting
mix platform.renaissance.violations --report
```

## Violation Handling

### **Automatic Remediation** (SUPREME/MANDATORY levels)
```bash
# Auto-fix capability for supported violations
scripts/fix-platform-renaissance-violations.sh --auto-fix

# Preview changes before applying
scripts/fix-platform-renaissance-violations.sh --dry-run
```

### **Manual Intervention Required** (COSMIC CLEARANCE/ULTIMATE levels)
```bash
# Generate violation reports requiring manual review
scripts/generate-renaissance-violation-report.sh

# Example report output:
COSMIC CLEARANCE REQUIRED:
- Database pool configuration change in 23 apps
- Supervision tree dependency cycle in AccountingApp → BillingApp → AccountingApp
```

### **Escalation Matrix**
| Violation Level | Response Time | Authority Required |
|----------------|---------------|-------------------|
| **COSMIC CLEARANCE** | Immediate | ARCHER SUPREME |
| **ULTIMATE** | <30 minutes | Platform Lead |
| **SUPREME** | <2 hours | Team Lead |
| **MANDATORY** | <24 hours | Any Developer |

## Compliance Reporting

### **Daily Compliance Dashboard**
```bash
# Generate daily compliance report
mix platform.renaissance.daily_report

# Output format:
PLATFORM SCALABILITY RENAISSANCE COMPLIANCE REPORT
======================================================
Test Infrastructure: ✅ 100% COMPLIANT
Supervision Health: ⚠️ 95% COMPLIANT (3 apps pending)
Database Config: ✅ 100% COMPLIANT
Memory Lifecycle: ✅ 100% COMPLIANT
NCLB Validation: ✅ 100% COMPLIANT

Overall Compliance: 99% (1 violation pending resolution)
```

### **Weekly Architecture Review**
```bash
# Generate weekly architecture health assessment
mix platform.renaissance.weekly_review

# Includes:
# - Performance trend analysis
# - Violation pattern analysis
# - Scalability projections
# - Recommended optimizations
```

## Performance Benchmarks

### **Mandatory Performance Targets**
| Metric | Target | Violation Threshold |
|--------|--------|-------------------|
| Test execution time | <5 minutes | >300 seconds |
| Platform startup time | <30 seconds | >45 seconds |
| Database connection acquisition | <5ms | >10ms |
| Memory archival operations | <5 minutes | >300 seconds |
| NCLB evidence refresh | <10 seconds | >15 seconds |

### **Performance Monitoring**
```bash
# Continuous performance monitoring
mix platform.renaissance.performance_monitor

# Alert thresholds configured in:
config/platform_renaissance_alerts.exs
```

## Training & Documentation

### **Required Training Materials**
1. **ARCHER SUPREME Protocol Training**: For COSMIC CLEARANCE operations
2. **Test Infrastructure Coordinator**: For test parallelization patterns
3. **Supervision Tree Health**: For GenServer monitoring
4. **Database Configuration Best Practices**: For pool optimization
5. **NCLB Evidence Collection**: For continuous validation patterns

### **Documentation Requirements**
- All violations MUST include remediation guidance
- All new patterns MUST include example implementations
- All performance changes MUST include benchmark comparisons

## Policy Evolution

### **Amendment Process**
1. Policy changes require ADR (Architecture Decision Record)
2. COSMIC CLEARANCE level changes require ARCHER SUPREME approval
3. All changes MUST include forward compatibility analysis
4. Performance impact assessment required for all modifications

### **Deprecation Timeline**
- **90-day notice** for COSMIC CLEARANCE level changes
- **30-day notice** for ULTIMATE level changes
- **7-day notice** for SUPREME/MANDATORY level changes

---

## Related Resources

- **ADR**: `ADR-001-platform-scalability-renaissance.md`
- **Validation Scripts**: `scripts/validate-platform-renaissance.sh`
- **Monitoring Dashboard**: `/platform/renaissance/dashboard`
- **Training Materials**: `docs/training/platform-renaissance/`

---

**Policy Authority**: ARCHER SUPREME
**Enforcement Level**: COSMIC CLEARANCE
**Doctrine Compliance**: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL
**Review Cycle**: Weekly (first 30 days), Monthly (ongoing)
**Next Review Date**: 2026-03-20