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

```mermaid
graph TD
    ORCH["PRISMATIC ORCHESTRATOR\nUnified Execution Platform"]

    ORCH --> CMD["COMMAND SIDE\nWrite Path"]
    ORCH --> QRY["QUERY SIDE\nRead Path"]

    CMD --> SC["Session Creation"] --> EW["Event Writer"]
    CMD --> JP["Job Planning"] --> SM["Snapshot Manager"]
    CMD --> EP["Execution Pipeline"] --> JSONL["events.jsonl (PUEL)"]

    QRY --> BF["Blackboard Frames"] --> ETS["ETS Tables"]
    QRY --> TB["Telemetry Broadcasting"] --> PS["Phoenix PubSub"]

    JSONL --> BM["Blackboard Monitoring"] --> LV["LiveView Real-time"]
    ETS --> BM

    EP --> IRE["IR Executor"] --> IRN["IR.Engine (7 stages)"]
    EP --> PVE["PVM Executor"] --> PVM["PVM (6 steps)"]
    EP --> AG["Artifact Generation"] --> CS["Checksums SHA256"]
    EP --> EH["Error Handling"] --> CB["Retry/Circuit Breaker"]
```

### Layered Architecture

```mermaid
graph TD
    PRES["Presentation Layer\n• LiveView Real-time Updates\n• Phoenix PubSub Broadcasting\n• Telemetry Metrics"]
    APP["Application Layer\n• Orchestrator.dispatch/1 (Single Entry Point)\n• Session/Job/Artifact Management\n• Execution Pipeline Coordination"]
    DOM["Domain Layer\n• IR.Engine (Intelligence Reasoning)\n• PVM (Process Virtual Machine)\n• IRExecutor / PVMExecutor"]
    INFRA["Infrastructure Layer\n• EventWriter (JSONL + PUEL)\n• SnapshotManager (Periodic State)\n• BlackboardFrames (ETS Coordination)\n• Sequencer (Deterministic IDs)"]
    PERSIST["Persistence Layer\n• events.jsonl (Append-only Event Log)\n• snapshots/*.etf (Compressed State)\n• ETS Tables (In-memory Coordination)"]

    PRES --> APP --> DOM --> INFRA --> PERSIST
```

---

## Component Architecture

### Core Components Diagram

```mermaid
graph TD
    DISP["Orchestrator.dispatch/1\nMain Entry Point"] --> RV["Request Validation"]
    RV --> SC["Session Creation"]
    RV --> SEQ["Sequencer (ETS Counters)"]
    RV --> CE["Context Enrichment"]

    SC <--> SEQ
    SEQ <--> CE

    SC -->|Session Created| JP

    JP["Job Planning"]
    JP --> IRA["IR Analysis Jobs\n• Data Collection\n• IR Execution\n• Synthesis"]
    JP --> PVW["PVM Workflow Jobs\n• Validation\n• PVM Execution\n• Output Collection"]
    JP --> HYB["Hybrid Execution Jobs\n• Data Prep\n• IR Exec\n• PVM Exec\n• Integration"]

    IRA -->|Jobs Planned| EP
    PVW --> EP
    HYB --> EP

    EP["Execution Pipeline\nFor Each Job:\n1. Log :job_started\n2. Create Blackboard Frame\n3. Execute by type\n4. Generate Artifacts\n5. Log :job_completed\n6. Create Artifact Frames"]
    EP --> IRX["IR Execution\nIRExecutor.execute/3\n→ IR.Engine.run/2\n(7-stage analysis)"]
    EP --> PVX["PVM Execution\nPVMExecutor.execute/3\n→ PVM.execute/2\n(6 workflow steps)"]

    IRX --> DONE
    PVX --> DONE

    DONE["Session Completion\n1. Status → :completed\n2. Log :session_completed\n3. Snapshot (seq%25==0)\n4. Broadcast Telemetry"]
    DONE --> RET["{:ok, %{session, jobs, artifacts}}"]
```

### Event Sourcing Components

```mermaid
graph TD
    ESL["Event Sourcing Layer"]
    ESL --> EW["EventWriter"]
    ESL --> SM["Snapshot Manager"]
    ESL --> RM["Replay Manager"]

    EW --> EPP
    SM --> EPP
    RM --> EPP

    EPP["Event Processing Pipeline\n1. Generate Sequence Number (Sequencer.next_session_event)\n2. Create Event Record {event_type, session_id, seq, ...}\n3. Write to JSONL (events/{session_id}.jsonl)\n4. Create Blackboard Frame (BlackboardFrames.put_frame)\n5. Check Snapshot Trigger (seq % 25 == 0)\n6. PUEL Integration (log to unified error system)"]
```

---

## Data Flow Diagrams

### Complete Request Processing Flow

```mermaid
graph TD
    UR["User Request\n{type, payload, context}"] --> DISP
    DISP["Orchestrator.dispatch/1\n• Validate request structure\n• Check required keys"] -->|Request Valid| SESS
    SESS["Session Creation\n• Generate UUID v7\n• Create Session struct\n• Set status → :running\n• Sequence: Sequencer.next_session()"] --> EW2
    SESS --> BF2
    EW2["EventWriter\n• Write :session_started\n• Append to JSONL\n• PUEL integration"]
    BF2["BlackboardFrames\n• Create session frame\n• ETS insertion\n• PubSub broadcast"]
    EW2 --> JP2
    BF2 --> JP2
    JP2["Job Planning\n• Determine job types\n• Create Job structs\n• Assign sequence numbers"]

    JP2 -->|Jobs Planned| JOBLOOP["Job Execution Loop\nEnum.reduce(jobs, state, fn)"]
    JOBLOOP --> IRJ["IR Job"] --> IRX2["IRExecutor\n• Retry policy\n• IR.Engine\n• 7 stages"]
    JOBLOOP --> PVJ["PVM Job"] --> PVX2["PVMExecutor\n• Circuit Breaker\n• PVM.exec\n• 6 steps"]
    IRX2 --> ARTG
    PVX2 --> ARTG
    ARTG["Artifact Generation\n• Artifact.new\n• SHA-256 checksum\n• Create metadata"]
    ARTG --> EW3["EventWriter\n• :artifact_created\n• :job_completed"]
    ARTG --> BF3["BlackboardFrames\n• Create artifact frame\n• Update latest"]
    EW3 --> SCOMP
    BF3 --> SCOMP
    SCOMP["Session Completion\n• Status → :completed\n• Calculate execution_time_ms\n• Log :session_completed"]
    SCOMP --> SNAP["SnapshotMgr\n(if seq%25==0)"]
    SCOMP --> TELEM["Telemetry Broadcast"]
    SCOMP --> RESP["Response Generation"]
    RESP --> RESULT["{:ok, %{session, jobs, artifacts}}"]
```

### Event Sourcing Data Flow

```mermaid
graph TD
    subgraph WRITE["Write Path (Command Side)"]
        EC["Event Creation"] --> JSONLW["events.jsonl\nSession-001: seq 1,2,...,25"]
        BU["Blackboard Update"] --> ETSW["ETS Tables\nSession-001: latest=25, frames"]
        SC2["Snapshot Check"] --> SNAP2["snapshots/*.etf\nSession-001: seq=25, state"]
    end

    subgraph READ["Read Path (Query Side)"]
        LF["Latest Frame"] --> MD["Monitoring Dashboards"]
        SF["Session Frames"] --> RT["Real-time Updates"]
        RE["Replay Events"] --> RR["Recovery/Replay"]
    end

    WRITE --> READ
```

---

## Supervision Tree

### Orchestrator Supervision Hierarchy

```mermaid
graph TD
    APP["Application.start/2"] --> PA["Prismatic.Application\nSupervisor :one_for_one"]
    PA --> REPO["Prismatic.Repo\nEcto.Repo"]
    PA --> PUBSUB["Phoenix.PubSub\nPrismaticPubSub"]
    PA --> SEQ["Sequencer Initialization (Task)\nSequencer.init() → Creates ETS tables"]
    PA --> ORCH_SUP["Orchestrator.Supervisor\n:one_for_one"]

    ORCH_SUP --> EW_SUP["EventWriter.Supervisor\n:one_for_one"]
    EW_SUP --> EWG["EventWriter (GenServer)"]
    EW_SUP --> SMG["SnapshotManager (GenServer)"]
    EW_SUP --> RMG["ReplayManager (GenServer)"]

    ORCH_SUP --> BB_SUP["BlackboardFrames.Supervisor\n:one_for_one"]
    BB_SUP --> BBM["Blackboard (ETS Manager)"]
    BB_SUP --> TBG["TelemetryBroadcaster (GenServer)"]

    ORCH_SUP --> EX_SUP["Execution.Supervisor\n:one_for_one"]
    EX_SUP --> IRG["IRExecutor (GenServer)"]
    EX_SUP --> PVG["PVMExecutor (GenServer)"]
    EX_SUP --> EHG["ErrorHandler (GenServer)"]

    ORCH_SUP --> MON_SUP["Monitoring.Supervisor\n:one_for_one"]
    MON_SUP --> HMG["HealthMonitor (GenServer)"]
    MON_SUP --> MCG["MetricsCollector (GenServer)"]
```

### Process Lifecycle

```mermaid
graph TD
    SR["Session Request"] --> DISP2["Orchestrator.dispatch/1\nRuns in caller process"]
    DISP2 --> EWC["EventWriter (GenServer call)\n• Async write\n• JSONL append"]
    DISP2 --> BFC["BlackboardFrames (ETS direct)\n• Sync insert\n• Fast <1ms"]
    EWC --> IRR["IR.Engine.run/2 (Synchronous)\n• 7-stage analysis\n• Result returned"]
    BFC --> PVR["PVM.execute/2 (Synchronous)\n• 6 workflow steps\n• Result returned"]
    IRR --> RESP2["{:ok, result}"]
    PVR --> RESP2
```

---

## Event Sourcing Flow

### Event Lifecycle

```mermaid
graph TD
    EC["1. Event Creation"]
    EC --> GS["Generate Sequence\nSequencer.next_session_event(session_id)"]
    GS --> ETC["ETS atomic counter\nseq = 1, 2, 3, ..."]
    EC --> BR["Build Event Record\n%{event_type, session_id, seq, timestamp, data}"]
    EC --> SJ["Serialize to JSON\n'{\"event_type\":\"session_started\",...}'"]

    PE["2. Persistence"]
    PE --> WJ["Write to JSONL File\nstorage/orchestrator/events/{session_id}.jsonl\nAppend-only, never modify"]
    PE --> CB["Create Blackboard Frame\nBlackboardFrames.put_frame(frame)\nETS insertion for real-time coordination"]
    PE --> PU["PUEL Integration\nLog to unified error system for monitoring"]

    SC["3. Snapshot Check"]
    SC --> CT["Check Trigger\nif seq % 25 == 0"]
    CT --> CS["Create Snapshot\nSnapshotManager.create_snapshot(session_id, state, seq)\nCompress to ETF → snapshots/{session_id}/snapshot_{seq}.etf"]

    BC["4. Broadcasting"]
    BC --> PS["PubSub Broadcast\nPhoenix.PubSub.broadcast('orchestrator:session:{id}', {:frame_update, frame})"]
    BC --> TE["Telemetry Emission\n:telemetry.execute([:orchestrator, :event, :written], %{seq}, %{event_type})"]

    EC --> PE --> SC --> BC
```

### Replay and Recovery

```mermaid
graph TD
    RR2["Recovery Request"] --> S1["1. Load Latest Snapshot\nSnapshotManager.load_latest()\n→ snapshot at seq=25"]
    S1 --> S2["2. Read Events Since Snapshot\nEventWriter.read_events_since()\n→ events 26, 27, 28, ..."]
    S2 --> S3["3. Replay Events\nReplayManager.replay_events()\nstate = snapshot.state\nfor event: state = apply_event(state, e)"]
    S3 --> S4["4. Verify Final State\n• Check session.id matches\n• Verify artifact checksums\n• Compare with latest frame"]
    S4 --> S5["5. Restore Coordination State\n• Recreate blackboard frames\n• Update ETS tables\n• Resume execution if needed"]
```

---

## Integration Points

### Internal Integration

```mermaid
graph TD
    OI["Orchestrator"] --> IRE2["IR.Engine (7 stages)"]
    OI --> PVM2["PVM (6 steps)"]
    OI --> INV["Investigations Workflow"]
    IRE2 --> BBF["Blackboard Frames"]
    PVM2 --> ETSST["ETS Storage"]
    INV --> PGST["PostgreSQL Storage"]
```

### External Integration

```mermaid
graph TD
    EXT["External Systems"] --> LV2["LiveView Real-time Updates"]
    EXT --> MCPS["MCP Servers"]
    EXT --> MON2["Monitoring Systems"]
    LV2 --> PS2["PubSub Subscribe"]
    MCPS --> BBF2["Blackboard Frames"]
    MON2 --> TEL2["Telemetry Events"]
```

### MCP Integration Flow

```mermaid
graph TD
    OSS["Orchestrator Session Start"] --> EWW["EventWriter.write_event()\n:session_started"]
    EWW --> BBF3["BlackboardFrames.create_session_frame\n• Create ETS frame\n• Broadcast to PubSub"]
    BBF3 --> MCPR["MCP Server Receives PubSub Event\nTopic: orchestrator:session:...\nMessage: {:frame_update, frame}"]
    MCPR --> MCPQ["MCP Tools Query Blackboard\nblackboard.get(orchestrator:...)\n→ Get latest session state"]
```

---

## State Machines

### Session State Machine

```mermaid
stateDiagram-v2
    [*] --> PENDING
    PENDING --> RUNNING : dispatch()
    RUNNING --> FAILED : error
    RUNNING --> COMPLETED : success
    RUNNING --> TIMEOUT : timeout
    FAILED --> ARCHIVED
    COMPLETED --> ARCHIVED
    TIMEOUT --> ARCHIVED
```

### Job State Machine

```mermaid
stateDiagram-v2
    [*] --> PENDING
    PENDING --> RUNNING : start()
    RUNNING --> FAILED
    RUNNING --> COMPLETED
```

### Circuit Breaker State Machine

```mermaid
stateDiagram-v2
    [*] --> CLOSED
    CLOSED --> OPEN : failure_count >= 5
    OPEN --> HALF_OPEN : timeout (5 min)
    HALF_OPEN --> CLOSED : success_threshold reached
    HALF_OPEN --> OPEN : failure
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
