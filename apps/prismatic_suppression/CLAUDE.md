# PrismaticSuppression - CLAUDE.md

**Version**: 0.1.0
**Purpose**: Epistemic Suppression Detection Engine
**Classification**: Research-Only (No Actual Suppression)
**Last Updated**: 2025-01-30

---

## Overview

PrismaticSuppression is a research and detection framework for analyzing epistemic suppression patterns. This module studies how alternative interpretations, bifurcations, and reality plurality can be suppressed or hidden - for the purpose of DETECTION and PREVENTION only.

**CRITICAL ETHICAL NOTICE**: This module exists for **RESEARCH and DETECTION purposes ONLY**. The "forgetting mechanism" that would make real suppression possible is **INTENTIONALLY ABSENT**. This module cannot and does not perform actual suppression.

---

## Supervision Tree

```
PrismaticSuppression.Supervisor (one_for_one)
|
+-- Registry
|   Name: PrismaticSuppression.DetectionRegistry
|   Keys: :unique
|
+-- Task.Supervisor
|   Name: PrismaticSuppression.AnalysisSupervisor
|   Purpose: Analysis task pool
|
+-- PrismaticSuppression.DetectionCache (GenServer)
|   Purpose: ETS-backed LRU cache for detection results
|   TTL: 1 hour
|   Max Entries: 10,000
|   Cleanup: Every 60 seconds
|   ETS Tables:
|     - :prismatic_suppression_detection_cache
|     - :prismatic_suppression_detection_cache_meta
|
+-- PrismaticSuppression.AuditLogger (GenServer)
|   Purpose: Immutable audit trail of all operations
|   Mode: Append-only
|   ETS Table:
|     - :suppression_audit_log (ordered_set)
|
+-- PrismaticSuppression.EthicsMonitor (GenServer)
    Purpose: Continuous ethics constraint validation
    Check Interval: 30 seconds
    Validations:
      - No suppression capabilities
      - Audit system active
      - Read-only mode
```

---

## ETS Tables (3 Total)

| Table Name | Type | Purpose |
|------------|------|---------|
| `:prismatic_suppression_detection_cache` | set | Detection result cache |
| `:prismatic_suppression_detection_cache_meta` | set | Cache metadata (TTL, access tracking) |
| `:suppression_audit_log` | ordered_set | Immutable audit trail |
| `:prismatic_suppression_ethics_audit` | set | Ethics operation audit |
| `:prismatic_suppression_ethics_context` | set | Research context storage |

---

## GenServer Details

### PrismaticSuppression.DetectionCache

High-performance LRU cache for suppression detection results.

**Configuration**:
- Default TTL: 3,600 seconds (1 hour)
- Max Entries: 10,000
- Cleanup Interval: 60,000 ms

**API**:
```elixir
# Get cached value
{:ok, value} = DetectionCache.get(key)

# Store value with optional TTL
:ok = DetectionCache.put(key, value, ttl: 7200)

# Delete key
:ok = DetectionCache.delete(key)

# Clear all entries
:ok = DetectionCache.clear()

# Check existence
true | false = DetectionCache.exists?(key)

# Fetch or compute
value = DetectionCache.fetch(key, fn -> compute_value() end, ttl: 3600)

# Get statistics
%{
  entries: n,
  max_entries: m,
  memory_mb: mb,
  hit_rate: rate,
  total_accesses: total
} = DetectionCache.stats()
```

### PrismaticSuppression.AuditLogger

Immutable audit trail for all detection activities.

**API**:
```elixir
# Log an audit event (async)
:ok = AuditLogger.log(:detection, %{pattern: "erasure", confidence: 0.85}, %{context: "here"})

# Get recent entries
entries = AuditLogger.get_recent(100)

# Get entries by type
entries = AuditLogger.get_by_type(:detection)

# Get summary
%{
  total_entries: n,
  by_type: %{detection: count, ...},
  oldest: entry,
  newest: entry
} = AuditLogger.summary()
```

### PrismaticSuppression.EthicsMonitor

Continuous monitoring of ethical constraints.

**Configuration**:
- Check Interval: 30 seconds

**Validations Performed**:
1. No suppression capabilities exposed
2. Audit system active and running
3. Read-only mode enforced

**API**:
```elixir
# Get monitoring status
%{
  started_at: datetime,
  last_check: datetime,
  violation_count: n,
  status: :monitoring,
  uptime_seconds: s
} = EthicsMonitor.status()

# Force immediate check
:ok | {:error, reason} = EthicsMonitor.check_now()
```

---

## Core Modules

### PrismaticSuppression (Main API)

**Key Functions**:

```elixir
# Detect suppression in an epistemic system
{:ok, result} = PrismaticSuppression.detect_suppression(epistemic_system,
  depth: :deep,
  focus: [:visibility_reduction, :narrative_monopoly],
  threshold: 0.5
)

# Model how suppression would theoretically work
{:ok, model} = PrismaticSuppression.model_suppression(system, :narrative_monopoly,
  pathways: true,
  counterfactuals: true,
  defenses: true
)

# Analyze plurality health
{:ok, health} = PrismaticSuppression.analyze_plurality_loss(system,
  historical: true,
  recommendations: true
)

# Identify normalization patterns
{:ok, analysis} = PrismaticSuppression.identify_normalization(discourse,
  overton: true,
  hegemony: true,
  manufacturing: true
)

# Audit bifurcation visibility
{:ok, audit} = PrismaticSuppression.audit_bifurcation_visibility(system,
  depth: :comprehensive,
  historical: true,
  generate_trail: true
)

# Get version info
%{version: "0.1.0", mode: :research_only, ...} = PrismaticSuppression.version()

# Get supported suppression types
[:visibility_reduction, ...] = PrismaticSuppression.supported_suppression_types()
```

### Supported Suppression Types

| Type | Description |
|------|-------------|
| `:visibility_reduction` | Reduced visibility of alternatives |
| `:alternative_hiding` | Active hiding of alternative views |
| `:narrative_monopoly` | Single narrative dominance |
| `:bifurcation_erasure` | Removal of decision branch points |
| `:plurality_collapse` | Loss of epistemic diversity |
| `:normalization_pressure` | Pressure toward single "normal" |
| `:overton_manipulation` | Window of acceptable discourse manipulation |
| `:consensus_manufacturing` | Artificial consensus creation |

### PrismaticSuppression.Detector

Core suppression detection engine.

**API**:
```elixir
# Full detection
{:ok, result} = Detector.detect(system,
  depth: :deep,        # :surface | :standard | :deep
  focus: :all,         # :all | list of specific types
  threshold: 0.5,      # confidence threshold
  use_cache: true      # use cached results
)

# Detect hidden alternatives
{:ok, patterns} = Detector.detect_hidden_alternatives(system,
  visibility_threshold: 0.3
)

# Identify missing bifurcations
{:ok, patterns} = Detector.identify_missing_bifurcations(system)

# Analyze visibility asymmetry
{:ok, analysis} = Detector.analyze_visibility_asymmetry(system)
# Returns: %{patterns: [], overall_asymmetry: _, gini_coefficient: _}

# Detect narrative monopoly
{:ok, analysis} = Detector.detect_narrative_monopoly(system,
  monopoly_threshold: 0.7
)
# Returns: %{patterns: [], monopoly_detected: bool, plurality_score: _}
```

### PrismaticSuppression.Ethics

Ethics validation and research context management.

**API**:
```elixir
# Validate research context (required before operations)
:ok | {:error, reason} = Ethics.validate_research_context(%{
  purpose: :research | :defensive | :analysis | :detection | :academic,
  institution: "optional",
  ethics_approval: "optional",
  principal_investigator: "optional"
})

# Log operation
:ok = Ethics.log_operation(:detect_suppression, "description", %{metadata: "here"})

# Ensure read-only mode
:ok = Ethics.ensure_read_only_mode()

# Validate detection operation
:ok | {:error, reason} = Ethics.validate_detection_operation(
  :content_removal,
  "target description",
  pii_approved: false
)

# Get current research context
context | nil = Ethics.get_current_research_context()

# Get audit log
entries = Ethics.get_audit_log(limit: 100, since: datetime, operation: :type)

# Get statistics
%{
  has_research_context: bool,
  research_purpose: :research | nil,
  audit_entries: n
} = Ethics.get_stats()

# Clear research context (end of session)
:ok = Ethics.clear_research_context()

# Generate shutdown audit
{:ok, entry_id} = Ethics.generate_shutdown_audit()
```

**Valid Detection Operation Types**:
- `:content_removal`
- `:shadow_banning`
- `:algorithmic_demotion`
- `:search_delisting`
- `:platform_moderation`
- `:coordinated_reporting`
- `:legal_takedown`
- `:network_blocking`
- `:dns_filtering`
- `:topic_suppression`
- `:voice_silencing`
- `:reach_reduction`

---

## Configuration

```elixir
# config/config.exs
config :prismatic_suppression,
  detection_cache_ttl: 3_600,
  detection_cache_max_entries: 10_000,
  ethics_check_interval: 30_000,
  audit_retention_hours: 48,
  default_detection_threshold: 0.5
```

---

## Integration Points

| Module | Integration Purpose |
|--------|---------------------|
| `PrismaticBifurcation` | Bifurcation detection and analysis |
| `PrismaticDark` | Dark pattern analysis |
| `PrismaticEvil` | Adversarial epistemic patterns |
| `PrismaticBlackboard` | Shared epistemic state |
| `PrismaticDeduction` | Logical reasoning analysis |
| `PrismaticAudit` | Comprehensive audit trails |

---

## Testing

```bash
# Run all tests
mix test apps/prismatic_suppression/test

# Run specific test file
mix test apps/prismatic_suppression/test/prismatic_suppression_test.exs

# Run with coverage
mix test apps/prismatic_suppression/test --cover

# Run detection tests
mix test apps/prismatic_suppression/test --only detection

# Run ethics tests
mix test apps/prismatic_suppression/test --only ethics
```

---

## Type Specifications

```elixir
@type epistemic_system :: map()

@type detection_result :: %{
  suppression_detected: boolean(),
  patterns: [suppression_pattern()],
  confidence: float(),
  evidence: [evidence()],
  recommendations: [recommendation()]
}

@type suppression_pattern :: %{
  type: suppression_type(),
  severity: severity_level(),
  affected_bifurcations: [binary()],
  mechanism: String.t(),
  indicators: [indicator()]
}

@type suppression_type ::
  :visibility_reduction
  | :alternative_hiding
  | :narrative_monopoly
  | :bifurcation_erasure
  | :plurality_collapse
  | :normalization_pressure
  | :overton_manipulation
  | :consensus_manufacturing

@type severity_level :: :minimal | :low | :moderate | :high | :critical

@type plurality_health :: %{
  score: float(),
  diversity_index: float(),
  monopoly_risk: float(),
  plurality_trends: [trend()],
  recommendations: [recommendation()]
}

@type visibility_audit :: %{
  total_bifurcations: non_neg_integer(),
  visible_bifurcations: non_neg_integer(),
  hidden_bifurcations: non_neg_integer(),
  visibility_score: float(),
  transparency_metrics: map(),
  hidden_branch_details: [hidden_branch()],
  audit_trail: [audit_entry()]
}
```

---

## Safety Features

1. **Research-Only Mode**: No actual suppression capabilities implemented
2. **Forgetting Mechanism Absent**: Intentionally omitted to prevent misuse
3. **Read-Only Analysis**: Cannot modify external systems
4. **Continuous Monitoring**: EthicsMonitor validates every 30 seconds
5. **Complete Audit Trail**: All operations logged immutably
6. **Research Context Required**: Valid research purpose mandatory
7. **PII Detection**: Warns when targets may contain personal information

---

## File Structure

```
apps/prismatic_suppression/
+-- lib/
|   +-- prismatic_suppression.ex            # Main API module
|   +-- prismatic_suppression/
|       +-- application.ex                  # OTP Application
|       +-- audit.ex                        # Visibility auditing
|       +-- audit_logger.ex                 # GenServer: Audit trail
|       +-- detection_cache.ex              # GenServer: LRU cache
|       +-- detector.ex                     # Core detection engine
|       +-- ethics.ex                       # GenServer: Ethics validation
|       +-- ethics_monitor.ex               # GenServer: Continuous monitoring
|       +-- modeler.ex                      # Suppression modeling
|       +-- normalization.ex                # Normalization detection
|       +-- plurality_analyzer.ex           # Plurality health analysis
+-- test/
+-- mix.exs
```

---

## Quick Reference

```elixir
# Start application
{:ok, _pid} = Application.ensure_all_started(:prismatic_suppression)

# Establish research context (required)
:ok = PrismaticSuppression.Ethics.validate_research_context(%{
  purpose: :research,
  institution: "Research Lab"
})

# Basic detection
{:ok, result} = PrismaticSuppression.detect_suppression(%{
  bifurcations: [],
  interpretations: [%{id: "a"}, %{id: "b"}],
  narratives: [%{id: "main", strength: 0.9}],
  alternatives: [],
  visibility_data: %{}
})

# Check plurality health
{:ok, health} = PrismaticSuppression.analyze_plurality_loss(system)

# View audit trail
entries = PrismaticSuppression.AuditLogger.get_recent(50)

# Check ethics monitoring status
PrismaticSuppression.EthicsMonitor.status()

# End research session
:ok = PrismaticSuppression.Ethics.clear_research_context()
```

---

## Startup Sequence

1. **Validate ethical constraints** - Before any processes start
2. **Initialize audit logging** - AuditLogger must be operational
3. **Start ethics monitoring** - Continuous validation begins
4. **Start detection services** - Cache and registry initialized
5. **Log startup completion** - Audit trail records startup

## Shutdown Sequence

1. **Generate shutdown audit** - Final system state recorded
2. **Stop detection services** - Clean shutdown of GenServers
3. **Log shutdown completion** - Final audit entry

---

*Built for epistemic transparency. Operating in research-only mode.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
