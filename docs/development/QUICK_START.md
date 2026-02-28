# Prismatic Platform - Quick Start Guide

**Get productive in 30 minutes** 🚀

**Last Updated**: 2025-10-30

---

## Prerequisites (5 minutes)

### Required Software

- **Elixir**: 1.15+ (with Erlang/OTP 26+)
- **PostgreSQL**: 17.6+
- **Node.js**: 18+ (for asset compilation)
- **Git**: For version control

### Quick Install (macOS)

```bash
# Install Homebrew (if not installed)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install prerequisites
brew install elixir postgresql@17 node git

# Start PostgreSQL
brew services start postgresql@17
```

### Quick Install (Linux - Ubuntu/Debian)

```bash
# Add Erlang Solutions repository
wget https://packages.erlang-solutions.com/erlang-solutions_2.0_all.deb
sudo dpkg -i erlang-solutions_2.0_all.deb
sudo apt-get update

# Install prerequisites
sudo apt-get install -y elixir postgresql nodejs npm git

# Start PostgreSQL
sudo systemctl start postgresql
sudo systemctl enable postgresql
```

---

## Initial Setup (10 minutes)

### 1. Clone and Setup

```bash
# Clone repository
git clone https://gitlab.com/your-org/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix deps.get

# Install Node.js dependencies for assets
cd apps/prismatic_web/assets && npm install && cd ../../..
```

### 2. Database Setup

```bash
# Create database
mix ecto.create

# Run migrations
mix ecto.migrate

# Load seed data (optional)
mix run priv/repo/seeds.exs
```

### 3. Compile Assets

```bash
# Build frontend assets
mix assets.build

# Or for development with live reload
mix assets.watch &
```

### 4. Start the Server

```bash
# Start Phoenix server
iex -S mix phx.server

# Server will be available at: http://localhost:4000
```

**✅ Success!** You should see:
```
[info] Running PrismaticWeb.Endpoint with Bandit 1.x
[info] Access PrismaticWeb.Endpoint at http://localhost:4000
```

---

## Your First 15 Minutes

### Explore the Platform

**1. Open http://localhost:4000**
- Landing page with platform overview
- Quick navigation to all features

**2. Check the Dashboard** (http://localhost:4000/dashboard)
- Real-time system metrics
- Operations per second
- Active adapters status

**3. View Agent Registry** (http://localhost:4000/agents)
- 178 specialized agents loaded
- Agent capabilities and status

**4. Explore Documentation** (http://localhost:4000/docs)
- API documentation
- Agent system guide
- Architecture overview

### Essential Commands Cheat Sheet

```bash
# Development
mix phx.server              # Start server
iex -S mix phx.server       # Start with interactive shell
mix test                    # Run all tests
mix test --only quick       # Run quick tests only

# Code Quality
mix compile --warnings-as-errors  # Compile with strict warnings
mix credo --strict                # Run code quality checks
mix format                         # Auto-format code
mix quality.gates                  # Run all quality gates

# Database
mix ecto.migrate           # Run pending migrations
mix ecto.rollback          # Rollback last migration
mix ecto.reset             # Drop, create, migrate (⚠️ destroys data)

# Agents
mix agents.list            # List all agents
mix agents.status          # Agent system health

# Assets
mix assets.build           # Build frontend assets
mix assets.watch           # Watch for asset changes
```

---

## Your First Feature (5 minutes)

### Example: Add a Simple LiveView Page

**1. Create the LiveView file**:

```elixir
# apps/prismatic_web/lib/prismatic_web/live/hello_live.ex
defmodule PrismaticWeb.HelloLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :message, "Hello from Prismatic!")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-8">
      <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
        {<%= @message %>}
      </h1>
      <button
        phx-click="greet"
        class="mt-4 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700"
      >
        Click Me!
      </button>
    </div>
    """
  end

  @impl true
  def handle_event("greet", _params, socket) do
    {:noreply, assign(socket, :message, "Button clicked at #{DateTime.utc_now()}")}
  end
end
```

**2. Add route**:

```elixir
# apps/prismatic_web/lib/prismatic_web/router.ex

# Add this line in the :browser scope
live "/hello", HelloLive
```

**3. Visit http://localhost:4000/hello**

**✅ Success!** You've created your first LiveView page with real-time interactivity.

---

## Testing Your Changes

### Run Tests

```bash
# Run all tests
mix test

# Run specific test file
mix test apps/prismatic_web/test/prismatic_web/live/hello_live_test.exs

# Run tests with pattern
mix test --only feature:hello

# Run with coverage
mix test --cover
```

### Write a Simple Test

```elixir
# apps/prismatic_web/test/prismatic_web/live/hello_live_test.exs
defmodule PrismaticWeb.HelloLiveTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  test "displays initial message", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/hello")

    assert html =~ "Hello from Prismatic!"
  end

  test "updates message on button click", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/hello")

    # Click the button
    view |> element("button", "Click Me!") |> render_click()

    # Check message updated
    assert render(view) =~ "Button clicked at"
  end
end
```

### Quality Checks Before Committing

```bash
# 1. Format code
mix format

# 2. Check compilation
mix compile --warnings-as-errors --force

# 3. Run Credo
mix credo --strict

# 4. Run tests
mix test

# 5. Run quality gates
mix quality.gates
```

**✅ All green?** You're ready to commit!

---

## Agent System Basics

### What are Agents?

Agents are specialized AI assistants that help with specific tasks:
- **Supreme Coordinators**: Multi-domain coordination
- **Domain Specialists**: Phoenix LiveView, Database, Elixir Core, etc.
- **Tactical Squads**: Focused execution teams

### Using Agents

**Via Slash Commands** (in Claude Code):
```
/supreme_coordinator           # Platform-wide coordination
/phoenix_liveview_specialist   # LiveView development
/database_core_specialist      # Database operations
/elixir_core_specialist       # Elixir language expertise
```

**Via MCP API**:
```bash
# Check agent status
curl http://localhost:4000/api/mcp/state

# Execute agent task
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{
    "agent": "supreme-coordinator",
    "task": "coordinate_feature",
    "params": {"feature": "new_dashboard"}
  }'
```

**Via iex**:
```elixir
# Load and execute agent
Prismatic.Agents.execute("hit-and-run-specialist", %{
  task: "eliminate_warnings",
  target: "apps/prismatic_web"
})
```

---

## Project Structure

```
prismatic-platform/
├── apps/                       # Umbrella applications
│   ├── prismatic/              # Core application
│   ├── prismatic_web/          # Phoenix web interface
│   ├── prismatic_storage_*/    # Storage adapters
│   ├── prismatic_crawler/      # Web crawling
│   └── ...                     # Other domain apps
├── config/                     # Configuration files
│   ├── config.exs              # Base config
│   ├── dev.exs                 # Development
│   ├── test.exs                # Testing
│   └── prod.exs                # Production
├── .claude/                    # Documentation & agents
│   ├── AGENT_REGISTRY.md       # 178 agent specs
│   ├── KNOWLEDGE_INDEX.md      # 850+ docs
│   └── commands/               # Slash commands
├── CLAUDE.md                   # Main project guide
├── OPERATIONS_GUIDE.md         # Operations manual
├── QUICK_START.md              # This file
└── TROUBLESHOOTING.md          # Troubleshooting guide
```

---

## Common Workflows

### Adding a New LiveView Page

1. Create LiveView module in `apps/prismatic_web/lib/prismatic_web/live/`
2. Add route in `apps/prismatic_web/lib/prismatic_web/router.ex`
3. Write tests in `apps/prismatic_web/test/prismatic_web/live/`
4. Run quality checks (`mix format`, `mix credo`, `mix test`)
5. Commit and push

### Adding a Database Table

1. Generate migration: `mix ecto.gen.migration add_users_table`
2. Edit migration in `apps/prismatic/priv/repo/migrations/`
3. Run migration: `mix ecto.migrate`
4. Create schema in `apps/prismatic/lib/prismatic/`
5. Write tests
6. Run quality checks

### Adding a New Agent

1. Create agent spec in `.claude/agents/`
2. Define agent capabilities and authority
3. Register in `AGENT_REGISTRY.md`
4. Test agent coordination via MCP
5. Document usage patterns

---

## Troubleshooting Quick Fixes

### Server won't start

```bash
# Check if port 4000 is in use
lsof -i :4000

# Kill process using port
kill -9 <PID>

# Or use different port
PORT=4001 mix phx.server
```

### Compilation errors

```bash
# Clean rebuild
mix clean
mix deps.get
mix compile --force
```

### Database connection failed

```bash
# Check PostgreSQL is running
pg_isready -U postgres

# Restart PostgreSQL
brew services restart postgresql@17  # macOS
sudo systemctl restart postgresql    # Linux
```

### Assets not loading

```bash
# Rebuild assets
cd apps/prismatic_web/assets
npm install
cd ../../..
mix assets.build
```

---

## Next Steps

### Explore Features

- **Dashboard**: http://localhost:4000/dashboard
- **System Health**: http://localhost:4000/system/cpu
- **Analytics**: http://localhost:4000/analytics/operations
- **Investigations**: http://localhost:4000/investigations
- **Agent Registry**: http://localhost:4000/agents

### Read Documentation

- **Main Guide**: CLAUDE.md (project overview)
- **Operations**: OPERATIONS_GUIDE.md (server management)
- **Architecture**: .claude/KNOWLEDGE_INDEX.md (850+ docs)
- **Agents**: .claude/AGENT_REGISTRY.md (178 agents)
- **Troubleshooting**: TROUBLESHOOTING.md (common issues)

### Join Development

1. **Read CLAUDE.md** - Understand the project vision
2. **Explore the codebase** - Start with apps/prismatic_web/
3. **Pick a task** - Check .claude/todos/ for ideas
4. **Use agents** - /supreme_coordinator for complex tasks
5. **Ask for help** - ops@prismatic.internal

---

## Cheat Sheet

### Most Used Commands

```bash
# Start development
iex -S mix phx.server

# Run tests
mix test

# Code quality
mix format && mix credo --strict && mix quality.gates

# Database
mix ecto.migrate
mix ecto.rollback

# Build assets
mix assets.build

# Clean rebuild
mix clean && mix deps.get && mix compile

# View logs
tail -f log/dev.log

# Agent coordination
curl http://localhost:4000/api/mcp/state
```

### Most Used URLs

```
Main Dashboard:     http://localhost:4000/dashboard
System CPU:         http://localhost:4000/system/cpu
System Memory:      http://localhost:4000/system/memory
Analytics:          http://localhost:4000/analytics/operations
Agents:             http://localhost:4000/agents
API Health:         http://localhost:4000/api/health
```

### Most Used Agents

```
/supreme_coordinator              # Platform-wide coordination
/phoenix_liveview_specialist      # LiveView development
/database_core_specialist         # Database operations
/hit_and_run_specialist          # Quick fixes and optimizations
/qa_review_specialist            # Quality assurance
```

---

## Getting Help

### Resources

- **Documentation**: .claude/KNOWLEDGE_INDEX.md (850+ docs)
- **Operations Guide**: OPERATIONS_GUIDE.md
- **Troubleshooting**: TROUBLESHOOTING.md
- **Agent Registry**: .claude/AGENT_REGISTRY.md

### Support Channels

- **Platform Ops**: ops@prismatic.internal
- **Database Team**: db@prismatic.internal
- **Agent System**: agents@prismatic.internal

### Emergency

- **Critical Issues**: See OPERATIONS_GUIDE.md → Emergency Procedures
- **Agent Coordination**: /supreme_coordinator for complex issues

---

**🎉 Congratulations!** You're now ready to be productive with the Prismatic Platform.

**Happy coding!** 🚀

---

**End of Quick Start Guide**

For more details, see:
- CLAUDE.md (complete project overview)
- OPERATIONS_GUIDE.md (operational procedures)
- TROUBLESHOOTING.md (detailed troubleshooting)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
