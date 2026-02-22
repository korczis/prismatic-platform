# Canonical Orchestrator Migration Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-25
**Target Audience**: Development teams migrating to canonical orchestration

## Overview

This guide provides step-by-step instructions for migrating from imperative investigation workflows to the declarative canonical orchestrator pattern.

## Migration Benefits

### Before (Imperative)

```elixir
defmodule EmailInvestigation do
  def run(email) do
    # Manual orchestration
    session = create_session(email)

    # Sequential execution (hardcoded)
    osint_data = fetch_email_breaches(email)
    domain_info = fetch_domain_info(email)
    social_profiles = find_social_profiles(email)

    # Manual error handling
    analysis = case analyze_risk(osint_data, domain_info) do
      {:ok, result} -> result
      {:error, reason} ->
        log_error(reason)
        fallback_analysis()
    end

    # Manual storage
    store_osint(session.id, osint_data)
    store_analysis(session.id, analysis)

    # Manual reporting
    build_report(osint_data, analysis)
  end
end
```

**Problems**:
- **Hard to test**: Sequential execution tightly coupled
- **No parallelization**: Operations run sequentially even when independent
- **No replay**: Cannot reconstruct execution from storage
- **No lineage**: Hard to track data provenance
- **Manual error handling**: Each operation needs custom error logic
- **No visibility**: Cannot inspect pipeline before execution

### After (Declarative)

```elixir
defmodule EmailInvestigation do
  def run(email) do
    # Declarative orchestration
    Orchestrator.run(%{
      identifier: email,
      identifier_type: :email,
      priority: :high
    })
  end
end
```

**Benefits**:
✅ **Testable**: Pure functions, easy to mock
✅ **Automatic parallelization**: Independent tasks run concurrently
✅ **Replay capability**: Reconstruct execution from storage
✅ **Full lineage**: Session → Case → Plan → Artifacts
✅ **Unified error handling**: Tagged errors with context
✅ **Pipeline visibility**: Inspect IR Case before execution

## Migration Strategies

### Strategy 1: Greenfield (Recommended for New Features)

**When to use**: New investigation types, new features

**Steps**:
1. Define raw input format
2. Add IR Case generator
3. Add task DAG builder
4. Map operations to agents
5. Test

**Example**: Adding IP address investigation

```elixir
# 1. Define input format
input = %{
  identifier: "192.0.2.1",
  identifier_type: :ip_address,
  priority: :high
}

# 2. Add IR Case generator (in ir_case.ex)
defp generate_hypotheses(%{identifier_type: :ip_address}) do
  ["Investigate IP address reputation and ownership"]
end

# 3. Add task DAG builder
defp build_task_dag(%{identifier_type: :ip_address}, _entities) do
  [
    %{
      id: "task-ip-reputation",
      type: :osint,
      operation: :ip_reputation_check,
      dependencies: []
    },
    %{
      id: "task-ip-geolocation",
      type: :osint,
      operation: :ip_geolocation_lookup,
      dependencies: []
    },
    %{
      id: "task-risk-analysis",
      type: :analysis,
      operation: :ip_risk_assessment,
      dependencies: ["task-ip-reputation", "task-ip-geolocation"]
    }
  ]
end

# 4. Map operations to agents
defp operation_to_agent(:ip_reputation_check), do: "ip-intelligence-specialist"
defp operation_to_agent(:ip_geolocation_lookup), do: "geolocation-specialist"
defp operation_to_agent(:ip_risk_assessment), do: "risk-intelligence-commander"

# 5. Test
test "IP address investigation" do
  {:ok, result} = Orchestrator.run(%{
    identifier: "192.0.2.1",
    identifier_type: :ip_address,
    priority: :high
  })

  assert result.case.case_id
  assert result.plan.execution_strategy == :mixed  # Parallel + sequential
  assert length(result.artifacts) > 0
end
```

### Strategy 2: Wrapper (Adapt Existing Code)

**When to use**: Legacy code that works but needs canonical interface

**Steps**:
1. Identify existing workflow
2. Create adapter module
3. Map legacy inputs to canonical format
4. Convert canonical results to legacy format
5. Gradual migration

**Example**: Wrapping Czech business investigation

```elixir
defmodule CzechBusinessInvestigation do
  # Legacy function (keep for now)
  def run_legacy(ico) do
    # ... existing imperative code ...
  end

  # New canonical wrapper
  def run(ico) do
    # Convert to canonical format
    input = %{
      identifier: ico,
      identifier_type: :ico,
      priority: :high
    }

    case Orchestrator.run(input) do
      {:ok, canonical_result} ->
        # Convert back to legacy format
        to_legacy_format(canonical_result)

      {:error, reason} ->
        # Fallback to legacy implementation
        Logger.warning("Canonical orchestrator failed, falling back to legacy", reason: reason)
        run_legacy(ico)
    end
  end

  defp to_legacy_format(canonical_result) do
    %{
      session_id: canonical_result.session.id,
      business_data: extract_business_data(canonical_result.artifacts),
      risk_level: extract_risk_level(canonical_result.artifacts),
      timestamp: DateTime.utc_now()
    }
  end

  defp extract_business_data(artifacts) do
    artifacts
    |> Enum.find(&(&1.type == :osint_data))
    |> case do
      nil -> %{}
      artifact -> artifact.payload
    end
  end

  defp extract_risk_level(artifacts) do
    artifacts
    |> Enum.find(&(&1.type == :analysis))
    |> case do
      nil -> :unknown
      artifact -> artifact.payload.risk_level
    end
  end
end
```

**Benefits**:
- Zero-risk migration (fallback to legacy)
- Gradual adoption (can A/B test)
- Easy rollback (just remove wrapper)

### Strategy 3: Incremental Rewrite

**When to use**: Complex legacy workflows that need refactoring

**Steps**:
1. **Phase 1**: Analyze legacy workflow
2. **Phase 2**: Extract tasks from legacy code
3. **Phase 3**: Create canonical IR Case
4. **Phase 4**: Run side-by-side comparison
5. **Phase 5**: Switch to canonical (deprecate legacy)

**Example**: Multi-source OSINT investigation

```elixir
# PHASE 1: Analyze legacy workflow
defmodule LegacyOSINT do
  def investigate(target) do
    # Step 1: Google search
    google_results = GoogleSearch.search(target)

    # Step 2: Bing search
    bing_results = BingSearch.search(target)

    # Step 3: Social media (depends on Step 1+2)
    social_profiles = SocialMedia.find_profiles(google_results, bing_results)

    # Step 4: Aggregate
    aggregate_results(google_results, bing_results, social_profiles)
  end
end

# PHASE 2: Extract tasks
# Tasks:
# 1. Google search (independent)
# 2. Bing search (independent)
# 3. Social media lookup (depends on 1+2)
# 4. Aggregation (depends on 3)

# PHASE 3: Create canonical IR Case
defp build_task_dag(%{identifier_type: :osint_target}, _entities) do
  [
    %{id: "task-google", type: :osint, operation: :google_search, dependencies: []},
    %{id: "task-bing", type: :osint, operation: :bing_search, dependencies: []},
    %{
      id: "task-social",
      type: :osint,
      operation: :social_media_lookup,
      dependencies: ["task-google", "task-bing"]
    },
    %{
      id: "task-aggregate",
      type: :analysis,
      operation: :result_aggregation,
      dependencies: ["task-social"]
    }
  ]
end

# PHASE 4: Side-by-side comparison
def investigate_with_comparison(target) do
  # Run both implementations
  legacy_result = LegacyOSINT.investigate(target)

  {:ok, canonical_result} = Orchestrator.run(%{
    identifier: target,
    identifier_type: :osint_target
  })

  # Compare results
  comparison = compare_results(legacy_result, canonical_result)

  if comparison.identical do
    Logger.info("Results identical, canonical implementation verified")
  else
    Logger.warning("Results differ", differences: comparison.differences)
  end

  # Return canonical result (or legacy if comparison fails)
  canonical_result
end

# PHASE 5: Switch to canonical (after verification period)
def investigate(target) do
  Orchestrator.run(%{
    identifier: target,
    identifier_type: :osint_target
  })
end
```

### Strategy 4: Feature Flag Migration

**When to use**: High-risk production workflows

**Steps**:
1. Add feature flag
2. Route based on flag
3. Monitor metrics
4. Gradual rollout (1% → 10% → 50% → 100%)
5. Remove flag + legacy code

**Example**:

```elixir
defmodule EmailInvestigation do
  def run(email, opts \\ []) do
    if use_canonical?(email, opts) do
      run_canonical(email)
    else
      run_legacy(email)
    end
  end

  defp use_canonical?(email, opts) do
    # Explicit opt-in
    if Keyword.get(opts, :force_canonical), do: return true

    # Check feature flag
    case FeatureFlags.get(:canonical_orchestrator_email) do
      # Disabled globally
      {:ok, %{enabled: false}} -> false

      # Enabled with percentage rollout
      {:ok, %{enabled: true, rollout_percentage: percentage}} ->
        # Use email hash for consistent routing
        email_hash = :erlang.phash2(email, 100)
        email_hash < percentage

      # Enabled globally
      {:ok, %{enabled: true}} -> true

      # Default to legacy
      _ -> false
    end
  end

  defp run_canonical(email) do
    start = System.monotonic_time(:millisecond)

    result = Orchestrator.run(%{
      identifier: email,
      identifier_type: :email
    })

    duration = System.monotonic_time(:millisecond) - start

    # Emit metrics
    :telemetry.execute([:email_investigation, :canonical], %{duration: duration}, %{
      success: match?({:ok, _}, result)
    })

    result
  end

  defp run_legacy(email) do
    start = System.monotonic_time(:millisecond)

    result = LegacyEmailInvestigation.run(email)

    duration = System.monotonic_time(:millisecond) - start

    # Emit metrics
    :telemetry.execute([:email_investigation, :legacy], %{duration: duration}, %{
      success: true
    })

    result
  end
end
```

**Rollout Plan**:
```elixir
# Week 1: 1% rollout (testing)
FeatureFlags.update(:canonical_orchestrator_email, %{
  enabled: true,
  rollout_percentage: 1
})

# Week 2: 10% rollout (monitoring)
FeatureFlags.update(:canonical_orchestrator_email, %{
  enabled: true,
  rollout_percentage: 10
})

# Week 3: 50% rollout (confidence building)
FeatureFlags.update(:canonical_orchestrator_email, %{
  enabled: true,
  rollout_percentage: 50
})

# Week 4: 100% rollout (full migration)
FeatureFlags.update(:canonical_orchestrator_email, %{
  enabled: true,
  rollout_percentage: 100
})

# Week 5: Remove feature flag and legacy code
```

## Migration Checklist

### Pre-Migration

- [ ] Identify investigation workflow to migrate
- [ ] Document current implementation
- [ ] List all operations and dependencies
- [ ] Identify required agents
- [ ] Define success criteria
- [ ] Set up monitoring

### During Migration

- [ ] Create IR Case generator for identifier type
- [ ] Build task DAG template
- [ ] Map operations to agents
- [ ] Write unit tests
- [ ] Write integration tests
- [ ] Test edge cases
- [ ] Performance benchmark
- [ ] Security review

### Post-Migration

- [ ] Monitor error rates
- [ ] Monitor latency
- [ ] Compare results with legacy
- [ ] Update documentation
- [ ] Train team
- [ ] Archive legacy code
- [ ] Update deployment scripts

## Common Migration Patterns

### Pattern 1: Sequential → Mixed Execution

**Before**:
```elixir
def run(target) do
  step1 = operation_a(target)
  step2 = operation_b(step1)  # Depends on step1
  step3 = operation_c(target)  # Independent!
  step4 = combine(step2, step3)
  step4
end
```

**After**:
```elixir
defp build_task_dag(%{identifier_type: :my_type}, _entities) do
  [
    %{id: "task-a", operation: :operation_a, dependencies: []},
    %{id: "task-b", operation: :operation_b, dependencies: ["task-a"]},
    %{id: "task-c", operation: :operation_c, dependencies: []},  # Parallel!
    %{id: "task-d", operation: :combine, dependencies: ["task-b", "task-c"]}
  ]
end
```

**Benefit**: Tasks A and C run in parallel (50% faster)

### Pattern 2: Manual Error Handling → Automatic

**Before**:
```elixir
def run(target) do
  case fetch_data(target) do
    {:ok, data} ->
      case analyze(data) do
        {:ok, analysis} ->
          {:ok, analysis}
        {:error, reason} ->
          Logger.error("Analysis failed: #{reason}")
          {:error, :analysis_failed}
      end
    {:error, reason} ->
      Logger.error("Fetch failed: #{reason}")
      {:error, :fetch_failed}
  end
end
```

**After**:
```elixir
def run(target) do
  # Automatic error handling with tagged errors
  Orchestrator.run(%{identifier: target, identifier_type: :my_type})
end
```

**Benefit**: Unified error handling, automatic telemetry, better debugging

### Pattern 3: Manual Storage → Automatic Routing

**Before**:
```elixir
def run(target) do
  data = fetch_data(target)

  # Manual storage routing
  store_in_ets(data)          # Hot path
  store_in_postgresql(data)    # Audit trail
  store_in_meilisearch(data)   # Search index

  data
end
```

**After**:
```elixir
def run(target) do
  # Automatic intelligent routing
  {:ok, result} = Orchestrator.run(%{identifier: target, identifier_type: :my_type})
  # Artifacts automatically routed to ETS + PostgreSQL
  result
end
```

**Benefit**: Intelligent routing, no manual storage logic

## Testing Migration

### Before Migration: Legacy Tests

```elixir
defmodule LegacyEmailInvestigationTest do
  use ExUnit.Case

  test "email investigation returns data" do
    result = LegacyEmailInvestigation.run("test@example.com")
    assert result.breaches
    assert result.risk_level
  end
end
```

### After Migration: Canonical Tests

```elixir
defmodule CanonicalEmailInvestigationTest do
  use ExUnit.Case

  alias Prismatic.Orchestration.Canonical.Orchestrator

  test "email investigation via canonical orchestrator" do
    {:ok, result} = Orchestrator.run(%{
      identifier: "test@example.com",
      identifier_type: :email,
      priority: :high
    })

    # Verify pipeline execution
    assert result.session
    assert result.case
    assert result.plan
    assert result.artifacts

    # Verify artifacts
    osint_artifact = Enum.find(result.artifacts, &(&1.type == :osint_data))
    assert osint_artifact
    assert osint_artifact.payload.breaches

    analysis_artifact = Enum.find(result.artifacts, &(&1.type == :analysis))
    assert analysis_artifact
    assert analysis_artifact.payload.risk_level
  end

  test "replay capability" do
    {:ok, original} = Orchestrator.run(%{
      identifier: "test@example.com",
      identifier_type: :email
    })

    {:ok, replayed} = Orchestrator.replay(original.session.id)

    assert replayed.session.id == original.session.id
    assert replayed.case.case_id == original.case.case_id
  end

  test "parallel execution detection" do
    {:ok, result} = Orchestrator.run(%{
      identifier: "test@example.com",
      identifier_type: :email
    })

    # Verify execution strategy
    assert result.plan.execution_strategy in [:parallel, :mixed]
  end
end
```

### Comparison Tests (During Migration)

```elixir
defmodule MigrationComparisonTest do
  use ExUnit.Case

  test "canonical and legacy produce same results" do
    email = "test@example.com"

    # Run both implementations
    legacy_result = LegacyEmailInvestigation.run(email)

    {:ok, canonical_result} = Orchestrator.run(%{
      identifier: email,
      identifier_type: :email
    })

    # Extract comparable data
    legacy_breaches = legacy_result.breaches
    canonical_breaches = extract_breaches(canonical_result.artifacts)

    # Compare
    assert MapSet.new(legacy_breaches) == MapSet.new(canonical_breaches)
  end

  defp extract_breaches(artifacts) do
    artifacts
    |> Enum.find(&(&1.type == :osint_data))
    |> Map.get(:payload)
    |> Map.get(:breaches)
  end
end
```

## Performance Migration

### Before Migration: Benchmark Legacy

```bash
$ mix run scripts/benchmark/legacy_email_investigation.exs
Running benchmark...
Email investigation: 8432 ms (1 operation)
```

### After Migration: Benchmark Canonical

```bash
$ mix run scripts/benchmark/canonical_email_investigation.exs
Running benchmark...
Email investigation: 3210 ms (1 operation)
Speedup: 2.6x faster
Reason: Parallel execution of independent OSINT tasks
```

### Performance Comparison Script

```elixir
# scripts/benchmark/compare_investigations.exs

email = "test@example.com"

# Benchmark legacy
{legacy_time, _legacy_result} = :timer.tc(fn ->
  LegacyEmailInvestigation.run(email)
end)

# Benchmark canonical
{canonical_time, _canonical_result} = :timer.tc(fn ->
  Orchestrator.run(%{identifier: email, identifier_type: :email})
end)

# Report
IO.puts """
Legacy:    #{legacy_time / 1000} ms
Canonical: #{canonical_time / 1000} ms
Speedup:   #{legacy_time / canonical_time}x
"""
```

## Rollback Plan

### If Migration Fails

**Step 1: Identify Issue**
```elixir
# Check logs
grep "orchestration_failed" logs/production.log

# Check metrics
MetricsDashboard.show(:canonical_orchestrator_errors)
```

**Step 2: Disable Feature Flag**
```elixir
FeatureFlags.update(:canonical_orchestrator_email, %{enabled: false})
```

**Step 3: Verify Legacy Still Works**
```bash
mix test test/legacy/email_investigation_test.exs
```

**Step 4: Root Cause Analysis**
```elixir
# Analyze failed session
{:ok, session} = Session.load("sess-failed-123")
{:ok, artifacts} = Artifact.list_for_session("sess-failed-123")

# Check execution logs
session.metadata
artifacts
```

**Step 5: Fix + Re-deploy**

**Step 6: Re-enable Feature Flag (gradual rollout)**

## Migration Timeline Example

### Email Investigation Migration (4 weeks)

**Week 1: Preparation**
- [ ] Document legacy implementation
- [ ] Write canonical IR Case generator
- [ ] Create task DAG
- [ ] Map operations to agents
- [ ] Write tests (unit + integration)
- [ ] Benchmark performance

**Week 2: Testing**
- [ ] Deploy to staging
- [ ] Run comparison tests
- [ ] Performance validation
- [ ] Security review
- [ ] Fix issues
- [ ] Feature flag setup (1% rollout)

**Week 3: Gradual Rollout**
- [ ] Monitor 1% rollout (2 days)
- [ ] Increase to 10% rollout (2 days)
- [ ] Increase to 50% rollout (3 days)

**Week 4: Full Migration**
- [ ] Increase to 100% rollout
- [ ] Monitor for 3 days
- [ ] Mark legacy as deprecated
- [ ] Update documentation
- [ ] Remove feature flag
- [ ] Archive legacy code (1 week later)

## Success Metrics

### Key Performance Indicators

**Latency**:
- Target: ≤ legacy latency (or better)
- Measure: p50, p95, p99

**Error Rate**:
- Target: ≤ legacy error rate
- Measure: errors per 1000 requests

**Parallelization**:
- Target: ≥ 2x speedup for independent tasks
- Measure: execution time comparison

**Storage Efficiency**:
- Target: 100% artifacts persisted to dual storage
- Measure: artifact count in ETS vs PostgreSQL

### Monitoring Dashboard

```elixir
defmodule MigrationDashboard do
  def show_metrics do
    %{
      canonical_requests: count_canonical_requests(),
      legacy_requests: count_legacy_requests(),
      canonical_errors: count_canonical_errors(),
      legacy_errors: count_legacy_errors(),
      canonical_p95: latency_p95(:canonical),
      legacy_p95: latency_p95(:legacy),
      speedup: calculate_speedup()
    }
  end
end
```

## FAQ

**Q: Can I migrate incrementally?**
A: Yes! Use feature flags to gradually roll out canonical orchestrator while keeping legacy code.

**Q: What if canonical orchestrator is slower?**
A: Analyze task dependencies. Ensure independent tasks run in parallel. Check agent response times.

**Q: How do I handle custom operations?**
A: Add new operation types to IRCase and map to agents in PVMPlan.

**Q: Can I mix canonical and legacy?**
A: Yes! Use wrapper pattern to adapt canonical for legacy consumers.

**Q: What about existing sessions?**
A: Legacy sessions continue working. New sessions use canonical orchestrator.

**Q: How do I test migration?**
A: Run side-by-side comparison tests. Compare results for identical inputs.

**Q: What if I need to rollback?**
A: Disable feature flag. Legacy code still present and tested.

## Summary

**Migration Strategies**:
1. **Greenfield**: Best for new features
2. **Wrapper**: Adapt legacy with fallback
3. **Incremental**: Gradual rewrite with comparison
4. **Feature Flag**: High-risk production workflows

**Key Success Factors**:
- Thorough testing (unit + integration + comparison)
- Gradual rollout (1% → 10% → 50% → 100%)
- Monitoring (latency, errors, metrics)
- Rollback plan (feature flags + legacy code)

**Timeline**: 4-8 weeks per investigation type (prep → testing → rollout → cleanup)

---

*Last Updated: 2025-11-25*
*Version: 1.0.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
