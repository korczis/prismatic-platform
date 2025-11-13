# CLAUDE.md - Prismatic Platform

**Version**: 3.0.0 (Unified & Compressed with AIAD Integration)
**Last Updated**: 2025-11-11
**Platform Statistics**: 192 agents | 52+ commands | 24 apps | 8,089 Elixir files | 940K+ LOC | 1,733+ docs

---

## 📑 Quick Navigation

### 🎯 Essential Documentation
- **[AIAD Standard](.aiad/README.md)** - AI-Assisted Development standard (vendor-neutral, polyglot)
- **[AIAD Specification](.aiad/SPEC.md)** - Complete technical specification
- **[Agent Registry](.claude/AGENT_REGISTRY.md)** - 192 agents (1 L0 Meta + 191 operational)
- **[Command Registry](.claude/COMMAND_REGISTRY.md)** - 52+ slash commands
- **[Knowledge Index](.claude/KNOWLEDGE_INDEX.md)** - 1,733+ document cross-reference
- **[Latest Session](.claude/session-context/LATEST_SESSION.md)** - Current platform state

### 📚 Core Documentation
- **[Workflows](.claude/workflows/)** - Standard workflows and SOPs
- **[Protocols](.claude/protocols/)** - Mandatory protocols and policies
- **[App-Specific Guides](apps/*/CLAUDE.md)** - Per-app development guides
- **[Architecture Docs](docs/architecture/)** - System design documentation
- **[Operations Guide](docs/operations/)** - Deployment and operations

---

## ⚠️ MANDATORY REQUIREMENTS (P0 - ABSOLUTE)

### 0. Automatic Startup Context Protocol (ENFORCED ON EVERY SESSION START)

**EVERY Claude Code session MUST automatically perform context load and display on first interaction**

#### Session Startup Sequence (Automatic - No User Prompt Required):

**ON FIRST USER MESSAGE** (even if just "hi" or "proceed"):
1. **Check** `.claude/session-context/` directory for latest session file
2. **Load** most recent `YYYY-MM-DD-*-session.md` file (by modification time)
3. **Display** brief debrief report (200-300 words):
   - Previous session summary (what was accomplished)
   - Current platform state (quality score, warnings, test status)
   - Key deliverables from last session
   - Outstanding TODO tickets (PLAT-####)
4. **Recommend** 3-5 logical next steps based on context
5. **Wait** for user directive before taking any action

**Display Format**:
```markdown
**Context loaded**: .claude/session-context/2025-11-09-archer-supreme-complete-session.md
**Previous session**: November 9, 2025 - ARCHER SUPREME Mission Complete

## Quick Summary
[2-3 sentences on achievements]

## Platform State
- Compilation: X warnings (dev/test/prod)
- Tests: X/X passing
- Quality: X/100
- Production: [STATUS]

## Key Deliverables
- [deliverable-1]
- [deliverable-2]
- [deliverable-3]

## Recommended Next Steps
1. [suggestion-1]
2. [suggestion-2]
3. [suggestion-3]

**Ready for directive.**
```

**Enforcement**:
- **Priority**: P0 (Absolute Highest - System Critical)
- **Trigger**: First message in new Claude Code session
- **Automation**: Self-executing (no user prompt needed)
- **Exceptions**: None - runs on EVERY session start

**See**: [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md#-mandatory-context-management-protocol) for complete protocol

---

### 1. Context Management Protocol (CRITICAL - ENFORCED FIRST)

**ALL SESSIONS MUST AUTOMATICALLY SAVE AND LOAD CONTEXT**

#### Automatic Context Management (Highest Priority):

**AT SESSION START**: Load latest session context from `.claude/session-context/`

**DURING active work**:
1. Maintain running log of all actions
2. Auto-save context every 30 minutes
3. Save context before switching agents
4. Save context after major milestones

**AT END of session**:
1. **MANDATORY** final context save to `.claude/session-context/YYYY-MM-DD-{description}-session.md`
2. Include: objectives, actions, files modified, deliverables, decisions, next steps
3. Verify context file written successfully
4. Confirm restoration instructions included

**Context File Requirements**:
- **Mandatory Content**: Complete mission/task description, all actions with timestamps, all files modified/created, all deliverables, verification results, TODO tickets, key decisions, next steps, restoration instructions
- **File Naming**: `.claude/session-context/YYYY-MM-DD-{agent-or-mission-name}-session.md`
- **Format**: Markdown with clear sections, searchable headers, timestamped entries
- **Verification**: Must be loadable by future sessions for full restoration

**Enforcement**: ABSOLUTE - P0 Priority - 100% Required - No Exceptions

#### 🔒 Parallel-Safe Context Protocol (MANDATORY - ENFORCED 2025-11-07)

**BEFORE writing ANY session context, deliverable, report, or TODO elimination**:

```bash
# Step 1: Check for latest session
LATEST_SESSION=$(ls -t .claude/session-context/*.md 2>/dev/null | head -1)

# Step 2: Read and coordinate if exists
if [ -n "$LATEST_SESSION" ]; then
  echo "⚠️  Existing session detected: $LATEST_SESSION"
  # Load and coordinate with existing context
fi

# Step 3: Use unique naming to prevent collisions
SESSION_NAME=".claude/session-context/$(date +%Y-%m-%d)-${AGENT_NAME}-${UNIQUE_ID}-session.md"
```

**Enforcement Rules**:
- ✅ **ALWAYS** check for latest context before saving
- ✅ **ALWAYS** read existing context to coordinate work
- ✅ **ALWAYS** use unique session identifiers
- ❌ **NEVER** blindly overwrite existing sessions
- ❌ **NEVER** assume you're the only active agent

**Priority**: P0 - MANDATORY - Zero Exceptions

**See**: [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md#-parallel-safe-context-protocol) for complete protocol

---

### 2. Agent Usage (STRICTLY ENFORCED)

**ALWAYS use agents for ALL tasks via Supreme Coordinators → Specialized Agents**

- **Supreme**: `/orchestrate` (unified orchestrator - 10× efficiency), `/archer-supreme`, `/supreme-coordinator`, `/strategic-command`, `/tactical-command`
- **Specialists**: 192 specialized agents across 12 domains

**Agent Ecosystem**: See [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) for complete 192-agent catalog

**Context Requirement**: ALL agents MUST load context before starting and save context after completing

**New: Unified Orchestrator** - AI-powered task routing achieving 10× development efficiency through intelligent agent selection and workflow coordination

---

### 2.5. AIAD Standard Integration (PRODUCTION-READY)

**AIAD (AI-Assisted Development) is a vendor-neutral, polyglot standard for AI agent behaviors**

#### Overview

- **Standard**: Vendor-neutral manifest-driven architecture (Claude Code, Zed, Aide, etc.)
- **Status**: Production Ready (Foundation Complete - W7)
- **Components**: Agents, Commands, Pipelines, Policies, Adapters, Bootstrap
- **Benefits**: One manifest, many tools | Non-intrusive | Deterministic | Human & machine readable

#### Quick Start

```bash
# Index all AIAD entities
./.aiad/bin/aiad index

# Auto-loads on Claude Code startup
# Exports to .claude/aiad-index.json
```

#### Key Features

- **Manifest-Driven**: Single source of truth in `.aiad/manifest.toml`
- **Agent Specifications**: Machine-readable agent behaviors in `.agent.md` files
- **Command Definitions**: Slash commands with parameters in `.cmd.md` files
- **Multi-Step Pipelines**: Complex workflows in `.pipe.md` files
- **Adapter System**: Non-intrusive integration with host tools
- **Bootstrap Protocol**: Automatic startup sequence with preflight checks

#### Implementation Status

**Phase W7 Complete** (Bidirectional Bridge):
- ✅ W1: Spec & Schemas (4 JSON schemas, 3 reference manifests)
- ✅ W2: Skeleton & Samples (full directory structure, samples)
- ✅ W3: Indexer (~900 LOC, CLI interface, deterministic builds)
- ✅ W4: Loader & Runtime (~1,110 LOC, ETS caching, validation)
- ✅ W5: Bootstrap Integration (~1,200 LOC, 5-12ms startup)
- ✅ W6: Adapter Exports (~550 LOC, Claude/Zed/Aide/Generic)
- ✅ W7: Bidirectional Bridge (~1,560 LOC, 75 agents merged)

**Next Phases**:
- ⏳ W8: Doctor command (health checks)
- ⏳ W9: Bidirectional sync (write-back support)

#### Documentation

- **[AIAD README](.aiad/README.md)** - Overview and quick start
- **[AIAD Specification](.aiad/SPEC.md)** - Complete technical specification
- **[AIAD Quickstart](.aiad/QUICKSTART.md)** - 5-minute setup guide
- **[Indexer Architecture](.aiad/docs/INDEXER_ARCHITECTURE.md)** - Indexer design
- **[Indexer Usage](.aiad/docs/INDEXER-USAGE.md)** - Usage guide
- **[Bridge Specification](.aiad/bridge/BRIDGE-SPEC.md)** - Bidirectional bridge design

**Enforcement**: AIAD indexing is MANDATORY and runs on every Claude Code startup

---

### 2.6. MCP Auto-Loading & Integration (PRODUCTION-READY)

**Claude Code AUTOMATICALLY connects to 14+ MCP servers on startup**

#### Overview

Production-grade MCP ecosystem with complete implementations:
- **Prismatic MCP Blackboard** - ETS-based shared memory (>10,000 ops/sec, <1ms latency)
- **13 Blackboard Tools** - Complete CRUD, query, batch operations with JSON Schema validation
- **14 Claude Client Tools** - Real platform intelligence (compilation, testing, metrics)
- **Auto-loading MCP servers** - Loads from `.claude/mcp-servers.json` on startup
- **Health monitoring** - 30-second checks with auto-recovery
- **Bidirectional integration** - Claude ↔ Prismatic coordination
- **Zed Extension** - Native Zed editor extension for MCP integration

#### Quick Start

```bash
# Setup MCP servers (one-time)
./scripts/setup-mcp-servers.sh

# Edit .env.mcp to add API keys
vim .env.mcp

# Start server (MCP servers auto-load)
mix phx.server

# Verify status
mix mcp.status
```

#### Pre-Configured MCP Servers

**Auto-Loaded on Startup**:
1. **prismatic-mcp** (Priority 1) - Internal coordination, 27 production tools
2. **context7** (Priority 2) - Up-to-date library documentation
3. **filesystem** (Priority 3) - Enhanced file operations
4. **github** (Priority 4) - Repository management, PRs, issues
5. **postgres** (Priority 5) - Natural language database queries
6. **memory** (Priority 10) - Persistent knowledge base

**Optional Servers**: slack, linear, sentry, puppeteer, brave-search, google-drive

#### CLI Tools

```bash
# Show MCP server status
mix mcp.status
mix mcp.status --detailed
mix mcp.status --json

# Load/reload servers
mix mcp.load                # Load all enabled servers
mix mcp.load context7       # Load specific server
mix mcp.load --force        # Force reload

# Manage configuration
mix mcp.config              # Show config
mix mcp.config --validate   # Validate config
mix mcp.config --enable slack          # Enable server
mix mcp.config --disable linear        # Disable server
```

#### Documentation

- **[MCP Integration Guide](.claude/docs/MCP-INTEGRATION.md)** - Complete integration guide
- **[MCP Usage Guide](.claude/mcp/MCP-USAGE-GUIDE.md)** - Multi-instance coordination
- **[MCP Setup](.claude/docs/MCP-SETUP.md)** - Detailed setup instructions
- **[Zed Extension Guide](.zed/extensions/prismatic-mcp/README.md)** - Zed editor integration

**Enforcement**: MCP auto-loading is MANDATORY and runs on every `mix phx.server` startup

**Production Status**: ALL MCP components are production-ready as of November 9, 2025

#### Zed Editor Integration

**NEW: Native Zed Extension for Prismatic MCP**

The platform now includes a complete Zed extension that makes Prismatic MCP automatically discoverable in Zed's extensions marketplace:

```bash
# Install the Zed extension
cd .zed/extensions/prismatic-mcp
./install.sh

# Or install as dev extension in Zed
# Cmd+Shift+P -> "zed: install dev extension" -> select .zed/extensions/prismatic-mcp/
```

**Features**:
- **Automatic Discovery**: Appears in Zed's extensions list
- **Agent Panel Integration**: Full integration with Zed's AI agent system
- **Real-time Coordination**: Multi-instance development coordination
- **Platform Tools**: Access to all Prismatic diagnostic and development tools

**Architecture**: `Zed Agent <-> Rust Extension <-> Node.js Proxy <-> Prismatic MCP Server`

**Usage**: Open Agent Panel (`Cmd+Shift+A`) and ask for code analysis, testing, quality checks, or platform coordination.

---

### 2.7. TODO Elimination Requirement (ADAPTIVE SCALING - ARCHER SUPREME Edition)

**EVERY agent operation and Claude Code session MUST eliminate TODOs based on ADAPTIVE SCALING**

#### Overview

**Historical Progress**:
- **2025-11-09**: 354 files with TODOs (baseline)
- **2025-11-13**: 13 TODOs remaining (8 files) - **96.6% reduction in 4 days!** 🎉

**Current State**: **13 TODOs total** (1 real, 12 documentation examples)
**Target State**: **0 TODOs** (COMPLETE ELIMINATION)
**Reduction Rate**: **ADAPTIVE SCALING** based on remaining count

#### Adaptive Scaling Rules (v2.0 - ARCHER SUPREME)

- **>200 TODOs**: Eliminate minimum **15 TODOs** per session (aggressive cleanup)
- **100-200 TODOs**: Eliminate minimum **10 TODOs** per session (accelerated cleanup)
- **50-100 TODOs**: Eliminate minimum **5 TODOs** per session (standard cleanup)
- **10-50 TODOs**: Eliminate minimum **3 TODOs** per session (targeted cleanup)
- **<10 TODOs**: Eliminate **ALL remaining** TODOs (final push)

**Current Requirement**: **Eliminate ALL 13 remaining TODOs** (final push phase)

**This is a NON-NEGOTIABLE requirement enforced at the platform level.**

#### Enforcement Rules

**BEFORE marking ANY task as complete**:

1. ✅ **Scan** codebase for TODOs
2. ✅ **Select** ≥ 5 TODOs for elimination
3. ✅ **Implement** solutions for all selected TODOs
4. ✅ **Remove** TODO comments from code
5. ✅ **Verify** all quality gates pass
6. ✅ **Document** in `.claude/todo-eliminations/YYYY-MM-DD-{agent}-eliminations.md`
7. ✅ **Confirm** elimination count (must be ≥ 5)

**If ANY checkbox is unchecked → Task is INCOMPLETE**

#### Quick Workflow

```bash
# 1. Find TODOs
find . -name "*.ex" -o -name "*.exs" | xargs grep -n "# TODO" > todos-current.txt

# 2. Select 5+ TODOs from the list
# 3. Implement solutions and remove TODO comments
# 4. Run quality gates
# 5. Create elimination report

# Verification
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix test
```

#### Documentation

- **[TODO Elimination Protocol](.claude/protocols/TODO-ELIMINATION-PROTOCOL.md)** - Complete protocol
- **[Elimination Reports](.claude/todo-eliminations/)** - Historical elimination reports
- **[Template](.claude/todo-eliminations/templates/elimination-report-template.md)** - Report template

**Enforcement**: ABSOLUTE - P0 Priority - 100% Required - No Exceptions

---

### 3. TailwindCSS-First (STRICTLY ENFORCED)

**✅ REQUIRED**: TailwindCSS utilities + Flowbite components only
**❌ FORBIDDEN**: Inline styles, custom CSS, non-Flowbite components

```html
<!-- ✅ CORRECT -->
<div class="flex items-center p-4 bg-gray-50 dark:bg-gray-800 rounded-lg shadow-sm">
  <button class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 rounded-lg px-5 py-2.5">Submit</button>
</div>
```

**Resources**:
- [TailwindCSS Documentation](https://tailwindcss.com/docs)
- [Flowbite Components](https://flowbite.com/docs/getting-started/introduction/)
- **[Flowbite Fragments](.claude/fragments/flowbite-components.md)** - Reusable patterns

---

### 4. Zero-Warning + Credo + Static Analysis Policy (STRICTLY ENFORCED)

**ALL code MUST compile with ZERO warnings, pass Credo strict mode, and pass static analysis gates**

#### Compilation Requirements

```bash
# MANDATORY: All code must pass these commands
mix compile --warnings-as-errors --force  # Must succeed with NO warnings
mix credo --strict                         # Must pass ALL Credo checks
mix quality.gates                          # Must pass static analysis
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
```

#### Critical Static Analysis Violations (AUTO-FAIL)

**Memory Safety Violations**:
- ❌ `String.to_atom/1` outside whitelisted locations (memory leak)
- ✅ Use `String.to_existing_atom/1` with explicit whitelist

**Timing & Latency Violations**:
- ❌ `Process.sleep/1` in `lib/` directories (blocks processes)
- ✅ Use `Process.send_after/3`, exponential backoff, or proper schedulers

**Guard Function Violations**:
- ❌ Function calls in guard clauses (except whitelisted BIFs)
- ✅ Extract complex logic to function body

**TODO Management Violations**:
- ❌ TODO comments without ticket references
- ✅ Format: `# TODO(TICKET-123): Description [priority:high]`

#### Mandatory Verification Workflow

**After EVERY code change, BEFORE marking ANY task as complete**:

```bash
# All-in-one verification (exits on first failure)
mix clean && \
  mix deps.get && \
  mix compile --warnings-as-errors --force && \
  MIX_ENV=test mix compile --warnings-as-errors && \
  MIX_ENV=prod mix compile --warnings-as-errors && \
  mix credo --strict && \
  mix quality.gates && \
  mix test && \
  echo "✅ ALL QUALITY GATES PASSED"
```

**Non-Negotiable Rules**:
1. **ZERO warnings** in any compilation mode (dev/test/prod)
2. **ALL tests pass** - no failures, no pending tests
3. **Zero Credo violations** in strict mode
4. **All quality gates pass** - no static analysis violations
5. **Server must start** successfully without runtime errors
6. **NO EXCEPTIONS**

**See**: [Quality Gates](#code-quality-gates) section below for complete details

---

### 5. Navigation Protection

**Navigation MUST remain functional at ALL times**

- File: `apps/prismatic_web/lib/prismatic_web/components/navigation.ex`
- **NEVER** remove `phx-click` from dropdowns
- **NEVER** duplicate navigation between layouts
- **ALWAYS** test after changes: `mix phx.server` → test all dropdowns

---

### 6. Testing Rule (MANDATORY AFTER EVERY STEP)

**After EVERY code change, run the complete verification workflow from Section 4**

**Quick Verification**: See Section 4 "Mandatory Verification Workflow"

**Enforcement**: Pre-commit hook blocks commits if any check fails. CI/CD pipeline blocks merges if violations detected.

---

### 7. TODO Tracking

**After EACH step**: Create timestamped file in `.claude/todos/YYYY/MM/DD/`

- Each TODO ≤30 minutes with exact file/function names
- Mark completed → Refine remaining → Show progress → Continue automatically
- **See**: [.claude/todos/README.md](.claude/todos/README.md) for specs

---

### 8. Reporting Protocol

**After each step**: Generate report in `.claude/reports/` + update context tracking

---

## Code Quality Gates

**AUTOMATED STATIC ANALYSIS ENFORCEMENT (CI/CD INTEGRATED)**

### Overview

The platform enforces strict code quality through automated static analysis gates. Based on comprehensive scan: **8,089 Elixir files, ~940K LOC, 354 TODOs, 313 sleep calls, 413 String.to_atom, 187 guard violations**.

### Quality Gate Enforcement Levels

**Level 1: Pre-Commit Hooks (Local)** - Automatically checks before EVERY commit
**Level 2: CI Pipeline (Remote)** - Runs on EVERY push
**Level 3: Merge Request Gates (Blocking)** - Cannot merge unless all gates pass

### Static Analysis Mix Tasks

```bash
# Primary command - runs ALL quality checks
mix quality.gates

# Individual analysis commands
mix quality.memory_safety           # String.to_atom violations
mix quality.timing_patterns         # Process.sleep in lib/
mix quality.guard_functions         # Function calls in guards
mix quality.todo_triage            # TODO format validation
mix quality.regression_prevention   # Historical bad patterns (REVOLUTIONARY)
mix quality.reconnaissance         # Code smells and antipatterns (REVOLUTIONARY)
mix quality.tech_debt              # Technical debt analysis (STRATEGIC)
```

### Pre-Commit Hook Installation

```bash
# Automated setup
./scripts/setup-quality-gates.sh

# Manual setup
cp .githooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
```

### Quality Metrics Monitoring

**Real-time Dashboard**: `http://localhost:4000/admin/quality-metrics`

**Tracked Metrics**:
- Memory safety violations trend
- Timing pattern violations over time
- Guard function complexity score
- TODO count and age distribution
- Quality gate pass/fail rate
- Platform-wide quality score (current: 0/100 → target: 100/100)

**See**: [Quality Gates Documentation](.claude/docs/QUALITY_GATES.md) for complete details

---

## 🏗️ Architecture

**Philosophy**: [Streamlined Architecture](https://korczis.medium.com/the-benefits-of-streamlined-architecture-why-its-crucial-for-long-term-growth-46f127b10301) - future-proofing, reduced coupling, scalability

### Stack

- **Backend**: Elixir 1.19+, Phoenix (umbrella), Rust-inspired traits, GenStage/Flow/Broadway
- **Frontend**: LiveView, Flowbite/TailwindCSS, Chart.js, Heroicons
- **Monitoring**: Phoenix Telemetry, real-time dashboards, health checks
- **Storage**: PostgreSQL, ETS, Redis, Meilisearch, KuzuDB (graph)

### Structure

```
apps/
├── prismatic_storage_core/      # Traits, protocols, behaviors
├── prismatic/                   # Main API, coordination
├── prismatic_web/               # LiveView dashboards, navigation
├── prismatic_agents/            # 192 agents runtime
├── prismatic_storage_ets/       # In-memory adapter
├── prismatic_storage_ecto/      # PostgreSQL adapter
├── prismatic_storage_meilisearch/ # Full-text search
└── prismatic_storage_kuzudb/    # Graph database
```

**See**: [Architecture Documentation](docs/architecture/) for complete system design

---

## 🚀 Core Features

### Unified API

```elixir
PrismaticStorage.put(:cache, "user:123", data)
PrismaticStorage.put(:database, "user:123", data)
```

### Seamless Migration

```elixir
PrismaticStorage.migrate(:old, :new, {:all}, batch_size: 5000)
```

### Streaming

```elixir
PrismaticStorage.stream(:db, {:users, active: true})
|> Flow.from_enumerable(stages: 4)
|> Flow.into(PrismaticStorage.stream_sink(:search))
```

**See**: App-specific CLAUDE.md files for detailed feature documentation

---

## 🎯 Intelligent Commands

### Development Commands (DX)

- **`/orchestrate`** - **REVOLUTIONARY**: AI-powered task routing (10× efficiency)
- `/brainstorm`, `/code`, `/explain`, `/quickstart`, `/fix`, `/doc`, `/test`
- `/refactor`, `/ui-enhance`, `/security-audit`, `/perf-profile`, `/optimize`
- `/validate`, `/reconnaissance`, `/tech-debt`, `/jtac`

### Evolution & Rapid Deployment

- **`/evolve`** - **REVOLUTIONARY**: Living AIAD ecosystem evolution
- **`/svihadlo`** - Ultra-fast visible feature implementation (5-15 min)

### Intelligence Operations (OSINT)

- `/investigate`, `/email-osint`, `/google-hacking`, `/osint-engines`
- `/ghost-recon`, `/delta-force`, `/navy-seal`, `/green-beret`
- `/falcon-strike`, `/siege-master`, `/web-crawler`

### Architecture & Integration

- `/analyze`, `/architect`, `/migrate`, `/integrate`, `/focus`, `/review`

### Crisis Management

- **`/emergency`** - Crisis response for critical system issues
- **`/archer-supreme`** - Ultimate authority for impossible missions

### Operations

- `/agents`, `/commit`, `/connect`, `/livebook`, `/operation-order`
- `/health`, `/deploy`, `/deploy-production`, `/deploy-meilisearch`

### Documentation & Hygiene

- `/chronic`, `/find-lowfruit`, `/scan-mycelium`, `/propagate-pattern`

**See**: [COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md) for complete command catalog

---

## 💻 Development Workflow

### Multi-Instance (50-75% time savings)

```bash
# Launch tmux instances
./scripts/dev/launch-multi-claude.sh

# Check status
./scripts/dev/mcp-coordinator-helper.sh health
```

**See**: [SELF_DEVELOPMENT_WORKFLOW.md](.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md) for complete guide

### Standard Workflow

```bash
# Test individual apps
cd apps/prismatic_storage_core && mix test
cd apps/prismatic_storage_ets && mix test
cd apps/prismatic_storage && mix test  # Integration
```

### Hot Code Swapping (Zero-Downtime)

```bash
# Production-ready zero-downtime deployments
mix upgrade.plan     # Intelligent planning
mix upgrade.execute  # Safe execution
mix upgrade.status   # Health gates
mix upgrade.rollback # Automatic rollback
```

**See**: [HOT_SWAP_DEMO.md](apps/prismatic/HOT_SWAP_DEMO.md) for complete guide

---

## 🚀 Production Infrastructure

### CI/CD

- **Platform**: GitLab CI/CD (NOT GitHub)
- **Deployment**: Fly.io (global edge)
- **Stack**: GitLab Container Registry, PostgreSQL/Redis/Meilisearch on Fly.io

### Deployment

```bash
# Staging (auto-deploy from develop)
fly deploy --config fly.staging.toml

# Production (manual from main)
fly deploy --config fly.production.toml
```

**Environments**:
- Staging: https://prismatic-staging.fly.dev
- Production: https://prismatic.fly.dev

**See**: [Deployment Guide](docs/guides/deployment/) for complete instructions

---

## 📖 Documentation

### Primary Documentation

| Document | Description |
|----------|-------------|
| **[KNOWLEDGE_INDEX.md](.claude/KNOWLEDGE_INDEX.md)** | 1,733+ document cross-reference index |
| **[AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md)** | 192 agents catalog |
| **[COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md)** | 52+ slash commands |
| **[AIAD README](.aiad/README.md)** | AIAD standard overview |
| **[AIAD Specification](.aiad/SPEC.md)** | Complete AIAD technical specification |

### App-Specific Documentation

| App | Documentation |
|-----|---------------|
| **prismatic_storage_core** | [apps/prismatic_storage_core/CLAUDE.md](apps/prismatic_storage_core/CLAUDE.md) |
| **prismatic** | [apps/prismatic/CLAUDE.md](apps/prismatic/CLAUDE.md) |
| **prismatic_web** | [apps/prismatic_web/CLAUDE.md](apps/prismatic_web/CLAUDE.md) |
| **prismatic_agents** | [apps/prismatic_agents/CLAUDE.md](apps/prismatic_agents/CLAUDE.md) |
| **prismatic_storage_ets** | [apps/prismatic_storage_ets/CLAUDE.md](apps/prismatic_storage_ets/CLAUDE.md) |
| **prismatic_storage_ecto** | [apps/prismatic_storage_ecto/CLAUDE.md](apps/prismatic_storage_ecto/CLAUDE.md) |

### Context Documentation

| Category | Location |
|----------|----------|
| **Session Context** | `.claude/session-context/` |
| **Architecture** | `docs/architecture/` |
| **Workflows** | `.claude/workflows/` |
| **Protocols** | `.claude/protocols/` |
| **Reports** | `.claude/reports/` |
| **TODOs** | `.claude/todos/` |
| **Zed Extensions** | `.zed/extensions/` |

### Latest Platform State

**See**: [LATEST_SESSION.md](.claude/session-context/LATEST_SESSION.md) for current platform state

**Current State** (as of 2025-11-09):
- **Quality Score**: 0/100 (Critical - typespec enforcement)
- **Total Violations**: 10,031 across 9 categories
- **Compilation**: ✅ Zero warnings (all environments)
- **Tests**: ✅ All passing
- **Target**: 100/100 quality score in 3 weeks

---

## 🔗 Storage Adapters

- **ETS**: In-memory, high-performance caching
- **Ecto**: PostgreSQL, ACID transactions
- **Meilisearch**: Full-text search, typo tolerance
- **KuzuDB**: Graph traversal, network analysis

**Planned**: Redis, S3, Neo4j, Elasticsearch, ClickHouse, ScyllaDB

**See**: App-specific CLAUDE.md files for adapter details

---

## 🧪 Testing

### Contract Testing

All adapters pass behavioral tests:

```elixir
use PrismaticStorage.AdapterContractTest, adapter_module: MyAdapter
```

### Property Testing

Generate random test cases with PropCheck

### Performance Testing

Built-in benchmarks for throughput/latency

**See**: [Testing Documentation](.aiad/docs/TESTING.md) for complete guide

---

## 🤝 Contributing

### Add Your Agent (AIAD)

1. Create `.agent.md` file in `.aiad/agents/`
2. Include machine-readable `agent-spec` block
3. Document usage and examples
4. Run indexer: `./.aiad/bin/aiad index`

### Add Your Command

1. Create `.cmd.md` file in `.aiad/commands/`
2. Include `command-spec` block
3. Reference an agent
4. Test with AI assistant

**See**: [AIAD Documentation](.aiad/README.md) for complete contribution guide

---

## 📊 Platform Statistics (Current State)

**As of**: 2025-11-09

### Codebase Metrics
- **Total Files**: 8,089 Elixir files (.ex, .exs)
- **Total LOC**: ~940,704 lines of code
- **Apps**: 24 umbrella applications
- **Agents**: 192 (1 L0 Meta + 191 operational)
- **Commands**: 52+ slash commands
- **Documentation**: 1,733+ markdown files

### Quality Metrics
- **Quality Score**: 0/100 (Critical - down from 98/100)
- **Compilation**: ✅ 0 warnings (dev/test/prod)
- **Tests**: ✅ All passing
- **Dialyzer**: ✅ 0 errors
- **Credo**: 3 violations (target: 0)

### Violation Breakdown
- **Typespec Coverage**: 8,761 violations (CRITICAL)
- **Memory Safety**: 413 violations (String.to_atom)
- **TODO Management**: 354 violations
- **Timing Patterns**: 313 violations (Process.sleep)
- **Guard Functions**: 187 violations

### Target State (3 Weeks)
- **Quality Score**: 100/100
- **All Violations**: 0
- **Typespec Coverage**: 100%
- **Production**: READY FOR DEPLOYMENT

**See**: [LATEST_SESSION.md](.claude/session-context/LATEST_SESSION.md) for real-time state

---

## 📜 License

Individual implementations may have their own licenses.

---

## 🔗 Quick Links

- **Documentation**: [Knowledge Index](.claude/KNOWLEDGE_INDEX.md)
- **Agents**: [Agent Registry](.claude/AGENT_REGISTRY.md)
- **Commands**: [Command Registry](.claude/COMMAND_REGISTRY.md)
- **AIAD**: [AIAD Standard](.aiad/README.md)
- **Latest Session**: [Latest Session](.claude/session-context/LATEST_SESSION.md)
- **Workflows**: [Workflows Directory](.claude/workflows/)
- **Architecture**: [Architecture Docs](docs/architecture/)

---

**Built with precision. Designed for excellence. Ready for the future.** 🚀

*Maintained by Claude (Anthropic's AI) - Architectural vision for Prismatic Platform*
*Last Updated: 2025-11-11*
*Version: 3.0.0*
