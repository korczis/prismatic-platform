---
"name": "analyze"
"description": "Deep system analysis with repository archaeology, dependency mapping, and technical debt assessment for legacy system integration"
"argument-hint": "[REPOSITORY-PATH] [ANALYSIS-TYPE]"
"allowed-tools": "Task, Read, Write, Edit, Grep, Glob, Bash"
"version": "1.0.0"
"category": "strategic-analysis"
"classification": "REPOSITORY_ARCHAEOLOGY"
"operational-authority": "Multi-Agent Repository Analysis + Code Archaeology Authority"
"mission-type": "Deep System Analysis with Repository Investigation and Integration Planning"
"auto-routing": "INTELLIGENT EXPERT DISCOVERY"
"output": "ANALYSIS REPORT + DEPENDENCY MAPS + TECHNICAL DEBT ASSESSMENT + INTEGRATION RECOMMENDATIONS + MIGRATION STRATEGY"
"requires-user-input": "false"
"interactive": "false"
"estimated-duration": "15-45 minutes"
"success-metrics": "Architecture discovered, dependencies mapped, valuable functionality identified, integration recommendations generated"
"quality-gates": "Analysis completeness, accuracy validation, dependency verification, recommendation feasibility"
"agent-fallbacks": "repository-analysis-expert, consolidation-architect, elixir-core-specialist"
"emergency-escalation": "prismatic-supreme-commander"
"priority-handling": "critical-dependencies-first"
"batch-processing": "true"
"parallel-execution": "true"
"model": "claude-sonnet-4-20250514"
---

<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/analyze`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# 🔍 /analyze - Repository Analysis Command

| Attribute | Value |
|-----------|-------|
| **Classification** | REPOSITORY ARCHAEOLOGY |
| **Operational Authority** | Multi-Agent Repository Analysis |
| **Mission Type** | Deep System Analysis |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY |
| **Output** | ANALYSIS REPORT + DEPENDENCY MAPS + RECOMMENDATIONS |

Comprehensive repository analysis with code archaeology, dependency mapping, and technical debt assessment for legacy system integration.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Repository Path** | $1 (path to repository for analysis) |
| **Analysis Type** | $2 (architecture\|dependencies\|technical-debt\|integration) |
| **Agent Discovery** | AUTOMATIC (repository + domain experts) |
| **Analysis Depth** | COMPREHENSIVE (structure, patterns, integrations) |
| **Output Format** | Reports, dependency graphs, recommendations |

## Command Workflow

```
USER INPUT: /analyze "~/dev/legacy-system" "architecture"
    ↓
PHASE 1: REPOSITORY DISCOVERY
    ├── Repository structure analysis
    ├── Technology stack identification
    ├── Configuration parsing
    ├── Documentation discovery
    └── Initial assessment
    ↓
PHASE 2: AGENT DISCOVERY
    ├── Identify repository technologies
    ├── Select domain specialists
    ├── Include architecture experts
    └── Assemble analysis team
    ↓
PHASE 3: CODEBASE ARCHAEOLOGY
    ├── Code structure analysis
    ├── Pattern recognition
    ├── API surface discovery
    ├── Database schema analysis
    ├── Configuration analysis
    └── Documentation analysis
    ↓
PHASE 4: DEPENDENCY MAPPING
    ├── External dependencies
    ├── Internal module dependencies
    ├── Service dependencies
    ├── Database dependencies
    └── Infrastructure dependencies
    ↓
PHASE 5: TECHNICAL DEBT ASSESSMENT
    ├── Code quality analysis
    ├── Security vulnerability scan
    ├── Performance bottlenecks
    ├── Outdated dependencies
    └── Maintenance burden
    ↓
PHASE 6: INTEGRATION RECOMMENDATIONS
    ├── Migration strategies
    ├── Integration patterns
    ├── Risk assessment
    ├── Implementation roadmap
    └── Deliverable: Complete analysis package
```

## Agent Discovery Algorithm

**Repository Analysis Team Selection**:

1. **Repository Expertise** (40%):
   - Always include: repository-analysis-expert (lead)
   - Code archaeology specialists
   - Dependency analysis experts

2. **Technology Matching** (35%):
   - Elixir repos → elixir-core-specialist
   - Phoenix apps → phoenix-liveview-specialist
   - JavaScript → frontend specialists
   - Python → python-specialist (if available)
   - Database-heavy → database-core-specialist

3. **Domain Matching** (25%):
   - Legacy systems → legacy-integration-specialist
   - Storage systems → storage-architecture-expert
   - OSINT systems → osint specialists
   - Enterprise apps → consolidation-architect

## Analysis Types

### 1. Architecture Analysis

**Purpose**: Understand system architecture and design patterns

```bash
/analyze "~/dev/legacy-crm" "architecture"
```

**Analysis Components**:
- System architecture discovery
- Design pattern identification
- Module relationships
- API boundaries
- Data flow analysis

**Output**:
```
architecture-analysis-[repo]-[timestamp]/
├── system-architecture.md
├── module-dependency-graph.svg
├── api-surface-analysis.md
├── design-patterns-identified.md
└── architectural-recommendations.md
```

### 2. Dependencies Analysis

**Purpose**: Map all dependencies and integration points

```bash
/analyze "~/dev/legacy-api" "dependencies"
```

**Analysis Components**:
- External library dependencies
- Service dependencies
- Database dependencies
- Configuration dependencies
- Environment dependencies

**Output**:
```
dependency-analysis-[repo]-[timestamp]/
├── dependency-tree.md
├── external-dependencies.csv
├── service-integrations.md
├── database-schemas.md
└── migration-impact-assessment.md
```

### 3. Technical Debt Analysis

**Purpose**: Assess code quality and maintenance burden

```bash
/analyze "~/dev/legacy-monolith" "technical-debt"
```

**Analysis Components**:
- Code quality metrics
- Security vulnerabilities
- Performance issues
- Outdated dependencies
- Maintenance complexity

**Output**:
```
technical-debt-analysis-[repo]-[timestamp]/
├── code-quality-report.md
├── security-vulnerabilities.md
├── performance-issues.md
├── dependency-audit.md
└── refactoring-recommendations.md
```

### 4. Integration Analysis

**Purpose**: Plan integration with existing systems

```bash
/analyze "~/dev/legacy-auth" "integration"
```

**Analysis Components**:
- Integration pattern recommendations
- API compatibility analysis
- Data migration requirements
- Risk assessment
- Implementation roadmap

**Output**:
```
integration-analysis-[repo]-[timestamp]/
├── integration-strategy.md
├── api-compatibility-matrix.md
├── data-migration-plan.md
├── risk-assessment.md
└── implementation-roadmap.md
```

## Repository Archaeology Techniques

### 1. Code Structure Analysis

```bash
# Analyze file structure and organization
find . -type f -name "*.ex" | head -20
tree -d -L 3

# Identify main modules and entry points
grep -r "defmodule.*\.Application" .
grep -r "use.*Supervisor" .
grep -r "use.*GenServer" .
```

### 2. Pattern Recognition

```elixir
# Identify common patterns
patterns_to_find = [
  # Phoenix patterns
  ~r/use.*Controller/,
  ~r/use.*LiveView/,
  ~r/use.*Schema/,

  # OTP patterns
  ~r/use.*GenServer/,
  ~r/use.*Supervisor/,
  ~r/use.*Agent/,

  # Database patterns
  ~r/Ecto\.Schema/,
  ~r/Ecto\.Changeset/,
  ~r/Repo\./
]
```

### 3. API Surface Discovery

```bash
# Find public APIs
grep -r "def.*(" . | grep -v "defp" | head -20

# Find web endpoints
grep -r "get\|post\|put\|delete\|patch" . | grep -E "(router|controller)"

# Find database schemas
find . -name "*schema*" -o -name "*migration*"
```

### 4. Configuration Analysis

```bash
# Analyze configuration files
find . -name "config*" -type d
find . -name "*.config" -o -name "*.yml" -o -name "*.yaml" -o -name "*.json"

# Check environment variables
grep -r "System.get_env\|Application.get_env" .
```

## Usage Examples

### Example 1: Legacy Phoenix Application

```bash
/analyze "~/dev/old-phoenix-app" "architecture"
```

**Repository Structure**:
```
old-phoenix-app/
├── lib/
│   ├── my_app/
│   │   ├── accounts/
│   │   ├── billing/
│   │   └── reports/
│   ├── my_app_web/
│   │   ├── controllers/
│   │   ├── live/
│   │   └── views/
├── config/
├── priv/
└── test/
```

**Analysis Results**:

**Architecture Discovered**:
- **Pattern**: Standard Phoenix 1.6 application
- **Context Boundaries**: Accounts, Billing, Reports
- **Web Layer**: Mix of Controllers and LiveView
- **Database**: PostgreSQL with Ecto schemas

**Valuable Functionality**:
- Advanced billing calculation engine (lib/my_app/billing/calculator.ex)
- Custom authentication system (lib/my_app/accounts/auth.ex)
- Reporting dashboard with real-time updates

**Integration Recommendations**:
```elixir
# Extract billing engine as separate package
defmodule PrismaticBilling do
  # Port billing calculation logic
  def calculate_subscription_cost(plan, usage) do
    # Extract from MyApp.Billing.Calculator
  end
end

# Integrate authentication patterns
defmodule PrismaticAuth do
  # Adapt authentication patterns for new system
  def authenticate_user(credentials) do
    # Port from MyApp.Accounts.Auth
  end
end
```

---

### Example 2: Microservice Dependency Analysis

```bash
/analyze "~/dev/legacy-microservices" "dependencies"
```

**Service Dependencies Found**:
```yaml
services:
  user-service:
    depends_on:
      - postgres
      - redis
    integrates_with:
      - auth-service (HTTP)
      - notification-service (message queue)

  billing-service:
    depends_on:
      - postgres
      - stripe-api
    integrates_with:
      - user-service (HTTP)
      - audit-service (events)
```

**Migration Strategy**:
```elixir
# Consolidation approach - merge related services
defmodule PrismaticUserManagement do
  # Combines user-service + auth-service + notification logic

  defmodule Users do
    # Port user management from user-service
  end

  defmodule Auth do
    # Port authentication from auth-service
  end

  defmodule Notifications do
    # Port notification logic
  end
end
```

---

### Example 3: Technical Debt Assessment

```bash
/analyze "~/dev/legacy-monolith" "technical-debt"
```

**Technical Debt Found**:

**High Priority Issues**:
1. **Security**: Outdated Phoenix version (1.4.17 → 1.7.x)
2. **Performance**: N+1 queries in user dashboard
3. **Maintainability**: 1,200-line controller file

**Code Quality Issues**:
```elixir
# BEFORE: Technical debt example
defmodule MyAppWeb.DashboardController do
  # 1,200 lines of mixed responsibilities

  def index(conn, params) do
    users = Enum.map(get_users(), fn user ->
      # N+1 query - loads profile for each user
      profile = Repo.get(Profile, user.profile_id)
      posts = Repo.all(from p in Post, where: p.user_id == ^user.id)
      %{user: user, profile: profile, posts: posts}
    end)

    render(conn, "index.html", users: users)
  end
end

# AFTER: Refactored recommendation
defmodule PrismaticWeb.DashboardLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    users = Users.list_users_with_profiles_and_posts()  # Single query
    {:ok, assign(socket, users: users)}
  end
end
```

**Refactoring Recommendations**:
1. **Extract contexts**: Users, Profiles, Posts
2. **Fix N+1 queries**: Use preloads
3. **Migrate to LiveView**: Better UX, less complexity
4. **Update dependencies**: Phoenix 1.7, latest Ecto

---

### Example 4: Integration Planning

```bash
/analyze "~/dev/legacy-inventory" "integration"
```

**Integration Strategy**:

**Anti-Corruption Layer Pattern**:
```elixir
defmodule PrismaticInventory.LegacyAdapter do
  @moduledoc """
  Anti-corruption layer for legacy inventory system integration
  """

  defstruct [:legacy_client, :cache]

  def new(config) do
    %__MODULE__{
      legacy_client: LegacyInventoryClient.new(config),
      cache: :ets.new(:inventory_cache, [:set, :public])
    }
  end

  def get_product(adapter, legacy_product_id) do
    case :ets.lookup(adapter.cache, legacy_product_id) do
      [{^legacy_product_id, product}] ->
        {:ok, product}

      [] ->
        case LegacyClient.fetch_product(adapter.legacy_client, legacy_product_id) do
          {:ok, legacy_product} ->
            product = transform_legacy_product(legacy_product)
            :ets.insert(adapter.cache, {legacy_product_id, product})
            {:ok, product}

          error ->
            error
        end
    end
  end

  defp transform_legacy_product(legacy_product) do
    %PrismaticInventory.Product{
      id: legacy_product.product_code,
      name: legacy_product.description,
      price: Money.new(legacy_product.price_cents, :USD),
      category: map_legacy_category(legacy_product.category_id)
    }
  end
end
```

**Migration Timeline**:
```
Phase 1 (Weeks 1-2): Anti-corruption layer
├── Build adapter interface
├── Implement data transformation
├── Add caching layer
└── Test with subset of data

Phase 2 (Weeks 3-4): Gradual migration
├── Run systems in parallel
├── Compare data consistency
├── Monitor performance
└── Validate business logic

Phase 3 (Weeks 5-6): Cutover
├── Switch read traffic
├── Switch write traffic
├── Decommission legacy
└── Monitor and optimize
```

## Quality Gates

```
GATE 1: ANALYSIS COMPLETENESS
├── Repository structure mapped
├── All major modules identified
├── Dependencies catalogued
├── Configuration analyzed
└── PASS/FAIL

GATE 2: ACCURACY VALIDATION
├── Pattern recognition verified
├── Technology stack confirmed
├── API surface validated
├── Integration points identified
└── PASS/FAIL

GATE 3: DEPENDENCY VERIFICATION
├── External dependencies verified
├── Service relationships mapped
├── Database schemas documented
├── Configuration dependencies noted
└── PASS/FAIL

GATE 4: RECOMMENDATION FEASIBILITY
├── Integration patterns practical
├── Migration effort estimated
├── Risk assessment complete
├── Implementation roadmap realistic
└── PASS/FAIL
```

## Deliverable Structure

```
repository-analysis-[repo-name]-[timestamp]/
├── executive-summary.md
├── repository-structure/
│   ├── directory-tree.txt
│   ├── file-inventory.csv
│   ├── module-map.md
│   └── entry-points.md
├── technology-analysis/
│   ├── tech-stack.md
│   ├── framework-versions.md
│   ├── dependency-analysis.md
│   └── configuration-analysis.md
├── architecture-analysis/
│   ├── system-architecture.md
│   ├── design-patterns.md
│   ├── module-relationships.svg
│   └── api-surface.md
├── technical-debt/
│   ├── code-quality-metrics.md
│   ├── security-analysis.md
│   ├── performance-issues.md
│   └── refactoring-recommendations.md
├── integration-planning/
│   ├── integration-strategy.md
│   ├── migration-patterns.md
│   ├── risk-assessment.md
│   └── implementation-roadmap.md
└── ANALYSIS-SUMMARY.md
```

## Analysis Tools & Techniques

### Static Analysis Tools
```bash
# Elixir-specific analysis
mix credo --strict
mix dialyzer
mix deps.audit

# General code analysis
cloc .  # Lines of code
scc .   # Detailed code statistics
```

### Dependency Analysis
```bash
# Elixir dependencies
mix deps.tree
mix deps.get --only prod
mix hex.outdated

# System dependencies
ldd executable_file  # Linux
otool -L executable_file  # macOS
```

### Database Analysis
```sql
-- Schema analysis
SELECT table_name, column_name, data_type
FROM information_schema.columns
WHERE table_schema = 'public'
ORDER BY table_name, ordinal_position;

-- Index analysis
SELECT schemaname, tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public';
```

## Performance Metrics

- **Repository Discovery**: 30-60s (depending on size)
- **Agent Discovery**: <500ms
- **Code Analysis**: 2-10 minutes (depending on repository size)
- **Dependency Mapping**: 1-5 minutes
- **Report Generation**: 30-90s
- **Total**: 5-15 minutes for typical repositories

## Related Commands

- `/analyze` → `/integrate` (plan integration strategy)
- `/analyze` → `/migrate` (execute migration plan)
- `/analyze` → `/architect` (make architectural decisions)
- `/analyze` → `/review` (detailed code review)

## Configuration

```bash
/analyze "~/dev/repo" "architecture" --depth=deep --include-tests --export-format=json
```

**Flags**:
- `--depth=[shallow|standard|deep]` - Analysis depth
- `--include-tests` - Include test code in analysis
- `--include-docs` - Analyze documentation
- `--export-format=[markdown|json|csv]` - Output format
- `--focus=[architecture|security|performance]` - Analysis focus

## Tips for Best Results

1. **Clean Repository**: Ensure repository is in clean state
2. **Access Permissions**: Verify read access to all directories
3. **Documentation**: Include any available documentation
4. **Context**: Provide business context when possible
5. **Dependencies**: Ensure dependencies are installed for better analysis

**Good Examples**:
```bash
/analyze "~/dev/legacy-system" "architecture" --depth=deep
/analyze "~/dev/microservice" "dependencies" --include-tests
/analyze "~/dev/monolith" "technical-debt" --focus=security
```

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
