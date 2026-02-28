# Orchestrator API Reference

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [Main Entry Point](#main-entry-point)
2. [Request Formats](#request-formats)
3. [Response Formats](#response-formats)
4. [Error Handling](#error-handling)
5. [Session API](#session-api)
6. [Job API](#job-api)
7. [Artifact API](#artifact-api)
8. [Event API](#event-api)
9. [Monitoring API](#monitoring-api)
10. [Examples](#examples)

---

## Main Entry Point

### `Orchestrator.dispatch/1`

**Description**: Single entry point for all orchestration requests. Executes deterministic, auditable orchestration pipeline with complete event logging and replay capability.

**Signature**:
```elixir
@spec dispatch(request :: map()) ::
  {:ok, %{session: Session.t(), jobs: [Job.t()], artifacts: [Artifact.t()]}} |
  {:error, term()}
```

**Parameters**:
- `request` (map, required): Orchestration request with type, payload, and context

**Returns**:
- `{:ok, result}` - Successful execution with session, jobs, and artifacts
- `{:error, reason}` - Execution failed with error reason

**Example**:
```elixir
request = %{
  type: "ir_analysis",
  payload: %{target: "example.com", analysis_depth: :deep},
  context: %{user: "analyst", priority: :high}
}

{:ok, result} = Orchestrator.dispatch(request)
```

---

## Request Formats

### Base Request Structure

All requests must include:

```elixir
%{
  type: String.t(),      # Required - Request type
  payload: map(),        # Required - Request payload
  context: map()         # Required - Execution context
}
```

### IR Analysis Request

```elixir
%{
  type: "ir_analysis",
  payload: %{
    target: String.t(),                      # Required - Target entity (domain, email, IP, etc.)
    analysis_depth: :shallow | :standard | :deep,  # Optional - Default: :standard
    sources: [atom()],                       # Optional - Data sources to use
    options: keyword()                       # Optional - Additional options
  },
  context: %{
    user: String.t(),                        # Required - User identifier
    priority: :low | :normal | :high | :urgent,  # Optional - Default: :normal
    request_id: String.t(),                  # Optional - Request tracking ID
    metadata: map()                          # Optional - Additional metadata
  }
}
```

**Example**:
```elixir
%{
  type: "ir_analysis",
  payload: %{
    target: "suspicious-domain.com",
    analysis_depth: :deep,
    sources: [:threat_intel, :reputation, :whois]
  },
  context: %{
    user: "security_analyst",
    priority: :high,
    request_id: "req-12345"
  }
}
```

### PVM Workflow Request

```elixir
%{
  type: "pvm_workflow",
  payload: %{
    workflow_definition: map(),              # Required - Workflow structure
    input_data: map(),                       # Required - Input data for workflow
    execution_options: keyword()             # Optional - Execution configuration
  },
  context: %{
    user: String.t(),                        # Required - User identifier
    priority: :low | :normal | :high | :urgent,  # Optional - Default: :normal
    workflow_id: String.t()                  # Optional - Workflow tracking ID
  }
}
```

**Example**:
```elixir
%{
  type: "pvm_workflow",
  payload: %{
    workflow_definition: %{
      name: "threat_analysis",
      steps: [
        %{name: "validate", type: :validation},
        %{name: "analyze", type: :analysis},
        %{name: "report", type: :reporting}
      ]
    },
    input_data: %{target: "example.com"}
  },
  context: %{
    user: "workflow_engine",
    priority: :normal
  }
}
```

### Hybrid Execution Request

```elixir
%{
  type: "hybrid_execution",
  payload: %{
    ir_config: map(),                        # Required - IR analysis configuration
    pvm_config: map(),                       # Required - PVM workflow configuration
    integration_strategy: atom()             # Optional - How to integrate IR+PVM
  },
  context: %{
    user: String.t(),                        # Required
    priority: atom(),                        # Optional
    execution_mode: :sequential | :parallel  # Optional - Default: :sequential
  }
}
```

**Example**:
```elixir
%{
  type: "hybrid_execution",
  payload: %{
    ir_config: %{target: "example.com", depth: :deep},
    pvm_config: %{workflow: "threat_analysis"},
    integration_strategy: :ir_feeds_pvm
  },
  context: %{
    user: "advanced_analyst",
    priority: :urgent,
    execution_mode: :sequential
  }
}
```

---

## Response Formats

### Success Response

```elixir
{:ok, %{
  session: %Session{
    id: String.t(),                          # UUID v7 session identifier
    status: :completed | :failed,            # Final session status
    sequence: non_neg_integer(),             # Global session sequence
    job_count: non_neg_integer(),            # Number of jobs executed
    artifact_count: non_neg_integer(),       # Number of artifacts created
    created_at: DateTime.t(),                # Session creation timestamp
    completed_at: DateTime.t() | nil,        # Session completion timestamp
    metadata: map(),                         # Session metadata
    context: map()                           # Original request context
  },
  jobs: [
    %Job{
      id: String.t(),                        # UUID v7 job identifier
      session_id: String.t(),                # Parent session ID
      seq: pos_integer(),                    # Job sequence within session
      type: atom(),                          # Job type (:ir_execution, :pvm_execution, etc.)
      status: :completed | :failed,          # Job status
      started_at: DateTime.t() | nil,        # Job start timestamp
      completed_at: DateTime.t() | nil,      # Job completion timestamp
      result: map() | nil,                   # Job result data
      payload: map(),                        # Original job payload
      priority: atom(),                      # Job priority
      error: term() | nil                    # Error (if failed)
    },
    # ... more jobs
  ],
  artifacts: [
    %Artifact{
      id: String.t(),                        # UUID v7 artifact identifier
      job_id: String.t(),                    # Parent job ID
      seq: pos_integer(),                    # Artifact sequence within job
      type: atom(),                          # Artifact type (:ir_result, :pvm_result, etc.)
      checksum: String.t(),                  # SHA-256 checksum
      data: map(),                           # Artifact data
      metadata: map(),                       # Artifact metadata
      created_at: DateTime.t()               # Creation timestamp
    },
    # ... more artifacts
  ]
}}
```

### Complete Response Example

```elixir
{:ok, %{
  session: %Session{
    id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
    status: :completed,
    sequence: 0,
    job_count: 3,
    artifact_count: 5,
    created_at: ~U[2025-11-26 10:00:00.000Z],
    completed_at: ~U[2025-11-26 10:00:15.000Z],
    metadata: %{
      type: "ir_analysis",
      request_size: 1234
    },
    context: %{
      user: "analyst",
      priority: :high,
      request_id: "req-12345"
    }
  },
  jobs: [
    %Job{
      id: "01JD5GH8L9Q3N4P5R6S7T8U9V0",
      session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
      seq: 1,
      type: :data_collection,
      status: :completed,
      started_at: ~U[2025-11-26 10:00:01.000Z],
      completed_at: ~U[2025-11-26 10:00:05.000Z],
      result: %{sources: ["threat_intel", "reputation"]},
      payload: %{target: "example.com"},
      priority: :high
    },
    %Job{
      id: "01JD5GH8L9Q3N4P5R6S7T8U9V1",
      session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
      seq: 2,
      type: :ir_execution,
      status: :completed,
      started_at: ~U[2025-11-26 10:00:05.000Z],
      completed_at: ~U[2025-11-26 10:00:12.000Z],
      result: %{
        analysis: %{
          entities: [
            %{type: "domain", value: "example.com", confidence: 0.95}
          ],
          relationships: [
            %{from: "domain", to: "ip", type: "resolves_to"}
          ]
        }
      },
      payload: %{target: "example.com"},
      priority: :high
    },
    %Job{
      id: "01JD5GH8L9Q3N4P5R6S7T8U9V2",
      session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
      seq: 3,
      type: :result_synthesis,
      status: :completed,
      started_at: ~U[2025-11-26 10:00:12.000Z],
      completed_at: ~U[2025-11-26 10:00:15.000Z],
      result: %{report: "Comprehensive analysis complete"},
      payload: %{},
      priority: :high
    }
  ],
  artifacts: [
    %Artifact{
      id: "01JD5GH9M0R4O5P6S7T8U9V0W1",
      job_id: "01JD5GH8L9Q3N4P5R6S7T8U9V1",
      seq: 1,
      type: :ir_result,
      checksum: "sha256:a3f2e1d0c9b8a7f6e5d4c3b2a1f0e9d8",
      data: %{
        analysis: %{
          entities: [%{type: "domain", value: "example.com"}],
          relationships: [%{from: "domain", to: "ip"}]
        }
      },
      metadata: %{session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9"},
      created_at: ~U[2025-11-26 10:00:12.000Z]
    }
    # ... more artifacts
  ]
}}
```

---

## Error Handling

### Error Response Format

```elixir
{:error, reason}
```

### Error Types

#### 1. Validation Errors

**Error**: `{:invalid_request, {:missing_keys, keys}}`

**Cause**: Required request keys missing

**Example**:
```elixir
{:error, {:invalid_request, {:missing_keys, [:type, :payload]}}}
```

**Resolution**: Ensure request includes `type`, `payload`, and `context` keys

#### 2. IR Execution Errors

**Error**: `{:ir_execution_failed, reason}`

**Cause**: IR Engine processing failed

**Example**:
```elixir
{:error, {:ir_execution_failed, :timeout}}
```

**Resolution**: Check IR Engine logs, verify payload validity, retry with increased timeout

#### 3. PVM Execution Errors

**Error**: `{:pvm_execution_failed, reason}`

**Cause**: PVM workflow execution failed

**Example**:
```elixir
{:error, {:pvm_execution_failed, {:step_failed, "validate_input"}}}
```

**Resolution**: Check workflow definition, verify input data, review PVM logs

#### 4. Circuit Breaker Errors

**Error**: `:circuit_open`

**Cause**: Circuit breaker tripped due to repeated failures

**Example**:
```elixir
{:error, :circuit_open}
```

**Resolution**: Wait for circuit breaker reset (5 minutes), check system health

#### 5. Retry Exhausted Errors

**Error**: `{:max_retries_exceeded, last_error}`

**Cause**: All retry attempts failed

**Example**:
```elixir
{:error, {:max_retries_exceeded, :network_timeout}}
```

**Resolution**: Review last error, check system resources, manual intervention required

### Error Handling Pattern

```elixir
case Orchestrator.dispatch(request) do
  {:ok, result} ->
    # Success path
    process_result(result)

  {:error, {:invalid_request, {:missing_keys, keys}}} ->
    Logger.error("Invalid request - missing keys: #{inspect(keys)}")
    {:error, :validation_failed}

  {:error, {:ir_execution_failed, reason}} ->
    Logger.error("IR execution failed: #{inspect(reason)}")
    notify_ops_team(reason)
    {:error, :execution_failed}

  {:error, :circuit_open} ->
    Logger.warning("Circuit breaker open - service degraded")
    schedule_retry(request, delay: :timer.minutes(5))

  {:error, {:max_retries_exceeded, last_error}} ->
    Logger.error("Max retries exceeded: #{inspect(last_error)}")
    create_incident(last_error)
    {:error, :failed_permanently}

  {:error, reason} ->
    Logger.error("Unexpected error: #{inspect(reason)}")
    capture_exception(reason)
    {:error, :unknown_error}
end
```

---

## Session API

### `Session.new/3`

**Description**: Create new session with deterministic UUID v7 identifier.

**Signature**:
```elixir
@spec new(request :: map(), metadata :: map(), context :: map()) :: Session.t()
```

**Example**:
```elixir
session = Session.new(request, metadata, context)
# => %Session{id: "01JD5GH7K8P2M3N4Q5R6S7T8U9", ...}
```

---

## Job API

### `Job.new/4`

**Description**: Create new job with sequential ordering.

**Signature**:
```elixir
@spec new(session_id :: String.t(), seq :: pos_integer(), type :: atom(), payload :: map()) :: Job.t()
```

**Example**:
```elixir
job = Job.new(session_id, 1, :ir_execution, payload)
# => %Job{id: "01JD5GH8L9Q3N4P5R6S7T8U9V0", seq: 1, ...}
```

---

## Artifact API

### `Artifact.new/5`

**Description**: Create artifact with SHA-256 checksum.

**Signature**:
```elixir
@spec new(job_id :: String.t(), seq :: pos_integer(), type :: atom(), data :: map(), metadata :: map()) :: Artifact.t()
```

**Example**:
```elixir
artifact = Artifact.new(job_id, 1, :ir_result, data, metadata)
# => %Artifact{id: "...", checksum: "sha256:...", ...}
```

### `Artifact.verify_checksum?/1`

**Description**: Verify artifact data integrity using checksum.

**Signature**:
```elixir
@spec verify_checksum?(artifact :: Artifact.t()) :: boolean()
```

**Example**:
```elixir
true = Artifact.verify_checksum?(artifact)
```

---

## Event API

### `EventWriter.write_event/3`

**Description**: Write event to append-only log with PUEL integration.

**Signature**:
```elixir
@spec write_event(event_type :: atom(), session_id :: String.t(), data :: map()) :: :ok
```

**Example**:
```elixir
EventWriter.write_event(:session_started, session_id, %{
  metadata: session.metadata,
  context: session.context
})
```

### `EventWriter.get_event_count/1`

**Description**: Get total event count for session.

**Signature**:
```elixir
@spec get_event_count(session_id :: String.t()) :: non_neg_integer()
```

**Example**:
```elixir
count = EventWriter.get_event_count(session_id)  # => 25
```

---

## Monitoring API

### `BlackboardFrames.get_session_frames/1`

**Description**: Get all frames for a session.

**Signature**:
```elixir
@spec get_session_frames(session_id :: String.t()) :: {:ok, [frame()]}
```

**Example**:
```elixir
{:ok, frames} = BlackboardFrames.get_session_frames(session_id)
```

### `BlackboardFrames.get_latest_frame/1`

**Description**: Get latest frame for session (most recent event).

**Signature**:
```elixir
@spec get_latest_frame(session_id :: String.t()) :: {:ok, frame()} | {:error, :not_found}
```

**Example**:
```elixir
{:ok, frame} = BlackboardFrames.get_latest_frame(session_id)
# => %{event_type: :job_completed, timestamp: ~U[...], ...}
```

### `BlackboardFrames.subscribe_to_session_frames/1`

**Description**: Subscribe to real-time frame updates for session.

**Signature**:
```elixir
@spec subscribe_to_session_frames(session_id :: String.t()) :: :ok
```

**Example**:
```elixir
:ok = BlackboardFrames.subscribe_to_session_frames(session_id)

receive do
  {:frame_update, frame} ->
    IO.inspect(frame.event_type)
end
```

---

## Examples

### Complete IR Analysis Workflow

```elixir
# 1. Create request
request = %{
  type: "ir_analysis",
  payload: %{
    target: "suspicious@example.com",
    analysis_depth: :deep,
    sources: [:email_intel, :breach_data, :domain_info]
  },
  context: %{
    user: "security_analyst",
    priority: :high,
    request_id: "req-12345"
  }
}

# 2. Subscribe to real-time updates (optional)
alias Prismatic.Orchestrator.BlackboardFrames
session_id = "01JD5GH7K8P2M3N4Q5R6S7T8U9"
:ok = BlackboardFrames.subscribe_to_session_frames(session_id)

# 3. Execute orchestration
{:ok, result} = Orchestrator.dispatch(request)

# 4. Monitor progress
receive do
  {:frame_update, %{event_type: :job_started, data: data}} ->
    IO.puts("Job started: #{data.job_type}")
  {:frame_update, %{event_type: :job_completed, data: data}} ->
    IO.puts("Job completed with #{data.artifacts_count} artifacts")
  {:frame_update, %{event_type: :session_completed, data: data}} ->
    IO.puts("Session completed in #{data.execution_time_ms}ms")
after
  30_000 ->
    IO.puts("Timeout waiting for session completion")
end

# 5. Access results
session_id = result.session.id
ir_artifacts = Enum.filter(result.artifacts, &(&1.type == :ir_result))

# 6. Extract analysis data
Enum.each(ir_artifacts, fn artifact ->
  entities = artifact.data.analysis.entities
  IO.puts("Found #{length(entities)} entities")

  # Verify data integrity
  true = Artifact.verify_checksum?(artifact)
end)
```

### PVM Workflow Execution

```elixir
# Define workflow
workflow_def = %{
  name: "threat_analysis_workflow",
  steps: [
    %{name: "validate_input", type: :validation, params: %{}},
    %{name: "enrich_data", type: :enrichment, params: %{sources: [:threat_intel]}},
    %{name: "analyze_threats", type: :analysis, params: %{algorithms: [:correlation]}},
    %{name: "generate_report", type: :reporting, params: %{format: :json}}
  ],
  dependencies: %{
    "enrich_data" => ["validate_input"],
    "analyze_threats" => ["enrich_data"],
    "generate_report" => ["analyze_threats"]
  }
}

# Execute workflow
request = %{
  type: "pvm_workflow",
  payload: %{
    workflow_definition: workflow_def,
    input_data: %{target: "example.com"}
  },
  context: %{
    user: "workflow_engine",
    priority: :normal
  }
}

{:ok, result} = Orchestrator.dispatch(request)

# Extract PVM results
pvm_artifacts = Enum.filter(result.artifacts, &(&1.type == :pvm_result))
workflow_result = hd(pvm_artifacts).data
```

### Error Handling with Retry

```elixir
defmodule OrchestratorClient do
  def dispatch_with_retry(request, max_attempts \\ 3) do
    do_dispatch_with_retry(request, max_attempts, 1)
  end

  defp do_dispatch_with_retry(request, max_attempts, attempt) do
    case Orchestrator.dispatch(request) do
      {:ok, result} ->
        {:ok, result}

      {:error, :circuit_open} when attempt < max_attempts ->
        Logger.warning("Circuit breaker open - retrying in 5 minutes (attempt #{attempt}/#{max_attempts})")
        Process.sleep(:timer.minutes(5))
        do_dispatch_with_retry(request, max_attempts, attempt + 1)

      {:error, {:ir_execution_failed, :timeout}} when attempt < max_attempts ->
        Logger.warning("IR timeout - retrying with backoff (attempt #{attempt}/#{max_attempts})")
        backoff = :timer.seconds(attempt * attempt)  # Exponential backoff
        Process.sleep(backoff)
        do_dispatch_with_retry(request, max_attempts, attempt + 1)

      {:error, reason} ->
        Logger.error("Orchestration failed permanently: #{inspect(reason)}")
        {:error, reason}
    end
  end
end

# Usage
{:ok, result} = OrchestratorClient.dispatch_with_retry(request)
```

---

## Related Documentation

- **[Main Orchestrator Documentation](../../apps/prismatic/ORCHESTRATOR.md)** - Complete reference
- **[Architecture Diagrams](../architecture/orchestrator-architecture.md)** - Visual system overview
- **[Developer Guide](../guides/orchestrator-development.md)** - Setup guide
- **[Performance Guide](../architecture/orchestrator-performance.md)** - Performance tuning

---

**Maintained by**: Prismatic Platform Team
**Last Updated**: 2025-11-26
**Status**: Production Ready ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
