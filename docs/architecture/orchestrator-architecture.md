# Orchestrator Architecture

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [System Overview](#system-overview)
2. [Component Architecture](#component-architecture)
3. [Data Flow Diagrams](#data-flow-diagrams)
4. [Supervision Tree](#supervision-tree)
5. [Event Sourcing Flow](#event-sourcing-flow)
6. [Integration Points](#integration-points)
7. [State Machines](#state-machines)

---

## System Overview

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              PRISMATIC ORCHESTRATOR                             │
│                         (Unified Execution Platform)                            │
└─────────────────────────────────────────────────────────────────────────────────┘
                                       │
                                       │
                    ┌──────────────────┴──────────────────┐
                    │                                     │
                    ▼                                     ▼
        ┌───────────────────────┐           ┌───────────────────────┐
        │   COMMAND SIDE        │           │    QUERY SIDE         │
        │   (Write Path)        │           │    (Read Path)        │
        └───────────────────────┘           └───────────────────────┘
                    │                                     │
                    │                                     │
        ┌───────────┴───────────┐           ┌───────────┴───────────┐
        │                       │           │                       │
        ▼                       ▼           ▼                       ▼
┌──────────────┐     ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
│   Session    │     │    Event     │ │  Blackboard  │ │  Telemetry   │
│  Creation    │────▶│   Writer     │ │   Frames     │ │ Broadcasting │
└──────────────┘     └──────────────┘ └──────────────┘ └──────────────┘
        │                       │           │                       │
        ▼                       ▼           ▼                       ▼
┌──────────────┐     ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
│     Job      │     │   Snapshot   │ │    ETS       │ │  Phoenix     │
│   Planning   │────▶│   Manager    │ │   Tables     │ │   PubSub     │
└──────────────┘     └──────────────┘ └──────────────┐ └──────────────┘
        │                       │                     │                │
        ▼                       ▼                     ▼                ▼
┌──────────────┐     ┌──────────────┐     ┌──────────────┐ ┌──────────────┐
│  Execution   │     │  events.jsonl│     │  Blackboard  │ │  LiveView    │
│   Pipeline   │────▶│   (PUEL)     │────▶│  Monitoring  │─▶│  Real-time   │
└──────────────┘     └──────────────┘     └──────────────┘ └──────────────┘
        │
        │
        ├─────────────────┬─────────────────┬─────────────────┐
        │                 │                 │                 │
        ▼                 ▼                 ▼                 ▼
┌──────────────┐ ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
│      IR      │ │     PVM      │ │   Artifact   │ │    Error     │
│   Executor   │ │   Executor   │ │  Generation  │ │   Handling   │
└──────────────┘ └──────────────┘ └──────────────┘ └──────────────┘
        │                 │                 │                 │
        ▼                 ▼                 ▼                 ▼
┌──────────────┐ ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
│  IR.Engine   │ │     PVM      │ │  Checksums   │ │    Retry     │
│  (7 stages)  │ │  (6 steps)   │ │   (SHA256)   │ │ Circuit Br.  │
└──────────────┘ └──────────────┘ └──────────────┘ └──────────────┘
```

### Layered Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    PRESENTATION LAYER                       │
│  • LiveView Real-time Updates                              │
│  • Phoenix PubSub Broadcasting                             │
│  • Telemetry Metrics                                       │
└─────────────────────────────────────────────────────────────┘
                            ▲
                            │
┌─────────────────────────────────────────────────────────────┐
│                   APPLICATION LAYER                         │
│  • Orchestrator.dispatch/1 (Single Entry Point)            │
│  • Session/Job/Artifact Management                         │
│  • Execution Pipeline Coordination                         │
└─────────────────────────────────────────────────────────────┘
                            ▲
                            │
┌─────────────────────────────────────────────────────────────┐
│                    DOMAIN LAYER                             │
│  • IR.Engine (Intelligence Reasoning)                      │
│  • PVM (Process Virtual Machine)                           │
│  • IRExecutor / PVMExecutor                                │
└─────────────────────────────────────────────────────────────┘
                            ▲
                            │
┌─────────────────────────────────────────────────────────────┐
│                 INFRASTRUCTURE LAYER                        │
│  • EventWriter (JSONL + PUEL)                              │
│  • SnapshotManager (Periodic State)                        │
│  • BlackboardFrames (ETS Coordination)                     │
│  • Sequencer (Deterministic IDs)                           │
└─────────────────────────────────────────────────────────────┘
                            ▲
                            │
┌─────────────────────────────────────────────────────────────┐
│                   PERSISTENCE LAYER                         │
│  • events.jsonl (Append-only Event Log)                    │
│  • snapshots/*.etf (Compressed State)                      │
│  • ETS Tables (In-memory Coordination)                     │
└─────────────────────────────────────────────────────────────┘
```

---

## Component Architecture

### Core Components Diagram

```
                    ┌─────────────────────────────────────┐
                    │     Orchestrator.dispatch/1         │
                    │   (Main Entry Point)                │
                    └─────────────────┬───────────────────┘
                                      │
                    ┌─────────────────┴───────────────────┐
                    │         Request Validation          │
                    └─────────────────┬───────────────────┘
                                      │
        ┌─────────────────────────────┼─────────────────────────────┐
        │                             │                             │
        ▼                             ▼                             ▼
┌───────────────┐          ┌───────────────────┐          ┌──────────────┐
│    Session    │          │     Sequencer     │          │   Context    │
│   Creation    │◀────────▶│  (ETS Counters)   │◀────────▶│  Enrichment  │
└───────┬───────┘          └───────────────────┘          └──────────────┘
        │
        │ Session Created
        │
        ▼
┌───────────────────────────────────────────────────────────────────────┐
│                          Job Planning                                 │
│                                                                       │
│  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐        │
│  │  IR Analysis   │  │  PVM Workflow  │  │     Hybrid     │        │
│  │     Jobs       │  │      Jobs      │  │   Execution    │        │
│  │                │  │                │  │     Jobs       │        │
│  │ • Data Coll    │  │ • Validation   │  │ • Data Prep    │        │
│  │ • IR Exec      │  │ • PVM Exec     │  │ • IR Exec      │        │
│  │ • Synthesis    │  │ • Output Coll  │  │ • PVM Exec     │        │
│  └────────────────┘  └────────────────┘  │ • Integration  │        │
│                                          └────────────────┘        │
└───────────────────────────┬───────────────────────────────────────────┘
                            │
                            │ Jobs Planned
                            │
                            ▼
┌───────────────────────────────────────────────────────────────────────┐
│                     Execution Pipeline                                │
│                                                                       │
│  ┌─────────────────────────────────────────────────────────────┐    │
│  │                  For Each Job                               │    │
│  │                                                             │    │
│  │  1. Log :job_started Event                                 │    │
│  │  2. Create Job Blackboard Frame                            │    │
│  │  3. Execute Job by Type                                    │    │
│  │     ├─ IR Execution → IRExecutor.execute/3                 │    │
│  │     │                  └─ IR.Engine.run/2                  │    │
│  │     │                     (7-stage analysis)               │    │
│  │     │                                                      │    │
│  │     └─ PVM Execution → PVMExecutor.execute/3              │    │
│  │                         └─ PVM.execute/2                  │    │
│  │                            (6 workflow steps)              │    │
│  │  4. Generate Artifacts with Checksums                     │    │
│  │  5. Log :job_completed Event                              │    │
│  │  6. Create Artifact Blackboard Frames                     │    │
│  └─────────────────────────────────────────────────────────────┘    │
└───────────────────────────┬───────────────────────────────────────────┘
                            │
                            │ All Jobs Completed
                            │
                            ▼
┌───────────────────────────────────────────────────────────────────────┐
│                      Session Completion                               │
│                                                                       │
│  1. Update Session Status → :completed                               │
│  2. Log :session_completed Event                                     │
│  3. Create Snapshot (if seq % 25 == 0)                              │
│  4. Broadcast Telemetry                                              │
└───────────────────────────┬───────────────────────────────────────────┘
                            │
                            │ Response
                            │
                            ▼
┌───────────────────────────────────────────────────────────────────────┐
│                    Return Result                                      │
│  {:ok, %{session: s, jobs: j, artifacts: a}}                         │
└───────────────────────────────────────────────────────────────────────┘
```

### Event Sourcing Components

```
┌─────────────────────────────────────────────────────────────────┐
│                       EVENT SOURCING LAYER                      │
└─────────────────────────────────────────────────────────────────┘
                                │
                ┌───────────────┼───────────────┐
                │               │               │
                ▼               ▼               ▼
        ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
        │ EventWriter  │ │  Snapshot    │ │   Replay     │
        │              │ │   Manager    │ │   Manager    │
        └──────┬───────┘ └──────┬───────┘ └──────┬───────┘
               │                │                │
               │                │                │
        ┌──────▼────────────────▼────────────────▼───────┐
        │                                                 │
        │          Event Processing Pipeline              │
        │                                                 │
        │  1. Generate Sequence Number                    │
        │     └─ Sequencer.next_session_event()          │
        │                                                 │
        │  2. Create Event Record                         │
        │     └─ %{event_type, session_id, seq, ...}     │
        │                                                 │
        │  3. Write to JSONL                              │
        │     └─ Append to events/{session_id}.jsonl     │
        │                                                 │
        │  4. Create Blackboard Frame                     │
        │     └─ BlackboardFrames.put_frame()            │
        │                                                 │
        │  5. Check Snapshot Trigger                      │
        │     └─ if seq % 25 == 0                        │
        │        └─ Create compressed snapshot            │
        │                                                 │
        │  6. PUEL Integration                            │
        │     └─ Log to unified error system             │
        │                                                 │
        └─────────────────────────────────────────────────┘
```

---

## Data Flow Diagrams

### Complete Request Processing Flow

```
User Request
    │
    │ %{type, payload, context}
    │
    ▼
┌──────────────────────────────────────┐
│  Orchestrator.dispatch/1             │
│  • Validate request structure        │
│  • Check required keys               │
└───────────────┬──────────────────────┘
                │
                │ Request Valid
                │
                ▼
┌──────────────────────────────────────┐
│  Session Creation                    │
│  • Generate UUID v7                  │
│  • Create Session struct             │
│  • Set status → :running             │
│  • Sequence: Sequencer.next_session()│
└───────────────┬──────────────────────┘
                │
                ├─────────────────────────────┐
                │                             │
                ▼                             ▼
┌──────────────────────────┐    ┌─────────────────────────┐
│  EventWriter             │    │  BlackboardFrames       │
│  • Write :session_started│    │  • Create session frame │
│  • Append to JSONL       │    │  • ETS insertion        │
│  • PUEL integration      │    │  • PubSub broadcast     │
└───────────────┬──────────┘    └─────────────┬───────────┘
                │                             │
                └──────────────┬──────────────┘
                               │
                               ▼
┌──────────────────────────────────────┐
│  Job Planning                        │
│  • Determine job types               │
│  • Create Job structs                │
│  • Assign sequence numbers           │
└───────────────┬──────────────────────┘
                │
                │ Jobs = [job1, job2, job3]
                │
                ▼
┌──────────────────────────────────────┐
│  Job Execution Loop                  │
│  Enum.reduce(jobs, state, fn)        │
└───────────────┬──────────────────────┘
                │
        ┌───────┴────────┐
        │                │
        ▼                ▼
    IR Job           PVM Job
        │                │
        ▼                ▼
┌───────────────┐  ┌──────────────┐
│ IRExecutor    │  │ PVMExecutor  │
│ • Retry policy│  │ • Circuit Br.│
│ • IR.Engine   │  │ • PVM.exec   │
│ • 7 stages    │  │ • 6 steps    │
└───────┬───────┘  └───────┬──────┘
        │                  │
        │                  │
        ├──────────────────┘
        │
        ▼
┌──────────────────────────────────────┐
│  Artifact Generation                 │
│  • Artifact.new(...)                 │
│  • Calculate SHA-256 checksum        │
│  • Create metadata                   │
└───────────────┬──────────────────────┘
                │
                ├─────────────────────────────┐
                │                             │
                ▼                             ▼
┌──────────────────────────┐    ┌─────────────────────────┐
│  EventWriter             │    │  BlackboardFrames       │
│  • :artifact_created     │    │  • Create artifact frame│
│  • :job_completed        │    │  • Update latest        │
└───────────────┬──────────┘    └─────────────┬───────────┘
                │                             │
                └──────────────┬──────────────┘
                               │
                               ▼
┌──────────────────────────────────────┐
│  Session Completion                  │
│  • Update status → :completed        │
│  • Calculate execution_time_ms       │
│  • Log :session_completed            │
└───────────────┬──────────────────────┘
                │
                ├──────────────┬────────────────┐
                │              │                │
                ▼              ▼                ▼
    ┌───────────────┐ ┌──────────────┐ ┌──────────────┐
    │ SnapshotMgr   │ │ Telemetry    │ │  Response    │
    │ (if seq%25==0)│ │ Broadcast    │ │  Generation  │
    └───────────────┘ └──────────────┘ └──────┬───────┘
                                              │
                                              ▼
                        {:ok, %{session: s, jobs: j, artifacts: a}}
```

### Event Sourcing Data Flow

```
┌──────────────────────────────────────────────────────────────┐
│                    WRITE PATH (Command Side)                 │
└──────────────────────────────────────────────────────────────┘
                                │
                ┌───────────────┼────────────────┐
                │               │                │
                ▼               ▼                ▼
        Event Creation   Blackboard Update   Snapshot Check
                │               │                │
                │               │                │
                ▼               ▼                ▼
        ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
        │events.jsonl  │ │  ETS Tables  │ │snapshots/*.etf│
        │              │ │              │ │              │
        │ Session-001: │ │ Session-001: │ │ Session-001: │
        │  seq: 1      │ │  latest: 25  │ │  seq: 25     │
        │  seq: 2      │ │  frames: [..]│ │  state: %{}  │
        │  seq: ...    │ │              │ │              │
        │  seq: 25     │ │              │ │              │
        └──────────────┘ └──────────────┘ └──────────────┘
                │               │                │
                │               │                │
                └───────────────┼────────────────┘
                                │
┌──────────────────────────────────────────────────────────────┐
│                    READ PATH (Query Side)                    │
└──────────────────────────────────────────────────────────────┘
                                │
                ┌───────────────┼────────────────┐
                │               │                │
                ▼               ▼                ▼
        Latest Frame      Session Frames    Replay Events
                │               │                │
                │               │                │
                ▼               ▼                ▼
        ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
        │  Monitoring  │ │  Real-time   │ │   Recovery   │
        │  Dashboards  │ │   Updates    │ │   Replay     │
        └──────────────┘ └──────────────┘ └──────────────┘
```

---

## Supervision Tree

### Orchestrator Supervision Hierarchy

```
Application.start/2
    │
    └─── Prismatic.Application (Supervisor, :one_for_one)
            │
            ├─── Prismatic.Repo (Ecto.Repo)
            │
            ├─── Phoenix.PubSub (PrismaticPubSub)
            │
            ├─── Sequencer Initialization (Task)
            │    └─── Sequencer.init() → Creates ETS tables
            │
            └─── Orchestrator.Supervisor (:one_for_one)
                    │
                    ├─── EventWriter.Supervisor (:one_for_one)
                    │    ├─── EventWriter (GenServer)
                    │    ├─── SnapshotManager (GenServer)
                    │    └─── ReplayManager (GenServer)
                    │
                    ├─── BlackboardFrames.Supervisor (:one_for_one)
                    │    ├─── Blackboard (ETS Manager)
                    │    └─── TelemetryBroadcaster (GenServer)
                    │
                    ├─── Execution.Supervisor (:one_for_one)
                    │    ├─── IRExecutor (GenServer)
                    │    ├─── PVMExecutor (GenServer)
                    │    └─── ErrorHandler (GenServer)
                    │
                    └─── Monitoring.Supervisor (:one_for_one)
                         ├─── HealthMonitor (GenServer)
                         └─── MetricsCollector (GenServer)
```

### Process Lifecycle

```
Session Request
    │
    ▼
┌──────────────────────────────────────┐
│  Orchestrator.dispatch/1             │
│  (Runs in caller process)            │
└───────────────┬──────────────────────┘
                │
                ├─────────────────────────────────────┐
                │                                     │
                ▼                                     ▼
    ┌─────────────────────┐              ┌─────────────────────┐
    │  EventWriter        │              │  BlackboardFrames   │
    │  (GenServer call)   │              │  (ETS direct)       │
    │  • Async write      │              │  • Sync insert      │
    │  • JSONL append     │              │  • Fast <1ms        │
    └─────────────────────┘              └─────────────────────┘
                │                                     │
                │                                     │
                ▼                                     ▼
    ┌─────────────────────┐              ┌─────────────────────┐
    │  IR.Engine.run/2    │              │  PVM.execute/2      │
    │  (Synchronous)      │              │  (Synchronous)      │
    │  • 7-stage analysis │              │  • 6 workflow steps │
    │  • Result returned  │              │  • Result returned  │
    └─────────────────────┘              └─────────────────────┘
                │                                     │
                └─────────────────┬───────────────────┘
                                  │
                                  ▼
                    ┌──────────────────────────┐
                    │  Response to Caller      │
                    │  {:ok, result}           │
                    └──────────────────────────┘
```

---

## Event Sourcing Flow

### Event Lifecycle

```
1. Event Creation
   │
   ├─ Generate Sequence: Sequencer.next_session_event(session_id)
   │  └─ ETS atomic counter → seq = 1, 2, 3, ...
   │
   ├─ Build Event Record:
   │  %{
   │    event_type: :session_started | :job_started | ...,
   │    session_id: "01JD5GH7K8P2M3N4Q5R6S7T8U9",
   │    seq: 1,
   │    timestamp: ~U[2025-11-26 10:00:00Z],
   │    data: %{...}
   │  }
   │
   └─ Serialize to JSON:
      "{\"event_type\":\"session_started\",...}\n"

2. Persistence
   │
   ├─ Write to JSONL File:
   │  storage/orchestrator/events/{session_id}.jsonl
   │  └─ Append-only, never modify existing events
   │
   ├─ Create Blackboard Frame:
   │  BlackboardFrames.put_frame(frame)
   │  └─ ETS insertion for real-time coordination
   │
   └─ PUEL Integration:
      Log to unified error system for monitoring

3. Snapshot Check
   │
   ├─ Check Trigger: if seq % 25 == 0
   │
   └─ Create Snapshot:
      SnapshotManager.create_snapshot(session_id, state, seq)
      └─ Compress state to ETF format
      └─ Write to: snapshots/{session_id}/snapshot_{seq}.etf

4. Broadcasting
   │
   ├─ PubSub Broadcast:
   │  Phoenix.PubSub.broadcast("orchestrator:session:#{session_id}", {:frame_update, frame})
   │
   └─ Telemetry Emission:
      :telemetry.execute([:orchestrator, :event, :written], %{seq: seq}, %{event_type: event_type})
```

### Replay and Recovery

```
Recovery Request
    │
    ▼
┌──────────────────────────────────────┐
│  1. Load Latest Snapshot             │
│     SnapshotManager.load_latest()    │
│     → snapshot at seq = 25           │
└───────────────┬──────────────────────┘
                │
                ▼
┌──────────────────────────────────────┐
│  2. Read Events Since Snapshot       │
│     EventWriter.read_events_since()  │
│     → events 26, 27, 28, ...         │
└───────────────┬──────────────────────┘
                │
                ▼
┌──────────────────────────────────────┐
│  3. Replay Events                    │
│     ReplayManager.replay_events()    │
│                                      │
│     state = snapshot.state           │
│     for event in events_since:       │
│       state = apply_event(state, e)  │
└───────────────┬──────────────────────┘
                │
                ▼
┌──────────────────────────────────────┐
│  4. Verify Final State               │
│     • Check session.id matches       │
│     • Verify artifact checksums      │
│     • Compare with latest frame      │
└───────────────┬──────────────────────┘
                │
                ▼
┌──────────────────────────────────────┐
│  5. Restore Coordination State       │
│     • Recreate blackboard frames     │
│     • Update ETS tables              │
│     • Resume execution if needed     │
└──────────────────────────────────────┘
```

---

## Integration Points

### Internal Integration

```
┌─────────────────────────────────────────────────────────────┐
│                    ORCHESTRATOR                             │
└─────────────────────────────────────────────────────────────┘
                                │
                ┌───────────────┼───────────────┐
                │               │               │
                ▼               ▼               ▼
        ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
        │  IR.Engine   │ │     PVM      │ │ Investigations│
        │  (7 stages)  │ │  (6 steps)   │ │  Workflow    │
        └──────┬───────┘ └──────┬───────┘ └──────┬───────┘
               │                │                │
               │                │                │
               ▼                ▼                ▼
        ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
        │  Blackboard  │ │    ETS       │ │  PostgreSQL  │
        │   Frames     │ │   Storage    │ │   Storage    │
        └──────────────┘ └──────────────┘ └──────────────┘
```

### External Integration

```
┌─────────────────────────────────────────────────────────────┐
│                 EXTERNAL SYSTEMS                            │
└─────────────────────────────────────────────────────────────┘
                                │
                ┌───────────────┼───────────────┐
                │               │               │
                ▼               ▼               ▼
        ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
        │  LiveView    │ │     MCP      │ │  Monitoring  │
        │  Real-time   │ │  Servers     │ │   Systems    │
        │   Updates    │ │              │ │              │
        └──────┬───────┘ └──────┬───────┘ └──────┬───────┘
               │                │                │
               │                │                │
               ▼                ▼                ▼
        ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
        │  PubSub      │ │  Blackboard  │ │  Telemetry   │
        │  Subscribe   │ │   Frames     │ │   Events     │
        └──────────────┘ └──────────────┘ └──────────────┘
```

### MCP Integration Flow

```
Orchestrator Session Start
    │
    ▼
┌──────────────────────────────────────┐
│  EventWriter.write_event()           │
│  :session_started                    │
└───────────────┬──────────────────────┘
                │
                ▼
┌──────────────────────────────────────┐
│  BlackboardFrames.create_session_f...│
│  • Create ETS frame                  │
│  • Broadcast to PubSub               │
└───────────────┬──────────────────────┘
                │
                ▼
┌──────────────────────────────────────┐
│  MCP Server Receives PubSub Event    │
│  Topic: "orchestrator:session:..."   │
│  Message: {:frame_update, frame}     │
└───────────────┬──────────────────────┘
                │
                ▼
┌──────────────────────────────────────┐
│  MCP Tools Query Blackboard          │
│  blackboard.get("orchestrator:...")  │
│  → Get latest session state          │
└──────────────────────────────────────┘
```

---

## State Machines

### Session State Machine

```
                    ┌──────────┐
                    │  PENDING │
                    └─────┬────┘
                          │
              dispatch()  │
                          │
                          ▼
                    ┌──────────┐
           ┌────────│ RUNNING  │────────┐
           │        └─────┬────┘        │
           │              │             │
   error   │   success    │             │ timeout
           │              │             │
           ▼              ▼             ▼
      ┌────────┐    ┌──────────┐  ┌─────────┐
      │ FAILED │    │COMPLETED │  │ TIMEOUT │
      └────────┘    └──────────┘  └─────────┘
           │              │             │
           │              │             │
           └──────────────┼─────────────┘
                          │
                          ▼
                    ┌──────────┐
                    │ ARCHIVED │
                    └──────────┘
```

### Job State Machine

```
      ┌──────────┐
      │  PENDING │
      └─────┬────┘
            │
   start()  │
            │
            ▼
      ┌──────────┐
      │ RUNNING  │
      └─────┬────┘
            │
    ┌───────┼───────┐
    │               │
    ▼               ▼
┌────────┐    ┌──────────┐
│ FAILED │    │COMPLETED │
└────────┘    └──────────┘
```

### Circuit Breaker State Machine

```
            ┌────────────┐
      ┌─────│   CLOSED   │◀─────┐
      │     │  (Normal)  │      │
      │     └──────┬─────┘      │
      │            │            │
      │   failure  │            │ success_threshold
      │   count    │            │ reached
      │   >= 5     │            │
      │            │            │
      │            ▼            │
      │     ┌────────────┐     │
      │     │    OPEN    │     │
      │     │  (Failing) │     │
      │     └──────┬─────┘     │
      │            │            │
      │   timeout  │            │
      │   (5 min)  │            │
      │            │            │
      │            ▼            │
      │     ┌────────────┐     │
      └────▶│ HALF-OPEN  │─────┘
            │  (Testing) │
            └────────────┘
                   │
                   │ failure
                   │
                   ▼
            Back to OPEN
```

---

## Related Documentation

- **[Main Orchestrator Documentation](../../apps/prismatic/ORCHESTRATOR.md)** - Complete reference
- **[API Documentation](../api/orchestrator-api.md)** - API reference
- **[Developer Guide](../guides/orchestrator-development.md)** - Setup guide
- **[Performance Guide](orchestrator-performance.md)** - Performance tuning

---

**Maintained by**: Prismatic Platform Team
**Last Updated**: 2025-11-26
**Status**: Production Ready ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
