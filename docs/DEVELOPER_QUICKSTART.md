# Prismatic Platform - Developer Quickstart Guide

**Version**: 1.0.0
**Last Updated**: 2025-12-22
**Target Audience**: New developers joining the platform

---

## Welcome

Welcome to Prismatic Platform! This guide will get you productive within 30 minutes.

### What is Prismatic?

Prismatic is an AI-assisted development platform with:
- **350 AIAD agents** for automated development tasks
- **173 slash commands** for rapid development
- **100/100 quality score** with zero technical debt
- **47 umbrella apps** organized in a monorepo
- **1.79M+ lines of Elixir code**

---

## Quick Setup (5 minutes)

### Prerequisites

```bash
# Required versions
elixir --version   # Elixir 1.19+
erlang -v          # OTP 27+
node --version     # Node 20+
git --version      # Git 2.40+
```

### Clone and Setup

```bash
# Clone the repository
git clone git@github.com:korczis/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix setup

# Compile (should have 0 warnings)
mix compile --warnings-as-errors

# Verify quality gates
mix quality.gates
```

### Database Setup

```bash
# Start PostgreSQL and Redis
docker-compose up -d postgres redis

# Create and migrate database
mix ecto.setup
```

### Run Development Server

```bash
# Start Phoenix with hot reload
iex -S mix phx.server

# Or use the development script
./scripts/dev-server.sh
```

Access the platform at: `http://localhost:4000`

---

## Essential Commands (5 minutes)

### Development Workflow

| Command | Description | Usage |
|---------|-------------|-------|
| `/orchestrate` | AI-powered task routing | "implement feature X" |
| `/code` | Generate code | "create a new GenServer" |
| `/fix` | Fix issues | "fix compilation errors" |
| `/test` | Run/generate tests | "add tests for module X" |
| `/refactor` | Improve code | "optimize performance" |

### Quality Assurance

```bash
# Run all quality checks
mix quality.gates

# Fast quality check
mix quality

# Run tests with coverage
mix test --cover

# Credo analysis
mix credo --strict
```

### Useful Mix Tasks

```bash
# List umbrella apps
mix apps

# Explore codebase (O(1) performance)
mix git_trees list apps/prismatic/lib
mix git_trees find "controller.*\.ex$"
mix git_trees count

# Session context management
mix session.debrief
mix session.compress
```

---

## Project Structure (10 minutes)

### Umbrella Organization

```
prismatic-platform/
├── apps/                      # 47 umbrella applications
│   ├── prismatic/            # Core API and coordination
│   ├── prismatic_web/        # Phoenix LiveView frontend
│   ├── prismatic_agents/     # 350 agent runtime
│   ├── prismatic_mcp/        # MCP Gateway (multi-Claude)
│   ├── prismatic_storage_*/  # Storage adapters (ETS, Ecto, etc.)
│   ├── prismatic_osint_*/    # OSINT domain apps
│   └── ...
├── .aiad/                    # AI-Assisted Development standard
│   ├── agents/               # Agent specifications
│   ├── commands/             # Command definitions
│   ├── workflows/            # Automation workflows
│   └── pipelines/            # Multi-step pipelines
├── .claude/                  # Claude Code configuration
│   ├── session-context/      # Session history
│   ├── reports/              # Generated reports
│   └── workflows/            # Claude workflows
├── docs/                     # Documentation
├── scripts/                  # Shell utilities (128 scripts)
└── config/                   # Configuration
```

### Key Applications

| App | Purpose | Entry Point |
|-----|---------|-------------|
| `prismatic` | Core coordination | `Prismatic` |
| `prismatic_web` | Web interface | `PrismaticWeb` |
| `prismatic_agents` | Agent runtime | `PrismaticAgents` |
| `prismatic_mcp` | MCP Gateway | `Prismatic.MCP.Client` |
| `prismatic_storage` | Storage facade | `PrismaticStorage` |
| `prismatic_osint_core` | OSINT framework | `PrismaticOsintCore` |

### Finding Code

```bash
# Use git-trees for O(1) lookups (MANDATORY)
mix git_trees find "user.*controller"
mix git_trees elixir | grep osint

# Search file contents
mix grep "def handle_call" apps/prismatic/

# List modules in an app
mix git_trees list apps/prismatic_web/lib
```

---

## Agent System (5 minutes)

### Using Agents

Agents are AI specialists that handle specific tasks. Access them via slash commands:

```
/orchestrate "implement visitor tracking feature"
# System routes to: code-specialist, test-specialist, doc-specialist

/code "create GenServer for rate limiting"
# Routes to: elixir-core-specialist

/investigate "find public information about company X"
# Routes to: osint-specialist, ghost-recon
```

### Agent Categories (350 total)

| Category | Count | Key Agents |
|----------|-------|------------|
| Development | 45 | `code-specialist`, `elixir-core-specialist` |
| Testing | 62 | `qa-testing-specialist`, `coverage-enforcement-supreme` |
| OSINT | 42 | `ghost-recon`, `navy-seal`, `delta-force` |
| Architecture | 25 | `architect-specialist`, `strategic-command` |
| Quality | 38 | `quality-assurance-specialist`, `credo-specialist` |

### Custom Agent Deployment

```elixir
# Deploy an agent
PrismaticAgents.deploy(:code_specialist, %{
  task: "implement feature",
  context: %{files: ["lib/my_module.ex"]}
})

# List available agents
PrismaticAgents.list_agents()

# Get agent capabilities
PrismaticAgents.describe_agent(:ghost_recon)
```

---

## Quality Standards (5 minutes)

### Mandatory Requirements

All code MUST pass these gates before merge:

```bash
# 1. Zero compilation warnings
mix compile --warnings-as-errors --force

# 2. Zero Credo violations
mix credo --strict

# 3. All tests passing
mix test

# 4. Quality gates pass
mix quality.gates
```

### Code Style

- **Indentation**: 2 spaces
- **Line Length**: 100 characters max
- **Documentation**: Required for all public functions
- **Typespecs**: Required for all public functions

### Pre-commit Hooks

Pre-commit hooks automatically run:
1. Compilation check
2. Credo analysis
3. Quality gates
4. Test suite (affected files)

---

## MCP System (5 minutes)

### What is MCP?

Model Context Protocol enables coordination between multiple Claude instances and agents.

### Key Capabilities

```elixir
# Execute a tool
{:ok, result} = Prismatic.MCP.Client.execute_tool("search", %{query: "test"})

# Use blackboard for shared state
Prismatic.MCP.Blackboard.put("investigation", "findings", data)
{:ok, data} = Prismatic.MCP.Blackboard.get("investigation", "findings")

# Multi-agent cooperation
{:ok, session} = PrismaticMcp.Cooperation.init_session(%{
  agents: ["analyst", "researcher"],
  turn_order: :round_robin
})
```

### Available Tools (52+)

| Category | Examples |
|----------|----------|
| Session | `session.debrief`, `session.load_latest` |
| Blackboard | `blackboard_put`, `blackboard_query` |
| SEADF | `seadf_evolve`, `seadf_heal` |
| Reload | `reload_agents`, `reload_all` |

---

## Session Context (5 minutes)

### Automatic Debrief

On every session start, Claude Code automatically:
1. Loads latest session context
2. Generates 200-300 word debrief
3. Shows achievements and platform state
4. Recommends 3-5 next steps

### Manual Context Management

```bash
# Generate debrief
mix session.debrief

# Compress old sessions
mix session.compress --level 2

# Search sessions
mix session.search "OSINT"
```

### Session Files

Sessions are stored in `.claude/session-context/`:
```
.claude/session-context/
├── LATEST_SESSION.md              # Current state pointer
├── 2025-12-22-charlie-squad-dx-excellence-checkpoint.md
├── 2025-12-21-mcp-ir-pvm-integration-session.md
└── ...
```

---

## Common Workflows

### Adding a New Feature

```bash
# 1. Create feature branch
git checkout -b feature/my-feature

# 2. Use orchestrator for implementation
/orchestrate "implement my-feature with tests"

# 3. Run quality checks
mix quality.gates

# 4. Commit and push
git add . && git commit -m "feat: implement my-feature"
git push -u origin feature/my-feature

# 5. Create PR
/create-pr
```

### Fixing a Bug

```bash
# 1. Identify the issue
/investigate "bug: X is not working"

# 2. Create fix branch
git checkout -b fix/bug-description

# 3. Fix with agent assistance
/fix "resolve the identified bug"

# 4. Add regression test
/test "add test to prevent regression"

# 5. Quality check and commit
mix quality.gates
git commit -m "fix: resolve bug X"
```

### Running OSINT Investigation

```bash
# 1. Start investigation
/investigate "gather information about target company"

# 2. Use specialized agents
/ghost-recon "deep dive into public records"
/email-osint "find email patterns"

# 3. Generate report
/report "compile findings into report"
```

---

## Troubleshooting

### Common Issues

**Compilation warnings**
```bash
# Force recompile
mix compile --force
# Check specific app
mix compile apps/problematic_app
```

**Tests failing**
```bash
# Run specific test
mix test test/specific_test.exs:42
# Run with verbose output
mix test --trace
```

**Quality gates failing**
```bash
# Check which gate failed
mix quality.gates --verbose
# Auto-fix Credo issues
mix credo gen.config
```

**MCP not responding**
```bash
# Check MCP status
iex> Prismatic.MCP.Discovery.list_instances()
# Restart MCP
iex> Supervisor.restart_child(Prismatic.MCP.Supervisor, Prismatic.MCP.Server)
```

---

## Getting Help

### Documentation

| Resource | Path |
|----------|------|
| Main CLAUDE.md | `CLAUDE.md` |
| Agent Registry | `.claude/AGENT_REGISTRY.md` |
| Command Registry | `.claude/COMMAND_REGISTRY.md` |
| Knowledge Index | `.claude/KNOWLEDGE_INDEX.md` |
| App Guides | `apps/*/CLAUDE.md` |

### Support Channels

1. **Ask Claude**: Use `/explain` for any question
2. **Session Context**: Check `.claude/session-context/` for history
3. **Workflows**: See `.claude/workflows/` for automation
4. **Scripts**: See `scripts/` for utilities

---

## Next Steps

1. **Explore the codebase**: `mix git_trees list apps/`
2. **Run the test suite**: `mix test`
3. **Try the orchestrator**: `/orchestrate "explore this codebase"`
4. **Read app-specific guides**: `apps/*/CLAUDE.md`
5. **Check recent sessions**: `.claude/session-context/LATEST_SESSION.md`

---

**Welcome to the team!**

*For questions, use `/explain` or check the [Knowledge Index](.claude/KNOWLEDGE_INDEX.md).*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
