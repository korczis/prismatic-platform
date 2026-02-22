# Garden Extraction Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Garden Extraction
**Version**: 1.0.0
**Classification**: Component Migration Operations
**Domain**: Code Extraction + Namespace Adaptation
**Authority**: Garden Extractor
**Created**: 2025-12-15

## Workflow Specification

```yaml
workflow-spec:
  id: "garden-extraction"
  name: "Garden Extraction Workflow"
  version: "1.0.0"
  description: "Safe extraction and adaptation of proven components from garden legacy repositories into Prismatic Platform with namespace transformation and dependency resolution"

  agents:
    primary: "garden-extractor"
    support:
      - "garden-analyzer"
      - "qa-testing-specialist"

  commands:
    primary: "/garden-extract"
    integration:
      - "/garden-analyze"
      - "/test"

  phases:
    - id: "discovery"
      name: "Component Discovery"
      duration: "5min"
      actions:
        - "locate_component"
        - "identify_related_modules"
        - "map_internal_deps"
        - "list_external_deps"
      outputs:
        - "component_manifest"

    - id: "analysis"
      name: "Pre-Extraction Analysis"
      duration: "5min"
      actions:
        - "check_conflicts"
        - "verify_compatibility"
        - "estimate_effort"
        - "plan_adaptation"
      outputs:
        - "extraction_plan"

    - id: "preview"
      name: "Extraction Preview"
      duration: "2min"
      actions:
        - "generate_file_list"
        - "show_namespace_changes"
        - "list_required_deps"
        - "identify_tests"
      outputs:
        - "preview_report"

    - id: "extraction"
      name: "Code Extraction"
      duration: "10min"
      actions:
        - "copy_source_files"
        - "transform_namespaces"
        - "update_references"
        - "adapt_imports"
      outputs:
        - "extracted_files/"

    - id: "test_migration"
      name: "Test Migration"
      duration: "5min"
      actions:
        - "copy_test_files"
        - "transform_test_namespaces"
        - "update_test_helpers"
        - "adapt_fixtures"
      outputs:
        - "test_files/"

    - id: "dependency_resolution"
      name: "Dependency Resolution"
      duration: "5min"
      actions:
        - "identify_missing_deps"
        - "suggest_mix_additions"
        - "check_version_conflicts"
        - "resolve_conflicts"
      outputs:
        - "dependency_changes"

    - id: "validation"
      name: "Extraction Validation"
      duration: "10min"
      actions:
        - "compile_extracted"
        - "run_extracted_tests"
        - "check_coverage"
        - "verify_integration"
      outputs:
        - "validation_report"

  total_duration: "~42min"

  metadata:
    category: "component-migration"
    priority: "normal"
    source: ".aiad/workflows/garden-extraction.workflow.md"
    aiad_version: "1.0.0"
```

## Extractable Components

### Tier 1: Ready for Extraction

| Component | Source | Files | Complexity |
|-----------|--------|-------|------------|
| `blackboard` | sig | 4 | Medium |
| `llm_middleware` | prismatic | 8 | Low |
| `osint_providers` | sig | 50+ | High |
| `adr_management` | sig | 5 | Low |
| `multi_level_cache` | platform | 6 | Low |

### Tier 2: Requires Adaptation

| Component | Source | Files | Complexity |
|-----------|--------|-------|------------|
| `hugging_face_client` | prismatic-legacy | 12 | Medium |
| `nlp_framework` | prismatic-legacy | 15 | Medium |
| `lsp_server` | code-weaver | 20 | High |
| `chat_commands` | prismatic-legacy | 8 | Medium |

## Namespace Transformation Rules

```yaml
transformations:
  sig:
    from: "Sig."
    to: "Prismatic."
    special:
      "Sig.Blackboard": "PrismaticAgents.Blackboard"
      "Sig.Providers": "PrismaticOsintSources.Adapters"

  prismatic:
    from: "Prismatic."
    to: "Prismatic."
    note: "Same namespace, may need app prefix"

  prismatic_legacy:
    from: "Prismatic."
    to: "Prismatic."
    special:
      "HuggingFace": "PrismaticML.HuggingFace"
      "NLP": "PrismaticNLP"

  code_weaver:
    from: "CodeWeaver."
    to: "PrismaticCodeIntel."

  platform:
    from: "Insighter."
    to: "PrismaticStorage."
```

## Workflow Phases

### Phase 1: Component Discovery

Locate and analyze the component:

```elixir
# Find all related files
source_files = Path.wildcard("garden/sig/lib/sig/blackboard/**/*.ex")

# Identify modules
modules = extract_module_names(source_files)
# => [Sig.Blackboard, Sig.Blackboard.Space, Sig.Blackboard.Entry, ...]

# Map internal dependencies
internal_deps = analyze_internal_deps(modules)
# => %{Sig.Blackboard.Space => [Sig.Blackboard.Entry]}

# List external dependencies
external_deps = extract_external_deps(source_files)
# => [:phoenix_pubsub, :jason]
```

### Phase 2: Pre-Extraction Analysis

Verify extraction feasibility:

```yaml
checks:
  conflicts:
    - namespace_collision_check
    - module_name_uniqueness
    - function_name_conflicts

  compatibility:
    - elixir_version_check
    - otp_version_check
    - dependency_version_check

  effort:
    - lines_of_code
    - complexity_estimate
    - test_coverage_estimate
```

### Phase 3: Extraction Preview

Show what will happen:

```
Extraction Preview: blackboard from sig
=======================================

Files to extract (4):
  garden/sig/lib/sig/blackboard/blackboard.ex
  garden/sig/lib/sig/blackboard/space.ex
  garden/sig/lib/sig/blackboard/entry.ex
  garden/sig/lib/sig/blackboard/supervisor.ex

Target location:
  apps/prismatic_agents/lib/prismatic_agents/blackboard/

Namespace transformations:
  Sig.Blackboard         → PrismaticAgents.Blackboard
  Sig.Blackboard.Space   → PrismaticAgents.Blackboard.Space
  Sig.Blackboard.Entry   → PrismaticAgents.Blackboard.Entry

External dependencies:
  - phoenix_pubsub (already present)

Tests to migrate (2):
  garden/sig/test/sig/blackboard_test.exs
  garden/sig/test/sig/blackboard/space_test.exs

Conflicts: None detected
Ready to proceed: YES
```

### Phase 4: Code Extraction

Execute the extraction:

```elixir
# Copy files with transformation
for file <- source_files do
  content = File.read!(file)

  # Transform namespaces
  transformed = content
    |> String.replace("defmodule Sig.", "defmodule PrismaticAgents.")
    |> String.replace("alias Sig.", "alias PrismaticAgents.")
    |> String.replace("Sig.Blackboard", "PrismaticAgents.Blackboard")

  # Write to target
  target_path = transform_path(file, target_dir)
  File.write!(target_path, transformed)
end
```

### Phase 5: Test Migration

Migrate associated tests:

```elixir
# Similar transformation for test files
for test_file <- test_files do
  content = File.read!(test_file)

  transformed = content
    |> String.replace("Sig.", "PrismaticAgents.")
    |> update_test_helpers()
    |> adapt_fixtures()

  target_path = transform_test_path(test_file, test_dir)
  File.write!(target_path, transformed)
end
```

### Phase 6: Dependency Resolution

Handle dependencies:

```elixir
# Check for missing dependencies
missing_deps = check_missing_deps(external_deps, current_deps)

# Generate mix.exs additions
if missing_deps != [] do
  """
  # Add to mix.exs deps:
  {:phoenix_pubsub, "~> 2.1"}
  """
end

# Check for version conflicts
conflicts = check_version_conflicts(external_deps, current_deps)
```

### Phase 7: Validation

Verify extraction success:

```bash
# Compile extracted code
mix compile --warnings-as-errors

# Run extracted tests
mix test test/prismatic_agents/blackboard/

# Check coverage
mix test --cover test/prismatic_agents/blackboard/

# Verify no regressions
mix test
```

## Safety Features

### Pre-Extraction Checklist
- [ ] Source files exist and readable
- [ ] No namespace conflicts detected
- [ ] All dependencies available
- [ ] Tests identified for migration
- [ ] No sensitive data in source

### Post-Extraction Checklist
- [ ] All files created successfully
- [ ] Namespaces correctly transformed
- [ ] Internal references updated
- [ ] Tests migrated and passing
- [ ] No compilation warnings
- [ ] Documentation generated

### Rollback Capability

```bash
# If extraction fails, rollback:
git checkout -- apps/prismatic_agents/lib/prismatic_agents/blackboard/
git checkout -- test/prismatic_agents/blackboard/
```

## Integration Points

### With Garden Analyzer
- Pre-extraction dependency analysis
- Post-extraction pattern validation

### With QA Specialist
- Test coverage verification
- Quality gate checks

### With Knowledge Base
- Mark component as extracted
- Update extraction statistics
- Record transformation decisions

---

**Classification**: Component Migration
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
**Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
