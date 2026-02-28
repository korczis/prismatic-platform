# 🚀 Prismatic Platform - 5-Minute Quickstart

Get the Prismatic Platform running locally in **under 5 minutes**.

---

## Prerequisites

- **Elixir** 1.15+ and **Erlang** 26+
- **PostgreSQL** 14+
- **Node.js** 18+ (for assets)
- **Git**

---

## Step 1: Clone & Setup (2 min)

```bash
# Clone repository
git clone https://github.com/korczis/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix deps.get
cd apps/prismatic_web/assets && npm install && cd ../../..

# Setup database
mix ecto.setup
```

**Expected Output**: Database created, migrations run, seeds loaded.

---

## Step 2: Start Server (1 min)

```bash
# Start Phoenix server
mix phx.server
```

**Server Ready When You See**:
```
[info] Running PrismaticWeb.Endpoint with Bandit 1.x.x at 127.0.0.1:4000 (http)
[info] Access PrismaticWeb.Endpoint at http://localhost:4000
```

---

## Step 3: Verify Installation (2 min)

### Open Web Interface

```bash
open http://localhost:4000
```

### Key Routes to Test

1. **Landing Page**: `http://localhost:4000/`
   - Should display feature overview and navigation

2. **Main Dashboard**: `http://localhost:4000/dashboard`
   - Real-time system metrics
   - Chart.js visualizations
   - Operations per second

3. **Queue Dashboard**: `http://localhost:4000/queue/dashboard`
   - Prompt execution history (A1: Replay)
   - Real-time status updates
   - ETS cache stats

4. **System Health**: `http://localhost:4000/system/cpu`
   - CPU usage graphs
   - Memory monitoring
   - Storage metrics

---

## Step 4: Run Your First Prompt (Optional)

### Via Prompt IDE

1. Navigate to: `http://localhost:4000/prompt-ide`
2. Enter a prompt: `"Hello, Prismatic!"`
3. Select client: `local` (or `claude` with API key)
4. Click "Run"
5. Watch execution in Queue Dashboard

### Via IEx Console

```elixir
# Start IEx with Phoenix
iex -S mix phx.server

# Enqueue a prompt
{:ok, uuid} = Prismatic.Prompts.PromptQueue.enqueue(%{
  source: "quickstart",
  client: "local",
  payload: %{"prompt" => "Hello, Prismatic!"}
})

# Check history
Prismatic.Prompts.PromptQueue.history(limit: 5)

# View stats
Prismatic.Prompts.PromptQueue.stats()
```

---

## Troubleshooting

### Database Connection Issues

**Error**: `** (Postgrex.Error) connection not available`

**Fix**:
```bash
# Check Postgres is running
psql -U postgres -l

# Update database config
# Edit: config/dev.exs
config :prismatic, Prismatic.Repo,
  username: "your_username",
  password: "your_password",
  hostname: "localhost",
  database: "prismatic_dev"
```

---

### Port Already in Use

**Error**: `** (RuntimeError) Could not start endpoint on port 4000`

**Fix**:
```bash
# Kill process on port 4000
lsof -ti:4000 | xargs kill -9

# Or change port in config/dev.exs
config :prismatic_web, PrismaticWeb.Endpoint,
  http: [port: 4001]
```

---

### Asset Build Failures

**Error**: `npm ERR! code ENOENT`

**Fix**:
```bash
cd apps/prismatic_web/assets
rm -rf node_modules package-lock.json
npm install
cd ../../..
mix phx.server
```

---

## Next Steps

### 1. Explore Features

- **System Monitoring**: `/system/cpu`, `/system/memory`, `/system/storage`
- **Analytics**: `/analytics/operations`, `/analytics/latency`
- **Investigations**: `/investigations` - Triple-verified intelligence reports
- **Agents**: `/agents` - 180+ AI agents for multi-domain operations

### 2. Configure LLM Providers

**Local LLM (Ollama)**:
```bash
# Install Ollama
brew install ollama

# Start Ollama server
ollama serve

# Pull model
ollama pull llama3.2

# Test in Prismatic
# Settings → LLM Providers → Add Ollama
# URL: http://localhost:11434
# Model: llama3.2
```

**Claude (Anthropic)**:
```bash
# Set API key
export ANTHROPIC_API_KEY="sk-ant-..."

# Restart server
mix phx.server

# Settings → LLM Providers → Add Claude
# Model: claude-3-5-sonnet-20241022
```

---

### 3. Run Tests

```bash
# Run all tests
mix test

# Run specific test
mix test apps/prismatic/test/prismatic/prompts/prompt_queue_test.exs

# Run with coverage
mix test --cover
```

---

### 4. Development Workflow

**Auto-Reload (Already Enabled)**:
- Edit Elixir files → auto-recompile
- Edit templates → live reload
- Edit CSS/JS → hot module replacement

**Code Quality**:
```bash
# Format code
mix format

# Check warnings
mix compile --warnings-as-errors --force

# Run Credo
mix credo --strict

# Static analysis gates
mix quality.gates
```

---

## Architecture Overview

```
Prismatic Platform (Umbrella App)
├── apps/prismatic/              # Core business logic
│   ├── LLM orchestration        # Multi-provider LLM client
│   ├── Prompt Queue             # Durable execution queue
│   ├── Agent coordination       # Multi-agent systems
│   ├── OSINT sources            # 27K+ intelligence sources
│   └── Storage abstraction      # Unified storage API
│
├── apps/prismatic_web/          # Phoenix LiveView UI
│   ├── Real-time dashboards     # Chart.js + Flowbite
│   ├── Queue monitoring         # A1: Replay feature
│   ├── System health            # CPU/Memory/Storage
│   └── Analytics                # BI patterns
│
├── apps/prismatic_storage_*/    # Storage adapters
│   ├── ETS (in-memory)
│   ├── Ecto (PostgreSQL)
│   ├── Meilisearch (search)
│   └── KuzuDB (graph)
│
└── apps/prismatic_agents/       # 180+ AI agents
    ├── OSINT specialists
    ├── Legal intelligence
    ├── Financial analysis
    └── Security operations
```

---

## Performance Expectations

| Metric | Target | Typical |
|--------|--------|---------|
| Server startup | <10s | ~5-7s |
| Page load (dashboard) | <500ms | ~200-300ms |
| Queue enqueue latency | <25ms | ~15-20ms |
| History retrieval (50 items) | <10ms | ~5-8ms |
| Chart refresh rate | 2s | 2s |

---

## Support & Resources

### Documentation
- **Main Docs**: [CLAUDE.md](./CLAUDE.md)
- **Web Interface**: [apps/prismatic_web/CLAUDE.md](./apps/prismatic_web/CLAUDE.md)
- **Core Logic**: [apps/prismatic/CLAUDE.md](./apps/prismatic/CLAUDE.md)
- **Agent Registry**: [.claude/AGENT_REGISTRY.md](./.claude/AGENT_REGISTRY.md)
- **Knowledge Index**: [.claude/KNOWLEDGE_INDEX.md](./.claude/KNOWLEDGE_INDEX.md)

### Development Guides
- **Hot Code Swapping**: [apps/prismatic/HOT_SWAP_DEMO.md](./apps/prismatic/HOT_SWAP_DEMO.md)
- **MCP Protocol**: [.claude/mcp/MCP-USAGE-GUIDE.md](./.claude/mcp/MCP-USAGE-GUIDE.md)
- **Self-Development Workflow**: [.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md](./.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)

### Issue Reporting
- **GitHub Issues**: https://github.com/korczis/prismatic-platform/issues
- **Bug Template**: Include server logs, browser console, and steps to reproduce

---

## Success Checklist

- ✅ Server starts without errors
- ✅ Landing page loads at `http://localhost:4000`
- ✅ Dashboard displays real-time metrics
- ✅ Queue dashboard shows execution history
- ✅ Tests pass: `mix test`
- ✅ No compilation warnings: `mix compile --warnings-as-errors`

**Total Time**: 3-5 minutes ⏱️

**Next**: Explore [Mycelial Unlock Plan](./.prismatic/output/mycelial_unlock_plan/README.md) for roadmap

---

_Generated: 2025-10-29 | Prismatic Platform v0.1.0 | Node E1: Docs + CI_

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
