# OSINT MVP: Strategická Mapa & Kritická Cesta

**Datum**: 2025-11-17
**Verze**: 1.0 (Run #1 Output)
**Typ**: Architekturní mapování (BEZ IMPLEMENTACE)
**Cíl**: Zmapovat kritické cesty pro OSINT/Epistemic MVP

---

## 🎯 Executive Summary

**MVP Mandát**:
> Email/URL → OSINT Investigation → Detection Engine → Blackboard/IR → LiveView Report (< 5s)

**Současný Stav**: **90% Complete** (Foundation Ready, Needs UI + Orchestration)

**Zbývající Gaps** (10%):
- **Wave 2** (P1 - CRITICAL): MCP integration + LiveView UI (3-3.5h)
- **Wave 3** (P2 - IMPORTANT): Tests + Quality fixes (5-8h)
- **Wave 4** (P3 - POLISH): Integration + UI polish (1.5-2h)

**Celkem**: 9.5-13.5 hours development time

---

## 📐 Textový Dependency Graph

```
┌─────────────────────────────────────────────────────────────────────┐
│                         OSINT MVP E2E Flow                          │
└─────────────────────────────────────────────────────────────────────┘

┌──────────────┐
│   INPUT      │  Email / URL / Person identifier
│ (LiveView UI)│  apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex
└──────┬───────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────┐
│  ORCHESTRATION LAYER (Investigation Coordination)                    │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex    │
│  ├─ GenServer (multi-source parallel collection)                     │
│  ├─ Operation Profiles: stealth/balanced/comprehensive/aggressive    │
│  ├─ Task.async_stream (25-50 concurrent source queries)              │
│  ├─ Phoenix.PubSub (real-time progress broadcasting)                 │
│  └─ ETS (fast result aggregation)                                    │
│                                                                       │
│  apps/prismatic/lib/prismatic/osint/person_investigation_orchestrator.ex │
│  └─ Person-specific investigation logic                              │
└──────┬────────────────────────────────────────┬─────────────────────┘
       │                                        │
       │ (parallel collection)                  │ (coordination)
       ▼                                        ▼
┌─────────────────────┐              ┌────────────────────────┐
│  SOURCE REGISTRY    │              │   MCP BLACKBOARD       │
│  (27K+ Sources)     │              │   (Coordination)       │
├─────────────────────┤              ├────────────────────────┤
│                     │              │                        │
│ DataSources.        │              │ PrismaticBlackboard    │
│   Registry          │              │ ├─ Hot Memory (ETS)   │
│                     │              │ ├─ Warm Memory        │
│ apps/prismatic/lib/ │              │ ├─ Cold Memory        │
│   prismatic/osint/  │              │ ├─ Pattern Memory     │
│   sources_loader.ex │              │ └─ Stats Memory       │
│   (663 LOC)         │              │                        │
│                     │              │ apps/prismatic_        │
│ Adapters:           │              │   blackboard/          │
│ ├─ email_intel      │              │                        │
│ ├─ social_media     │              │ 27 MCP Tools:         │
│ ├─ business_reg     │              │ ├─ blackboard_put     │
│ ├─ czech_legal      │              │ ├─ blackboard_get     │
│ └─ domain_intel     │              │ ├─ blackboard_query   │
│                     │              │ ├─ compilation_status │
│                     │              │ ├─ test_results       │
│                     │              │ └─ ... (22 more)      │
└──────┬──────────────┘              └────────┬───────────────┘
       │                                      │
       │ (findings)                           │ (coordination)
       ▼                                      ▼
┌──────────────────────────────────────────────────────────────────────┐
│  CRAWLER LAYER (Data Collection)                                     │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  apps/prismatic_crawler/                                              │
│  ├─ pipeline_orchestrator.ex (Fetch → Parse → Store → Summarize)     │
│  ├─ czech_registry_crawler.ex (Czech-specific crawlers)              │
│  ├─ http_client.ex (Req-based HTTP client)                           │
│  ├─ llm_extractor.ex (LLM-powered extraction)                        │
│  └─ state_manager.ex (Crawl state management)                        │
│                                                                       │
│  Domain-Specific Crawlers:                                           │
│  ├─ apps/prismatic/lib/prismatic/osint/czech_legal/agents/           │
│  │   ├─ court_cases_agent.ex (GenServer)                             │
│  │   ├─ executors_agent.ex (GenServer)                               │
│  │   ├─ isir_agent.ex (Insolvency registry, GenServer)               │
│  │   └─ aggregator_agent.ex (Cross-source aggregation)               │
│  └─ apps/prismatic_czech_courts/ (106 Czech courts crawler)          │
└──────┬───────────────────────────────────────────────────────────────┘
       │
       │ (raw findings)
       ▼
┌──────────────────────────────────────────────────────────────────────┐
│  DETECTION ENGINE (Analysis & Scoring)                               │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  apps/prismatic_detection_engine/                                     │
│  ├─ universal_detector.ex (Pattern detection)                        │
│  ├─ threat_analyzer.ex (Threat assessment)                           │
│  ├─ entity_correlator.ex (Cross-reference findings)                  │
│  ├─ quality_validator.ex (Data quality checks)                       │
│  ├─ pattern_detector.ex (Pattern matching)                           │
│  └─ competitive_analyzer.ex (Competitive intelligence)               │
│                                                                       │
│  ⚠️  GAP: Detection integration with orchestrator minimal            │
│  ⚠️  GAP: Confidence scoring not fully implemented                   │
└──────┬───────────────────────────────────────────────────────────────┘
       │
       │ (scored findings)
       ▼
┌──────────────────────────────────────────────────────────────────────┐
│  INTERMEDIATE REPRESENTATION (IR) & REASONING                        │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  apps/prismatic_ir_pvm/ (Phase 7 COMPLETE - 33 instructions)         │
│  ├─ HIR (High-Level IR): Workflow + Strategy                         │
│  ├─ MIR (Mid-Level IR): Phases + Operations                          │
│  ├─ LIR (Low-Level IR): DAG (Nodes + Edges)                          │
│  └─ PVM (Virtual Machine): 33 instructions                           │
│      ├─ Core (11): read_data, transform, aggregate, branch, etc.     │
│      ├─ IO/Crawling (12): http_fetch, browser_script, etc.           │
│      └─ Extraction (10): parse_html, extract_pattern, etc.           │
│                                                                       │
│  ⚠️  GAP: OSINT-specific IR compilation not integrated               │
│  ⚠️  GAP: Reasoning engine not connected to investigation flow       │
└──────┬───────────────────────────────────────────────────────────────┘
       │
       │ (structured results)
       ▼
┌──────────────────────────────────────────────────────────────────────┐
│  PERSISTENCE LAYER (Storage)                                         │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  Prismatic.Investigations Context                                    │
│  ├─ apps/prismatic/lib/prismatic/investigations.ex (19 functions)    │
│  │   ├─ create_investigation_case/1                                  │
│  │   ├─ create_investigation_run/1                                   │
│  │   ├─ store_run_result/1                                           │
│  │   ├─ update_run_status/2                                          │
│  │   └─ get_investigation_with_runs/1                                │
│  │                                                                    │
│  └─ Database Tables (4 core):                                        │
│      ├─ investigation_cases (user-created cases)                     │
│      ├─ investigation_runs (OSINT execution runs)                    │
│      ├─ run_results (findings per run)                               │
│      └─ blackboard_results (coordination state)                      │
│                                                                       │
│  Meilisearch Sync                                                    │
│  └─ apps/prismatic/lib/prismatic/osint/meilisearch_sync_worker.ex    │
│      ├─ GenServer (background sync)                                  │
│      └─ Full-text search indexing                                    │
└──────┬───────────────────────────────────────────────────────────────┘
       │
       │ (persisted results)
       ▼
┌──────────────────────────────────────────────────────────────────────┐
│  UI LAYER (LiveView)                                                 │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  apps/prismatic_web/lib/prismatic_web/live/                          │
│  ├─ osint_investigate_live.ex (Main investigation dashboard)         │
│  │   ├─ Subscribe to Phoenix.PubSub ("investigations", "osint_updates") │
│  │   ├─ Start investigation (calls InvestigationOrchestrator)        │
│  │   ├─ Real-time progress updates                                   │
│  │   └─ Filter, sort, archive investigations                         │
│  │                                                                    │
│  ├─ osint_reports_live.ex (Report generation & export)               │
│  ├─ osint_timeline_live.ex (Timeline visualization)                  │
│  ├─ osint_graph_live.ex (Graph/network visualization)                │
│  ├─ osint_person_profile_live.ex (Person profile display)            │
│  └─ czech_legal_osint_live.ex (Czech legal data UI)                  │
│                                                                       │
│  ⚠️  GAP (Wave 2): Missing LiveView pages for                        │
│      ├─ Cases list page                                              │
│      ├─ Case detail page                                             │
│      ├─ Run progress page (real-time)                                │
│      └─ Investigation form component                                 │
└──────────────────────────────────────────────────────────────────────┘
```

---

## 🗺️ Deliverable A: E2E OSINT Path (Moduly + Soubory + Testy)

### Step 0: Input & Trigger

**Modul**: LiveView UI
- **File**: `apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex`
- **Function**: `handle_event("start_investigation", %{"query" => query}, socket)`
- **Tests**: `apps/prismatic_web/test/prismatic_web/live/osint_investigate_live_test.exs`
- **Status**: ✅ EXISTS (basic implementation)

### Step 1: Investigation Orchestration

**Modul**: Investigation Orchestrator
- **Files**:
  - `apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex` (1,667 LOC)
  - `apps/prismatic/lib/prismatic/osint/person_investigation_orchestrator.ex` (668 LOC)
- **API**:
  ```elixir
  InvestigationOrchestrator.start_investigation(%{
    type: :email,  # or :person, :company, :domain
    target: "target@example.com",
    operation_profile: :comprehensive,
    sources: [:all]
  })
  ```
- **Tests**: `apps/prismatic/test/prismatic/osint/investigation_orchestrator_test.exs`
- **Status**: ✅ EXISTS (production-ready GenServer)

### Step 2: Source Query & Crawling

**Modul A**: Source Registry (27K+ sources)
- **Files**:
  - `apps/prismatic/lib/prismatic/osint/sources_loader.ex` (663 LOC)
  - `apps/prismatic/lib/prismatic/osint/sources/source_behaviour.ex` (372 LOC)
  - `apps/prismatic/lib/prismatic/osint/sources/email_intelligence_adapter.ex` (435 LOC)
- **Status**: ✅ EXISTS (27K+ sources loaded on startup)

**Modul B**: Crawler Pipeline
- **Files**:
  - `apps/prismatic_crawler/lib/prismatic_crawler/pipeline_orchestrator.ex`
  - `apps/prismatic_crawler/lib/prismatic_crawler/http_client.ex`
  - `apps/prismatic_crawler/lib/prismatic_crawler/llm_extractor.ex`
- **Status**: ✅ EXISTS (production-ready crawler)

**Modul C**: Czech Legal Agents
- **Files**:
  - `apps/prismatic/lib/prismatic/osint/czech_legal/agents/court_cases_agent.ex`
  - `apps/prismatic/lib/prismatic/osint/czech_legal/agents/executors_agent.ex`
  - `apps/prismatic/lib/prismatic/osint/czech_legal/agents/isir_agent.ex`
- **Status**: ✅ EXISTS (GenServer agents)

### Step 3: Detection Engine (Analysis & Scoring)

**Modul**: Detection Engine
- **Files**:
  - `apps/prismatic_detection_engine/lib/prismatic_detection_engine/universal_detector.ex`
  - `apps/prismatic_detection_engine/lib/prismatic_detection_engine/threat_analyzer.ex`
  - `apps/prismatic_detection_engine/lib/prismatic_detection_engine/entity_correlator.ex`
  - `apps/prismatic_detection_engine/lib/prismatic_detection_engine/quality_validator.ex`
- **Integration Point**: Called from `InvestigationOrchestrator` after source collection
- **Status**: ⚠️  **PARTIAL** (modules exist, integration minimal)
- **Gap**: Detection not fully wired to orchestrator

### Step 4: Blackboard Coordination

**Modul**: Prismatic Blackboard
- **Files**:
  - `apps/prismatic_blackboard/lib/prismatic_blackboard.ex`
  - `apps/prismatic_blackboard/lib/prismatic_blackboard/memory.ex`
  - `apps/prismatic_blackboard/lib/prismatic_blackboard/query/language.ex`
- **API**:
  ```elixir
  PrismaticBlackboard.put(pid, %{
    id: "frame-1",
    type: "investigation",
    content: %{entity: target, findings: findings}
  })
  ```
- **Status**: ✅ EXISTS (production-ready ETS-based coordination)

**MCP Integration**:
- **Files**:
  - `apps/prismatic_mcp/lib/prismatic_mcp/server.ex`
  - 27 MCP tools (blackboard_*, compilation_*, test_*, metrics_*)
- **Status**: ✅ EXISTS (production MCP server)
- **Gap**: RunCoordinator ↔ MCP wiring not complete

### Step 5: IR/PVM Reasoning (Optional Enhancement)

**Modul**: IR/PVM Architecture
- **Files**:
  - `apps/prismatic_ir_pvm/lib/pvm/instruction.ex` (33 instructions)
  - `apps/prismatic_ir_pvm/lib/ir_pipeline/hir.ex`
  - `apps/prismatic_ir_pvm/lib/ir_pipeline/mir.ex`
  - `apps/prismatic_ir_pvm/lib/ir_pipeline/lir.ex`
- **Status**: ✅ EXISTS (Phase 7 complete, 33 instructions)
- **Gap**: Not integrated with OSINT orchestrator (future enhancement)

### Step 6: Persistence

**Modul**: Investigations Context
- **Files**:
  - `apps/prismatic/lib/prismatic/investigations.ex` (19 context functions)
  - `apps/prismatic/lib/prismatic/investigations/investigation.ex` (Ecto schema)
- **Database Tables**:
  - `investigation_cases`
  - `investigation_runs`
  - `run_results`
  - `blackboard_results`
- **Status**: ✅ EXISTS (production-ready PostgreSQL storage)

### Step 7: UI (LiveView Report)

**Modul**: OSINT LiveViews
- **Files**:
  - `apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex` (dashboard)
  - `apps/prismatic_web/lib/prismatic_web/live/osint_reports_live.ex` (reports)
  - `apps/prismatic_web/lib/prismatic_web/live/osint_timeline_live.ex` (timeline)
  - `apps/prismatic_web/lib/prismatic_web/live/osint_graph_live.ex` (graph viz)
- **Status**: ⚠️  **PARTIAL** (basic UI exists, missing Wave 2 pages)
- **Gap** (Wave 2):
  - Cases list page (150 LOC)
  - Case detail page (180 LOC)
  - Run progress page (220 LOC)
  - Investigation form component (100 LOC)

---

## 🔍 Deliverable B: High Leverage Gaps

### Gap 1: Wave 2 - MCP Integration (90 min, P1 - CRITICAL)

**Problem**: RunCoordinator not wired to MCP Blackboard for real-time coordination

**Files to Modify**:
- `apps/prismatic/lib/prismatic/run_coordinator.ex` (NEW or UPDATE existing orchestrator)

**Implementation**:
```elixir
defmodule Prismatic.RunCoordinator do
  # Wire to MCP blackboard
  def start_run(investigation_id, params) do
    # 1. Create run in database
    {:ok, run} = Investigations.create_investigation_run(...)

    # 2. Post to MCP Blackboard
    blackboard_frame = %{
      id: "run-#{run.id}",
      type: "investigation_run",
      content: %{investigation_id: investigation_id, status: "running"}
    }
    :ok = mcp_client_post("/blackboard", blackboard_frame)

    # 3. Start orchestrator
    {:ok, pid} = InvestigationOrchestrator.start_investigation(params)

    # 4. Stream progress to blackboard
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")
  end
end
```

**Tests**:
- `apps/prismatic/test/prismatic/run_coordinator_test.exs`
- Integration test: `test/integration/mcp_blackboard_integration_test.exs`

**Impact**: Enable real-time multi-instance coordination

---

### Gap 2: Wave 2 - LiveView UI Pages (85-115 min, P1 - CRITICAL)

**Problem**: Missing LiveView pages for user interaction

**Files to Create**:

1. **Cases List Page** (25 min, 150 LOC)
   - `apps/prismatic_web/lib/prismatic_web/live/osint_cases_live.ex`
   - List all investigation cases with filters
   - Actions: Create, Archive, Delete

2. **Case Detail Page** (30 min, 180 LOC)
   - `apps/prismatic_web/lib/prismatic_web/live/osint_case_detail_live.ex`
   - Show case details + all runs for this case
   - Actions: Start new run, View results

3. **Run Progress Page** (30-60 min, 220 LOC)
   - `apps/prismatic_web/lib/prismatic_web/live/osint_run_progress_live.ex`
   - Real-time progress visualization
   - Subscribe to `"investigation:#{id}"` PubSub topic
   - Display: Progress bar, source statuses, findings stream

4. **Investigation Form Component** (15 min, 100 LOC)
   - `apps/prismatic_web/lib/prismatic_web/components/osint_investigation_form.ex`
   - Form for creating new investigation
   - Fields: Target, Type, Operation Profile

**Total**: 650 LOC, 85-115 minutes

**Impact**: Complete user-facing UI for OSINT MVP

---

### Gap 3: Wave 2 - E2E Testing (30 min, P1 - CRITICAL)

**Problem**: No end-to-end test covering full OSINT flow

**File to Create**:
- `apps/prismatic_web/test/integration/osint_e2e_test.exs`

**Test Scenario**:
```elixir
test "E2E: Email investigation from UI to report" do
  # 1. Create investigation via LiveView
  {:ok, view, html} = live(conn, "/osint/investigate")
  html = render_submit(view, :start_investigation, %{
    "query" => "test@example.com",
    "type" => "email",
    "profile" => "comprehensive"
  })

  # 2. Verify investigation started
  assert html =~ "Investigation started"
  investigation_id = extract_investigation_id(html)

  # 3. Wait for completion (mock agents)
  :timer.sleep(2000)  # Mock takes ~2s

  # 4. Verify results persisted
  investigation = Investigations.get_investigation_with_runs(investigation_id)
  assert investigation.status == "completed"
  assert length(investigation.runs) > 0

  # 5. Verify blackboard coordination
  {:ok, frames} = PrismaticBlackboard.query(blackboard_pid, %{type: "investigation_run"})
  assert Enum.any?(frames, fn f -> f.content.investigation_id == investigation_id end)

  # 6. Verify LiveView shows results
  {:ok, view, html} = live(conn, "/osint/cases/#{investigation_id}")
  assert html =~ "Findings:"
  assert html =~ "Confidence:"
end
```

**Impact**: Verify entire E2E flow works

---

### Gap 4: Wave 3 - Test Coverage (2-3 hours, P2 - IMPORTANT)

**Problem**: Test coverage not comprehensive

**Tests to Add** (120 tests total):
- RunCoordinator tests (30 tests)
- LiveView tests (40 tests)
- Integration tests (30 tests)
- Property tests (20 tests)

**Impact**: >90% test coverage

---

### Gap 5: Wave 3 - Quality Fixes (2-3 hours, P2 - IMPORTANT)

**Problem**: Quality violations dragging score down

**Fixes Required**:
1. **Process.sleep violations** (313 total, ~50 in OSINT modules)
   - Replace with exponential backoff or async patterns

2. **String.to_atom violations** (413 total, ~50 in OSINT modules)
   - Use String.to_existing_atom/1 with whitelists

3. **TODO debt** (~15 TODOs in OSINT)
   - Convert to tickets or implement

**Impact**: +20-30 points to platform quality score

---

### Gap 6: Wave 4 - Mock Agent Integration (45 min, P3 - POLISH)

**Problem**: No mock agents for testing without external APIs

**Files to Create**:
- `apps/prismatic/lib/prismatic/osint/mock_agents/email_agent.ex`
- `apps/prismatic/lib/prismatic/osint/mock_agents/social_agent.ex`
- Returns canned responses in <2 seconds

**Impact**: Fast testing without API keys

---

## 🛣️ Deliverable C: Minimalistická Roadmap M1-M4

### M1: Email/URL OSINT E2E (3-4 days, 9.5-13.5 hours)

**Cíl**: Uživatel zadá email → dostane report v <5s

**Komponenty**:
- ✅ **Foundation** (Wave 1 - COMPLETE)
  - Database (4 tables, 6 associations, 19 context functions)
  - MCP Infrastructure (27 tools)
  - Agent Ecosystem (155+ agents, 8 OSINT specialists)
  - Code Quality (0 warnings, all tests passing)

- 🚧 **Wave 2** (Orchestration & UI - 3-3.5 hours)
  - BRAVO Squad: MCP Integration (90 min)
  - CHARLIE Squad: LiveView UI (85-115 min)
  - DELTA Squad: E2E Testing (30 min)

- 🚧 **Wave 3** (Testing & Quality - 5-8 hours)
  - Unit tests (120 tests, 2-3 hours)
  - Quality fixes (726 violations, 2-3 hours)
  - Performance validation (Benchee, 1-2 hours)

- 🚧 **Wave 4** (Integration & Polish - 1.5-2 hours)
  - Mock agent integration (45 min)
  - UI polish and responsiveness (30 min)
  - Documentation updates (15-45 min)

**Deliverable**: Funkční MVP s UI

**Success Criteria**:
- ✅ User can create investigation cases via UI
- ✅ User can start OSINT runs
- ✅ User sees real-time progress
- ✅ User gets comprehensive report (<5s with mocks)
- ✅ All quality gates pass (0 warnings, 0 violations, >90% coverage)

---

### M2: IČO/ARES/Justice Vertical (Week 5-6)

**Cíl**: Czech business & legal intelligence

**Komponenty**:
- Consolidate 3 ARES clients into 1 (eliminate duplication)
- Integrate Czech legal agents (court_cases, executors, ISIR)
- Build `prismatic_osint_ares` app (if refactoring)
- Czech business + legal dashboard

**Deliverable**: Czech vertical slice complete

---

### M3: Graph / Kuzu Network (Week 7-8)

**Cíl**: Network analysis & visualization

**Komponenty**:
- Kuzu graph database integration
- Entity relationship mapping
- Network visualization (D3.js or similar)
- Graph query interface

**Deliverable**: Network analysis capability

---

### M4: UI + Productizace (Week 9-10)

**Cíl**: Production-ready platform

**Komponenty**:
- Advanced UI (filters, exports, saved searches)
- API endpoints (REST + GraphQL)
- Webhooks for integrations
- Admin dashboard
- Documentation finalization

**Deliverable**: Customer-ready product

---

## 📊 Architekturní Fakta

### Počet Modulů & LOC

| Komponenta | Moduly | LOC | Status |
|------------|---------|-----|--------|
| Investigation Orchestrator | 2 | ~2,335 | ✅ Complete |
| Source Registry | 6 | ~2,500 | ✅ Complete |
| Czech Legal Agents | 17 | ~6,200 | ✅ Complete |
| Detection Engine | 6 | ~800 | ⚠️  Partial |
| Blackboard | 13 | ~4,000 | ✅ Complete |
| IR/PVM | 20+ | ~15,000 | ✅ Complete (Phase 7) |
| Crawler | 15 | ~3,500 | ✅ Complete |
| LiveView UI | 17 | ~4,200 | ⚠️  Partial (Wave 2 missing) |
| **TOTAL** | **~100** | **~40,000** | **90% Complete** |

### OTP Process Architecture

```
Prismatic.Application
├── Prismatic.Repo (PostgreSQL)
├── Phoenix.PubSub (real-time broadcasting)
├── OSINT.SourcesInitializer (GenServer - 27K sources)
├── OSINT.InvestigationOrchestrator (GenServer - per investigation)
├── OSINT.PersonInvestigationOrchestrator (GenServer)
├── OSINT.CzechLegal.CzechLegalSupervisor
│   ├── AggregatorAgent (GenServer)
│   ├── CourtCasesAgent (GenServer)
│   ├── ExecutorsAgent (GenServer)
│   └── ISIRAgent (GenServer)
├── OSINT.RateLimiter (GenServer - token bucket)
├── OSINT.CircuitBreaker (GenServer - fault tolerance)
└── OSINT.MeilisearchSyncWorker (GenServer - background sync)
```

### Performance Baseline

- **Investigation Latency**: ~5-10 seconds (full OSINT collection)
- **Concurrent Investigations**: ~10-20 (GenServer serialization limit)
- **Source Query Parallelism**: 25 concurrent (Task.async_stream)
- **PubSub Latency**: ~5-10ms (Phoenix.PubSub)
- **Blackboard Ops**: >10,000 ops/sec (<1ms latency)
- **Memory per Investigation**: ~200MB (queue + results)

**Target** (Post-Optimization):
- Investigation: **~0.5-1s** (10× improvement with DirectChannel)
- Concurrent: **~100-200** (10× improvement)
- PubSub: **<1ms** (10× improvement with NanoPubSub)

---

## 🚨 Kritické Závislosti

### External APIs
- Czech Legal: justice.cz, isir.gov.cz, ares.gov.cz
- Social Media: LinkedIn, Twitter/X, Facebook (via crawlers)
- Email: EmailRep, Hunter.io, Clearbit
- Domain: WHOIS, VirusTotal, Shodan

### Internal Dependencies
- PostgreSQL (Prismatic.Repo)
- Phoenix.PubSub (real-time coordination)
- MCP Server (27 tools)
- Meilisearch (full-text search)
- Blackboard (ETS coordination)

### Key Integration Points (7 critical)
1. RunCoordinator ↔ MCP Server (HTTP POST JSON) ⚠️  **GAP**
2. RunCoordinator ↔ Phoenix.PubSub (Event broadcasting)
3. LiveView ↔ Phoenix.PubSub (Real-time subscriptions)
4. LiveView ↔ Investigations Context (CRUD operations)
5. Agents ↔ RunCoordinator (Response handling) ⚠️  **GAP**
6. Database ↔ MCP Blackboard (Dual storage)
7. Report Synthesis ↔ IRResults (Aggregation)

---

## ✅ Next Steps (Pro Run #2)

1. ✅ **Mapa hotova** (tento dokument)
2. **Run #2**: Z této mapy vyrob **konkrétní E2E sekvenční diagram**
   - Step 0: Input (LiveView)
   - Step 1: Orchestration
   - Step 2: Crawl
   - Step 3: Detection
   - Step 4: Blackboard
   - Step 5: Persistence
   - Step 6: UI
3. **Run #3**: Z E2E flow vyrob **backlog tasků** (M1.OSINT.E2E.StepX.TaskY)
4. **Run #4**: Safety rails (pravidla pro změny)
5. **Run #5-9**: Implementace podle backlogu

---

**Konec Run #1 Output**

**Autor**: Claude Code (Strategic Architect Mode)
**Datum**: 2025-11-17
**Typ**: Read-Only Mapping (NO CODE CHANGES)
**Verze**: 1.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
