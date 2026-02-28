# Prismatic Platform Developer Onboarding

**Version**: 1.0.0
**Date**: 2025-12-28
**Goal**: New developer productive within 1 week

## Week 1 Onboarding Plan

### Day 0: Environment Setup

**Prerequisites**:
- macOS/Linux environment (Windows requires WSL2)
- Git access to repository
- Basic Elixir/Phoenix knowledge (or willingness to learn)

**Required Software**:
```bash
# Elixir/Erlang (via asdf recommended)
asdf plugin add erlang
asdf plugin add elixir
asdf install erlang 28.1
asdf install elixir 1.19.0-otp-28

# Database
brew install postgresql@15
brew install redis

# Search engine
brew install meilisearch

# Node.js for assets
asdf plugin add nodejs
asdf install nodejs 20.14.0

# Development tools
brew install git curl jq
```

**Repository Setup**:
```bash
# Clone repository
git clone https://github.com/your-org/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix deps.get
cd assets && npm install && cd ..

# Setup database
mix ecto.create
mix ecto.migrate

# Initialize OSINT tools (TAKES 10-15 MINUTES)
./scripts/bootstrap_osint_tools.sh

# Verify setup
mix test
mix compile --warnings-as-errors
```

**First Application Start**:
```bash
# Start services
brew services start postgresql
brew services start redis
brew services start meilisearch

# Start Phoenix server
mix phx.server

# Verify in browser: http://localhost:4000
# Should see Prismatic platform dashboard
```

**Success Criteria**:
- [ ] All dependencies installed
- [ ] Database created and migrated
- [ ] Application starts without errors
- [ ] Can access web interface at localhost:4000
- [ ] All tests pass

### Day 1: System Overview

**Morning: Architecture Deep Dive**

1. **Read Core Documentation** (2 hours):
   - `README.md` - Platform overview
   - `docs/ARCHITECTURE.md` - Technical architecture
   - `.claude/AGENT_REGISTRY.md` - Agent system overview

2. **Explore Codebase Structure** (2 hours):
   ```bash
   # Use git-trees for efficient exploration
   ./scripts/git-trees.sh stats
   ./scripts/git-trees.sh list apps/
   ./scripts/git-trees.sh find "application\.ex$"
   ```

3. **Understand Supervision Trees** (2 hours):
   - Study `apps/prismatic/lib/prismatic/application.ex`
   - Study `apps/prismatic_web/lib/prismatic_web/application.ex`
   - Trace startup sequence in IEx:
   ```elixir
   # Start IEx
   iex -S mix

   # Explore supervision tree
   :observer.start()
   Supervisor.which_children(Prismatic.Supervisor)
   ```

**Afternoon: Hands-On Exploration**

1. **Agent System Demo** (2 hours):
   ```bash
   # Try basic agent commands
   /orchestrate "Simple test mission to understand agent coordination"

   # Explore AIAD structure
   ls .aiad/agents/ | head -20
   cat .aiad/agents/storage-core-architect.agent.md
   ```

2. **Storage System Demo** (2 hours):
   ```elixir
   # In IEx, explore storage adapters
   PrismaticStorage.list_adapters()
   PrismaticStorage.put(:cache, "test_key", "test_value")
   PrismaticStorage.get(:cache, "test_key")
   ```

**Success Criteria**:
- [ ] Understand 64 app umbrella structure
- [ ] Can navigate supervision trees
- [ ] Successfully run basic agent commands
- [ ] Understand storage adapter pattern

### Day 2: Core Workflows

**Morning: OSINT Investigation Workflow**

1. **Study OSINT Architecture** (2 hours):
   - Read `apps/prismatic_osint_core/README.md`
   - Explore OSINT sources: `Prismatic.OSINT.SourcesInitializer`
   - Understand 27K+ source registry

2. **Run OSINT Investigation** (2 hours):
   ```bash
   # Start investigation via web interface
   # Navigate to http://localhost:4000/osint/investigations

   # Create test investigation for domain "example.com"
   # Follow investigation progress through LiveView

   # Check investigation results in database
   ```

**Afternoon: MCP Server Integration**

1. **Study MCP Architecture** (2 hours):
   - Read `apps/prismatic_mcp/README.md`
   - Understand JSON-RPC 2.0 protocol
   - Explore 27 available tools

2. **MCP Hands-On** (2 hours):
   ```bash
   # Test MCP server directly
   curl -X POST http://localhost:3000/api/mcp \
     -H "Content-Type: application/json" \
     -d '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'

   # Try blackboard coordination
   curl -X POST http://localhost:3000/api/mcp \
     -H "Content-Type: application/json" \
     -d '{"jsonrpc":"2.0","id":2,"method":"blackboard.create","params":{"key":"test_session"}}'
   ```

**Success Criteria**:
- [ ] Successfully run OSINT investigation end-to-end
- [ ] Understand MCP tool coordination
- [ ] Can read investigation results from database
- [ ] Understand blackboard pattern usage

### Day 3: Development Workflow

**Morning: Code Quality System**

1. **Understand Quality Gates** (1 hour):
   ```bash
   # Run quality checks
   mix quality.gates

   # Study quality enforcement
   cat scripts/battle-pack.sh | head -50
   ```

2. **Practice Development Workflow** (3 hours):
   ```bash
   # Create feature branch
   git checkout -b feature/onboarding-test

   # Make small change (add comment to file)
   echo "# Onboarding test comment" >> apps/prismatic/lib/prismatic.ex

   # Run pre-commit checks
   mix compile --warnings-as-errors
   mix credo
   mix test

   # Commit with proper format
   git add .
   git commit -m "feat(onboarding): Add test comment for onboarding verification

   🤖 Generated with Claude Code

   Co-Authored-By: Claude Opus 4.5 <noreply@anthropic.com>"
   ```

**Afternoon: Testing Strategy**

1. **Study Testing Architecture** (2 hours):
   - Explore `test/` directories across apps
   - Understand contract testing: `apps/prismatic_storage_core/test/adapter_contract_test.exs`
   - Study integration tests: `test/integration/`

2. **Write First Test** (2 hours):
   ```elixir
   # Create test file
   # test/onboarding_test.exs
   defmodule OnboardingTest do
     use ExUnit.Case

     test "can access storage system" do
       assert :ok = PrismaticStorage.put(:cache, "onboarding", "test")
       assert {:ok, "test"} = PrismaticStorage.get(:cache, "onboarding")
     end

     test "can query agent registry" do
       agents = Prismatic.Agents.list_agents()
       assert length(agents) > 0
     end
   end
   ```

**Success Criteria**:
- [ ] Understand quality gate system
- [ ] Can run complete development workflow
- [ ] Successfully write and run new test
- [ ] Understand pre-commit hook system

### Day 4: Agent Development

**Morning: Agent System Deep Dive**

1. **Study Agent Architecture** (2 hours):
   - Read `.aiad/README.md` - AIAD standard
   - Explore agent specifications: `.aiad/agents/`
   - Understand agent behaviors: `apps/prismatic_agents/lib/`

2. **Analyze Existing Agent** (2 hours):
   ```bash
   # Study a simple agent spec
   cat .aiad/agents/storage-core-architect.agent.md

   # Find corresponding implementation
   find apps/ -name "*storage*architect*" -type f

   # Study agent coordination
   cat .aiad/commands/orchestrate.cmd.md | head -100
   ```

**Afternoon: Create First Agent**

1. **Agent Development Tutorial** (4 hours):
   ```bash
   # Create new agent specification
   cat > .aiad/agents/onboarding-specialist.agent.md << 'EOF'
   # Onboarding Specialist Agent

   **Created**: $(date +%Y-%m-%d)
   **Category**: Development / Onboarding
   **Authority Level**: Domain Expertise

   ## Agent Specification

   ```agent-spec yaml
   agent-spec:
     id: "onboarding-specialist"
     name: "Onboarding Specialist"
     version: "1.0.0"
     category: "development"
     authority: "domain-expertise"

     capabilities:
       primary:
         - "Guide new developer onboarding process"
         - "Validate development environment setup"
         - "Execute onboarding verification tasks"

       secondary:
         - "Generate onboarding reports"
         - "Track onboarding progress"
         - "Coordinate with development team"

     tools:
       - Read
       - Write
       - Edit
       - Bash
       - Grep
       - Glob
   ```
   EOF

   # Index new agent
   ./.aiad/bin/aiad index

   # Test agent discovery
   grep -r "onboarding-specialist" .aiad/
   ```

**Success Criteria**:
- [ ] Understand agent specification format
- [ ] Successfully create and register new agent
- [ ] Can find agent in registry
- [ ] Understand agent tool coordination

### Day 5: LiveView & Web Interface

**Morning: Phoenix LiveView Basics**

1. **Study Existing LiveViews** (2 hours):
   ```bash
   # Explore LiveView structure
   ls apps/prismatic_web/lib/prismatic_web/live/

   # Study a simple LiveView
   cat apps/prismatic_web/lib/prismatic_web/live/health_live.ex
   ```

2. **Understand Real-Time Features** (2 hours):
   - Study PubSub integration: `Prismatic.PubSub`
   - Explore real-time investigations: OSINT LiveViews
   - Test live updates in browser

**Afternoon: Create Simple LiveView**

1. **LiveView Development Tutorial** (4 hours):
   ```elixir
   # Create new LiveView file
   # apps/prismatic_web/lib/prismatic_web/live/onboarding_live.ex
   defmodule PrismaticWeb.OnboardingLive do
     use PrismaticWeb, :live_view

     def mount(_params, _session, socket) do
       {:ok, assign(socket, :onboarding_steps, get_onboarding_steps())}
     end

     def render(assigns) do
       ~H"""
       <div>
         <h1>Developer Onboarding Progress</h1>
         <div :for={step <- @onboarding_steps} class="mb-4">
           <div class={"p-4 rounded #{if step.completed, do: "bg-green-100", else: "bg-gray-100"}"}>
             <h3 class="font-bold"><%= step.title %></h3>
             <p><%= step.description %></p>
             <span class={"badge #{if step.completed, do: "badge-success", else: "badge-warning"}"}>
               <%= if step.completed, do: "✓ Complete", else: "⏳ Pending" %>
             </span>
           </div>
         </div>
       </div>
       """
     end

     defp get_onboarding_steps do
       [
         %{title: "Environment Setup", description: "Install dependencies", completed: true},
         %{title: "Architecture Study", description: "Understand system", completed: true},
         %{title: "Development Workflow", description: "Learn dev process", completed: false}
       ]
     end
   end
   ```

   ```elixir
   # Add route in router.ex
   # Add to apps/prismatic_web/lib/prismatic_web/router.ex
   live "/onboarding", OnboardingLive
   ```

**Success Criteria**:
- [ ] Successfully create new LiveView
- [ ] Can access LiveView at /onboarding
- [ ] Understand PubSub real-time updates
- [ ] Can modify and see changes instantly

## Week 1 Completion

### Final Assessment

**Knowledge Verification**:
```bash
# Run comprehensive verification
mix test
mix quality.gates
mix compile --warnings-as-errors

# Test your understanding
./.aiad/bin/aiad index
./scripts/git-trees.sh stats
```

**Practical Skills Check**:
1. **Start system from scratch**: Can you start the entire platform?
2. **Navigate codebase**: Can you find any module efficiently?
3. **Debug issues**: Can you diagnose a startup problem?
4. **Make changes**: Can you add a simple feature?
5. **Run investigations**: Can you execute an OSINT investigation?

### Week 1 Deliverables

**Required Submissions**:
1. **Onboarding Report**: Document any setup issues encountered
2. **Test Agent**: Your `onboarding-specialist` agent specification
3. **Simple LiveView**: Your onboarding progress LiveView
4. **First PR**: Small improvement or documentation fix

### Next Steps (Week 2+)

**Advanced Topics**:
- Hot code swapping and `code_change/3` patterns
- Complex agent orchestration scenarios
- Production deployment process
- Performance monitoring and optimization
- Garden legacy code exploration
- Contributing to AIAD standard evolution

**Specialization Paths**:
- **OSINT Specialist**: Focus on intelligence gathering and analysis
- **Agent Developer**: Build new AI agents and coordination systems
- **Infrastructure Engineer**: Work on storage, deployment, monitoring
- **Frontend Developer**: Enhance LiveView interfaces and UX
- **Platform Architect**: Design cross-domain integrations

## Common Onboarding Issues

### Setup Problems

**Issue**: `mix deps.get` fails with compilation errors
```bash
# Solution: Clean and rebuild
mix deps.clean --all
mix deps.get
mix deps.compile
```

**Issue**: PostgreSQL connection refused
```bash
# Solution: Check PostgreSQL service
brew services restart postgresql@15
createdb prismatic_dev
mix ecto.create
```

**Issue**: Redis connection issues
```bash
# Solution: Start Redis service
brew services start redis
redis-cli ping  # Should return "PONG"
```

**Issue**: Meilisearch not responding
```bash
# Solution: Start Meilisearch
brew services start meilisearch
curl http://localhost:7700/health  # Should return OK
```

### Application Problems

**Issue**: Application won't start - supervision tree errors
```bash
# Solution: Check for conditional supervisors
# Some supervisors only start in production mode
# Check config/dev.exs for disabled features
```

**Issue**: OSINT sources not loading
```bash
# Solution: Run bootstrap script
./scripts/bootstrap_osint_tools.sh
# This initializes the 27K+ source registry
```

**Issue**: MCP server not responding
```bash
# Solution: Check MCP configuration
# Verify MCP_TOKEN is set in environment
# Check that blackboard storage is initialized
```

### Development Workflow Issues

**Issue**: Quality gates failing
```bash
# Solution: Run individual checks
mix credo                    # Code style
mix dialyzer                # Type checking
mix test                    # Test suite
mix compile --warnings-as-errors  # Compilation
```

**Issue**: Agent not found in registry
```bash
# Solution: Re-index agents
./.aiad/bin/aiad index
# Verify agent spec format is correct
```

**Issue**: LiveView not updating in real-time
```bash
# Solution: Check PubSub configuration
# Verify Phoenix.PubSub is running
# Check that LiveView subscribes to correct topic
```

## Resources

### Essential Reading
- **Elixir Documentation**: https://elixir-lang.org/docs.html
- **Phoenix Framework**: https://hexdocs.pm/phoenix
- **LiveView Guide**: https://hexdocs.pm/phoenix_live_view
- **OTP Design Principles**: https://erlang.org/doc/design_principles

### Platform-Specific Docs
- `docs/ARCHITECTURE.md` - System architecture
- `docs/OPERATIONS.md` - Production operations
- `.claude/AGENT_REGISTRY.md` - All 370 agents
- `.claude/COMMAND_REGISTRY.md` - All 186 commands

### Development Tools
- **Observer**: `:observer.start()` - Process monitoring
- **Git Trees**: `./scripts/git-trees.sh` - Fast codebase navigation
- **Quality Gates**: `mix quality.gates` - Comprehensive quality checking
- **AIAD Indexer**: `./.aiad/bin/aiad index` - Agent discovery

### Community Resources
- **Elixir Forum**: https://elixirforum.com
- **Discord**: ElixirLang Discord server
- **GitHub**: Explore open-source Phoenix applications

---

**Welcome to the Prismatic Platform! 🎉**

You're joining a sophisticated AI-assisted intelligence platform with 20+ years of evolution, 370 autonomous agents, and cutting-edge capabilities. The learning curve is steep but rewarding.

**Remember**: This platform was built for autonomous operation. Your goal is to understand it well enough to extend and maintain it independently.

---

**Document Status**: Living Document - Updated based on onboarding feedback
**Maintainer**: Platform Development Team
**Next Review**: After each new developer onboards

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
