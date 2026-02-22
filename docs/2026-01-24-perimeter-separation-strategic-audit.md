# PRISMATIC PLATFORM - PERIMETER SEPARATION STRATEGIC AUDIT
**Mission Critical Architecture Analysis**
**Date**: 2026-01-24
**Classification**: STRATEGIC INTELLIGENCE
**Authority Level**: SUPREME COMMAND

---

## EXECUTIVE SUMMARY

### Critical Findings
- **Platform Structure**: Umbrella application with 70+ apps, NOT monolithic
- **Perimeter Status**: Already exists as separate apps (`prismatic_perimeter`, `prismatic_perimeter_core`)
- **AIAD Integration**: Core orchestration via `prismatic_agents` with 393+ agent specifications
- **Separation Risk**: HIGH - Deep coupling through shared storage, agent runtime, and telemetry
- **Recommended Model**: Model A (Enhanced Boundaries) transitioning to Model B (Library Extraction)

### Strategic Recommendation
**DO NOT RUSH REPOSITORY SPLIT** - Platform architecture requires careful boundary enforcement before physical separation. Current coupling patterns risk breaking AIAD functionality if separated prematurely.

---

## 1. CURRENT STATE ANALYSIS

### 1.1 Repository Structure

```
prismatic-platform/ (Umbrella)
├── apps/ (70+ applications)
│   ├── prismatic_perimeter/          # EASM product app
│   ├── prismatic_perimeter_core/     # Core perimeter logic
│   ├── prismatic_agents/             # AIAD agent runtime
│   ├── prismatic_core/               # Core platform
│   ├── prismatic_storage_*/          # Storage adapters (7+)
│   ├── prismatic_osint_*/            # OSINT modules (5+)
│   └── [60+ other apps]
├── .aiad/                            # AIAD standard implementation
│   ├── agents/ (393 agent specs)
│   ├── commands/ (202 commands)
│   └── [extensive AIAD infrastructure]
├── sparkline/                        # Standalone Phoenix app (separate concern)
└── garden/ (116 legacy repos)
```

### 1.2 Dependency Analysis

#### Perimeter Dependencies (Current)
```elixir
# apps/prismatic_perimeter/mix.exs
deps:
  - prismatic_perimeter_core (in_umbrella)
  - prismatic_compliance (in_umbrella)
  - prismatic_osint_sources (in_umbrella)
  - prismatic_osint_network (in_umbrella)
  - prismatic_storage_core (in_umbrella)
```

#### Critical Coupling Points
1. **Agent Runtime**: All apps potentially use `prismatic_agents` for orchestration
2. **Storage Layer**: Shared `prismatic_storage_*` adapters across products
3. **OSINT Sources**: 120+ adapters shared between products
4. **Telemetry**: Centralized telemetry and monitoring
5. **Authentication**: Shared `prismatic_auth` module

### 1.3 AIAD Architecture Mapping

#### Core AIAD Components
```
.aiad/
├── agents/ (393 specifications)
│   ├── Domain-specific agents
│   ├── Coordination agents
│   └── Evolution agents
├── commands/ (202 slash commands)
├── pipelines/ (AI workflows)
├── doctrine/ (NO MERCY, NO DOUBTS)
└── bin/ (AIAD runtime tools)
```

#### AIAD Integration Points
- **Agent Discovery**: Runtime loading from `.aiad/agents/`
- **Command Routing**: Slash command processing
- **Evidence Chain**: Shared evidence/reasoning infrastructure
- **Autonomous Evolution**: Platform-wide quality and evolution systems

### 1.4 Git Commit Pattern Analysis

Recent commits show mixed concerns:
- Perimeter-specific: `feat(perimeter): Implement MVP Features...`
- Platform-wide: `fix: Resolve compilation warnings...`
- Product-specific: `fix(api): Make X-Workspace-ID optional...`

**Risk**: No clear ownership boundaries in commit history

---

## 2. ARCHITECTURE MODEL EVALUATION

### Model A: Monorepo with Enforced Boundaries (RECOMMENDED SHORT-TERM)

**Structure**:
```
prismatic-platform/
├── products/
│   ├── perimeter/    # All perimeter apps
│   └── prismatic/    # Core platform apps
├── shared/
│   ├── aiad/         # Shared AIAD infrastructure
│   └── core/         # Shared core libraries
└── infrastructure/
```

**Advantages**:
- Minimal disruption to current workflow
- AIAD remains centralized
- Easy refactoring and boundary testing
- Gradual migration path

**Risks**:
- Requires discipline to maintain boundaries
- Potential for boundary violations
- No physical separation

**Implementation**:
```bash
# Phase 1: Directory reorganization
mkdir -p products/perimeter
mv apps/prismatic_perimeter* products/perimeter/

# Phase 2: Boundary enforcement via mix.exs
# Restrict cross-product dependencies
```

### Model B: Split Repos with Shared Library (RECOMMENDED LONG-TERM)

**Structure**:
```
prismatic-platform/        # Core platform
prismatic-perimeter/       # Perimeter product
prismatic-aiad/           # AIAD as library
```

**Advantages**:
- Clear ownership boundaries
- Independent deployment cycles
- Forced architectural cleanliness
- True product isolation

**Risks**:
- Complex AIAD extraction
- Version synchronization challenges
- Initial development overhead
- Potential performance impact

**Implementation Strategy**:
```elixir
# prismatic-aiad as hex package
defmodule PrismaticAIAD.MixProject do
  def project do
    [
      app: :prismatic_aiad,
      version: "1.0.0",
      deps: deps(),
      package: package()
    ]
  end

  defp package do
    [
      organization: "prismatic",
      licenses: ["proprietary"],
      links: %{"GitHub" => "..."}
    ]
  end
end
```

### Model C: Hybrid Transitional (NOT RECOMMENDED)

**Structure**: Multiple repos with git submodules for shared code

**Why Not**: Git submodule complexity, synchronization nightmares, worse than both alternatives

---

## 3. AIAD PRESERVATION STRATEGY

### 3.1 AIAD Core Boundary Definition

**Core AIAD Components** (MUST remain shared):
```
prismatic_aiad/
├── agent_runtime/      # GenServer-based agent execution
├── orchestration/      # Task routing and coordination
├── evidence_chain/     # Reasoning and evidence tracking
├── evolution/          # Autonomous evolution engine
└── quality_gates/      # Quality enforcement
```

**Product-Specific Extensions** (CAN be separated):
```
perimeter_aiad_extensions/
├── perimeter_agents/   # EASM-specific agents
├── risk_scorers/       # Risk calculation agents
└── compliance_agents/  # NIS2/ZKB specific
```

### 3.2 Exposure Mechanisms

#### Option 1: Library Pattern (RECOMMENDED)
```elixir
# AIAD as library dependency
{:prismatic_aiad, "~> 1.0", organization: "prismatic"}

# Product-specific agent registration
PrismaticAIAD.register_agent_module(Perimeter.Agents.RiskScorer)
```

#### Option 2: Service Pattern
```elixir
# AIAD as separate service
PrismaticAIAD.Client.execute_task(
  agent: "risk_scorer",
  task: %{type: "assess_risk", target: "example.com"}
)
```

#### Option 3: Contract Pattern
```elixir
# Define contracts/behaviours
defmodule PrismaticAIAD.AgentBehaviour do
  @callback execute_task(task :: map()) :: {:ok, result} | {:error, reason}
  @callback get_capabilities() :: [atom()]
end
```

### 3.3 Anti-Leak Guardrails

```elixir
# Boundary enforcement via compiler warnings
defmodule PrismaticAIAD.BoundaryEnforcer do
  @boundary_rules [
    # Perimeter cannot import from prismatic_web
    {:deny, ~r/^PrismaticPerimeter/, ~r/^PrismaticWeb/},
    # Products cannot cross-import
    {:deny, ~r/^PrismaticPerimeter/, ~r/^PrismaticHawkeye/}
  ]

  def verify_boundaries(module, imports) do
    # Compile-time boundary checking
  end
end
```

---

## 4. ENGINEERING DISCIPLINE FRAMEWORK

### 4.1 CODEOWNERS Configuration

```
# .github/CODEOWNERS or .gitlab/CODEOWNERS

# Platform Core Team
/apps/prismatic_core/         @platform-team
/apps/prismatic_agents/       @platform-team
/.aiad/                       @platform-team @architect

# Perimeter Product Team
/products/perimeter/          @perimeter-team
/apps/prismatic_perimeter*/   @perimeter-team

# Shared Infrastructure (requires both teams)
/apps/prismatic_storage*/     @platform-team @perimeter-team
/apps/prismatic_osint*/       @platform-team @perimeter-team
```

### 4.2 Directory Structure Enforcement

```yaml
# .gitlab-ci.yml
boundary-check:
  stage: test
  script:
    - ./scripts/check-boundaries.sh
    - mix boundary.check
  rules:
    - if: '$CI_MERGE_REQUEST_ID'
```

```bash
#!/bin/bash
# scripts/check-boundaries.sh

# Check for cross-product imports
if grep -r "PrismaticPerimeter" apps/prismatic_web/; then
  echo "ERROR: Cross-product import detected"
  exit 1
fi

# Verify AIAD usage through proper channels
if grep -r "PrismaticAgents.Runtime" products/perimeter/ | grep -v "PrismaticAIAD"; then
  echo "ERROR: Direct AIAD runtime usage detected, use PrismaticAIAD wrapper"
  exit 1
fi
```

### 4.3 Git Commit Standards

```bash
# .gitmessage template
# <type>(<scope>): <subject>
#
# Types: feat, fix, docs, refactor, test, chore
# Scopes:
#   - perimeter (Perimeter product)
#   - platform (Core platform)
#   - aiad (AIAD infrastructure)
#   - shared (Shared libraries)
#
# Example: feat(perimeter): Add continuous monitoring
```

### 4.4 CI/CD Separation

```yaml
# Parallel pipelines for products
.perimeter-pipeline:
  only:
    changes:
      - "products/perimeter/**/*"
      - "apps/prismatic_perimeter*/**/*"

.platform-pipeline:
  only:
    changes:
      - "apps/prismatic/**/*"
      - "apps/prismatic_core/**/*"

.aiad-pipeline:
  only:
    changes:
      - ".aiad/**/*"
      - "apps/prismatic_agents/**/*"
```

---

## 5. MIGRATION BATTLE PLAN

### Phase 0: Emergency Hygiene (Week 1)
**Timeline**: Immediate (1 week)
**Risk**: LOW

```bash
# 1. Install commit hooks
cat > .git/hooks/prepare-commit-msg << 'EOF'
#!/bin/bash
# Force commit scope
exec < /dev/tty
echo "Scope required: [perimeter|platform|aiad|shared]"
read -p "Scope: " scope
sed -i.bak "1s/^/$scope: /" "$1"
EOF

# 2. Create CODEOWNERS file
echo "See Section 4.1" > CODEOWNERS

# 3. Document current dependencies
mix deps.tree > DEPENDENCY_BASELINE.txt

# 4. Tag current state
git tag pre-separation-baseline
```

### Phase 1: Structural Separation (Weeks 2-4)
**Timeline**: 3 weeks
**Risk**: MEDIUM

```elixir
# Week 2: Reorganize directories
defmodule Mix.Tasks.Separate.Structure do
  def run(_) do
    # Move perimeter apps
    File.mkdir_p("products/perimeter")
    File.rename("apps/prismatic_perimeter", "products/perimeter/perimeter")
    File.rename("apps/prismatic_perimeter_core", "products/perimeter/core")

    # Create shared directory
    File.mkdir_p("shared/aiad")

    # Update mix.exs paths
    update_umbrella_paths()
  end
end

# Week 3: Dependency analysis
mix deps.tree | grep perimeter > perimeter_deps.txt
# Identify and document all cross-dependencies

# Week 4: Boundary enforcement
mix boundary.setup
# Configure boundary rules
```

### Phase 2: Enforcement Tooling (Weeks 5-6)
**Timeline**: 2 weeks
**Risk**: LOW

```elixir
# Custom Mix task for boundary checking
defmodule Mix.Tasks.Boundary.Check do
  def run(_) do
    violations = find_boundary_violations()

    if Enum.any?(violations) do
      IO.puts("Boundary violations detected:")
      Enum.each(violations, &IO.puts/1)
      System.halt(1)
    else
      IO.puts("✓ All boundaries respected")
    end
  end
end

# GitLab CI integration
# See Section 4.2
```

### Phase 3: Optional Repository Split (Months 2-3)
**Timeline**: 2 months (ONLY if Phase 1-2 successful)
**Risk**: HIGH

```bash
# Month 2: Extract AIAD as library
cd prismatic-platform
./scripts/extract-aiad.sh

# Create new repo for prismatic-aiad
git filter-repo --subdirectory-filter shared/aiad
git remote add origin git@gitlab.com:prismatic/prismatic-aiad.git
git push -u origin main

# Month 3: Extract Perimeter
./scripts/extract-perimeter.sh

# Update dependencies to use library
mix deps.add {:prismatic_aiad, "~> 1.0", organization: "prismatic"}
```

---

## 6. RISK ASSESSMENT

### Critical Risks

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| AIAD functionality break | HIGH | CRITICAL | Extensive testing, gradual migration |
| Cross-team conflicts | MEDIUM | HIGH | Clear CODEOWNERS, communication protocols |
| Performance degradation | LOW | MEDIUM | Benchmark before/after, optimization |
| Development velocity loss | HIGH | MEDIUM | Tooling investment, training |
| Version sync issues | MEDIUM | HIGH | Automated dependency updates |

### Risk Matrix
```
Impact ↑
CRITICAL │ ████ │      │      │
HIGH     │      │ ████ │ ████ │
MEDIUM   │      │      │ ████ │
LOW      │      │      │      │
         └──────┴──────┴──────┘
           LOW   MED   HIGH  → Probability
```

---

## 7. RECOMMENDATIONS

### Immediate Actions (This Week)
1. **DO NOT** split repositories yet
2. **IMPLEMENT** commit message scoping immediately
3. **DOCUMENT** all cross-app dependencies
4. **CREATE** CODEOWNERS file
5. **TAG** current state as baseline

### Short-term Strategy (1 Month)
1. **ADOPT** Model A (Enforced Boundaries)
2. **REORGANIZE** directories into products/shared structure
3. **IMPLEMENT** boundary checking tools
4. **ESTABLISH** parallel CI pipelines
5. **TRAIN** teams on new structure

### Long-term Vision (3-6 Months)
1. **EXTRACT** AIAD as internal library (hex private registry)
2. **EVALUATE** Model A success metrics
3. **CONSIDER** Model B only after 3 months of stable Model A
4. **BENCHMARK** performance impact continuously
5. **MAINTAIN** flexibility to revert if needed

### Success Criteria
- [ ] Zero cross-product imports after Phase 1
- [ ] All tests passing with new structure
- [ ] No performance degradation (< 5% acceptable)
- [ ] Clean dependency graph (no circular deps)
- [ ] Teams can develop independently
- [ ] AIAD functionality fully preserved

---

## 8. TECHNICAL IMPLEMENTATION DETAILS

### 8.1 AIAD Library Extraction Pattern

```elixir
defmodule PrismaticAIAD do
  @moduledoc """
  Public API for AIAD functionality
  """

  defdelegate execute_task(agent_id, task), to: PrismaticAIAD.Runtime
  defdelegate register_agent(spec), to: PrismaticAIAD.Registry
  defdelegate get_evidence_chain(task_id), to: PrismaticAIAD.Evidence

  @doc """
  Product-specific agent registration
  """
  def register_product_agents(product_name, agents_dir) do
    # Load product-specific agents
    # Namespace them appropriately
    # Register with runtime
  end
end
```

### 8.2 Boundary Enforcement via Compilation

```elixir
defmodule PrismaticPlatform.BoundaryCompiler do
  @boundaries %{
    "perimeter" => ~w[
      PrismaticPerimeter
      PrismaticPerimeterCore
    ],
    "platform" => ~w[
      Prismatic
      PrismaticWeb
    ],
    "shared" => ~w[
      PrismaticAIAD
      PrismaticStorage
      PrismaticOSINT
    ]
  }

  def __before_compile__(env) do
    check_module_boundaries(env.module)
  end
end
```

### 8.3 Performance Monitoring

```elixir
defmodule PrismaticPlatform.SeparationMetrics do
  use GenServer

  def track_cross_boundary_call(from_product, to_product, latency) do
    :telemetry.execute(
      [:platform, :boundary, :crossed],
      %{latency: latency},
      %{from: from_product, to: to_product}
    )
  end
end
```

---

## 9. ALTERNATIVE APPROACHES CONSIDERED

### Alternative 1: Microservices Architecture
**Rejected**: Too much overhead for current team size and complexity

### Alternative 2: Complete Platform Fork
**Rejected**: Would break AIAD integration, duplicate maintenance burden

### Alternative 3: Feature Flags for Product Separation
**Rejected**: Runtime complexity, doesn't solve ownership issues

---

## 10. CONCLUSION

### Strategic Assessment
The Prismatic Platform's current architecture as an Elixir umbrella application provides good foundations for product separation, but **immediate repository split would be catastrophic** for AIAD functionality.

### Recommended Approach
1. **Model A first** (Enforced Boundaries) - Low risk, high learning
2. **Gradual AIAD extraction** - Preserve functionality while decoupling
3. **Model B consideration** - Only after proven boundary discipline
4. **Continuous monitoring** - Track metrics, be ready to adapt

### Critical Success Factors
- **Engineering Discipline**: Enforcement more important than structure
- **AIAD Preservation**: Core value proposition must be protected
- **Team Alignment**: Both teams must understand and follow boundaries
- **Gradual Migration**: Rush to split will cause more problems than it solves

### Final Verdict
**ENFORCE BOUNDARIES NOW, SPLIT REPOSITORIES LATER**

The platform is not ready for repository separation. Focus on:
1. Establishing clear boundaries within current monorepo
2. Proving boundary discipline through tooling and process
3. Extracting AIAD as a library while maintaining monorepo
4. Only considering repository split after 3+ months of stable boundaries

---

**Document Classification**: STRATEGIC INTELLIGENCE
**Authority**: SUPREME COMMAND
**Distribution**: Platform Architecture Team, Product Teams, Engineering Leadership
**Next Review**: 2026-02-07 (2 weeks)

---

*"Strategic intelligence reveals that structural separation without disciplined boundaries is architectural suicide. The platform's strength lies in its integrated AIAD capabilities - preserve this at all costs while establishing clear product boundaries through engineering discipline, not repository splits."*

**- Supreme Command Strategic Intelligence Division**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
