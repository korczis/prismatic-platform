# Blitzkrieg Perfecta - Tool Maps & Paths

**Version**: 1.0.0
**Date**: 2025-12-15
**Authority**: ARCHER SUPREME

---

## Tool Map

### CLI Scripts

| Script | Location | Purpose |
|--------|----------|---------|
| `aiad` | `.aiad/bin/aiad` | Main AIAD CLI tool |
| `aiad-doctor` | `.aiad/bin/aiad-doctor` | Validation/diagnostics |
| `aiad-turbo` | `.aiad/bin/aiad-turbo` | Performance mode |

### Mix Tasks

| Task | Purpose | Hard Stop |
|------|---------|-----------|
| `mix compile --warnings-as-errors` | Zero-warning compilation | YES |
| `mix credo --strict` | Static analysis | YES |
| `mix quality.gates` | All 19 quality gates | YES |
| `mix dialyzer` | Type analysis | YES |
| `mix test` | Test suite | YES |
| `mix format --check-formatted` | Format check | YES |
| `mix trinity.verify` | Trinity Bridge validation | NO |
| `mix aiad.verify` | AIAD verification | NO |
| `mix seadf status` | SEADF framework status | NO |

### Command Registry

**Development Commands (22)**:
- `/orchestrate` - Universal orchestrator (PRIMARY)
- `/code` - Code generation
- `/test` - Test generation
- `/fix` - Smart debugging
- `/refactor` - Code refactoring
- `/optimize` - Performance tuning
- `/doc` - Auto-documentation
- `/explain` - Code explanation

**Intelligence Commands (11)**:
- `/investigate` - Multi-domain investigation
- `/email-osint` - Email-to-profile
- `/google-hacking` - Google Dorking
- `/ghost-recon` - Stealth reconnaissance
- `/delta-force` - Precision operations

**Evolution Commands (4)**:
- `/evolve` - Living AIAD evolution
- `/mycelialize` - Pattern propagation
- `/mycelialize-formal` - Lean4 + Prolog
- `/mycelialize-living` - Self-evolving

**Crisis Commands (2)**:
- `/emergency` - Emergency response
- `/archer-supreme` - Impossible missions

### Adapters (OSINT Sources)

| Category | Count | Example Providers |
|----------|-------|-------------------|
| Czech Registry | 15+ | ARES, Justice, CUZK |
| Financial | 10+ | SEC, OpenCorporates |
| Social | 8 | LinkedIn, Twitter, Facebook |
| Technical | 12+ | DNS, WHOIS, Shodan |
| Custom | 200+ | GARDEN/sig absorbed |

### Storage Backends

| Backend | Module | Purpose |
|---------|--------|---------|
| PostgreSQL | `PrismaticStorage.Ecto` | Primary persistence |
| ETS | `PrismaticStorage.ETS` | Hot cache |
| KuzuDB | `PrismaticStorage.KuzuDB` | Graph queries |
| Meilisearch | `PrismaticStorage.Meilisearch` | Full-text search |
| Mnesia | Blackboard | Knowledge frames |

### Export Pipelines

| Pipeline | Format | Purpose |
|----------|--------|---------|
| Investigation Report | PDF/Markdown | Case summaries |
| Artifact Export | JSON | Structured data |
| Session Context | Markdown | Claude Code context |
| Telemetry | JSONL | Audit logs |

---

## Agent Map

### Categories & Hierarchy

```
L1 - SUPREME (3 agents)
├── archer-supreme              Ultimate tactical authority
├── supreme-coordinator         Platform-wide coordination
└── prismatic-supreme-commander Global strategy

L2 - COMMANDERS (25+ agents)
├── Intelligence Commanders
│   ├── risk-intelligence-commander
│   ├── financial-intelligence-commander
│   ├── identity-intelligence-commander
│   └── business-financial-intelligence-commander
├── Domain Commanders
│   ├── unified-orchestrator
│   ├── strategic-command
│   └── tactical-command
└── Specialist Commanders
    ├── ma-intelligence-supreme-commander
    └── cyber-threat-intelligence-commander

L3 - SPECIALISTS (200+ agents)
├── OSINT Specialists
│   ├── osint-dns-specialist
│   ├── domain-intelligence-specialist
│   ├── email-intelligence-specialist
│   └── subdomain-enumeration-specialist
├── Analysis Specialists
│   ├── risk-assessment-commander
│   ├── target-analysis-specialist
│   └── report-synthesis-specialist
├── Technical Specialists
│   ├── code-review-specialist
│   ├── refactoring-specialist
│   └── testing-specialist
└── Domain Specialists
    ├── czech-business-intelligence-specialist
    ├── czech-legal-intelligence-operative
    └── czech-property-intelligence-analyst

L4 - TACTICAL (50+ agents)
├── Execution Squads
│   ├── alpha-squad-critical-ops
│   ├── bravo-squad-intelligence
│   └── charlie-squad-synthesis
└── Support Agents
    ├── commit-orchestrator
    └── session-context-coordinator
```

### Agent Interface Contract

```elixir
# Every agent MUST implement:
%{
  agent_id: String.t(),           # Unique identifier
  inputs: map(),                  # Input parameters
  outputs: map(),                 # Structured output
  status: :success | :failure,    # Execution status
  duration_ms: non_neg_integer(), # Execution time
  metadata: map()                 # Context information
}
```

### Agent Dependencies

```
osint-dns-specialist
  └─ requires: network access, DNS resolvers

domain-intelligence-specialist
  └─ requires: WHOIS access, rate limiting
  └─ depends_on: osint-dns-specialist (optional)

risk-intelligence-commander
  └─ requires: threat intelligence feeds
  └─ depends_on: osint-dns-specialist, domain-intelligence-specialist

report-synthesis-specialist
  └─ requires: LLM access (RuntimeAdapter)
  └─ depends_on: all upstream agents
```

---

## Paths

### Fast Lane: Intent → Expose

```
┌─────────────────────────────────────────────────────────────────────┐
│                         FAST LANE                                   │
│                    (60 seconds max)                                 │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  USER INTENT                                                        │
│  /orchestrate "FAST_INVESTIGATE example.com"                        │
│       │                                                             │
│       ▼                                                             │
│  ┌──────────────────┐                                               │
│  │ PLAN (10ms)      │ Parse intent, create DAG                      │
│  │ - Lane selection │                                               │
│  │ - Step ordering  │                                               │
│  └────────┬─────────┘                                               │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────┐                                               │
│  │ EXECUTE (50s)    │ Agent orchestration                           │
│  │ Step 1: DNS      │─────▶ osint-dns-specialist                    │
│  │ Step 2: WHOIS    │─────▶ domain-intelligence-specialist          │
│  │ Step 3: Risk     │─────▶ risk-intelligence-commander             │
│  │ Step 4: Synth    │─────▶ report-synthesis-specialist             │
│  └────────┬─────────┘                                               │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────┐                                               │
│  │ VERIFY (5s)      │ Quality gates                                 │
│  │ Gate 1: Complete │ All steps finished?                           │
│  │ Gate 2: Schema   │ Output valid JSON?                            │
│  │ Gate 3: Bounds   │ Risk score reasonable?                        │
│  └────────┬─────────┘                                               │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────┐                                               │
│  │ RECORD (2s)      │ Audit trail                                   │
│  │ - EventWriter    │ run_started, step_*, run_completed            │
│  │ - Artifact       │ investigation_result.json                     │
│  │ - Blackboard     │ Knowledge frames                              │
│  └────────┬─────────┘                                               │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────┐                                               │
│  │ EXPOSE (instant) │ UI update                                     │
│  │ - LiveView push  │ Real-time dashboard                           │
│  │ - PubSub event   │ "workflow:{session}:complete"                 │
│  └──────────────────┘                                               │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### Safe Lane: Intent → Expose (with stricter checks)

```
┌─────────────────────────────────────────────────────────────────────┐
│                         SAFE LANE                                   │
│                    (120 seconds max)                                │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  Additional constraints vs Fast Lane:                               │
│  - Double verification passes                                       │
│  - Stricter timeout per step (15s vs 30s)                          │
│  - No fallback agents (fail immediately)                           │
│  - Full schema validation before each step                         │
│  - Mandatory confirmation checkpoint at 50%                        │
│                                                                     │
│  Gate additions:                                                    │
│  - Gate 0: Input validation (sanitization)                         │
│  - Gate 1a: Pre-step schema check                                  │
│  - Gate 2a: Output cross-validation                                │
│  - Gate 4: Invariant enforcement check                             │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### Debug Lane: Intent → Expose (with max verbosity)

```
┌─────────────────────────────────────────────────────────────────────┐
│                         DEBUG LANE                                  │
│                    (300 seconds max)                                │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  Additional features vs Fast Lane:                                  │
│  - VERBOSE telemetry (every function call)                         │
│  - Snapshot at each step (ReplayEngine.checkpoint/2)               │
│  - Full input/output logging (EventWriter.write_debug/2)           │
│  - Replay hooks enabled (can restart from any step)                │
│  - Manual step-through mode (pause between steps)                  │
│                                                                     │
│  Debug outputs:                                                     │
│  - .claude/reports/blitzkrieg_debug_{run_id}.jsonl                 │
│  - Per-step snapshots in priv/snapshots/{run_id}/                  │
│  - Full execution trace with timings                               │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Bottlenecks & Risks

### Slow IO Points

| Point | Mitigation | Timeout |
|-------|------------|---------|
| External DNS queries | Parallel resolution, caching | 10s |
| WHOIS lookups | Rate limiting, fallback providers | 15s |
| LLM synthesis | Streaming, bounded prompt size | 30s |
| Database writes | Async batching, connection pooling | 5s |

### Flaky External Sources

| Source | Failure Mode | Recovery |
|--------|--------------|----------|
| DNS providers | Timeout, SERVFAIL | Retry + fallback resolvers |
| WHOIS services | Rate limiting | Exponential backoff |
| Threat feeds | API changes | Schema validation + alerts |
| LLM providers | Rate limits, outages | Circuit breaker + fallback |

### Non-Deterministic Calls

| Call | Risk | Mitigation |
|------|------|------------|
| External API responses | Content changes | Cache + version tracking |
| LLM completions | Response variation | Temperature=0, seed pinning |
| Time-based operations | Clock drift | Monotonic timestamps |
| Random ID generation | Collision | DeterministicUUID |

### Missing Invariants (Opportunities)

| Gap | Risk Level | Recommendation |
|-----|------------|----------------|
| Cross-lane dependencies | MEDIUM | Add lane coordination protocol |
| Resource accounting | LOW | Add per-lane resource budgets |
| Partial result consistency | MEDIUM | Add atomic partial commits |

---

## Hard Invariants

### Universal (Always Enforced)

1. **Single Entry Point**: All execution via `/orchestrate`
2. **Deterministic IDs**: All entities use DeterministicUUID
3. **Event Logging**: All state changes logged via EventWriter
4. **Quality Gates**: All output passes 3+ verification checks
5. **Bounded Execution**: All lanes have time budgets

### Lane-Specific

**ARCHER_FAST_INVESTIGATE**:
- Max duration: 60 seconds
- Max steps: 6
- Required agents: 2+ (minimum)
- Output schema: InvestigationResult.json

**Future lanes**:
- Define per-lane invariants in `.aiad/blitzkrieg/lanes/{lane_id}.lane.md`

### Enforcement Points

```elixir
# In LaneRouter
def route(intent) do
  with :ok <- validate_single_entry_point(),
       :ok <- validate_lane_exists(intent.lane),
       :ok <- validate_time_budget(intent.lane),
       :ok <- validate_required_agents(intent.lane) do
    execute_lane(intent)
  end
end

# In LaneExecutor
def execute_step(step, context) do
  with :ok <- InvariantEnforcer.validate_all(context.state),
       {:ok, result} <- AgentBridge.execute_agent(step.agent, step.inputs),
       :ok <- QualityGates.verify(result, step.gates) do
    {:ok, result}
  end
end
```

---

## Quick Reference

### Starting a Blitzkrieg Lane

```elixir
# Via /orchestrate command
/orchestrate "FAST_INVESTIGATE example.com"

# Programmatic API
Prismatic.Blitzkrieg.execute_lane(
  :ARCHER_FAST_INVESTIGATE,
  %{target: "example.com"},
  user_id: "user-123"
)
```

### Checking Lane Status

```elixir
# Get run status
Prismatic.Blitzkrieg.get_run_status(run_id)

# Get run artifact
Prismatic.Blitzkrieg.get_artifact(run_id)

# Replay run (for debugging)
Prismatic.Blitzkrieg.replay(run_id, from_step: 2)
```

### Viewing in UI

1. Navigate to Investigation Dashboard
2. Click "Blitzkrieg Runs" in sidebar
3. Select run from list
4. View details / download artifact

---

**Authority**: ARCHER SUPREME
**Classification**: COSMIC CLEARANCE

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
