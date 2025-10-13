# CLAUDE.md - Prismatic Storage

## Project Overview

**Prismatic Storage** is a unified, trait-based storage abstraction layer for Elixir/Phoenix applications, inspired by Rust's trait system. It provides a consistent API across multiple storage backends while maintaining compile-time safety and performance optimization capabilities.

## ⚠️ CRITICAL: MANDATORY AGENT USAGE REQUIREMENT

**THIS IS A STRICTLY ENFORCED, AUTOMATED, MANDATORY REQUIREMENT FOR ALL DEVELOPMENT WORK**

### Agent Usage Policy

**ALWAYS use ALL available required agents for EVERY task.** This is not optional. This is automatically enforced.

#### Mandatory Agent Deployment Process:

1. **ALWAYS start with Supreme Coordinators:**
   - `/supreme_coordinator` - For cross-domain orchestration
   - `/prismatic_supreme_commander` - For platform-wide decisions
   - `/strategic_command` - For architectural decisions
   - `/tactical_command` - For implementation coordination

2. **ALWAYS deploy specialized agents for specific domains:**
   - **Phoenix LiveView Specialist** - For all LiveView work
   - **Database Core Specialist** - For all database operations
   - **Elixir Core Specialist** - For core Elixir patterns
   - **QA Testing Specialist** - For comprehensive testing
   - **QA Review Specialist** - For code review and quality
   - **Performance Optimization Conductor** - For performance work
   - **UI/UX Specialists** - For frontend work

3. **NEVER work without proper agent coordination:**
   - ❌ FORBIDDEN: Direct implementation without agent deployment
   - ✅ REQUIRED: Supreme Coordinator → Specialized Agents → Implementation
   - ✅ REQUIRED: Comprehensive agent-based planning before execution
   - ✅ REQUIRED: Cross-domain integration through coordination agents

4. **Agent Selection Criteria:**
   - Identify the supreme coordinator for the domain
   - Deploy all specialized agents related to the task
   - Ensure cross-functional agent collaboration
   - Always use the "best selection of agents to achieve best possible results"

5. **Enforcement:**
   - This requirement applies to ALL sessions automatically
   - No exceptions allowed
   - Must be followed even for new sessions without explicit reminder
   - Violations indicate system failure and must be corrected immediately

### Agent Ecosystem Overview

The Prismatic Platform has **38+ specialized agents** organized hierarchically:

- **Supreme Command**: Ultimate authority (ARCHER Supreme, Supreme Commander)
- **Strategic/Tactical Command**: Multi-domain coordination
- **Domain Specialists**: Storage, Web, Analytics, LLM, OSINT
- **Elite Commandos**: Tactical operations (Hit-and-run, Search-and-destroy)
- **Tactical Squads**: Alpha (Critical Ops), Bravo (Intelligence)
- **Czech Intelligence**: Market-specific operations

See `.claude/AGENT_REGISTRY.md` and `.claude/agents/registry.md` for complete agent specifications.

## 🔗 CRITICAL: MANDATORY MCP COORDINATION PROTOCOL

**⚡ ALL AGENT OPERATIONS MUST USE MCP FOR COORDINATION AND COMMUNICATION**

The Prismatic Platform enforces **Model Context Protocol (MCP)** for all multi-agent operations, enabling real-time coordination between Claude Code instances, distributed task execution, and comprehensive context sharing.

### Mandatory MCP Integration Rules

**EVERY agent deployment and coordination MUST follow these rules:**

1. **BEFORE deploying any agent** → Register intent via `POST /api/mcp/exec`
2. **DURING agent execution** → Broadcast progress via `mcp:agents` PubSub topic
3. **AFTER agent completion** → Share results via `mcp:artifacts` topic
4. **WHEN coordinating multiple agents** → Use `mcp:coordination` for task distribution
5. **ALL agent discussions** → Must be visible in MCP Blackboard frames

### MCP Infrastructure

**Server Endpoint**: `http://localhost:4000/api/mcp/`

**Available Endpoints**:
- `GET /api/mcp/describe` - Discover MCP server capabilities
- `GET /api/mcp/state` - Query current system state and active agents
- `GET /api/mcp/tools` - List available MCP tools
- `POST /api/mcp/exec` - Execute agent deployment or coordination tasks
- `GET /api/mcp/events` - Subscribe to real-time agent events (SSE)
- `POST /api/mcp/jsonrpc` - JSON-RPC 2.0 interface for advanced operations

**PubSub Topics**:
- `mcp:system` - System-wide coordination and health
- `mcp:agents` - Agent lifecycle, progress, and status
- `mcp:coordination` - Multi-instance task distribution
- `mcp:artifacts` - Shared code, reports, and results

**MCP Blackboard Frames** (6 shared knowledge spaces):
- `agents` - Agent status, capabilities, current assignments
- `tasks` - Task assignments, priorities, and progress tracking
- `coordination` - Multi-agent coordination messages and workflows
- `shared_knowledge` - Learnings, patterns, and insights discovered during execution
- `artifacts` - Generated code, reports, test results, documentation
- `chat` - Agent-to-agent communication and discussions

### Agent Coordination Workflow

**Standard Multi-Agent Coordination Pattern**:

```elixir
# Step 1: Register Agent Deployment Intent
POST /api/mcp/exec
{
  "tool": "agent.deploy",
  "args": {
    "agent_name": "phoenix-liveview-specialist",
    "task": "Implement real-time dashboard with Chart.js",
    "coordinator": "claude-instance-1",
    "estimated_duration": "30m",
    "dependencies": ["database-core-specialist", "ui-flowbite-specialist"]
  }
}

# Step 2: Broadcast Progress Updates
Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:agents", {
  :agent_progress,
  %{
    agent: "phoenix-liveview-specialist",
    progress: 50,
    status: "implementing",
    current_step: "Creating LiveView module",
    artifacts: ["dashboard_live.ex"]
  }
})

# Step 3: Request Coordination with Other Agents
Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:coordination", {
  :coordination_request,
  %{
    from_agent: "phoenix-liveview-specialist",
    to_agent: "database-core-specialist",
    request_type: "schema_verification",
    payload: %{tables: ["metrics", "system_health"]}
  }
})

# Step 4: Share Completed Artifacts
Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:artifacts", {
  :artifact_created,
  %{
    agent: "phoenix-liveview-specialist",
    artifact_type: "liveview_module",
    path: "apps/prismatic_web/lib/prismatic_web/live/dashboard_live.ex",
    dependencies: ["metrics_schema.ex"],
    test_coverage: "95%"
  }
})

# Step 5: Mark Agent Completion
POST /api/mcp/exec
{
  "tool": "agent.complete",
  "args": {
    "agent_name": "phoenix-liveview-specialist",
    "status": "success",
    "artifacts": ["dashboard_live.ex", "dashboard_live_test.exs"],
    "metrics": {
      "duration": "28m",
      "test_coverage": "95%",
      "quality_score": "9.2/10"
    }
  }
}
```

### Multi-Claude Instance Coordination

**Use Cases Requiring MCP Coordination**:

1. **Parallel Development** - Multiple Claude instances working on different features simultaneously
2. **Distributed Testing** - Test suite execution across multiple instances (75% time savings)
3. **Code Review Distribution** - Parallel review of large PRs (66% time savings)
4. **Cross-Domain Integration** - Coordinating storage, web, analytics, and LLM agents
5. **Emergency Response** - Rapid deployment of specialized agent teams

**Discovery and Registration**:

```bash
# Claude Instance 1 registers itself
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "instance.register",
    "args": {
      "instance_id": "claude-main-dev",
      "capabilities": ["elixir", "phoenix", "testing", "documentation"],
      "available": true,
      "max_concurrent_tasks": 3
    }
  }'

# Claude Instance 2 discovers available instances
curl http://localhost:4000/api/mcp/describe

# Claude Instance 2 requests task coordination
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "coordination.request",
    "args": {
      "task": "Implement authentication tests",
      "required_capabilities": ["elixir", "testing"],
      "priority": "high"
    }
  }'
```

### Real-Time Event Streaming

**Subscribe to Agent Events** (Server-Sent Events):

```bash
# Monitor all agent activity in real-time
curl -N http://localhost:4000/api/mcp/events?filter=agents

# Monitor coordination messages
curl -N http://localhost:4000/api/mcp/events?filter=coordination

# Monitor artifact creation
curl -N http://localhost:4000/api/mcp/events?filter=artifacts
```

### Enforcement and Compliance

**This MCP coordination protocol is MANDATORY for all agent operations:**

- ❌ **FORBIDDEN**: Agent deployment without MCP registration
- ❌ **FORBIDDEN**: Multi-agent coordination without PubSub broadcasting
- ❌ **FORBIDDEN**: Artifact sharing outside MCP Blackboard
- ✅ **REQUIRED**: All agent deployments via `/orchestrate` or Task tool must register with MCP
- ✅ **REQUIRED**: Real-time progress updates for all long-running agent operations
- ✅ **REQUIRED**: Artifact sharing through `mcp:artifacts` topic for reusability

**For complete MCP documentation, see**:
- `.claude/mcp/MCP-USAGE-GUIDE.md` - Complete usage guide for Claude Code
- `.claude/mcp/inter-instance-communication-architecture.md` - Technical architecture
- `.claude/AGENT_REGISTRY.md` - Agent-specific MCP integration rules

## Intelligent Slash Commands

The platform provides powerful AI-assisted development commands with **automatic agent discovery** and **iterative query refinement**:

### 🧠 `/brainstorm [problem]` - Strategic Ideation Command

Intelligent brainstorming with multi-agent collaboration:

- **Agent Discovery**: Auto-discovers 6-8 relevant agents from 150+ specialists
- **Query Refinement**: Multi-stage requirement analysis and expansion
- **Interactive Loop**: User chooses Continue/Refine/Adjust/Proceed at each stage
- **Output**: Comprehensive brainstorm report with ranked recommendations

**Example**:
```bash
/brainstorm "Design multi-tenant data isolation for Prismatic Storage"
→ Discovers: storage-core-architect, database-core-specialist, backend-performance-engineer
→ Refines: isolation strategies, performance trade-offs, security implications
→ Delivers: ADR with 3-5 architecture options, implementation roadmap
```

### ⚡ `/code [task]` - Implementation Command with QA

Hands-on coding with mandatory quality gates:

- **Skill-Based Discovery**: Assembles team based on technical requirements
- **Implementation**: Generates complete, tested code
- **Quality Gates**: Code review + testing (≥80% coverage) + static analysis + performance
- **Output**: Commit-ready code package with comprehensive tests and docs

**Example**:
```bash
/code "Add Redis caching layer to storage adapters"
→ Discovers: storage + Elixir + performance experts + QA specialists
→ Generates: Source + tests + docs
→ Validates: 94% coverage, 9.2/10 review score, all gates pass ✅
```

### 🎭 `/orchestrate [complex-workflow]` - Multi-Agent Orchestration

Hierarchical coordination for complex cross-domain operations:

- **Strategic Planning**: Supreme command coordinates overall architecture
- **Tactical Execution**: Domain specialists execute in parallel
- **Integration Validation**: Cross-domain testing and quality gates
- **Output**: Execution plan with timelines, resource allocation, risk management

**Example**:
```bash
/orchestrate "Implement complete OSINT intelligence platform"
→ Supreme Command: Overall strategy and architecture
→ Domain Specialists: Storage, Analytics, Web interfaces (parallel)
→ Integration: Cross-domain coordination and testing
→ Delivers: 5-week plan, quality gates, coordinated delivery
```

### Command Infrastructure

**Auto-Update Mechanism**:
- Monitors `.claude/agents/**/*.md` for changes (file watcher)
- Rebuilds searchable agent index when registry updates
- Notifies user of new agents available for discovery
- Cache TTL: 180 seconds (hot-reload support)

**Agent Selection Algorithm**:
```
Score = Domain_Match(40%) + Capability_Match(30%) +
        Authority_Level(15%) + Coordination_Fit(10%) + Availability(5%)
```

**See Also**: `.claude/commands/` for all available commands including `/investigate`, `/commit`, `/google-hacking`, `/email-osint`, and 20+ specialized operations.

### Developer Experience (DX) Commands

**10 additional commands** that dramatically improve developer productivity:

1. **`/explain [pattern]`** - Instant code understanding with multi-agent analysis
2. **`/quickstart [type] [name]`** - Feature scaffolding (10x faster development)
3. **`/fix [issue]`** - Smart debugging with root cause analysis
4. **`/doc [component]`** - Auto-documentation generation
5. **`/test [scope]`** - AI test generation (≥90% coverage)
6. **`/refactor [target]`** - Safe refactoring with migration plans
7. **`/ui-enhance [component]`** - UX improvements (Flowbite compliance)
8. **`/security-audit [scope]`** - OWASP compliance & vulnerability assessment
9. **`/perf-profile [component]`** - Performance profiling with flame graphs

**Complete DX Workflow**:
```bash
/explain "pattern" → /quickstart "feature" → /code "task" →
/test "scope" → /perf-profile → /security-audit → /doc
```

Each DX command uses intelligent agent discovery to assemble the perfect expert team for the task.

## Analysis Context

For comprehensive project context and findings, refer to:
`~/dev/prismatic-platform/tmp/self/`

This analysis repository contains:
- System architecture insights and detailed technical analysis
- Feature inventory and implementation status tracking
- Development progress monitoring and quality metrics
- Code patterns and development workflow documentation
- Agent ecosystem integration and coordination frameworks

## Architecture Philosophy

This project implements the architectural principles outlined in ["The Benefits of Streamlined Architecture"](https://korczis.medium.com/the-benefits-of-streamlined-architecture-why-its-crucial-for-long-term-growth-46f127b10301), specifically addressing:

- **Future-proofing**: Avoid architectural decisions that become expensive to change (like the sequential ID → UUID migration problem)
- **Reduced coupling**: Business logic remains independent of specific storage implementation details
- **Scalability**: Easy migration between storage backends as requirements evolve
- **Maintainability**: Consistent interfaces reduce complexity and technical debt

## Technology Stack

### Backend
- **Language**: Elixir 1.15+
- **Framework**: Phoenix (umbrella application)
- **Architecture**: Rust-inspired traits system using Elixir macros
- **Streaming**: GenStage, Flow, Broadway for backpressure and parallel processing
- **Testing**: ExUnit with property-based testing
- **Documentation**: ExDoc with comprehensive doctests

### Frontend & Web Interface
- **UI Framework**: Phoenix LiveView for real-time interactive dashboards
- **Design System**: Flowbite with TailwindCSS for consistent modern UI
- **Visualization**: Chart.js integration for real-time data charts
- **JavaScript**: Custom hooks for chart management and real-time updates
- **Responsive Design**: Mobile-first approach with Flowbite best practices
- **Icons**: Heroicons for consistent iconography

### Monitoring & Analytics
- **Real-time Dashboards**: System Health (CPU, Memory, Storage) monitoring
- **Business Intelligence**: Operations and latency analytics with BI patterns
- **Telemetry**: Phoenix Telemetry for metrics collection
- **Health Checks**: Comprehensive adapter and system health monitoring

## Project Structure

```
prismatic/                          # Root umbrella project
├── apps/
│   ├── prismatic_storage_core/      # Core traits, protocols, behaviors
│   │   └── CLAUDE.md               # Core component documentation
│   ├── prismatic/                   # Main API and coordination layer
│   │   └── CLAUDE.md               # Main API documentation
│   ├── prismatic_web/               # Phoenix web interface with real-time dashboards
│   │   ├── CLAUDE.md               # Web interface documentation
│   │   ├── lib/prismatic_web/live/dashboard_live.ex      # Main BI dashboard
│   │   ├── lib/prismatic_web/live/system_health_live.ex  # System Health monitoring
│   │   ├── lib/prismatic_web/live/analytics_live.ex      # Performance analytics
│   │   ├── assets/js/hooks.js       # Chart.js integration hooks
│   │   └── lib/prismatic_web/components/navigation.ex    # Flowbite navigation
│   ├── prismatic_storage_ets/       # In-memory ETS adapter
│   │   └── CLAUDE.md               # ETS adapter documentation
│   ├── prismatic_storage_ecto/      # PostgreSQL/database adapter (planned)
│   ├── prismatic_storage_meilisearch/ # Full-text search adapter (planned)
│   └── prismatic_storage_kuzudb/    # Graph database adapter (planned)
├── config/                          # Configuration files
├── docs/                           # Additional documentation
└── CLAUDE.md                       # This file - project overview and links
```

## Core Components

### 1. Trait System (`prismatic_storage_core`)

Rust-inspired trait system providing:

- **Compile-time verification**: Missing implementations caught at compile time
- **Default implementations**: Reduce boilerplate while allowing overrides
- **Associated types**: Type-safe generic programming
- **Associated constants**: Adapter-specific configuration
- **Trait composition**: Mix multiple traits seamlessly

### 2. Storage Adapters

#### ETS Adapter (`prismatic_storage_ets`)

- **Use case**: High-performance in-memory caching
- **Capabilities**: Concurrent reads, fast writes, no persistence
- **Ideal for**: Session storage, temporary data, performance-critical caching

#### Ecto Adapter (`prismatic_storage_ecto`)

- **Use case**: Persistent relational data storage
- **Capabilities**: ACID transactions, complex queries, relationships
- **Ideal for**: User data, business logic, structured data with relationships

#### Meilisearch Adapter (`prismatic_storage_meilisearch`)

- **Use case**: Full-text search and faceted navigation
- **Capabilities**: Instant search, typo tolerance, faceted filtering
- **Ideal for**: Product catalogs, document search, user-facing search

#### KuzuDB Adapter (`prismatic_storage_kuzudb`)

- **Use case**: Graph database for relationship-heavy data
- **Capabilities**: Graph traversal, relationship queries, network analysis
- **Ideal for**: Social networks, recommendation systems, knowledge graphs

### 3. Streaming Architecture

Built on GenStage/Flow/Broadway for:

- **Backpressure handling**: Prevent memory overflow under load
- **Parallel processing**: Utilize all CPU cores efficiently
- **Error resilience**: Automatic retry and error handling
- **Monitoring**: Built-in telemetry and metrics

## Key Features

### Unified API

```elixir
# Same API works across all storage backends
PrismaticStorage.put(:cache, "user:123", user_data)
PrismaticStorage.put(:database, "user:123", user_data)
PrismaticStorage.put(:search_index, "user:123", user_data)
```

### Seamless Migration

```elixir
# Move data between backends without application changes
PrismaticStorage.migrate(:old_storage, :new_storage, {:all}, batch_size: 5000)
```

### Type-Safe Generics

```elixir
# Trait bounds ensure compile-time compatibility
defgeneric migrate_data, bounds: [Streamable, Storable] do
  # Implementation guaranteed to work with any compatible adapter
end
```

### Streaming Processing

```elixir
# Handle large datasets with proper backpressure
PrismaticStorage.stream(:database, {:users, active: true})
|> Flow.from_enumerable(stages: 4)
|> Flow.map(&process_user/1)
|> Flow.into(PrismaticStorage.stream_sink(:search_index))
```

## Development Workflow

### 🚀 Multi-Instance Development (Recommended)

For parallel development with 50-75% time savings:

```bash
# Launch multiple Claude Code instances in tmux
./scripts/dev/launch-multi-claude.sh

# Use MCP coordination for parallel work
# - Claude-1 (Coordinator): Orchestrates tasks
# - Claude-2+ (Workers): Execute assigned work
# See: scripts/dev/README.md
```

**Quick coordination commands**:
```bash
# Check MCP health
./scripts/dev/mcp-coordinator-helper.sh health

# List instances
./scripts/dev/mcp-coordinator-helper.sh list-instances

# Stream coordination events
./scripts/dev/mcp-coordinator-helper.sh stream coordination
```

**Documentation**:
- **[Self-Development Workflow](.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)** - Complete multi-instance guide
- **[MCP Usage Guide](.claude/mcp/MCP-USAGE-GUIDE.md)** - API reference
- **[Development Scripts](scripts/dev/README.md)** - Automation scripts

### 1. Start with Core

```bash
cd apps/prismatic_storage_core
mix test
```

### 2. Build Adapters Incrementally

```bash
# Start with simplest adapter (ETS)
cd apps/prismatic_storage_ets
mix test

# Add database support
cd apps/prismatic_storage_ecto
mix test

# Add search capabilities
cd apps/prismatic_storage_meilisearch
mix test

# Add graph database
cd apps/prismatic_storage_kuzudb
mix test
```

### 3. Integration Testing

```bash
# Test cross-adapter functionality
cd apps/prismatic_storage
mix test
```

## Benefits Achieved

### 1. Architectural Flexibility

- **No vendor lock-in**: Switch storage backends with configuration changes
- **Gradual migration**: Move data incrementally without downtime
- **Multi-backend**: Use optimal storage for each use case simultaneously

### 2. Performance Optimization

- **Adapter-specific optimizations**: Each backend leverages its strengths
- **Streaming processing**: Handle large datasets efficiently
- **Concurrent operations**: Parallel processing across multiple backends

### 3. Developer Experience

- **Consistent API**: Learn once, use everywhere
- **Compile-time safety**: Catch errors before deployment
- **Rich documentation**: Comprehensive docs with executable examples
- **Contract testing**: Ensure all adapters behave consistently

### 4. Production Readiness

- **Health monitoring**: Built-in adapter health checks
- **Telemetry integration**: Comprehensive metrics and monitoring
- **Error handling**: Graceful degradation and recovery
- **Migration tools**: Safe data movement between backends

## Real-World Scenarios

### E-commerce Platform

```elixir
# Product data in database for consistency
PrismaticStorage.put(:database, product_id, product_data)

# Search index for customer-facing search
PrismaticStorage.put(:search, product_id, search_data)

# Cache frequently accessed items
PrismaticStorage.put(:cache, "hot:#{product_id}", product_data)

# Recommendation graph for "customers also bought"
PrismaticStorage.put(:graph, product_id, recommendation_edges)
```

### Social Media Application

```elixir
# User profiles in database
PrismaticStorage.put(:database, user_id, user_profile)

# Social graph in graph database
PrismaticStorage.put(:graph, user_id, social_connections)

# Active sessions in memory
PrismaticStorage.put(:cache, "session:#{session_id}", session_data)

# Content search index
PrismaticStorage.put(:search, post_id, searchable_content)
```

### Analytics Dashboard

```elixir
# Stream large datasets for processing
PrismaticStorage.stream(:warehouse, {:events, date_range: last_30_days})
|> Flow.from_enumerable(stages: 8)
|> Flow.map(&aggregate_metrics/1)
|> Flow.partition(key: &extract_dimension/1)
|> Flow.reduce(fn -> %{} end, &merge_aggregates/2)
|> Flow.into(PrismaticStorage.stream_sink(:analytics_db))
```

## Testing Strategy

### Contract Testing

All adapters must pass the same behavioral contract tests:

```elixir
defmodule MyAdapterTest do
  use PrismaticStorage.AdapterContractTest,
    adapter_module: MyAdapter,
    config: [...]
end
```

### Performance Testing

Built-in benchmarks for each operation:

```elixir
# Measure throughput and latency
PrismaticStorage.TestHelpers.benchmark_adapter(:my_adapter, operations: 10_000)
```

### Property-Based Testing

Generate random test cases to find edge cases:

```elixir
# Test with random data shapes and access patterns
use PropCheck
property "adapter maintains consistency", [:verbose] do
  # Property implementation
end
```

## Monitoring and Observability

### Telemetry Events

- `[:prismatic_storage, :operation, :start | :stop | :exception]`
- `[:prismatic_storage, :stream, :start | :stop]`
- `[:prismatic_storage, :migration, :start | :stop]`

### Health Checks

```elixir
# Check all adapters
PrismaticStorage.Health.all_health_checks()

# Check specific adapter
PrismaticStorage.Health.health_check(:my_adapter)
```

### Metrics Dashboard

Integration with popular monitoring tools:

- Prometheus/Grafana
- StatsD/DataDog
- Custom telemetry handlers

## Migration Path

### From Existing Systems

1. **Identify Storage Patterns**: Catalog current storage usage
2. **Choose Initial Adapter**: Start with closest match (usually Ecto)
3. **Implement Gradually**: Replace storage calls incrementally
4. **Add Additional Backends**: Introduce specialized storage as needed
5. **Optimize**: Fine-tune configurations and implementations

### Example Migration

```elixir
# Before: Direct Ecto usage
MyApp.Repo.get(User, id)

# After: Prismatic Storage
PrismaticStorage.get(:database, id)

# Benefit: Can now easily add caching
PrismaticStorage.get(:cache, id) ||
  PrismaticStorage.get(:database, id)
```

## Future Roadmap

### Planned Adapters

- **Redis**: Distributed caching and pub/sub
- **S3/Object Storage**: Large file and media storage
- **Neo4j**: Enterprise graph database
- **Elasticsearch**: Advanced search and analytics
- **ClickHouse**: Time-series and analytics data
- **ScyllaDB**: High-performance NoSQL

### Advanced Features

- **Multi-region replication**: Automatic data distribution
- **Conflict resolution**: Handle distributed system conflicts
- **Schema evolution**: Manage data format changes over time
- **Query federation**: Cross-adapter queries and joins
- **Intelligent caching**: ML-driven cache strategies

## App-Specific Documentation

Each application in this umbrella project has its own CLAUDE.md file with specific implementation details:

- **[prismatic_storage_core/CLAUDE.md](apps/prismatic_storage_core/CLAUDE.md)** - Core traits, protocols, and behaviors
- **[prismatic/CLAUDE.md](apps/prismatic/CLAUDE.md)** - Main API and coordination layer
- **[prismatic_web/CLAUDE.md](apps/prismatic_web/CLAUDE.md)** - Phoenix web interface and user interactions
- **[prismatic_storage_ets/CLAUDE.md](apps/prismatic_storage_ets/CLAUDE.md)** - In-memory ETS adapter implementation
- **[prismatic_agents/CLAUDE.md](apps/prismatic_agents/CLAUDE.md)** - Agent runtime, registry, coordination, and performance monitoring (100+ agents)

## Contributing

### Development Setup

```bash
git clone <repository>
cd prismatic
mix deps.get
mix test
```

### Adding New Adapters

1. Create new app: `mix new prismatic_storage_<name>`
2. Implement required traits: `Storable`, `Identifiable`
3. Add optional traits: `Queryable`, `Streamable`, etc.
4. Add contract tests: `use PrismaticStorage.AdapterContractTest`
5. Document thoroughly: `@moduledoc`, `@doc`, doctests, typespecs

### Documentation Standards

- Every module needs comprehensive `@moduledoc`
- Every public function needs `@doc` with examples
- All functions need `@spec` typespecs
- Include doctests for all examples
- Maintain CHANGELOG.md for each release

## License

[License information to be added]

## Contact

[Contact information to be added]

## MANDATORY TAILWINDCSS USAGE

**CRITICAL: ALL frontend styling MUST use TailwindCSS utility classes. Custom CSS and inline styles are STRICTLY FORBIDDEN.**

### Core Styling Rules

The Prismatic Platform enforces **TailwindCSS-first development** with **Flowbite component library** for all UI work:

#### ✅ REQUIRED PATTERNS

**TailwindCSS Utility Classes**:
```html
<!-- ✅ CORRECT: TailwindCSS utilities -->
<div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-800 rounded-lg shadow-sm">
  <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Dashboard</h2>
  <span class="px-3 py-1 text-sm font-medium text-green-800 bg-green-100 rounded-full dark:bg-green-900 dark:text-green-300">
    Active
  </span>
</div>
```

**Flowbite Components**:
```html
<!-- ✅ CORRECT: Flowbite button -->
<button type="button" class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800">
  Submit
</button>

<!-- ✅ CORRECT: Flowbite card -->
<div class="block max-w-sm p-6 bg-white border border-gray-200 rounded-lg shadow hover:bg-gray-100 dark:bg-gray-800 dark:border-gray-700 dark:hover:bg-gray-700">
  <h5 class="mb-2 text-2xl font-bold tracking-tight text-gray-900 dark:text-white">Card Title</h5>
  <p class="font-normal text-gray-700 dark:text-gray-400">Card content here.</p>
</div>
```

**Responsive Design**:
```html
<!-- ✅ CORRECT: Mobile-first responsive utilities -->
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
  <div class="p-4">Column 1</div>
  <div class="p-4">Column 2</div>
  <div class="p-4">Column 3</div>
</div>

<!-- ✅ CORRECT: Responsive text sizes -->
<h1 class="text-2xl md:text-3xl lg:text-4xl font-bold">Responsive Heading</h1>
```

**Dark Mode Support**:
```html
<!-- ✅ CORRECT: Dark mode variants -->
<div class="bg-white dark:bg-gray-900 text-gray-900 dark:text-white">
  <p class="text-gray-600 dark:text-gray-400">Supporting text</p>
  <button class="bg-blue-600 hover:bg-blue-700 dark:bg-blue-500 dark:hover:bg-blue-600">
    Action
  </button>
</div>
```

#### ❌ FORBIDDEN PATTERNS

**Inline Styles**:
```html
<!-- ❌ FORBIDDEN: Inline styles -->
<div style="display: flex; padding: 16px; background-color: #f9fafb;">
  Never use inline styles
</div>

<!-- ❌ FORBIDDEN: Style attribute with dynamic values -->
<div style="width: <%= @dynamic_width %>px;">
  Use TailwindCSS w-* classes instead
</div>
```

**Custom CSS Files**:
```css
/* ❌ FORBIDDEN: Custom CSS in .css files */
.my-custom-class {
  display: flex;
  padding: 16px;
  background-color: #f9fafb;
}

/* ❌ FORBIDDEN: Component-specific CSS */
.dashboard-card {
  border-radius: 8px;
  box-shadow: 0 1px 3px rgba(0,0,0,0.1);
}
```

**Non-Flowbite Components**:
```html
<!-- ❌ FORBIDDEN: Bootstrap classes -->
<button class="btn btn-primary">Bootstrap Button</button>

<!-- ❌ FORBIDDEN: Material-UI classes -->
<div class="mdc-card">Material Card</div>

<!-- ❌ FORBIDDEN: Custom component libraries -->
<SomeOtherLibrary.Button>Don't use other libraries</SomeOtherLibrary.Button>
```

### Component Guidelines

#### Flowbite Component Catalog

**Always use Flowbite components** from: https://flowbite.com/docs/getting-started/introduction/

**Required Components**:
1. **Buttons** - `text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5`
2. **Cards** - `block p-6 bg-white border border-gray-200 rounded-lg shadow hover:bg-gray-100 dark:bg-gray-800`
3. **Forms** - `bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5`
4. **Tables** - `w-full text-sm text-left rtl:text-right text-gray-500 dark:text-gray-400`
5. **Navigation** - `flex items-center justify-between p-4 bg-white border-b dark:bg-gray-800 dark:border-gray-700`
6. **Dropdowns** - `z-10 hidden bg-white divide-y divide-gray-100 rounded-lg shadow w-44 dark:bg-gray-700`
7. **Modals** - `fixed top-0 left-0 right-0 z-50 hidden w-full p-4 overflow-x-hidden overflow-y-auto md:inset-0 h-[calc(100%-1rem)] max-h-full`
8. **Alerts** - `flex items-center p-4 mb-4 text-sm text-blue-800 rounded-lg bg-blue-50 dark:bg-gray-800 dark:text-blue-400`
9. **Badges** - `bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-blue-900 dark:text-blue-300`
10. **Breadcrumbs** - `flex px-5 py-3 text-gray-700 border border-gray-200 rounded-lg bg-gray-50 dark:bg-gray-800 dark:border-gray-700`

#### LiveView Integration

**Phoenix Components with TailwindCSS**:
```elixir
# ✅ CORRECT: Function component with TailwindCSS classes
def card(assigns) do
  ~H"""
  <div class="block p-6 bg-white border border-gray-200 rounded-lg shadow hover:bg-gray-100 dark:bg-gray-800 dark:border-gray-700 dark:hover:bg-gray-700">
    <h5 class="mb-2 text-2xl font-bold tracking-tight text-gray-900 dark:text-white">
      <%= @title %>
    </h5>
    <p class="font-normal text-gray-700 dark:text-gray-400">
      <%= render_slot(@inner_block) %>
    </p>
  </div>
  """
end

# ❌ FORBIDDEN: Component with inline styles
def bad_card(assigns) do
  ~H"""
  <div style="padding: 24px; background: white; border-radius: 8px;">
    <%= @title %>
  </div>
  """
end
```

### Chart.js Integration

**Real-time Charts with TailwindCSS Container**:
```html
<!-- ✅ CORRECT: Chart.js with TailwindCSS container -->
<div class="p-4 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
  <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Operations per Second</h3>
  <canvas id="operations-chart" class="w-full h-64" phx-hook="McpChart" data-chart-type="line"></canvas>
</div>
```

**JavaScript Hook with TailwindCSS-styled Chart**:
```javascript
// ✅ CORRECT: Chart.js configuration with TailwindCSS colors
Hooks.McpChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    this.chart = new Chart(ctx, {
      type: this.el.dataset.chartType,
      data: {
        labels: [],
        datasets: [{
          label: 'Operations/sec',
          data: [],
          borderColor: '#3b82f6', // TailwindCSS blue-500
          backgroundColor: 'rgba(59, 130, 246, 0.1)', // TailwindCSS blue-500 with opacity
          tension: 0.4
        }]
      },
      options: {
        plugins: {
          legend: {
            labels: {
              color: '#1f2937' // TailwindCSS gray-800
            }
          }
        }
      }
    });
  }
};
```

### Enforcement Rules

**Pre-commit Checks**:
- ❌ Block commits with `style=` attributes
- ❌ Block commits with custom `.css` files (except `app.css` with TailwindCSS directives)
- ❌ Block commits with non-Flowbite component classes
- ✅ Allow TailwindCSS utility classes
- ✅ Allow Flowbite component classes

**Code Review Requirements**:
1. All HTML templates MUST use TailwindCSS utilities
2. All components MUST follow Flowbite design patterns
3. All responsive design MUST use Tailwind breakpoints (`sm:`, `md:`, `lg:`, `xl:`, `2xl:`)
4. All dark mode support MUST use `dark:` variants
5. All colors MUST use TailwindCSS color palette

**Testing Requirements**:
- Test Flowbite component rendering
- Test responsive breakpoints
- Test dark mode variants
- Test accessibility (ARIA labels, keyboard navigation)

### Resources

- **TailwindCSS Documentation**: https://tailwindcss.com/docs
- **Flowbite Components**: https://flowbite.com/docs/getting-started/introduction/
- **Flowbite Phoenix Components**: Use Flowbite classes in Phoenix.Component
- **Chart.js Integration**: https://www.chartjs.org/docs/latest/

**Key Principle**: "If it's not a TailwindCSS utility or Flowbite component class, don't use it."

## MANDATORY NAVIGATION & UI RULES

**CRITICAL: Navigation system (topbar, navbar, dropdowns) MUST remain functional at ALL times. Rozmrdávání navigace je ABSOLUTNĚ NEPŘIJATELNÉ.**

### Core Navigation Architecture

The navigation system is built on **Phoenix LiveView integration** with these critical components:

1. **File**: `apps/prismatic_web/lib/prismatic_web/components/navigation.ex`
   - Contains all navigation components (main_navbar, nav_dropdown, etc.)
   - Uses Phoenix.LiveView.JS for dropdown toggle functionality
   - **DO NOT modify dropdown logic without testing**

2. **Layouts**:
   - `root.html.heex` - Contains `main_navbar` component (DO NOT DUPLICATE)
   - `app.html.heex` - Only LiveView content wrapper (NO navigation components)

3. **JavaScript**: `apps/prismatic_web/assets/js/app.js`
   - Backup dropdown initialization (legacy support)
   - **Primary system**: LiveView JS commands via phx-click

### FORBIDDEN ACTIONS

❌ **NEVER** remove `phx-click` from dropdown buttons
❌ **NEVER** duplicate navigation components between root.html.heex and app.html.heex
❌ **NEVER** modify `toggle_dropdown/1` without understanding LiveView.JS
❌ **NEVER** change dropdown HTML structure without verifying IDs match
❌ **NEVER** remove `data-dropdown-toggle` attributes

### REQUIRED ACTIONS

✅ **ALWAYS** test navigation after ANY component changes:
   ```bash
   # Start server
   mix phx.server

   # Test all dropdowns manually in browser
   # - Dashboard dropdown
   # - LLM dropdown
   # - Storage dropdown
   # - OSINT dropdown
   # - All other dropdowns
   ```

✅ **ALWAYS** verify dropdown button structure:
   ```elixir
   <button
     type="button"
     id={"#{@id}-button"}
     data-dropdown-toggle={@id}
     phx-click={toggle_dropdown(@id)}  # CRITICAL!
     class="..."
   >
   ```

✅ **ALWAYS** verify dropdown menu has correct ID:
   ```elixir
   <div id={@id} class="z-20 hidden ...">
   ```

### Emergency Fix Protocol

If navigation breaks:

1. **Immediate actions**:
   ```bash
   git diff apps/prismatic_web/lib/prismatic_web/components/navigation.ex
   git diff apps/prismatic_web/lib/prismatic_web/components/layouts/
   ```

2. **Check for common issues**:
   - Missing `phx-click` attribute on buttons
   - Duplicate navigation components in layouts
   - Changed `toggle_dropdown/1` function
   - Modified dropdown IDs

3. **Revert if necessary**:
   ```bash
   git checkout apps/prismatic_web/lib/prismatic_web/components/navigation.ex
   ```

4. **Test before commit**:
   - Open http://localhost:4000/
   - Click EVERY dropdown menu
   - Verify they open/close correctly

### Documentation References

- **Navigation Components**: See `apps/prismatic_web/CLAUDE.md` for detailed component docs
- **LiveView JS**: https://hexdocs.pm/phoenix_live_view/Phoenix.LiveView.JS.html
- **Previous Issues**:
  - 2025-09-30: Fixed duplicate components breaking navigation
  - 2025-09-30: Fixed SystemHealthLive pattern matching
  - 2025-09-30: Added LiveView JS dropdown toggle

## MANDATORY TESTING RULE

**CRITICAL: After completing each todo, MUST run full clean rebuild, full test suite, fix all tests before continuing.**

This prevents accumulating errors, breaking existing functionality, running in circles. Essential for productivity and system stability.

**Workflow after each todo completion:**
1. `mix clean`
2. `mix deps.get`
3. `mix compile`
4. `mix test`
5. Fix any failures before proceeding
6. `mix phx.server` - verify application starts without errors

**CRITICAL TEST MANAGEMENT:**
- After performing each batch of steps, tests MUST be passing
- Any test failures MUST be tracked and converted to actionable TODOs
- Bug fixes should be prioritized and systematically addressed
- Test status should be continuously monitored and reported in step completion reports

## MANDATORY TODO TRACKING

**CRITICAL: After completing each TODO step, MUST create timestamped tracking file in `.claude/todos/` hierarchy.**

This is **STRICTLY ENFORCED** for all development work, AI agent operations, and project management. No exceptions.

### Granular TODO Workflow (MANDATORY)

**ALWAYS maintain granular, actionable TODO lists with continuous refinement:**

1. **Each TODO ≤30 minutes** - Break down larger tasks immediately
2. **Include exact file/function names** - Specify precisely what to change
3. **After EACH completion**:
   - Mark as completed ✅
   - Refine remaining TODOs
   - Create timestamped file in `.claude/todos/YYYY/MM/DD/`
   - Show brief progress update (1-2 lines)
   - Continue automatically to next TODO
4. **NO batching** - Update after each single TODO completion
5. **NO waiting** - Continue automatically without user input

**Example**: ❌ "Implement OpenAI provider" → ✅ "Install req library", "Create adapter skeleton", "Add API key config", etc.

See `.claude/todos/README.md` for complete granular TODO workflow specification.

**Hierarchical Structure:**
```
.claude/todos/%Y/%m/%d/%Y-%m-%d-%H-%M-slug.md
```

**Example:**
```
.claude/todos/2025/09/29/2025-09-29-20-46-knowledge-base-restructuring.md
```

**Required TODO File Sections:**
1. **Header**: Date, Status, Priority, Category
2. **What Was Completed**: Detailed list with checkboxes (✅)
3. **What Is Next**: Immediate actions with estimates
4. **Dependencies & Blockers**: Critical path identification
5. **Decisions Made**: What, why, alternatives, impact
6. **Risks & Mitigation**: Impact, probability, mitigation strategy
7. **Metrics**: Progress, quality, performance metrics
8. **Next Session Actions**: Immediate, short-term, medium-term
9. **Notes**: Additional context and observations

**When to Create TODO Files:**
- ✅ After completing each TODO step (mandatory)
- ✅ At major milestones (phase completions, feature implementations)
- ✅ When context switches (pausing work, switching tasks)
- ✅ After significant decisions (architectural, technology choices)
- ✅ When encountering blockers (document attempts and resolution path)

**TODO List Management After Each Step:**
After completing each TODO step, you MUST:
1. **Refine TODO List**: Granularly update TodoWrite with completed items and new discovered tasks
2. **Update Comprehensively**: Break down complex tasks into specific actionable items
3. **Display Status**: Show brief progress update with completed/remaining count
4. **Continue Automatically**: Proceed to next task without user prompt
5. **Relative Links**: ALL file references in documentation MUST use clickable relative links (e.g., `[file](../path/to/file.md)`)

**Example Workflow:**
```
[Completes folder README creation]
✅ Update TodoWrite: Mark "Create folder READMEs" as completed
✅ Refine: Add any discovered subtasks
✅ Status: "Completed 7 folder READMEs. Progress: 9/15 phases (60%). Next: Detailed application docs"
✅ Continue: Immediately start next in_progress task
```

**Full Documentation**: See `.claude/todos/README.md` for complete specifications, examples, and enforcement details.

## MANDATORY REPORTING PROTOCOL

**CRITICAL: After each step completion, MUST generate short progress report and update context tracking.**

This ensures project continuity, semantic change tracking, and comprehensive context preservation.

**Step Completion Reporting Workflow:**
1. **Generate Step Report**: Create brief execution report in `tmp/self/reports/`
2. **Update Context**: Record semantic, logic, or scope changes in `tmp/self/context/`
3. **Track Dependencies**: Update affected components in `tmp/self/tracking/`
4. **Document Knowledge**: Preserve new insights in `tmp/self/knowledge/`
5. **Agent Justification**: When starting new agent, document reasoning and expected outcome
6. **Impact Assessment**: Identify and update all affected clients, agents, and components

**Report Requirements:**
- Brief step summary and completion status
- Agent selection justification (when applicable)
- Semantic/logic/scope changes identification
- Affected components and dependencies
- Context preservation for session continuity

**Important Instruction Reminders:**
- Do what has been asked; nothing more, nothing less
- NEVER create files unless absolutely necessary for achieving your goal
- ALWAYS prefer editing an existing file to creating a new one
- NEVER proactively create documentation files (*.md) or README files unless explicitly requested
- ALWAYS update affected components when making semantic, logic, or scope changes

---

_This documentation is maintained by Claude (Anthropic's AI assistant) and represents the architectural vision and implementation details for the Prismatic Storage project._

## Hot Code Swapping Infrastructure

**PRODUCTION-READY**: The Prismatic Platform includes comprehensive hot code upgrade infrastructure enabling zero-downtime deployments and live state migrations for OTP processes.

### Features

- **Intelligent Planning**: Dependency analysis, risk assessment, and upgrade orchestration
- **Safe Execution**: Atomic operations with automatic rollback on failure
- **State Migration**: Sophisticated code_change/3 callbacks for complex state transformations
- **Health Gates**: Pre/post upgrade validation with circuit breaker patterns
- **CLI Tools**: 4 Mix tasks for complete upgrade lifecycle management
- **Property Testing**: Generative tests for migration correctness

### Architecture

#### Core Modules

1. **Prismatic.Upgrades.Planner** ([source](apps/prismatic/lib/prismatic/upgrades/planner.ex))
   - Analyzes module dependencies and compatibility
   - Generates detailed upgrade plans with risk assessment
   - Supports single-module and system-wide upgrades

2. **Prismatic.Upgrades.Executor** ([source](apps/prismatic/lib/prismatic/upgrades/executor.ex))
   - Executes upgrade plans with checkpoint creation
   - Automatic rollback on failure
   - Real-time progress monitoring

3. **Prismatic.Upgrades.Safety** ([source](apps/prismatic/lib/prismatic/upgrades/safety.ex))
   - 5 health gates (CPU, memory, error rate, latency, GC pressure)
   - Circuit breaker implementation
   - System health assessment

#### Priority 1 Modules with Hot-Swap Support

All critical stateful processes include version annotations (`@vsn`) and sophisticated state migration logic:

1. **Prismatic.MCP.Exec.Server** - MCP tool execution queue
   - Queue transformation (opaque type handling)
   - PID re-lookup for supervised processes
   - Priority and metadata migration

2. **Prismatic.Agents.Memory** - Per-agent memory management
   - In-place ETS transformation for backward compatibility
   - New table creation for breaking changes
   - Compression and eviction strategy migration

3. **PrismaticWeb.LLM.ChatSession** - Streaming chat sessions
   - PID cleanup and re-establishment
   - Stream interruption handling
   - Session state preservation

4. **PrismaticWeb.LLM.Orchestrator** - LLM request orchestration
   - Queue enhancement and restructuring
   - Circuit breaker state migration
   - Priority queue implementation

5. **PrismaticWeb.LLM.MemoryManager** - Multi-tier memory
   - ETS table migration patterns
   - Agent configuration updates
   - Consolidation queue handling

### CLI Tools

```bash
# Plan upgrade
mix upgrade.plan Prismatic.MCP.Exec.Server --from 1.0.0 --to 1.1.0

# Execute with automatic rollback
mix upgrade.execute --plan plan.json

# Monitor system status
mix upgrade.status --watch

# Emergency rollback
mix upgrade.rollback --plan plan.json --reason "performance degradation"
```

### Migration Patterns

#### Pattern 1: Add Fields (Backward Compatible)
```elixir
def code_change("1.1.0", old_state, _extra) do
  new_state = Map.put_new(old_state, :new_field, default_value)
  {:ok, new_state}
end
```

#### Pattern 2: Transform Opaque Types
```elixir
def code_change("1.1.0", old_state, _extra) do
  # Queue is opaque - must convert
  queue_list = :queue.to_list(old_state.queue)
  migrated_items = Enum.map(queue_list, &transform/1)
  new_queue = :queue.from_list(migrated_items)
  {:ok, %{old_state | queue: new_queue}}
end
```

#### Pattern 3: PID Cleanup
```elixir
def code_change("1.1.0", old_state, _extra) do
  # PIDs don't survive hot-swap - re-lookup
  new_pid = Process.whereis(MyProcess) || start_fallback()
  {:ok, %{old_state | pid: new_pid}}
end
```

#### Pattern 4: ETS Migration
```elixir
# Strategy A: In-place transformation
def code_change("1.1.0", old_state, _extra) do
  :ets.foldl(fn {key, entry}, acc ->
    migrated = Map.put_new(entry, :version, "1.1.0")
    :ets.insert(@table, {key, migrated})
    acc + 1
  end, 0, @table)
  {:ok, old_state}
end

# Strategy B: New table for breaking changes
def code_change("1.2.0", old_state, _extra) do
  new_table = :ets.new(:new_schema, [:set, :named_table])
  # Copy and transform data
  {:ok, %{old_state | table: new_table}}
end
```

### Testing

- **Property-Based Tests**: Generative testing for migration correctness
- **Contract Tests**: Behavioral verification across versions
- **Integration Tests**: End-to-end upgrade scenarios

See [HOT_SWAP_DEMO.md](apps/prismatic/HOT_SWAP_DEMO.md) for complete demonstration guide.

### Documentation

- **[Hot Swap Demo Guide](apps/prismatic/HOT_SWAP_DEMO.md)** - Complete walkthrough with examples
- **[State Migration Tests](apps/prismatic/test/prismatic/upgrades/state_migrations_test.exs)** - Property tests
- **[Web Tier Migration Tests](apps/prismatic_web/test/prismatic_web/llm/state_migrations_test.exs)** - LiveView process tests

## MCP Inter-Instance Communication

**⚡ CRITICAL: Claude Code instances MUST use MCP for coordination and parallel work.**

The Prismatic Platform provides **Model Context Protocol (MCP)** infrastructure enabling automatic coordination between multiple Claude Code instances for parallel development, distributed testing, and collaborative coding.

### Quick Reference

- **[MCP Usage Guide](.claude/mcp/MCP-USAGE-GUIDE.md)** - Complete usage instructions for Claude Code
- **[Architecture Specification](.claude/mcp/inter-instance-communication-architecture.md)** - Full technical design
- **MCP API Endpoints**: `http://localhost:4000/api/mcp/` (describe, state, tools, exec, events, jsonrpc)
- **PubSub Topics**: `mcp:system`, `mcp:coordination`, `mcp:agents`, `mcp:artifacts`

### Use Cases

1. **Parallel Development**: Implement + test simultaneously (50% time savings)
2. **Distributed Testing**: Run test suite across instances (75% time savings)
3. **Code Review Distribution**: Review PRs in parallel (66% time savings)
4. **Context Sharing**: Automatic artifact and result sharing

See [MCP Usage Guide](.claude/mcp/MCP-USAGE-GUIDE.md) for complete documentation.

### Auto-Start MCP Coordination

**CRITICAL: Automatic MCP coordination between Claude instances is MANDATORY for all development work.**

The Prismatic Platform automatically establishes MCP coordination between all active Claude Code instances:

```bash
# Auto-discovery and registration (runs on startup)
./scripts/dev/mcp-auto-coordinator.sh start

# Manual coordination check
curl http://localhost:4000/api/mcp/describe

# Instance coordination status
curl http://localhost:4000/api/mcp/state
```

**Multi-Instance Development Workflow**:
1. **Instance 1** (Coordinator): Orchestrates tasks via `/orchestrate` or `/archer-supreme`
2. **Instance 2+** (Workers): Auto-register and accept distributed tasks
3. **Coordination**: Automatic via MCP PubSub (`mcp:coordination` topic)
4. **Results**: Shared via MCP Blackboard (`mcp:artifacts` frame)

See [Multi-Instance Development Guide](.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md) for complete setup.

## Production Infrastructure

**CRITICAL: All infrastructure uses GitLab CI/CD and Fly.io deployment. NO GitHub references.**

### GitLab CI/CD Pipeline

The Prismatic Platform uses **GitLab CI/CD** for all continuous integration and deployment:

**Pipeline Configuration**: `.gitlab-ci.yml`
```yaml
stages:
  - test
  - build
  - deploy

test:
  script:
    - mix deps.get
    - MIX_ENV=test mix test --cover
    - MIX_ENV=test mix coveralls.json
  coverage: '/\[TOTAL\]\s+(\d+\.\d+)%/'

build:
  script:
    - docker build -t prismatic-platform .
    - docker tag prismatic-platform registry.gitlab.com/project/prismatic-platform:$CI_COMMIT_SHA

deploy_staging:
  script:
    - flyctl deploy --config fly.staging.toml
  environment:
    name: staging
    url: https://prismatic-staging.fly.dev

deploy_production:
  script:
    - flyctl deploy --config fly.production.toml
  environment:
    name: production
    url: https://prismatic.fly.dev
  when: manual
```

### Fly.io Deployment

**Production Deployment Platform**: Fly.io

**Configuration Files**:
- `fly.production.toml` - Production environment
- `fly.staging.toml` - Staging environment
- `Dockerfile.production` - Multi-stage production build

**Deployment Commands**:
```bash
# Deploy to staging
fly deploy --config fly.staging.toml

# Deploy to production
fly deploy --config fly.production.toml

# Monitor deployment
fly logs --app prismatic-production

# Scale application
fly scale count 3 --app prismatic-production
```

**Infrastructure Stack**:
- **CI/CD**: GitLab CI/CD (NOT GitHub Actions)
- **Container Registry**: GitLab Container Registry
- **Deployment**: Fly.io (global edge deployment)
- **Database**: PostgreSQL on Fly.io
- **Cache**: Redis on Fly.io
- **Search**: Meilisearch on Fly.io
- **Monitoring**: Fly.io metrics + custom telemetry

**Key Infrastructure Principles**:
1. **GitLab-First**: All code, issues, CI/CD, container registry on GitLab
2. **Fly.io Edge**: Global deployment with edge locations
3. **Zero-Downtime**: Rolling deployments with health checks
4. **Multi-Environment**: Staging and production isolation
5. **Infrastructure as Code**: All configuration in version control

### Environment Configuration

**Staging Environment**:
- **URL**: https://prismatic-staging.fly.dev
- **Purpose**: Pre-production testing and validation
- **Deployment**: Automatic on merge to `develop` branch

**Production Environment**:
- **URL**: https://prismatic.fly.dev
- **Purpose**: Live production system
- **Deployment**: Manual trigger from `main` branch
- **High Availability**: Multi-region deployment

## Additional Documentation

For comprehensive project documentation, see:
- **[.claude/KNOWLEDGE_INDEX.md](.claude/KNOWLEDGE_INDEX.md)** - Master cross-reference index (835+ documents)
- **[.claude/README.md](.claude/README.md)** - .claude directory overview
- **[.claude/COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md)** - All slash commands
- **[.claude/AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md)** - All agents (180+)
- **[.claude/audits/README.md](.claude/audits/README.md)** - Development audits
- **[Platform Features (183 total)](.claude/todos/2025/10/04/2025-10-04-session-progress-server-fixes-ui-features.md#-prismatic-platform---comprehensive-feature-declaration)** - Complete feature catalogue across 10 domains

### Session Progress & Context
- **[Latest Session Progress](.claude/todos/2025/10/04/2025-10-04-session-progress-server-fixes-ui-features.md)** - Server fixes, UI improvements, documentation (2025-10-04)
- **[Step Completion Reports](tmp/self/reports/)** - Detailed step-by-step execution reports
- **[Semantic Changes Tracking](tmp/self/context/)** - Logic, structural, and scope changes
- **[Knowledge Insights](tmp/self/knowledge/)** - Patterns, best practices, and technical learnings