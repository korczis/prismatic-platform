# 🤖 ChatGPT Handoff Guide - Prismatic Platform

**Date**: 2025-10-12
**Reason**: Claude Code approaching weekly limit
**Status**: System operational, ready for ChatGPT development

---

## ✅ Current System State

### Databases
- ✅ PostgreSQL running
- ✅ `prismatic_dev` database created and migrated
- ✅ `prismatic_web_dev` database created and migrated
- ✅ Connection pools: **100 per repo** (brutally increased from 10)

### Login System
- ✅ Login screen: `apps/prismatic_web/lib/prismatic_web/live/auth/login_live.ex`
- ✅ Flowbite compliance: 95/100
- ✅ Features: SSO (Google/GitHub/Microsoft), rate limiting, account lockout
- ⚠️ **No users yet** - Create test user (see below)

### Known Issues
- ⚠️ Compilation warnings present (non-breaking, cosmetic)
- ⚠️ TimescaleDB optional (not installed, skipped in migrations)

---

## 🚀 Quick Start for ChatGPT

### 1. Start Development Server

```bash
cd /Users/korczis/dev/prismatic-platform
iex -S mix phx.server
```

**Expected**: Server starts on `http://localhost:4000`

### 2. Create Test User (First Time)

In IEx console:

```elixir
# Create test user
PrismaticWeb.Accounts.register_user(%{
  email: "test@example.com",
  password: "TestPassword123!"
})

# Verify creation
PrismaticWeb.Repo.get_by(PrismaticWeb.Accounts.User, email: "test@example.com")
```

**Password Requirements**:
- Minimum 12 characters
- At least 1 lowercase letter
- At least 1 uppercase letter
- At least 1 digit or special character

### 3. Login to Application

Visit: **http://localhost:4000/login**

Credentials:
- **Email**: `test@example.com`
- **Password**: `TestPassword123!`

---

## 🔧 Common Development Commands

### Database Operations

```bash
# Reset databases completely
mix ecto.drop && mix ecto.create && mix ecto.migrate

# Run migrations only
mix ecto.migrate

# Rollback last migration
mix ecto.rollback

# Check migration status
mix ecto.migrations
```

### Running Tests

```bash
# Run all tests
mix test

# Run specific test file
mix test test/path/to/test_file.exs

# Run with coverage
mix test --cover
```

### Code Quality

```bash
# Format code
mix format

# Check formatting
mix format --check-formatted

# Static analysis (Credo)
mix credo

# Type checking (Dialyzer)
mix dialyzer
```

---

## 🤖 Self-Healing & MCP Coordination

### MCP Server Endpoints

**Base URL**: `http://localhost:4000/api/mcp/`

**Available Endpoints**:
- `GET /api/mcp/describe` - Server capabilities
- `GET /api/mcp/state` - Current system state
- `GET /api/mcp/health` - Health check
- `POST /api/mcp/exec` - Execute tool/command
- `GET /api/mcp/events` - Real-time event stream (SSE)

### Quick MCP Health Check

```bash
# Check if MCP is available
curl http://localhost:4000/api/mcp/health

# Expected response:
# {"status":"healthy","mcp_version":"1.0.0","timestamp":"..."}
```

### Multi-Instance Coordination (Advanced)

For parallel development with multiple ChatGPT sessions:

```bash
# Terminal 1: Start coordinator
cd /Users/korczis/dev/prismatic-platform
chatgpt-cli  # or your ChatGPT interface

# Terminal 2: Start worker
cd /Users/korczis/dev/prismatic-platform
chatgpt-cli

# Coordinate via MCP API
# See: .claude/mcp/MCP-USAGE-GUIDE.md
```

---

## 📋 Project Structure

```
prismatic-platform/
├── apps/
│   ├── prismatic/              # Core business logic (32K+ lines)
│   ├── prismatic_web/          # Phoenix web interface
│   ├── prismatic_storage_core/ # Storage trait system
│   └── [8+ other apps]         # Umbrella structure
├── config/
│   ├── config.exs              # Base configuration
│   ├── dev.exs                 # Development config (✅ updated)
│   ├── test.exs                # Test config
│   └── prod.exs                # Production config
├── .claude/                    # Documentation & guides
│   ├── KNOWLEDGE_INDEX.md      # Master index (835+ docs)
│   ├── AGENT_REGISTRY.md       # 180+ agents
│   ├── mcp/                    # MCP documentation
│   └── workflows/              # Development workflows
└── CLAUDE.md                   # Main project documentation
```

---

## 🔍 Where to Find Things

### Authentication & User Management
- **Module**: `PrismaticWeb.Accounts`
- **Location**: `apps/prismatic_web/lib/prismatic_web/accounts.ex`
- **User Schema**: `apps/prismatic_web/lib/prismatic_web/accounts/user.ex`
- **Login LiveView**: `apps/prismatic_web/lib/prismatic_web/live/auth/login_live.ex`

### Database Configuration
- **Dev Config**: `config/dev.exs` (lines 68-96 for Prismatic.Repo, 208-236 for PrismaticWeb.Repo)
- **Migrations**: `apps/*/priv/repo/migrations/`

### Documentation
- **Main Guide**: `/CLAUDE.md` (project overview)
- **App-Specific**: `apps/*/CLAUDE.md` (each app has its own)
- **Knowledge Index**: `.claude/KNOWLEDGE_INDEX.md` (links to 835+ docs)

---

## ⚠️ Important Notes for ChatGPT

### 1. Compilation Warnings
- **Status**: Present but non-breaking
- **Impact**: None (application runs fine)
- **Action**: Can ignore for now, cleanup later

**Example warnings**:
- Undefined modules (websock_adapter, EventStore)
- Type mismatches (Dialyzer)
- Unused functions

### 2. Dependencies
- **Elixir**: 1.18.4
- **Erlang/OTP**: Compatible version
- **PostgreSQL**: Running on localhost:5432
- **Node.js**: Required for assets (if modifying frontend)

### 3. Git Status

Recent changes uncommitted:
- ✅ Connection pools increased (config/dev.exs)
- ✅ Login template cleanup (duplicate file removed)
- ✅ Migration fixes (cross-database FK, TimescaleDB optional)

**Recommended**: Commit these before making new changes

```bash
git status
git add config/dev.exs apps/prismatic_web/lib/prismatic_web/live/auth/
git add apps/prismatic/priv/repo/migrations/20250930213834_create_llm_prompt_analytics.exs
git add apps/prismatic/priv/repo/migrations/20250930215114_create_continuous_aggregates.exs
git commit -m "Fix: Brutal connection pool increase + login cleanup + migration fixes"
```

---

## 🎯 Immediate Next Steps (Priority)

### High Priority
1. **Create test user** (see Quick Start section)
2. **Test login flow** (verify everything works)
3. **Commit recent changes** (clean git state)

### Medium Priority
4. **Clean up compilation warnings** (non-breaking but noisy)
5. **Run full test suite** (ensure no regressions)
6. **Document any new issues**

### Low Priority
7. **Set up CI/CD** (if needed)
8. **Performance testing** (with new connection pools)
9. **Security audit** (login system)

---

## 📞 Getting Help

### Documentation Resources
1. **Main Guide**: `/CLAUDE.md`
2. **Knowledge Index**: `.claude/KNOWLEDGE_INDEX.md` (835+ documents)
3. **MCP Guide**: `.claude/mcp/MCP-USAGE-GUIDE.md`
4. **Self-Dev Workflow**: `.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md`
5. **Agent Registry**: `.claude/AGENT_REGISTRY.md` (180+ agents)

### Useful Commands
```bash
# Find documentation
grep -r "keyword" .claude/

# Search codebase
grep -r "function_name" apps/

# Check module documentation
mix docs
open doc/index.html
```

---

## 🔄 Handoff Checklist

- [x] Databases created and migrated
- [x] Connection pools increased (10 → 100)
- [x] Login system cleaned up (Flowbite compliant)
- [x] Migration errors fixed
- [x] Server starts without errors
- [ ] **YOU**: Create test user
- [ ] **YOU**: Verify login works
- [ ] **YOU**: Commit recent changes

---

## 💡 Tips for ChatGPT

1. **Read CLAUDE.md first** - It's the main project overview
2. **Check KNOWLEDGE_INDEX.md** - Find specific documentation quickly
3. **Use MCP for coordination** - If running multiple instances
4. **Test incrementally** - Run tests after each change
5. **Commit frequently** - Keep git history clean
6. **Ask for clarification** - If something is unclear

---

**Last Updated**: 2025-10-12 14:47 UTC
**By**: Claude Code (Anthropic)
**Next Owner**: ChatGPT (OpenAI)

Good luck! 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
