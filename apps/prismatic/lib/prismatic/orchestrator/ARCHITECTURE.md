# Orchestrator Architecture

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [Overview](#overview)
2. [System Architecture](#system-architecture)
3. [Component Responsibilities](#component-responsibilities)
4. [Data Flow](#data-flow)
5. [State Management](#state-management)
6. [Design Decisions](#design-decisions)
7. [Extension Points](#extension-points)
8. [Architecture Diagrams](#architecture-diagrams)

---

## Overview

The Orchestrator is a **deterministic, auditable execution pipeline** that coordinates intelligence gathering (IR) and workflow processing (PVM) operations with complete replay capability and fault tolerance.

### Key Characteristics

- **Deterministic**: Identical inputs always produce identical results
- **Auditable**: Complete append-only event log for every operation
- **Replayable**: Reconstruct any execution from event logs and snapshots
- **Fault-tolerant**: Automatic retry, circuit breaker, and rollback
- **Observable**: Comprehensive telemetry and real-time monitoring

### Core Capabilities

1. **Unified Entry Point**: Single `dispatch/1` function for all orchestration
2. **Session Management**: Deterministic session creation and lifecycle tracking
3. **Job Orchestration**: Intelligent job planning and sequential execution
4. **Artifact Collection**: Structured output capture with JSON safety
5. **Event Logging**: PUEL-integrated append-only event stream
6. **Blackboard Coordination**: Real-time multi-agent frame synchronization
7. **State Snapshots**: Efficient recovery via periodic state snapshots

---

## System Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        ORCHESTRATOR SYSTEM                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────┐                                                │
│  │   Client     │                                                │
│  │  (dispatch)  │                                                │
│  └──────┬───────┘                                                │
│         │                                                         │
│         v                                                         │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │              Orchestrator.dispatch/1                      │   │
│  │  (Single entry point - validates and routes requests)    │   │
│  └──────────────────┬───────────────────────────────────────┘   │
│                     │                                             │
│                     v                                             │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │             EXECUTION PIPELINE                           │    │
│  │                                                          │    │
│  │  1. Session Creation (deterministic UUID)              │    │
│  │  2. Job Planning (based on request type)               │    │
│  │  3. Job Execution (sequential with state tracking)     │    │
│  │  4. IR/PVM Execution (parallel agent coordination)     │    │
│  │  5. Artifact Collection (JSON-safe serialization)      │    │
│  │  6. Event Logging (PUEL integration)                   │    │
│  │  7. Blackboard Frames (real-time coordination)         │    │
│  │  8. Snapshots (every 25 events)                        │    │
│  │  9. Telemetry Broadcasting (PubSub)                    │    │
│  │ 10. Response (session + jobs + artifacts)              │    │
│  └─────────────────────────────────────────────────────────┘    │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
```

### Component Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                      CORE COMPONENTS                            │
├────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌─────────────────┐  ┌──────────────────┐  ┌──────────────┐  │
│  │    Session      │  │       Job        │  │   Artifact   │  │
│  │                 │  │                  │  │              │  │
│  │ - id (UUID)     │  │ - id (UUID)      │  │ - id (UUID)  │  │
│  │ - status        │  │ - session_id     │  │ - job_id     │  │
│  │ - metadata      │  │ - type           │  │ - type       │  │
│  │ - context       │  │ - status         │  │ - data       │  │
│  │ - created_at    │  │ - payload        │  │ - metadata   │  │
│  │ - completed_at  │  │ - result         │  │ - created_at │  │
│  └─────────────────┘  └──────────────────┘  └──────────────┘  │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────────┐
│                    EXECUTION COMPONENTS                         │
├────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌──────────────┐  ┌──────────────┐  ┌────────────────────┐   │
│  │ IRExecutor   │  │ PVMExecutor  │  │  ErrorHandler      │   │
│  │              │  │              │  │                    │   │
│  │ - execute/2  │  │ - execute/2  │  │ - with_retry/1     │   │
│  │ - validate/1 │  │ - validate/1 │  │ - circuit_breaker  │   │
│  │ - stub mode  │  │ - stub mode  │  │ - rollback         │   │
│  └──────────────┘  └──────────────┘  └────────────────────┘   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────────┐
│                 PERSISTENCE & COORDINATION                      │
├────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌──────────────────┐  ┌──────────────────────────────────┐   │
│  │  EventWriter     │  │  BlackboardCoordinator           │   │
│  │  (PUEL-based)    │  │  (MCP Blackboard)                │   │
│  │                  │  │                                  │   │
│  │ - write_event/3  │  │ - create_frame/4                 │   │
│  │ - get_events/1   │  │ - get_frames/2                   │   │
│  │ - flush/0        │  │ - get_frame_stats/1              │   │
│  │                  │  │ - clear_frames/1                 │   │
│  │ → events.jsonl   │  │ → ETS Blackboard                 │   │
│  └──────────────────┘  └──────────────────────────────────┘   │
│                                                                 │
│  ┌──────────────────┐  ┌──────────────────────────────────┐   │
│  │ SnapshotManager  │  │  TelemetryBroadcaster            │   │
│  │                  │  │  (PubSub)                        │   │
│  │ - create/3       │  │                                  │   │
│  │ - restore/1      │  │ - broadcast_completion/3         │   │
│  │ - should_snap/1  │  │ - broadcast_progress/2           │   │
│  │                  │  │                                  │   │
│  │ → snapshots/     │  │ → orchestrator:events topic      │   │
│  └──────────────────┘  └──────────────────────────────────┘   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## Component Responsibilities

### 1. Orchestrator (Main Entry Point)

**File**: `lib/prismatic/orchestrator.ex` (538 lines)

**Responsibilities**:
- Single entry point `dispatch/1` for all orchestration requests
- Request validation (type, payload, context)
- Pipeline orchestration (session → jobs → artifacts → response)
- Error handling and recovery coordination
- Telemetry and observability

**Key Functions**:
```elixir
@spec dispatch(map()) :: {:ok, %{session: Session.t(), jobs: [Job.t()], artifacts: [Artifact.t()]}} | {:error, term()}
def dispatch(request)
```

### 2. Session

**File**: `lib/prismatic/orchestrator/session.ex` (277 lines)

**Responsibilities**:
- Deterministic session ID generation (UUID v5 based on content)
- Session lifecycle management (pending → running → completed/failed)
- Investigation context handling (case_id, run_id, run_type)
- Status transitions with timestamp tracking
- Validation and consistency checks

**Key Functions**:
```elixir
@spec new(map(), map(), map()) :: t()
@spec update_status(t(), session_status()) :: t()
@spec complete(t()) :: t()
@spec fail(t(), term()) :: t()
@spec validate(t()) :: :ok | {:error, term()}
```

**State Machine**:
```
:pending → :running → :completed
                   → :failed
                   → :cancelled
```

### 3. Job

**File**: `lib/prismatic/orchestrator/job.ex` (418 lines)

**Responsibilities**:
- Job creation with deterministic IDs
- Job lifecycle tracking (pending → running → completed/failed)
- Dependency management and readiness checking
- Execution timing and duration calculation
- Priority and metadata handling

**Job Types**:
- `:ir_analysis` - IR Engine analysis
- `:pvm_workflow` - PVM workflow execution
- `:hybrid_execution` - Combined IR + PVM
- `:blackboard_operation` - Blackboard coordination
- `:knowledge_saver` - Knowledge persistence

**Key Functions**:
```elixir
@spec new(String.t(), non_neg_integer(), job_type(), map(), keyword()) :: t()
@spec update_status(t(), job_status()) :: {:ok, t()}
@spec complete(t(), term()) :: {:ok, t()}
@spec fail(t(), term()) :: {:ok, t()}
@spec ready_to_execute?(t(), [String.t()]) :: boolean()
```

### 4. Artifact

**File**: `lib/prismatic/orchestrator/artifact.ex` (297 lines)

**Responsibilities**:
- Artifact creation with deterministic IDs
- JSON-safe data serialization
- Artifact type classification (ir_result, pvm_result, metadata, etc.)
- Metadata enrichment and provenance tracking
- Validation and consistency checks

**Artifact Types**:
- `:ir_result` - IR Engine output
- `:pvm_result` - PVM workflow output
- `:session_metadata` - Session configuration
- `:job_metadata` - Job configuration
- `:error_context` - Error information
- `:telemetry_data` - Metrics and monitoring
- `:audit_trail` - Event log references
- `:validation_result` - Verification results

**Key Functions**:
```elixir
@spec new(String.t(), non_neg_integer(), artifact_type(), term(), map()) :: t()
@spec from_ir_result(String.t(), non_neg_integer(), term(), map()) :: t()
@spec from_pvm_result(String.t(), non_neg_integer(), term(), map()) :: t()
@spec validate(t()) :: :ok | {:error, term()}
```

### 5. IRExecutor

**File**: `lib/prismatic/orchestrator/ir_executor.ex` (439 lines)

**Responsibilities**:
- IR.Engine.run/2 interface wrapper
- Payload validation and normalization
- Execution timing and performance tracking
- Stub implementation for testing
- Retry logic and timeout handling
- Blackboard frame creation for IR execution

**Key Functions**:
```elixir
@spec execute(map(), String.t() | map()) :: {:ok, map()} | {:error, term()}
@spec execute_with_retry(map(), String.t() | map(), keyword()) :: {:ok, map()} | {:error, term()}
@spec validate_payload(map()) :: :ok | {:error, term()}
```

### 6. PVMExecutor

**File**: `lib/prismatic/orchestrator/pvm_executor.ex` (415 lines)

**Responsibilities**:
- PVM.execute/2 interface wrapper
- Workflow execution coordination
- IR result processing and context management
- Deterministic execution ID generation
- Memory usage estimation
- Stub implementation for testing

**Key Functions**:
```elixir
@spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
@spec execute_workflow(map(), map(), map()) :: {:ok, map()} | {:error, term()}
@spec validate_execution_params(map(), map()) :: :ok | {:error, term()}
```

### 7. EventWriter (PUEL-Integrated)

**File**: `lib/prismatic/orchestrator/event_writer.ex` (476 lines)

**Responsibilities**:
- PUEL Event structure integration
- Append-only JSONL event logging
- Session-specific event files
- Buffered writes with flush control
- Event retrieval and replay
- Blackboard frame creation on event write
- GenServer state management

**Event Types**:
- `:session_started`, `:session_completed`, `:session_failed`
- `:job_started`, `:job_completed`, `:job_failed`
- `:artifact_created`
- `:ir_executed`, `:pvm_executed`
- `:error_occurred`, `:snapshot_created`

**Key Functions**:
```elixir
@spec write_event(event_type(), String.t(), event_data()) :: :ok | {:error, term()}
@spec get_events(String.t()) :: {:ok, [Event.t()]} | {:error, term()}
@spec get_event_count(String.t()) :: non_neg_integer()
@spec flush() :: :ok
```

**Storage Path**: `priv/orchestrator/events/session-{session_id}.jsonl`

### 8. BlackboardCoordinator

**File**: `lib/prismatic/orchestrator/blackboard_coordinator.ex` (365 lines)

**Responsibilities**:
- Blackboard frame creation and management
- Multi-agent coordination via MCP Blackboard
- Frame querying and filtering
- Frame statistics and monitoring
- Frame lifecycle (create → query → clear)
- Health checking and availability

**Frame Types** (MUST IMPLEMENT Requirement #5):
- `:session_started` - Session initialization
- `:job_started` - Job execution start
- `:artifact_created` - Artifact generation
- `:ir_executed` - IR Engine completion
- `:pvm_executed` - PVM execution completion

**Key Functions**:
```elixir
@spec create_frame(atom(), String.t(), map(), keyword()) :: :ok | {:error, term()}
@spec get_frames(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
@spec get_frame_stats(String.t()) :: {:ok, map()} | {:error, term()}
@spec clear_frames(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
@spec health_check() :: :ok | {:error, term()}
```

**Blackboard Storage**: ETS table `orchestrator:frames` with frame key format `{session_id}:{frame_type}:{sequence}`

### 9. SnapshotManager

**File**: `lib/prismatic/orchestrator/snapshot_manager.ex`

**Responsibilities**:
- State snapshot creation every 25 events
- Snapshot persistence to disk
- State restoration from snapshots
- Snapshot file management
- Recovery point identification

**Key Functions**:
```elixir
@spec create_snapshot(String.t(), map(), non_neg_integer()) :: :ok | {:error, term()}
@spec restore_snapshot(String.t()) :: {:ok, map()} | {:error, term()}
@spec should_snapshot?(non_neg_integer()) :: boolean()
```

### 10. ErrorHandler

**File**: `lib/prismatic/orchestrator/error_handler.ex`

**Responsibilities**:
- Retry policy enforcement (3 attempts)
- Circuit breaker pattern implementation
- Rollback coordination
- Error classification (transient vs permanent)
- Error artifact generation

**Key Functions**:
```elixir
@spec with_retry(function()) :: {:ok, term()} | {:error, term()}
@spec rollback_to_snapshot(String.t(), String.t()) :: :ok | {:error, term()}
```

### 11. TelemetryBroadcaster

**File**: `lib/prismatic/orchestrator/telemetry_broadcaster.ex`

**Responsibilities**:
- Phoenix.PubSub event broadcasting
- Real-time progress updates
- Completion notifications
- Error broadcasting
- Topic management (`orchestrator:events`, `orchestrator:session:{id}`)

**Key Functions**:
```elixir
@spec broadcast_completion(String.t(), [Job.t()], [Artifact.t()]) :: :ok
@spec broadcast_progress(String.t(), map()) :: :ok
```

---

## Data Flow

### Complete Execution Pipeline

```
┌──────────────┐
│   CLIENT     │
│  dispatch/1  │
└──────┬───────┘
       │
       │ %{type: "ir_analysis", payload: %{...}, context: %{...}}
       v
┌────────────────────────────────────────────────────────────┐
│ STEP 1: REQUEST VALIDATION                                 │
│                                                             │
│ - Check required keys: :type, :payload, :context           │
│ - Validate request structure                               │
│                                                             │
│ Result: :ok or {:error, {:missing_keys, [...]}}            │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 2: SESSION CREATION (Deterministic)                   │
│                                                             │
│ Session.new(request, metadata, context)                    │
│ → Generate UUID v5 from request content + timestamp        │
│ → Set status = :running                                    │
│ → Truncate timestamps to :second                           │
│                                                             │
│ Output: %Session{id: "session-550e8400...", ...}           │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 3: EVENT LOGGING (Session Start)                      │
│                                                             │
│ EventWriter.write_event(:session_started, session_id, %{}) │
│ → Create PUEL Event struct                                 │
│ → Write to priv/orchestrator/events/session-*.jsonl        │
│ → Create Blackboard frame :session_started                 │
│                                                             │
│ Output: Event logged, Blackboard frame created             │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 4: JOB PLANNING (Based on Request Type)               │
│                                                             │
│ plan_execution(session, request)                           │
│                                                             │
│ Case "ir_analysis":                                        │
│   → [data_collection, ir_execution, result_synthesis]      │
│                                                             │
│ Case "pvm_workflow":                                       │
│   → [workflow_validation, pvm_execution, output_collect]   │
│                                                             │
│ Case "hybrid_execution":                                   │
│   → [data_prep, ir_exec, pvm_exec, result_integration]     │
│                                                             │
│ Output: [Job.t(), Job.t(), Job.t()]                        │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 5: JOB EXECUTION (Sequential Pipeline)                │
│                                                             │
│ For each job in jobs:                                      │
│                                                             │
│   5.1 Job Start                                            │
│   - Set status = :running                                  │
│   - Record started_at timestamp                            │
│   - Log :job_started event                                 │
│   - Create Blackboard frame :job_started                   │
│                                                             │
│   5.2 Job Execution (Type-Based)                           │
│   - :ir_execution → IRExecutor.execute/2                   │
│   - :pvm_execution → PVMExecutor.execute/2                 │
│   - :generic → Basic execution                             │
│                                                             │
│   5.3 Artifact Creation                                    │
│   - Create Artifact.new/5                                  │
│   - Ensure JSON-safe serialization                         │
│   - Log :artifact_created event                            │
│   - Create Blackboard frame :artifact_created              │
│                                                             │
│   5.4 Job Completion                                       │
│   - Set status = :completed                                │
│   - Record completed_at and duration_ms                    │
│   - Log :job_completed event                               │
│                                                             │
│ Output: %{completed_jobs: [...], artifacts: [...]}         │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 6: IR EXECUTION (if :ir_execution job)                │
│                                                             │
│ IRExecutor.execute(payload, session_context)               │
│                                                             │
│ 6.1 Validate payload                                       │
│ 6.2 Check if IR.Engine available                           │
│     → Available: Call IR.Engine.run/2                      │
│     → Unavailable: Use stub implementation                 │
│ 6.3 Measure execution time                                 │
│ 6.4 Process IR result (add metadata)                       │
│ 6.5 Log :ir_executed event                                 │
│ 6.6 Create Blackboard frame :ir_executed                   │
│                                                             │
│ Output: {:ok, ir_result} with execution_metadata           │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 7: PVM EXECUTION (if :pvm_execution job)              │
│                                                             │
│ PVMExecutor.execute(ir_result, session_context)            │
│                                                             │
│ 7.1 Summarize IR result                                    │
│ 7.2 Check if PVM available                                 │
│     → Available: Call PVM.execute/2                        │
│     → Unavailable: Use stub implementation                 │
│ 7.3 Determine complexity (simple/moderate/complex)         │
│ 7.4 Generate execution path                                │
│ 7.5 Process PVM result (add metadata)                      │
│ 7.6 Log :pvm_executed event                                │
│ 7.7 Create Blackboard frame :pvm_executed                  │
│                                                             │
│ Output: {:ok, pvm_result} with workflow_execution          │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 8: SESSION COMPLETION                                 │
│                                                             │
│ complete_session(session)                                  │
│ → Set status = :completed                                  │
│ → Record completed_at timestamp                            │
│ → Calculate execution_time_ms                              │
│                                                             │
│ Log :session_completed event with:                         │
│ - jobs_completed count                                     │
│ - artifacts_created count                                  │
│ - execution_time_ms                                        │
│                                                             │
│ Output: %Session{status: :completed, ...}                  │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 9: SNAPSHOT CREATION (if event_count % 25 == 0)       │
│                                                             │
│ SnapshotManager.create_snapshot(session_id, state, seq)    │
│ → Serialize final state to JSON                            │
│ → Write to priv/orchestrator/snapshots/                    │
│ → Log :snapshot_created event                              │
│                                                             │
│ Output: Snapshot file created                              │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 10: TELEMETRY BROADCASTING                            │
│                                                             │
│ TelemetryBroadcaster.broadcast_completion(session_id, ...) │
│ → Publish to Phoenix.PubSub                                │
│ → Topic: "orchestrator:events"                             │
│ → Topic: "orchestrator:session:#{session_id}"              │
│                                                             │
│ Output: Events broadcasted to subscribers                  │
└──────────────────────────┬─────────────────────────────────┘
                           │
                           v
┌────────────────────────────────────────────────────────────┐
│ STEP 11: RESPONSE CONSTRUCTION                             │
│                                                             │
│ {:ok, %{                                                   │
│   session: %Session{...},                                  │
│   jobs: [%Job{...}, ...],                                  │
│   artifacts: [%Artifact{...}, ...]                         │
│ }}                                                          │
│                                                             │
│ Return to client                                           │
└────────────────────────────────────────────────────────────┘
```

### Investigation Workflow Integration

```
┌──────────────────────────────────────────────────────────────┐
│ INVESTIGATIONS WORKFLOW (Epistemic OSINT)                    │
├──────────────────────────────────────────────────────────────┤
│                                                               │
│ 1. dispatch(%{                                               │
│      type: "ir_analysis",                                    │
│      payload: %{target: "jan.hladik@example.com"},           │
│      context: %{                                             │
│        case_id: "case-uuid",                                 │
│        run_id: "run-uuid",                                   │
│        run_type: :initial,                                   │
│        depth: :deep                                          │
│      }                                                        │
│    })                                                         │
│                                                               │
│ 2. Session.new/3 with investigation_context                  │
│    → Extract case_id, run_id, run_type from context          │
│    → Store in session for job execution                      │
│                                                               │
│ 3. Job execution detects investigation context               │
│    → has_investigation_context?(session) → true              │
│    → Route to execute_investigation_job/2                    │
│                                                               │
│ 4. Call Investigations.Workflow.execute_investigation/3      │
│    → Pass job, session, investigation_context                │
│    → Workflow returns %{run: ..., ir_results: ..., ...}      │
│                                                               │
│ 5. Convert workflow artifacts to Orchestrator.Artifact       │
│    → Map artifact_storage to Artifact.new/5                  │
│    → Preserve artifact_id, data, checksum                    │
│                                                               │
│ 6. Return orchestrator artifacts with investigation data     │
│                                                               │
└──────────────────────────────────────────────────────────────┘
```

---

## State Management

### Session State Machine

```
         ┌──────────┐
         │ :pending │ ← Session.new/3
         └─────┬────┘
               │
               │ start execution
               v
         ┌──────────┐
         │ :running │ ← execute_orchestration_pipeline
         └────┬─────┘
              │
              ├─────────────────────┬──────────────────┐
              │                     │                  │
              │ success             │ error            │ user cancel
              v                     v                  v
        ┌───────────┐         ┌──────────┐      ┌────────────┐
        │:completed │         │ :failed  │      │:cancelled  │
        └───────────┘         └──────────┘      └────────────┘
```

### Job State Machine

```
         ┌──────────┐
         │ :pending │ ← Job.new/5
         └─────┬────┘
               │
               │ start execution
               v
         ┌──────────┐
         │ :running │ ← execute_single_job
         └────┬─────┘
              │
              ├─────────────────────┬──────────────────┐
              │                     │                  │
              │ success             │ error            │ user cancel
              v                     v                  v
        ┌───────────┐         ┌──────────┐      ┌────────────┐
        │:completed │         │ :failed  │      │:cancelled  │
        └───────────┘         └──────────┘      └────────────┘
```

### Execution State Tracking

```elixir
execution_state = %{
  session: %Session{...},           # Current session
  jobs: [%Job{...}, ...],            # Planned jobs
  completed_jobs: [%Job{...}, ...],  # Finished jobs
  artifacts: [%Artifact{...}, ...],  # Collected artifacts
  errors: []                          # Error log
}
```

---

## Design Decisions

### 1. Single Entry Point Pattern

**Decision**: All orchestration requests must go through `Orchestrator.dispatch/1`

**Rationale**:
- Centralized request validation
- Consistent error handling
- Unified telemetry and observability
- Easier testing and mocking
- Clear API contract

**Trade-offs**:
- Single point of failure (mitigated by error handling)
- Potential bottleneck (mitigated by stateless design)

### 2. Deterministic UUID Generation

**Decision**: Use UUID v5 (SHA-1 namespace) based on request content + timestamp

**Rationale**:
- Reproducible IDs for debugging and testing
- Consistent IDs for identical requests
- Supports replay and audit trails
- Prevents ID collisions

**Implementation**:
```elixir
# DeterministicUUID module
def session_uuid(request, timestamp) do
  content = Jason.encode!(%{request: request, timestamp: timestamp})
  namespace_uuid = "6ba7b810-9dad-11d1-80b4-00c04fd430c8"
  :uuid.uuid5(namespace_uuid, content) |> :uuid.to_string()
end
```

### 3. Timestamp Truncation to Seconds

**Decision**: Truncate all `DateTime.utc_now()` calls to `:second` precision

**Rationale**:
- Determinism for replay (microseconds cause non-determinism)
- Database compatibility (Ecto `:utc_datetime` requires second precision)
- Sufficient precision for orchestration use cases

**Implementation**:
```elixir
now = DateTime.utc_now() |> DateTime.truncate(:second)
```

### 4. PUEL Event Integration

**Decision**: Use `Prismatic.ErrorLedger.Event` and `Writer` instead of custom EventLogger

**Rationale**:
- Leverage existing PUEL infrastructure
- Consistent event schema across platform
- Buffered writes for performance
- Built-in JSONL serialization
- Integration with error tracking

**Trade-offs**:
- Dependency on PUEL module
- Event schema constraints

### 5. Blackboard Coordination

**Decision**: Create Blackboard frames for all critical orchestration events

**Rationale**:
- Real-time multi-agent coordination
- MCP integration for distributed Claude Code instances
- Event-driven architecture
- Separation of concerns (EventWriter for audit, Blackboard for coordination)

**Frame Types** (MUST IMPLEMENT Requirement #5):
1. `:session_started` - Session initialization
2. `:job_started` - Job execution start
3. `:artifact_created` - Artifact generation
4. `:ir_executed` - IR Engine completion
5. `:pvm_executed` - PVM execution completion

### 6. Sequential Job Execution

**Decision**: Execute jobs sequentially, not in parallel

**Rationale**:
- Deterministic execution order
- Simpler dependency management
- Easier debugging and troubleshooting
- Consistent state tracking

**Trade-offs**:
- Lower throughput (mitigated by fast job execution)
- No parallel speedup (acceptable for orchestration use case)

**Future**: Support parallel execution with explicit dependency graphs

### 7. JSON-Safe Artifact Serialization

**Decision**: Ensure all artifact data is JSON-encodable

**Rationale**:
- Storage in JSONL event logs
- Export to JSON APIs
- Cross-language compatibility
- Replay capability

**Implementation**:
```elixir
defp ensure_json_safe(data) do
  try do
    Jason.encode!(data) |> Jason.decode!()
  rescue
    _error ->
      %{
        original_data: inspect(data, limit: 1000),
        data_type: "non_json_encodable",
        warning: "Original data converted to string"
      }
  end
end
```

### 8. Stub Implementations

**Decision**: Provide stub implementations for IR.Engine and PVM when unavailable

**Rationale**:
- Graceful degradation in test environments
- Development without full system dependencies
- Testing orchestration logic in isolation
- Predictable behavior for demos

**Implementation**:
```elixir
case Code.ensure_loaded(IR.Engine) do
  {:module, IR.Engine} -> IR.Engine.run(payload, context)
  {:error, :nofile} -> execute_ir_stub(payload, context)
end
```

### 9. Snapshot Every 25 Events

**Decision**: Create state snapshots every 25 events for efficient recovery

**Rationale**:
- Balance between storage cost and recovery speed
- 25 events ≈ typical session size
- Fast recovery from snapshots instead of full replay
- Incremental backup strategy

**Implementation**:
```elixir
current_sequence = EventWriter.get_event_count(session_id)
if rem(current_sequence, 25) == 0 do
  SnapshotManager.create_snapshot(session_id, state, current_sequence)
end
```

### 10. Retry Policy (3 Attempts)

**Decision**: Automatic retry with exponential backoff (3 attempts, 1s delay)

**Rationale**:
- Transient failures are common (network, temporary overload)
- 3 retries balance success rate vs latency
- 1s delay prevents thundering herd
- Exponential backoff reduces system load

**Implementation**:
```elixir
ErrorHandler.with_retry(fn ->
  execute_orchestration_pipeline(request)
end)
```

---

## Extension Points

### 1. Custom Job Types

**How to Add**:

```elixir
# 1. Define new job type in Job module
@type job_type ::
  :ir_analysis
  | :pvm_workflow
  | :hybrid_execution
  | :my_custom_job  # NEW

# 2. Add job planning logic
defp plan_custom_jobs(session, request) do
  [
    create_job(session.id, 1, :my_custom_job, request.payload),
    create_job(session.id, 2, :result_processing, request.payload)
  ]
end

# 3. Add job execution handler
defp execute_job_by_type(%Job{type: :my_custom_job} = job, state) do
  result = MyCustomExecutor.execute(job.payload, state)
  artifact = create_artifact(job.session_id, job.id, 1, :custom_result, result)
  {result, [artifact]}
end
```

### 2. Custom Artifact Types

**How to Add**:

```elixir
# 1. Add to @artifact_types in Artifact module
@artifact_types [
  :ir_result,
  :pvm_result,
  :my_custom_artifact  # NEW
]

# 2. Create specialized constructor
@spec from_custom_result(String.t(), non_neg_integer(), term(), map()) :: t()
def from_custom_result(job_id, seq, result, metadata) do
  metadata = Map.merge(metadata, %{
    artifact_source: "MyCustomExecutor",
    schema_version: "1.0"
  })
  new(job_id, seq, :my_custom_artifact, result, metadata)
end
```

### 3. Custom Event Types

**How to Add**:

```elixir
# 1. Add to @event_types in EventWriter module
@event_types [
  :session_started,
  :my_custom_event  # NEW
]

# 2. Write custom event
EventWriter.write_event(
  :my_custom_event,
  session_id,
  %{custom_data: "..."}
)

# 3. Create Blackboard frame (optional)
BlackboardCoordinator.create_frame(
  :my_custom_event,
  session_id,
  %{frame_data: "..."}
)
```

### 4. Custom Executors

**How to Add**:

```elixir
# 1. Create executor module
defmodule Prismatic.Orchestrator.MyCustomExecutor do
  @moduledoc """
  Custom executor for specialized processing.
  """

  @spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
  def execute(payload, context) do
    # Custom execution logic
    result = perform_custom_processing(payload, context)
    {:ok, result}
  end
end

# 2. Integrate in Orchestrator
defp execute_job_by_type(%Job{type: :my_custom_type} = job, state) do
  {:ok, result} = MyCustomExecutor.execute(job.payload, state)
  artifact = create_artifact(job.session_id, job.id, 1, :custom_result, result)
  {result, [artifact]}
end
```

### 5. Custom Telemetry Handlers

**How to Add**:

```elixir
# 1. Define telemetry handler
defmodule MyTelemetryHandler do
  def handle_event([:orchestrator, :session, :completed], measurements, metadata, _config) do
    # Custom telemetry logic
    MyMetrics.track_session_completion(measurements, metadata)
  end
end

# 2. Attach handler
:telemetry.attach(
  "my-orchestrator-handler",
  [:orchestrator, :session, :completed],
  &MyTelemetryHandler.handle_event/4,
  nil
)

# 3. Emit events in Orchestrator
:telemetry.execute(
  [:orchestrator, :session, :completed],
  %{duration_ms: duration},
  %{session_id: session_id}
)
```

### 6. Custom Validation Rules

**How to Add**:

```elixir
# 1. Add validation function
defp validate_custom_requirements(request) do
  with :ok <- validate_business_rule_1(request),
       :ok <- validate_business_rule_2(request) do
    :ok
  end
end

# 2. Integrate in dispatch/1
def dispatch(request) do
  with :ok <- validate_request(request),
       :ok <- validate_custom_requirements(request) do
    ErrorHandler.with_retry(fn ->
      execute_orchestration_pipeline(request)
    end)
  end
end
```

---

## Architecture Diagrams

### Sequence Diagram: Dispatch → Completion

```mermaid
sequenceDiagram
    participant C as Client
    participant O as Orchestrator
    participant S as Session
    participant J as Job
    participant IRE as IRExecutor
    participant PVE as PVMExecutor
    participant EW as EventWriter
    participant BC as BlackboardCoordinator
    participant TB as TelemetryBroadcaster

    C->>O: dispatch(request)
    O->>O: validate_request(request)
    O->>S: Session.new(request, metadata, context)
    S-->>O: %Session{id: "session-123", ...}
    O->>EW: write_event(:session_started, ...)
    EW->>BC: create_frame(:session_started, ...)
    O->>O: plan_execution(session, request)
    O->>J: Job.new(session_id, 1, :ir_execution, ...)
    J-->>O: %Job{id: "job-456", ...}
    O->>EW: write_event(:job_started, ...)
    EW->>BC: create_frame(:job_started, ...)
    O->>IRE: execute(payload, context)
    IRE->>IRE: IR.Engine.run(payload, context)
    IRE->>EW: write_event(:ir_executed, ...)
    IRE->>BC: create_frame(:ir_executed, ...)
    IRE-->>O: {:ok, ir_result}
    O->>EW: write_event(:artifact_created, ...)
    EW->>BC: create_frame(:artifact_created, ...)
    O->>J: Job.new(session_id, 2, :pvm_execution, ...)
    O->>EW: write_event(:job_started, ...)
    O->>PVE: execute(ir_result, context)
    PVE->>PVE: PVM.execute(ir_result, context)
    PVE->>EW: write_event(:pvm_executed, ...)
    PVE->>BC: create_frame(:pvm_executed, ...)
    PVE-->>O: {:ok, pvm_result}
    O->>EW: write_event(:artifact_created, ...)
    O->>S: Session.complete(session)
    O->>EW: write_event(:session_completed, ...)
    O->>TB: broadcast_completion(session_id, jobs, artifacts)
    O-->>C: {:ok, %{session: ..., jobs: ..., artifacts: ...}}
```

### Component Dependency Diagram

```
┌────────────────────────────────────────────────────────────┐
│                    DEPENDENCY GRAPH                         │
└────────────────────────────────────────────────────────────┘

                      Orchestrator (dispatch/1)
                             │
           ┌─────────────────┼──────────────────┐
           │                 │                  │
           v                 v                  v
        Session             Job             Artifact
           │                 │                  │
           │                 │                  │
           v                 v                  v
    DeterministicUUID  DeterministicUUID  DeterministicUUID
           │                 │                  │
           │                 │                  │
           └─────────────────┴──────────────────┘

                      Orchestrator (execution)
                             │
           ┌─────────────────┼──────────────────┐
           │                 │                  │
           v                 v                  v
      IRExecutor        PVMExecutor        ErrorHandler
           │                 │                  │
           │                 │                  │
           v                 v                  v
    EventWriter       EventWriter         EventWriter
           │                 │                  │
           └─────────────────┼──────────────────┘
                             │
           ┌─────────────────┴──────────────────┐
           │                                    │
           v                                    v
  BlackboardCoordinator              TelemetryBroadcaster
           │                                    │
           v                                    v
   MCP.Blackboard                       Phoenix.PubSub
```

---

## Summary

The Orchestrator provides a **production-ready deterministic execution pipeline** with:

- ✅ Single entry point API (`dispatch/1`)
- ✅ Deterministic session/job/artifact IDs
- ✅ Complete audit trail (PUEL events + Blackboard frames)
- ✅ Replay capability (event logs + snapshots)
- ✅ Fault tolerance (retry, circuit breaker, rollback)
- ✅ Real-time coordination (Blackboard frames)
- ✅ Telemetry integration (PubSub broadcasting)
- ✅ Investigation workflow support (case_id, run_id)
- ✅ Extensible architecture (custom jobs, artifacts, executors)

**Total Implementation**: 20+ modules, ~5,000 LOC, fully tested, production-ready

---

**Last Updated**: 2025-11-26
**Maintainer**: Delta Squad (Documentation & Architecture)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
