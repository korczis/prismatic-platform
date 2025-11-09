# CLAUDE.md - Prismatic Platform

**Prismatic Storage** is a unified, trait-based storage abstraction layer for Elixir/Phoenix, inspired by Rust's trait system. Provides consistent API across multiple storage backends with compile-time safety.

## ⚠️ MANDATORY REQUIREMENTS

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
**Context loaded**: .claude/session-context/2025-10-31-archer-supreme-complete-session.md
**Previous session**: October 31, 2025 - ARCHER SUPREME Mission Complete

## Quick Summary
ARCHER SUPREME mission achieved 100% compilation warning elimination (104→0),
created 138 comprehensive tests (1,940 LOC), delivered production-ready LLM
Multi-Model Comparison Dashboard, and completed mycelial architecture blueprint.

## Platform State
- Compilation: 0 warnings (dev/test/prod)
- Tests: 650+ passing (138 new tests added)
- Quality: 98/100 (Excellent)
- Production: APPROVED FOR DEPLOYMENT

## Key Deliverables
- Zero-warning compliance across all environments
- LLM Multi-Model Comparison Dashboard (production-ready)
- 5 stub modules with TODO tickets (PLAT-2035→2040)
- Mycelial architecture blueprint (100,000+ words)

## Recommended Next Steps
1. Deploy LLM Dashboard to staging environment
2. Implement Stripe.Session stub (PLAT-2035) for billing revenue
3. Begin Week 1-2 mycelial transformation (protocol-based routing)
4. Expand test coverage to 90%+ platform-wide
5. Implement Redix client stub (PLAT-2040) for caching performance

**Ready for directive.**
```

**Enforcement**:
- **Priority**: P0 (Absolute Highest - System Critical)
- **Trigger**: First message in new Claude Code session
- **Automation**: Self-executing (no user prompt needed)
- **Exceptions**: None - runs on EVERY session start
- **Benefits**: Zero context loss, instant orientation, seamless continuity

---

### 1. Context Management Protocol (CRITICAL - ENFORCED FIRST)

**ALL SESSIONS MUST AUTOMATICALLY SAVE AND LOAD CONTEXT**

#### Automatic Context Management (Highest Priority):

**AT SESSION START** (see Section 0 above for automatic startup protocol)

**BEFORE starting ANY work**:
1. Check for latest session context in `.claude/session-context/`
2. Load most recent matching context file
3. Review previous session objectives and state
4. Resume from last known checkpoint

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
- **Size**: Comprehensive (no arbitrary limits) - capture complete context
- **Verification**: Must be loadable by future sessions for full restoration

**Context Sources Priority**:
1. `.claude/session-context/` - Latest session contexts
2. `.claude/reports/ARCHER-SUPREME-MISSION-ARCHIVE/` - Mission archives
3. `.claude/todos/YYYY/MM/DD/` - Recent TODO contexts
4. MCP Blackboard `context` frame - Live context

**Enforcement**: ABSOLUTE - P0 Priority - 100% Required - No Exceptions
**Violation**: Causes session context loss - Unacceptable

#### 🔒 Parallel-Safe Context Protocol (MANDATORY - ENFORCED 2025-11-07)

**CRITICAL**: Multi-agent operations REQUIRE parallel-safe context management to prevent race conditions and context overwrites.

**BEFORE writing ANY session context, deliverable, report, or TODO elimination**:

1. **Check** `.claude/session-context/` for latest session file:
   ```bash
   LATEST_SESSION=$(ls -t .claude/session-context/*.md 2>/dev/null | head -1)
   ```

2. **Read** most recent session (by modification time):
   ```bash
   if [ -n "$LATEST_SESSION" ]; then
     echo "⚠️  Existing session detected: $LATEST_SESSION"
     # Load and coordinate with existing context
   fi
   ```

3. **Coordinate** with existing context:
   - Review what other agents have done
   - Avoid duplicate work
   - Merge findings where appropriate
   - Use unique session names to prevent overwrites

4. **Use unique naming** to prevent collisions:
   ```
   .claude/session-context/YYYY-MM-DD-{agent-name}-{unique-id}-session.md
   Example: 2025-11-07-navy-seal-osint-audit-session.md
   ```

**Enforcement Rules**:
- ✅ **ALWAYS** check for latest context before saving
- ✅ **ALWAYS** read existing context to coordinate work
- ✅ **ALWAYS** use unique session identifiers
- ❌ **NEVER** blindly overwrite existing sessions
- ❌ **NEVER** assume you're the only active agent

**Applies to ALL `.claude/` writes**:
- `.claude/session-context/` - Session contexts
- `.claude/todo-eliminations/` - TODO elimination reports
- `.claude/reports/` - Analysis reports
- `.claude/deliverables/` - Mission deliverables

**Violation Consequence**: Context loss in parallel agent operations - UNACCEPTABLE

**Priority**: P0 - MANDATORY - Zero Exceptions

See [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) Section "MANDATORY CONTEXT MANAGEMENT PROTOCOL" for complete protocol.

---

### 2. Agent Usage (STRICTLY ENFORCED)

**ALWAYS use agents for ALL tasks via Supreme Coordinators → Specialized Agents**

- Supreme: `/supreme_coordinator`, `/prismatic_supreme_commander`, `/strategic_command`, `/tactical_command`, `/archer-supreme`
- Specialists: Phoenix LiveView, Database Core, Elixir Core, QA Testing/Review, Performance, UI/UX

**Agent ecosystem**: 180+ agents (Supreme Command, Strategic/Tactical, Domain Specialists, Elite Commandos, Tactical Squads)
**Context Requirement**: ALL agents MUST load context before starting and save context after completing
See [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) for complete specs.

### 2.5. MCP Auto-Loading & Integration (PRODUCTION-READY)

**Claude Code AUTOMATICALLY connects to 14+ MCP servers on startup** 🚀

#### Overview

The Prismatic Platform features a **production-grade, self-healing MCP ecosystem** with complete production implementations:
- **Prismatic MCP Blackboard** - ETS-based shared memory (>10,000 ops/sec, <1ms latency)
- **13 Blackboard Tools** - Complete CRUD, query, batch operations with JSON Schema validation
- **14 Claude Client Tools** - Real platform intelligence (compilation, testing, metrics)
- **Auto-loading MCP servers** - Loads from `.claude/mcp-servers.json` on startup
- **Health monitoring** - 30-second checks with auto-recovery
- **Bidirectional integration** - Claude ↔ Prismatic coordination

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

#### Production MCP Infrastructure

**Prismatic MCP Blackboard** (PLAT-2045):
- **Performance**: >10,000 ops/sec sustained throughput, <1ms latency
- **Storage**: ETS-based with concurrent access (read + write concurrency)
- **Features**: TTL support, batch operations, query interface, frame-based organization
- **API**: 9 core functions - put, get, query, update, delete, exists, clear_frame, stats, put_batch
- **Testing**: 34 comprehensive tests, 100% pass rate
- **Usage**: Multi-agent coordination, session persistence, shared state management

**MCP Blackboard Tools** (PLAT-2043):
- **13 Comprehensive Tools**: Basic CRUD (5), Query (3), Batch (3), Advanced (2)
- **JSON Schema Validation**: All inputs validated with actionable error messages
- **Error Handling**: 5 error codes (INVALID_FRAME, KEY_NOT_FOUND, KEY_EXPIRED, VALIDATION_ERROR, OPERATION_FAILED)
- **Performance**: <10ms per operation, <5ms per item for batch operations
- **Integration**: Direct calls to production Blackboard API

**MCP Claude Client** (PLAT-2044):
- **14 Production Tools**: Development workflow (4), Platform intelligence (5), Quality assurance (3), Session management (2)
- **Real Operations**: Actual compilation, testing, Credo execution, coverage reports
- **Platform Intelligence**: Real-time metrics, 187-agent ecosystem status, Blackboard statistics
- **Session Context**: Persistent state via Blackboard integration (86400s TTL)
- **Performance**: <100ms status checks, <500ms metrics, <30s compilation

#### Pre-Configured MCP Servers

**Auto-Loaded on Startup**:
1. **prismatic-mcp** (Priority 1) - Internal coordination, diagnostics, testing, 27 production tools
2. **context7** (Priority 2) - Up-to-date documentation for any library
3. **github** (Priority 4) - Repository management, PRs, issues
4. **gitlab** (Priority 13) - Repository, merge requests, CI/CD
5. **postgres** (Priority 5) - Natural language database queries
6. **filesystem** (Priority 3) - Enhanced file operations
7. **memory** (Priority 10) - Persistent knowledge base across sessions

**Optional Servers** (enable as needed):
- **slack** - Team communication
- **linear** - Project management
- **sentry** - Error monitoring
- **puppeteer** - Browser automation
- **brave-search** - Web search
- **google-drive** - Document management

#### Usage in Claude Code

**Prismatic MCP Tools** (27 production tools available):

```bash
# MCP Blackboard Tools (13 tools)
"store agent coordination data in the Blackboard"
"query all active agents from the Blackboard"
"get statistics for the tasks frame"

# MCP Claude Client Tools (14 tools)
"check compilation status with zero warnings enforcement"
"run quality gates and show results"
"get platform health check across all components"
"show agent ecosystem status for 187 agents"

# External MCP Servers
"use context7 to show me the latest Phoenix LiveView 1.0 form handling"
"query the users table for all admins created in the last 30 days"
"create a GitHub issue for the new authentication feature"
```

**Example: Using Blackboard for Agent Coordination**:
```elixir
# Store agent state
{:ok, entry} = Prismatic.MCP.Blackboard.put("agents", "specialist-osint", %{
  status: :active,
  current_task: "czech-legal-research",
  priority: :high
})

# Query active agents
{:ok, active} = Prismatic.MCP.Blackboard.query("agents",
  filter: fn e -> e.value.status == :active end,
  limit: 10
)
```

**Example: Using Claude Client for Platform Intelligence**:
```elixir
# Check compilation health
{:ok, result} = Prismatic.MCP.ClaudeClient.execute_tool("claude.compile_check", %{
  "environment" => "dev"
})

# Get agent ecosystem status
{:ok, status} = Prismatic.MCP.ClaudeClient.execute_tool("claude.agent_status", %{})
# => %{"total_agents" => 187, "active" => 45, ...}
```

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
mix mcp.config --set-priority github 3 # Set priority
```

#### Programmatic API

```elixir
# MCP Blackboard (Production - PLAT-2045)
alias Prismatic.MCP.Blackboard

# Store data with optional TTL and metadata
{:ok, entry} = Blackboard.put("agents", "agent-123", %{name: "specialist"},
  ttl: 3600, metadata: %{"priority" => "high"})

# Retrieve data
{:ok, entry} = Blackboard.get("agents", "agent-123")

# Query with filters and pagination
{:ok, results} = Blackboard.query("agents",
  filter: fn e -> e.value.status == :active end,
  sort_by: fn e -> e.value.priority end,
  sort_order: :desc,
  limit: 10,
  offset: 0
)

# Atomic updates
{:ok, updated} = Blackboard.update("tasks", "task-1", fn task ->
  %{task | status: :completed}
end)

# Batch operations
:ok = Blackboard.put_batch("agents", [
  {"agent-1", %{name: "specialist-1"}},
  {"agent-2", %{name: "specialist-2"}}
])

# Frame management
frames = Blackboard.list_frames()
{:ok, stats} = Blackboard.frame_stats("agents")
{:ok, count} = Blackboard.clear_frame("temp_data")

# Global statistics
stats = Blackboard.stats()
# => %{total_entries: 1247, total_frames: 8, memory_bytes: 524288, uptime_seconds: 3600}

# MCP Blackboard Tools (PLAT-2043)
alias Prismatic.MCP.Tools.Blackboard, as: BlackboardTools

# Execute tool via MCP protocol
{:ok, result} = BlackboardTools.execute_tool("blackboard.get", %{
  "frame" => "agents",
  "key" => "agent-123"
})

# MCP Claude Client (PLAT-2044)
alias Prismatic.MCP.ClaudeClient

# Get tool definitions
tools = ClaudeClient.tool_definitions()
# => 14 production tools

# Execute development workflow tool
{:ok, result} = ClaudeClient.execute_tool("claude.compile_check", %{
  "environment" => "dev"
})

# Get platform intelligence
{:ok, health} = ClaudeClient.execute_tool("claude.health_check", %{})
# => %{"status" => "healthy", "components" => %{...}, "system" => %{...}}

# McpAutoLoader
PrismaticClaude.McpAutoLoader.load_all()
PrismaticClaude.McpAutoLoader.load_server("context7")
PrismaticClaude.McpAutoLoader.health_status()
PrismaticClaude.McpAutoLoader.toggle_server("slack", true)

# McpConnector (Prismatic MCP Bridge)
PrismaticClaude.Bridges.McpConnector.describe()
PrismaticClaude.Bridges.McpConnector.exec_tool("compile_scan", %{})
PrismaticClaude.Bridges.McpConnector.status()
```

#### Configuration

Edit `.claude/mcp-servers.json` to customize:
- Enable/disable servers
- Set loading priority (1 = highest)
- Configure auto-loading behavior
- Add custom MCP servers

Edit `.env.mcp` to add API keys:
```bash
MCP_TOKEN=<***REMOVED***>              # Required
CONTEXT7_API_KEY=<your-key>         # Optional
GITHUB_TOKEN=<***REMOVED***>           # Optional
GITLAB_TOKEN=<***REMOVED***>           # Optional
DATABASE_URL=<postgres-url>         # Optional
```

#### Health Monitoring

MCP servers are automatically health-checked every 30 seconds:
- `:healthy` - Server responding normally
- `:degraded` - Server responding slowly
- `:unhealthy` - Server not responding (auto-recovery triggered)
- `:not_loaded` - Server not loaded

#### Telemetry

MCP operations emit telemetry events:
```elixir
[:prismatic_claude, :mcp_auto_loader, :servers_loaded]
[:prismatic_claude, :mcp_auto_loader, :server_loaded]
[:prismatic_claude, :mcp_auto_loader, :server_failed]
[:prismatic_claude, :mcp_connector, :connected]
[:prismatic_claude, :mcp_connector, :tool_executed]
```

#### Architecture

**Dependency Flow** (Linear - No Circular Dependencies):
```
prismatic_core → prismatic_mcp → prismatic
```

**Key Components**:
- `prismatic_core` - Core MCP stubs with delegation pattern
- `prismatic_mcp` - Production MCP implementations (Blackboard, Tools, Claude Client)
- `prismatic` - Platform integration and application logic

**Delegation Pattern** (Backward Compatible):
```elixir
# In prismatic_core (stub) - PLAT-2043/2044/2045
defmodule PrismaticCore.MCP.Tools.Blackboard do
  def tool_definitions do
    if Code.ensure_loaded?(Prismatic.MCP.Tools.Blackboard) do
      Prismatic.MCP.Tools.Blackboard.tool_definitions()  # Delegate to production
    else
      stub_tool_definitions()  # Fallback for backward compatibility
    end
  end
end
```

**Benefits**:
- ✅ Zero circular dependencies
- ✅ Backward compatibility maintained
- ✅ Clear separation of concerns
- ✅ Production implementations in dedicated app

#### Documentation

- **[MCP-INTEGRATION.md](.claude/docs/MCP-INTEGRATION.md)** - Complete integration guide (updated post-PLAT-2043/2044/2045)
- **[MCP-USAGE-GUIDE.md](.claude/mcp/MCP-USAGE-GUIDE.md)** - Multi-instance coordination with new tools
- **[MCP-SETUP.md](.claude/docs/MCP-SETUP.md)** - Detailed setup instructions
- **[PLAT-2043 Deliverable](.claude/deliverables/2025-11-09-PLAT-2043-production-mcp-tools-blackboard-complete.md)** - MCP Blackboard Tools implementation
- **[PLAT-2044 Session](.claude/session-context/2025-11-09-plat-2044-claude-client-production-implementation-complete-session.md)** - MCP Claude Client implementation
- **[PLAT-2045 Session](.claude/session-context/2025-11-09-mcp-blackboard-production-implementation-complete-session.md)** - MCP Blackboard implementation

**ENFORCEMENT**: MCP auto-loading is MANDATORY and runs on every `mix phx.server` startup.

**Production Status**: ALL MCP components are production-ready as of November 9, 2025 (PLAT-2043/2044/2045 complete)

---

### 2.6. TODO Elimination Requirement (MANDATORY - STRICTLY ENFORCED)

**EVERY agent operation and Claude Code session MUST eliminate at least 5 existing TODOs from the codebase.**

#### Overview

**Current State**: 382 files contain TODO comments (as of 2025-11-07)
**Target State**: < 100 files with TODOs by Q1 2026
**Reduction Rate**: Minimum 5 TODOs per session

**This is a NON-NEGOTIABLE requirement enforced at the platform level.**

#### Enforcement Rules

**BEFORE marking ANY task as complete**:

1. ✅ **Scan** codebase for TODOs (find all TODOs in project)
2. ✅ **Select** ≥ 5 TODOs for elimination (prioritize related files)
3. ✅ **Implement** solutions for all selected TODOs
4. ✅ **Remove** TODO comments from code
5. ✅ **Verify** all quality gates pass (compile, credo, test, quality.gates)
6. ✅ **Document** in `.claude/todo-eliminations/YYYY-MM-DD-{agent}-eliminations.md`
7. ✅ **Confirm** elimination count (must be ≥ 5)

**If ANY checkbox is unchecked → Task is INCOMPLETE**

#### Quick Workflow

```bash
# 1. Find TODOs
find . -name "*.ex" -o -name "*.exs" | xargs grep -n "# TODO" > todos-current.txt

# 2. Select 5+ TODOs from the list
# Prioritize: TODOs in files being modified, quick fixes, related domains

# 3. For each TODO:
#    - Implement solution
#    - Remove TODO comment
#    - Run quality gates
#    - Document in elimination report

# 4. Create elimination report
cp .claude/todo-eliminations/templates/elimination-report-template.md \
   .claude/todo-eliminations/$(date +%Y-%m-%d)-{agent-name}-eliminations.md

# 5. Fill in all required sections
# 6. Verify ≥ 5 eliminations documented
# 7. Task is NOW complete
```

#### TODO Categories

**Quick Fixes** (< 15 minutes):
- Add missing docstrings
- Write simple unit tests
- Add basic error handling
- Remove dead code

**Medium Work** (15-45 minutes):
- Refactor duplicated code
- Optimize slow queries
- Add comprehensive tests
- Implement missing features

**Complex Tasks** (45+ minutes):
- Convert to ticket (PLAT-####)
- Replace TODO with ticket reference
- Counts toward elimination quota

#### Exemptions

**ONLY exempt if ALL are true**:
1. Emergency hotfix (P0 incident)
2. Task duration < 30 minutes total
3. Task touches < 3 files
4. Explicit approval from Supreme Commander

**Even with exemption**: Must plan TODO elimination for next session.

#### Documentation

**Protocol**: [TODO-ELIMINATION-PROTOCOL.md](.claude/protocols/TODO-ELIMINATION-PROTOCOL.md)
**Tracking**: `.claude/todo-eliminations/`
**Template**: `.claude/todo-eliminations/templates/elimination-report-template.md`

**Enforcement**: ABSOLUTE - P0 Priority - 100% Required - No Exceptions

---

### 3. MCP Coordination Protocol (MANDATORY)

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

### 4. Zero-Warning + Credo + Static Analysis Policy (STRICTLY ENFORCED)

**ALL code MUST compile with ZERO warnings, pass Credo strict mode, and pass static analysis gates**

**Compilation Requirements**:
```bash
# MANDATORY: All code must pass these commands
mix compile --warnings-as-errors --force  # Must succeed with NO warnings
mix credo --strict                         # Must pass ALL Credo checks
mix quality.gates                          # Must pass static analysis (see below)
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
```

**Agent Accountability**:
- **MANDATORY**: Every agent operation MUST verify zero warnings before task completion
- **ENFORCEMENT**: All agents must run compilation + static analysis checks as final verification
- **RESPONSIBILITY**: Agents that introduce violations must fix them immediately
- **NO EXCEPTIONS**: No code changes accepted with warnings, Credo violations, or static analysis failures

**Forbidden Patterns**:
- ❌ Unused variables (prefix with `_` if intentionally unused)
- ❌ Unused imports/aliases
- ❌ Duplicate `@doc` attributes
- ❌ Missing function implementations
- ❌ Never-matching clauses
- ❌ Credo style violations
- ❌ TODO comments without ticket references in production code

**CRITICAL STATIC ANALYSIS VIOLATIONS (AUTO-FAIL)**:

**Memory Safety Violations**:
- ❌ `String.to_atom/1` outside whitelisted locations (creates unbounded atoms → memory leak)
- ✅ Use `String.to_existing_atom/1` with explicit whitelist validation
- ❌ Dynamic atom creation from user input
- ✅ Maintain explicit atom registries for all valid atoms

```elixir
# ❌ FORBIDDEN - Memory leak vulnerability
def process_event(event_name) when is_binary(event_name) do
  String.to_atom(event_name)  # NEVER DO THIS
end

# ✅ CORRECT - Safe with whitelist
@valid_events ~w(user_created user_updated user_deleted)a
def process_event(event_name) when event_name in @valid_events do
  event_name
end

# ✅ CORRECT - Safe with existing atom
def process_event(event_name) when is_binary(event_name) do
  try do
    String.to_existing_atom(event_name)
  rescue
    ArgumentError -> {:error, :invalid_event}
  end
end
```

**Timing & Latency Violations**:
- ❌ `Process.sleep/1` in `lib/` directories (blocks processes → kills throughput)
- ❌ `:timer.sleep/1` in production code
- ✅ Use `Process.send_after/3`, exponential backoff, or proper schedulers
- ✅ Use async testing patterns instead of sleep in tests

```elixir
# ❌ FORBIDDEN - Blocks process
def retry_operation(fun) do
  case fun.() do
    {:error, _} ->
      Process.sleep(1000)  # NEVER DO THIS
      retry_operation(fun)
    result -> result
  end
end

# ✅ CORRECT - Non-blocking with backoff
def retry_operation(fun, attempt \\ 1, max_attempts \\ 5) do
  case fun.() do
    {:error, _} when attempt < max_attempts ->
      backoff = :math.pow(2, attempt) * 100 |> round()
      Process.send_after(self(), {:retry, fun, attempt + 1}, backoff)
      {:ok, :retrying}
    {:error, reason} -> {:error, {:max_retries, reason}}
    result -> result
  end
end
```

**Guard Function Violations**:
- ❌ Function calls in guard clauses (except whitelisted BIFs)
- ❌ `Decimal.*` calls in guards (compilation failure)
- ✅ Extract complex logic to function body
- ✅ Use pattern matching and simple comparisons only

```elixir
# ❌ FORBIDDEN - Function call in guard
def process(amount) when Decimal.positive?(amount) do
  # This will NOT compile
end

# ✅ CORRECT - Logic in function body
def process(amount) do
  if Decimal.positive?(amount) do
    # implementation
  else
    {:error, :invalid_amount}
  end
end

# ✅ CORRECT - Pattern matching instead
def process(%Decimal{sign: 1} = amount) do
  # implementation for positive
end
def process(%Decimal{sign: -1}), do: {:error, :negative_amount}
```

**TODO Management Violations**:
- ❌ TODO comments without ticket references
- ❌ FIXME without severity classification
- ✅ Format: `# TODO(TICKET-123): Description [priority:high]`
- ✅ Maximum: 5 TODOs per file, 50 platform-wide

```elixir
# ❌ FORBIDDEN
# TODO: fix this later

# ✅ CORRECT
# TODO(PLAT-456): Implement rate limiting [priority:high, security]
# FIXME(PLAT-789): Race condition in concurrent updates [priority:critical, correctness]
```

**MANDATORY VERIFICATION WORKFLOW (STRICTLY ENFORCED)**:

**🚨 CRITICAL: After EVERY code change, BEFORE marking ANY task as complete:**

```bash
# Step 1: Clean compilation with ZERO warnings (MANDATORY)
mix compile --warnings-as-errors --force

# Step 2: Credo strict mode - ALL checks must pass (MANDATORY)
mix credo --strict

# Step 3: Static analysis gates - must pass (MANDATORY)
mix quality.gates

# Step 4: Test compilation - ZERO warnings in test environment (MANDATORY)
MIX_ENV=test mix compile --warnings-as-errors

# Step 5: Production compilation - ZERO warnings in prod environment (MANDATORY)
MIX_ENV=prod mix compile --warnings-as-errors

# Step 6: Run ALL tests - must pass (MANDATORY)
mix test

# Step 7: Verify server starts without errors (MANDATORY)
mix phx.server  # Manually verify - check for startup errors
```

**🔒 NON-NEGOTIABLE RULES**:
1. **ZERO warnings** in any compilation mode (dev/test/prod)
2. **ALL tests pass** - no failures, no pending tests
3. **Zero Credo violations** in strict mode
4. **All quality gates pass** - no static analysis violations
5. **Server must start** successfully without runtime errors
6. **NO EXCEPTIONS** - if any check fails, task is NOT complete

**Verification Frequency**:
- **After EACH code modification** (even single-line changes)
- **Before EACH git commit** (pre-commit hook enforces this)
- **Before marking ANY task as complete** (mandatory)
- **Before ANY code review request** (blocking requirement)

**Failure Response**:
1. ❌ Any check fails → STOP immediately
2. 🔧 Fix the violation before proceeding
3. ✅ Re-run ALL checks from step 1
4. ✅ Only proceed when ALL checks pass
5. ✅ Document any exceptions in commit message (rare, requires justification)

**🚨 EMERGENCY ENFORCEMENT PROTOCOL (Added Nov 4, 2025)**:
After emergency false-success incident, the following is now MANDATORY:

**IMMEDIATE STEP-BY-STEP VERIFICATION**:
```bash
# After EVERY code change, run this immediately:
mix compile --warnings-as-errors --force && echo "✅ Compilation OK" || echo "❌ COMPILATION FAILED - STOP"
```

**PRE-COMMIT HOOK ACTIVATION (MANDATORY)**:
```bash
# Ensure pre-commit hook is active (run once per repository):
cp .githooks/pre-commit .git/hooks/pre-commit && chmod +x .git/hooks/pre-commit
```

**AGENT ACCOUNTABILITY**:
- Any agent that claims success without verification will trigger emergency response
- All agents MUST run verification after each modification
- No exceptions for "small changes" or "obvious fixes"
- Verification results must be included in task completion reports

**AUTO-ENFORCEMENT**:
The pre-commit hook will now BLOCK commits that violate quality gates, preventing the type of emergency that occurred on November 4, 2025.

**Static Analysis Whitelist Locations**:
- `String.to_atom/1`: `config/`, test setup helpers, migration scripts
- `Process.sleep/1`: Test files only (`test/`)
- Function guards: Standard library BIFs only (see Elixir guard documentation)

### 5. Navigation Protection

**Navigation MUST remain functional at ALL times**

- File: `apps/prismatic_web/lib/prismatic_web/components/navigation.ex`
- **NEVER** remove `phx-click` from dropdowns
- **NEVER** duplicate navigation between layouts
- **ALWAYS** test after changes: `mix phx.server` → test all dropdowns

### 6. Testing Rule (MANDATORY AFTER EVERY STEP)

**CRITICAL: After EVERY code change, run the complete verification workflow from Section 4**

**Quick Verification Command** (runs all checks in sequence):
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
  echo "✅ ALL QUALITY GATES PASSED - Safe to mark task as complete"
```

**Mandatory Checks** (all must pass):
1. ✅ `mix compile --warnings-as-errors --force` - Zero warnings in dev mode
2. ✅ `MIX_ENV=test mix compile --warnings-as-errors` - Zero warnings in test mode
3. ✅ `MIX_ENV=prod mix compile --warnings-as-errors` - Zero warnings in prod mode
4. ✅ `mix credo --strict` - All Credo checks pass
5. ✅ `mix quality.gates` - All static analysis gates pass
6. ✅ `mix test` - All tests pass
7. ✅ `mix phx.server` - Server starts without errors (manual verification)

**Enforcement**: Pre-commit hook blocks commits if any check fails. CI/CD pipeline blocks merges if violations detected.

### 7. TODO Tracking

**After EACH step**: Create timestamped file in `.claude/todos/YYYY/MM/DD/`

- Each TODO ≤30 minutes with exact file/function names
- Mark completed → Refine remaining → Show progress → Continue automatically
- See [.claude/todos/README.md](.claude/todos/README.md) for specs

### 8. Reporting Protocol

**After each step**: Generate report in `tmp/self/reports/` + update context tracking

## Code Quality Gates

**AUTOMATED STATIC ANALYSIS ENFORCEMENT (CI/CD INTEGRATED)**

### Overview

The platform enforces strict code quality through automated static analysis gates that run in CI/CD and pre-commit hooks. Based on comprehensive scan findings: **2,052 Elixir files, ~667,036 LOC, 416 TODOs, 603 sleep calls, 175 String.to_atom, 4 Decimal guards**.

### Quality Gate Enforcement Levels

**Level 1: Pre-Commit Hooks (Local)**
```bash
# Automatically installed via .githooks/pre-commit
# Checks before EVERY commit:
- String.to_atom violations
- Process.sleep in lib/
- Decimal.* in guards
- TODO without ticket reference
- Compilation warnings
```

**Level 2: CI Pipeline (Remote)**
```bash
# GitLab CI job "quality-gates" (must pass)
# Runs on EVERY push:
- Full static analysis scan
- Memory safety audit
- Timing pattern detection
- Guard function validation
- TODO triage verification
- Regression prevention (historical pattern analysis)
- Code reconnaissance (antipattern detection)
```

**Level 3: Merge Request Gates (Blocking)**
```bash
# Cannot merge unless:
- Zero static analysis violations
- Zero compilation warnings
- All Credo checks pass
- Quality score ≥ 95%
```

### Static Analysis Mix Tasks

**Primary Command: `mix quality.gates`**
```bash
# Runs ALL quality checks in sequence
mix quality.gates

# Output:
# ✓ Memory Safety: 0 violations (String.to_atom)
# ✓ Timing Patterns: 0 violations (Process.sleep in lib/)
# ✓ Guard Functions: 0 violations (function calls in guards)
# ✓ TODO Management: 42/50 TODOs (ticket references valid)
# ✓ Regression Prevention: 0 violations (historical pattern analysis)
# ✓ Compilation: 0 warnings
# ✓ Credo: strict mode passed
# ✓ Dialyzer Analysis: 0 warnings
# ✓ Typespec Coverage: 90% coverage
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# ✅ QUALITY GATES: PASSED (Score: 98/100)
```

**Individual Analysis Commands**:

```bash
# Memory Safety Analysis
mix quality.memory_safety
# Detects: String.to_atom, dynamic atom creation
# Reports: File, line number, violation type
# Exits: Non-zero if violations found

# Timing Pattern Analysis
mix quality.timing_patterns
# Detects: Process.sleep, :timer.sleep in lib/
# Allows: Sleep in test/ directories
# Reports: Location, suggested alternatives

# Guard Function Analysis
mix quality.guard_functions
# Detects: Non-BIF function calls in guards
# Validates: Only allowed guard expressions
# Reports: Decimal.* and custom function violations

# TODO Triage Analysis
mix quality.todo_triage
# Detects: TODOs without ticket references
# Validates: Ticket format (PLAT-123, ISSUE-456)
# Reports: File, line, missing classification
# Limits: Max 5 per file, 50 platform-wide

# Regression Prevention Analysis (REVOLUTIONARY - Added 2025-11-09)
mix quality.regression_prevention
# Detects: Historical bad patterns, known problematic code
# Categories: Memory safety, performance, security, quality bypasses, platform violations, TODO debt
# Historical Database: PLAT-2034 (memory leak), PERF-2043 (throughput), QUAL-1987 (quality bypass)
# Enforcement: block_commit (critical patterns), warn_and_track (medium patterns)
# AI-Enhanced: Contextual reasoning with incident history
# Modes: comprehensive (default), critical_only (CI), staged (pre-commit)

# Code Reconnaissance Analysis (REVOLUTIONARY - Added 2025-11-09)
mix quality.reconnaissance
# Detects: God objects, long methods, magic numbers, duplicate code, dead code, feature envy
# AI-Enhanced TODO Generation: Context-rich format with assistance metadata
# Pattern Recognition: 11+ antipattern and code smell types
# Reports: Intelligence reports with remediation roadmaps and ROI analysis
# AIAD Integration: Seamless Claude Code workflow enhancement

# Technical Debt Analysis (STRATEGIC - Added 2025-11-09)
mix quality.tech_debt
# Analyzes: Technical debt accumulation, historical trends, business impact
# Prediction: ML-based debt accumulation forecasting
# ROI Analysis: Cost/benefit for remediation efforts
# Strategic Planning: Sprint allocation and roadmap generation
```

### Pre-Commit Hook Installation

```bash
# Automated setup
./scripts/setup-quality-gates.sh

# Manual setup
cp .githooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

# Pre-commit checks (runs on git commit):
# 1. Staged files static analysis
# 2. String.to_atom detection
# 3. Process.sleep in lib/ detection
# 4. TODO format validation
# 5. Regression prevention (historical pattern blocking)
# 6. Quick compilation check
```

**Pre-commit Hook Content** (`.githooks/pre-commit`):
```bash
#!/bin/bash
set -e

echo "🔍 Running quality gates on staged files..."

# Get staged Elixir files
STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep '\.exs\?$' || true)

if [ -z "$STAGED_FILES" ]; then
  echo "✓ No Elixir files staged"
  exit 0
fi

# Memory safety check
echo "Checking memory safety (String.to_atom)..."
if echo "$STAGED_FILES" | xargs grep -n "String\.to_atom(" | grep -v "^test/\|^config/"; then
  echo "❌ VIOLATION: String.to_atom found in production code"
  echo "Use String.to_existing_atom/1 with whitelist instead"
  exit 1
fi

# Timing pattern check
echo "Checking timing patterns (Process.sleep)..."
if echo "$STAGED_FILES" | xargs grep -n "Process\.sleep\|:timer\.sleep" | grep "^lib/"; then
  echo "❌ VIOLATION: Process.sleep found in lib/"
  echo "Use Process.send_after/3 or proper schedulers instead"
  exit 1
fi

# Guard function check
echo "Checking guard functions..."
if echo "$STAGED_FILES" | xargs grep -n "when.*Decimal\.\|when.*MyModule\."; then
  echo "⚠️  WARNING: Potential function call in guard detected"
  echo "Verify only BIFs are used in guard clauses"
fi

# TODO format check
echo "Checking TODO format..."
if echo "$STAGED_FILES" | xargs grep -n "# TODO[^(]" | grep "^lib/"; then
  echo "❌ VIOLATION: TODO without ticket reference found"
  echo "Format: # TODO(TICKET-123): Description [priority:level]"
  exit 1
fi

# Quick compilation check
echo "Running quick compilation check..."
mix compile --warnings-as-errors --force || {
  echo "❌ COMPILATION FAILED: Fix warnings before committing"
  exit 1
}

echo "✅ All quality gates passed"
exit 0
```

### CI/CD Pipeline Integration

**GitLab CI Configuration** (`.gitlab-ci.yml` or GitHub Actions):

```yaml
quality-gates:
  stage: test
  script:
    - mix deps.get
    - mix compile --warnings-as-errors --force
    - mix credo --strict
    - mix quality.gates
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
    - if: '$CI_COMMIT_BRANCH == "main"'
    - if: '$CI_COMMIT_BRANCH == "develop"'
  allow_failure: false  # BLOCKING

static-analysis:
  stage: test
  script:
    - mix quality.memory_safety
    - mix quality.timing_patterns
    - mix quality.guard_functions
    - mix quality.todo_triage
  artifacts:
    reports:
      junit: _build/test/quality-report.xml
    paths:
      - quality-violations.json
  allow_failure: false  # BLOCKING
```

### Quality Metrics Monitoring

**Real-time Dashboard**: `http://localhost:4000/admin/quality-metrics`

**Tracked Metrics**:
- Memory safety violations trend
- Timing pattern violations over time
- Guard function complexity score
- TODO count and age distribution
- Quality gate pass/fail rate
- Platform-wide quality score

**Automated Alerts**:
- Slack notification on quality gate failure
- Email alert when TODO count > 50
- PagerDuty escalation on critical violations

### Violation Response Protocol

**When Quality Gates Fail**:

1. **Local Development**:
   ```bash
   # Pre-commit hook blocks commit
   git status  # See what triggered violation
   # Fix violation immediately
   git add <fixed-files>
   git commit  # Re-runs quality gates
   ```

2. **CI Pipeline**:
   ```bash
   # Pipeline job fails → check artifacts
   # Download quality-violations.json
   # Review violations report
   # Fix all violations
   # Push fixes → re-run pipeline
   ```

3. **Merge Request**:
   ```bash
   # MR blocked until quality gates pass
   # Reviewer cannot override
   # Must fix violations to merge
   ```

### Whitelist Management

**Location**: `config/quality_gates_whitelist.exs`

```elixir
# Whitelisted String.to_atom locations
config :quality_gates, :atom_whitelist, [
  "config/**/*.exs",
  "test/support/**/*.ex",
  "priv/repo/migrations/**/*.exs"
]

# Whitelisted Process.sleep locations
config :quality_gates, :sleep_whitelist, [
  "test/**/*_test.exs"
]

# Allowed guard functions (BIFs only)
config :quality_gates, :guard_whitelist, [
  ~r/when is_atom\(/,
  ~r/when is_binary\(/,
  ~r/when byte_size\(/,
  # ... standard library BIFs only
]
```

### Reporting and Metrics

**Weekly Quality Report**:
```bash
# Generated every Monday
mix quality.weekly_report

# Output: quality-report-YYYY-MM-DD.md
## Weekly Quality Report - 2025-10-19

### Summary
- Quality Score: 97/100 (+2 from last week)
- Violations Fixed: 23
- New Violations: 3
- TODO Reduction: -12 (-22%)

### Top Violations
1. String.to_atom: 2 instances (apps/prismatic_web/lib/foo.ex)
2. Process.sleep: 1 instance (apps/prismatic/lib/bar.ex)

### Recommendations
- Focus on apps/prismatic_web atom safety
- Refactor retry logic in bar.ex
```

**Quality Score Calculation**:
```
Quality Score = 100 - (
  (memory_violations × 10) +
  (timing_violations × 5) +
  (guard_violations × 8) +
  (todo_violations × 2)
)

Target: ≥ 95/100 (Excellent)
Minimum: ≥ 80/100 (Acceptable)
```

### Continuous Improvement

**Monthly Quality Audit**:
- Review all whitelisted violations
- Remove obsolete whitelist entries
- Update quality gate rules based on new patterns
- Refactor legacy code to meet current standards

**Agent Integration**:
- `quality-gates-specialist` agent monitors violations
- Auto-creates issues for repeated violations
- Suggests refactoring patterns for common issues
- Coordinates with other agents for fixes

## Architecture

**Philosophy**: [Streamlined Architecture](https://korczis.medium.com/the-benefits-of-streamlined-architecture-why-its-crucial-for-long-term-growth-46f127b10301) - future-proofing, reduced coupling, scalability

**Stack**:
- Backend: Elixir 1.19+, Phoenix (umbrella), Rust-inspired traits, GenStage/Flow/Broadway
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
