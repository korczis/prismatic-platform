# AGENTS.md
This file provides guidance to Verdent when working with code in this repository.

## Table of Contents
1. [Commonly Used Commands](#commands)
2. [High-Level Architecture & Structure](#architecture)
3. [Key Rules & Constraints](#key-rules--constraints)
4. [Development Hints](#development-hints)

## Commands

### Quick Start
```bash
just setup              # Complete environment setup (deps, services, database, MCP)
just serve             # Start development server on port 4000
just serve-iex         # Start dev server with IEx console
just test              # Run full test suite with coverage
```

### Code Quality & Linting
```bash
just quality           # Run unified quality gates (compile + Credo + coverage)
just lint              # Run all linters (Credo + Dialyzer)
just format            # Format code (Elixir + Markdown)
just fix               # Automated issue resolution
mix credo --strict     # Credo linter (strict mode required)
mix dialyzer           # Dialyzer static type analysis
```

### Testing
```bash
just t all             # Run complete test suite (unit + integration + coverage)
just t unit            # Run unit tests only
just t integration     # Run integration tests
just t fast            # Run fast tests (exclude slow ones)
mix test.watch         # Auto-run tests on file changes
```

### Pre-Commit & Quality Enforcement
```bash
just archer            # ARCHER SUPREME full quality enforcement
just pre-commit        # Full pre-commit check (hooks-run pre-commit)
mix quality.gates      # All-in-one quality gate validation
```

### Building & Compilation
```bash
just compile           # Smart compilation (env: dev|test|prod)
just clean             # Deep cleanup (_build, deps, artifacts)
mix deps.get           # Fetch dependencies
mix compile --warnings-as-errors --force  # Strict compilation
```

### Database Operations
```bash
mix ecto.create        # Create test/dev database
mix ecto.migrate       # Run database migrations
mix ecto.reset         # Reset database and re-run migrations
mix ecto.rollback      # Rollback last migration
```

### Deployment
```bash
just deploy staging    # Deploy to staging environment
just deploy production # Deploy to production (with confirmation)
mix production.deploy  # Execute production deployment
mix production.health  # Check production system health
```

### Run Single Test
```bash
mix test path/to/test_file.exs                  # Run specific test file
mix test path/to/test_file.exs:42               # Run specific test at line 42
mix test --only unit                            # Run tests tagged @tag :unit
mix test --failed                               # Re-run only failed tests
```

### Other Essential Commands
```bash
mix phx.server         # Start Phoenix server (same as just serve)
mix docs               # Generate documentation
just analyze           # Code analysis (complexity, dependencies)
just coverage          # Test coverage analysis
just debt-status       # Quality Debt Points (QDP) status
just doctor            # Comprehensive health diagnostics
```

## Architecture

Prismatic Platform is an **Elixir umbrella application** (44 apps, ~1.46M LOC, 6,159 files) implementing event-sourced orchestration with multi-backend storage abstraction and 233 AI agents.

### Major Subsystems

#### 1. Storage Core & Adapters (`prismatic_storage_*`)
Unified multi-backend data persistence with trait-based abstraction enabling seamless migrations.

**Adapters**:
- **ETS**: In-memory caching (GenServer-backed, >10K ops/sec)
- **Ecto/PostgreSQL**: ACID transactional storage
- **Meilisearch**: Full-text search with typo tolerance
- **KuzuDB**: Graph database for network analysis
- **Redis**: Distributed caching (planned)

**API**: `PrismaticStorage.put/3`, `.get/2`, `.stream/2` work across all backends.

#### 2. Orchestrator & Event Engine (`prismatic_ir_pvm`)
Event-sourced workflow execution platform with replay capability and two engines:
- **IR.Engine**: 7-stage pipeline (load → validate → compile → optimize → execute → snapshot → emit)
- **PVM**: Process Virtual Machine for instruction-based execution

**Features**: Session management, DAG-based job scheduling, PUEL event streaming, automatic retry with circuit breakers.

**Entry Point**: `Prismatic.Orchestrator.dispatch/1` (single unified API).

#### 3. Agent Runtime (`prismatic_agents`, `prismatic_mcp`)
233 specialized agents (203 AIAD-standard + 30 Claude-native) with MCP server coordination.

**Structure**:
- Supreme coordinators (ARCHER SUPREME, Strategic Command, etc.)
- 185 specialist agents (OSINT, Storage, Testing, Security, etc.)
- 14+ MCP servers (Blackboard, GitHub, Postgres, Context7, etc.)

**Formal Verification**:
- `lean-specialist`: A specialist agent for writing and verifying Lean 4 code.

**Entry Point**: Agent registry auto-loading, `Agent.execute/2`.

#### 4. Web Interface & Real-Time UI (`prismatic_web`)
Phoenix LiveView dashboards with TailwindCSS/Flowbite components.

**Features**: Real-time monitoring, orchestrator health, agent status, performance metrics, Chart.js visualizations, Phoenix PubSub broadcasts.

**Entry Point**: `mix phx.server` → http://localhost:4000

#### 5. LLM & Reasoning Layer (`prismatic_kernel`, `prismatic_claude`)
Unified interface to multiple LLM providers (OpenAI, Claude, DeepSeek) with session context management and cost tracking.

**Features**: Provider abstraction, conversation history, cost optimization, prompt templates, Claude MCP coordination.

**Entry Point**: `Prismatic.Claude.SessionContext.query_engine/2`.

##### Gemini Agent Integration
The Prismatic Platform also integrates with Google's Gemini models, providing an alternative reasoning engine with a focus on Python-centric tasks.

- **Role**: Specialist in Python scripting, data analysis, and providing alternative solutions.
- **Integration**: Fully integrated into the **Universal Workflow Definition System (UWDS)**, allowing for seamless session handoffs between Claude and Gemini.
- **Activation**: Activated via a handoff from the Claude agent. For detailed instructions, see `.aiad/providers/gemini/HANDOFF_INSTRUCTIONS.md`.

This dual-agent approach allows the platform to leverage the strengths of different models for different tasks, enhancing overall problem-solving capabilities.

#### 6. OSINT Intelligence Platforms (`prismatic_osint_*`)
Specialized intelligence gathering across 5 domains: social media, Czech legal, EU institutions, business/financial, sources aggregation.

#### 7. Validation & Quality Gates (`prismatic_credo`, `prismatic_detection_engine`)
Automated static analysis enforcing production-grade standards (98/100 quality score).

**Gates**: 17 automated checks (memory safety, timing patterns, compilation, Credo, Dialyzer, TODO format, test coverage).

**Entry Point**: `mix quality.gates` (all-in-one verification).

#### 8. Blackboard Knowledge Management (`prismatic_blackboard`)
Shared memory system enabling inter-agent coordination via ETS-backed storage (10K+ ops/sec, <1ms latency).

**Features**: Frame-based knowledge, PubSub notifications, 13 CRUD tools, MCP integration.

### Key Data Flows

```
User Request
    ↓
[Web LiveView / API]
    ↓
[Orchestrator.dispatch/1] → [Event Writer]
    ↓
[Session/Job Management]
    ↓
[Execution Pipeline: IR.Engine or PVM]
    ↓
[Artifact Generation] → [Storage Adapters]
    ↓
[Event Stream (PUEL)] → [Blackboard Updates]
    ↓
[Phoenix PubSub Broadcast]
    ↓
[LiveView Real-time Update]
```

### External Dependencies

| Service | Purpose | Environment |
|---------|---------|-------------|
| PostgreSQL | Primary database | Fly.io |
| Meilisearch | Full-text search | Fly.io |
| KuzuDB | Graph analysis | Fly.io |
| Redis | Caching/pub-sub | Planned |
| OpenAI API | GPT-4 inference | Production |
| Anthropic API | Claude models | Production |
| Fly.io | Container deployment | Production |
| GitLab CI/CD | Pipeline automation | Production |
| GitLab Issues | Bidirectional issue sync | Production |

### Development Entry Points

**Quick Wins (15-30 min)**:
- New agent: Create `.agent.md` in `.aiad/agents/`, run `./.aiad/bin/aiad index`
- New command: Create `.cmd.md` in `.aiad/commands/`
- Storage adapter: Implement traits in `prismatic_storage_*/` following core pattern

**Medium Tasks (1-3 hours)**:
- LiveView dashboard: Create in `apps/prismatic_web/lib/prismatic_web/live/`
- Workflow automation: Define in `.claude/workflows/`
- LLM provider: Add adapter in `prismatic_kernel/llm/clients/`

### Subsystem Relationship Diagram

```mermaid
graph TB
    Web[prismatic_web<br/>LiveView UI]
    Orch[prismatic_ir_pvm<br/>Orchestrator]
    Agents[prismatic_agents<br/>233 AI Agents]
    Storage[prismatic_storage_*<br/>Multi-Backend]
    LLM[prismatic_kernel<br/>LLM Interface]
    BB[prismatic_blackboard<br/>Knowledge Store]
    OSINT[prismatic_osint_*<br/>Intelligence]
    QG[Quality Gates<br/>17 Checks]
    
    Web -->|dispatch| Orch
    Orch -->|execute| Agents
    Orch -->|persist| Storage
    Agents -->|query| LLM
    Agents -->|coordinate| BB
    Agents -->|gather| OSINT
    Storage -->|stream| Orch
    BB -->|notify| Web
    QG -->|validate| Web
    QG -->|validate| Agents
    QG -->|validate| Storage
    
    Storage -.->|ETS| Cache[(In-Memory)]
    Storage -.->|Ecto| PG[(PostgreSQL)]
    Storage -.->|Client| MS[(Meilisearch)]
    Storage -.->|Client| KB[(KuzuDB)]
```

## Key Rules & Constraints

### MANDATORY REQUIREMENTS (P0 - ABSOLUTE)

#### 1. Automatic Context Protocol (ENFORCED ON EVERY SESSION)
Every Verdent session MUST:
- **Load** latest context from `.claude/session-context/` on first user message
- **Display** 200-300 word debrief (previous achievements, platform state, deliverables, next steps)
- **Save** context to `.claude/session-context/YYYY-MM-DD-{description}-session.md` at session end
- **Include** mandatory sections: objectives, actions, files modified, deliverables, decisions, next steps, restoration instructions

**Priority**: P0 (Absolute - No Exceptions)

#### 2. Quality Debt Elimination (ABSOLUTE ENFORCEMENT v5.0)
Every session MUST eliminate quality debt based on total QDP (Quality Debt Points):

**MASSIVE ACHIEVEMENT**: **749 QDP eliminated** in single session (1,498% of quota)! 🚀

**Current State**:
- **8/13 PERFECT QUALITY DOMAINS** achieved (61.5% perfection rate)
- ✅ **0 QDP domains**: Credo, @impl Coverage, TODO Management, Performance, DateTime Precision, Guard Functions, Regression Prevention, Typespec Coverage
- **Remaining**: 1,946 QDP across 5 domains

**ABSOLUTE ENFORCEMENT v5.0**: Pre-commit hooks BLOCK commits unless QDP quota met:
```bash
# Setup ABSOLUTE ENFORCEMENT (one-time)
./scripts/setup-qdp-enforcement.sh
```

**Scoring**:
- TODO without ticket: 2 QDP
- TODO with ticket: 1 QDP
- Credo Warning: 2 QDP
- Credo Refactoring: 1.5 QDP
- Credo Readability: 1 QDP

**Scaling Rules** (based on remaining QDP):
- \>1000 QDP: **50 QDP/session** (CRISIS) ← **Current requirement**
- 500-1000 QDP: 30 QDP/session (Emergency)
- 300-500 QDP: 20 QDP/session (Aggressive)
- 150-300 QDP: 15 QDP/session (Accelerated)
- <150 QDP: 10 QDP/session (Standard)

**Non-negotiable**: Pre-commit hooks BLOCK commits if QDP quota not met.

#### 3. Testing Standards (ARCHER SUPREME MANDATE)
- **100% test coverage REQUIRED** for all changes
- Bug fixes MUST have regression test suites
- Features MUST have complete test suites
- All tests must pass before marking task complete

#### 4. TailwindCSS-First (STRICTLY ENFORCED)
- **REQUIRED**: TailwindCSS utilities + Flowbite components ONLY
- **FORBIDDEN**: Inline styles, custom CSS files, non-Flowbite components
- Example: `class="flex items-center p-4 bg-gray-50 dark:bg-gray-800 rounded-lg"`

#### 5. Zero-Warning Compilation (STRICTLY ENFORCED)
ALL code MUST compile with ZERO warnings in all environments:

```bash
# MANDATORY verification before ANY commit
mix compile --warnings-as-errors --force  # Dev
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
mix credo --strict                        # Zero violations
mix quality.gates                         # All gates pass
mix test --cover                          # 100% passing + coverage
```

**Non-Negotiable Rules**:
1. ZERO warnings (dev/test/prod)
2. ALL tests pass
3. 100% test coverage for changes
4. Zero Credo violations
5. All 17 quality gates pass
6. Server starts successfully
7. NO EXCEPTIONS

#### 6. Git Trees for Maximum Efficiency (MANDATORY)

**ALL codebase exploration MUST use Git Trees for O(1) performance**

Using `git ls-tree` provides indexed lookups (~5ms for 10,000 files) vs filesystem traversal (~500ms+).

**REQUIRED Commands**:
```bash
# Mix task (DX-first, colors, JSON output)
mix git_trees              # Repository statistics (default)
mix git_trees list [path]  # List files in path
mix git_trees find <regex> # Find files by pattern
mix git_trees elixir       # Elixir files only (.ex/.exs)
mix git_trees count        # Count by extension
mix git_trees apps         # List umbrella applications
mix git_trees tree [path]  # Tree structure view
mix git_trees recent       # Recently modified files

# Options
--json                     # JSON output for automation
--quiet                    # Minimal output
--depth N                  # Tree display depth
--limit N                  # Result limit
```

**Bash Script** (shell integration):
```bash
./scripts/git-trees.sh stats
./scripts/git-trees.sh find "controller.*\.ex$"
./scripts/git-trees.sh elixir apps/prismatic_web/
```

**Why Git Trees**:
- **O(1) Indexed Lookup**: Git maintains indexed tree structures
- **100x Faster**: 5ms vs 500ms+ for 10,000 files
- **Memory Efficient**: No full directory tree in memory
- **Filtered**: Only tracked files, no .gitignore noise
- **Commit-Aware**: Query any branch or commit

**ENFORCEMENT**: Agents MUST use `mix git_trees` instead of recursive `ls`, `find`, or `Path.wildcard`.

### CRITICAL STATIC ANALYSIS VIOLATIONS (AUTO-FAIL)

#### Memory Safety (P0 - CRITICAL)
- **FORBIDDEN**: `String.to_atom/1` outside whitelisted locations (memory leak, security CWE-401/770)
- **REQUIRED**: Use `String.to_existing_atom/1` with explicit whitelist
- **Severity**: 8.1/10 critical

#### Timing & Latency (P0 - CRITICAL)
- **FORBIDDEN**: `Process.sleep/1` or `:timer.sleep/1` in `lib/` directories (blocks processes)
- **REQUIRED**: Use `Process.send_after/3`, exponential backoff, or proper schedulers

#### Guard Function (P0 - CRITICAL)
- **FORBIDDEN**: Function calls in guard clauses (except whitelisted BIFs like `is_map/1`)
- **REQUIRED**: Extract complex logic to function body
- Example violation: `when Decimal.compare(x, 0) > 0` causes compilation failure

#### TODO Management (P0 - CRITICAL)
- **FORBIDDEN**: TODO comments without ticket references
- **REQUIRED FORMAT**: `# TODO(TICKET-123): Description [priority:high]`
- **TODO LIMIT**: Max 50 TODOs across codebase

### Quality Gates (17 AUTOMATED CHECKS)

Run `mix quality.gates` to execute all gates:

1. **Memory Safety** (critical): String.to_atom scan
2. **Timing Patterns** (critical): Process.sleep scan
3. **TODO Triage** (fail): Format + count limits
4. **Compilation - Dev** (critical): Zero warnings
5. **Compilation - Test** (critical): Zero warnings
6. **Compilation - Prod** (critical): Zero warnings
7. **Credo: Readability** (fail): Full compliance
8. **Credo: Refactoring** (fail): Full compliance
9. **Credo: Warnings** (fail): ZERO TOLERANCE
10. **Credo: Consistency** (fail): Full compliance
11. **Credo: Design** (fail): Full compliance
12. **Credo: Custom P0** (critical): ZERO TOLERANCE
13. **Code Formatting** (fail): `mix format` compliance
14. **Dialyzer Analysis** (critical): Static type checking
15. **Typespec Coverage** (critical): 90%+ `@spec` annotations
16. **Test Suite** (fail): 100% passing
17. **IR Linting** (critical): JSON validation

**Quality Score Calculation**:
- Base: 100 points
- Critical violations: -20 each
- High violations: -10 each
- Medium violations: -5 each
- Low violations: -3 each
- Warnings: -2 each

**Targets**:
- Current: **98/100** (EXCEPTIONAL) with 2 warnings
- Goal: **100/100** (PERFECT) with 0 warnings

### Architecture Constraints

#### Navigation Protection
- File: `apps/prismatic_web/lib/prismatic_web/components/navigation.ex`
- **FORBIDDEN**: Removing `phx-click` from dropdowns or duplicating navigation
- **REQUIRED**: Test all dropdowns after changes

#### Storage Architecture
- **REQUIRED**: Use unified API (`PrismaticStorage.put/3`, `.get/2`)
- **FORBIDDEN**: Adapter-specific code in business logic
- **REQUIRED**: Trait-based design (Rust-inspired polymorphism)

#### Testing Categories (All Required)
- Unit: Fast, focused, domain logic
- Integration: Cross-adapter scenarios
- E2E: Real components and workflows
- Property: Generative testing (PropCheck)
- Contract: Adapter behavior compliance
- Performance: Benchmarks (Benchee)

### AIAD Standard Requirements

#### Mandatory Integration
- **REQUIRED**: Index AIAD entities with `./.aiad/bin/aiad index`
- **Format**: Machine-readable specs in `.aiad/agents/*.agent.md`
- **Components**: 233 agents, 70 commands, 37 pipelines
- **Auto-loads**: On Verdent startup
- **Exports**: `.claude/aiad-index.json`

### MCP Auto-Loading (MANDATORY)

14 MCP servers pre-configured and auto-loaded on startup:
- `prismatic-mcp` (27 tools, >10K ops/sec)
- `context7` (library documentation)
- `filesystem`, `github`, `postgres`, `memory`, etc.

**CLI**: `mix mcp.status`, `mix mcp.load`, `mix mcp.config`

### Production Deployment

#### Zero-Downtime Requirement
- **Technology**: OTP/BEAM hot code swapping
- **Uptime target**: 99.99%
- **Process**: `mix upgrade.plan` → `mix upgrade.execute` → `mix upgrade.rollback` (if needed)

#### CI/CD Platform
- **Git**: GitLab (primary) or GitHub (secondary)
- **Deployment**: Fly.io (global edge)
- **Environments**:
  - Staging: Auto-deploy from `develop` branch
  - Production: Manual from `main` branch

### Documentation Requirements

#### Session Context Specification
- **Location**: `.claude/session-context/YYYY-MM-DD-{description}-session.md`
- **Format**: Searchable markdown with timestamped sections
- **Content**: Objectives, actions, files modified, deliverables, decisions, next steps, restoration instructions

#### Knowledge Resources
- Agent registry: `.claude/AGENT_REGISTRY.md` (233 agents)
- Command registry: `.claude/COMMAND_REGISTRY.md` (70 commands)
- Knowledge index: `.claude/KNOWLEDGE_INDEX.md` (3,700+ documents)
- AIAD spec: `.aiad/SPEC.md` (complete technical specification)
- Latest session: `.claude/session-context/LATEST_SESSION.md`

## Development Hints

### Adding a New API Endpoint

1. **Define route** in `apps/prismatic_web/lib/prismatic_web/router.ex`:
   ```elixir
   scope "/api", PrismaticWeb do
     pipe_through :api
     post "/your-endpoint", YourController, :action
   end
   ```

2. **Create controller** in `apps/prismatic_web/lib/prismatic_web/controllers/`:
   ```elixir
   defmodule PrismaticWeb.YourController do
     use PrismaticWeb, :controller
     
     @spec action(Plug.Conn.t(), map()) :: Plug.Conn.t()
     def action(conn, params) do
       # Implementation with @spec annotation required
     end
   end
   ```

3. **Add tests** in `apps/prismatic_web/test/prismatic_web/controllers/`:
   ```elixir
   defmodule PrismaticWeb.YourControllerTest do
     use PrismaticWeb.ConnCase
     # Comprehensive test coverage required
   end
   ```

4. **Verify**:
   ```bash
   mix compile --warnings-as-errors
   mix test apps/prismatic_web/test/prismatic_web/controllers/your_controller_test.exs
   mix quality.gates
   ```

### Modifying CI/CD Pipeline

1. **GitHub Actions**: Edit `.github/workflows/ci.yml` or `.github/workflows/quality-gates.yml`
2. **GitLab CI/CD**: Edit `.gitlab-ci.yml` (primary pipeline)
3. **Required services**: Add to `services:` section (e.g., PostgreSQL 15)
4. **Environment variables**: Set in GitHub Secrets or GitLab CI/CD variables
5. **Test locally**: `just ci` or `mix ci.full`
6. **Verify**: Push to feature branch and monitor pipeline

### Extending Storage Subsystem

#### Adding New Adapter (e.g., Redis)

1. **Create new app**:
   ```bash
   cd apps
   mix new prismatic_storage_redis --sup
   ```

2. **Implement core traits** in `lib/prismatic_storage_redis/adapter.ex`:
   ```elixir
   defmodule PrismaticStorage.Redis.Adapter do
     @behaviour PrismaticStorageCore.AdapterBehaviour
     
     @impl true
     @spec put(key :: term(), value :: term(), opts :: keyword()) :: :ok | {:error, term()}
     def put(key, value, opts), do: # Implementation
     
     @impl true
     @spec get(key :: term(), opts :: keyword()) :: {:ok, term()} | {:error, :not_found}
     def get(key, opts), do: # Implementation
     
     # Implement all required callbacks
   end
   ```

3. **Add contract tests** in `test/prismatic_storage_redis/adapter_test.exs`:
   ```elixir
   defmodule PrismaticStorage.Redis.AdapterTest do
     use ExUnit.Case
     use PrismaticStorageCore.AdapterContractTest, 
       adapter_module: PrismaticStorage.Redis.Adapter
   end
   ```

4. **Register adapter** in `apps/prismatic/lib/prismatic/storage.ex`:
   ```elixir
   @adapters %{
     redis: PrismaticStorage.Redis.Adapter,
     # ... other adapters
   }
   ```

5. **Verify**:
   ```bash
   cd apps/prismatic_storage_redis
   mix test
   mix dialyzer
   mix credo --strict
   cd ../..
   mix quality.gates
   ```

### Adding New Agent

1. **Create agent spec** in `.aiad/agents/your-agent.agent.md`:
   ````markdown
   # Your Agent
   
   ## Description
   Specialist in [domain] with [capabilities].
   
   ## Agent Specification
   ```agent-spec yaml
   id: "your-agent.v1"
   version: "1.0.0"
   roles: ["your-domain"]
   capabilities: ["specific", "skills"]
   authority_level: "specialist"
   dependencies: []
   ```
   
   ## Usage
   - Task: [example]
   - Input: [format]
   - Output: [format]
   ````

2. **Index agent**:
   ```bash
   ./.aiad/bin/aiad index
   ```

3. **Verify in registry**:
   ```bash
   cat .claude/aiad-index.json | grep "your-agent"
   ```

4. **Create optional command** in `.aiad/commands/your-command.cmd.md`:
   ````markdown
   # /your-command
   
   ## Command Specification
   ```command-spec yaml
   id: "your-command.v1"
   version: "1.0.0"
   agent: "your-agent.v1"
   parameters:
     - name: "target"
       type: "string"
       required: true
   ```
   ````

### Adding LiveView Dashboard

1. **Create LiveView module** in `apps/prismatic_web/lib/prismatic_web/live/your_dashboard_live.ex`:
   ```elixir
   defmodule PrismaticWeb.YourDashboardLive do
     use PrismaticWeb, :live_view
     
     @impl true
     def mount(_params, _session, socket) do
       # Subscribe to PubSub for real-time updates
       Phoenix.PubSub.subscribe(Prismatic.PubSub, "your_topic")
       {:ok, assign(socket, data: load_data())}
     end
     
     @impl true
     def handle_info({:update, data}, socket) do
       {:noreply, assign(socket, data: data)}
     end
   end
   ```

2. **Create template** in `apps/prismatic_web/lib/prismatic_web/live/your_dashboard_live.html.heex`:
   ```heex
   <div class="container mx-auto p-4">
     <h1 class="text-2xl font-bold mb-4">Your Dashboard</h1>
     <!-- Use TailwindCSS + Flowbite components only -->
     <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
       <%= for item <- @data do %>
         <div class="p-4 bg-white dark:bg-gray-800 rounded-lg shadow">
           <%= item.name %>
         </div>
       <% end %>
     </div>
   </div>
   ```

3. **Add route** in `apps/prismatic_web/lib/prismatic_web/router.ex`:
   ```elixir
   live "/dashboard/your-dashboard", YourDashboardLive
   ```

4. **Test**:
   ```bash
   mix phx.server
   # Visit http://localhost:4000/dashboard/your-dashboard
   ```

### Debugging Quality Gate Failures

#### Zero Warnings Requirement
```bash
# Identify warnings
mix compile --force 2>&1 | grep "warning:"

# Check all environments
MIX_ENV=dev mix compile --force
MIX_ENV=test mix compile --force
MIX_ENV=prod mix compile --force
```

#### Credo Violations
```bash
# Show all violations with explanations
mix credo --strict --all

# Focus on specific categories
mix credo --strict --only warnings
mix credo --strict --only refactor
```

#### Memory Safety Violations
```bash
# Find String.to_atom usage
mix quality.memory_safety

# Recommended fix: Use String.to_existing_atom/1
```

#### Timing Pattern Violations
```bash
# Find Process.sleep calls
mix quality.timing_patterns

# Recommended fix: Use Process.send_after/3 or schedulers
```

#### TODO Format Violations
```bash
# Find improperly formatted TODOs
mix quality.todo_triage

# Valid format: # TODO(PLAT-123): Description [priority:high]
```

### Running Comprehensive Verification

Before any commit or PR:

```bash
# One-liner comprehensive check
mix clean && \
  mix deps.get && \
  mix compile --warnings-as-errors --force && \
  MIX_ENV=test mix compile --warnings-as-errors && \
  MIX_ENV=prod mix compile --warnings-as-errors && \
  mix credo --strict && \
  mix quality.gates && \
  mix test --cover && \
  echo "✅ ALL QUALITY GATES PASSED"
```

Or use the shortcut:
```bash
just archer         # ARCHER SUPREME full enforcement
just pre-commit     # Pre-commit hook equivalent
```

### Emergency Recovery

If platform is in broken state:

```bash
# Clean everything
just clean

# Reset dependencies
rm -rf deps _build
mix deps.get

# Reset database
mix ecto.reset

# Verify startup
mix phx.server
```

For severe issues:
```bash
just emergency      # Runs comprehensive diagnostics
just doctor         # Health check with recommendations
```

### GitLab Issue Tracking Integration

**Automatic bidirectional issue sync with GitLab** (ARCHER SUPREME - 2025-12-11)

#### Quick Start
```bash
# Sync issues to GitLab
mix issues sync gitlab

# Preview sync (dry-run)
mix issues sync gitlab --dry-run

# Check AutoSync status
mix issues status
```

#### Configuration (`.envrc.local`)
```bash
export GITLAB_TOKEN="glpat-xxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
export GITLAB_ENABLED="true"
export GITLAB_AUTO_SYNC="true"
```

#### Features
- **Pre-commit sync**: Phase 5 of pre-commit hook
- **AutoSync GenServer**: Background sync every 5 minutes
- **Event-driven**: Syncs on issue completion
- **Label mapping**: Internal → GitLab scoped labels
- **State translation**: 8-state → open/closed

#### Agent
`gitlab-issue-sync-specialist` - Domain expertise agent for GitLab integration

#### Documentation
See `docs/GITLAB_ISSUE_TRACKING.md` for complete guide.

---

### 🚨 MANDATORY GitLab Session Tracking (COSMIC CLEARANCE)

**CRITICAL**: Every Claude Code session MUST have a GitLab issue with automatic progress tracking. **NO BYPASS FLAGS ALLOWED**.

#### Enforcement Overview

**ABSOLUTE ENFORCEMENT**: This system is mandatory and cannot be bypassed by any flags, options, or user preferences.

- ✅ **Every session**: Automatic GitLab issue creation
- ✅ **Real-time tracking**: Progress comments added automatically
- ✅ **Complete lifecycle**: Start → Progress → Milestones → Completion
- ❌ **No bypass**: Cannot be disabled or avoided
- ❌ **No opt-out**: Always active for every session

#### Automatic Operation

```bash
# Session start (AUTOMATIC - no user interaction)
# → GitLab issue created automatically
# → Session tracking activated
# → Real-time progress comments begin

# Every action (AUTOMATIC)
# → Progress calculated and commented to GitLab issue
# → Files modified tracked
# → Milestones detected and documented

# Session end (AUTOMATIC)
# → Final summary added to GitLab issue
# → Issue automatically closed
# → Session context linked to GitLab
```

#### Manual Controls

```bash
# Check current session status
/session-track status

# Force GitLab synchronization
/session-track force-sync --verbose

# Emergency recovery (if tracking fails)
/session-track emergency-recovery

# Validate tracking integrity
/session-track validate
```

#### AIAD Integration

**Components**:
- **Agent**: `session-gitlab-enforcer` (mandatory enforcement)
- **Pipeline**: `mandatory-session-tracking` (4-phase lifecycle)
- **Command**: `/session-track` (manual controls only)
- **Hooks**: Automatic Claude Code integration

**Elixir Implementation**:
```elixir
# Core modules (automatically activated)
Prismatic.Session.GitLabEnforcer      # Issue creation & management
Prismatic.Session.MandatoryTracker    # GenServer for session tracking
Prismatic.Session.ProgressCalculator  # Real-time progress metrics
Prismatic.Session.LifecycleHooks      # Claude Code integration hooks
```

#### Configuration (MANDATORY)

**Environment Variables** (required):
```bash
export GITLAB_TOKEN="glpat-xxx"                    # Required for API access
export GITLAB_PROJECT_ID="korczis/prismatic-platform"  # Target project
```

**AIAD Manifest**:
- **Tool**: `tools.mandatory_session_tracking`
- **Authority**: `COSMIC_CLEARANCE`
- **Bypass Allowed**: `false` (hard-coded)
- **Enforcement Level**: `ABSOLUTE`

#### Quality Requirements

- **100% Session Coverage**: Every session must have GitLab issue
- **100% Real-time Sync**: All actions must be tracked immediately
- **100% Completion Rate**: All sessions must complete full lifecycle
- **99.9% API Availability**: GitLab API must be accessible

#### Failure Handling

**If GitLab API unavailable**:
- Session is **BLOCKED** until API access restored
- Automatic retry (5 attempts with exponential backoff)
- Emergency escalation for extended outages
- Manual recovery procedures available

**If tracking corruption**:
- Emergency recovery automatically activated
- Session state reconstructed from available data
- GitLab issue recovery or re-creation
- Complete audit trail maintained

#### Documentation

- **AIAD Agent**: `.aiad/agents/session-gitlab-enforcer.agent.md`
- **AIAD Pipeline**: `.aiad/pipelines/mandatory-session-tracking.pipe.md`
- **AIAD Command**: `.aiad/commands/session-track.cmd.md`
- **Protocol**: `.claude/protocols/MANDATORY-GITLAB-TRACKING.md`
- **Implementation**: `apps/prismatic/lib/prismatic/session/` modules

**⚠️ CRITICAL**: This system enforces **ZERO TOLERANCE** for sessions without GitLab tracking. There are no exceptions, bypass flags, or opt-out mechanisms.

---

## 🧠 Know-How & Lessons Learned (ENFORCED)

**CRITICAL**: These are hard-won lessons. ALWAYS follow these patterns to avoid repeating past mistakes.

### GitLab API Token Handling (MANDATORY)

**Problem**: GitLab API returns 401 Unauthorized despite valid token.

**Root Cause**: Shell escaping issues with command substitution.

**❌ WRONG - DO NOT USE**:
```bash
# These cause shell escaping issues and return 401
curl -s --header "PRIVATE-TOKEN: $(printenv GITLAB_TOKEN)" ...
curl -s --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" ...
curl -s -H "PRIVATE-TOKEN: $(printenv GITLAB_TOKEN | tr -d '\n')" ...
```

**✅ CORRECT - ALWAYS USE**:
```bash
# Simple direct variable expansion - ALWAYS WORKS
curl -s --header "Private-Token: $GITLAB_TOKEN" "https://gitlab.com/api/v4/user"

# Or with -H shorthand
curl -s -H "Private-Token: $GITLAB_TOKEN" "https://gitlab.com/api/v4/projects"
```

**Key Rules**:
1. **Use direct `$GITLAB_TOKEN`** - never `$(printenv ...)` or `${...}`
2. **Use `Private-Token`** header name (mixed case works, but be consistent)
3. **No command substitution** - causes escaping issues
4. **No pipe processing** - `| tr -d '\n'` breaks authentication

**Verification**:
```bash
# Test token validity
curl -s -H "Private-Token: $GITLAB_TOKEN" "https://gitlab.com/api/v4/user" | jq -r '.username'
# Expected output: korczis (or your username)
```

**Enforcement**: This pattern is MANDATORY for all GitLab API calls in scripts, agents, and commands.

---

**Generated**: 2025-12-15
**Platform Version**: 0.3.0
**Quality Score**: 100/100 (LEGENDARY)
**Compilation Warnings**: 0 (PERFECT)
**Test Coverage**: 100% (121 cross-domain tests)
