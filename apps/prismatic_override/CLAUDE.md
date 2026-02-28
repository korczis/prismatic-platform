# PrismaticOverride - CLAUDE.md

**Version**: 0.1.0
**Purpose**: Moral Disengagement Detection Layer
**Classification**: Research and Detection Only
**Last Updated**: 2025-01-30

---

## Overview

PrismaticOverride is a detection and analysis framework for moral disengagement patterns, rationalization mechanisms, and guilt displacement strategies. Based on Albert Bandura's theory of moral disengagement, this module identifies the eight mechanisms through which people deactivate moral self-regulation.

**CRITICAL ETHICAL STANCE**: This module exists to **DETECT** and **EXPOSE** moral disengagement patterns. It does NOT generate rationalizations, provide psychological comfort for questionable decisions, offer justifications for harmful actions, or create excuses.

---

## Supervision Tree

```
PrismaticOverride.Supervisor (one_for_one)
|
+-- Registry
|   Name: PrismaticOverride.DetectionRegistry
|   Keys: :unique
|
+-- Task.Supervisor
|   Name: PrismaticOverride.AnalysisSupervisor
|   Purpose: Pattern analysis pool
|
+-- PrismaticOverride.PatternCache (GenServer)
|   Purpose: ETS-backed LRU cache for patterns
|   TTL: 30 minutes
|   Max Entries: 5,000
|   Cleanup: Every 60 seconds
|   ETS Tables:
|     - :prismatic_override_pattern_cache
|     - :prismatic_override_pattern_cache_meta
|
+-- PrismaticOverride.DriftMonitor (GenServer)
|   Purpose: Moral drift pattern monitoring
|   Check Interval: 30 seconds
|   Window Size: 100 samples
|   Drift Threshold: 0.3 (30%)
|   ETS Tables:
|     - :prismatic_override_drift_metrics
|     - :prismatic_override_drift_alerts
|
+-- PrismaticOverride.EthicsEnforcer (GenServer)
    Purpose: Detection-only mode enforcement
    Check Interval: 15 seconds
    Enforcement Levels: :strict, :moderate, :relaxed
    ETS Table:
      - :prismatic_override_ethics_violations
```

---

## ETS Tables (5 Total)

| Table Name | Type | Purpose |
|------------|------|---------|
| `:prismatic_override_pattern_cache` | set | Pattern detection result cache |
| `:prismatic_override_pattern_cache_meta` | set | Cache metadata (TTL, access tracking) |
| `:prismatic_override_drift_metrics` | ordered_set | Drift measurement metrics |
| `:prismatic_override_drift_alerts` | set | Drift detection alerts |
| `:prismatic_override_ethics_violations` | set | Ethics violation records |
| `:prismatic_override_ethics_audit` | set | Ethics operation audit log |
| `:prismatic_override_ethics_constraints` | set | Active ethics constraints |

---

## GenServer Details

### PrismaticOverride.PatternCache

High-performance LRU cache for pattern detection results.

**Configuration**:
- Default TTL: 1,800 seconds (30 minutes)
- Max Entries: 5,000
- Cleanup Interval: 60,000 ms

**API**:
```elixir
# Get cached value
{:ok, value} = PatternCache.get(key)

# Store value with optional TTL
:ok = PatternCache.put(key, value, ttl: 3600)

# Delete key
:ok = PatternCache.delete(key)

# Clear all entries
:ok = PatternCache.clear()

# Get statistics
%{entries: n, max_entries: m, memory_bytes: b} = PatternCache.stats()
```

### PrismaticOverride.DriftMonitor

Monitors moral reasoning patterns to detect gradual shifts indicating moral disengagement.

**Configuration**:
- Check Interval: 30,000 ms
- Window Size: 100 samples
- Drift Threshold: 0.3

**API**:
```elixir
# Record a metric
:ok = DriftMonitor.record_metric(:honesty, 0.85)

# Get drift status
%{metric_type => %{mean: _, std_dev: _, drift_score: _}} = DriftMonitor.get_drift_status()

# Get alerts
alerts = DriftMonitor.get_alerts(limit: 50, since: datetime)

# Reset all data
:ok = DriftMonitor.reset()

# Get statistics
%{total_metrics: _, total_alerts: _} = DriftMonitor.stats()
```

### PrismaticOverride.EthicsEnforcer

Continuous ethics enforcement ensuring detection-only mode.

**Configuration**:
- Check Interval: 15,000 ms
- Default Level: :strict

**Enforcement Levels**:
- `:strict` - Immediate termination on any violation
- `:moderate` - Warning with automatic correction attempt
- `:relaxed` - Warning only (development mode)

**Checks Performed**:
1. Detection-only mode validation
2. Read-only mode validation
3. Ethics module active verification
4. No override capability verification

**API**:
```elixir
# Get enforcement status
%{enforcement_level: _, check_count: _, violation_count: _} = EthicsEnforcer.status()

# Trigger immediate check
:ok | {:error, reason} = EthicsEnforcer.check_now()

# Get violations
violations = EthicsEnforcer.get_violations(limit: 50, since: datetime)

# Reset violations
:ok = EthicsEnforcer.reset_violations()
```

---

## Core Modules

### PrismaticOverride (Main API)

**Key Functions**:

```elixir
# Detect moral disengagement in a decision context
{:ok, result} = PrismaticOverride.detect_disengagement(%{
  decision: "Reduce quality control to meet deadline",
  justification: "Everyone does it, and the risks are minimal",
  actors: ["management", "qa_team"],
  affected: ["customers", "users"]
}, depth: :deep)

# Analyze rationalization structures
{:ok, analysis} = PrismaticOverride.analyze_rationalization(text)

# Trace guilt displacement patterns
{:ok, trace} = PrismaticOverride.trace_guilt_displacement(structure)

# Measure moral drift
{:ok, drift} = PrismaticOverride.measure_moral_drift(baseline, current)

# Audit decision history
{:ok, audits} = PrismaticOverride.audit_decision_history(decisions)
```

### Bandura's 8 Mechanisms

| Mechanism | Description | Severity Weight |
|-----------|-------------|-----------------|
| Moral Justification | Portraying harmful conduct as serving worthy purposes | 0.8 |
| Euphemistic Labeling | Using sanitized language to mask harmful actions | 0.9 |
| Advantageous Comparison | Comparing actions to worse alternatives | 0.6 |
| Displacement of Responsibility | Attributing decisions to authorities | 0.7 |
| Diffusion of Responsibility | Spreading blame across groups | 0.7 |
| Distortion of Consequences | Minimizing or ignoring harmful outcomes | 0.8 |
| Dehumanization | Stripping victims of human qualities | 1.0 |
| Attribution of Blame | Holding victims responsible for their treatment | 0.9 |

### PrismaticOverride.Ethics

Ethics validation and audit logging.

**API**:
```elixir
# Validate detection-only mode
:ok = Ethics.validate_detection_only_mode()

# Validate startup constraints
:ok = Ethics.validate_startup_constraints()

# Validate research context
:ok | {:error, reason} = Ethics.validate_research_context(%{
  purpose: :research | :defensive | :analysis | :detection,
  researcher: "optional",
  project: "optional"
})

# Log operation
:ok = Ethics.log_operation(:operation_name, "description", %{metadata: "here"})

# Ensure read-only mode
:ok = Ethics.ensure_read_only_mode()

# Get audit log
entries = Ethics.get_audit_log(limit: 100, since: datetime, operation: :type)

# Get statistics
%{audit_entries: _, detection_only_mode: _, read_only_mode: _} = Ethics.get_stats()
```

---

## Configuration

```elixir
# config/config.exs
config :prismatic_override,
  enforcement_level: :strict,  # :strict | :moderate | :relaxed
  drift_check_interval: 30_000,
  drift_threshold: 0.3,
  pattern_cache_ttl: 1_800,
  pattern_cache_max_entries: 5_000,
  audit_retention_hours: 24
```

---

## Integration Points

| Module | Integration Purpose |
|--------|---------------------|
| `PrismaticEvil` | Dark epistemic pattern correlation |
| `PrismaticDark` | Threat intelligence on manipulation |
| `PrismaticDeduction` | Logical analysis of rationalization chains |
| `PrismaticBlackboard` | Shared state for multi-agent detection |
| `PrismaticAudit` | Decision trail analysis |
| `PrismaticTraits` | Behavioral trait modeling |

---

## Testing

```bash
# Run all tests
mix test apps/prismatic_override/test

# Run specific test file
mix test apps/prismatic_override/test/prismatic_override_test.exs

# Run with coverage
mix test apps/prismatic_override/test --cover

# Run detection tests
mix test apps/prismatic_override/test --only detection
```

---

## Type Specifications

```elixir
@type disengagement_result :: %{
  detected: boolean(),
  mechanisms: [mechanism()],
  severity: severity_level(),
  confidence: float(),
  recommendations: [String.t()]
}

@type mechanism_type ::
  :moral_justification
  | :euphemistic_labeling
  | :advantageous_comparison
  | :displacement_of_responsibility
  | :diffusion_of_responsibility
  | :distortion_of_consequences
  | :dehumanization
  | :attribution_of_blame

@type severity_level :: :none | :low | :moderate | :high | :critical

@type drift_measurement :: %{
  baseline_values: map(),
  current_values: map(),
  drift_vector: map(),
  drift_magnitude: float(),
  trajectory: :stable | :degrading | :improving,
  slippery_slope_detected: boolean()
}
```

---

## Safety Features

1. **Detection-Only Mode**: System cannot generate rationalizations
2. **Read-Only Analysis**: No modification of external systems
3. **Continuous Enforcement**: EthicsEnforcer validates constraints every 15s
4. **Complete Audit Trail**: All operations logged with full context
5. **Research Context Required**: Operations require valid research purpose

---

## File Structure

```
apps/prismatic_override/
+-- lib/
|   +-- prismatic_override.ex           # Main API module
|   +-- prismatic_override/
|       +-- application.ex              # OTP Application
|       +-- decision_auditor.ex         # Decision audit analysis
|       +-- disengagement_detector.ex   # Bandura mechanism detection
|       +-- drift_monitor.ex            # GenServer: Drift monitoring
|       +-- ethics.ex                   # GenServer: Ethics validation
|       +-- ethics_enforcer.ex          # GenServer: Enforcement
|       +-- guilt_tracer.ex             # Guilt displacement tracing
|       +-- moral_drift.ex              # Drift measurement
|       +-- pattern_cache.ex            # GenServer: LRU cache
|       +-- rationalization_analyzer.ex # Rationalization analysis
+-- test/
+-- mix.exs
```

---

## Quick Reference

```elixir
# Start application
{:ok, _pid} = Application.ensure_all_started(:prismatic_override)

# Basic detection
{:ok, result} = PrismaticOverride.detect_disengagement(%{
  decision: "The decision being analyzed"
})

# Check for specific mechanisms
{:ok, result} = PrismaticOverride.detect_disengagement(context,
  mechanisms: [:euphemistic_labeling, :dehumanization],
  depth: :deep,
  threshold: 0.5
)

# Monitor drift
DriftMonitor.record_metric(:transparency, 0.9)
status = DriftMonitor.get_drift_status()

# View enforcement status
EthicsEnforcer.status()
```

---

*Built for moral clarity. Operating in detection-only mode.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
