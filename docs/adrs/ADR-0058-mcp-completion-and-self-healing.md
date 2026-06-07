# ADR-0058: MCP Completion & Self-Healing Architecture

**Date:** 2025-10-08  
**Status:** Proposed  
**Commit Hash:** [To be updated on approval]

## Metadata

**Tags:** [mcp, self-healing, architecture, production, dogfooding]  
**Related Versions:** [1.0.0]  
**Changelog Impact:** high  
**User Groups Affected:** [developers, ops, platform-engineering]  
**Authors:** Kilo Code (Architect Mode)  
**Reviewers:** Engineering Leadership

## Summary

Complete the remaining 13 MCP tools (41% → 100%), establish self-healing capabilities using MCP introspection, create an MCP Console LiveView UI for operational visibility, and implement a CI "mcp-gate" job that dogfoods MCP tools as quality gates. This transforms MCP from introspection-only to a production-critical self-improvement platform.

## Context

### Problem Statement

Prismatic has **production-ready MCP infrastructure at 85% completion** with 22 tools defined but only 9 implemented (41%). The remaining 13 tools are blocked by:
- Missing Blackboard messaging layer (blocks 3 tools)
- Unimplemented Agent Registry functions (blocks 3 tools)  
- Stub tool handlers for Storage/Prompts/Resources (blocks 7 tools)

Without completion, MCP cannot fulfill its core value proposition: **enabling Claude Code and other AI agents to introspect, coordinate, and self-heal the Prismatic platform**.

### Current State

**Infrastructure Complete (85%):**
- ✅ REST API: 6 endpoints ([`PrismaticWeb.McpController`](../../apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex:1))
- ✅ JSON-RPC 2.0: Full protocol ([`Prismatic.MCP.Server`](../../apps/prismatic/lib/prismatic/mcp/server.ex:1))
- ✅ Security: JWT auth + RBAC + rate limiting + audit
- ✅ Event Streaming: SSE with PubSub multiplexing
- ✅ Introspection: 6 BEAM VM tools (100% functional)

**Tools Incomplete (41%):**
- ⚠️ Blackboard: 3/3 stubs (messaging not implemented)
- ⚠️ Agent: 3/3 stubs (registry functions missing)
- ⚠️ System: 1/3 stubs (metrics integration needed)
- ⚠️ Storage: 2/2 stubs (adapter query wiring needed)
- ⚠️ Exec: 1/1 stub (command system integration needed)
- ✅ Introspection: 6/6 complete

**Missing Capabilities:**
- No self-healing framework using MCP tools
- No operational UI for MCP monitoring
- No CI integration validating platform health via MCP
- No dogfooding strategy proving MCP reliability

### Requirements

**Functional Requirements:**
1. All 22 MCP tools must be fully functional
2. Self-healing framework must detect and remediate incidents using MCP
3. MCP Console UI must provide real-time operational visibility
4. CI pipeline must use MCP tools as quality gates (dogfooding)
5. Platform must continuously self-improve through MCP introspection

**Non-Functional Requirements:**
- Maintain 90%+ test coverage
- Zero breaking changes to existing MCP API
- Production security (auth, RBAC, audit) preserved
- Tool execution <100ms latency (excluding long-running ops)
- Self-healing MTTR <5 minutes for P0 incidents

## Decision

### Chosen Solution

**Complete MCP infrastructure in 3 phases with self-healing and dogfooding:**

#### Phase 1: P0 Critical Path (Week 1)
**Goal:** Unblock all blocked tools

1. **Blackboard Messaging Implementation**
   - Add to [`Prismatic.Blackboard`](../../apps/prismatic/lib/prismatic/blackboard.ex:1):
     ```elixir
     @spec list_topics() :: [String.t()]
     @spec list_messages(topic :: String.t(), opts :: keyword()) :: [map()]
     @spec get_message(topic :: String.t(), message_id :: String.t()) :: {:ok, map()} | {:error, term()}
     @spec post(topic :: String.t(), content :: map(), metadata :: map()) :: {:ok, String.t()} | {:error, term()}
     ```
   - Update stubs in [`Prismatic.MCP.Exec`](../../apps/prismatic/lib/prismatic/mcp/exec.ex:274-317)
   - PubSub broadcast on new messages
   - **Unlocks:** 3 tools (blackboard.*)

2. **Agent Registry Integration**
   - Add to [`PrismaticAgents.Registry`](../../apps/prismatic_agents/lib/prismatic_agents/registry.ex:1):
     ```elixir
     @spec list_agents(opts :: keyword()) :: [map()]
     @spec ping_agent(agent_id :: String.t(), timeout :: pos_integer()) :: {:ok, map()} | {:error, term()}
     @spec get_agent_status(agent_id :: String.t(), include_metrics :: boolean()) :: {:ok, map()} | {:error, term()}
     ```
   - Update stubs in [`Prismatic.MCP.Exec`](../../apps/prismatic/lib/prismatic/mcp/exec.ex:319-377)
   - **Unlocks:** 3 tools (agent.*)

**Deliverable:** 41% → 68% tool completion (6 tools functional)

#### Phase 2: P1 Enhancement (Week 2)
**Goal:** Complete all tool handlers

1. **Storage Tool Handlers**
   - Wire `storage.adapters` to `PrismaticStorage.Registry.list_adapters/0`
   - Wire `storage.query` to `PrismaticStorage.Router.query/3`
   - **Unlocks:** 2 tools

2. **System Metrics Integration**
   - Wire `system.metrics` to `PrismaticWeb.Metrics.Collector.get_all_metrics/0`
   - **Unlocks:** 1 tool

3. **Resource Management**
   - Create new module `Prismatic.MCP.Resources`
   - Implement URI schemes: `file://`, `db://`, `config://`, `cache://`
   - Update [`Prismatic.MCP.Server`](../../apps/prismatic/lib/prismatic/mcp/server.ex:431-471) handlers
   - **Adds:** MCP protocol completeness

4. **Prompts Integration**
   - Wire to `PrismaticWeb.Prompts` context (already exists)
   - Format for MCP protocol
   - **Adds:** 27k+ prompt library access via MCP

**Deliverable:** 68% → 95% tool completion (4 more tools + protocol features)

#### Phase 3: P2 Self-Healing & Dogfooding (Week 3)
**Goal:** Production hardening with self-healing

1. **MCP Console LiveView UI**
   - Location: `apps/prismatic_web/lib/prismatic_web/live/mcp_console_live.ex`
   - Real-time dashboard with Chart.js integration
   - Tool execution monitoring, metrics, audit trail
   - Add to navigation as "MCP Dashboard"

2. **Self-Healing Framework**
   - Module: `apps/prismatic/lib/prismatic/mcp/tools/self_heal.ex`
   - Detect incidents using `system.health`, `system.metrics`
   - Generate remediation plans
   - Execute fixes using MCP tools
   - Verify recovery

3. **CI MCP Gate**
   - Workflow: `.github/workflows/mcp-gate.yml`
   - Quality gates using MCP tools
   - Merge blocking on failure
   - Metrics published to MCP Console

4. **Production Hardening**
   - Audit log database persistence
   - SSE event replay
   - Comprehensive documentation

**Deliverable:** 100% complete, production-ready with self-healing

### Implementation Approach

**Architecture Principles:**
1. **Leverage Existing Infrastructure** - Don't rebuild what works (85% complete)
2. **Production MCP Only** - Focus on `apps/prismatic/`, archive `apps/prismatic_mcp/`
3. **No Breaking Changes** - Maintain backward compatibility
4. **Security First** - All tools respect auth, RBAC, audit, whitelist
5. **Dogfooding** - All development operations use MCP tools

**Self-Healing Architecture:**

```
┌─────────────────────────────────────────────────────────┐
│         SELF-HEALING ORCHESTRATOR                       │
│         (Prismatic.MCP.Tools.SelfHeal)                  │
└─────────────────────────────────────────────────────────┘
         │
         ├──> 1. DETECT (using MCP tools)
         │    └── system.health, system.metrics
         │    └── storage.adapters health checks
         │    └── agent.status monitoring
         │
         ├──> 2. ANALYZE (incident classification)
         │    └── incident.compile_failure
         │    └── incident.test_failure
         │    └── incident.ui_navigation_break
         │    └── incident.adapter_degradation
         │
         ├──> 3. PLAN (remediation strategy)
         │    └── Generate fix steps
         │    └── Estimate duration
         │    └── Check permissions
         │
         ├──> 4. EXECUTE (using MCP tools)
         │    └── exec.run for commands
         │    └── storage.query for data fixes
         │    └── agent.* for coordination
         │
         └──> 5. VERIFY (using MCP tools)
              └── system.health confirms recovery
              └── Metrics return to baseline
              └── Incident marked resolved
```

**MCP Console Architecture:**

```
┌─────────────────────────────────────────────────────────┐
│         MCP CONSOLE LIVEVIEW                            │
│         (PrismaticWeb.McpConsoleLive)                   │
└─────────────────────────────────────────────────────────┘
         │
         ├──> Real-Time Metrics
         │    └── Tool execution counts by category
         │    └── Success/failure rates (Chart.js)
         │    └── P50/P95/P99 latency (Chart.js)
         │    └── Concurrent executions gauge
         │
         ├──> Tool Registry Browser
         │    └── 22 tools with schemas
         │    └── Test tool execution (dry-run)
         │    └── JSON schema viewer
         │
         ├──> Audit Trail Viewer
         │    └── Real-time execution log
         │    └── Filter by tool/user/status
         │    └── Execution detail drill-down
         │
         ├──> Self-Healing Status
         │    └── Active incidents
         │    └── Remediation history
         │    └── MTTR dashboard
         │
         └──> Integration Links
              └── System Health dashboard
              └── Analytics dashboard
              └── Swagger API docs
              └── Prometheus /metrics
```

**CI MCP Gate Architecture:**

```yaml
name: MCP Quality Gate

on:
  pull_request:
    branches: [main, develop]
  push:
    branches: [main, develop]

jobs:
  mcp-gate:
    name: MCP Quality Gate
    runs-on: ubuntu-latest
    steps:
      - name: MCP Compile Check
        run: |
          curl -X POST http://localhost:4000/api/mcp/exec \
            -H "Content-Type: application/json" \
            -d '{"tool": "exec.run", "args": {"command": "mix compile --warnings-as-errors"}}'
      
      - name: MCP Test Coverage
        run: |
          curl -X POST http://localhost:4000/api/mcp/exec \
            -H "Content-Type: application/json" \
            -d '{"tool": "exec.run", "args": {"command": "mix coveralls.json --min-coverage 90"}}'
      
      - name: MCP System Health
        run: |
          curl -X POST http://localhost:4000/api/mcp/exec \
            -H "Content-Type: application/json" \
            -d '{"tool": "system.health", "args": {"check_components": true}}'
      
      - name: MCP Storage Health
        run: |
          curl -X POST http://localhost:4000/api/mcp/exec \
            -H "Content-Type: application/json" \
            -d '{"tool": "storage.adapters", "args": {"include_metrics": true}}'
      
      - name: MCP Agent Health
        run: |
          curl -X POST http://localhost:4000/api/mcp/exec \
            -H "Content-Type: application/json" \
            -d '{"tool": "agent.list", "args": {"status": "all"}}'
```

## Consequences

### Positive Consequences

**Immediate Benefits:**
- **Complete MCP Protocol**: All 22 tools functional, full protocol compliance
- **Self-Healing Capability**: Platform detects and remediates incidents automatically
- **Operational Visibility**: Real-time MCP Console shows tool health and usage
- **Quality Enforcement**: CI gates prevent merging degraded code
- **Continuous Validation**: Dogfooding proves MCP reliability daily

**Long-Term Benefits:**
- **Reduced MTTR**: Self-healing reduces incident response from hours to minutes
- **Platform Intelligence**: System understands its own state through introspection
- **AI-Friendly**: MCP tools enable advanced AI agent coordination
- **Knowledge Capture**: Audit trail creates institutional memory
- **Evolutionary Capability**: Platform can introspect and improve itself

**Measurable Outcomes:**
- Tool completion: 41% → 100% (+59%)
- MTTR: Expected <5 minutes for P0 incidents
- CI reliability: Expected 95%+ pass rate
- MCP tool coverage: 100% of platform operations
- Dogfooding coverage: All development operations via MCP

### Negative Consequences

**Implementation Costs:**
- **Development Effort**: 3 weeks focused development (15-20 person-days)
- **Testing Overhead**: Comprehensive tests for 13 new tool implementations
- **Documentation Debt**: 5 major design documents + tool documentation
- **Learning Curve**: Team must learn MCP tool usage patterns

**Operational Risks:**
- **Complexity**: Self-healing introduces new failure modes
- **Tool Dependencies**: CI now depends on MCP infrastructure uptime
- **Debug Difficulty**: Self-healing may mask underlying issues
- **Resource Usage**: MCP Console adds LiveView memory overhead

**Mitigation Strategies:**
- Phased rollout with extensive testing per phase
- Self-healing has manual override capability
- CI has fallback to direct `mix` commands if MCP fails
- MCP Console uses LiveView streams for memory efficiency
- Comprehensive monitoring and alerting for MCP operations

### Neutral Consequences

**Process Changes:**
- Development workflow changes to MCP-first
- CI pipeline adds MCP gate job (parallel to existing jobs)
- Operations team monitors MCP Console in addition to existing dashboards
- Documentation split between MCP-specific and traditional guides

## Alternatives Considered

### Alternative A: Minimal Completion (Introspection Only)
**Description:** Complete only introspection tools (already at 100%), leave other categories as stubs

**Pros:**
- No development effort required
- Zero risk of breaking changes
- Immediate availability

**Cons:**
- MCP remains feature-incomplete (41% only)
- No agent coordination capability
- No self-healing possibility
- Poor ROI on existing 85% infrastructure investment

**Decision:** ❌ Rejected - Wastes existing investment, limits value

### Alternative B: Build from Scratch
**Description:** Deprecate existing MCP, start fresh with modern MCP SDK

**Pros:**
- Clean slate architecture
- Latest MCP protocol features
- Simplified design

**Cons:**
- Wastes 7,000+ lines of production-ready code
- Loses auth, audit, rate limiting implementations
- 6+ months of development time
- Breaks existing MCP integrations

**Decision:** ❌ Rejected - Wasteful, high risk, unnecessary

### Alternative C: Phased Completion with Self-Healing (Chosen)
**Description:** Complete remaining tools in priority order, add self-healing framework, create Console UI, implement CI gate

**Pros:**
- Builds on existing 85% foundation
- Incremental value delivery
- Low risk through phased approach
- Enables self-healing capability
- Proves reliability through dogfooding

**Cons:**
- 3 weeks development time
- Requires comprehensive testing
- Increases system complexity

**Decision:** ✅ Selected - Best ROI, manageable risk, complete solution

### Alternative D: External MCP Server
**Description:** Run standalone `apps/prismatic_mcp/` as separate service

**Pros:**
- Microservices architecture
- Independent scaling
- Isolation from main app

**Cons:**
- 60% complete vs 85% for production MCP
- No auth, audit, or rate limiting
- Requires separate deployment
- Loses deep Prismatic integration

**Decision:** ❌ Rejected - Incomplete, complex deployment, limited integration

## Implementation Plan

### Phase 1: Critical Path (Days 1-7)

**Day 1-3: Blackboard Messaging**
- [ ] Design ETS message storage schema
- [ ] Implement `Prismatic.Blackboard.list_topics/0`
- [ ] Implement `Prismatic.Blackboard.list_messages/2` with pagination
- [ ] Implement `Prismatic.Blackboard.get_message/2`
- [ ] Implement `Prismatic.Blackboard.post/3` with PubSub broadcast
- [ ] Update exec.ex handlers (lines 274-317)
- [ ] Unit tests + integration tests
- [ ] Manual API testing via curl

**Day 4-6: Agent Registry Functions**
- [ ] Implement `PrismaticAgents.Registry.list_agents/1` with filters
- [ ] Implement `PrismaticAgents.Registry.ping_agent/2` with timeout
- [ ] Implement `PrismaticAgents.Registry.get_agent_status/2` with metrics
- [ ] Add 30-second TTL caching
- [ ] Update exec.ex handlers (lines 319-377)
- [ ] Unit tests + integration tests
- [ ] Performance testing with 180+ agents

**Day 7: Integration Testing**
- [ ] Full test suite: `mix test`
- [ ] Coverage check: `mix coveralls.html` (≥90%)
- [ ] End-to-end API testing
- [ ] Performance validation
- [ ] Documentation updates

### Phase 2: Enhancement (Days 8-14)

**Day 8-9: Storage Tool Integration**
- [ ] Wire `storage.adapters` to real adapter registry
- [ ] Wire `storage.query` to storage router
- [ ] Test with all 5 adapters (ETS, Ecto, Meilisearch, Redis, KuzuDB)

**Day 10: System Metrics**
- [ ] Wire `system.metrics` to `PrismaticWeb.Metrics.Collector`
- [ ] Support period filtering (5m, 15m, 1h, 24h)

**Day 11-12: Resource Management**
- [ ] Create `Prismatic.MCP.Resources` module
- [ ] Implement URI schemes (file://, db://, config://, cache://)
- [ ] Update server handlers

**Day 13-14: Prompts Integration**
- [ ] Wire to `PrismaticWeb.Prompts` context
- [ ] Format for MCP protocol
- [ ] Test with 27k+ prompt library

### Phase 3: Self-Healing & Dogfooding (Days 15-21)

**Day 15-17: MCP Console UI**
- [ ] Create McpConsoleLive module
- [ ] Real-time metrics dashboard with Chart.js
- [ ] Tool registry browser
- [ ] Audit trail viewer
- [ ] Self-healing status panel
- [ ] Add to navigation (AI dropdown)

**Day 18-19: Self-Healing Framework**
- [ ] Create `Prismatic.MCP.Tools.SelfHeal` module
- [ ] Implement incident detection
- [ ] Implement remediation planning
- [ ] Implement fix execution
- [ ] Implement recovery verification
- [ ] Integration tests for incident scenarios

**Day 20: CI MCP Gate**
- [ ] Create `.github/workflows/mcp-gate.yml`
- [ ] Implement quality gates using MCP tools
- [ ] Configure as required status check
- [ ] Test merge blocking

**Day 21: Production Hardening**
- [ ] Database migration for `mcp_audit_logs`
- [ ] Implement audit persistence
- [ ] Implement SSE event replay
- [ ] Configuration documentation
- [ ] Deployment guide

## Impact Analysis

### Developer Impact

**What's New for Developers:**
- MCP tools available for all platform operations
- Self-healing reduces manual incident response
- MCP Console provides operational visibility
- CI gate enforces quality through MCP tools
- Dogfooding proves MCP reliability

**Migration Required:**
- Learn MCP tool invocation patterns
- Adopt MCP-first development workflow
- Use MCP Console for debugging
- Update deployment scripts to use MCP tools

**Benefits:**
- Faster debugging via introspection tools
- Automated incident remediation
- Real-time platform visibility
- Quality enforced by CI

### Operations Impact

**What's New for Ops:**
- Self-healing reduces P0/P1 incident MTTR
- MCP Console shows real-time tool execution
- CI blocks merges failing quality gates
- Audit trail provides incident forensics

**New Responsibilities:**
- Monitor MCP Console dashboard
- Review self-healing actions
- Manage tool whitelists
- Respond to MCP gate failures

**Benefits:**
- Reduced manual incident response
- Better platform visibility
- Automated quality enforcement
- Historical incident data

### Platform Impact

**System Changes:**
- MCP becomes production-critical (was experimental)
- Self-healing adds autonomous remediation
- CI depends on MCP infrastructure uptime
- New database table for audit persistence

**Performance Impact:**
- MCP Console: ~10MB LiveView memory per connected client
- Tool execution: <100ms latency per operation
- Self-healing: ~30-second incident detection interval
- CI gate: +2-3 minutes per pipeline run

**Scalability:**
- SSE streams: Limit to 100 concurrent clients
- Tool execution: 4 concurrent max (already configured)
- Audit logs: 90-day retention with TimescaleDB compression

## Related Decisions

### Supersedes

- None (new capability)

### Superseded By

- None (active)

### Related

- [ADR-0001](ADR-0001-core-system-instructions.md) - Core System Instructions
- [ADR-0010](ADR-0010-blackboard-system-architecture.md) - Blackboard Architecture
- [ADR-0057](ADR-0057-unified-multi-agent-platform-integration.md) - Multi-Agent Platform

### Influences

- All future MCP enhancements
- Self-healing framework evolution
- AI agent coordination patterns
- CI/CD quality gate strategies

## Documentation Updates

### Documentation to Update

- [x] [`tmp/mcp/discovery.json`](../../tmp/mcp/discovery.json) - Analysis artifact
- [x] [`tmp/mcp/architecture-map.md`](../../tmp/mcp/architecture-map.md) - Visual architecture
- [x] [`tmp/mcp/gap-analysis.md`](../../sites/promo/content/glossary/gap-analysis.md) - Detailed gaps
- [ ] [`CLAUDE.md`](../../CLAUDE.md) - Add MCP completion context
- [ ] [`README.md`](../../README.md) - Add MCP Console to features

### New Documentation Required

- [ ] `docs/mcp/TOOL_IMPLEMENTATION_SPEC.md` - Detailed tool specifications
- [ ] `docs/mcp/CONSOLE_DESIGN_SPEC.md` - UI/UX design for MCP Console
- [ ] `docs/mcp/CI_GATE_SPEC.md` - CI gate workflow specification
- [ ] `docs/mcp/IMPLEMENTATION_ROADMAP.md` - Week-by-week plan
- [ ] `docs/mcp/SELF_HEALING_GUIDE.md` - Self-healing framework usage

## Success Metrics

**Completion Metrics:**
- ✅ Tool implementation: 41% → 100% (+59%)
- ✅ Tool categories complete: 3/7 → 7/7 (100%)
- ✅ Protocol compliance: resources + prompts implemented
- ✅ Test coverage: ≥90% for all MCP modules
- ✅ Documentation: 100% of tools documented with examples

**Self-Healing Metrics:**
- ✅ MTTR for P0 incidents: <5 minutes
- ✅ Self-healing success rate: ≥80%
- ✅ Incidents auto-resolved: ≥60%
- ✅ False positive rate: <10%
- ✅ Manual override usage: <20%

**Dogfooding Metrics:**
- ✅ CI gate pass rate: ≥95%
- ✅ MCP tool coverage: 100% of development operations
- ✅ Tool reliability: ≥99% success rate
- ✅ Average tool latency: <50ms
- ✅ Concurrent execution utilization: <50% of limit

**Operational Metrics:**
- ✅ MCP Console uptime: ≥99.9%
- ✅ SSE stream stability: <1% disconnect rate
- ✅ Audit log persistence: 100% durability
- ✅ Tool execution throughput: ≥100 ops/sec
- ✅ Dashboard load time: <2 seconds

**Validation Criteria:**
```bash
# All must pass before marking ADR as "Accepted"
mix test --cover                    # ≥90% coverage
mix credo --strict                  # No issues
mix dialyzer                        # No type errors
curl http://localhost:4000/api/mcp/tools  # 22 tools
# All tools must return {:ok, result} not stubs
```

## References

### Internal Resources

- [`tmp/mcp/discovery.json`](../../tmp/mcp/discovery.json) - Discovery analysis
- [`tmp/mcp/recommendations.md`](../../tmp/mcp/recommendations.md) - Implementation recommendations
- [`apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex`](../../apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex:1) - MCP REST API
- [`apps/prismatic/lib/prismatic/mcp/exec.ex`](../../apps/prismatic/lib/prismatic/mcp/exec.ex:1) - Tool execution
- [`apps/prismatic_web/lib/prismatic_web/live/system_health_live.ex`](../../apps/prismatic_web/lib/prismatic_web/live/system_health_live.ex:1) - LiveView patterns

### External Resources

- [Model Context Protocol Specification](https://modelcontextprotocol.io)
- [MCP TypeScript SDK](https://github.com/modelcontextprotocol/typescript-sdk)
- [Phoenix LiveView Guide](https://hexdocs.pm/phoenix_live_view/)
- [Chart.js Documentation](https://www.chartjs.org/)
- [GitHub Actions Documentation](https://docs.github.com/en/actions)

## Changelog Integration

**Version:** 1.0.0  
**Release Notes:**

```markdown
## MCP Completion & Self-Healing [1.0.0] - 2025-10-XX

### Added
- ✨ Complete MCP tool implementation (22/22 tools functional)
- ✨ Self-healing framework using MCP introspection
- ✨ MCP Console LiveView UI with real-time dashboards
- ✨ CI MCP gate for quality enforcement
- ✨ Blackboard messaging layer for agent coordination
- ✨ Agent Registry MCP integration
- ✨ Storage adapter query tools
- ✨ Resource management with URI schemes
- ✨ Prompts integration (27k+ prompt library)

### Changed
- 🔄 MCP moved from experimental to production-critical
- 🔄 CI pipeline adds MCP gate as required check
- 🔄 Development workflow adopts MCP-first approach

### Fixed
- 🐛 Blackboard tools no longer return stubs
- 🐛 Agent tools now return real registry data
- 🐛 System metrics use actual Metrics.Collector data
- 🐛 Audit logs persisted to database (not just ETS)

### Security
- 🔒 MCP tool whitelist enforced in production
- 🔒 Self-healing actions require explicit authorization
- 🔒 Audit trail includes all self-healing operations
- 🔒 MCP Console respects RBAC permissions
```

**Template Version:** 1.0  
**Last Updated:** 2025-10-08  
**Review Status:** Proposed

## Appendices

### Appendix A: Tool Completion Roadmap

**P0 - Critical (Week 1):**
- `blackboard.list`, `blackboard.get`, `blackboard.post`
- `agent.list`, `agent.ping`, `agent.status`

**P1 - High (Week 2):**
- `storage.adapters`, `storage.query`
- `system.metrics`
- `resources/list`, `resources/read`
- `prompts/list`, `prompts/get`

**P2 - Medium (Week 3):**
- `claude.commands.list`, `claude.commands.get`
- `claude.agents.list`, `claude.agents.get`, `claude.agents.discover`
- `exec.run`

### Appendix B: Self-Healing Incident Scenarios

**Scenario 1: Compile Failure**
- Detection: CI compile step fails
- Analysis: Parse compiler errors
- Plan: Identify affected modules
- Execute: Apply known fixes via file edits
- Verify: Re-compile, confirm success

**Scenario 2: Test Failure**
- Detection: Test suite fails
- Analysis: Parse test output
- Plan: Identify failing tests
- Execute: Re-run with debug, apply fixes
- Verify: Re-test, confirm pass

**Scenario 3: UI Navigation Break**
- Detection: LiveView crash in Console
- Analysis: Check router, controller, template
- Plan: Identify broken route or component
- Execute: Fix route definition or component
- Verify: Smoke test navigation paths

**Scenario 4: Adapter Degradation**
- Detection: `storage.adapters` shows unhealthy adapter
- Analysis: Check adapter connection, latency
- Plan: Restart adapter or failover
- Execute: Supervisor restart or routing change
- Verify: Confirm adapter healthy

### Appendix C: MCP Console UI Wireframe

```
┌─────────────────────────────────────────────────────────┐
│ MCP CONSOLE                                    [🔄][⚙️]│
├─────────────────────────────────────────────────────────┤
│                                                         │
│ ┌─────────────┐ ┌─────────────┐ ┌─────────────┐       │
│ │ Tool Execs  │ │ Success Rate│ │ Avg Latency │       │
│ │   1,234     │ │    98.5%    │ │    45ms     │       │
│ └─────────────┘ └─────────────┘ └─────────────┘       │
│                                                         │
│ ┌─────────────────────────────────────────────────┐   │
│ │ Tool Execution Rate (Chart.js)                  │   │
│ │ [Line chart showing ops/sec over time]          │   │
│ └─────────────────────────────────────────────────┘   │
│                                                         │
│ ┌─────────────────────────────────────────────────┐   │
│ │ Tool Registry Browser                           │   │
│ │ ┌───────────┬─────────┬────────┬──────────┐    │   │
│ │ │ Tool      │ Category│ Status │ Executions│   │   │
│ │ ├───────────┼─────────┼────────┼──────────┤    │   │
│ │ │system.hlth│ system  │   ✅   │   423     │   │   │
│ │ │agent.list │ agent   │   ✅   │   234     │   │   │
│ │ │...        │ ...     │  ...   │   ...     │   │   │
│ │ └───────────┴─────────┴────────┴──────────┘    │   │
│ └─────────────────────────────────────────────────┘   │
│                                                         │
│ ┌─────────────────────────────────────────────────┐   │
│ │ Recent Executions (Live Stream)                 │   │
│ │ • 19:35:45 system.health → success (34ms)       │   │
│ │ • 19:35:43 agent.list → success (67ms)          │   │
│ │ • 19:35:40 storage.adapters → success (12ms)    │   │
│ └─────────────────────────────────────────────────┘   │
│                                                         │
│ ┌─────────────────────────────────────────────────┐   │
│ │ Self-Healing Status                             │   │
│ │ Active Incidents: 0                             │   │
│ │ Last Remediation: 2h ago (test_failure)         │   │
│ │ MTTR (24h): 4.2 minutes                         │   │
│ └─────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────┘
```

### Appendix D: Dogfooding Implementation

**Pre-Commit Hook:**
```bash
#!/bin/bash
# .git/hooks/pre-commit - Route through MCP

# Compile check via MCP
curl -s -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "exec.run", "args": {"command": "mix compile --warnings-as-errors"}}' \
  | jq -e '.ok' || exit 1

# Test via MCP
curl -s -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "exec.run", "args": {"command": "mix test"}}' \
  | jq -e '.ok' || exit 1
```

**Developer Scripts:**
```bash
# scripts/dev/compile.sh - Use MCP instead of direct mix
mcp_exec() {
  curl -s -X POST http://localhost:4000/api/mcp/exec \
    -H "Content-Type: application/json" \
    -d "{\"tool\": \"exec.run\", \"args\": {\"command\": \"$1\"}}"
}

# All commands go through MCP
mcp_exec "mix compile"
mcp_exec "mix test"
mcp_exec "mix format"
```

**Benefits:**
- Real usage data collected
- Early bug detection
- Continuous MCP validation
- Metrics for optimization

---

_This ADR establishes MCP as a production-critical self-healing platform, completing the infrastructure, adding autonomous remediation capabilities, and proving reliability through dogfooding._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
