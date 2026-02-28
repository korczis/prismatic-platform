# 📋 OSINT MVP Backlog - Tvrdej Implementation Plan
**Version**: 1.0 SUPREME
**Authority**: Archer Supreme Command
**Target**: Complete E2E OSINT/Epistemic MVP Corridor

---

## 🎯 Mission Overview

**Fixed Point**: One end-to-end OSINT/Epistemic MVP corridor:
```
Email/URL → OSINT investigation → crawler/enrichment → Detection Engine →
SessionContext + Blackboard + IR/PVM → persisted result → LiveView Investigation Cockpit
```

**Success Criteria**: When ALL milestones M1-M6 are DONE, the corridor is complete, testable, and production-ready.

---

## 📊 Milestone Status Dashboard

| Milestone | Status | Progress | Risk Level | Dependencies |
|-----------|--------|----------|------------|--------------|
| **M1** - SessionContext Foundation | TODO | 0/4 | Medium | None |
| **M2** - Detection Engine Integration | TODO | 0/3 | Medium | M1 |
| **M3** - Blackboard Memory Layer | TODO | 0/3 | High | M1, M2 |
| **M4** - OSINT Pipeline E2E | TODO | 0/3 | Critical | M1-M3 |
| **M5** - LiveView Cockpit | TODO | 0/2 | Medium | M3, M4 |
| **M6** - Telemetry & Quality Gates | TODO | 0/2 | Low | M4 |

**Overall Progress**: 0/17 tasks completed (0%)

---

# 🚀 Milestone M1 - SessionContext jako fixní bod

**Goal**: Establish SessionContext as the canonical state management layer for all OSINT investigations.

## M1.1 - Kanonický SessionContext struct

**Status**: ⏳ TODO
**Priority**: Critical
**Risk Level**: Low
**Estimated LOC**: 80-120

**Description**:
Create the foundational SessionContext struct that will serve as the central state management for all OSINT investigations. This struct must capture all essential investigation state and provide type safety.

**Definition of Done**:
- [ ] `SessionContext` struct defined with fields:
  - [ ] `id` - Unique investigation identifier (UUID)
  - [ ] `scenario_type` - Type of investigation (:email, :url, :domain, :ip)
  - [ ] `state` - Current investigation state (:pending, :running, :completed, :failed)
  - [ ] `created_at`, `updated_at` - Timestamps for lifecycle tracking
  - [ ] `artifacts` - List of investigation artifacts and evidence
  - [ ] `signals` - List of detection signals from Detection Engine
- [ ] Module documentation explaining:
  - [ ] Role in OSINT pipeline
  - [ ] Lifecycle management
  - [ ] Integration points
- [ ] Type specifications for all public functions
- [ ] Unit tests (minimum 3-5):
  - [ ] Struct creation with valid data
  - [ ] Struct validation (invalid data rejection)
  - [ ] State transitions
  - [ ] Artifact/signal manipulation

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/session_context.ex` (new)
- `apps/prismatic/test/prismatic/session_context_test.exs` (new)

**Integration Points**:
- Must align with existing Investigation models
- Should be compatible with IR/PVM schema expectations
- Must support Blackboard entity relationships

---

## M1.2 - Load/Save/Patch API

**Status**: ⏳ TODO
**Priority**: Critical
**Risk Level**: Medium (persistence layer)
**Dependencies**: M1.1
**Estimated LOC**: 150-200

**Description**:
Implement persistent storage operations for SessionContext using the existing storage infrastructure. Must provide reliable state persistence across investigation sessions.

**Definition of Done**:
- [ ] `SessionContext.Store` module with functions:
  - [ ] `load_session(id)` → `{:ok, session_context} | {:error, reason}`
  - [ ] `save_session(session_context)` → `{:ok, session_context} | {:error, reason}`
  - [ ] `patch_session(id, changes)` → `{:ok, updated_context} | {:error, reason}`
- [ ] Integration with existing storage layer (ETS/Postgres/current choice)
- [ ] Comprehensive tests:
  - [ ] Create and save new session context
  - [ ] Load existing session context
  - [ ] Patch existing session context
  - [ ] Round-trip persistence (save → load → verify identical)
  - [ ] Error handling for invalid IDs
  - [ ] Error handling for corruption/invalid data
- [ ] Atomic operations (no partial saves)
- [ ] Concurrent access safety

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/session_context/store.ex` (new)
- `apps/prismatic/test/prismatic/session_context/store_test.exs` (new)

**Integration Points**:
- Must work with existing storage adapters
- Should leverage existing database migrations
- Must handle storage layer failures gracefully

---

## M1.3 - SessionContext ↔ IR/PVM adaptér

**Status**: ⏳ TODO
**Priority**: High
**Risk Level**: Medium (cross-module integration)
**Dependencies**: M1.1, M1.2
**Estimated LOC**: 100-150

**Description**:
Create bidirectional adapter between SessionContext and IR/PVM system to enable reasoning and analysis workflows over investigation state.

**Definition of Done**:
- [ ] `Prismatic.IrPvm.SessionAdapter` module with functions:
  - [ ] `to_ir(session_context)` → IR-compatible representation
  - [ ] `from_ir(ir_data, session_context)` → updated SessionContext
- [ ] Round-trip integrity tests:
  - [ ] SessionContext → IR → SessionContext (invariants preserved)
  - [ ] Complex scenarios with artifacts and signals
  - [ ] Error cases (malformed IR, missing data)
- [ ] Integration tests with existing IR/PVM pipeline
- [ ] Performance benchmarks (conversion should be <10ms)

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/ir_pvm/session_adapter.ex` (new)
- `apps/prismatic/test/prismatic/ir_pvm/session_adapter_test.exs` (new)
- Integration tests with existing IR/PVM components

**Integration Points**:
- Must work with existing IR/PVM schema
- Should support existing investigation reasoning patterns
- Must maintain backward compatibility with current workflows

---

## M1.4 - SessionContext ↔ Investigations

**Status**: ⏳ TODO
**Priority**: Critical
**Risk Level**: Medium (orchestration changes)
**Dependencies**: M1.2
**Estimated LOC**: 120-180

**Description**:
Integrate SessionContext with the existing Investigation orchestration system to ensure every investigation has proper state management.

**Definition of Done**:
- [ ] Investigation model includes `session_context_id` field
- [ ] Investigation lifecycle integration:
  - [ ] Starting investigation creates new SessionContext (if not exists)
  - [ ] Continuing investigation loads existing SessionContext
  - [ ] Investigation state changes update SessionContext
- [ ] Database migration for Investigation model changes
- [ ] Comprehensive tests:
  - [ ] "Start investigation → SessionContext created"
  - [ ] "Rerun investigation → reuse existing SessionContext"
  - [ ] "Investigation failure → SessionContext state updated"
  - [ ] "Multiple investigations → separate SessionContexts"
- [ ] Backward compatibility with existing investigations
- [ ] Migration strategy for legacy investigations

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/investigations/investigation.ex` (modify)
- Database migration file (new)
- `apps/prismatic/test/prismatic/investigations/session_context_integration_test.exs` (new)
- Update existing investigation tests

**Integration Points**:
- Must work with existing Investigation orchestration
- Should integrate with existing investigation workflows
- Must support investigation replay and debugging

---

# 🔍 Milestone M2 - Detection Engine jako signal pumpa

**Goal**: Establish Detection Engine as the canonical signal generation and processing system for OSINT investigations.

## M2.1 - Kanonický DetectionResult/Signal struct

**Status**: ⏳ TODO
**Priority**: High
**Risk Level**: Low
**Estimated LOC**: 60-90

**Description**:
Standardize the output format from Detection Engine to ensure consistent signal processing across all OSINT verticals.

**Definition of Done**:
- [ ] `DetectionResult` or `Signal` struct with fields:
  - [ ] `score` - Confidence score (0.0-1.0)
  - [ ] `labels` - Classification labels (list of atoms)
  - [ ] `category` - Signal category (:threat, :anomaly, :pattern, :correlation)
  - [ ] `evidence` - Links to source evidence/artifacts
  - [ ] `severity` - Severity level (:low, :medium, :high, :critical)
  - [ ] `source` - Detection engine that generated signal
  - [ ] `metadata` - Additional structured data
- [ ] Validation functions and tests:
  - [ ] Score must be 0.0-1.0 range
  - [ ] Required fields validation
  - [ ] Malformed data rejection
  - [ ] Label normalization
- [ ] Conversion utilities for existing detection outputs

**Files to Create/Modify**:
- `apps/prismatic_detection_engine/lib/prismatic_detection_engine/signal.ex` (new)
- `apps/prismatic_detection_engine/test/signal_test.exs` (new)

**Integration Points**:
- Must be compatible with existing detection engines
- Should work with Blackboard entity storage
- Must support SessionContext integration

---

## M2.2 - Universal Detector API

**Status**: ⏳ TODO
**Priority**: High
**Risk Level**: Medium
**Dependencies**: M2.1
**Estimated LOC**: 200-300

**Description**:
Create a unified API over the existing universal detector to provide stable, testable detection capabilities with standardized signal output.

**Definition of Done**:
- [ ] `DetectionEngine.Universal` module with function:
  - [ ] `run_detection(context, input)` → `{:ok, [DetectionResult]} | {:error, reason}`
- [ ] Support for multiple input types:
  - [ ] Email addresses
  - [ ] URLs and domains
  - [ ] IP addresses
  - [ ] Text content
- [ ] Comprehensive tests:
  - [ ] Simple input scenarios (email, URL)
  - [ ] Enriched input scenarios (with context)
  - [ ] Error cases (invalid input, timeouts)
  - [ ] Multiple signal generation
- [ ] No I/O side effects outside defined boundaries
- [ ] Configurable timeout and retry logic

**Files to Create/Modify**:
- `apps/prismatic_detection_engine/lib/prismatic_detection_engine/universal.ex` (modify existing)
- `apps/prismatic_detection_engine/test/universal_test.exs` (new/modify)

**Integration Points**:
- Must work with existing universal detector
- Should integrate with current detection workflows
- Must provide stable API for SessionContext integration

---

## M2.3 - SessionContext ↔ Detection Engine integration

**Status**: ⏳ TODO
**Priority**: Critical
**Risk Level**: Medium
**Dependencies**: M1.*, M2.1, M2.2
**Estimated LOC**: 100-150

**Description**:
Integrate Detection Engine with SessionContext to enable signal generation and storage as part of investigation workflows.

**Definition of Done**:
- [ ] Helper function:
  - [ ] `run_detection_for_session(session_context, input)` → `{:ok, updated_context}`
- [ ] SessionContext updates with detection signals:
  - [ ] Signals appended to session state
  - [ ] Signal metadata preserved
  - [ ] Detection timestamps recorded
- [ ] Comprehensive integration tests:
  - [ ] Session before detection vs after detection
  - [ ] Signal count verification
  - [ ] SessionContext invariants preserved
  - [ ] Multiple detection rounds accumulate signals
- [ ] Integration with existing detection workflows

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/detection_engine/session_integration.ex` (new)
- `apps/prismatic/test/prismatic/detection_engine/session_integration_test.exs` (new)

**Integration Points**:
- Must integrate M1 SessionContext with M2 Detection Engine
- Should work with existing investigation orchestration
- Must support signal aggregation and analysis

---

# 🧠 Milestone M3 - Blackboard jako paměť signálů

**Goal**: Establish Blackboard as the unified memory and correlation layer for OSINT signals and entities.

## M3.1 - Ingestion pipeline: Signals → Blackboard

**Status**: ⏳ TODO
**Priority**: High
**Risk Level**: Medium
**Dependencies**: M2.*, existing Blackboard
**Estimated LOC**: 150-200

**Description**:
Create ingestion pipeline to store detection signals in Blackboard for persistence, querying, and correlation analysis.

**Definition of Done**:
- [ ] `Blackboard.ingest_signals(session_context, signals)` function
- [ ] Signal to Blackboard entity conversion:
  - [ ] Proper entity type mapping
  - [ ] Metadata preservation
  - [ ] Relationship creation between signals and investigation
- [ ] Comprehensive tests:
  - [ ] Signal count matches Blackboard node/record count
  - [ ] Signal metadata properly stored
  - [ ] Relationship integrity maintained
  - [ ] Duplicate signal handling strategy implemented and tested
- [ ] Performance optimizations for bulk ingestion
- [ ] Error handling for Blackboard failures

**Files to Create/Modify**:
- `apps/prismatic_blackboard/lib/prismatic_blackboard/ingestion.ex` (new)
- `apps/prismatic_blackboard/test/ingestion_test.exs` (new)

**Integration Points**:
- Must work with existing Blackboard infrastructure
- Should integrate with M2 Detection signals
- Must support efficient querying patterns

---

## M3.2 - Query API pro OSINT Investigations

**Status**: ⏳ TODO
**Priority**: Medium
**Risk Level**: Low
**Dependencies**: M3.1
**Estimated LOC**: 100-150

**Description**:
Provide query interface for OSINT investigations to retrieve and analyze stored signals and entities from Blackboard.

**Definition of Done**:
- [ ] Query functions:
  - [ ] `list_signals_for_session(session_id)` → `[Signal]`
  - [ ] `get_top_signals_for_session(session_id, limit)` → `[Signal]`
  - [ ] `list_entities_for_session(session_id)` → `[Entity]`
  - [ ] `find_related_signals(signal_id, opts)` → `[Signal]`
- [ ] API module with tests using fixture/real data
- [ ] LiveView-compatible API design:
  - [ ] Pagination support
  - [ ] Filtering capabilities
  - [ ] Sorting options
- [ ] Performance optimization for common query patterns
- [ ] Caching layer for frequently accessed data

**Files to Create/Modify**:
- `apps/prismatic_blackboard/lib/prismatic_blackboard/queries/osint.ex` (new)
- `apps/prismatic_blackboard/test/queries/osint_test.exs` (new)

**Integration Points**:
- Must work with M3.1 ingested data
- Should be optimized for LiveView usage patterns
- Must support investigation analysis workflows

---

## M3.3 - IR/PVM ↔ Blackboard bridge

**Status**: ⏳ TODO
**Priority**: Critical
**Risk Level**: High (reasoning integration)
**Dependencies**: M1.*, M3.*
**Estimated LOC**: 200-300

**Description**:
Bridge Blackboard signal data with IR/PVM reasoning pipeline to enable intelligent analysis and correlation of investigation data.

**Definition of Done**:
- [ ] `build_ir_from_blackboard(session_context_id)` helper function
- [ ] Blackboard to IR conversion:
  - [ ] Signal aggregation and summarization
  - [ ] Entity relationship mapping
  - [ ] Context preservation for reasoning
- [ ] Comprehensive tests:
  - [ ] IR generation from multiple investigation data types
  - [ ] Complex signal correlation scenarios
  - [ ] Edge cases (empty data, malformed signals)
- [ ] Integration with existing reasoning pipeline
- [ ] Performance benchmarks (large signal sets)

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/ir_pvm/blackboard_bridge.ex` (new)
- `apps/prismatic/test/prismatic/ir_pvm/blackboard_bridge_test.exs` (new)

**Integration Points**:
- Must bridge M3 Blackboard with existing IR/PVM
- Should enable reasoning over investigation data
- Must support complex correlation and analysis workflows

---

# 🔄 Milestone M4 - OSINT Investigation pipeline (koridor)

**Goal**: Create unified E2E OSINT investigation pipeline that coordinates all components into one coherent workflow.

## M4.1 - Canonical OSINT orchestrator

**Status**: ⏳ TODO
**Priority**: Critical (E2E foundation)
**Risk Level**: High
**Dependencies**: M1-M3
**Estimated LOC**: 300-500

**Description**:
Build the central orchestrator that coordinates the complete OSINT investigation workflow from input to final result.

**Definition of Done**:
- [ ] `Osint.Core` or `Investigations.Runner` module with main function:
  - [ ] `run_investigation(input)` or `run_investigation(session_id, input)`
- [ ] Standard pipeline steps implemented:
  - [ ] **Ingest** - Input validation and normalization
  - [ ] **Crawl** - Data collection from various sources
  - [ ] **Enrich** - Data enrichment and context addition
  - [ ] **Detect** - Signal generation via Detection Engine
  - [ ] **Persist** - Storage in SessionContext and Blackboard
  - [ ] **Notify** - Results notification and workflow completion
- [ ] Integration tests:
  - [ ] Full "happy path" E2E test with real data flow
  - [ ] Each step verification (inputs/outputs)
  - [ ] Error propagation and handling
- [ ] Async/concurrent processing where appropriate
- [ ] Proper error handling and rollback mechanisms

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/osint/core.ex` (new)
- `apps/prismatic/test/prismatic/osint/core_test.exs` (new)

**Integration Points**:
- Must coordinate all M1-M3 components
- Should work with existing crawler and enrichment systems
- Must provide foundation for M4.2 smoke test

---

## M4.2 - Mix task: OSINT E2E smoke

**Status**: ⏳ TODO
**Priority**: High
**Risk Level**: Low
**Dependencies**: M4.1
**Estimated LOC**: 80-120

**Description**:
Create runnable smoke test to validate complete E2E OSINT pipeline functionality using test data.

**Definition of Done**:
- [ ] `mix osint.mvp_smoke` mix task
- [ ] Task execution with test data:
  - [ ] Predefined test inputs (safe email/URL)
  - [ ] Complete investigation workflow
  - [ ] Verification of all pipeline steps
- [ ] Success criteria validation:
  - [ ] Investigation completes successfully
  - [ ] SessionContext properly updated
  - [ ] Signals generated and stored
  - [ ] Blackboard contains expected data
- [ ] Exit codes:
  - [ ] 0 for success
  - [ ] Non-zero for failure with clear error message
- [ ] Comprehensive logging of pipeline progress
- [ ] Cleanup after test completion

**Files to Create/Modify**:
- `apps/prismatic/lib/mix/tasks/osint/mvp_smoke.ex` (new)
- Test fixtures and data files

**Integration Points**:
- Must use M4.1 orchestrator
- Should validate all M1-M3 integrations
- Must be suitable for CI/CD pipeline integration

---

## M4.3 - Error & timeout handling

**Status**: ⏳ TODO
**Priority**: High
**Risk Level**: Medium
**Dependencies**: M4.1
**Estimated LOC**: 200-300

**Description**:
Add robust error handling and timeout management to ensure OSINT pipeline operates reliably in production conditions.

**Definition of Done**:
- [ ] Comprehensive error handling for:
  - [ ] Invalid/malformed input data
  - [ ] Crawler timeouts and failures
  - [ ] External registry errors and unavailability
  - [ ] Storage layer failures
  - [ ] Detection engine errors
- [ ] Timeout management:
  - [ ] Configurable timeouts for each pipeline step
  - [ ] Graceful degradation when components unavailable
  - [ ] Partial results handling
- [ ] Edge case tests covering:
  - [ ] Network failures
  - [ ] Malicious input handling
  - [ ] Resource exhaustion scenarios
  - [ ] Concurrent investigation limits
- [ ] No uncaught exceptions in E2E pipeline
- [ ] Proper error logging and metrics

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/osint/error_handling.ex` (new)
- `apps/prismatic/test/prismatic/osint/error_handling_test.exs` (new)
- Error handling additions to M4.1 orchestrator

**Integration Points**:
- Must work with M4.1 orchestrator
- Should provide production-ready reliability
- Must support operational monitoring and alerting

---

# 🖥️ Milestone M5 - LiveView Investigation Cockpit

**Goal**: Provide web-based investigation cockpit for viewing and managing OSINT investigations.

## M5.1 - Investigation detail screen

**Status**: ⏳ TODO
**Priority**: Medium
**Risk Level**: Medium (UI complexity)
**Dependencies**: M3.*, M4.*
**Estimated LOC**: 300-400

**Description**:
Build LiveView interface for viewing detailed investigation results, progress, and signals.

**Definition of Done**:
- [ ] Route `/investigations/:id` in web application
- [ ] LiveView module displaying:
  - [ ] **Basic metadata** - Investigation ID, type, status, timestamps
  - [ ] **Timeline view** - Pipeline steps and their completion status
  - [ ] **Signals view** - Detection results with scoring and details
  - [ ] **Artifacts view** - Collected evidence and source data
  - [ ] **Raw data access** - For debugging and analysis
- [ ] LiveView tests:
  - [ ] Basic state rendering with fixture data
  - [ ] Error state handling (missing investigation)
  - [ ] Real-time updates (if investigation in progress)
- [ ] Responsive design using existing design system
- [ ] Navigation integration with existing web interface

**Files to Create/Modify**:
- `apps/prismatic_web/lib/prismatic_web/investigations/investigation_live.ex` (new)
- `apps/prismatic_web/lib/prismatic_web/investigations/investigation_live.html.heex` (new)
- Router updates for new route
- `apps/prismatic_web/test/prismatic_web/investigations/investigation_live_test.exs` (new)

**Integration Points**:
- Must read from M3 Blackboard queries
- Should display M1 SessionContext information
- Must integrate with existing web application

---

## M5.2 - SessionContext visualization

**Status**: ⏳ TODO
**Priority**: Low
**Risk Level**: Low
**Dependencies**: M1.*, M5.1
**Estimated LOC**: 100-150

**Description**:
Add SessionContext state visualization to investigation detail screen for debugging and monitoring.

**Definition of Done**:
- [ ] SessionContext data display in M5.1 screen:
  - [ ] Current state and status
  - [ ] Last update timestamp
  - [ ] Artifact and signal counters
  - [ ] Investigation progress indicators
- [ ] Debug information panel:
  - [ ] Raw SessionContext data (collapsible)
  - [ ] State transition history
  - [ ] Performance metrics
- [ ] Tests verifying fixture data display
- [ ] Real-time updates when SessionContext changes

**Files to Create/Modify**:
- Updates to M5.1 LiveView components
- Additional test coverage for SessionContext display

**Integration Points**:
- Must display M1 SessionContext data
- Should integrate with M5.1 investigation screen
- Must support debugging and operational monitoring

---

# 📊 Milestone M6 - Telemetry & Quality gates

**Goal**: Ensure OSINT MVP corridor is observable, measurable, and maintains high quality standards.

## M6.1 - Telemetry hooks v OSINT pipeline

**Status**: ⏳ TODO
**Priority**: Medium
**Risk Level**: Low
**Dependencies**: M4.*
**Estimated LOC**: 100-150

**Description**:
Add comprehensive telemetry and metrics to OSINT pipeline for operational monitoring and performance analysis.

**Definition of Done**:
- [ ] Telemetry events implemented:
  - [ ] `osint_investigation_started` (investigation_id, type, timestamp)
  - [ ] `osint_investigation_completed` (investigation_id, duration, signal_count)
  - [ ] `osint_investigation_failed` (investigation_id, error_type, stage)
  - [ ] `osint_investigation_duration_ms` (investigation_id, stage, duration)
  - [ ] `osint_signal_generated` (signal_type, source, score)
- [ ] Integration with existing telemetry infrastructure
- [ ] Tests verifying telemetry calls:
  - [ ] Mock handlers verify event emission
  - [ ] Event data validation
  - [ ] No telemetry failures break pipeline
- [ ] Performance impact analysis (<1% overhead)

**Files to Create/Modify**:
- `apps/prismatic/lib/prismatic/osint/telemetry.ex` (new)
- `apps/prismatic/test/prismatic/osint/telemetry_test.exs` (new)
- Telemetry calls added to M4.1 orchestrator

**Integration Points**:
- Must integrate with existing telemetry patterns
- Should work with operational monitoring systems
- Must provide production-ready observability

---

## M6.2 - CI gate: OSINT E2E + warnings

**Status**: ⏳ TODO
**Priority**: Medium
**Risk Level**: Low
**Dependencies**: M4.2, existing CI infrastructure
**Estimated LOC**: 50-80 (config)

**Description**:
Add CI/CD pipeline integration to ensure OSINT MVP corridor remains functional and warning-free.

**Definition of Done**:
- [ ] CI job configuration:
  - [ ] Runs `mix osint.mvp_smoke` task
  - [ ] Fails pipeline on task failure
  - [ ] Fails pipeline on new warnings in OSINT core apps
- [ ] GitLab CI configuration committed and tested:
  - [ ] Job runs in appropriate pipeline stage
  - [ ] Proper dependencies on other CI jobs
  - [ ] Clear failure reporting
- [ ] Test run demonstrating:
  - [ ] Successful smoke test pass
  - [ ] Warning detection and pipeline failure
  - [ ] Clear error reporting in CI logs

**Files to Create/Modify**:
- `.gitlab-ci.yml` updates (or equivalent CI config)
- Documentation for CI integration

**Integration Points**:
- Must use M4.2 smoke test
- Should integrate with existing CI/CD pipeline
- Must maintain quality standards for OSINT corridor

---

## 📈 Success Metrics

The OSINT MVP corridor is considered **COMPLETE** when:

- [ ] All milestones M1-M6 are marked **DONE**
- [ ] `mix osint.mvp_smoke` executes successfully end-to-end
- [ ] All quality gates pass without warnings
- [ ] LiveView cockpit displays real investigation data
- [ ] E2E path is documented and reproducible
- [ ] CI/CD pipeline validates corridor integrity

**Performance Targets**:
- [ ] Investigation completion: <60 seconds for standard input
- [ ] Signal generation: <10 seconds for detection phase
- [ ] UI responsiveness: <3 seconds for data loading
- [ ] Storage operations: <1 second for SessionContext save/load

**Quality Targets**:
- [ ] Zero compilation warnings in OSINT core
- [ ] 100% test coverage for new components
- [ ] Zero Credo violations in strict mode
- [ ] Complete documentation for all public APIs

---

## 🎯 Implementation Priority

**Phase 1**: Foundation (M1.1 → M1.2 → M1.3 → M1.4)
**Phase 2**: Detection (M2.1 → M2.2 → M2.3)
**Phase 3**: Memory (M3.1 → M3.2 → M3.3)
**Phase 4**: Pipeline (M4.1 → M4.2 → M4.3)
**Phase 5**: Interface (M5.1 → M5.2)
**Phase 6**: Operations (M6.1 → M6.2)

**Each task should be completed in 200-300 LOC increments with full test coverage.**

---

*This backlog represents the complete roadmap to the OSINT MVP corridor. No deviations, no additional features, no scope creep. Execute with precision and discipline.*

**Status**: Ready for implementation
**Authority**: Archer Supreme Command
**Confidence Level**: Inevitable Success ⚔️

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
