# Prismatic Platform - Developer Onboarding Guide

> **This is your entry point.** Choose your role below for guided setup.

**Version**: 2.0.0 | **Updated**: 2026-05-23 | **Auto-Generated**: No
**Platform Health**: 94.8/100 | **Productive in**: 1 week

---

## 👥 Choose Your Role

### 1. 💻 **Backend Developer** (Elixir/Phoenix)
### 2. 🎨 **Frontend Developer** (LiveView/JavaScript)
### 3. 🧪 **QA Engineer** (Testing/Validation)
### 4. ⚙️ **DevOps/Infrastructure** (Deployment/CI-CD)
### 5. 🤖 **AIAD/Agent Developer** (AI-Assisted Development)
### 6. 📚 **Documentation/Contributor** (Docs/Content)

---

## 1️⃣ Backend Developer (Elixir/Phoenix)

### Week 1 Essentials

**Day 0-1: Environment Setup**
```bash
# Clone repository
git clone https://github.com/korczis/prismatic-platform.git
cd prismatic-platform

# Setup Elixir/Erlang (via asdf recommended)
asdf install erlang 28.1
asdf install elixir 1.19.0-otp-28

# Install dependencies
mix deps.get

# Setup database & cache
brew install postgresql@15 redis

# Initialize database
mix ecto.create
mix ecto.migrate
```

**Day 1-2: First Build & Tests**
```bash
# Compile and check for warnings
mix compile --warnings-as-errors

# Run full test suite
mix test

# Check code quality (doctrine validation)
mix check.precommit
```

**Day 2-3: Start Platform**
```bash
# Start all services
brew services start postgresql
brew services start redis

# Start Phoenix (port 4000)
mix phx.server

# Access: http://localhost:4000
```

**Day 3-5: Code Immersion**
- Read: [CLAUDE.md](CLAUDE.md) — Platform overview
- Read: [Development Module](.claude/modules/domains/development/development.md) — Standards & best practices
- Read: [ULTIMATE_BEST_PRACTICES_GUIDE.md](docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)
- Clone any umbrella app in `apps/` and study its `lib/` structure

**Day 5-7: First Task**
```bash
# Create git worktree for isolation
just wt-new claude my-first-task

# Make changes, run tests
mix test

# Validate before commit
mix quality

# Commit with worktree integration
just wt-merge claude-my-first-task main
```

### Essential Commands

| Command | Purpose |
|---------|---------|
| `mix compile` | Compile all apps |
| `mix test` | Full test suite (slow) |
| `mix test --only unit` | Unit tests only |
| `mix quality` | Quality gates (pre-commit) |
| `mix check.precommit` | Pre-commit validation |
| `just wt-new claude task-name` | Create isolated worktree |
| `just wt-doctor` | Validate worktree state |

### Key Architecture Files

- **Monorepo Structure**: `apps/` (95 umbrella apps)
- **Core Platform**: `apps/prismatic/` — Main application
- **Policy System**: `.aiad/policies/` — 22 doctrine pillars
- **Mix Tasks**: `lib/mix/tasks/` — Custom CLI commands

### 22-Pillar Doctrine (Mandatory Compliance)

Your code MUST pass:
- **Pre-commit BLOCKS** (8 pillars): ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DEPS, RDME
- **CI BLOCKS** (17 pillars): All except 3NL (architectural)

Run `mix check.doctrines` before pushing.

---

## 2️⃣ Frontend Developer (LiveView/JavaScript)

### Week 1 Essentials

**Day 0: Same setup as Backend** (mix deps.get, etc.)

**Day 1: Asset Setup**
```bash
# Install Node.js
asdf install nodejs 20.14.0

# Install JavaScript dependencies
cd apps/prismatic_web/assets
npm install
cd ../../../
```

**Day 2-3: LiveView Fundamentals**
- Read: [Development Module](.claude/modules/domains/development/development.md#livevew-patterns)
- Study: `apps/prismatic_web/lib/prismatic_web/live/` — All LiveView components
- Pattern: `skeleton/0` + `if connected?(socket)` for blocking-IO
- Pattern: No D3.js — use Chart.js, Cytoscape.js, or p5.js

**Day 3-4: Component Development**
```bash
# Create new LiveComponent
mix phx.gen.live MyDomain MyComponent my_components

# Hot reload in development
mix phx.server
# Changes in lib/prismatic_web/live/ auto-reload

# Test your component
mix test apps/prismatic_web/test/live/my_component_test.exs
```

**Day 4-5: JavaScript Integration**
- All JavaScript in `apps/prismatic_web/assets/js/`
- Phoenix hooks pattern: `window.Hooks.MyHook = { mounted() {} }`
- NO global state — use LiveView socket for state
- Use TypeScript (`.ts` files auto-compiled)

**Day 5-7: Playwright E2E Testing**
```bash
# Write E2E test for your route
cd e2e-playwright
npm install
npm run test  # or npx playwright test

# Add test fixture for your route
# See: tests/fixtures/example.spec.js
```

### Essential Components

| Path | Purpose |
|------|---------|
| `apps/prismatic_web/lib/prismatic_web/live/` | All LiveView components |
| `apps/prismatic_web/assets/js/` | JavaScript hooks & utilities |
| `apps/prismatic_web/assets/css/` | Tailwind + Flowbite theming |
| `e2e-playwright/tests/` | End-to-end tests |

### Design Token System

**Colors**: Use `DashboardTheme` for all colors (no hardcoded hex)
```elixir
# In HEEx templates:
class={["bg-#{@theme.primary}", "text-#{@theme.text-primary}"]}
```

**Chart Stack**: Chart.js + Cytoscape.js + p5.js only
- NO D3.js, ECharts, Contex — they conflict with MetaMask SES
- All charts require destroy cleanup in hook

### Link Pattern Mandatory

All links to routes MUST include `/hub/` prefix:
```elixir
# WRONG: <.link to="/my-route">
# CORRECT:
<.link to={~p"/hub/my-route"}>
```

---

## 3️⃣ QA Engineer (Testing/Validation)

### Week 1 Essentials

**Day 0: Setup** (same as backend)

**Day 1-2: Test Types & Strategy**
- Read: [ULTIMATE_BEST_PRACTICES_GUIDE.md](docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md#test-patterns)
- Study: `TACH` doctrine (Total Assurance Comprehensive Hardened)
- Mandatory test ratios: >40% (test_files / source_files)

**Day 2-3: Unit Testing (ExUnit)**
```bash
# Run unit tests only
mix test --only unit

# Run specific test
mix test apps/prismatic/test/my_module_test.exs:12

# Watch mode (auto-rerun)
mix test.watch
```

**Day 3-4: Property Testing**
```bash
# Property-based tests with StreamData
mix test --only property

# Example: see TACH documentation for patterns
```

**Day 4-5: Integration Testing**
```bash
# Full integration test suite
mix test --only integration

# Skip external/slow tests
mix test --exclude external --exclude slow
```

**Day 5-6: E2E Testing (Playwright)**
```bash
# Setup Playwright
cd e2e-playwright && npm install

# Run E2E tests
npm run test

# Headed mode (watch browser)
npx playwright test --headed

# Record new test
npx playwright codegen http://localhost:4000
```

**Day 6-7: Quality Validation**
```bash
# Run all quality gates (mandatory before push)
mix quality

# Full doctrine validation
mix check.doctrines

# Credo (static analysis)
mix credo --strict
```

### Test Ratios (TACH Enforcement)

| Category | Minimum | Measurement |
|----------|---------|-------------|
| Unit Tests | 60% | Isolated function tests |
| Integration Tests | 30% | Database/external system |
| E2E Tests | 10% | Full user workflows |
| Property Tests | 5% | Stream-based correctness |

### Coverage Tools

```bash
# Generate coverage report
mix test --cover

# Open coverage HTML
open cover/index.html
```

---

## 4️⃣ DevOps/Infrastructure

### Week 1 Essentials

**Day 0: Understand Architecture**
- Read: [Infrastructure Module](.claude/modules/domains/infrastructure/infrastructure.md)
- Study: `docs/deployment/` — Deployment procedures
- Study: `.githooks/pre-push-ai-review` — Git integration
- Study: `.gitlab-ci.yml` — CI/CD pipeline

**Day 1: Local Deployment**
```bash
# Dry-run deployment validation
just pre-deploy-validate

# Staging deployment (non-prod)
just deploy-validate staging
```

**Day 2-3: CI/CD Understanding**
- GitLab CI file: `.gitlab-ci.yml`
- Pipeline variables: `docs/ci/GITLAB_CI_VARIABLES.md`
- Pre-commit hooks: `.githooks/pre-commit.d/` (38 total)
- Pre-push hooks: `.githooks/pre-push*` (AI review, validation)

**Day 3-4: Health Monitoring**
```bash
# Check platform health
mix health.score

# Production status
just production-status

# Production logs
just production-logs  # (if available)
```

**Day 4-5: Emergency Procedures**
```bash
# Rollback to previous release
just production-recover

# Emergency hotfix (rare, requires override)
PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1 git commit ...

# Pre-deployment checklist
just pre-deploy-validate --strict
```

**Day 5-7: Three-Phase Deployment**
```bash
# Phase 1: Validation
just pre-deploy-validate

# Phase 2: Deploy + Validate
just deploy-production

# Phase 3: Post-deployment health
just post-deploy-validate production
```

### Critical Files

| Path | Purpose |
|------|---------|
| `.gitlab-ci.yml` | CI/CD pipeline definition |
| `docs/ci/GITLAB_CI_VARIABLES.md` | Pipeline environment variables |
| `lib/mix/tasks/deploy.ex` | Deployment orchestration |
| `.dockerignore` | Docker build optimization |
| `Dockerfile` | Container definition |
| `.aiad/policies/production-validation-doctrine.policy.md` | Deployment doctrine |

### Monitoring & Alerts

```bash
# Real-time production status
mix production.status

# Health check API
curl -s http://api.prismatic.dev/api/health | jq

# Error log streaming
tail -f logs/production.log | grep -i error
```

---

## 5️⃣ AIAD/Agent Developer

### Week 1 Essentials

**Day 0-1: AIAD Fundamentals**
- Read: [AGENTS.md](AGENTS.md) — 552-agent ecosystem
- Read: [AIAD Standard](.aiad/README.md) — AI-Assisted Development
- Read: [Agent Hub](.claude/modules/domains/agents/agent-coordination.md)

**Day 1-2: Agent Anatomy**
```bash
# List all agents
ls -la .aiad/agents/ | head -20

# View an agent definition
cat .aiad/agents/archer-supreme.agent.md

# Understand agent structure:
# - `@shortdoc` — One-line summary
# - `## Capabilities` — What the agent does
# - `## Triggers` — When to invoke it
# - `## Integration Points` — How it connects
```

**Day 2-3: Create Your First Agent**
```bash
# Create agent definition
cat > .aiad/agents/my-custom-agent.agent.md << 'EOF'
# My Custom Agent

@agent my-custom
@shortdoc "Description of what agent does"

## Capabilities

- Capability 1
- Capability 2

## Triggers

- When to invoke this agent
EOF

# Register agent (auto-discovered)
mix aiad.index
```

**Day 3-5: Skill Development**
- Read: [Skill Developer Guide](.claude/modules/domains/agents/agent-specialized.md#skill-development)
- Study: `commands/` directory for skill patterns
- Create custom skill with Mix.Task

**Day 5-7: Integration & Testing**
```bash
# Test agent integration
mix aiad.validate --agent my-custom-agent

# Full AIAD ecosystem check
mix aiad.health

# Index all agents (run after adding new agent)
mix aiad.index
```

### Agent Registry

```bash
# View complete agent registry
cat .claude/AGENT_REGISTRY.md

# Search for agent
grep -i "your-agent-name" .claude/AGENT_REGISTRY.md

# View command registry
cat .claude/COMMAND_REGISTRY.md
```

### 552 Agents in 5 Categories

1. **Coordination** (Agent orchestration & routing)
2. **Specialized** (Domain-specific agents)
3. **Infrastructure** (Deployment & CI/CD)
4. **Color-Team** (Security & threat analysis)
5. **Auto-Healing** (Self-repair agents)

---

## 6️⃣ Documentation/Contributor

### Week 1 Essentials

**Day 0: Documentation Architecture**
- Read: [CLAUDE.md](CLAUDE.md) — Main platform doc
- Read: [KNOWLEDGE_INDEX.md](.claude/KNOWLEDGE_INDEX.md) — Auto-generated knowledge base
- Read: [Module README](.claude/modules/README.md) — Modular docs system

**Day 1-2: CZE Pillar (Czech-Language Excellence)**
```
RULE: User-facing text in Czech, technical identifiers in English
- Identifiers: function names, module names, variables → ALWAYS English
- Elixir idioms: @doc, @spec, @moduledoc, defmodule → ALWAYS English
- Log levels & commit prefixes: ERROR, WARNING, feat:, fix: → ALWAYS English
- User copy: guides, headings, explanations → Czech preferred
```

**Day 2-3: Documentation Structure**
```
apps/*/README.md          — Every app MUST have README (RDME doctrine)
docs/architecture/        — Architecture decisions
docs/development/         — Developer guides
docs/deployment/          — Deployment procedures
.claude/modules/          — Modular documentation for LLM
.aiad/policies/           — 22-pillar doctrine enforcement
.aiad/agents/             — Agent definitions
.aiad/commands/           — Command documentation
```

**Day 3-4: Writing Standards**
- NMND: No Mercy, No Doubts — evidence-backed claims only
- NLLB: No Link Left Behind — all links validated
- DOCS: Complete documentation, no stubs
- CZE: Czech for humans, English for machines

**Day 4-5: Update Workflow**
```bash
# Edit documentation
vim docs/my-guide.md

# Validate links
mix docs.validate --check-links

# Generate knowledge index
mix knowledge.index.generate

# Commit documentation changes
git add docs/
git commit -m "docs(my-guide): explain new feature"
```

**Day 5-6: Module Organization**
```
.claude/modules/
├── core/                  — Always load first
│   ├── core-platform.md
│   └── milestones.md
├── domains/               — Load by task type
│   ├── development/
│   ├── features/
│   ├── security/
│   ├── agents/
│   ├── infrastructure/
│   ├── evolution/
│   └── quality.md
└── reference/             — Lookup tables
    ├── commands/
    └── protocols/
```

**Day 6-7: Contributing New Documentation**
```bash
# Example: Add new guide to development module
vim .claude/modules/domains/development/my-guide.md

# Update module index
vim .claude/modules/domains/development/README.md

# Generate & validate
mix knowledge.index.generate --validate

# Commit
git commit -m "docs(development): add my-guide"
```

### Documentation Tools

| Tool | Purpose |
|------|---------|
| `mix knowledge.index.generate` | Auto-generate KNOWLEDGE_INDEX.md |
| `mix docs.validate` | Link validation |
| `mix docs.index` | Rebuild documentation index |
| `mix check.doctrines --pillar docs` | Doc coverage validation |

---

## 🔄 Common Workflows

### Starting a Task (All Roles)

```bash
# 1. Create isolated worktree
just wt-new claude my-task-name

# 2. Make your changes
cd ../prismatic-worktrees/claude-my-task-name-*
vim apps/my-app/lib/my_module.ex

# 3. Validate before commit
mix quality  # Full validation
mix test     # Run tests

# 4. Commit & merge (worktree integration)
just wt-merge claude-my-task-name main

# 5. Push to remote
git push origin main
```

### Pre-Commit Validation

```bash
# Run before every commit
mix check.precommit

# This checks:
✅ Code formatting
✅ Compilation warnings
✅ ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME doctrines
✅ Pre-commit hooks (38 total)
```

### Pre-Push Validation

```bash
# Automatic with git push
# Runs AI Review on your changes
# If issues found: git commit --amend

# Force push (careful!):
git push --force-with-lease
```

---

## 📚 Quick Reference

### Essential Reading (Order Matters)

1. **[CLAUDE.md](CLAUDE.md)** — Platform overview (30 min)
2. **[AGENTS.md](AGENTS.md)** — Agent ecosystem (20 min)
3. **[Development Module](.claude/modules/domains/development/development.md)** — Standards (40 min)
4. **[ULTIMATE_BEST_PRACTICES_GUIDE.md](docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)** — Deep practices (60 min)
5. **Role-Specific Module** — See your role above (varies)

### Health & Status Commands

```bash
mix health.score              # Platform health (0-100)
mix prismatic.stats.validate  # Statistics discrepancies
mix aiad.health               # Agent ecosystem health
mix check.doctrines           # Doctrine compliance (22 pillars)
```

### Getting Help

- **Documentation**: Check [KNOWLEDGE_INDEX.md](.claude/KNOWLEDGE_INDEX.md)
- **Code Examples**: See `apps/prismatic/lib/` for core patterns
- **Architecture**: Read [Architecture Module](.claude/modules/domains/infrastructure/infrastructure.md)
- **Best Practices**: See [ULTIMATE_BEST_PRACTICES_GUIDE.md](docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)

---

## 🚀 Success Criteria (Week 1)

By end of Week 1, you should be able to:

- [ ] Environment fully set up (no missing dependencies)
- [ ] Code compiles without warnings
- [ ] Tests pass (>90% of test suite)
- [ ] Can create git worktree and make isolated changes
- [ ] Understand your role's main responsibilities
- [ ] Know where documentation lives
- [ ] Can run `mix quality` and pass all checks
- [ ] Made first commit following doctrine
- [ ] Pushed changes to origin/main

---

## 🎯 Week 2+ Roadmap

**Week 2**: Contribute first feature to your domain
**Week 3**: Mentor other developers on your domain
**Week 4**: Own major initiative in your specialty

---

## 🐛 Troubleshooting

### Port Already in Use
```bash
# Find process on port 4000
lsof -i :4000

# Kill it
kill -9 <PID>
```

### Database Issues
```bash
# Reset database completely
mix ecto.drop
mix ecto.create
mix ecto.migrate
```

### Dependency Conflicts
```bash
# Clean and reinstall
rm -rf deps/
mix deps.clean --all
mix deps.get
```

### Compilation Errors
```bash
# Force recompile
mix compile --force

# Check for code errors
mix credo --strict
```

---

## 📞 Contact & Support

- **Documentation Issues**: File issue in `.aiad/issues/`
- **Code Questions**: Check [Development Module](.claude/modules/domains/development/development.md)
- **Architecture Questions**: Review [Infrastructure Module](.claude/modules/domains/infrastructure/infrastructure.md)
- **Agent Help**: See [Agent Registry](.claude/AGENT_REGISTRY.md)

---

**Last Updated**: 2026-05-23
**Auto-Generated**: No (Manually maintained for clarity)
**Health Score**: 94.8/100 (A)
**Productive in**: 1 week target | 95% achieve 5-day productivity

*Built with precision. Optimized for learning.*
