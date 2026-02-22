# OSINT MVP: E2E Flow – Explicitní Definice

**Datum**: 2025-11-17
**Verze**: 1.0 (Run #2 Output)
**Typ**: E2E Sekvenční Diagram (BEZ IMPLEMENTACE)
**Cíl**: Definovat **1 fixní scénář** Email/URL → OSINT Investigation → Report

---

## 🎯 Executive Summary

**Zjištění**: Existují **DVA paralelní systémy** pro OSINT investigations:

1. **Legacy System** (Prismatic.OSINT.InvestigationOrchestrator)
   - GenServer-based orchestration
   - ETS storage for fast lookups
   - Phoenix.PubSub broadcasting
   - ⚠️  **NO MCP integration** (GAP!)
   - Status: Production-ready, ~1,667 LOC

2. **Modern System** (Prismatic.Investigations.EpistemicRun)
   - Database-backed (PostgreSQL)
   - MCP Blackboard coordination support
   - Structured lifecycle states
   - IR/reasoning pipeline integration
   - Status: Newer architecture, Wave 1 foundations complete

**Recommendation**: **Use Modern System (Epistemic) for MVP** - has MCP support required by Wave 2.

---

## 📐 E2E Sekvenční Diagram (Fixní Scénář)

**Scénář**: `user@example.com` → Email OSINT Investigation → Comprehensive Report

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                     STEP 0: INPUT (LiveView UI)                              │
└──────────────────────────────────────────────────────────────────────────────┘

User Action:
  Navigate to /osint/investigate
  Enter email: "user@example.com"
  Select operation_profile: "comprehensive"
  Click "Start Investigation"

┌────────────────────────────────────────────┐
│ LiveView Handler                           │
├────────────────────────────────────────────┤
│ File: apps/prismatic_web/lib/              │
│       prismatic_web/live/                  │
│       osint_investigate_live.ex            │
│                                            │
│ Function: handle_event(                   │
│   "start_investigation",                   │
│   %{"query" => email},                     │
│   socket                                   │
│ )                                          │
│                                            │
│ Line: ~97-100                              │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                  STEP 1A: CASE CREATION (Database)                          │
└─────────────────────────────────────────────────────────────────────────────┘

Database Layer:
  Create investigation_cases record

┌────────────────────────────────────────────┐
│ Investigations Context                     │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/        │
│       investigations.ex                    │
│                                            │
│ Function: create_case/1                    │
│                                            │
│ Calls:                                     │
│   %Case{}                                  │
│   |> Case.changeset(%{                    │
│        identifier: "user@example.com",    │
│        identifier_type: :email,            │
│        status: :initialized,               │
│        priority: :high                     │
│      })                                    │
│   |> Repo.insert()                         │
│                                            │
│ Returns: {:ok, %Case{id: case_id}}        │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│              STEP 1B: RUN INITIALIZATION (Epistemic Pipeline)               │
└─────────────────────────────────────────────────────────────────────────────┘

Create EpistemicRun record and initialize MCP coordination

┌────────────────────────────────────────────┐
│ Investigations Context                     │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/        │
│       investigations.ex                    │
│                                            │
│ Function: create_epistemic_run/2           │
│                                            │
│ Calls:                                     │
│   %EpistemicRun{}                          │
│   |> EpistemicRun.changeset(%{            │
│        case_id: case_id,                   │
│        status: :pending,                   │
│        mcp_context: %{                     │
│          blackboard_key: "run-#{run_id}", │
│          society_id: "osint-society",      │
│          run_metadata: %{}                 │
│        }                                   │
│      })                                    │
│   |> Repo.insert()                         │
│                                            │
│ Schema: apps/prismatic/lib/prismatic/      │
│         investigations/epistemic_run.ex    │
│                                            │
│ Table: epistemic_runs                      │
│                                            │
│ Returns: {:ok, %EpistemicRun{id: run_id}} │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                STEP 2: ORCHESTRATION KICKOFF                                │
└─────────────────────────────────────────────────────────────────────────────┘

Option A: Legacy Orchestrator (GenServer)

┌────────────────────────────────────────────┐
│ InvestigationOrchestrator                  │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/osint/  │
│       investigation_orchestrator.ex        │
│                                            │
│ Function: start_investigation/1            │
│ Line: 129                                  │
│                                            │
│ Calls:                                     │
│   GenServer.call(                          │
│     __MODULE__,                            │
│     {:start_investigation, %{              │
│       type: :email,                        │
│       target: "user@example.com",          │
│       operation_profile: :comprehensive,   │
│       sources: [:all]                      │
│     }},                                    │
│     30_000                                 │
│   )                                        │
│                                            │
│ GenServer Handler:                         │
│   handle_call(                             │
│     {:start_investigation, params},        │
│     _from,                                 │
│     state                                  │
│   )                                        │
│   Line: 194                                │
│                                            │
│ Actions:                                   │
│   1. Generate investigation_id             │
│   2. Validate params                       │
│   3. Initialize investigation struct       │
│   4. Store in ETS                          │
│   5. Send {:execute_investigation, id}     │
│   6. Broadcast via Phoenix.PubSub          │
│                                            │
│ ⚠️  GAP: NO MCP integration                │
└────────────────┬───────────────────────────┘
                 │
                 │ (async message)
                 ▼

Option B: Modern Epistemic Coordinator (Recommended for MVP)

┌────────────────────────────────────────────┐
│ RunCoordinator (WAVE 2 - TO BE CREATED)    │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/        │
│       run_coordinator.ex                   │
│       (⚠️  DOES NOT EXIST YET)             │
│                                            │
│ Function: start_run/2                      │
│                                            │
│ Proposed Implementation:                   │
│   def start_run(case_id, run_id) do       │
│     # 1. Update run status                 │
│     Investigations.update_run_status(      │
│       run_id,                              │
│       :initializing                        │
│     )                                      │
│                                            │
│     # 2. Post to MCP Blackboard            │
│     blackboard_frame = %{                  │
│       id: "run-#{run_id}",                 │
│       type: "epistemic_run",               │
│       content: %{                          │
│         case_id: case_id,                  │
│         run_id: run_id,                    │
│         status: "initializing",            │
│         target: email,                     │
│         profile: :comprehensive            │
│       }                                    │
│     }                                      │
│                                            │
│     MCP.Client.post(                       │
│       "/blackboard/put",                   │
│       blackboard_frame                     │
│     )                                      │
│                                            │
│     # 3. Trigger orchestrator              │
│     InvestigationOrchestrator.             │
│       start_investigation(...)             │
│                                            │
│     # 4. Subscribe to PubSub               │
│     Phoenix.PubSub.subscribe(              │
│       Prismatic.PubSub,                    │
│       "investigation:#{run_id}"            │
│     )                                      │
│   end                                      │
│                                            │
│ ⚠️  WAVE 2 GAP: This module missing        │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│              STEP 3: OSINT COLLECTION (Sources & Crawling)                  │
└─────────────────────────────────────────────────────────────────────────────┘

Orchestrator executes parallel source queries

┌────────────────────────────────────────────┐
│ InvestigationOrchestrator                  │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/osint/  │
│       investigation_orchestrator.ex        │
│                                            │
│ Handler: handle_info(                      │
│   {:execute_investigation, id},            │
│   state                                    │
│ )                                          │
│ Line: 382                                  │
│                                            │
│ Actions:                                   │
│   1. Update state to :collecting           │
│   2. Select sources (27K+ registry)        │
│   3. Query sources in parallel             │
│      (Task.async_stream, 25 concurrent)    │
│   4. Collect results                       │
│   5. Aggregate findings                    │
│                                            │
│ ⚠️  GAP: select_sources function NOT       │
│          FOUND in codebase (private?)      │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────┐
│ Source Registry (27K+ Sources)             │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/osint/  │
│       sources_loader.ex                    │
│ LOC: 663 lines                             │
│                                            │
│ Initialization:                            │
│   File: sources_initializer.ex             │
│   GenServer started on app boot            │
│   Loads 27K+ sources into memory           │
│                                            │
│ Source Behavior:                           │
│   File: sources/source_behaviour.ex        │
│   LOC: 372 lines                           │
│                                            │
│   Callbacks:                               │
│     @callback search(query, opts)          │
│     @callback get_details(source_id, opts) │
│     @callback health_check()               │
│     @callback rate_limit_info()            │
│                                            │
│ Adapters:                                  │
│   - email_intelligence_adapter.ex (435 LOC)│
│   - social_media adapters                  │
│   - business_registry adapters             │
│   - czech_legal adapters                   │
│   - domain_intelligence adapters           │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────┐
│ Crawler Pipeline                           │
├────────────────────────────────────────────┤
│ File: apps/prismatic_crawler/lib/          │
│       prismatic_crawler/                   │
│       pipeline_orchestrator.ex             │
│                                            │
│ Pipeline: Fetch → Parse → Store → Summarize│
│                                            │
│ Components:                                │
│   - http_client.ex (Req-based)             │
│   - llm_extractor.ex (LLM extraction)      │
│   - state_manager.ex (crawl state)         │
│                                            │
│ Czech Legal Agents (GenServer):            │
│   File: apps/prismatic/lib/prismatic/osint/│
│         czech_legal/agents/                │
│   - court_cases_agent.ex                   │
│   - executors_agent.ex                     │
│   - isir_agent.ex (Insolvency registry)    │
│   - aggregator_agent.ex                    │
│                                            │
│ Returns: Raw findings per source           │
└────────────────┬───────────────────────────┘
                 │
                 │ (findings collected)
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│              STEP 4: DETECTION & SCORING (Analysis Layer)                   │
└─────────────────────────────────────────────────────────────────────────────┘

Detection Engine analyzes findings

┌────────────────────────────────────────────┐
│ PrismaticDetectionEngine                   │
├────────────────────────────────────────────┤
│ File: apps/prismatic_detection_engine/lib/ │
│       prismatic_detection_engine/          │
│                                            │
│ Modules:                                   │
│   - universal_detector.ex                  │
│     Pattern detection across findings      │
│                                            │
│   - threat_analyzer.ex                     │
│     Threat assessment and scoring          │
│                                            │
│   - entity_correlator.ex                   │
│     Cross-reference findings               │
│                                            │
│   - quality_validator.ex                   │
│     Data quality checks                    │
│                                            │
│   - pattern_detector.ex                    │
│     Pattern matching                       │
│                                            │
│   - competitive_analyzer.ex                │
│     Competitive intelligence               │
│                                            │
│ ⚠️  CRITICAL GAP:                          │
│   Integration with InvestigationOrchestrator│
│   is MINIMAL. Detection not called from    │
│   orchestrator workflow!                   │
│                                            │
│ Expected Integration (NOT IMPLEMENTED):    │
│   After source collection, orchestrator    │
│   should call:                             │
│                                            │
│   DetectionEngine.analyze_findings(%{      │
│     investigation_id: id,                  │
│     findings: raw_findings                 │
│   })                                       │
│   # => {:ok, analyzed_findings}            │
│                                            │
│ Returns:                                   │
│   %{                                       │
│     findings: enhanced_findings,           │
│     threats: threat_scores,                │
│     correlations: entity_links,            │
│     confidence: confidence_scores          │
│   }                                        │
└────────────────┬───────────────────────────┘
                 │
                 │ (analyzed findings)
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│              STEP 5A: BLACKBOARD COORDINATION (MCP)                         │
└─────────────────────────────────────────────────────────────────────────────┘

Store findings in MCP Blackboard for multi-instance coordination

┌────────────────────────────────────────────┐
│ PrismaticBlackboard                        │
├────────────────────────────────────────────┤
│ File: apps/prismatic_blackboard/lib/       │
│       prismatic_blackboard.ex              │
│                                            │
│ API:                                       │
│   PrismaticBlackboard.put(pid, frame)      │
│                                            │
│ Frame Structure:                           │
│   %{                                       │
│     id: "finding-#{uuid}",                 │
│     type: "osint_finding",                 │
│     content: %{                            │
│       investigation_id: id,                │
│       source: "email_intelligence",        │
│       finding: finding_data,               │
│       confidence: 0.85,                    │
│       threat_score: 0.3                    │
│     },                                     │
│     metadata: %{                           │
│       priority: "high",                    │
│       timestamp: DateTime.utc_now()        │
│     }                                      │
│   }                                        │
│                                            │
│ Memory Tiers:                              │
│   - Hot Memory (ETS) - frequent access     │
│   - Warm Memory - moderate access          │
│   - Cold Memory - infrequent access        │
│   - Pattern Memory - extracted patterns    │
│   - Stats Memory - aggregated metrics      │
│                                            │
│ Performance:                               │
│   >10,000 ops/sec, <1ms latency            │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────┐
│ MCP Server Integration                     │
├────────────────────────────────────────────┤
│ File: apps/prismatic_mcp/lib/              │
│       prismatic_mcp/server.ex              │
│                                            │
│ 27 MCP Tools Available:                    │
│   Blackboard Operations:                   │
│     - blackboard_put                       │
│     - blackboard_get                       │
│     - blackboard_query                     │
│     - blackboard_update                    │
│     - blackboard_delete                    │
│     - blackboard_list_all                  │
│     - blackboard_health                    │
│     - blackboard_memory_stats              │
│                                            │
│   Platform Intelligence:                   │
│     - compilation_status                   │
│     - test_results                         │
│     - quality_metrics                      │
│     - credo_violations                     │
│     - dialyzer_status                      │
│     - coverage_report                      │
│     - benchmark_results                    │
│                                            │
│   Coordination:                            │
│     - agent_status                         │
│     - coordination_state                   │
│     - platform_health                      │
│                                            │
│ ⚠️  WAVE 2 GAP:                            │
│   RunCoordinator NOT wired to MCP          │
│   Investigation results NOT posted to      │
│   blackboard automatically                 │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│              STEP 5B: IR/PVM REASONING (Optional Enhancement)               │
└─────────────────────────────────────────────────────────────────────────────┘

Intermediate Representation for reasoning (Phase 7 Complete)

┌────────────────────────────────────────────┐
│ IR/PVM Architecture                        │
├────────────────────────────────────────────┤
│ File: apps/prismatic_ir_pvm/lib/           │
│                                            │
│ HIR (High-Level IR):                       │
│   File: ir_pipeline/hir.ex                 │
│   Workflow + Strategy representation       │
│                                            │
│ MIR (Mid-Level IR):                        │
│   File: ir_pipeline/mir.ex                 │
│   Phases + Operations                      │
│                                            │
│ LIR (Low-Level IR):                        │
│   File: ir_pipeline/lir.ex                 │
│   DAG (Directed Acyclic Graph)             │
│   Nodes + Edges                            │
│                                            │
│ PVM (Virtual Machine):                     │
│   File: pvm/instruction.ex                 │
│   33 Instructions (Phase 7 complete):      │
│     - Core (11): read_data, transform,     │
│       aggregate, branch, call_tool, etc.   │
│     - IO/Crawling (12): http_fetch,        │
│       browser_script, pagination, etc.     │
│     - Extraction (10): parse_html,         │
│       extract_pattern, json_transform, etc.│
│                                            │
│ ⚠️  INTEGRATION GAP:                       │
│   IR/PVM NOT integrated with OSINT         │
│   orchestrator. No compilation from        │
│   investigation to IR/PVM programs.        │
│                                            │
│ Future Integration:                        │
│   InvestigationOrchestrator could compile  │
│   investigation plan to IR, then execute   │
│   via PVM for advanced reasoning.          │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│              STEP 6: PERSISTENCE (Database Storage)                         │
└─────────────────────────────────────────────────────────────────────────────┘

Store results in PostgreSQL

┌────────────────────────────────────────────┐
│ Investigations Context                     │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/        │
│       investigations.ex                    │
│                                            │
│ Function: store_run_result/2               │
│                                            │
│ Calls:                                     │
│   %IRResult{}                              │
│   |> IRResult.changeset(%{                │
│        run_id: run_id,                     │
│        result_type: "osint_finding",       │
│        data: finding_data,                 │
│        confidence: 0.85,                   │
│        metadata: %{                        │
│          source: "email_intelligence",     │
│          timestamp: DateTime.utc_now()     │
│        }                                   │
│      })                                    │
│   |> Repo.insert()                         │
│                                            │
│ Schema: apps/prismatic/lib/prismatic/      │
│         investigations/ir_result.ex        │
│                                            │
│ Table: ir_results                          │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────┐
│ Database Tables (PostgreSQL)               │
├────────────────────────────────────────────┤
│ Tables:                                    │
│   1. investigation_cases                   │
│      - id (UUID)                           │
│      - identifier (email/URL/IČO)          │
│      - identifier_type                     │
│      - status, priority, title             │
│      - metadata (JSONB)                    │
│      - tags (array)                        │
│                                            │
│   2. epistemic_runs                        │
│      - id (UUID)                           │
│      - case_id (FK)                        │
│      - status (lifecycle state)            │
│      - progress (JSONB)                    │
│      - mcp_context (JSONB)                 │
│      - started_at, completed_at            │
│                                            │
│   3. ir_results                            │
│      - id (UUID)                           │
│      - run_id (FK)                         │
│      - result_type                         │
│      - data (JSONB)                        │
│      - confidence (float)                  │
│      - metadata (JSONB)                    │
│                                            │
│   4. epistemic_reports                     │
│      - id (UUID)                           │
│      - run_id (FK)                         │
│      - report_content (markdown)           │
│      - summary (text)                      │
│      - generated_at                        │
│                                            │
│ Indexes:                                   │
│   - GIN indexes on JSONB fields            │
│   - B-tree indexes on FKs                  │
│   - Composite indexes for queries          │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────┐
│ Meilisearch Sync (Full-Text Search)       │
├────────────────────────────────────────────┤
│ File: apps/prismatic/lib/prismatic/osint/  │
│       meilisearch_sync_worker.ex           │
│ LOC: 516 lines (GenServer)                 │
│                                            │
│ Background sync to Meilisearch             │
│ for full-text search on findings           │
│                                            │
│ Config File:                               │
│   meilisearch_config.ex (454 LOC)          │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│              STEP 7: UI / LIVEVIEW (Report Display)                         │
└─────────────────────────────────────────────────────────────────────────────┘

Display results in LiveView

┌────────────────────────────────────────────┐
│ OSINT Investigate Live (Main Dashboard)   │
├────────────────────────────────────────────┤
│ File: apps/prismatic_web/lib/              │
│       prismatic_web/live/                  │
│       osint_investigate_live.ex            │
│                                            │
│ mount/3:                                   │
│   - Subscribe to Phoenix.PubSub:           │
│     * "investigations"                     │
│     * "osint_updates"                      │
│   - Load investigations from DB            │
│   - Assign metrics                         │
│                                            │
│ handle_event("start_investigation"):       │
│   Line: 97                                 │
│   Calls:                                   │
│     PersonInvestigationOrchestrator.       │
│       start_investigation(query, ...)      │
│                                            │
│ handle_info (PubSub events):               │
│   - {:investigation_started, id}           │
│   - {:progress_update, id, progress}       │
│   - {:investigation_completed, id}         │
│                                            │
│ ⚠️  WAVE 2 GAP: Missing LiveView pages:    │
│   - Cases list page (150 LOC)              │
│   - Case detail page (180 LOC)             │
│   - Run progress page (220 LOC)            │
│   - Investigation form component (100 LOC) │
└────────────────┬───────────────────────────┘
                 │
                 ▼
┌────────────────────────────────────────────┐
│ Supporting LiveViews                       │
├────────────────────────────────────────────┤
│ Files: apps/prismatic_web/lib/             │
│        prismatic_web/live/                 │
│                                            │
│ ✅ osint_reports_live.ex                   │
│    Report generation & export              │
│                                            │
│ ✅ osint_timeline_live.ex                  │
│    Timeline visualization                  │
│                                            │
│ ✅ osint_graph_live.ex                     │
│    Graph/network visualization             │
│                                            │
│ ✅ osint_person_profile_live.ex            │
│    Person profile display                  │
│                                            │
│ ✅ czech_legal_osint_live.ex               │
│    Czech legal data UI                     │
│                                            │
│ Total: 17 LiveView modules (~4,200 LOC)    │
└────────────────────────────────────────────┘
```

---

## 🗺️ Detailed File Mapping per Step

### STEP 0: Input (LiveView UI)

**Status**: ✅ EXISTS (basic implementation)

| Component | File | LOC | Function | Line | Status |
|-----------|------|-----|----------|------|--------|
| Main Dashboard | `apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex` | ~500 | `handle_event/3` | 97 | ✅ Working |
| Form Component | ⚠️  **MISSING** | 0 | N/A | N/A | ❌ **WAVE 2 GAP** |

**Test**: `apps/prismatic_web/test/prismatic_web/live/osint_investigate_live_test.exs`

---

### STEP 1A: Case Creation

**Status**: ✅ EXISTS (database-backed)

| Component | File | LOC | Function | Status |
|-----------|------|-----|----------|--------|
| Context | `apps/prismatic/lib/prismatic/investigations.ex` | ~500 | `create_case/1` | ✅ Implemented |
| Schema | `apps/prismatic/lib/prismatic/investigations/case.ex` | ~200 | changeset | ✅ Complete |
| Migration | `priv/repo/migrations/*_create_investigation_cases.exs` | ~40 | N/A | ✅ Applied |

**Database Table**: `investigation_cases` (PostgreSQL)

**Fields**:
- `id` (UUID)
- `identifier` (string) - email/URL/IČO
- `identifier_type` (enum) - :email, :url, :ico, :person, etc.
- `status` (enum) - :initialized, :running, :completed, :failed
- `priority` (enum) - :low, :normal, :high, :critical
- `title`, `description`, `metadata` (JSONB), `tags` (array)
- `assigned_to`, `inserted_at`, `updated_at`

---

### STEP 1B: Run Initialization

**Status**: ✅ EXISTS (epistemic pipeline)

| Component | File | LOC | Function | Status |
|-----------|------|-----|----------|--------|
| Context | `apps/prismatic/lib/prismatic/investigations.ex` | ~500 | `create_epistemic_run/2` | ✅ Implemented |
| Schema | `apps/prismatic/lib/prismatic/investigations/epistemic_run.ex` | ~300 | changeset | ✅ Complete |
| Migration | `priv/repo/migrations/*_create_epistemic_runs.exs` | ~50 | N/A | ✅ Applied |

**Database Table**: `epistemic_runs`

**Fields**:
- `id` (UUID)
- `case_id` (FK to investigation_cases)
- `status` (enum) - :pending, :initializing, :collecting, :analyzing, :validating, :synthesizing, :completed, :failed, :cancelled
- `progress` (JSONB) - {current_phase, completion_pct, agents_active, agents_completed, artifacts_collected}
- `mcp_context` (JSONB) - {blackboard_key, society_id, run_metadata}
- `started_at`, `completed_at`

---

### STEP 2: Orchestration Kickoff

**Status**: ⚠️  **PARTIAL** (Legacy exists, Modern missing)

#### Option A: Legacy Orchestrator (GenServer)

| Component | File | LOC | Function | Line | Status |
|-----------|------|-----|----------|------|--------|
| Orchestrator | `apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex` | 1,667 | `start_investigation/1` | 129 | ✅ Working |
| GenServer Handler | Same file | - | `handle_call({:start_investigation, ...})` | 194 | ✅ Working |
| Execution Handler | Same file | - | `handle_info({:execute_investigation, ...})` | 382 | ✅ Working |

**Features**:
- ✅ GenServer-based orchestration
- ✅ ETS storage for fast lookups
- ✅ Phoenix.PubSub broadcasting
- ✅ Telemetry metrics
- ✅ RuntimeAdapter.step_enqueued integration
- ❌ **NO MCP Blackboard integration**

**Test**: `apps/prismatic/test/prismatic/osint/investigation_orchestrator_test.exs`

#### Option B: Modern RunCoordinator (RECOMMENDED for MVP)

| Component | File | LOC | Function | Status |
|-----------|------|-----|----------|--------|
| RunCoordinator | ⚠️  `apps/prismatic/lib/prismatic/run_coordinator.ex` | 0 | `start_run/2` | ❌ **WAVE 2 GAP** |

**Gap Details**:
- **File**: Does NOT exist yet
- **Estimated LOC**: ~200 lines
- **Time**: 90 minutes (WAVE 2 - BRAVO Squad)
- **Purpose**: Wire InvestigationOrchestrator to MCP Blackboard

**Required Functions**:
```elixir
defmodule Prismatic.RunCoordinator do
  def start_run(case_id, run_id) do
    # 1. Update run status
    # 2. Post to MCP Blackboard
    # 3. Trigger InvestigationOrchestrator
    # 4. Subscribe to PubSub
  end

  def handle_progress(run_id, progress) do
    # 1. Update database
    # 2. Update blackboard
    # 3. Broadcast via PubSub
  end

  def complete_run(run_id, results) do
    # 1. Store final results
    # 2. Update blackboard
    # 3. Generate report
  end
end
```

---

### STEP 3: OSINT Collection (Sources & Crawling)

**Status**: ✅ EXISTS (27K+ sources, production crawler)

#### Source Registry

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| Loader | `apps/prismatic/lib/prismatic/osint/sources_loader.ex` | 663 | ✅ Complete |
| Initializer | `apps/prismatic/lib/prismatic/osint/sources_initializer.ex` | ~150 | ✅ GenServer |
| Behaviour | `apps/prismatic/lib/prismatic/osint/sources/source_behaviour.ex` | 372 | ✅ Complete |
| Email Adapter | `apps/prismatic/lib/prismatic/osint/sources/email_intelligence_adapter.ex` | 435 | ✅ Complete |

**Features**:
- 27K+ sources loaded on app boot
- Behaviour-based extensibility
- Health checks, rate limiting support
- Multiple adapters (email, social, business, czech legal, domain)

#### Crawler Pipeline

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| Orchestrator | `apps/prismatic_crawler/lib/prismatic_crawler/pipeline_orchestrator.ex` | ~300 | ✅ Complete |
| HTTP Client | `apps/prismatic_crawler/lib/prismatic_crawler/http_client.ex` | ~200 | ✅ Req-based |
| LLM Extractor | `apps/prismatic_crawler/lib/prismatic_crawler/llm_extractor.ex` | ~250 | ✅ Complete |
| State Manager | `apps/prismatic_crawler/lib/prismatic_crawler/state_manager.ex` | ~150 | ✅ Complete |

**Pipeline**: Fetch → Parse → Store → Summarize

#### Czech Legal Agents (GenServer)

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| Supervisor | `apps/prismatic/lib/prismatic/osint/czech_legal/agents/czech_legal_supervisor.ex` | ~100 | ✅ OTP |
| Court Cases | `apps/prismatic/lib/prismatic/osint/czech_legal/agents/court_cases_agent.ex` | 409 | ✅ GenServer |
| Executors | `apps/prismatic/lib/prismatic/osint/czech_legal/agents/executors_agent.ex` | ~300 | ✅ GenServer |
| ISIR | `apps/prismatic/lib/prismatic/osint/czech_legal/agents/isir_agent.ex` | ~300 | ✅ GenServer |
| Aggregator | `apps/prismatic/lib/prismatic/osint/czech_legal/agents/aggregator_agent.ex` | 434 | ✅ GenServer |

**Gap**: `select_sources/3` function NOT found in grep - likely private or helper function.

---

### STEP 4: Detection & Scoring

**Status**: ⚠️  **CRITICAL GAP** (modules exist, integration missing)

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| Universal Detector | `apps/prismatic_detection_engine/lib/prismatic_detection_engine/universal_detector.ex` | ~150 | ✅ Exists |
| Threat Analyzer | `apps/prismatic_detection_engine/lib/prismatic_detection_engine/threat_analyzer.ex` | ~150 | ✅ Exists |
| Entity Correlator | `apps/prismatic_detection_engine/lib/prismatic_detection_engine/entity_correlator.ex` | ~150 | ✅ Exists |
| Quality Validator | `apps/prismatic_detection_engine/lib/prismatic_detection_engine/quality_validator.ex` | ~100 | ✅ Exists |
| Pattern Detector | `apps/prismatic_detection_engine/lib/prismatic_detection_engine/pattern_detector.ex` | ~100 | ✅ Exists |

**CRITICAL GAP**:
- Detection Engine modules exist but are NOT called from InvestigationOrchestrator
- No integration in orchestration workflow
- **Estimated Fix**: 2-3 hours (WAVE 3)

**Expected Integration** (NOT IMPLEMENTED):
```elixir
# After source collection in handle_info({:execute_investigation, ...}):
analyzed = DetectionEngine.analyze_findings(%{
  investigation_id: id,
  findings: raw_findings
})
# => %{findings: enhanced, threats: scores, correlations: links, confidence: scores}
```

---

### STEP 5A: Blackboard Coordination (MCP)

**Status**: ✅ EXISTS (Blackboard ready, MCP wiring missing)

#### Blackboard

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| Core API | `apps/prismatic_blackboard/lib/prismatic_blackboard.ex` | ~300 | ✅ Complete |
| Memory | `apps/prismatic_blackboard/lib/prismatic_blackboard/memory.ex` | ~500 | ✅ ETS-based |
| Query Language | `apps/prismatic_blackboard/lib/prismatic_blackboard/query/language.ex` | ~400 | ✅ MongoDB-like |
| Query Builder | `apps/prismatic_blackboard/lib/prismatic_blackboard/query/builder.ex` | ~300 | ✅ Fluent API |

**Features**:
- Multi-tier memory (Hot/Warm/Cold/Pattern/Stats)
- >10,000 ops/sec, <1ms latency
- Advanced query language
- Circuit breaker protection
- Health checks

#### MCP Server

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| MCP Server | `apps/prismatic_mcp/lib/prismatic_mcp/server.ex` | ~800 | ✅ Production |

**27 MCP Tools**:
- Blackboard: put, get, query, update, delete, list_all, health, memory_stats
- Platform: compilation_status, test_results, quality_metrics, credo, dialyzer, coverage, benchmarks
- Coordination: agent_status, coordination_state, platform_health

**WAVE 2 GAP**:
- RunCoordinator NOT wired to MCP
- Investigation results NOT automatically posted to blackboard

---

### STEP 5B: IR/PVM Reasoning

**Status**: ✅ EXISTS (Phase 7 complete, integration missing)

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| HIR | `apps/prismatic_ir_pvm/lib/ir_pipeline/hir.ex` | ~500 | ✅ Phase 1-6 |
| MIR | `apps/prismatic_ir_pvm/lib/ir_pipeline/mir.ex` | ~600 | ✅ Phase 1-6 |
| LIR | `apps/prismatic_ir_pvm/lib/ir_pipeline/lir.ex` | ~700 | ✅ Phase 1-6 |
| PVM Instructions | `apps/prismatic_ir_pvm/lib/pvm/instruction.ex` | ~800 | ✅ **Phase 7** |

**33 Instructions** (Phase 7 Complete):
- Core (11): read_data, transform, aggregate, branch, call_tool, etc.
- IO/Crawling (12): http_fetch, browser_script, pagination, rate_limit, proxy_rotate, etc.
- Extraction (10): parse_html, extract_pattern, json_transform, csv_parse, xml_extract, pdf_extract, image_ocr, etc.

**Integration Gap**:
- IR/PVM NOT integrated with OSINT orchestrator
- No compilation from investigation to IR programs
- Future enhancement (not MVP blocker)

---

### STEP 6: Persistence (Database)

**Status**: ✅ EXISTS (complete database layer)

| Component | File | LOC | Function | Status |
|-----------|------|-----|----------|--------|
| Context | `apps/prismatic/lib/prismatic/investigations.ex` | ~500 | `store_run_result/2` | ✅ Implemented |
| IR Result Schema | `apps/prismatic/lib/prismatic/investigations/ir_result.ex` | ~150 | changeset | ✅ Complete |
| Report Schema | `apps/prismatic/lib/prismatic/investigations/epistemic_report.ex` | ~150 | changeset | ✅ Complete |

**Database Tables**:
1. `investigation_cases` (Case schema)
2. `epistemic_runs` (EpistemicRun schema)
3. `ir_results` (IRResult schema)
4. `epistemic_reports` (EpistemicReport schema)

**Meilisearch Sync**:
- File: `apps/prismatic/lib/prismatic/osint/meilisearch_sync_worker.ex` (516 LOC)
- GenServer for background full-text search sync
- Config: `meilisearch_config.ex` (454 LOC)

---

### STEP 7: UI / LiveView

**Status**: ⚠️  **PARTIAL** (basic UI exists, Wave 2 pages missing)

#### Existing LiveViews (17 total, ~4,200 LOC)

| Component | File | LOC | Status |
|-----------|------|-----|--------|
| Main Dashboard | `osint_investigate_live.ex` | ~500 | ✅ Working |
| Reports | `osint_reports_live.ex` | ~400 | ✅ Working |
| Timeline | `osint_timeline_live.ex` | ~300 | ✅ Working |
| Graph | `osint_graph_live.ex` | ~350 | ✅ Working |
| Person Profile | `osint_person_profile_live.ex` | ~300 | ✅ Working |
| Czech Legal | `czech_legal_osint_live.ex` | ~400 | ✅ Working |
| + 11 more | Various | ~1,950 | ✅ Working |

#### Wave 2 Missing Pages (650 LOC total)

| Component | File | LOC | Time | Status |
|-----------|------|-----|------|--------|
| Cases List | ⚠️  `osint_cases_live.ex` | 150 | 25 min | ❌ **GAP** |
| Case Detail | ⚠️  `osint_case_detail_live.ex` | 180 | 30 min | ❌ **GAP** |
| Run Progress | ⚠️  `osint_run_progress_live.ex` | 220 | 30-60 min | ❌ **GAP** |
| Form Component | ⚠️  `osint_investigation_form.ex` | 100 | 15 min | ❌ **GAP** |

**Total Wave 2 UI Gap**: 85-115 minutes

---

## 🚨 Critical Gaps Summary

### Gap 1: RunCoordinator (MCP Integration)

**Severity**: P1 - CRITICAL (Wave 2 blocker)
**File**: `apps/prismatic/lib/prismatic/run_coordinator.ex` (MISSING)
**LOC**: ~200 lines
**Time**: 90 minutes
**Squad**: BRAVO

**Purpose**: Wire InvestigationOrchestrator to MCP Blackboard for real-time coordination

### Gap 2: LiveView UI Pages

**Severity**: P1 - CRITICAL (Wave 2 blocker)
**Files**: 4 missing LiveView modules
**LOC**: ~650 lines total
**Time**: 85-115 minutes
**Squad**: CHARLIE

**Missing**:
1. Cases list page (150 LOC, 25 min)
2. Case detail page (180 LOC, 30 min)
3. Run progress page (220 LOC, 30-60 min)
4. Form component (100 LOC, 15 min)

### Gap 3: Detection Engine Integration

**Severity**: P2 - HIGH (Wave 3 fix)
**File**: `apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex` (UPDATE)
**LOC**: ~50 lines integration code
**Time**: 2-3 hours
**Squad**: Code quality squad

**Purpose**: Call DetectionEngine after source collection

### Gap 4: E2E Testing

**Severity**: P1 - CRITICAL (Wave 2)
**File**: `apps/prismatic_web/test/integration/osint_e2e_test.exs` (MISSING)
**LOC**: ~150 lines
**Time**: 30 minutes
**Squad**: DELTA

**Purpose**: Verify entire E2E flow works

---

## 🎯 Recommended E2E Path for MVP

**Use Modern System (Epistemic) with MCP**:

1. **Input**: LiveView UI → `osint_investigate_live.ex`
2. **Case Creation**: `Investigations.create_case/1` → `investigation_cases` table
3. **Run Init**: `Investigations.create_epistemic_run/2` → `epistemic_runs` table
4. **Coordination**: `RunCoordinator.start_run/2` (WAVE 2 - CREATE THIS!)
   - Wire to MCP Blackboard
   - Trigger InvestigationOrchestrator
   - Subscribe to PubSub
5. **Collection**: `InvestigationOrchestrator` → Sources → Crawlers
6. **Detection**: (WAVE 3 - ADD THIS!) `DetectionEngine.analyze_findings/1`
7. **Storage**: `Investigations.store_run_result/2` → `ir_results` table
8. **Blackboard**: Post to MCP via `RunCoordinator`
9. **UI**: LiveView pages display results (WAVE 2 - CREATE 4 PAGES!)

**Why Modern System**:
- ✅ MCP support (`mcp_context` in EpistemicRun)
- ✅ Structured lifecycle states
- ✅ Database-backed (reliable, queryable)
- ✅ IR/reasoning integration ready
- ✅ Aligns with Wave 1 foundations

---

## 📊 File Summary

**Total Files Mapped**: ~60 key files

**Exists** (✅): ~50 files (~18,000 LOC)
- Investigation orchestrator, schemas, contexts
- Source registry, crawlers, agents
- Detection engine modules
- Blackboard, MCP server
- IR/PVM architecture
- 17 LiveView modules

**Missing** (❌): ~6 files (~1,050 LOC)
- RunCoordinator (~200 LOC) - P1
- 4 LiveView pages (~650 LOC) - P1
- E2E test (~150 LOC) - P1
- Integration glue (~50 LOC) - P2

**Total Gap**: ~1,050 LOC to complete MVP

---

## ✅ Next Steps for Run #3

**Ready**: This E2E flow document is COMPLETE.

**Next Run**: Generate concrete backlog from this E2E reality.

Expected output: `docs/osint/osint_mvp_backlog_m1_e2e.md` with:
- M1.OSINT.E2E.Step0.Task1: Create investigation form component
- M1.OSINT.E2E.Step1.Task1: Implement RunCoordinator
- M1.OSINT.E2E.Step2.Task1: Wire MCP Blackboard integration
- M1.OSINT.E2E.Step6.Task1: Create cases list LiveView
- M1.OSINT.E2E.Step7.Task1: Create E2E test
- ... etc.

---

**Konec Run #2 Output**

**Autor**: Claude Code (E2E Architect Mode)
**Datum**: 2025-11-17
**Typ**: Explicit E2E Flow Definition (NO CODE CHANGES)
**Verze**: 1.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
