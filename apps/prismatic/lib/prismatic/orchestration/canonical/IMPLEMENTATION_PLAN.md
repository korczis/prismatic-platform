# Prismatic Canonical Orchestrator - Implementation Plan

## Overview

Complete orchestrator system with deterministic execution, event logging, snapshots, and replay capability.

## Status

**Current**: Existing canonical orchestrator with basic pipeline
**Target**: Full production system with all requirements

## Architecture

```
Request → Orchestrator.dispatch/1
    ↓
Session Creation (deterministic UUID)
    ↓
Job Planning (execution graph)
    ↓
Job Execution (sequential/parallel)
    ↓
Artifact Collection (per-job outputs)
    ↓
IR Engine Execution (optional)
    ↓
PVM Execution (optional)
    ↓
Event Logging (events.jsonl)
    ↓
Snapshot Creation (every 25 events)
    ↓
Telemetry Broadcast (PubSub + Blackboard)
    ↓
Result Return
```

## Modules to Implement

### 1. Enhanced Orchestrator (orchestrator.ex)
- ✅ Exists but needs enhancement
- Add: Event logging integration
- Add: Snapshot creation
- Add: IR/PVM execution
- Add: Error handling with rollback

### 2. Session Manager (session_manager.ex)  
- ✅ Basic implementation exists
- Add: Deterministic ID generation
- Add: State persistence integration
- Add: Lifecycle event emission

### 3. Job Scheduler (job_scheduler.ex)
- NEW MODULE NEEDED
- Plan execution from request
- Generate job DAG
- Determine execution order
- Handle dependencies

### 4. Artifact Collector (artifact_collector.ex)
- NEW MODULE NEEDED
- Collect artifacts per job
- Aggregate artifacts
- Tag and categorize
- Link to jobs/session

### 5. IR Executor (ir_executor.ex)
- ✅ Partial - needs standardization
- Interface to IR.Engine
- Artifact transformation
- Result capture

### 6. PVM Executor (pvm_executor.ex)
- NEW MODULE NEEDED
- Interface to PVM
- IR result consumption
- Execution plan generation

### 7. Event Logger (event_logger.ex)
- NEW MODULE NEEDED
- JSONL append-only logging
- Event sequencing
- Timestamp correlation
- Query interface

### 8. Snapshot Manager (snapshot_manager.ex)
- NEW MODULE NEEDED
- Capture state every 25 events
- Store session/job/artifact state
- Enable replay
- Compression/storage optimization

### 9. Telemetry Broadcaster (telemetry_broadcaster.ex)
- NEW MODULE NEEDED
- Phoenix.PubSub integration
- Blackboard (MCP) updates
- Telemetry events
- LiveView updates

### 10. Error Handler (error_handler.ex)
- NEW MODULE NEEDED
- Retry logic (3 attempts)
- Circuit breaker pattern
- Rollback to snapshots
- Error artifact generation

## Implementation Strategy

### Phase 1: Core Infrastructure (2 hours)
- [x] Implementation plan
- [ ] Data structures (Session, Job, Artifact enhancements)
- [ ] Event Logger (JSONL)
- [ ] Snapshot Manager (ETS + File)

### Phase 2: Execution Engine (3 hours)
- [ ] Job Scheduler (planning)
- [ ] Artifact Collector (aggregation)
- [ ] IR Executor (integration)
- [ ] PVM Executor (integration)

### Phase 3: Coordination (2 hours)
- [ ] Telemetry Broadcaster (PubSub)
- [ ] Error Handler (retry/circuit/rollback)
- [ ] Orchestrator enhancement (main loop)

### Phase 4: Testing (3 hours)
- [ ] Unit tests (each module)
- [ ] Integration tests (E2E)
- [ ] Property tests (determinism)
- [ ] Replay validation tests

### Phase 5: Documentation (1 hour)
- [ ] Architecture diagrams
- [ ] API documentation
- [ ] Usage examples
- [ ] Migration guide

## Success Criteria

✅ Orchestrator.dispatch/1 is ONLY entry point
✅ All state changes logged to events.jsonl
✅ Complete deterministic replay from snapshots
✅ Integration with IR Engine and PVM
✅ Comprehensive error handling and recovery
✅ Full test coverage including property tests
✅ Zero compilation warnings
✅ Production-ready error handling

## Timeline

**Total**: 11 hours
**Target Completion**: TBD

## Notes

- Reuse existing Session/Job/Artifact where possible
- Ensure backward compatibility
- Follow ARCHER SUPREME protocols
- Zero-warning compilation mandatory
- Comprehensive test coverage required

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
