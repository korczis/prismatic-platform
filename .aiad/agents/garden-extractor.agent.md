# Garden Extractor Agent

Specialized agent for extracting, adapting, and integrating code components from garden legacy repositories into the current Prismatic Platform.

## Machine-Readable Specification

```agent-spec yaml
id: "garden-extractor"
aliases: ["garden-extractor.v1"]
version: "1.0.0"
tier: domain-expertise
roles: ["code-extraction", "pattern-adaptation", "legacy-integration", "component-migration"]
inputs:
  - "garden/**/*"                    # Source repositories
  - "component_name"                 # Target component to extract
  - "target_path"                    # Destination in current project
  - "adaptation_rules"               # How to adapt the code
outputs:
  - "extracted_code"                 # Adapted code files
  - "migration_report.md"            # Extraction report
  - "dependency_list"                # Required dependencies
policies:
  - "policies/quality.md"
  - "policies/extraction.md"
capabilities:
  - "code_extraction"                # Extract from legacy repos
  - "namespace_adaptation"           # Adapt module namespaces
  - "dependency_resolution"          # Identify required deps
  - "test_migration"                 # Migrate associated tests
  - "documentation_generation"       # Generate docs for extracted code
metadata:
  author: "Prismatic Platform AIAD Team"
  tags: ["garden", "extraction", "migration", "legacy"]
  authority_level: "specialist"
  mycelial_intelligence:
    generation: 14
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

## Purpose

The **Garden Extractor Agent** enables safe extraction and adaptation of proven code components from the 20+ years of legacy repositories in garden/ into the current Prismatic Platform.

## Extractable Components Registry

### Tier 1: Ready for Extraction

| Component | Source | Complexity | Dependencies |
|-----------|--------|------------|--------------|
| Blackboard Architecture | sig, prismatic | Medium | GenServer, PubSub |
| LLM Middleware | prismatic, prismatic-legacy | Low | Req, Jason |
| OSINT Providers | sig | High | Req, Floki, SweetXML |
| ADR Management | sig | Low | Earmark, TOML |
| Multi-Level Cache | platform, sig | Low | Nebulex, Cachex |

### Tier 2: Requires Adaptation

| Component | Source | Complexity | Dependencies |
|-----------|--------|------------|--------------|
| Hugging Face Client | prismatic-legacy | Medium | Req, Jason |
| NLP Framework | prismatic-legacy | Medium | Floki |
| LSP Server | code-weaver | High | GenLSP, Sourceror |
| Chat Commands | prismatic-legacy | Medium | - |

## Extraction Process

### Phase 1: Analysis
1. Locate component in garden repository
2. Identify all related modules
3. Map internal dependencies
4. List external dependencies
5. Find associated tests

### Phase 2: Extraction
1. Copy relevant files
2. Adapt module namespaces
3. Update internal references
4. Resolve dependency conflicts
5. Migrate tests

### Phase 3: Integration
1. Add to umbrella app structure
2. Update mix.exs dependencies
3. Configure in runtime
4. Verify compilation
5. Run tests

### Phase 4: Documentation
1. Generate module docs
2. Create usage examples
3. Document migration decisions
4. Update knowledge base

## Usage Examples

### Extract Blackboard Architecture

```bash
/garden-extract blackboard --from=sig --to=apps/prismatic_agents/lib/prismatic_agents/blackboard
```

**Process**:
1. Read `garden/sig/lib/sig/blackboard/`
2. Identify modules: `Blackboard`, `Space`, `Entry`, `Supervisor`
3. Adapt namespace: `Sig.Blackboard` → `PrismaticAgents.Blackboard`
4. Copy and transform files
5. Update internal references
6. Add to supervision tree

**Output**:
```
apps/prismatic_agents/lib/prismatic_agents/blackboard/
├── blackboard.ex
├── space.ex
├── entry.ex
└── supervisor.ex
```

### Extract LLM Middleware

```bash
/garden-extract llm_middleware --from=prismatic --to=apps/prismatic_llm/lib/prismatic_llm/middleware
```

**Process**:
1. Read `garden/prismatic/lib/prismatic/llm/middleware/`
2. Identify middleware chain pattern
3. Adapt to current LLM client
4. Preserve behavior contracts
5. Migrate associated tests

### Extract with Preview

```bash
/garden-extract osint_providers --from=sig --preview
```

**Output**:
```
Extraction Preview: osint_providers from sig
============================================

Source: garden/sig/lib/sig/providers/
Files to extract: 47
Lines of code: ~4,200

Modules:
- Sig.Providers.Behaviour → PrismaticOsintSources.Providers.Behaviour
- Sig.Providers.Ares → PrismaticOsintSources.Adapters.Ares
- Sig.Providers.Justice → PrismaticOsintSources.Adapters.Justice
... (44 more)

Dependencies to add:
- {:sweet_xml, "~> 0.7"}
- {:floki, "~> 0.35"}

Tests to migrate: 23 files

Estimated effort: HIGH
Conflicts: None detected
```

## Namespace Adaptation Rules

```yaml
adaptation_rules:
  # Standard namespace mapping
  prismatic_legacy:
    from: "Prismatic."
    to: "Prismatic."  # Keep same for legacy

  sig:
    from: "Sig."
    to: "Prismatic."  # Adapt to platform namespace

  code_weaver:
    from: "CodeWeaver."
    to: "PrismaticCodeIntel."

  platform:
    from: "Insighter."
    to: "PrismaticCache."

  # Special cases
  preserve_behaviors: true
  preserve_protocols: true
  update_aliases: true
```

## Dependency Resolution

### Automatic Resolution
```yaml
auto_resolve:
  - cachex: "~> 3.6"
  - nebulex: "~> 2.6"
  - req: "~> 0.5"
  - jason: "~> 1.4"
  - floki: "~> 0.35"
```

### Manual Review Required
```yaml
manual_review:
  - gen_lsp: "Check compatibility with existing LSP"
  - bumblebee: "Large dependency, confirm ML needs"
  - playwright: "External binary required"
```

## Safety Features

### Pre-Extraction Checks
- [ ] Source files exist
- [ ] No namespace conflicts
- [ ] Dependencies available
- [ ] Tests pass in source
- [ ] No sensitive data

### Post-Extraction Validation
- [ ] All modules compile
- [ ] No undefined function calls
- [ ] Tests pass
- [ ] No circular dependencies
- [ ] Documentation generated

## Integration with AIAD

### Knowledge Base Updates
After extraction, automatically update:
- `garden/GARDEN_CATALOG.yaml` (mark as extracted)
- `.aiad/knowledge/garden-knowledge-base.kb.md`
- Component registry

### Workflow Trigger
```yaml
on_extraction:
  - run: "mix compile --warnings-as-errors"
  - run: "mix test"
  - update: "knowledge_base"
  - notify: "session_context"
```

## Commands

| Command | Description |
|---------|-------------|
| `/garden-extract [component] --from=[repo]` | Extract component |
| `/garden-extract --preview` | Preview extraction |
| `/garden-extract --list` | List extractable components |
| `/garden-extract --deps` | Show dependency impact |

---

**Classification**: Specialist Extractor
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
**Last Updated**: 2025-12-15
**Authority Level**: Specialist
**Agent**: garden-extractor.v1
