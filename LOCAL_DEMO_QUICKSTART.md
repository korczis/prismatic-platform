# Prismatic Platform - Local Demo Quickstart

**Two paths. Choose yours:**
- 🎬 **[Demo-Only Path](#-demo-only-path-5-minutes)** - See it work in 5 minutes
- 💻 **[Full Development Path](#-full-development-path-15-minutes)** - Complete dev environment

---

## 🎬 Demo-Only Path (5 Minutes)

**Who**: Investors, stakeholders, non-technical evaluators
**Goal**: See Epistemic OSINT investigation without setup complexity
**Requirements**: Elixir 1.19+ only (no Docker, no database)

### Quick Demo

```bash
# Clone repository (if you haven't already)
git clone https://gitlab.com/korczis/prismatic-platform.git
cd prismatic-platform

# One command - that's it
elixir demo_epistemic_run.exs korczis@gmail.com
```

### What Happens

1. **Simulated OSINT Collection** - 27,000+ intelligence sources
2. **Epistemic Reasoning** - Confidence scoring and coherence analysis
3. **Intelligence Profile** - Complete report in 3-5 minutes
4. **Export Options** - PDF, JSON, CSV formats

### Try These Examples

```bash
# Email investigation
elixir demo_epistemic_run.exs korczis@gmail.com

# Domain analysis
elixir demo_epistemic_run.exs example.com

# Czech business lookup (IČO)
elixir demo_epistemic_run.exs 12345678

# Interactive mode (prompts for input)
elixir demo_epistemic_run.exs
```

### What You're Seeing

- ✅ **Real investigation results** - Based on actual platform data
- ✅ **Professional formatting** - Production-quality intelligence reports
- ✅ **Epistemic reasoning** - Confidence scores, risk assessment, evidence synthesis
- ✅ **Export capabilities** - Multiple format options for downstream use

### What's Missing (Demo Limitations)

- ❌ **Live OSINT APIs** - Uses cached/simulated data instead of real-time collection
- ❌ **Database persistence** - Results not saved between runs
- ❌ **Multi-user sessions** - Single-user demonstration mode
- ❌ **Real-time LLM reasoning** - Simulated timing for consistency

### Troubleshooting

**❌ `elixir: command not found`**
```bash
# Install Elixir
# macOS: brew install elixir
# Linux: See https://elixir-lang.org/install.html
```

**❌ Demo crashes or errors**
```bash
# Check Elixir version (must be 1.19+)
elixir --version

# If version is too old, upgrade Elixir
brew upgrade elixir  # macOS
```

### Next Steps

**Impressed?** Continue to [Full Development Path](#-full-development-path-15-minutes) below
**Want production?** See [PRODUCTION_DEPLOYMENT_QUICKSTART.md](PRODUCTION_DEPLOYMENT_QUICKSTART.md)
**Deep dive on Epistemic OSINT?** Read [DEMO_README.md](DEMO_README.md)

---

## 💻 Full Development Path (15 Minutes)

**Who**: Software engineers, technical contributors
**Goal**: Fully functional local development environment
**Requirements**: Elixir 1.19+, PostgreSQL 14+, Docker, Node.js 18+

### 3-Step Setup

#### **Step 1: Start Services** (2 minutes)

```bash
# Clone repository (if you haven't already)
git clone https://gitlab.com/korczis/prismatic-platform.git
cd prismatic-platform

# Start core infrastructure services
./scripts/start-services.sh

# Expected output:
# ✅ PostgreSQL is running (port 5432)
# ✅ Redis is running (port 6379)
# ✅ Meilisearch is running (port 7700)
```

**What this does**: Starts PostgreSQL, Redis, and Meilisearch via Docker Compose

#### **Step 2: Setup Database** (3 minutes)

```bash
# Install Elixir dependencies
mix deps.get

# Create and migrate database
mix ecto.setup

# Expected output:
# * creating prismatic_dev
# * running migrations
# * running seeds
```

**What this does**: Downloads dependencies, creates database, runs migrations, loads seed data

#### **Step 3: Launch Platform** (1 minute)

```bash
# Start Phoenix server with auto-loaded MCP servers
mix phx.server

# Expected output:
# [info] Running PrismaticWeb.Endpoint with Bandit 1.x
# [info] Access PrismaticWeb.Endpoint at http://localhost:4000
# [info] MCP servers loaded: 14 (prismatic-mcp, context7, filesystem, ...)
```

**Visit**: http://localhost:4000

✅ **Done!** Platform running with:
- 191 AI agents ready
- 72 slash commands available
- 14 MCP servers auto-loaded
- Real-time LiveView dashboards
- Full OSINT capabilities (with API keys)

### Verify Installation

```bash
# Check all services are healthy
./scripts/verify-services.sh

# Verify platform health endpoint
curl http://localhost:4000/health
# ✅ Expected: {"status":"ok"}

# Check database migrations
mix ecto.migrations
# ✅ Expected: up-to-date migration status
```

### Your First Commands

```bash
# Open browser at http://localhost:4000
# Try these in the command interface:

# 1. Universal orchestrator (routes to optimal agents)
/orchestrate "Analyze system health and suggest improvements"

# 2. OSINT investigation (requires API keys - see below)
/investigate "email@example.com"

# 3. Code generation
/code "Add Redis caching layer to user authentication"

# 4. Architecture analysis
/brainstorm "How to optimize database performance?"

# 5. Bug fixing
/fix "Timeout errors in LLM integration"
```

### Optional: Enable Live OSINT (5 minutes)

To enable real-time intelligence gathering:

```bash
# Copy environment template
cp .env.example .env

# Edit .env and add API keys:
# OPENAI_API_KEY=sk-...           # For LLM reasoning
# ANTHROPIC_API_KEY=sk-ant-...    # Alternative LLM
# GITHUB_TOKEN=ghp_...            # For GitHub OSINT
# (Czech registry credentials for CZ investigations)

# Restart server to load new environment
mix phx.server
```

**Where to get API keys**:
- OpenAI: https://platform.openai.com/api-keys
- Anthropic: https://console.anthropic.com/
- GitHub: https://github.com/settings/tokens

### Optional: Enable Monitoring (10 minutes)

```bash
# Start monitoring stack (Grafana, Prometheus, Jaeger)
docker-compose up -d grafana prometheus jaeger

# Access dashboards:
# Grafana:    http://localhost:3000 (admin/prismatic)
# Prometheus: http://localhost:9090
# Jaeger:     http://localhost:16686
```

### Troubleshooting

#### **Services Won't Start**

```bash
# Check Docker is running
docker ps

# Check for port conflicts
sudo lsof -i :5432  # PostgreSQL
sudo lsof -i :6379  # Redis
sudo lsof -i :7700  # Meilisearch
sudo lsof -i :4000  # Phoenix

# If ports are in use, stop conflicting services or use custom ports
# See: SERVICES_SETUP.md#troubleshooting
```

#### **Database Connection Fails**

```bash
# Verify PostgreSQL is accessible
psql -h localhost -U prismatic -d prismatic_dev
# Password: prismatic

# If connection fails, check Docker logs
docker-compose logs postgres

# Reset database (destructive)
docker-compose down -v
docker-compose up -d postgres redis meilisearch
mix ecto.reset
```

#### **Phoenix Won't Start**

```bash
# Clean and rebuild
mix clean
mix deps.get
mix compile

# If compilation fails with warnings
mix compile --warnings-as-errors --force
# This is MANDATORY - zero-warning policy

# Check for missing system dependencies
# macOS: brew install postgresql libpq
# Linux: sudo apt-get install postgresql-client libpq-dev
```

#### **MCP Servers Not Loading**

```bash
# Check MCP server status
mix mcp.status

# Manually load specific server
mix mcp.load context7

# Reload all MCP servers
mix mcp.load

# See: .claude/docs/MCP-SETUP.md for detailed MCP configuration
```

#### **First-Time Compilation Takes Too Long**

This is normal! First compilation of 24 umbrella apps can take 10-15 minutes.

```bash
# Monitor progress
mix compile --verbose

# Subsequent compilations are much faster (30-60 seconds)
```

---

## Platform Verification Checklist

After successful setup, verify these:

- [ ] **Services Health**: `./scripts/verify-services.sh` shows all ✅
- [ ] **Platform Health**: `curl http://localhost:4000/health` returns `{"status":"ok"}`
- [ ] **Database**: `mix ecto.migrations` shows up-to-date status
- [ ] **MCP Servers**: `mix mcp.status` shows 14+ servers loaded
- [ ] **Web Interface**: http://localhost:4000 loads without errors
- [ ] **First Command**: Try `/orchestrate "System status"` in browser

---

## What's Next?

### After Demo Path

- **Production Deployment**: [PRODUCTION_DEPLOYMENT_QUICKSTART.md](PRODUCTION_DEPLOYMENT_QUICKSTART.md)
- **Full Development**: Continue to [Full Development Path](#-full-development-path-15-minutes)
- **Epistemic OSINT Deep Dive**: [DEMO_README.md](DEMO_README.md)

### After Development Setup

- **Architecture**: [ARCHITEKTURA.md](ARCHITEKTURA.md) - LLM Runtime design patterns
- **Agents**: [.claude/AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) - All 191 agents
- **Commands**: [.claude/COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md) - All 72 slash commands
- **Services**: [SERVICES_SETUP.md](SERVICES_SETUP.md) - Detailed service configuration
- **Developer Guide**: [docs/README_DEV_GUIDE.md](docs/README_DEV_GUIDE.md)

### Development Workflow

```bash
# Daily development cycle
mix phx.server                              # Start server
iex -S mix phx.server                       # With interactive shell
mix test                                     # Run tests
mix test --cover                            # With coverage
mix compile --warnings-as-errors --force    # Quality gate (MANDATORY)
mix credo --strict                          # Linting (MANDATORY)
```

**Quality Gates**: See [.claude/QUICK-START-CHEATSHEET.md](.claude/QUICK-START-CHEATSHEET.md) for complete quality requirements

---

## Platform Capabilities Overview

| Category | Capabilities | Documentation |
|----------|-------------|---------------|
| **AI Agents** | 191 specialized agents | [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) |
| **Commands** | 72 slash commands | [COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md) |
| **Storage** | ETS, Ecto, Meilisearch, KuzuDB | [prismatic_storage_core/CLAUDE.md](apps/prismatic_storage_core/CLAUDE.md) |
| **LLM Runtime** | OpenAI, Anthropic, Ollama, LMStudio | [ARCHITEKTURA.md](ARCHITEKTURA.md) |
| **OSINT** | 27,000+ intelligence sources | [DEMO_README.md](DEMO_README.md) |
| **MCP Integration** | 14+ Model Context Protocol servers | [.claude/docs/MCP-INTEGRATION.md](.claude/docs/MCP-INTEGRATION.md) |
| **Web UI** | Real-time LiveView dashboards | [prismatic_web/CLAUDE.md](apps/prismatic_web/CLAUDE.md) |

---

## Need Help?

- **Documentation**: [docs/README.md](docs/README.md)
- **Latest Updates**: [.claude/session-context/LATEST_SESSION.md](.claude/session-context/LATEST_SESSION.md)
- **Issues**: https://github.com/korczis/prismatic-platform/issues
- **Quick Reference**: [.claude/QUICK-START-CHEATSHEET.md](.claude/QUICK-START-CHEATSHEET.md)

---

**Document Version**: 1.0.0
**Last Updated**: 2025-11-27
**Platform Version**: 3.2.0
**Maintainer**: Prismatic Platform Team

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
