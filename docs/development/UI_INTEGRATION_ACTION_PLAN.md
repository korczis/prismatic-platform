# UI Integration Action Plan - Immediate Priorities

**Date**: 2025-10-03
**Purpose**: Actionable steps to complete UI integration for critical features
**Goal**: Make all backend features accessible via Phoenix LiveView UI

---

## 🎯 Critical Action Items (Start Immediately)

### 1. Czech Legal Intelligence - COMPLETE RESULTS UI ⚡ HIGHEST PRIORITY

**Problem**: Backend has 4 working agents + orchestrator, but investigation results have no comprehensive display UI.

**Current State**:
- ✅ Backend: `InvestigationOrchestrator` fully functional
- ✅ Agents: ISIR, Court Cases, Executors, Aggregator (all working)
- ✅ Database schemas: All tables created
- ⚠️ UI: Basic investigation form exists, but NO results display

**Required Actions**:

1. **Create Results Dashboard LiveView** (Day 1)
   ```bash
   # File: apps/prismatic_web/lib/prismatic_web/live/czech_legal_results_live.ex
   ```
   - Display aggregated results from all 4 agents
   - Show timeline of legal events
   - Display risk assessment metrics
   - Show business network graph (companies)

2. **Add Route** (Day 1)
   ```elixir
   # In router.ex
   live "/osint/czech-legal/results/:investigation_id", CzechLegalResultsLive, :show
   ```

3. **Connect to Real Backend** (Day 2)
   - Subscribe to PubSub investigation events
   - Load results from database via `Investigations.get_investigation_with_results/1`
   - Display real data from:
     - `czech_enforcement_proceedings`
     - `czech_court_cases`
     - `czech_isir_proceedings`
     - Aggregated risk scores

4. **Add Functional Tests** (Day 3)
   ```elixir
   # File: test/prismatic_web/live/czech_legal_results_live_test.exs
   test "displays real investigation results" do
     # Start REAL investigation (not mocked)
     {:ok, inv_id} = InvestigationOrchestrator.start_investigation("26168685")

     # Wait for completion
     :timer.sleep(10_000)

     # Visit results page
     {:ok, view, html} = live(conn, ~p"/osint/czech-legal/results/#{inv_id}")

     # Verify REAL data displayed
     assert html =~ "Court Cases"
     assert has_element?(view, "#risk-score")
   end
   ```

**Expected Outcome**: Users can start Czech legal investigation AND see complete results in UI.

---

### 2. Czech Registry Direct Access UI ⚡ HIGH PRIORITY

**Problem**: 4 powerful registry clients exist (ARES, Justice, ČÚZK, unified) but have NO UI access.

**Current State**:
- ✅ Backend: 4 registry clients fully implemented (76KB total code)
  - `ares_client.ex` - Commercial register
  - `justice_client.ex` - Court cases
  - `cuzk_client.ex` - Cadastral/property
  - `czech_registry_client.ex` - Unified interface
- ❌ UI: NONE - No way for users to access these powerful tools

**Required Actions**:

1. **Create Registry Search UI** (Day 1)
   ```bash
   # File: apps/prismatic_web/lib/prismatic_web/live/czech_registries_live.ex
   ```
   - Tab-based interface: ARES | Justice | ČÚZK | Unified
   - Search forms for each registry
   - Real-time results display

2. **Add Route** (Day 1)
   ```elixir
   live "/czech-registries", CzechRegistriesLive, :index
   live "/czech-registries/:registry", CzechRegistriesLive, :show
   ```

3. **Wire Up Real Clients** (Day 2)
   ```elixir
   # In CzechRegistriesLive
   def handle_event("search_ares", %{"ico" => ico}, socket) do
     case Prismatic.Registries.AresClient.fetch_company(ico) do
       {:ok, data} -> display_results(socket, data)
       {:error, reason} -> show_error(socket, reason)
     end
   end
   ```

4. **Add Functional Tests** (Day 2)
   ```elixir
   test "ARES search returns real data" do
     {:ok, view, _html} = live(conn, ~p"/czech-registries/ares")

     # Search for real Czech company
     view
     |> element("form")
     |> render_submit(%{"ico" => "26168685"})

     # Verify real data displayed (not mocked)
     assert render(view) =~ "Company Name"
   end
   ```

**Expected Outcome**: Investigators can directly query Czech government registries via UI.

---

### 3. Person Investigation - CONNECT BACKEND TO UI ⚡ HIGH PRIORITY

**Problem**: Backend orchestrator exists, UI exists, but they're NOT CONNECTED.

**Current State**:
- ✅ Backend: `PersonInvestigationOrchestrator` fully implemented
- ✅ UI: `OsintPersonProfileLive`, `OsintTimelineLive`, `OsintRelationshipsLive` all exist
- ❌ Integration: UI not calling orchestrator, not displaying real data

**Required Actions**:

1. **Connect UI to Orchestrator** (Day 1)
   ```elixir
   # In OsintInvestigateLive
   def handle_event("start_investigation", %{"name" => name}, socket) do
     case PersonInvestigationOrchestrator.start_investigation(name) do
       {:ok, profile} ->
         socket
         |> push_navigate(to: ~p"/osint/person/#{profile.id}")
         |> put_flash(:info, "Investigation started")
       {:error, reason} ->
         put_flash(socket, :error, "Failed: #{inspect(reason)}")
     end
   end
   ```

2. **Display Real Profile Data** (Day 1-2)
   ```elixir
   # In OsintPersonProfileLive.mount/3
   case PersonProfile |> Repo.get(id) |> Repo.preload([
     :business_connections,
     :property_ownerships,
     :court_involvements,
     :media_mentions,
     :political_activities
   ]) do
     nil -> {:error, :not_found}
     profile -> {:ok, assign(socket, :profile, profile)}
   end
   ```

3. **Add Real-Time Progress** (Day 2)
   - Subscribe to PubSub investigation events
   - Display agent status (running, completed, failed)
   - Show progress percentage

4. **Functional Tests** (Day 3)
   ```elixir
   test "full person investigation workflow" do
     # Start investigation
     {:ok, view, _} = live(conn, ~p"/osint/investigate")

     view
     |> element("form")
     |> render_submit(%{"query" => "Tomio Okamura - SPD"})

     # Wait for orchestrator
     :timer.sleep(5000)

     # Verify navigation to profile
     assert_redirect(view, ~p"/osint/person/...")

     # Verify real data displayed
     {:ok, profile_view, html} = follow_redirect(view, conn)
     assert html =~ "Business Connections"
     assert html =~ "Court Cases"
   end
   ```

**Expected Outcome**: Users can investigate any Czech person and see comprehensive results.

---

### 4. Agent Coordination - CONNECT TO REAL ORCHESTRATOR

**Problem**: Agent LiveViews exist but display mock data, not real agent executions.

**Current State**:
- ✅ Backend: `AgentCoordination.Orchestrator` exists
- ✅ Database: `agent_registry`, `agent_executions`, `agent_metrics` tables exist
- ✅ UI: 4 agent LiveViews exist
- ❌ Integration: UI not querying real database

**Required Actions**:

1. **Load Real Agent Data** (Day 1)
   ```elixir
   # In AgentMonitoringLive
   def mount(_params, _session, socket) do
     agents = Repo.all(AgentRegistry)
     executions = Repo.all(from e in AgentExecution,
                           where: e.status == "running",
                           preload: :agent)

     {:ok, assign(socket, agents: agents, executions: executions)}
   end
   ```

2. **Real-Time Updates** (Day 1)
   - Subscribe to agent execution events
   - Update UI when agent status changes
   - Display live metrics

3. **Functional Tests** (Day 2)
   ```elixir
   test "displays real agent executions" do
     # Start real investigation (which spawns agents)
     {:ok, inv_id} = InvestigationOrchestrator.start_investigation("26168685")

     # Visit agent monitoring
     {:ok, view, html} = live(conn, ~p"/agents/monitoring")

     # Verify real agent status displayed
     assert html =~ "Running"
     assert has_element?(view, "[data-agent-status='running']")
   end
   ```

**Expected Outcome**: Real-time monitoring of actual agent executions.

---

## 📅 4-Week Sprint Plan

### Week 1: Critical OSINT Features
- **Days 1-3**: Czech Legal Results Dashboard
- **Days 4-5**: Czech Registry Direct Access
- **Goal**: Production-ready Czech legal intelligence

### Week 2: Person Investigation & Agents
- **Days 1-3**: Connect Person Investigation
- **Days 4-5**: Agent Coordination Integration
- **Goal**: End-to-end person investigation workflow

### Week 3: Supporting Features
- **Days 1-2**: Property Valuation UI
- **Days 3-4**: Link Analysis Integration
- **Day 5**: Testing & bug fixes
- **Goal**: Complete secondary features

### Week 4: Polish & Testing
- **Days 1-3**: Comprehensive functional tests
- **Days 4-5**: Performance optimization
- **Goal**: Production-ready platform

---

## 🧪 Testing Mandate

### Every Feature MUST Have:

1. **Functional Tests** (NO mocks)
   ```elixir
   @moduletag :integration  # Requires real database

   test "real workflow with real data" do
     # Use REAL backend
     {:ok, result} = RealModule.real_function(real_data)

     # Test REAL UI
     {:ok, view, html} = live(conn, real_route)

     # Verify REAL data displayed
     assert html =~ expected_real_content
   end
   ```

2. **Integration Tests**
   - Backend ↔ LiveView
   - Database ↔ UI
   - PubSub ↔ Real-time updates

3. **End-to-End Tests**
   - Complete user workflows
   - Multi-step operations
   - Error handling

### Test Data Requirements:

- **Czech entities**: Real company ICOs, person names (anonymized)
- **API responses**: Cached real Czech government API responses
- **Database fixtures**: Representative investigation data
- **Edge cases**: Missing data, API errors, timeouts

---

## 🚫 What NOT to Do

1. **NO mock data in production features**
   - Bad: `assign(socket, :results, %{mock: "data"})`
   - Good: `assign(socket, :results, Repo.all(RealSchema))`

2. **NO stub implementations in UI**
   - If backend is stub (like Blackboard), hide from UI or mark as "Coming Soon"

3. **NO tests without real data**
   - Bad: `assert {:ok, _} = mock_function()`
   - Good: `assert {:ok, data} = RealModule.fetch(); assert data.field == expected`

4. **NO features without UI**
   - If backend exists, it MUST have UI
   - If no UI plan exists, don't build backend

---

## 📊 Success Metrics

### Definition of "Complete"

A feature is COMPLETE when:
1. ✅ Backend implementation exists
2. ✅ Phoenix LiveView UI exists and is accessible
3. ✅ UI is connected to real backend (not mocks)
4. ✅ Functional tests exist (≥80% coverage)
5. ✅ End-to-end workflow tested
6. ✅ Real data flows from backend → UI → user

### Current Status
- **Complete Features**: 10/28 (35%)
- **Target**: 25/28 (90%) by end of Week 4
- **Stretch Goal**: 28/28 (100%)

---

## 🎯 Immediate Next Steps (TODAY)

1. **Create Czech Legal Results UI** (4 hours)
   - File: `apps/prismatic_web/lib/prismatic_web/live/czech_legal_results_live.ex`
   - Template: `apps/prismatic_web/lib/prismatic_web/live/czech_legal_results_live.html.heex`
   - Route: Add to router.ex

2. **Test with Real Investigation** (1 hour)
   ```elixir
   iex> {:ok, inv_id} = InvestigationOrchestrator.start_investigation("26168685")
   iex> :timer.sleep(10_000)
   iex> {:ok, results} = Investigations.get_investigation_with_results(inv_id)
   iex> IO.inspect(results)  # Verify data exists
   ```

3. **Create Functional Test** (1 hour)
   - File: `test/prismatic_web/live/czech_legal_results_live_test.exs`
   - Run: `mix test test/prismatic_web/live/czech_legal_results_live_test.exs`

**Total Time to First Working Feature**: ~6 hours

---

**Document Owner**: Development Team
**Last Updated**: 2025-10-03
**Review Frequency**: Weekly during 4-week sprint

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
