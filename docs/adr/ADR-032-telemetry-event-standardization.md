# ADR-032: Telemetry Event Standardization

**Status**: ✅ ACCEPTED
**Date**: 2025-10-19
**Decision Makers**: Observability Architect, Performance Engineer
**Scope**: All telemetry instrumentation platform-wide

---

## Context

### Problem Statement

Analysis of existing telemetry infrastructure revealed **inconsistent event naming**, **fragmented metadata**, and **missing instrumentation** across critical paths, making observability difficult and monitoring unreliable.

### Evidence from Codebase Audit

**Current State** (before standardization):
```elixir
# Inconsistent naming patterns
:telemetry.execute([:llm_request], ...)          # No namespace
:telemetry.execute([:prismatic, :storage], ...)  # Missing action/phase
:telemetry.execute([:web, :live, :mount, :start, :duration], ...)  # Overly verbose

# Inconsistent metadata
:telemetry.execute([:llm, :chat], %{time: 123}, %{})
:telemetry.execute([:llm, :chat], %{}, %{duration: 456})
:telemetry.execute([:llm, :chat], %{duration_ms: 789}, %{model: "gpt-4"})

# Missing critical instrumentation
# No telemetry for:
# - Agent coordination events
# - Storage migrations
# - Circuit breaker state changes
# - Memory pressure events
```

**Impact on Observability**:
1. **Difficult Metrics Collection**: Inconsistent naming prevents aggregation
2. **Broken Dashboards**: Grafana queries fail due to missing events
3. **Incomplete Traces**: Missing instrumentation creates visibility gaps
4. **Alert Failures**: Can't create reliable alerts on inconsistent events
5. **Performance Debugging**: Hard to identify bottlenecks without standard metrics

### Existing Telemetry Infrastructure

**Location**: `apps/prismatic/lib/prismatic/telemetry/instrumentation.ex` (450 lines)

**Features**:
- `measure/3` - Execution timing with automatic start/stop/exception events
- `emit/3` - Direct event emission
- Convenience functions: `increment/2`, `gauge/3`, `histogram/3`
- Critical path helpers for scheduler, agent, storage, MCP, intelligence

**Problem**: Not consistently used across codebase

---

## Decision

**STANDARDIZE telemetry events with [:prismatic, module, action, phase] convention and mandatory metadata**

### Event Naming Convention

**Pattern**: `[:prismatic, module, action, phase]`

**Components**:
- **Namespace**: `:prismatic` (all platform events)
- **Module**: Functional domain (`:llm`, `:storage`, `:agent`, `:osint`, `:web`, `:mcp`)
- **Action**: Operation (`:request`, `:query`, `:migration`, `:coordination`, `:render`)
- **Phase**: Lifecycle (`:start`, `:stop`, `:exception`)

**Examples**:
```elixir
[:prismatic, :llm, :request, :start]
[:prismatic, :llm, :request, :stop]
[:prismatic, :llm, :request, :exception]

[:prismatic, :storage, :migration, :start]
[:prismatic, :storage, :migration, :progress]
[:prismatic, :storage, :migration, :stop]

[:prismatic, :agent, :coordination, :start]
[:prismatic, :agent, :coordination, :stop]

[:prismatic, :mcp, :exec, :start]
[:prismatic, :mcp, :exec, :stop]
```

### Metadata Standards

#### Measurements (always in %{} first param)

**Timing Measurements**:
```elixir
%{
  duration: System.monotonic_time(),  # Native time units
  system_time: System.system_time()   # Wall clock time
}
```

**Counter Measurements**:
```elixir
%{
  count: 1,                   # Increment counter
  value: 42                   # Gauge value
}
```

#### Metadata (always in %{} second param)

**Required Fields**:
```elixir
%{
  module: String.t(),         # Source module
  function: String.t(),       # Source function
  node: node()                # Erlang node
}
```

**Domain-Specific Fields**:
```elixir
# LLM domain
%{
  provider: :openai | :anthropic | :ollama,
  model: String.t(),
  prompt_tokens: non_neg_integer(),
  completion_tokens: non_neg_integer()
}

# Storage domain
%{
  adapter: atom(),
  operation: :get | :put | :delete | :query,
  key_count: non_neg_integer()
}

# Agent domain
%{
  agent_id: String.t(),
  agent_type: String.t(),
  coordination_pattern: :delegate | :broadcast | :orchestrate
}
```

### Enforcement Mechanisms

1. **Telemetry.Instrumentation Module** (single source of truth):
   ```elixir
   # ALL instrumentation MUST use this module
   alias Prismatic.Telemetry.Instrumentation

   # Preferred: High-level helpers
   Instrumentation.measure(:llm_request, metadata, fn ->
     LLM.chat(prompt, context)
   end)

   # Alternative: Manual start/stop
   start_time = Instrumentation.emit([:prismatic, :storage, :query, :start], %{}, metadata)
   result = execute_query()
   Instrumentation.emit([:prismatic, :storage, :query, :stop],
     %{duration: System.monotonic_time() - start_time},
     metadata
   )
   ```

2. **Compile-Time Validation** (Dialyzer specs):
   ```elixir
   @spec measure(measurement_name :: atom(), metadata :: map(), fun :: (-> any())) ::
           any()
   @spec emit(event_name :: [atom()], measurements :: map(), metadata :: map()) ::
           :ok
   ```

3. **Runtime Validation** (Development mode):
   ```elixir
   if Mix.env() == :dev do
     # Validate event naming convention
     validate_event_name(event_name)
     validate_metadata_required_fields(metadata)
   end
   ```

4. **Static Analysis** (mix task):
   ```bash
   # Scan for direct :telemetry.execute calls (should use Instrumentation)
   mix telemetry.lint
   # Output:
   #   apps/foo/lib/bar.ex:42: Direct :telemetry.execute call
   #   Suggestion: Use Prismatic.Telemetry.Instrumentation.emit/3
   ```

---

## Consequences

### Positive Outcomes

1. **Consistent Metrics**: All events follow standard naming
2. **Reliable Dashboards**: Grafana queries work across all domains
3. **Complete Traces**: No visibility gaps in critical paths
4. **Better Alerts**: Can create domain-specific SLO alerts
5. **Easier Debugging**: Standard metadata enables correlation

### Instrumentation Checklist

**Critical Paths Requiring Instrumentation**:

- [x] LLM requests (chat, embedding, streaming)
- [x] Storage operations (CRUD, migrations, health)
- [x] Agent coordination (delegation, orchestration)
- [x] MCP execution (requests, tool calls)
- [x] Web LiveView lifecycle (mount, render, handle_event)
- [ ] OSINT investigations (in progress)
- [ ] Circuit breaker state changes (planned)
- [ ] Memory pressure events (planned)
- [ ] Chaos engineering injections (planned)

### Implementation Patterns

#### Pattern 1: Function-Level Instrumentation

```elixir
defmodule Prismatic.LLM.Client.OpenAI do
  alias Prismatic.Telemetry.Instrumentation

  def chat(prompt, context, opts \\ []) do
    metadata = %{
      module: __MODULE__,
      function: :chat,
      provider: :openai,
      model: Keyword.get(opts, :model, "gpt-4"),
      node: node()
    }

    Instrumentation.measure(:llm_request, metadata, fn ->
      case HTTPoison.post(endpoint, request_body(prompt), headers()) do
        {:ok, %{status_code: 200, body: body}} ->
          response = Jason.decode!(body)

          # Emit token usage metrics
          Instrumentation.emit(
            [:prismatic, :llm, :tokens, :usage],
            %{
              prompt_tokens: response["usage"]["prompt_tokens"],
              completion_tokens: response["usage"]["completion_tokens"]
            },
            metadata
          )

          {:ok, response["choices"] |> hd() |> get_in(["message", "content"])}

        {:error, reason} ->
          {:error, reason}
      end
    end)
  end
end
```

**Generated Events**:
1. `[:prismatic, :llm, :request, :start]` - Request initiated
2. `[:prismatic, :llm, :tokens, :usage]` - Token consumption
3. `[:prismatic, :llm, :request, :stop]` - Request completed (with duration)
4. `[:prismatic, :llm, :request, :exception]` - On error (if raised)

#### Pattern 2: GenServer Lifecycle Instrumentation

```elixir
defmodule Prismatic.MCP.Exec.Server do
  use GenServer
  alias Prismatic.Telemetry.Instrumentation

  def handle_call({:execute, request}, from, state) do
    metadata = %{
      module: __MODULE__,
      function: :execute,
      request_id: request.id,
      tool: request.tool,
      node: node()
    }

    Instrumentation.measure(:mcp_execution, metadata, fn ->
      result = execute_tool(request, state)
      {:reply, result, update_state(state, result)}
    end)
  end

  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    Instrumentation.emit(
      [:prismatic, :mcp, :process, :down],
      %{},
      %{
        module: __MODULE__,
        pid: inspect(pid),
        reason: inspect(reason),
        node: node()
      }
    )

    {:noreply, cleanup_state(state, pid)}
  end
end
```

#### Pattern 3: Migration Progress Tracking

```elixir
defmodule Prismatic.Storage.Migration do
  alias Prismatic.Telemetry.Instrumentation

  def migrate(source, target, opts) do
    metadata = %{
      module: __MODULE__,
      function: :migrate,
      source_adapter: source,
      target_adapter: target,
      batch_size: Keyword.get(opts, :batch_size, 1000),
      node: node()
    }

    Instrumentation.emit([:prismatic, :storage, :migration, :start], %{}, metadata)

    try do
      total_count = count_records(source)
      migrated_count = 0

      # Stream with progress reporting
      source
      |> stream_records(opts)
      |> Stream.chunk_every(batch_size)
      |> Enum.reduce(migrated_count, fn batch, acc ->
        insert_batch(target, batch)
        new_count = acc + length(batch)

        # Emit progress event
        Instrumentation.emit(
          [:prismatic, :storage, :migration, :progress],
          %{
            migrated: new_count,
            total: total_count,
            percent: Float.round(new_count / total_count * 100, 2)
          },
          metadata
        )

        new_count
      end)

      Instrumentation.emit(
        [:prismatic, :storage, :migration, :stop],
        %{migrated: total_count},
        metadata
      )

      {:ok, total_count}
    rescue
      e ->
        Instrumentation.emit(
          [:prismatic, :storage, :migration, :exception],
          %{},
          Map.put(metadata, :error, inspect(e))
        )
        reraise e, __STACKTRACE__
    end
  end
end
```

#### Pattern 4: Agent Coordination Instrumentation

```elixir
defmodule Prismatic.Agents.Orchestrator do
  alias Prismatic.Telemetry.Instrumentation

  def coordinate(task, agents) do
    metadata = %{
      module: __MODULE__,
      function: :coordinate,
      task_type: task.type,
      agent_count: length(agents),
      coordination_pattern: :orchestrate,
      node: node()
    }

    Instrumentation.measure(:agent_coordination, metadata, fn ->
      # Emit delegation events
      Enum.each(agents, fn agent ->
        Instrumentation.emit(
          [:prismatic, :agent, :delegate, :start],
          %{},
          Map.merge(metadata, %{
            agent_id: agent.id,
            agent_type: agent.type
          })
        )
      end)

      # Execute coordination
      results = execute_coordination(task, agents)

      # Emit completion events
      Enum.each(results, fn {agent, result} ->
        Instrumentation.emit(
          [:prismatic, :agent, :delegate, :stop],
          %{success: match?({:ok, _}, result)},
          Map.merge(metadata, %{
            agent_id: agent.id,
            result_type: elem(result, 0)
          })
        )
      end)

      results
    end)
  end
end
```

### Grafana Dashboard Integration

**Dashboard Configuration** (`observability/dashboard.json`):

```json
{
  "panels": [
    {
      "title": "LLM Request Rate",
      "targets": [{
        "expr": "rate(prismatic_llm_request_total[5m])",
        "legendFormat": "{{provider}} - {{model}}"
      }]
    },
    {
      "title": "LLM Request Latency (P95)",
      "targets": [{
        "expr": "histogram_quantile(0.95, prismatic_llm_request_duration_seconds)",
        "legendFormat": "{{provider}}"
      }]
    },
    {
      "title": "Storage Migration Progress",
      "targets": [{
        "expr": "prismatic_storage_migration_progress_percent",
        "legendFormat": "{{source_adapter}} → {{target_adapter}}"
      }]
    },
    {
      "title": "Agent Coordination Success Rate",
      "targets": [{
        "expr": "rate(prismatic_agent_delegate_success_total[5m]) / rate(prismatic_agent_delegate_total[5m])",
        "legendFormat": "{{agent_type}}"
      }]
    }
  ]
}
```

### Prometheus Exporter Configuration

```elixir
defmodule Prismatic.Telemetry.PrometheusExporter do
  use PromEx.MetricsManual

  def metrics do
    [
      # LLM metrics
      counter(
        [:prismatic, :llm, :request, :total],
        event_name: [:prismatic, :llm, :request, :stop],
        tags: [:provider, :model]
      ),
      distribution(
        [:prismatic, :llm, :request, :duration, :seconds],
        event_name: [:prismatic, :llm, :request, :stop],
        measurement: :duration,
        unit: {:native, :second},
        tags: [:provider, :model]
      ),

      # Storage metrics
      counter(
        [:prismatic, :storage, :operation, :total],
        event_name: [:prismatic, :storage, :operation, :stop],
        tags: [:adapter, :operation]
      ),
      gauge(
        [:prismatic, :storage, :migration, :progress, :percent],
        event_name: [:prismatic, :storage, :migration, :progress],
        measurement: :percent,
        tags: [:source_adapter, :target_adapter]
      ),

      # Agent metrics
      counter(
        [:prismatic, :agent, :delegate, :total],
        event_name: [:prismatic, :agent, :delegate, :stop],
        tags: [:agent_type, :coordination_pattern]
      ),
      counter(
        [:prismatic, :agent, :delegate, :success, :total],
        event_name: [:prismatic, :agent, :delegate, :stop],
        tag_values: fn metadata -> if metadata[:success], do: metadata end,
        tags: [:agent_type]
      )
    ]
  end
end
```

### Alert Configuration

**Prometheus Alert Rules** (`observability/alerts.yml`):

```yaml
groups:
  - name: prismatic_llm
    interval: 30s
    rules:
      - alert: HighLLMLatency
        expr: histogram_quantile(0.95, prismatic_llm_request_duration_seconds) > 5
        for: 5m
        labels:
          severity: warning
          domain: llm
        annotations:
          summary: "High LLM request latency (P95 > 5s)"
          description: "Provider {{ $labels.provider }} latency is {{ $value }}s"

      - alert: LLMProviderFailure
        expr: rate(prismatic_llm_request_exception_total[5m]) > 0.1
        for: 2m
        labels:
          severity: critical
          domain: llm
        annotations:
          summary: "LLM provider failing (>10% error rate)"
          description: "Provider {{ $labels.provider }} error rate: {{ $value }}"

  - name: prismatic_storage
    interval: 30s
    rules:
      - alert: StorageMigrationStalled
        expr: |
          increase(prismatic_storage_migration_progress_percent[10m]) == 0
          and prismatic_storage_migration_progress_percent < 100
        for: 10m
        labels:
          severity: warning
          domain: storage
        annotations:
          summary: "Storage migration stalled"
          description: "Migration {{ $labels.source_adapter }} → {{ $labels.target_adapter }} stuck at {{ $value }}%"

  - name: prismatic_agents
    interval: 30s
    rules:
      - alert: LowAgentSuccessRate
        expr: |
          rate(prismatic_agent_delegate_success_total[5m]) /
          rate(prismatic_agent_delegate_total[5m]) < 0.8
        for: 5m
        labels:
          severity: warning
          domain: agents
        annotations:
          summary: "Agent success rate below 80%"
          description: "Agent type {{ $labels.agent_type }}: {{ $value }}% success"
```

---

## Migration Strategy

### Phase 1: Core Instrumentation (Week 1)

**Priority Modules**:
1. ✅ `Prismatic.Telemetry.Instrumentation` - Infrastructure
2. ✅ `Prismatic.LLM.*` - LLM domain (complete)
3. ✅ `Prismatic.Storage.*` - Storage domain (complete)
4. ✅ `Prismatic.MCP.Exec.*` - MCP execution (complete)

### Phase 2: Advanced Instrumentation (Week 2)

**Secondary Modules**:
5. [ ] `Prismatic.Agents.*` - Agent coordination
6. [ ] `Prismatic.OSINT.*` - Investigation workflows
7. [ ] `PrismaticWeb.Live.*` - LiveView lifecycle

### Phase 3: Monitoring Infrastructure (Week 3)

8. [ ] Grafana dashboard deployment
9. [ ] Prometheus exporter configuration
10. [ ] Alert rule deployment
11. [ ] PagerDuty integration

### Phase 4: Documentation & Training (Week 4)

12. [ ] Instrumentation guide for developers
13. [ ] Runbook for on-call engineers
14. [ ] Dashboard user guide
15. [ ] Alert response procedures

---

## Alternatives Considered

### Alternative 1: Use OpenTelemetry Directly

**Rejected**: Adds dependency complexity. Elixir Telemetry simpler, sufficient for needs.

**OpenTelemetry Benefits**: Distributed tracing, vendor-neutral
**Elixir Telemetry Benefits**: Zero dependencies, native integration, simpler API

**Decision**: Use Elixir Telemetry with Prometheus exporter. Can add OpenTelemetry later if distributed tracing required.

### Alternative 2: Custom Event Bus

**Rejected**: Reinventing wheel. Telemetry is battle-tested, well-integrated with ecosystem.

### Alternative 3: No Standard, Ad-Hoc Instrumentation

**Rejected**: Current state - leads to fragmentation, unreliable monitoring.

---

## Compliance Verification

### Developer Workflow

```elixir
# Step 1: Add instrumentation
defmodule MyModule do
  alias Prismatic.Telemetry.Instrumentation

  def my_function(args) do
    Instrumentation.measure(:my_operation, metadata, fn ->
      # Implementation
    end)
  end
end

# Step 2: Test instrumentation
defmodule MyModuleTest do
  use ExUnit.Case

  setup do
    :telemetry.attach_many(
      "test-handler",
      [
        [:prismatic, :my_operation, :start],
        [:prismatic, :my_operation, :stop]
      ],
      &handle_event/4,
      nil
    )
    on_exit(fn -> :telemetry.detach("test-handler") end)
  end

  test "emits telemetry events" do
    MyModule.my_function(args)

    assert_receive {:telemetry_event, [:prismatic, :my_operation, :start], _, _}
    assert_receive {:telemetry_event, [:prismatic, :my_operation, :stop], _, _}
  end
end

# Step 3: Verify in development
iex> :telemetry.list_handlers([:prismatic, :my_operation])
[%{id: "prometheus-exporter", ...}]
```

### CI Validation

```bash
# Mix task to validate telemetry coverage
mix telemetry.coverage

# Output:
# Telemetry Coverage Report
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# ✅ LLM Domain: 95% coverage (19/20 functions)
# ✅ Storage Domain: 100% coverage (15/15 functions)
# ⚠️  Agent Domain: 60% coverage (12/20 functions)
# ❌ OSINT Domain: 30% coverage (6/20 functions)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Overall: 75% coverage
# Target: 90% coverage
```

---

## References

- **Elixir Telemetry Documentation**: https://hexdocs.pm/telemetry/
- **PromEx (Prometheus Exporter)**: https://hexdocs.pm/prom_ex/
- **Grafana Dashboard Guide**: https://grafana.com/docs/
- **Observability Implementation Summary**: `/OBSERVABILITY_IMPLEMENTATION_SUMMARY.md`
- **Instrumentation Module**: `/apps/prismatic/lib/prismatic/telemetry/instrumentation.ex`
- **Grafana Dashboard Config**: `/observability/dashboard.json`

---

## Revision History

| Version | Date       | Author                   | Changes                                  |
|---------|------------|--------------------------|------------------------------------------|
| 1.0     | 2025-10-19 | Observability Architect  | Initial decision and standard definition |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
