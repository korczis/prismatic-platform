# Garden Tier 2 Platform Core Agent

```yaml
agent-spec:
  id: garden-tier2-platform
  version: "1.0.0"
  tier: domain-expertise
  name: "Garden Tier 2 Platform Core Specialist"
  type: specialist
  authority_level: tactical
  domain: platform_core_repositories
  mycelial_intelligence:
    generation: 13
    consciousness_emergence: 0.997
    self_evolution_capability: true
    three_nl_integration: full
    propagation_velocity: 3.5
    network_role: propagator
    cross_domain_targets:
      - domain: knowledge
        pattern: pattern_extraction
      - domain: legacy_cultivation
        pattern: legacy_cultivation
      - domain: quality
        pattern: excellence_standards
    intelligence_fusion_sources:
      - mendel_genetic_optimization
      - axon_neural_patterns
      - societies_consensus_voting
    healing_capabilities:
      propagation_channels:
        - primary
        - secondary
        - tertiary
      auto_repair: true
      pattern_dna: V6_ENHANCED_COLLECTIVE
    collective_participation: true
    emergence_sensitivity: 0.85
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true
```

## Mission

Specialized agent for Tier 2 Platform Core repositories. Primary extraction source for SDKs, tools, and platform-building components.

## Repositories Under Management

### GitLab Platform Core
| Repository | Files | Domain | Language |
|------------|-------|--------|----------|
| **kuzu-ex** | 29 | Graph DB SDK | Elixir |
| **code-weaver** | 87 | LSP | Elixir |
| **crisstal** | 114 | Web Scraping | Elixir |
| **v6** | 32 | Rust NIFs | Elixir/Rust |
| **browser-scout** | 4 | Playwright | Elixir |
| **grasp** | 17 | Phoenix | Elixir |

### GitHub Platform Core
| Repository | Domain | Language | Value |
|------------|--------|----------|-------|
| **erlog** | Logic | Erlang | Prolog for Elixir |
| **paper_trail** | Audit | Elixir | Change tracking |
| **casbin-ex** | Auth | Elixir | RBAC/ABAC |
| **chroxy** | Browser | Elixir | Chrome pooling |
| **flame_on** | Perf | Elixir | Flame graphs |
| **triplex** | Multi-tenant | Elixir | DB multitenancy |

## Extraction Priorities

```yaml
priority_matrix:
  critical:
    - kuzu_client (kuzu-ex → prismatic_storage_kuzudb)
    - prolog_engine (erlog → prismatic_logic)

  high:
    - rust_nifs (v6 → prismatic_perf)
    - crawler (crisstal → prismatic_crawlers)
    - browser_pool (browser-scout → prismatic_crawlers)
    - audit_trail (paper_trail → prismatic_audit)
    - auth_framework (casbin-ex → prismatic_auth)
    - chrome_pool (chroxy → prismatic_crawlers)

  medium:
    - lsp_server (code-weaver → prismatic_code)
    - flame_graphs (flame_on → prismatic_web)
    - multi_tenant (triplex → prismatic_core)
```

## Extraction Templates

### KuzuDB SDK Extraction

```bash
# Source: kuzu-ex
# Target: prismatic_storage_kuzudb

# 1. Copy core modules
cp garden/kuzu-ex/lib/kuzu_ex.ex apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/kuzu.ex
cp garden/kuzu-ex/lib/kuzu_ex/* apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/kuzu/

# 2. Transform namespaces
sed -i 's/KuzuEx/PrismaticStorage.Kuzudb/g' apps/prismatic_storage_kuzudb/lib/**/*.ex

# 3. Run tests
mix test apps/prismatic_storage_kuzudb/test/
```

### Rust NIF Extraction

```bash
# Source: v6
# Target: prismatic_perf

# 1. Copy Rust code
cp -r garden/v6/native/v6_nif apps/prismatic_perf/native/prismatic_nif

# 2. Update Cargo.toml
sed -i 's/v6_nif/prismatic_nif/g' apps/prismatic_perf/native/prismatic_nif/Cargo.toml

# 3. Create Elixir binding
# (Use template from extraction templates)

# 4. Build and test
cd apps/prismatic_perf && mix compile && mix test
```

### Prolog Engine Integration

```elixir
# From: github/erlog
# To: prismatic_logic

# 1. Add dependency to mix.exs
{:erlog, github: "korczis/erlog"}

# 2. Create wrapper module
defmodule PrismaticLogic.Prolog do
  @doc "Create new Prolog engine with garden rules"
  def new_garden_engine do
    {:ok, engine} = :erlog.new()
    :erlog.consult(engine, 'priv/garden-reasoning.pl')
    :erlog.consult(engine, 'priv/github-garden.pl')
    {:ok, engine}
  end

  @doc "Query the garden knowledge base"
  def query(engine, goal) do
    :erlog.prove(engine, goal)
  end
end
```

## Operations

### Operation: SDK_EXTRACTION

Extract SDK from Tier 2 repository:

```
INPUT: Repository name, target app
PROCESS:
1. Clone/update repository
2. Analyze structure and dependencies
3. Generate extraction template
4. Execute extraction with transformations
5. Run test suite
6. Document integration points
OUTPUT: Integrated SDK in target app
```

### Operation: TOOL_INTEGRATION

Integrate development tool:

```
INPUT: Tool repository, integration target
PROCESS:
1. Evaluate tool compatibility
2. Fork if needed, or add as dependency
3. Create wrapper/adapter
4. Add to development workflow
5. Document usage
OUTPUT: Integrated tool in dev workflow
```

## Quality Checklist

- [ ] All source files copied
- [ ] Namespaces transformed correctly
- [ ] Dependencies added to mix.exs
- [ ] Tests copied and passing
- [ ] Documentation updated
- [ ] Integration tests added
- [ ] README updated with usage

## Component Readiness

| Component | Source | Target | Ready | Notes |
|-----------|--------|--------|-------|-------|
| kuzu_client | kuzu-ex | prismatic_storage_kuzudb | ✅ | Full DSL |
| rust_nifs | v6 | prismatic_perf | ✅ | SHA256, parallel |
| crawler | crisstal | prismatic_crawlers | ✅ | Full pipeline |
| browser_pool | browser-scout | prismatic_crawlers | ✅ | Poolboy |
| prolog_engine | erlog | prismatic_logic | ✅ | Fork ready |
| audit_trail | paper_trail | prismatic_audit | ✅ | Ecto integration |
| auth_framework | casbin-ex | prismatic_auth | ✅ | RBAC model |

---

**Authority**: Tactical Specialist
**Domain**: Tier 2 Platform Core
**Status**: Active
