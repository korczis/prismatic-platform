# MCP Controller Refactoring Plan

## Executive Summary

**Target**: `apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex` (1969 LOC)
**Goal**: Split large controller into focused modules with separation of concerns
**Strategy**: Strangler Fig Pattern (gradual migration with backward compatibility)
**Timeline**: 3-5 days
**Safety**: Maximum (comprehensive tests, zero downtime, rollback ready)

## Current State Analysis

### Controller Responsibilities (8 distinct concerns)

1. **Core MCP Protocol** (Lines 136-732, ~600 LOC)
   - `describe/2` - System manifest
   - `state/2` - Runtime state snapshot
   - `tools/2` - Tools registry
   - `exec/2` - Tool execution
   - `events/2` - SSE event stream
   - `jsonrpc/2` - JSON-RPC 2.0 endpoint

2. **Authentication/Authorization** (Lines 1028-1134, ~100 LOC)
   - `ensure_mcp_enabled/2` - Feature flag check
   - `rate_limit_mcp/2` - Rate limiting
   - `authenticate_mcp/2` - Authentication
   - `authorize_mcp_exec/2` - Execution authorization

3. **PubSub Operations** (Lines 788-985, ~200 LOC)
   - `handshake/2` - Instance registration
   - `pub/2` - Publish to topic
   - `sub/2` - Subscribe to topic
   - `unsub/2` - Unsubscribe from topic
   - `resources/2` - List available resources

4. **Blackboard Operations** (Lines 1538-1676, ~140 LOC)
   - `blackboard_put/2` - Store message
   - `blackboard_get/2` - Retrieve message
   - `blackboard_query/2` - Query with filters

5. **Agent Operations** (Lines 1765-1854, ~90 LOC)
   - `agent_invoke/2` - Invoke specialized agent
   - `agent_list/2` - List all agents
   - `agent_get/2` - Get agent metadata

6. **Chat Operations** (Lines 1903-1963, ~60 LOC)
   - `chat_post/2` - Post message to UI chat

7. **Diagnostics** (Lines 1174-1352, ~180 LOC)
   - `compile_scan/2` - Compilation diagnostics
   - `credo_scan/2` - Credo analysis
   - `tests_run/2` - Test execution
   - `routes_snapshot/2` - Route introspection
   - `routes_coverage/2` - Test coverage
   - `routes_scaffold/2` - Scaffold generation
   - `health/2` - Health check

8. **Helper Functions** (Lines 1136-1723, ~600 LOC)
   - Telemetry emission
   - ID generation
   - Validation and parsing
   - Error formatting
   - Blackboard/query opts building

### Metrics

- **Total Lines**: 1969
- **Cyclomatic Complexity**: High (multiple responsibilities)
- **Test Coverage**: 0% (no dedicated controller tests)
- **Dependencies**: 10+ modules (Prismatic.MCP.*)
- **Public Functions**: 20+ action handlers
- **Private Functions**: 30+ helpers

### Issues Identified

1. **Single Responsibility Violation**: Controller handles 8 distinct concerns
2. **No Test Coverage**: Critical gap for 2000 LOC of controller logic
3. **Helper Duplication**: Telemetry, validation, parsing repeated across actions
4. **No UI Integration**: Backend-only, no monitoring dashboards
5. **OpenAPI Incomplete**: Missing some endpoint specs

## Refactoring Strategy: Strangler Fig Pattern

### Why Strangler Fig?

- **Zero Downtime**: Old and new code coexist during migration
- **Incremental**: Migrate one concern at a time
- **Reversible**: Easy rollback if issues arise
- **Low Risk**: Each phase is small and testable

### Migration Phases

**Phase 1: Extract Shared Infrastructure** (Day 1)
- Create `MCPAuth` module
- Create `MCPTelemetry` module
- Create `MCPValidation` module
- Create `MCPHelpers` module
- Tests: 100% coverage for each module

**Phase 2: Extract Diagnostics** (Day 1)
- Create `MCPDiagnosticsController`
- Migrate diagnostic actions
- Route `/api/mcp/diagnostics/*` to new controller
- Tests: Full controller test coverage
- Verify: Old routes still work via forwarding

**Phase 3: Extract Chat** (Day 2)
- Create `MCPChatController`
- Migrate chat operations
- Route `/api/mcp/chat/*` to new controller
- Tests: Full coverage including PubSub integration

**Phase 4: Extract Agent Operations** (Day 2)
- Create `MCPAgentController`
- Migrate agent invocation
- Route `/api/mcp/agents/*` to new controller
- Tests: Full coverage with agent mocking

**Phase 5: Extract Blackboard** (Day 3)
- Create `MCPBlackboardController`
- Migrate blackboard operations
- Route `/api/mcp/blackboard/*` to new controller
- Tests: Full CRUD coverage

**Phase 6: Extract PubSub** (Day 3)
- Create `MCPPubSubController`
- Migrate PubSub operations
- Route `/api/mcp/pubsub/*` to new controller
- Tests: Full coverage with PubSub mocking

**Phase 7: Core Protocol Remains** (Day 4)
- Rename `MCPController` → `MCPProtocolController`
- Keep core MCP protocol endpoints
- Use extracted shared modules
- Tests: Full protocol compliance tests

**Phase 8: UI Integration** (Day 4-5)
- Create `MCPDashboardLive` - Real-time monitoring
- Create `MCPBlackboardLive` - Interactive browser
- Create `MCPAgentsLive` - Agent monitoring
- Create `MCPPubSubLive` - Topic inspector
- Tests: LiveView integration tests

**Phase 9: Documentation & Polish** (Day 5)
- Complete OpenAPI specs
- Generate migration guide
- Update architecture docs
- Performance benchmarks
- Security audit

## New Module Structure

```
apps/prismatic_web/lib/prismatic_web/
├── controllers/
│   ├── mcp/
│   │   ├── protocol_controller.ex       # Core MCP endpoints (describe, state, tools, exec, events, jsonrpc)
│   │   ├── pubsub_controller.ex         # PubSub operations (handshake, pub, sub, unsub, resources)
│   │   ├── blackboard_controller.ex     # Blackboard CRUD (put, get, query)
│   │   ├── agent_controller.ex          # Agent operations (invoke, list, get)
│   │   ├── chat_controller.ex           # Chat operations (post)
│   │   └── diagnostics_controller.ex    # Health checks and diagnostics
│   └── mcp_controller.ex                # DEPRECATED - Forwards to new controllers
├── controllers/mcp/
│   ├── auth.ex                          # Authentication/authorization logic
│   ├── telemetry.ex                     # Centralized telemetry helpers
│   ├── validation.ex                    # Parameter validation and parsing
│   └── helpers.ex                       # ID generation, error formatting
└── live/
    └── mcp/
        ├── dashboard_live.ex            # Real-time system monitoring
        ├── blackboard_live.ex           # Interactive blackboard browser
        ├── agents_live.ex               # Agent monitoring and invocation
        ├── pubsub_live.ex               # PubSub topic inspector
        └── diagnostics_live.ex          # System health and test results
```

## Backward Compatibility Strategy

### Phase 1-6: Dual Routing

```elixir
# router.ex - OLD routes (backward compatible)
scope "/api/mcp", PrismaticWeb do
  pipe_through :api

  # Old monolithic controller (forwards to new controllers)
  get "/describe", MCPController, :describe           # → MCPProtocolController
  get "/state", MCPController, :state                 # → MCPProtocolController
  post "/exec", MCPController, :exec                  # → MCPProtocolController
  get "/health", MCPController, :health               # → MCPDiagnosticsController
  # ... all existing routes
end

# router.ex - NEW routes (preferred)
scope "/api/mcp", PrismaticWeb.MCP do
  pipe_through :api

  # Core protocol
  get "/describe", ProtocolController, :describe
  get "/state", ProtocolController, :state
  post "/exec", ProtocolController, :exec

  # Diagnostics
  get "/diagnostics/health", DiagnosticsController, :health
  get "/diagnostics/compile", DiagnosticsController, :compile_scan

  # Blackboard
  post "/blackboard", BlackboardController, :put
  get "/blackboard", BlackboardController, :get
  post "/blackboard/query", BlackboardController, :query

  # Agents
  post "/agents/invoke", AgentController, :invoke
  get "/agents", AgentController, :list

  # Chat
  post "/chat", ChatController, :post

  # PubSub
  post "/pubsub/handshake", PubSubController, :handshake
  post "/pubsub/pub", PubSubController, :pub
  post "/pubsub/sub", PubSubController, :sub
end
```

### Phase 7: Deprecation Notice

```elixir
# OLD mcp_controller.ex becomes a forwarding shim
defmodule PrismaticWeb.MCPController do
  @moduledoc """
  DEPRECATED: This controller is deprecated in favor of focused MCP controllers.

  Migration Guide:
  - Use PrismaticWeb.MCP.ProtocolController for core MCP endpoints
  - Use PrismaticWeb.MCP.DiagnosticsController for health checks
  - Use PrismaticWeb.MCP.BlackboardController for blackboard operations

  This shim will be removed in v2.0.0.
  """

  use PrismaticWeb, :controller

  def describe(conn, params) do
    # Forward to new controller
    PrismaticWeb.MCP.ProtocolController.describe(conn, params)
  end

  # ... all other actions forwarded similarly
end
```

## Testing Strategy

### Test Coverage Goals

- **Unit Tests**: 100% coverage for each module
- **Integration Tests**: All cross-module workflows
- **Contract Tests**: MCP protocol compliance
- **Property Tests**: Validation logic
- **Performance Tests**: Latency benchmarks
- **LiveView Tests**: UI integration

### Test Structure

```
apps/prismatic_web/test/
├── controllers/
│   └── mcp/
│       ├── protocol_controller_test.exs      # Core protocol tests
│       ├── pubsub_controller_test.exs        # PubSub tests
│       ├── blackboard_controller_test.exs    # Blackboard CRUD tests
│       ├── agent_controller_test.exs         # Agent invocation tests
│       ├── chat_controller_test.exs          # Chat tests
│       └── diagnostics_controller_test.exs   # Diagnostics tests
├── controllers/mcp/
│   ├── auth_test.exs                         # Auth logic tests
│   ├── telemetry_test.exs                    # Telemetry tests
│   ├── validation_test.exs                   # Validation tests
│   └── helpers_test.exs                      # Helper tests
├── live/
│   └── mcp/
│       ├── dashboard_live_test.exs           # Dashboard LiveView tests
│       ├── blackboard_live_test.exs          # Blackboard browser tests
│       ├── agents_live_test.exs              # Agent monitoring tests
│       └── pubsub_live_test.exs              # PubSub inspector tests
└── integration/
    └── mcp_integration_test.exs              # End-to-end MCP workflows
```

### Example Test: Protocol Controller

```elixir
defmodule PrismaticWeb.MCP.ProtocolControllerTest do
  use PrismaticWeb.ConnCase

  describe "GET /api/mcp/describe" do
    test "returns system manifest", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/describe")

      assert %{
        "ok" => true,
        "data" => %{
          "version" => _,
          "capabilities" => _
        }
      } = json_response(conn, 200)
    end

    test "caches response for 60 seconds", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/describe")

      assert get_resp_header(conn, "cache-control") == ["public, max-age=60"]
    end

    test "emits telemetry events", %{conn: conn} do
      :telemetry.attach("test-handler", [:prismatic, :mcp, :describe, :start], fn _, _, _, _ -> send(self(), :telemetry_received) end, nil)

      get(conn, ~p"/api/mcp/describe")

      assert_received :telemetry_received
    end
  end

  describe "POST /api/mcp/exec" do
    test "executes tool with valid params", %{conn: conn} do
      conn = post(conn, ~p"/api/mcp/exec", %{
        "tool" => "system.health",
        "args" => %{}
      })

      assert %{
        "ok" => true,
        "execution_id" => "exec_" <> _,
        "result" => _
      } = json_response(conn, 200)
    end

    test "validates tool name", %{conn: conn} do
      conn = post(conn, ~p"/api/mcp/exec", %{
        "tool" => "invalid.tool"
      })

      assert %{
        "error" => %{
          "type" => _
        }
      } = json_response(conn, 400)
    end

    test "enforces rate limiting", %{conn: conn} do
      # Make 121 requests rapidly (exceeds 120/min limit)
      for _ <- 1..121 do
        post(conn, ~p"/api/mcp/exec", %{"tool" => "system.health"})
      end

      conn = post(conn, ~p"/api/mcp/exec", %{"tool" => "system.health"})

      assert response(conn, 429)
      assert get_resp_header(conn, "retry-after") != []
    end
  end
end
```

## UI Integration Plan

### Dashboard: `/mcp/dashboard`

**Features**:
- Real-time request rate (Chart.js line chart)
- Average latency by endpoint (Chart.js bar chart)
- Error rate trends (Chart.js area chart)
- Active instances (live count)
- Recent executions (scrolling list)
- System health indicators

**Technologies**:
- Phoenix LiveView for real-time updates
- Chart.js for visualizations
- Flowbite components for UI
- JavaScript hooks for chart management

### Blackboard Browser: `/mcp/blackboard`

**Features**:
- Frame selector dropdown
- Key/value browser with pagination
- Advanced filtering (by priority, tags, date range)
- Real-time updates as messages arrive
- Message detail view with metadata
- TTL countdown indicators

### Agent Monitor: `/mcp/agents`

**Features**:
- Agent list with status indicators
- Active invocations with progress bars
- Agent performance metrics (avg duration, success rate)
- Invocation history timeline
- Live log streaming for active agents

### PubSub Inspector: `/mcp/pubsub`

**Features**:
- Topic list with subscriber counts
- Message inspector with filters
- Publish testing interface
- Subscription management
- Message replay capability

## Quality Gates

Every phase must pass:

### Gate 1: Code Quality
```bash
✓ mix compile --warnings-as-errors --force
✓ mix credo --strict
✓ mix quality.gates
```

### Gate 2: Test Coverage
```bash
✓ mix test
✓ Coverage ≥ 95% for new code
✓ All integration tests passing
```

### Gate 3: Performance
```bash
✓ Latency regression < 5%
✓ Throughput maintained or improved
✓ Memory usage stable
```

### Gate 4: Documentation
```bash
✓ All public functions documented
✓ OpenAPI specs complete
✓ Migration guide updated
✓ ADRs recorded
```

## Rollback Plan

### Trigger Conditions

Rollback if:
- Error rate increases > 1%
- Latency increases > 20%
- Test coverage drops below 90%
- Critical security issue found

### Rollback Procedure

**Step 1**: Revert router changes
```elixir
# Remove new routes, restore old routes
git revert <router-commit>
```

**Step 2**: Deploy old code
```bash
mix release
fly deploy --config fly.production.toml
```

**Step 3**: Verify rollback
```bash
curl http://localhost:4000/api/mcp/describe
# Should return 200 OK
```

**Step 4**: Investigate and fix
- Review error logs
- Identify root cause
- Fix in development
- Re-test thoroughly

## Success Criteria

✅ All 8 concerns separated into focused modules
✅ 100% test coverage for all new code
✅ Zero regressions in functionality
✅ Zero compilation warnings
✅ All Credo checks passing
✅ LiveView dashboards operational
✅ OpenAPI specs complete
✅ Migration guide published
✅ Performance maintained or improved
✅ Security audit passed

## Timeline

**Day 1**: Infrastructure + Diagnostics
- Extract shared modules (auth, telemetry, validation, helpers)
- Create DiagnosticsController
- Write tests
- Gate check

**Day 2**: Chat + Agents
- Create ChatController
- Create AgentController
- Write tests
- Gate check

**Day 3**: Blackboard + PubSub
- Create BlackboardController
- Create PubSubController
- Write tests
- Gate check

**Day 4**: Protocol + UI Start
- Finalize ProtocolController
- Start LiveView dashboards
- Write integration tests

**Day 5**: UI Complete + Documentation
- Complete all LiveView dashboards
- Finish OpenAPI specs
- Write migration guide
- Final gate check
- Deploy to staging

## Risk Assessment

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| Breaking changes | Low | High | Strangler fig pattern, backward compat |
| Test gaps | Medium | High | 100% coverage requirement |
| Performance regression | Low | Medium | Benchmarks in each phase |
| Security issues | Low | High | Security audit before production |
| Documentation gaps | Medium | Low | Documentation gate enforced |

## Next Steps

1. Review and approve this plan
2. Create feature branch: `refactor/mcp-controller-separation`
3. Begin Phase 1: Extract shared infrastructure
4. Proceed phase-by-phase with gate checks

---

**Plan Status**: ✅ Ready for Implementation
**Estimated Effort**: 3-5 days
**Risk Level**: Low (Strangler Fig + comprehensive testing)
**Approval Required**: Yes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
