# CLAUDE.md - Prismatic Platform

**Prismatic Storage** is a unified, trait-based storage abstraction layer for Elixir/Phoenix, inspired by Rust's trait system. Provides consistent API across multiple storage backends with compile-time safety.

## ⚠️ MANDATORY REQUIREMENTS

### 1. Agent Usage (STRICTLY ENFORCED)

**ALWAYS use agents for ALL tasks via Supreme Coordinators → Specialized Agents**

- Supreme: `/supreme_coordinator`, `/prismatic_supreme_commander`, `/strategic_command`, `/tactical_command`
- Specialists: Phoenix LiveView, Database Core, Elixir Core, QA Testing/Review, Performance, UI/UX

**Agent ecosystem**: 38+ agents (Supreme Command, Strategic/Tactical, Domain Specialists, Elite Commandos, Tactical Squads)
See [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) for complete specs.

### 2. MCP Coordination Protocol (MANDATORY)

**ALL agent operations use Model Context Protocol for coordination**

**Endpoints**: `http://localhost:4000/api/mcp/` (describe, state, tools, exec, events, jsonrpc)
**Topics**: `mcp:system`, `mcp:agents`, `mcp:coordination`, `mcp:artifacts`
**Blackboard**: agents, tasks, coordination, shared_knowledge, artifacts, chat

**Workflow**: Register (POST /api/mcp/exec) → Broadcast progress → Coordinate → Share artifacts → Complete

See [MCP-USAGE-GUIDE.md](.claude/mcp/MCP-USAGE-GUIDE.md) for complete guide.

### 3. TailwindCSS-First (STRICTLY ENFORCED)

**✅ REQUIRED**: TailwindCSS utilities + Flowbite components only
**❌ FORBIDDEN**: Inline styles, custom CSS, non-Flowbite components

```html
<!-- ✅ CORRECT -->
<div class="flex items-center p-4 bg-gray-50 dark:bg-gray-800 rounded-lg shadow-sm">
  <button class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 rounded-lg px-5 py-2.5">Submit</button>
</div>
```

Resources: [TailwindCSS](https://tailwindcss.com/docs) | [Flowbite](https://flowbite.com/docs/getting-started/introduction/)

### 4. Navigation Protection

**Navigation MUST remain functional at ALL times**

- File: `apps/prismatic_web/lib/prismatic_web/components/navigation.ex`
- **NEVER** remove `phx-click` from dropdowns
- **NEVER** duplicate navigation between layouts
- **ALWAYS** test after changes: `mix phx.server` → test all dropdowns

### 5. Testing Rule

**After each TODO**: `mix clean && mix deps.get && mix compile && mix test` → fix failures → verify `mix phx.server` starts

### 6. TODO Tracking

**After EACH step**: Create timestamped file in `.claude/todos/YYYY/MM/DD/`

- Each TODO ≤30 minutes with exact file/function names
- Mark completed → Refine remaining → Show progress → Continue automatically
- See [.claude/todos/README.md](.claude/todos/README.md) for specs

### 7. Reporting Protocol

**After each step**: Generate report in `tmp/self/reports/` + update context tracking

## Architecture

**Philosophy**: [Streamlined Architecture](https://korczis.medium.com/the-benefits-of-streamlined-architecture-why-its-crucial-for-long-term-growth-46f127b10301) - future-proofing, reduced coupling, scalability

**Stack**:
- Backend: Elixir 1.15+, Phoenix (umbrella), Rust-inspired traits, GenStage/Flow/Broadway
- Frontend: LiveView, Flowbite/TailwindCSS, Chart.js, Heroicons
- Monitoring: Phoenix Telemetry, real-time dashboards, health checks

**Structure**:
```
apps/
├── prismatic_storage_core/      # Traits, protocols, behaviors
├── prismatic/                   # Main API, coordination
├── prismatic_web/               # LiveView dashboards, navigation
├── prismatic_agents/            # 100+ agents runtime
├── prismatic_storage_ets/       # In-memory adapter
├── prismatic_storage_ecto/      # PostgreSQL adapter
├── prismatic_storage_meilisearch/ # Full-text search
└── prismatic_storage_kuzudb/    # Graph database
```

## Core Features

**Unified API**:
```elixir
PrismaticStorage.put(:cache, "user:123", data)
PrismaticStorage.put(:database, "user:123", data)
```

**Seamless Migration**:
```elixir
PrismaticStorage.migrate(:old, :new, {:all}, batch_size: 5000)
```

**Streaming**:
```elixir
PrismaticStorage.stream(:db, {:users, active: true})
|> Flow.from_enumerable(stages: 4)
|> Flow.into(PrismaticStorage.stream_sink(:search))
```

## Intelligent Commands

**Development**: `/brainstorm`, `/code`, `/orchestrate`, `/explain`, `/quickstart`, `/fix`, `/doc`, `/test`, `/refactor`, `/ui-enhance`, `/security-audit`, `/perf-profile`

**Agent Discovery**: Auto-discovers 6-8 agents from 150+ specialists
**Selection**: `Score = Domain(40%) + Capability(30%) + Authority(15%) + Coordination(10%) + Availability(5%)`

See [.claude/commands/](.claude/commands/) for all commands.

## Development Workflow

### Multi-Instance (50-75% time savings)

```bash
./scripts/dev/launch-multi-claude.sh  # Launch tmux instances
./scripts/dev/mcp-coordinator-helper.sh health  # Check status
```

Docs: [SELF_DEVELOPMENT_WORKFLOW.md](.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)

### Standard Workflow

```bash
cd apps/prismatic_storage_core && mix test
cd apps/prismatic_storage_ets && mix test
cd apps/prismatic_storage && mix test  # Integration
```

## Storage Adapters

- **ETS**: In-memory, high-performance caching
- **Ecto**: PostgreSQL, ACID transactions
- **Meilisearch**: Full-text search, typo tolerance
- **KuzuDB**: Graph traversal, network analysis

**Planned**: Redis, S3, Neo4j, Elasticsearch, ClickHouse, ScyllaDB

## Testing

**Contract Testing**: All adapters pass behavioral tests
```elixir
use PrismaticStorage.AdapterContractTest, adapter_module: MyAdapter
```

**Property Testing**: Generate random test cases with PropCheck
**Performance**: Built-in benchmarks for throughput/latency

## Hot Code Swapping

**Production-ready zero-downtime deployments**

**Features**: Intelligent planning, safe execution, state migration, health gates
**CLI**: `mix upgrade.plan`, `mix upgrade.execute`, `mix upgrade.status`, `mix upgrade.rollback`

**Patterns**: Add fields, transform opaque types, PID cleanup, ETS migration

See [HOT_SWAP_DEMO.md](apps/prismatic/HOT_SWAP_DEMO.md)

## Production Infrastructure

**CI/CD**: GitLab CI/CD (NOT GitHub)
**Deployment**: Fly.io (global edge)
**Stack**: GitLab Container Registry, PostgreSQL/Redis/Meilisearch on Fly.io

```bash
fly deploy --config fly.staging.toml
fly deploy --config fly.production.toml
```

**Environments**:
- Staging: https://prismatic-staging.fly.dev (auto-deploy from `develop`)
- Production: https://prismatic.fly.dev (manual from `main`)

## Documentation

**Primary**:
- [KNOWLEDGE_INDEX.md](.claude/KNOWLEDGE_INDEX.md) - 835+ document index
- [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) - 180+ agents
- [COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md) - All slash commands

**App-Specific**:
- [prismatic_storage_core/CLAUDE.md](apps/prismatic_storage_core/CLAUDE.md)
- [prismatic/CLAUDE.md](apps/prismatic/CLAUDE.md)
- [prismatic_web/CLAUDE.md](apps/prismatic_web/CLAUDE.md)
- [prismatic_agents/CLAUDE.md](apps/prismatic_agents/CLAUDE.md)
- [prismatic_storage_ets/CLAUDE.md](apps/prismatic_storage_ets/CLAUDE.md)

**Context**: `tmp/self/` - Architecture insights, feature inventory, progress, patterns, agent integration

**Session**: [Latest Progress](.claude/todos/2025/10/04/2025-10-04-session-progress-server-fixes-ui-features.md) | [Platform Features (183)](.claude/todos/2025/10/04/2025-10-04-session-progress-server-fixes-ui-features.md#-prismatic-platform---comprehensive-feature-declaration)

---

_Maintained by Claude (Anthropic's AI) - Architectural vision for Prismatic Storage project_
