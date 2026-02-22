# Prismatic Orchestrator

**Version**: 1.0.0
**Status**: Production Ready
**Total LOC**: ~8,988+ (across all components)
**Test Coverage**: 106+ tests, 2,527 LOC

---

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Core Components](#core-components)
4. [Execution Pipeline](#execution-pipeline)
5. [API Reference](#api-reference)
6. [Performance Characteristics](#performance-characteristics)
7. [Integration Patterns](#integration-patterns)
8. [Event Sourcing](#event-sourcing)
9. [Testing](#testing)
10. [Deployment](#deployment)

---

## Overview

The Prismatic Orchestrator provides a **unified entry point for all platform operations** through a deterministic, event-sourced architecture. It coordinates IR Engine and PVM execution while maintaining full audit trails and enabling real-time monitoring.

### Key Features

- **Single Entry Point**: All orchestration requests through `Orchestrator.dispatch/1`
- **Deterministic Execution**: Identical inputs always produce identical results
- **Complete Audit Trail**: Every operation logged to append-only event log
- **Replay Capability**: Reconstruct any execution from events and snapshots
- **Event Sourcing**: JSONL events with periodic snapshots every 25 events
- **Real-time Coordination**: ETS-based blackboard frames with >10,000 ops/sec
- **Error Recovery**: Retry policy, circuit breaker, and rollback mechanisms
- **Performance Optimized**: <10ms event writes, <1ms frame creation

### Design Philosophy

The Orchestrator follows **Event Sourcing** and **CQRS** patterns:

- **Command Side**: `dispatch/1` processes requests, generates events
- **Query Side**: Read from snapshots and blackboard frames for real-time state
- **Event Store**: Append-only events.jsonl with deterministic sequencing
- **Snapshots**: Periodic snapshots every 25 events for fast recovery

---

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                         User Request                                │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                  Orchestrator.dispatch/1                            │
│                  (Single Entry Point)                               │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     Session Creation                                │
│  • UUID v7 deterministic IDs                                       │
│  • Metadata tracking                                                │
│  • Context enrichment                                               │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                      Job Planning                                   │
│  • IR analysis jobs                                                 │
│  • PVM workflow jobs                                                │
│  • Hybrid execution jobs                                            │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                   Pipeline Execution                                │
├─────────────────────────────────────────────────────────────────────┤
│  1. IR Execution (7-stage analysis)                                │
│     • IRExecutor.execute/3 with retry policy                       │
│     • IR.Engine.run/2 processing                                    │
│     • Event: :ir_executed                                           │
│     • Blackboard: IR frames                                         │
│     • Artifact: IR results with checksum                            │
│                                                                     │
│  2. PVM Execution (6 step types)                                   │
│     • PVMExecutor.execute/3 with workflow orchestration            │
│     • PVM.execute/2 processing                                      │
│     • Event: :pvm_executed                                          │
│     • Blackboard: PVM frames                                        │
│     • Artifact: PVM results with checksum                           │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                   Event Sourcing Layer                              │
│  • EventWriter: Append-only events.jsonl                           │
│  • SnapshotManager: Periodic snapshots (every 25 events)           │
│  • PUEL Integration: Unified error logging                          │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│               Real-time Coordination Layer                          │
│  • BlackboardFrames: ETS-based coordination                        │
│  • PubSub: Phoenix.PubSub for LiveView updates                    │
│  • Telemetry: Performance metrics and monitoring                    │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        Response                                     │
│  {:ok, %{session: s, jobs: j, artifacts: a}}                       │
└─────────────────────────────────────────────────────────────────────┘
```

### Module Architecture

```
Orchestrator (Main Entry Point)
├── Core Structs (ALPHA SQUAD - 531 LOC)
│   ├── Session - Session state and lifecycle
│   ├── Job - Job execution and tracking
│   ├── Artifact - Result artifact with checksums
│   └── Sequencer - Deterministic sequence generation
│
├── Event Sourcing (BRAVO SQUAD - 540 LOC)
│   ├── EventWriter - Append-only event log with PUEL
│   ├── SnapshotManager - Periodic state snapshots
│   └── ReplayManager - Event replay and recovery
│
├── Real-time Coordination (CHARLIE SQUAD - 485 LOC)
│   ├── BlackboardFrames - ETS-based frames
│   ├── TelemetryBroadcaster - PubSub integration
│   └── MonitoringSupervisor - Health checks
│
├── Execution Engines (DELTA SQUAD - 4,905 LOC)
│   ├── IR.Engine - 7-stage intelligence reasoning
│   ├── PVM - 6 workflow step types
│   ├── IRExecutor - IR orchestration with retry
│   └── PVMExecutor - PVM orchestration with circuit breaker
│
└── Error Handling
    ├── ErrorHandler - Retry policy with exponential backoff
    ├── CircuitBreaker - 3-state pattern (closed/open/half-open)
    └── RollbackManager - Snapshot-based recovery
```

### Data Flow

```
Request → Session → Jobs → Execution → Artifacts → Events → Snapshots → Response
   ↓         ↓       ↓         ↓           ↓          ↓         ↓          ↓
Context   UUID v7   Plan    IR/PVM     Checksum   JSONL   Every 25   Complete
```

---

## Core Components

### 1. Session Management

**Purpose**: Deterministic session tracking with UUID v7 identifiers.

**Module**: `Prismatic.Orchestrator.Session`

**Key Features**:
- UUID v7 deterministic identifiers
- Monotonic sequence numbers
- Session metadata and context tracking
- Status state machine (pending → running → completed/failed)

**Example**:
```elixir
alias Prismatic.Orchestrator.Session

# Create new session
session = Session.new(request, metadata, context)
# => %Session{
#   id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
#   status: :pending,
#   sequence: 0,
#   job_count: 0,
#   artifact_count: 0,
#   created_at: ~U[2025-11-26 10:00:00Z],
#   metadata: %{type: "ir_analysis", ...},
#   context: %{user: "analyst", priority: :high}
# }

# Update status
running_session = %{session | status: :running}

# Complete session
completed_session = %{session | status: :completed, completed_at: DateTime.utc_now()}
```

### 2. Job Execution

**Purpose**: Job planning, execution, and tracking.

**Module**: `Prismatic.Orchestrator.Job`

**Key Features**:
- Job type classification (IR, PVM, hybrid)
- Sequential job ordering within sessions
- Job status tracking with timestamps
- Result and error capture

**Example**:
```elixir
alias Prismatic.Orchestrator.Job

# Create job
job = Job.new(session_id, 1, :ir_execution, payload)
# => %Job{
#   id: "01JD5GH8L9Q3N4P5R6S7T8U9V0",
#   session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
#   seq: 1,
#   type: :ir_execution,
#   status: :pending,
#   payload: %{target: "example.com"},
#   priority: :normal
# }

# Execute job
started_job = %{job | status: :running, started_at: DateTime.utc_now()}

# Complete with result
completed_job = %{started_job |
  status: :completed,
  completed_at: DateTime.utc_now(),
  result: %{analysis: %{...}}
}
```

### 3. Artifact Generation

**Purpose**: Checksummed result artifacts with metadata.

**Module**: `Prismatic.Orchestrator.Artifact`

**Key Features**:
- SHA-256 checksums for data integrity
- Artifact type classification
- Sequential artifact ordering within jobs
- Metadata and provenance tracking

**Example**:
```elixir
alias Prismatic.Orchestrator.Artifact

# Create artifact
artifact = Artifact.new(job_id, 1, :ir_result, data, metadata)
# => %Artifact{
#   id: "01JD5GH9M0R4O5P6S7T8U9V0W1",
#   job_id: "01JD5GH8L9Q3N4P5R6S7T8U9V0",
#   seq: 1,
#   type: :ir_result,
#   checksum: "sha256:a3f2e1d0c9b8a7f6e5d4c3b2a1f0e9d8",
#   data: %{entities: [...], relationships: [...]},
#   metadata: %{session_id: "..."},
#   created_at: ~U[2025-11-26 10:00:00Z]
# }

# Verify checksum
true = Artifact.verify_checksum?(artifact)
```

### 4. Event Sourcing

**Purpose**: Append-only event log with PUEL integration and snapshots.

**Module**: `Prismatic.Orchestrator.EventWriter`

**Key Features**:
- Append-only events.jsonl file per session
- Deterministic sequencing with monotonic counters
- PUEL (Prismatic Unified Error Logging) integration
- Automatic blackboard frame creation
- Periodic snapshots every 25 events

**Example**:
```elixir
alias Prismatic.Orchestrator.EventWriter

# Write event
EventWriter.write_event(
  :session_started,
  session_id,
  %{metadata: session.metadata, context: session.context}
)

# Event format (JSONL)
# {"event_type": "session_started", "session_id": "...", "seq": 1, "timestamp": "...", "data": {...}}

# Get event count
count = EventWriter.get_event_count(session_id)  # => 5

# Snapshot creation (automatic every 25 events)
if SnapshotManager.should_snapshot?(count) do
  SnapshotManager.create_snapshot(session_id, state, count)
end
```

### 5. Blackboard Frames

**Purpose**: ETS-based real-time coordination frames.

**Module**: `Prismatic.Orchestrator.BlackboardFrames`

**Key Features**:
- Sub-millisecond frame creation (<1ms)
- Hierarchical frame IDs (session/job/artifact)
- Real-time PubSub broadcasting
- Query API for session/job monitoring

**Example**:
```elixir
alias Prismatic.Orchestrator.BlackboardFrames

# Create session frame
:ok = BlackboardFrames.create_session_frame(session, :session_started, %{
  metadata: session.metadata,
  context: session.context
})

# Create job frame
:ok = BlackboardFrames.create_job_frame(job, :job_started, %{
  type: job.type,
  payload: job.payload
})

# Query frames
{:ok, frames} = BlackboardFrames.get_session_frames(session_id)
{:ok, latest} = BlackboardFrames.get_latest_frame(session_id)

# Subscribe to updates
:ok = BlackboardFrames.subscribe_to_session_frames(session_id)
receive do
  {:frame_update, frame} ->
    IO.inspect(frame.event_type)
end
```

### 6. Deterministic Sequencing

**Purpose**: Thread-safe monotonic sequence generation.

**Module**: `Prismatic.Orchestrator.Sequencer`

**Key Features**:
- ETS-based atomic counters
- Scoped sequences (global/session/job)
- Sub-microsecond generation via `:ets.update_counter/3`
- Thread-safe concurrent access

**Example**:
```elixir
alias Prismatic.Orchestrator.Sequencer

# Initialize ETS tables
Sequencer.init()

# Get next session sequence
session_seq = Sequencer.next_session()  # => 1, 2, 3, ...

# Get next job sequence within session
job_seq = Sequencer.next_job(session_id)  # => 1, 2, 3, ...

# Get next artifact sequence within job
artifact_seq = Sequencer.next_artifact(job_id)  # => 1, 2, 3, ...

# Query current sequences (without incrementing)
current_session = Sequencer.current_session()  # => 42
current_job = Sequencer.current_job(session_id)  # => 5
```

---

## Execution Pipeline

### Complete Request Flow

```elixir
# 1. User submits request
request = %{
  type: "ir_analysis",
  payload: %{target: "example.com", analysis_depth: :deep},
  context: %{user: "analyst", priority: :high}
}

# 2. Orchestrator receives request
{:ok, result} = Orchestrator.dispatch(request)

# 3. Pipeline executes (8 steps):
#    Step 1: Session Creation
#      • Generate UUID v7: "01JD5GH7K8P2M3N4Q5R6S7T8U9"
#      • Create Session struct with metadata and context
#      • Set status to :running
#
#    Step 2: Event Logging (session_started)
#      • Write to events.jsonl: {"event_type": "session_started", ...}
#      • Create blackboard frame: "orchestrator:session:...:0"
#      • Broadcast to PubSub topic
#
#    Step 3: Job Planning
#      • Determine job types based on request.type
#      • Create Job structs with sequential ordering
#      • IR analysis: [data_collection, ir_execution, result_synthesis]
#
#    Step 4: Job Execution Loop
#      For each job:
#        • Log :job_started event
#        • Create job blackboard frame
#        • Execute job by type (IR or PVM)
#        • Create artifacts with checksums
#        • Log :job_completed event
#
#    Step 5: IR Execution (if applicable)
#      • IRExecutor.execute/3 with retry policy
#      • IR.Engine.run/2 - 7-stage analysis
#      • Create IR artifact with checksum
#      • Log :ir_executed event
#
#    Step 6: PVM Execution (if applicable)
#      • PVMExecutor.execute/3 with workflow orchestration
#      • PVM.execute/2 - 6 workflow step types
#      • Create PVM artifact with checksum
#      • Log :pvm_executed event
#
#    Step 7: Session Completion
#      • Update session status to :completed
#      • Log :session_completed event with metrics
#      • Create snapshot if sequence % 25 == 0
#
#    Step 8: Telemetry Broadcasting
#      • Broadcast completion to PubSub
#      • Send metrics to monitoring systems
#      • Update real-time dashboards

# 4. Response returned
result = %{
  session: %Session{id: "...", status: :completed, ...},
  jobs: [%Job{status: :completed, result: %{...}}, ...],
  artifacts: [
    %Artifact{type: :ir_result, checksum: "sha256:...", data: %{...}},
    %Artifact{type: :pvm_result, checksum: "sha256:...", data: %{...}}
  ]
}
```

### Job Planning Logic

```elixir
# IR Analysis Jobs
request.type == "ir_analysis" →
  [
    Job.new(session_id, 1, :data_collection, payload),
    Job.new(session_id, 2, :ir_execution, payload),
    Job.new(session_id, 3, :result_synthesis, payload)
  ]

# PVM Workflow Jobs
request.type == "pvm_workflow" →
  [
    Job.new(session_id, 1, :workflow_validation, payload),
    Job.new(session_id, 2, :pvm_execution, payload),
    Job.new(session_id, 3, :output_collection, payload)
  ]

# Hybrid Execution Jobs
request.type == "hybrid_execution" →
  [
    Job.new(session_id, 1, :data_preparation, payload),
    Job.new(session_id, 2, :ir_execution, payload),
    Job.new(session_id, 3, :pvm_execution, payload),
    Job.new(session_id, 4, :result_integration, payload)
  ]
```

---

## API Reference

### Main Entry Point

```elixir
@spec dispatch(request :: map()) ::
  {:ok, %{session: Session.t(), jobs: [Job.t()], artifacts: [Artifact.t()]}} |
  {:error, term()}
```

**Request Format**:
```elixir
%{
  type: "ir_analysis" | "pvm_workflow" | "hybrid_execution",
  payload: %{
    # Domain-specific payload data
    target: String.t(),
    analysis_depth: :shallow | :standard | :deep,
    sources: [atom()],
    options: keyword()
  },
  context: %{
    # Execution context
    user: String.t(),
    priority: :low | :normal | :high | :urgent,
    request_id: String.t(),
    metadata: map()
  }
}
```

**Response Format**:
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
    metadata: %{type: "ir_analysis", request_size: 1234},
    context: %{user: "analyst", priority: :high}
  },
  jobs: [
    %Job{
      id: "01JD5GH8L9Q3N4P5R6S7T8U9V0",
      session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
      seq: 1,
      type: :ir_execution,
      status: :completed,
      started_at: ~U[2025-11-26 10:00:01.000Z],
      completed_at: ~U[2025-11-26 10:00:10.000Z],
      result: %{analysis: %{entities: [...], relationships: [...]}},
      payload: %{target: "example.com"},
      priority: :high
    },
    # ... more jobs
  ],
  artifacts: [
    %Artifact{
      id: "01JD5GH9M0R4O5P6S7T8U9V0W1",
      job_id: "01JD5GH8L9Q3N4P5R6S7T8U9V0",
      seq: 1,
      type: :ir_result,
      checksum: "sha256:a3f2e1d0c9b8a7f6e5d4c3b2a1f0e9d8",
      data: %{
        analysis: %{
          entities: [
            %{type: "domain", value: "example.com", confidence: 0.95}
          ],
          relationships: [
            %{from: "domain", to: "ip", type: "resolves_to"}
          ]
        }
      },
      metadata: %{session_id: "..."},
      created_at: ~U[2025-11-26 10:00:10.000Z]
    },
    # ... more artifacts
  ]
}}
```

### Error Responses

```elixir
# Missing required keys
{:error, {:invalid_request, {:missing_keys, [:type, :payload]}}}

# IR execution failure
{:error, {:ir_execution_failed, reason}}

# PVM execution failure
{:error, {:pvm_execution_failed, reason}}

# Circuit breaker open
{:error, :circuit_open}

# Retry exhausted
{:error, {:max_retries_exceeded, last_error}}
```

---

## Performance Characteristics

### Throughput

| Operation | Rate | Measurement |
|-----------|------|-------------|
| Dispatch Rate | >100 sessions/sec | Sustained throughput |
| Event Writing | >10,000 events/sec | Append-only JSONL |
| Sequence Generation | >10,000 ops/sec | ETS atomic counters |
| Blackboard Frames | >10,000 ops/sec | ETS insertion |

### Latency

| Operation | Average | P95 | P99 |
|-----------|---------|-----|-----|
| Event Write | <10ms | <50ms | <100ms |
| Frame Creation | <1ms | <5ms | <10ms |
| Session Creation | <5ms | <10ms | <20ms |
| Snapshot Creation | <100ms | <200ms | <300ms |

### Memory Usage

| Component | Memory | Notes |
|-----------|--------|-------|
| Session State | ~1KB per active session | Minimal overhead |
| Event Buffer | ~100KB | Configurable buffer size |
| Blackboard Frames | ~500B per frame | ETS storage |
| ETS Tables | ~10MB for 1000 sessions | Total overhead |
| Snapshots | ~2KB per snapshot | Compressed Erlang terms |

### Disk I/O

| Operation | Size | Rate |
|-----------|------|------|
| Event JSONL | ~500B per event | Compressed |
| Snapshot | ~2KB per snapshot | Compressed Erlang terms |
| Session Growth | ~50KB per completed session | Events + snapshots |

### Scalability

- **Concurrent Sessions**: Supports 1000+ concurrent sessions
- **Event Throughput**: Linear scaling with CPU cores
- **Blackboard Frames**: O(1) lookup, O(n) scan
- **Snapshot Recovery**: O(log n) with binary search
- **Memory**: O(n) where n = active sessions

---

## Integration Patterns

### Basic Usage

```elixir
alias Prismatic.Orchestrator

# Simple investigation
request = %{
  type: "ir_analysis",
  payload: %{
    target: "suspicious@example.com",
    analysis_depth: :standard
  },
  context: %{
    user: "analyst-123",
    priority: :high
  }
}

{:ok, result} = Orchestrator.dispatch(request)

# Access results
session_id = result.session.id
ir_artifacts = Enum.filter(result.artifacts, &(&1.type == :ir_result))
```

### Advanced Usage with Monitoring

```elixir
# Create request
request = %{
  type: "hybrid_execution",
  payload: %{
    target: "example.com",
    analysis_depth: :deep,
    workflow_options: %{parallel: true}
  },
  context: %{
    user: "analyst-456",
    priority: :urgent,
    request_id: "req-12345"
  }
}

# Subscribe to real-time updates
alias Prismatic.Orchestrator.BlackboardFrames
session_id = "01JD5GH7K8P2M3N4Q5R6S7T8U9"
:ok = BlackboardFrames.subscribe_to_session_frames(session_id)

# Execute orchestration
{:ok, result} = Orchestrator.dispatch(request)

# Monitor progress
receive do
  {:frame_update, %{event_type: :job_started, data: data}} ->
    IO.puts("Job started: #{data.job_type}")
  {:frame_update, %{event_type: :job_completed, data: data}} ->
    IO.puts("Job completed with #{data.artifacts_count} artifacts")
  {:frame_update, %{event_type: :session_completed, data: data}} ->
    IO.puts("Session completed in #{data.execution_time_ms}ms")
end
```

### Investigation Workflow Integration

```elixir
# Investigation-specific orchestration
request = %{
  type: "ir_analysis",
  payload: %{
    target: "jan.hladik@example.com",
    analysis_depth: :deep,
    sources: [:email_intel, :domain_info, :breach_data]
  },
  context: %{
    user: "security_analyst",
    priority: :high,
    case_id: "CASE-001",
    run_type: :initial
  }
}

{:ok, result} = Orchestrator.dispatch(request)

# Extract investigation artifacts
investigation_artifacts = Enum.filter(result.artifacts, fn artifact ->
  artifact.type == :ir_result and
  Map.has_key?(artifact.metadata, :case_id)
end)

# Access IR results
Enum.each(investigation_artifacts, fn artifact ->
  case_id = artifact.metadata.case_id
  entities = artifact.data.analysis.entities
  IO.puts("Found #{length(entities)} entities for case #{case_id}")
end)
```

### Error Handling Patterns

```elixir
case Orchestrator.dispatch(request) do
  {:ok, result} ->
    # Success path
    IO.puts("Orchestration completed: #{result.session.id}")
    process_artifacts(result.artifacts)

  {:error, {:invalid_request, {:missing_keys, keys}}} ->
    # Validation error
    IO.puts("Missing required keys: #{inspect(keys)}")

  {:error, {:ir_execution_failed, reason}} ->
    # IR failure
    Logger.error("IR execution failed: #{inspect(reason)}")
    notify_ops_team(reason)

  {:error, :circuit_open} ->
    # Circuit breaker tripped
    Logger.warning("Circuit breaker open - service degraded")
    schedule_retry(request, delay: :timer.minutes(5))

  {:error, reason} ->
    # Unexpected error
    Logger.error("Orchestration failed: #{inspect(reason)}")
    capture_exception(reason)
end
```

### Replay and Recovery

```elixir
alias Prismatic.Orchestrator.{EventWriter, SnapshotManager, ReplayManager}

# Replay session from events
session_id = "01JD5GH7K8P2M3N4Q5R6S7T8U9"

# Load latest snapshot
{:ok, snapshot} = SnapshotManager.load_latest_snapshot(session_id)

# Replay events since snapshot
events_since = EventWriter.read_events_since(session_id, snapshot.seq)
final_state = ReplayManager.replay_events(snapshot.state, events_since)

# Verify state consistency
{:ok, latest_frame} = BlackboardFrames.get_latest_frame(session_id)
true = final_state.session.id == latest_frame.session_id
```

---

## Event Sourcing

### Event Format (JSONL)

```jsonl
{"event_type":"session_started","session_id":"01JD5GH7K8P2M3N4Q5R6S7T8U9","seq":1,"timestamp":"2025-11-26T10:00:00Z","data":{"metadata":{"type":"ir_analysis"},"context":{"user":"analyst","priority":"high"}}}
{"event_type":"job_started","session_id":"01JD5GH7K8P2M3N4Q5R6S7T8U9","seq":2,"timestamp":"2025-11-26T10:00:01Z","data":{"job_id":"01JD5GH8L9Q3N4P5R6S7T8U9V0","type":"ir_execution","payload":{"target":"example.com"}}}
{"event_type":"ir_executed","session_id":"01JD5GH7K8P2M3N4Q5R6S7T8U9","seq":3,"timestamp":"2025-11-26T10:00:10Z","data":{"job_id":"01JD5GH8L9Q3N4P5R6S7T8U9V0","result_summary":"Analysis completed with 5 entities"}}
{"event_type":"artifact_created","session_id":"01JD5GH7K8P2M3N4Q5R6S7T8U9","seq":4,"timestamp":"2025-11-26T10:00:10Z","data":{"artifact_id":"01JD5GH9M0R4O5P6S7T8U9V0W1","job_id":"01JD5GH8L9Q3N4P5R6S7T8U9V0","type":"ir_result"}}
{"event_type":"job_completed","session_id":"01JD5GH7K8P2M3N4Q5R6S7T8U9","seq":5,"timestamp":"2025-11-26T10:00:10Z","data":{"job_id":"01JD5GH8L9Q3N4P5R6S7T8U9V0","artifacts_count":1}}
{"event_type":"session_completed","session_id":"01JD5GH7K8P2M3N4Q5R6S7T8U9","seq":6,"timestamp":"2025-11-26T10:00:15Z","data":{"jobs_completed":3,"artifacts_created":5,"execution_time_ms":15000}}
```

### Snapshot Format

```elixir
# Snapshot structure (Erlang term format, compressed)
%{
  session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
  seq: 25,
  timestamp: ~U[2025-11-26 10:00:25Z],
  state: %{
    session: %Session{...},
    jobs: [%Job{...}, ...],
    artifacts: [%Artifact{...}, ...],
    completed_jobs: [%Job{...}, ...],
    errors: []
  },
  checksum: "sha256:..."
}

# File location: storage/orchestrator/snapshots/{session_id}/snapshot_{seq}.etf
```

### PUEL Integration

```elixir
# EventWriter automatically integrates with PUEL
EventWriter.write_event(:job_failed, session_id, %{
  job_id: job.id,
  error: inspect(error)
})

# PUEL captures:
# - Event type: :job_failed
# - Session ID: "01JD5GH7K8P2M3N4Q5R6S7T8U9"
# - Job ID: "01JD5GH8L9Q3N4P5R6S7T8U9V0"
# - Error details: Full stacktrace and context
# - Timestamp: ISO8601 with microsecond precision
# - Environment: dev/test/prod
```

---

## Testing

### Test Coverage

**Total**: 106+ tests, 2,527 LOC

**Test Suites**:
- Session tests (12 tests)
- Job tests (14 tests)
- Artifact tests (10 tests)
- EventWriter tests (15 tests)
- BlackboardFrames tests (18 tests)
- Sequencer tests (8 tests)
- Integration tests (29 tests)

### Running Tests

```bash
# All orchestrator tests
mix test test/prismatic/orchestrator

# Specific test suite
mix test test/prismatic/orchestrator/session_test.exs

# Integration tests
mix test test/prismatic/orchestrator/integration_test.exs

# With coverage
mix test --cover test/prismatic/orchestrator
```

### Test Examples

```elixir
defmodule Prismatic.Orchestrator.SessionTest do
  use ExUnit.Case
  alias Prismatic.Orchestrator.Session

  describe "Session.new/3" do
    test "creates session with UUID v7 identifier" do
      request = %{type: "ir_analysis", payload: %{}}
      metadata = %{type: "ir_analysis"}
      context = %{user: "analyst"}

      session = Session.new(request, metadata, context)

      assert String.starts_with?(session.id, "01")  # UUID v7 prefix
      assert session.status == :pending
      assert session.metadata == metadata
      assert session.context == context
    end
  end
end
```

---

## Deployment

### Production Configuration

```elixir
# config/prod.exs
config :prismatic, Prismatic.Orchestrator,
  # Event storage
  event_store_path: System.get_env("ORCHESTRATOR_EVENT_STORE_PATH") || "/data/orchestrator/events",
  snapshot_path: System.get_env("ORCHESTRATOR_SNAPSHOT_PATH") || "/data/orchestrator/snapshots",
  snapshot_interval: 25,  # Create snapshot every 25 events

  # Performance tuning
  event_buffer_size: 1000,
  max_concurrent_sessions: 1000,
  session_timeout_ms: :timer.hours(1),

  # Error handling
  retry_attempts: 3,
  retry_backoff_ms: 1000,
  circuit_breaker_threshold: 5,
  circuit_breaker_timeout_ms: :timer.minutes(5),

  # Monitoring
  telemetry_enabled: true,
  health_check_interval_ms: :timer.seconds(30)
```

### Startup Sequence

```elixir
# Application.start/2
def start(_type, _args) do
  children = [
    # Initialize sequencer ETS tables
    {Task, fn -> Prismatic.Orchestrator.Sequencer.init() end},

    # Start orchestrator supervisor
    Prismatic.Orchestrator.Supervisor,

    # Health monitoring
    Prismatic.Orchestrator.HealthMonitor
  ]

  Supervisor.start_link(children, strategy: :one_for_one)
end
```

### Health Checks

```bash
# Check orchestrator health
curl http://localhost:4000/api/health/orchestrator

# Response
{
  "status": "healthy",
  "uptime_ms": 3600000,
  "active_sessions": 42,
  "events_written": 12345,
  "snapshots_created": 492,
  "circuit_breaker_status": "closed",
  "sequencer_status": "operational"
}
```

### Monitoring Metrics

```elixir
# Telemetry events emitted
[:prismatic, :orchestrator, :dispatch, :start]
[:prismatic, :orchestrator, :dispatch, :stop]
[:prismatic, :orchestrator, :dispatch, :exception]
[:prismatic, :orchestrator, :session, :created]
[:prismatic, :orchestrator, :session, :completed]
[:prismatic, :orchestrator, :job, :started]
[:prismatic, :orchestrator, :job, :completed]
[:prismatic, :orchestrator, :artifact, :created]
[:prismatic, :orchestrator, :event, :written]
[:prismatic, :orchestrator, :snapshot, :created]

# Metric examples
%{
  duration: 15_000_000,  # microseconds
  session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
  jobs_completed: 3,
  artifacts_created: 5,
  events_written: 25
}
```

---

## Related Documentation

- **[Architecture Diagrams](../../docs/architecture/orchestrator-architecture.md)** - Visual system overview
- **[API Documentation](../../docs/api/orchestrator-api.md)** - Complete API reference
- **[Developer Guide](../../docs/guides/orchestrator-development.md)** - Setup and workflow
- **[Performance Guide](../../docs/architecture/orchestrator-performance.md)** - Benchmarks and tuning

---

## Version History

- **v1.0.0** (2025-11-26) - Production release
  - ALPHA SQUAD: Core structs (531 LOC)
  - BRAVO SQUAD: Event sourcing (540 LOC)
  - CHARLIE SQUAD: Blackboard frames (485 LOC)
  - DELTA SQUAD: IR/PVM execution (4,905 LOC)
  - ECHO SQUAD: Comprehensive tests (106+ tests, 2,527 LOC)
  - FOXTROT SQUAD: Complete documentation

---

**Maintained by**: Prismatic Platform Team
**Last Updated**: 2025-11-26
**Status**: Production Ready ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
