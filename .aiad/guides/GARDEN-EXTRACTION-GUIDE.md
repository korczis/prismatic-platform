# Garden Extraction Guide

**Version**: 1.0.0
**Purpose**: Step-by-step guide for extracting components from garden repositories
**Last Updated**: 2025-12-15
**Maintainer**: GARDENER SUPREME

---

## Quick Start

```bash
# 1. Preview extraction
/garden-extract blackboard --from=sig --to=apps/prismatic_agents --preview

# 2. Execute extraction
/garden-extract blackboard --from=sig --to=apps/prismatic_agents --execute

# 3. Verify
mix compile --warnings-as-errors && mix test && mix credo --strict
```

---

## Extraction Workflow

### Step 1: Identify Component

Before extraction, confirm:

- [ ] Component identified in garden catalog
- [ ] Target app in prismatic-platform exists
- [ ] No conflicting implementations
- [ ] Dependencies understood

**Command**:
```bash
/garden-extract --list --filter=ready
```

### Step 2: Analyze Dependencies

Map all dependencies for clean extraction:

```bash
/garden-analyze dependencies --component=[name] --from=[repo]
```

**Expected Output**:
```
Component: blackboard
Source: garden/sig/lib/sig/blackboard/

Dependencies:
  Internal:
    - Sig.PubSub (can be replaced with Phoenix.PubSub)
    - Sig.Registry (standard Registry)
  External:
    - phoenix_pubsub ~> 2.0

Files:
  - blackboard.ex (main module)
  - knowledge_space.ex (data structure)
  - subscriber.ex (subscription handling)
  - coordinator.ex (orchestration)

Tests:
  - test/sig/blackboard_test.exs
  - test/sig/blackboard/integration_test.exs
```

### Step 3: Preview Extraction

Always preview before executing:

```bash
/garden-extract [component] --from=[repo] --to=[app] --preview
```

**Preview Output**:
```
Extraction Preview: blackboard
================================

Namespace Transformations:
  Sig.Blackboard -> PrismaticAgents.Blackboard
  Sig.Blackboard.KnowledgeSpace -> PrismaticAgents.Blackboard.KnowledgeSpace
  Sig.Blackboard.Subscriber -> PrismaticAgents.Blackboard.Subscriber

Files to Create:
  apps/prismatic_agents/lib/prismatic_agents/blackboard/blackboard.ex
  apps/prismatic_agents/lib/prismatic_agents/blackboard/knowledge_space.ex
  apps/prismatic_agents/lib/prismatic_agents/blackboard/subscriber.ex

Tests to Create:
  apps/prismatic_agents/test/prismatic_agents/blackboard_test.exs

Dependencies to Add:
  {:phoenix_pubsub, "~> 2.0"} (already present)

Potential Conflicts:
  None detected

Proceed with extraction? [y/N]
```

### Step 4: Execute Extraction

```bash
/garden-extract [component] --from=[repo] --to=[app] --execute
```

**Execution Steps** (automatic):
1. Create target directories
2. Copy and transform files
3. Apply namespace transformations
4. Copy and transform tests
5. Update mix.exs dependencies
6. Generate migration notes

### Step 5: Post-Extraction Verification

```bash
# Compile check
mix compile --warnings-as-errors

# Run tests
mix test apps/[target_app]/test/

# Credo check
mix credo --strict apps/[target_app]/

# Dialyzer (optional but recommended)
mix dialyzer
```

### Step 6: Integration

1. **Configure Component**:
```elixir
# config/config.exs
config :prismatic_agents, :blackboard,
  pubsub: PrismaticWeb.PubSub,
  registry: PrismaticAgents.Registry
```

2. **Add to Supervision Tree**:
```elixir
# apps/prismatic_agents/lib/prismatic_agents/application.ex
children = [
  {PrismaticAgents.Blackboard, []},
  # ...
]
```

3. **Wire Dependencies**:
```elixir
# apps/prismatic_agents/mix.exs
defp deps do
  [
    {:phoenix_pubsub, "~> 2.0"},
    # ...
  ]
end
```

### Step 7: Documentation

```bash
# Update knowledge base
/gardener sync knowledge

# Record extraction in AIAD
# Auto-updated by extraction command
```

---

## Component-Specific Guides

### Extracting Blackboard (sig → prismatic_agents)

```bash
# Full command
/garden-extract blackboard --from=sig --to=apps/prismatic_agents --execute

# Manual steps if needed:
cp garden/sig/lib/sig/blackboard/*.ex apps/prismatic_agents/lib/prismatic_agents/blackboard/

# Transform namespaces
sed -i '' 's/Sig\.Blackboard/PrismaticAgents.Blackboard/g' apps/prismatic_agents/lib/prismatic_agents/blackboard/*.ex
sed -i '' 's/defmodule Sig\./defmodule PrismaticAgents./g' apps/prismatic_agents/lib/prismatic_agents/blackboard/*.ex
```

### Extracting OSINT Providers (sig → prismatic_osint_sources)

```bash
# Full command
/garden-extract osint_providers --from=sig --to=apps/prismatic_osint_sources --execute

# This is a large extraction (50+ files)
# Consider extracting specific providers:
/garden-extract osint_providers --from=sig --to=apps/prismatic_osint_sources --filter="justice,ares,dph"
```

### Extracting KuzuDB Client (kuzu-ex → prismatic_storage_kuzudb)

```bash
# Full command
/garden-extract kuzu_client --from=kuzu-ex --to=apps/prismatic_storage_kuzudb --execute

# Note: Requires KuzuDB runtime
# Add to mix.exs:
# {:kuzu, "~> 0.1"}
```

### Extracting Browser Pool (browser-scout → prismatic_crawlers)

```bash
# Full command
/garden-extract browser_pool --from=browser-scout --to=apps/prismatic_crawlers --execute

# Note: Requires Playwright
# Add to mix.exs:
# {:playwright, "~> 1.40"}
```

### Extracting Rust NIFs (v6 → prismatic_perf)

```bash
# Full command
/garden-extract rust_nifs --from=v6 --to=apps/prismatic_perf --execute

# Note: Requires Rust toolchain
# Manual Cargo.toml setup may be needed

# Verify Rust compilation
cd apps/prismatic_perf/native/prismatic_nif
cargo build --release
```

---

## Namespace Transformation Rules

### Standard Transformations

| Source Pattern | Target Pattern |
|----------------|----------------|
| `Sig.*` | `Prismatic*` or app-specific |
| `KuzuEx.*` | `PrismaticStorage.Kuzudb.*` |
| `BrowserScout.*` | `PrismaticCrawlers.Browser.*` |
| `V6.*` | `PrismaticPerf.*` |

### Custom Transformations

```bash
# Override default transformation
/garden-extract component --namespace-map="Sig.Blackboard=MyApp.Coordination"
```

### Transformation File

Create `.garden-extract.yaml` for complex extractions:

```yaml
extraction:
  component: blackboard
  from: sig
  to: apps/prismatic_agents

namespaces:
  Sig.Blackboard: PrismaticAgents.Blackboard
  Sig.Blackboard.KnowledgeSpace: PrismaticAgents.Blackboard.Knowledge
  Sig.PubSub: Phoenix.PubSub

replacements:
  - pattern: "@pubsub Sig.PubSub"
    replace: "@pubsub PrismaticWeb.PubSub"

exclude_files:
  - "*_test.exs"  # Migrate tests separately

post_extraction:
  - "mix format apps/prismatic_agents/lib/**/*.ex"
  - "mix compile"
```

---

## Troubleshooting

### Namespace Conflicts

**Problem**: Target namespace already exists.

**Solution**:
```bash
# Check for conflicts
/garden-extract component --check-conflicts

# Use alternative namespace
/garden-extract component --namespace-prefix=Legacy
```

### Missing Dependencies

**Problem**: Extracted code references unavailable dependencies.

**Solution**:
```bash
# List dependencies
/garden-analyze dependencies --component=[name]

# Add to mix.exs or find alternatives
# Common replacements:
#   HTTPoison -> Req
#   Poison -> Jason
#   Timex -> DateTime (stdlib)
```

### Test Failures

**Problem**: Extracted tests fail.

**Solution**:
```bash
# Check test dependencies
mix test apps/[app]/ --trace

# Common issues:
# 1. Missing test helpers - copy from source
# 2. Hardcoded namespaces - update references
# 3. Database fixtures - migrate or mock
```

### Compilation Warnings

**Problem**: Warnings after extraction.

**Solution**:
```bash
# Identify warnings
mix compile 2>&1 | grep -i warning

# Common fixes:
# 1. Unused variables - prefix with _
# 2. Deprecated functions - update to modern equivalents
# 3. Missing @impl - add annotations
```

---

## Quality Gates

### Pre-Extraction Checklist

- [ ] Component in garden catalog
- [ ] Dependencies documented
- [ ] Target app exists
- [ ] No namespace conflicts
- [ ] Tests identified

### Post-Extraction Checklist

- [ ] `mix compile --warnings-as-errors` passes
- [ ] `mix test` passes
- [ ] `mix credo --strict` passes
- [ ] Documentation updated
- [ ] Knowledge base synced
- [ ] ADR created (if significant)

---

## Best Practices

### 1. Preview First, Always

```bash
# Always preview
/garden-extract component --preview

# Never blind execute
# /garden-extract component --execute --force  # DON'T DO THIS
```

### 2. Extract Incrementally

```bash
# Start with core module
/garden-extract blackboard/core --from=sig --to=apps/prismatic_agents

# Then add features
/garden-extract blackboard/subscriber --from=sig --to=apps/prismatic_agents
```

### 3. Preserve Original Context

```elixir
# Add source attribution in moduledoc
@moduledoc """
Blackboard system for multi-agent coordination.

## Origin
Extracted from `garden/sig/lib/sig/blackboard/`
Original author: korczis
Extraction date: 2025-12-15

## Changes from Original
- Namespace: Sig.Blackboard → PrismaticAgents.Blackboard
- PubSub: Sig.PubSub → PrismaticWeb.PubSub
"""
```

### 4. Document Decisions

Create ADR for significant extractions:

```markdown
# ADR-XXXX: Extract Blackboard from sig

## Status
Accepted

## Context
Need multi-agent coordination in prismatic_agents.
Blackboard pattern exists in sig, battle-tested.

## Decision
Extract Sig.Blackboard → PrismaticAgents.Blackboard

## Consequences
- Reuse proven implementation
- Maintain compatibility with sig updates
- Need to adapt PubSub configuration
```

---

**Classification**: Extraction Guide v1.0
**Purpose**: Step-by-step extraction instructions
**Maintained By**: GARDENER SUPREME

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
