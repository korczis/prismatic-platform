# Validation Orchestrator - Complete Documentation

## Overview

The Validation Orchestrator is a production-ready system for tri-modal validation combining three
complementary validation approaches:

- **Prolog** - Logical consistency via forward-chaining inference
- **Lean4** - Formal proof validation via type checking and tactics
- **Nabla** - Epistemic validation via belief strength and evidence quality

## Architecture

### System Components

```
┌─────────────────────────────────────────────────────────────┐
│                  Validation Orchestrator                     │
│                     (GenServer)                              │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │   Prolog     │  │    Lean4     │  │    Nabla     │     │
│  │   Adapter    │  │   Adapter    │  │   Adapter    │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
│         │                 │                 │               │
│         ▼                 ▼                 ▼               │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │   Circuit    │  │   Circuit    │  │   Circuit    │     │
│  │   Breaker    │  │   Breaker    │  │   Breaker    │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
│         │                 │                 │               │
│         ▼                 ▼                 ▼               │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │    Error     │  │    Error     │  │    Error     │     │
│  │   Recovery   │  │   Recovery   │  │   Recovery   │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
│                                                              │
└─────────────────────────────────────────────────────────────┘
                            │
                            ▼
                  ┌─────────────────┐
                  │  Policy Module  │
                  │  (Weighted      │
                  │   Confidence)   │
                  └─────────────────┘
```

### Key Features

#### 1. Parallel Execution

- Adapters run concurrently using `Task.async_stream`
- Maximum concurrency: 3 (one per adapter)
- Per-adapter timeout: 30 seconds
- Efficient resource utilization

#### 2. Self-Healing

- **Circuit Breakers**: Prevent cascading failures
  - States: `:closed`, `:open`, `:half_open`
  - Automatic opening after failure threshold
  - Automatic recovery attempts
- **Error Recovery**: Exponential backoff retry
  - Max retries: 3 per adapter
  - Strategy: Exponential backoff
  - Per-adapter failure tracking
- **Health Monitoring**: Real-time health status
  - Overall: `:healthy`, `:degraded`, `:critical`
  - Per-adapter: `:healthy`, `:degraded`, `:failing`, `:recovering`

#### 3. Weighted Confidence Aggregation

- Prolog: 35% weight (logical consistency)
- Lean4: 40% weight (formal proof)
- Nabla: 25% weight (epistemic validation)
- Policy-based calculation via `Prismatic.Validation.Policy`

#### 4. Telemetry & Observability

- Execution-level events
- Per-adapter performance metrics
- Circuit breaker state tracking
- Duration and confidence measurements

## API Reference

### REST API

#### Submit Validation Request

```http
POST /api/validation
Content-Type: application/json

{
  "investigation_id": "inv-123",
  "validation_type": "tri_modal",
  "inputs": {
    "prolog": {
      "facts": ["company(navigara, active)", "location(navigara, amsterdam)"],
      "rules": ["verified(X) :- company(X, active), location(X, Y)"],
      "query": "verified(navigara)"
    },
    "lean": {
      "theorem": "theorem navigara_verified (x : Nat) : x = x",
      "proof": "by refl"
    },
    "nabla": {
      "claim": "Investigator knows that Navigara is an active company",
      "evidence": ["company_registry", "website", "linkedin"],
      "belief_strength": 0.98,
      "justification": "strong"
    }
  }
}
```

**Response:**

```json
{
  "session_id": "val-1696789012345-0",
  "status": "queued",
  "message": "Validation request accepted and queued for processing"
}
```

#### Get Validation Result

```http
GET /api/validation/:session_id
```

**Response:**

```json
{
  "session_id": "val-1696789012345-0",
  "status": "completed",
  "overall_confidence": 0.92,
  "individual_results": {
    "prolog": {
      "status": "validated",
      "confidence": 0.95,
      "query_result": true,
      "execution_time_ms": 12
    },
    "lean": {
      "status": "validated",
      "confidence": 1.0,
      "proof_valid": true,
      "execution_time_ms": 45
    },
    "nabla": {
      "status": "validated",
      "confidence": 0.85,
      "epistemic_valid": true,
      "execution_time_ms": 8
    }
  },
  "metadata": {
    "investigation_id": "inv-123",
    "validation_type": "tri_modal",
    "execution_time_ms": 67,
    "timestamp": "2025-10-09T01:30:00.000000Z"
  }
}
```

#### List Active Sessions

```http
GET /api/validation/sessions/active
```

**Response:**

```json
{
  "sessions": [
    "val-1696789012345-0",
    "val-1696789012346-1"
  ],
  "count": 2
}
```

#### Health Check

```http
GET /api/validation/health/status
```

**Response:**

```json
{
  "status": "healthy",
  "active_sessions": 2,
  "total_sessions": 150,
  "adapter_states": {
    "prolog": "healthy",
    "lean": "healthy",
    "nabla": "healthy"
  },
  "circuit_breakers": {
    "prolog": "closed",
    "lean": "closed",
    "nabla": "closed"
  },
  "failure_counts": {
    "prolog": 0,
    "lean": 0,
    "nabla": 0
  }
}
```

### Elixir API

#### Starting the Orchestrator

```elixir
# In your application supervision tree
children = [
  Prismatic.Validation.Orchestrator
]

Supervisor.start_link(children, strategy: :one_for_one)
```

#### Submitting Validation Requests

```elixir
# Tri-modal validation (all three adapters)
request = %{
  investigation_id: "inv-123",
  validation_type: :tri_modal,
  inputs: %{
    prolog: %{
      facts: ["company(navigara, active)"],
      rules: ["verified(X) :- company(X, active)"],
      query: "verified(navigara)"
    },
    lean: %{
      theorem: "theorem navigara_verified (x : Nat) : x = x",
      proof: "by refl"
    },
    nabla: %{
      claim: "Investigator knows that Navigara is active",
      evidence: ["company_registry", "website"],
      belief_strength: 0.98,
      justification: "strong"
    }
  },
  options: []
}

{:ok, session_id} = Prismatic.Validation.Orchestrator.validate(request)
```

#### Single Adapter Validation

```elixir
# Prolog only
{:ok, session_id} = Prismatic.Validation.Orchestrator.validate(%{
  investigation_id: "inv-124",
  validation_type: :prolog_only,
  inputs: %{
    prolog: %{...}
  }
})

# Lean4 only
{:ok, session_id} = Prismatic.Validation.Orchestrator.validate(%{
  investigation_id: "inv-125",
  validation_type: :lean_only,
  inputs: %{
    lean: %{...}
  }
})

# Nabla only
{:ok, session_id} = Prismatic.Validation.Orchestrator.validate(%{
  investigation_id: "inv-126",
  validation_type: :nabla_only,
  inputs: %{
    nabla: %{...}
  }
})
```

#### Retrieving Results

```elixir
{:ok, result} = Prismatic.Validation.Orchestrator.get_result(session_id)

# Access individual adapter results
prolog_confidence = result.individual_results.prolog.confidence
lean_confidence = result.individual_results.lean.confidence
nabla_confidence = result.individual_results.nabla.confidence

# Access overall confidence
overall_confidence = result.overall_confidence

# Check execution time
execution_time = result.metadata.execution_time_ms
```

#### Health Monitoring

```elixir
{:ok, health} = Prismatic.Validation.Orchestrator.health()

# Check overall status
health.status # :healthy | :degraded | :critical

# Check adapter health
health.adapter_states.prolog # :healthy | :degraded | :failing | :recovering

# Check circuit breakers
health.circuit_breakers.prolog # :closed | :open | :half_open

# Check failure counts
health.failure_counts.prolog # integer
```

## Telemetry Events

### Execution Events

#### Start Event

```elixir
[:prismatic, :validation, :execution, :start]

# Measurements
%{system_time: integer()}

# Metadata
%{
  session_id: String.t(),
  investigation_id: String.t(),
  validation_type: atom()
}
```

#### Stop Event

```elixir
[:prismatic, :validation, :execution, :stop]

# Measurements
%{
  duration: integer(),           # microseconds
  execution_time_ms: integer()   # milliseconds
}

# Metadata
%{
  session_id: String.t(),
  investigation_id: String.t(),
  validation_type: atom(),
  status: atom(),
  overall_confidence: float(),
  adapters_run: integer(),
  prolog_status: atom(),
  lean_status: atom(),
  nabla_status: atom()
}
```

### Adapter Events

#### Adapter Start

```elixir
[:prismatic, :validation, :adapter, :start]

# Measurements
%{system_time: integer()}

# Metadata
%{adapter: atom()}  # :prolog | :lean | :nabla
```

#### Adapter Stop

```elixir
[:prismatic, :validation, :adapter, :stop]

# Measurements
%{duration: integer()}  # microseconds

# Metadata
%{
  adapter: atom(),
  status: atom(),
  confidence: float(),
  circuit_breaker: atom()
}
```

### Telemetry Handler Example

```elixir
defmodule MyApp.ValidationTelemetry do
  require Logger

  def handle_event([:prismatic, :validation, :execution, :stop], measurements, metadata, _config) do
    Logger.info("Validation completed",
      session_id: metadata.session_id,
      duration_ms: measurements.execution_time_ms,
      confidence: metadata.overall_confidence,
      status: metadata.status
    )
  end

  def handle_event([:prismatic, :validation, :adapter, :stop], measurements, metadata, _config) do
    Logger.info("Adapter execution completed",
      adapter: metadata.adapter,
      duration_us: measurements.duration,
      confidence: metadata.confidence,
      circuit_breaker: metadata.circuit_breaker
    )
  end
end

# Attach handlers
:telemetry.attach_many(
  "validation-telemetry-handler",
  [
    [:prismatic, :validation, :execution, :stop],
    [:prismatic, :validation, :adapter, :stop]
  ],
  &MyApp.ValidationTelemetry.handle_event/4,
  nil
)
```

## Deployment Guide

### Prerequisites

1. **Elixir 1.15+**
1. **Erlang/OTP 26+**
1. **PostgreSQL 14+** (for persistence)
1. **Phoenix 1.7+**

### Configuration

#### Production Config

```elixir
# config/prod.exs
config :prismatic, Prismatic.Validation.Orchestrator,
  adapter_timeout: 30_000,        # 30 seconds
  session_ttl: 300_000,            # 5 minutes
  max_retries: 3,
  retry_strategy: :exponential_backoff,
  circuit_breaker_threshold: 5,
  circuit_breaker_timeout: 60_000  # 1 minute
```

#### Telemetry Setup

```elixir
# lib/my_app/application.ex
def start(_type, _args) do
  # Attach telemetry handlers
  :telemetry.attach_many(
    "validation-metrics",
    [
      [:prismatic, :validation, :execution, :start],
      [:prismatic, :validation, :execution, :stop],
      [:prismatic, :validation, :adapter, :start],
      [:prismatic, :validation, :adapter, :stop]
    ],
    &MyApp.Telemetry.handle_event/4,
    nil
  )

  children = [
    # ... other children
    Prismatic.Validation.Orchestrator
  ]

  Supervisor.start_link(children, strategy: :one_for_one)
end
```

### Monitoring Setup

#### Prometheus Metrics

```elixir
defmodule MyApp.ValidationMetrics do
  use PromEx.Plugin

  @impl true
  def event_metrics(_opts) do
    [
      # Execution duration histogram
      distribution(
        "validation.execution.duration.milliseconds",
        event_name: [:prismatic, :validation, :execution, :stop],
        measurement: :execution_time_ms,
        description: "Validation execution duration",
        tags: [:validation_type, :status],
        unit: {:native, :millisecond}
      ),

      # Adapter duration histogram
      distribution(
        "validation.adapter.duration.microseconds",
        event_name: [:prismatic, :validation, :adapter, :stop],
        measurement: :duration,
        description: "Adapter execution duration",
        tags: [:adapter, :status],
        unit: {:native, :microsecond}
      ),

      # Confidence gauge
      last_value(
        "validation.confidence",
        event_name: [:prismatic, :validation, :execution, :stop],
        measurement: fn %{overall_confidence: conf} -> conf end,
        description: "Overall validation confidence"
      ),

      # Circuit breaker counter
      counter(
        "validation.circuit_breaker.opens",
        event_name: [:prismatic, :validation, :adapter, :stop],
        measurement: fn %{circuit_breaker: cb} ->
          if cb == :open, do: 1, else: 0
        end,
        description: "Circuit breaker open events",
        tags: [:adapter]
      )
    ]
  end
end
```

#### Grafana Dashboard

Example Grafana queries:

```promql
# P95 validation latency
histogram_quantile(0.95,
  rate(validation_execution_duration_milliseconds_bucket[5m])
)

# Adapter success rate
sum(rate(validation_adapter_duration_microseconds_count{status="validated"}[5m]))
/
sum(rate(validation_adapter_duration_microseconds_count[5m]))

# Circuit breaker open rate
rate(validation_circuit_breaker_opens[5m])
```

### Health Checks

#### Kubernetes Liveness Probe

```yaml
livenessProbe:
  httpGet:
    path: /api/validation/health/status
    port: 4000
  initialDelaySeconds: 30
  periodSeconds: 10
  timeoutSeconds: 5
  failureThreshold: 3
```

#### Application Health Check

```elixir
defmodule MyApp.HealthCheck do
  def check_validation_orchestrator do
    case Prismatic.Validation.Orchestrator.health() do
      {:ok, %{status: :healthy}} -> :ok
      {:ok, %{status: :degraded}} -> {:warning, "Validation system degraded"}
      {:ok, %{status: :critical}} -> {:error, "Validation system critical"}
      {:error, reason} -> {:error, reason}
    end
  end
end
```

## Performance Tuning

### Adapter Timeout Adjustment

```elixir
# Increase timeout for complex validations
@adapter_timeout 60_000  # 60 seconds
```

### Concurrency Settings

```elixir
# Adjust max concurrency based on CPU cores
Task.async_stream(adapters, fn adapter ->
  execute_adapter(adapter, ...)
end,
  max_concurrency: System.schedulers_online(),
  timeout: @adapter_timeout
)
```

### Session Cleanup

```elixir
# Adjust session TTL based on memory constraints
@session_ttl 600_000  # 10 minutes for high-memory systems
@session_ttl 180_000  # 3 minutes for low-memory systems
```

## Troubleshooting

### Circuit Breaker Stuck Open

**Symptom**: Adapter circuit breaker remains open

**Solution**:

1. Check adapter logs for root cause
1. Verify adapter dependencies are healthy
1. Manually reset circuit breaker if needed

```elixir
# Health status shows open circuit
{:ok, health} = Orchestrator.health()
health.circuit_breakers.prolog # :open

# Check failure count
health.failure_counts.prolog # > threshold

# Wait for automatic recovery or restart orchestrator
```

### High Latency

**Symptom**: Validation requests taking > 30 seconds

**Solution**:

1. Check telemetry for slow adapter
1. Optimize adapter implementation
1. Increase timeout if legitimately complex

```elixir
# Check telemetry
:telemetry.execute([:prismatic, :validation, :adapter, :stop],
  %{duration: 50_000_000},  # 50 seconds in microseconds
  %{adapter: :prolog}
)

# Investigate Prolog adapter
```

### Memory Leaks

**Symptom**: Increasing memory usage over time

**Solution**:

1. Check session cleanup is working
1. Reduce session TTL
1. Monitor session count

```elixir
{:ok, health} = Orchestrator.health()
health.active_sessions # Should not grow unbounded
```

## Best Practices

### 1. Input Validation

Always validate inputs before submission:

```elixir
def validate_inputs(inputs) do
  with {:ok, _} <- validate_prolog_input(inputs[:prolog]),
       {:ok, _} <- validate_lean_input(inputs[:lean]),
       {:ok, _} <- validate_nabla_input(inputs[:nabla]) do
    {:ok, inputs}
  end
end
```

### 2. Confidence Thresholds

Set appropriate confidence thresholds:

```elixir
def assess_validation_result(result) do
  cond do
    result.overall_confidence >= 0.95 -> :highly_confident
    result.overall_confidence >= 0.80 -> :confident
    result.overall_confidence >= 0.60 -> :moderately_confident
    true -> :low_confidence
  end
end
```

### 3. Error Handling

Always handle validation errors:

```elixir
case Orchestrator.validate(request) do
  {:ok, session_id} ->
    # Poll for result
    result = wait_for_result(session_id)
    handle_result(result)

  {:error, reason} ->
    Logger.error("Validation submission failed: #{inspect(reason)}")
    handle_error(reason)
end
```

### 4. Monitoring

Monitor all critical metrics:

- Validation latency (P50, P95, P99)
- Success/failure rates per adapter
- Circuit breaker state transitions
- Confidence distribution
- Session count trends

## Examples

### Complete Workflow Example

```elixir
defmodule MyApp.ValidationWorkflow do
  alias Prismatic.Validation.Orchestrator

  def validate_company(company_data) do
    # 1. Prepare validation request
    request = build_validation_request(company_data)

    # 2. Submit for validation
    {:ok, session_id} = Orchestrator.validate(request)

    # 3. Wait for completion (with timeout)
    result = poll_for_result(session_id, max_attempts: 10)

    # 4. Assess confidence
    assessment = assess_result(result)

    # 5. Take action based on assessment
    case assessment do
      :highly_confident ->
        approve_automatically(company_data, result)
      :confident ->
        flag_for_review(company_data, result)
      :low_confidence ->
        reject_with_reason(company_data, result)
    end
  end

  defp build_validation_request(company_data) do
    %{
      investigation_id: company_data.id,
      validation_type: :tri_modal,
      inputs: %{
        prolog: build_prolog_input(company_data),
        lean: build_lean_input(company_data),
        nabla: build_nabla_input(company_data)
      }
    }
  end

  defp poll_for_result(session_id, opts) do
    max_attempts = Keyword.get(opts, :max_attempts, 10)
    interval = Keyword.get(opts, :interval, 1000)

    Enum.reduce_while(1..max_attempts, nil, fn attempt, _acc ->
      case Orchestrator.get_result(session_id) do
        {:ok, result} when result.status == :completed ->
          {:halt, result}
        {:ok, _result} ->
          Process.sleep(interval)
          {:cont, nil}
        {:error, :not_found} when attempt < max_attempts ->
          Process.sleep(interval)
          {:cont, nil}
        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
  end

  defp assess_result(result) do
    cond do
      result.overall_confidence >= 0.95 -> :highly_confident
      result.overall_confidence >= 0.70 -> :confident
      true -> :low_confidence
    end
  end
end
```

## Additional Resources

- [Prolog Adapter Documentation](../apps/prismatic/lib/prismatic/validation/adapters/reference_prolog_adapter.ex)
- [Lean4 Adapter Documentation](../apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter.ex)
- [Nabla Adapter Documentation](../apps/prismatic/lib/prismatic/validation/adapters/reference_nabla_adapter.ex)
- [Policy Module Documentation](../apps/prismatic/lib/prismatic/validation/policy.ex)
- [Error Recovery Documentation](../apps/prismatic/lib/prismatic/agents/validation/error_recovery.ex)

## License

Copyright © 2025 Prismatic Platform

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
