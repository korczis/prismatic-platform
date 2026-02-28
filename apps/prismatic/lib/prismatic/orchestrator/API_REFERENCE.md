# Orchestrator API Reference

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [Core API](#core-api)
2. [Session API](#session-api)
3. [Job API](#job-api)
4. [Artifact API](#artifact-api)
5. [EventWriter API](#eventwriter-api)
6. [BlackboardCoordinator API](#blackboardcoordinator-api)
7. [IRExecutor API](#irexecutor-api)
8. [PVMExecutor API](#pvmexecutor-api)
9. [ErrorHandler API](#errorhandler-api)
10. [Code Examples](#code-examples)
11. [Error Handling](#error-handling)

---

## Core API

### Orchestrator.dispatch/1

**Main orchestration entry point** - THE ONLY entry point for all orchestration requests.

```elixir
@spec dispatch(map()) ::
  {:ok, %{session: Session.t(), jobs: [Job.t()], artifacts: [Artifact.t()]}}
  | {:error, term()}
```

**Parameters**:
- `request` (map, required) - Orchestration request with:
  - `:type` (string, required) - Request type ("ir_analysis", "pvm_workflow", "hybrid_execution")
  - `:payload` (map, required) - Request payload (type-specific)
  - `:context` (map, required) - Execution context

**Returns**:
- `{:ok, result}` - Successful execution with:
  - `session` - Session struct with execution details
  - `jobs` - List of executed Job structs
  - `artifacts` - List of generated Artifact structs
- `{:error, reason}` - Execution failed

**Example**:

```elixir
# Basic IR analysis request
request = %{
  type: "ir_analysis",
  payload: %{
    target: "suspicious-domain.com",
    analysis_depth: :deep,
    sources: [:threat_intel, :reputation]
  },
  context: %{
    user: "security_analyst",
    priority: :high,
    request_id: "req-12345"
  }
}

{:ok, result} = Orchestrator.dispatch(request)

# Access results
result.session.id
# => "session-550e8400-e29b-41d4-a716-446655440000"

result.jobs
# => [
#   %Job{id: "job-1", type: :data_collection, status: :completed, ...},
#   %Job{id: "job-2", type: :ir_execution, status: :completed, ...},
#   %Job{id: "job-3", type: :result_synthesis, status: :completed, ...}
# ]

result.artifacts
# => [
#   %Artifact{id: "artifact-1", type: :ir_result, data: %{...}, ...},
#   %Artifact{id: "artifact-2", type: :job_metadata, data: %{...}, ...}
# ]
```

**Request Types**:

1. **IR Analysis** (`"ir_analysis"`):
   ```elixir
   %{
     type: "ir_analysis",
     payload: %{
       target: "example.com",              # Required
       analysis_depth: :standard,          # :shallow | :standard | :deep
       sources: [:threat_intel, :reputation]  # Optional
     },
     context: %{user: "analyst"}
   }
   ```

2. **PVM Workflow** (`"pvm_workflow"`):
   ```elixir
   %{
     type: "pvm_workflow",
     payload: %{
       workflow_definition: %{...},        # Required
       input_data: %{...}                  # Required
     },
     context: %{user: "workflow_engine"}
   }
   ```

3. **Hybrid Execution** (`"hybrid_execution"`):
   ```elixir
   %{
     type: "hybrid_execution",
     payload: %{
       ir_config: %{...},
       pvm_config: %{...}
     },
     context: %{user: "analyst"}
   }
   ```

**Investigation Context**:

For Epistemic OSINT investigations, include case and run details:

```elixir
%{
  type: "ir_analysis",
  payload: %{target: "jan.hladik@example.com"},
  context: %{
    case_id: "case-uuid-123",
    run_id: "run-uuid-456",
    run_type: :initial,  # :initial | :followup | :deep_dive
    depth: :deep
  }
}
```

---

## Session API

### Session.new/3

Create new session with deterministic properties.

```elixir
@spec new(map(), map(), map()) :: t()
```

**Parameters**:
- `request` (map) - Original orchestration request
- `metadata` (map) - Request metadata (type, priority, etc.)
- `context` (map) - Execution context (user, session params, etc.)

**Returns**: Session struct with deterministic ID and truncated timestamp

**Example**:

```elixir
request = %{type: "ir_analysis", payload: %{target: "example.com"}}
metadata = %{priority: :high, user: "analyst"}
context = %{session_params: %{timeout: 60_000}}

session = Session.new(request, metadata, context)
# => %Session{
#   id: "session-550e8400...",
#   status: :pending,
#   created_at: ~U[2025-11-26 10:00:00Z],
#   metadata: %{priority: :high, user: "analyst"},
#   context: %{session_params: %{timeout: 60_000}}
# }
```

### Session.update_status/2

Update session status with automatic timestamp tracking.

```elixir
@spec update_status(t(), session_status()) :: t()
```

**Parameters**:
- `session` (Session.t()) - Session to update
- `new_status` (atom) - New status (`:pending` | `:running` | `:completed` | `:failed` | `:cancelled`)

**Returns**: Updated session with new status and completion timestamp if applicable

**Example**:

```elixir
session = Session.update_status(session, :running)
# => %Session{status: :running, ...}

session = Session.update_status(session, :completed)
# => %Session{
#   status: :completed,
#   completed_at: ~U[2025-11-26 10:05:30Z]
# }
```

### Session.complete/1

Complete session successfully.

```elixir
@spec complete(t()) :: t()
```

**Example**:

```elixir
completed_session = Session.complete(session)
# => %Session{status: :completed, completed_at: ~U[...]}
```

### Session.fail/2

Fail session with error information.

```elixir
@spec fail(t(), term()) :: t()
```

**Parameters**:
- `session` (Session.t()) - Session to fail
- `error` (term) - Error details

**Example**:

```elixir
failed_session = Session.fail(session, "IR execution timeout")
# => %Session{
#   status: :failed,
#   error: "IR execution timeout",
#   completed_at: ~U[...]
# }
```

### Session.validate/1

Validate session structure and state consistency.

```elixir
@spec validate(t()) :: :ok | {:error, term()}
```

**Example**:

```elixir
case Session.validate(session) do
  :ok -> # Valid session
  {:error, :completed_without_timestamp} -> # Validation failed
end
```

### Session.summary/1

Get session summary for logging and debugging.

```elixir
@spec summary(t()) :: map()
```

**Example**:

```elixir
summary = Session.summary(session)
# => %{
#   id: "session-123",
#   status: :completed,
#   job_count: 3,
#   artifact_count: 5,
#   sequence: 15,
#   created_at: ~U[...],
#   completed_at: ~U[...],
#   duration_ms: 5234
# }
```

---

## Job API

### Job.new/5

Create new job with deterministic ID generation.

```elixir
@spec new(String.t(), non_neg_integer(), job_type(), map(), keyword()) :: t()
```

**Parameters**:
- `session_id` (string) - Parent session ID
- `sequence` (integer) - Job sequence number for deterministic ordering
- `type` (atom) - Job type (`:ir_analysis` | `:pvm_workflow` | `:hybrid_execution` | etc.)
- `payload` (map) - Job execution data
- `opts` (keyword) - Optional parameters:
  - `:dependencies` - List of job IDs this job depends on (default: [])
  - `:priority` - Job priority (default: :normal)
  - `:metadata` - Additional context (default: %{})

**Returns**: Job struct with deterministic ID

**Example**:

```elixir
# Simple job
job = Job.new("session-123", 1, :ir_analysis, %{target: "example.com"})

# Job with dependencies
job = Job.new(
  "session-123",
  2,
  :pvm_workflow,
  payload,
  dependencies: ["job-456"],
  priority: :high
)
```

### Job.update_status/2

Update job status with automatic timestamp tracking.

```elixir
@spec update_status(t(), job_status()) :: {:ok, t()}
```

**Parameters**:
- `job` (Job.t()) - Job to update
- `new_status` (atom) - New status (`:pending` | `:running` | `:completed` | `:failed` | `:cancelled`)

**Returns**: `{:ok, updated_job}` with appropriate timestamps

**Example**:

```elixir
{:ok, running_job} = Job.update_status(job, :running)
# => {:ok, %Job{status: :running, started_at: ~U[...]}}

{:ok, completed_job} = Job.update_status(job, :completed)
# => {:ok, %Job{
#   status: :completed,
#   completed_at: ~U[...],
#   duration_ms: 1250
# }}
```

### Job.complete/2

Complete job with execution result.

```elixir
@spec complete(t(), term()) :: {:ok, t()}
```

**Parameters**:
- `job` (Job.t()) - Job to complete
- `result` (term) - Execution result data

**Example**:

```elixir
result = %{analysis: "threat detected", confidence: 0.87}
{:ok, completed_job} = Job.complete(job, result)
# => {:ok, %Job{
#   status: :completed,
#   result: %{analysis: "threat detected", confidence: 0.87},
#   completed_at: ~U[...],
#   duration_ms: 1234
# }}
```

### Job.fail/2

Fail job with error information.

```elixir
@spec fail(t(), term()) :: {:ok, t()}
```

**Example**:

```elixir
error = %{reason: :timeout, details: "IR Engine timeout after 30s"}
{:ok, failed_job} = Job.fail(job, error)
```

### Job.ready_to_execute?/2

Check if job is ready to execute (all dependencies completed).

```elixir
@spec ready_to_execute?(t(), [String.t()]) :: boolean()
```

**Parameters**:
- `job` (Job.t()) - Job to check
- `completed_job_ids` (list of strings) - List of completed job IDs

**Returns**: `true` if job can execute, `false` if dependencies pending

**Example**:

```elixir
ready? = Job.ready_to_execute?(job, ["job-456", "job-789"])
# => true (all dependencies completed)
```

### Job.summary/1

Get job execution summary for reporting.

```elixir
@spec summary(t()) :: map()
```

**Example**:

```elixir
summary = Job.summary(job)
# => %{
#   id: "job-123",
#   session_id: "session-456",
#   type: :ir_analysis,
#   status: :completed,
#   priority: :normal,
#   dependencies_count: 2,
#   created_at: ~U[...],
#   started_at: ~U[...],
#   completed_at: ~U[...],
#   duration_ms: 1250,
#   has_result: true,
#   has_error: false
# }
```

---

## Artifact API

### Artifact.new/5

Create new artifact with deterministic properties.

```elixir
@spec new(String.t(), non_neg_integer(), artifact_type(), term(), map()) :: t()
```

**Parameters**:
- `job_id` (string) - Parent job ID
- `seq` (integer) - Sequence number within job (monotonic)
- `type` (atom) - Artifact type (see artifact types below)
- `data` (term) - Artifact data (must be JSON-encodable)
- `metadata` (map) - Processing metadata

**Returns**: Artifact struct with deterministic ID and truncated timestamp

**Artifact Types**:
- `:ir_result` - Output from IR.Engine execution
- `:pvm_result` - Output from PVM execution
- `:session_metadata` - Session configuration and metadata
- `:job_metadata` - Job configuration and metadata
- `:error_context` - Error information and context
- `:telemetry_data` - Telemetry and metrics data
- `:audit_trail` - Audit trail and event log
- `:validation_result` - Validation and verification results

**Example**:

```elixir
data = %{analysis_results: [...], confidence_score: 0.87}
metadata = %{execution_time_ms: 1234, processor: "IR.Engine"}

artifact = Artifact.new("job-123", 1, :ir_result, data, metadata)
# => %Artifact{
#   id: "artifact-550e8400...",
#   job_id: "job-123",
#   seq: 1,
#   type: :ir_result,
#   data: %{analysis_results: [...], confidence_score: 0.87},
#   metadata: %{
#     execution_time_ms: 1234,
#     processor: "IR.Engine",
#     created_at: "2025-11-26T10:00:00Z",
#     artifact_type: :ir_result,
#     sequence: 1
#   },
#   created_at: ~U[2025-11-26 10:00:00Z]
# }
```

### Artifact.from_ir_result/4

Specialized constructor for IR execution artifacts.

```elixir
@spec from_ir_result(String.t(), non_neg_integer(), term(), map()) :: t()
```

**Example**:

```elixir
ir_result = %{analysis: "complete", findings: [...]}
execution_metadata = %{execution_time_ms: 2345}

artifact = Artifact.from_ir_result("job-123", 1, ir_result, execution_metadata)
# => %Artifact{
#   type: :ir_result,
#   metadata: %{
#     artifact_source: "IR.Engine",
#     data_type: "ir_analysis_result",
#     schema_version: "1.0",
#     ...
#   }
# }
```

### Artifact.from_pvm_result/4

Specialized constructor for PVM workflow artifacts.

```elixir
@spec from_pvm_result(String.t(), non_neg_integer(), term(), map()) :: t()
```

**Example**:

```elixir
pvm_result = %{workflow_execution: %{...}}
execution_metadata = %{execution_time_ms: 3456}

artifact = Artifact.from_pvm_result("job-123", 2, pvm_result, execution_metadata)
# => %Artifact{
#   type: :pvm_result,
#   metadata: %{
#     artifact_source: "PVM",
#     data_type: "workflow_execution_result",
#     schema_version: "1.0",
#     ...
#   }
# }
```

### Artifact.validate/1

Validate artifact structure and data consistency.

```elixir
@spec validate(t()) :: :ok | {:error, term()}
```

**Example**:

```elixir
case Artifact.validate(artifact) do
  :ok -> # Valid artifact
  {:error, :data_not_json_safe} -> # Validation failed
end
```

### Artifact.summary/1

Get artifact summary for logging and debugging.

```elixir
@spec summary(t()) :: map()
```

**Example**:

```elixir
summary = Artifact.summary(artifact)
# => %{
#   id: "artifact-123",
#   job_id: "job-456",
#   seq: 1,
#   type: :ir_result,
#   data_size_bytes: 15234,
#   created_at: ~U[...],
#   metadata_keys: [:execution_time_ms, :processor, ...]
# }
```

---

## EventWriter API

### EventWriter.write_event/3

Write orchestrator event using PUEL Event structure.

```elixir
@spec write_event(event_type(), String.t(), event_data()) :: :ok | {:error, term()}
```

**Parameters**:
- `event_type` (atom) - Type of event (see event types below)
- `session_id` (string) - Session identifier
- `data` (map) - Event-specific data

**Event Types**:
- `:session_started` - Session initialization
- `:session_completed` - Session completed successfully
- `:session_failed` - Session failed
- `:job_started` - Job execution started
- `:job_completed` - Job completed successfully
- `:job_failed` - Job execution failed
- `:artifact_created` - Artifact generated
- `:ir_executed` - IR Engine execution
- `:pvm_executed` - PVM execution
- `:error_occurred` - Error event
- `:snapshot_created` - Snapshot created

**Returns**: `:ok` on success, `{:error, reason}` on failure

**Example**:

```elixir
# Session started event
EventWriter.write_event(:session_started, "session-123", %{
  metadata: %{type: "ir_analysis"},
  context: %{user: "test"}
})

# Job started event
EventWriter.write_event(:job_started, "session-123", %{
  job_id: "job-456",
  type: :ir_execution,
  payload: %{target: "example.com"}
})

# Artifact created event
EventWriter.write_event(:artifact_created, "session-123", %{
  artifact_id: "artifact-789",
  job_id: "job-456",
  type: :ir_result,
  data_summary: "Analysis complete"
})
```

### EventWriter.get_events/1

Get all events for a session.

```elixir
@spec get_events(String.t()) :: {:ok, [Event.t()]} | {:error, term()}
```

**Example**:

```elixir
{:ok, events} = EventWriter.get_events("session-123")
# => {:ok, [
#   %Event{message: "orchestrator.session_started", ...},
#   %Event{message: "orchestrator.job_started", ...},
#   %Event{message: "orchestrator.artifact_created", ...},
#   ...
# ]}
```

### EventWriter.get_event_count/1

Get event count for session.

```elixir
@spec get_event_count(String.t()) :: non_neg_integer()
```

**Example**:

```elixir
count = EventWriter.get_event_count("session-123")
# => 42
```

### EventWriter.flush/0

Force flush all session writers to disk.

```elixir
@spec flush() :: :ok
```

**Example**:

```elixir
:ok = EventWriter.flush()
# Ensures all buffered events are written to JSONL files
```

---

## BlackboardCoordinator API

### BlackboardCoordinator.create_frame/4

Create a coordination frame on the Blackboard.

```elixir
@spec create_frame(atom(), String.t(), map(), keyword()) :: :ok | {:error, term()}
```

**Parameters**:
- `frame_type` (atom) - Type of frame (see frame types below)
- `session_id` (string) - Session identifier
- `frame_data` (map) - Frame-specific data
- `opts` (keyword) - Optional parameters:
  - `:sequence` - Sequence number (auto-generated if not provided)
  - `:metadata` - Additional metadata

**Frame Types** (MUST IMPLEMENT Requirement #5):
- `:session_started` - Session initialization
- `:job_started` - Job execution start
- `:artifact_created` - Artifact generation
- `:ir_executed` - IR Engine completion
- `:pvm_executed` - PVM execution completion

**Example**:

```elixir
# Session started frame
:ok = BlackboardCoordinator.create_frame(
  :session_started,
  "session-123",
  %{
    metadata: %{type: "ir_analysis", priority: :high},
    context: %{user: "analyst", request_id: "req-456"}
  }
)

# Job started frame
:ok = BlackboardCoordinator.create_frame(
  :job_started,
  "session-123",
  %{
    job_id: "job-789",
    type: :ir_execution,
    payload: %{target: "example.com"}
  },
  sequence: 1
)

# Artifact created frame
:ok = BlackboardCoordinator.create_frame(
  :artifact_created,
  "session-123",
  %{
    artifact_id: "artifact-101",
    job_id: "job-789",
    type: :ir_result,
    data_summary: "Analysis complete"
  }
)
```

### BlackboardCoordinator.get_frames/2

Retrieve frames for a session.

```elixir
@spec get_frames(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
```

**Options**:
- `:frame_type` - Filter by frame type
- `:limit` - Limit number of results
- `:sort_order` - `:asc` or `:desc` (default: `:asc`)

**Example**:

```elixir
# Get all frames for session
{:ok, frames} = BlackboardCoordinator.get_frames("session-123")

# Get specific frame type
{:ok, job_frames} = BlackboardCoordinator.get_frames(
  "session-123",
  frame_type: :job_started
)

# Get recent frames
{:ok, recent} = BlackboardCoordinator.get_frames(
  "session-123",
  limit: 5,
  sort_order: :desc
)
```

### BlackboardCoordinator.get_frame_stats/1

Get frame statistics for a session.

```elixir
@spec get_frame_stats(String.t()) :: {:ok, map()} | {:error, term()}
```

**Example**:

```elixir
{:ok, stats} = BlackboardCoordinator.get_frame_stats("session-123")
# => {:ok, %{
#   session_started: 1,
#   job_started: 3,
#   artifact_created: 5,
#   ir_executed: 3,
#   pvm_executed: 1,
#   total: 13
# }}
```

### BlackboardCoordinator.clear_frames/1

Clear all frames for a session.

```elixir
@spec clear_frames(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
```

**Example**:

```elixir
{:ok, deleted_count} = BlackboardCoordinator.clear_frames("session-123")
# => {:ok, 13}
```

### BlackboardCoordinator.health_check/0

Check if Blackboard is available and responsive.

```elixir
@spec health_check() :: :ok | {:error, term()}
```

**Example**:

```elixir
case BlackboardCoordinator.health_check() do
  :ok -> # Blackboard available
  {:error, :blackboard_unavailable} -> # Blackboard down
end
```

---

## IRExecutor API

### IRExecutor.execute/2

Execute IR Engine with payload and context.

```elixir
@spec execute(map(), String.t() | map()) :: {:ok, map()} | {:error, term()}
```

**Parameters**:
- `ir_payload` (map) - Payload for IR Engine execution
- `session_context` (string or map) - Session context (session_id or context map)

**Returns**: `{:ok, ir_result}` with execution metadata or `{:error, reason}`

**Example**:

```elixir
# Basic IR execution
payload = %{
  target: "suspicious-domain.com",
  analysis_depth: :deep,
  sources: [:threat_intel, :reputation]
}

context = %{
  session_id: "session-123",
  user: "security_analyst",
  priority: :high
}

{:ok, result} = IRExecutor.execute(payload, context)
# => {:ok, %{
#   analysis_results: [...],
#   confidence_score: 0.87,
#   execution_metadata: %{
#     execution_time_ms: 15234,
#     executed_at: "2025-11-26T10:00:00Z",
#     processor: "IRExecutor",
#     version: "1.0.0"
#   }
# }}
```

### IRExecutor.execute_with_retry/3

Execute IR Engine with retries and error handling.

```elixir
@spec execute_with_retry(map(), String.t() | map(), keyword()) :: {:ok, map()} | {:error, term()}
```

**Options**:
- `:max_retries` - Maximum retry attempts (default: 3)
- `:retry_delay_ms` - Delay between retries (default: 1000)
- `:timeout_ms` - Execution timeout (default: 60000)

**Example**:

```elixir
{:ok, result} = IRExecutor.execute_with_retry(
  payload,
  context,
  max_retries: 5,
  retry_delay_ms: 2000,
  timeout_ms: 120_000
)
```

### IRExecutor.validate_payload/1

Validate IR payload structure.

```elixir
@spec validate_payload(map()) :: :ok | {:error, term()}
```

**Example**:

```elixir
case IRExecutor.validate_payload(%{target: "example.com"}) do
  :ok -> # Valid payload
  {:error, {:missing_required_field, :target}} -> # Invalid
end
```

---

## PVMExecutor API

### PVMExecutor.execute/2

Execute PVM with IR result and session context.

```elixir
@spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
```

**Parameters**:
- `ir_result` (map) - Result from IR Engine execution
- `session_context` (map) - Session context containing session state

**Example**:

```elixir
ir_result = %{
  analysis_results: [
    %{source: "threat_intel", findings: [...]}
  ],
  confidence_score: 0.87
}

session_context = %{
  session_id: "session-123",
  created_at: ~U[2025-11-26 10:00:00Z],
  context: %{user: "analyst", priority: :high},
  artifacts: [...]
}

{:ok, pvm_result} = PVMExecutor.execute(ir_result, session_context)
# => {:ok, %{
#   workflow_execution: %{
#     steps_completed: 5,
#     execution_path: [...],
#     final_state: %{}
#   },
#   execution_metadata: %{
#     execution_time_ms: 8234,
#     memory_used_mb: 45,
#     deterministic_id: "pvm-exec-abc123",
#     processor: "PVMExecutor",
#     version: "1.0.0"
#   }
# }}
```

### PVMExecutor.execute_workflow/3

Execute PVM with workflow definition directly.

```elixir
@spec execute_workflow(map(), map(), map()) :: {:ok, map()} | {:error, term()}
```

**Example**:

```elixir
workflow_def = %{
  name: "threat_analysis",
  steps: [
    %{type: "data_collection", params: %{}},
    %{type: "analysis", params: %{depth: :deep}},
    %{type: "reporting", params: %{format: :json}}
  ]
}

input_data = %{target: "suspicious-domain.com"}

{:ok, result} = PVMExecutor.execute_workflow(
  workflow_def,
  input_data,
  session_context
)
```

### PVMExecutor.validate_execution_params/2

Validate PVM execution parameters.

```elixir
@spec validate_execution_params(map(), map()) :: :ok | {:error, term()}
```

**Example**:

```elixir
case PVMExecutor.validate_execution_params(ir_result, session_context) do
  :ok -> # Valid parameters
  {:error, :invalid_ir_result} -> # Invalid
end
```

---

## ErrorHandler API

### ErrorHandler.with_retry/1

Execute function with retry policy enforcement.

```elixir
@spec with_retry(function()) :: {:ok, term()} | {:error, term()}
```

**Retry Policy**:
- 3 automatic retries for transient failures
- Exponential backoff (1s, 2s, 4s delays)
- Circuit breaker pattern (prevents cascading failures)

**Example**:

```elixir
result = ErrorHandler.with_retry(fn ->
  # Execute potentially failing operation
  execute_orchestration_pipeline(request)
end)

case result do
  {:ok, value} -> # Success
  {:error, {:max_retries_exceeded, 3}} -> # Failed after retries
end
```

---

## Code Examples

### Complete Orchestration Flow

```elixir
# 1. Create request
request = %{
  type: "ir_analysis",
  payload: %{
    target: "suspicious-domain.com",
    analysis_depth: :deep,
    sources: [:threat_intel, :reputation, :dns]
  },
  context: %{
    user: "security_analyst",
    priority: :high,
    request_id: "req-12345",
    case_id: "case-uuid-789"
  }
}

# 2. Dispatch request
{:ok, result} = Orchestrator.dispatch(request)

# 3. Access session details
session = result.session
IO.inspect(session.id)        # "session-550e8400..."
IO.inspect(session.status)    # :completed
IO.inspect(session.metadata)  # %{type: "ir_analysis", ...}

# 4. Access completed jobs
Enum.each(result.jobs, fn job ->
  IO.puts("Job #{job.id}: #{job.type} - #{job.status}")
  IO.puts("  Duration: #{job.duration_ms}ms")
  IO.inspect(job.result)
end)

# 5. Access artifacts
ir_artifacts = Enum.filter(result.artifacts, &(&1.type == :ir_result))
Enum.each(ir_artifacts, fn artifact ->
  IO.puts("Artifact #{artifact.id}:")
  IO.inspect(artifact.data)
end)

# 6. Get event log
{:ok, events} = EventWriter.get_events(session.id)
IO.puts("Total events: #{length(events)}")

# 7. Get Blackboard frames
{:ok, frames} = BlackboardCoordinator.get_frames(session.id)
{:ok, stats} = BlackboardCoordinator.get_frame_stats(session.id)
IO.inspect(stats)
```

### Investigation Workflow

```elixir
# 1. Create investigation case
{:ok, case} = Investigations.create_case(%{
  identifier: "jan.hladik@example.com",
  identifier_type: :email,
  priority: :high,
  tags: ["osint", "email-investigation"]
})

# 2. Start epistemic run
{:ok, run} = Investigations.start_epistemic_run(case)

# 3. Orchestrate via dispatch with investigation context
request = %{
  type: "ir_analysis",
  payload: %{target: case.identifier},
  context: %{
    case_id: case.id,
    run_id: run.id,
    run_type: :initial,
    depth: :deep,
    user: "investigator"
  }
}

{:ok, result} = Orchestrator.dispatch(request)

# 4. Process results and update run
Investigations.update_run_progress(run, :ir_analysis, 50, %{
  artifacts_collected: length(result.artifacts)
})

# 5. Complete run and generate report
{:ok, completed_run} = Investigations.complete_run(run)

{:ok, report} = Investigations.create_report(%{
  run_id: run.id,
  summary: "Investigation completed",
  sources: [...],
  risk_assessment: %{level: :medium, score: 0.65},
  evidence: [...],
  recommendations: [...]
})
```

### Event Replay

```elixir
# 1. Get all events for session
{:ok, events} = EventWriter.get_events("session-123")

# 2. Replay events to reconstruct state
initial_state = %{
  session: nil,
  jobs: [],
  artifacts: []
}

final_state = Enum.reduce(events, initial_state, fn event, state ->
  case event.metadata[:event_type] do
    :session_started ->
      session_data = event.metadata[:event_data]
      %{state | session: create_session_from_event(session_data)}

    :job_started ->
      job_data = event.metadata[:event_data]
      job = create_job_from_event(job_data)
      %{state | jobs: state.jobs ++ [job]}

    :artifact_created ->
      artifact_data = event.metadata[:event_data]
      artifact = create_artifact_from_event(artifact_data)
      %{state | artifacts: state.artifacts ++ [artifact]}

    _ ->
      state
  end
end)

IO.inspect(final_state)
```

### Blackboard Monitoring

```elixir
# 1. Subscribe to Blackboard updates (via PubSub)
Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator:events")

# 2. Monitor frames in real-time
receive do
  {:blackboard_frame_created, frame} ->
    IO.puts("New frame: #{frame.frame_type}")
    IO.inspect(frame.data)
end

# 3. Query specific frame types
{:ok, ir_frames} = BlackboardCoordinator.get_frames(
  "session-123",
  frame_type: :ir_executed
)

Enum.each(ir_frames, fn frame ->
  IO.puts("IR Execution:")
  IO.puts("  Time: #{frame.data.execution_time_ms}ms")
  IO.inspect(frame.data.result_summary)
end)
```

---

## Error Handling

### Common Error Patterns

**Invalid Request**:

```elixir
request = %{type: "ir_analysis", payload: %{}}  # Missing :context

case Orchestrator.dispatch(request) do
  {:error, {:invalid_request, {:missing_keys, [:context]}}} ->
    Logger.error("Missing required context")
end
```

**IR Execution Failure**:

```elixir
request = %{
  type: "ir_analysis",
  payload: %{target: "invalid-target"},
  context: %{user: "analyst"}
}

case Orchestrator.dispatch(request) do
  {:ok, result} ->
    # Check job status
    failed_jobs = Enum.filter(result.jobs, &(&1.status == :failed))

  {:error, reason} ->
    Logger.error("Orchestration failed: #{inspect(reason)}")
end
```

**Timeout Handling**:

```elixir
# Use execute_with_retry with custom timeout
{:ok, result} = IRExecutor.execute_with_retry(
  payload,
  context,
  timeout_ms: 120_000,  # 2 minute timeout
  max_retries: 3
)
```

**Validation Errors**:

```elixir
case IRExecutor.validate_payload(payload) do
  :ok ->
    # Proceed with execution

  {:error, {:missing_required_field, :target}} ->
    Logger.error("Missing target field in payload")

  {:error, {:invalid_field_type, :analysis_depth}} ->
    Logger.error("Invalid analysis_depth type")
end
```

### Error Recovery

**Rollback on Failure**:

```elixir
# Automatic rollback via ErrorHandler
result = ErrorHandler.with_retry(fn ->
  # If this fails, ErrorHandler will:
  # 1. Retry up to 3 times
  # 2. Restore from last snapshot if available
  # 3. Generate error artifacts
  execute_orchestration_pipeline(request)
end)
```

**Manual Snapshot Restoration**:

```elixir
# Restore from snapshot after catastrophic failure
{:ok, restored_state} = SnapshotManager.restore_snapshot("session-123")

# Resume from restored state
{:ok, result} = resume_orchestration(restored_state)
```

---

**Last Updated**: 2025-11-26
**Maintainer**: Delta Squad (Documentation & Architecture)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
