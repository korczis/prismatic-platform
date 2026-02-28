# Garden Cultivation Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Garden Cultivation
**Version**: 1.0.0
**Classification**: Supreme Orchestration Operations
**Domain**: Legacy Integration + Knowledge Extraction
**Authority**: GARDENER SUPREME
**Created**: 2025-12-15

## Workflow Specification

```yaml
workflow-spec:
  id: "garden-cultivation"
  name: "Garden Cultivation Workflow"
  version: "1.0.0"
  description: "Comprehensive workflow for cultivating the garden ecosystem - synchronization, exploration, extraction, and knowledge consolidation across 12 repositories and 20+ years of development history"

  agents:
    primary: "gardener-supreme"
    support:
      - "garden-explorer"
      - "garden-extractor"
      - "garden-analyzer"
      - "chronic-documentation-specialist"

  commands:
    primary: "/gardener cultivate"
    integration:
      - "/garden-sync"
      - "/garden-explore"
      - "/garden-extract"
      - "/garden-analyze"

  phases:
    - id: "synchronization"
      name: "Repository Synchronization"
      duration: "5min"
      agent: "gardener-supreme"
      actions:
        - "check_submodule_status"
        - "fetch_remote_updates"
        - "pull_if_behind"
        - "verify_integrity"
      outputs:
        - "sync_report"

    - id: "analysis"
      name: "Deep Analysis"
      duration: "15min"
      agent: "garden-analyzer"
      actions:
        - "scan_all_repositories"
        - "detect_new_patterns"
        - "update_metrics"
        - "identify_opportunities"
      outputs:
        - "analysis_report"
        - "pattern_catalog_updates"

    - id: "identification"
      name: "Extraction Identification"
      duration: "10min"
      agent: "gardener-supreme"
      actions:
        - "review_extractable_components"
        - "prioritize_by_value"
        - "check_dependencies"
        - "plan_extraction_sequence"
      outputs:
        - "extraction_plan"

    - id: "extraction"
      name: "Component Extraction"
      duration: "30min"
      agent: "garden-extractor"
      actions:
        - "execute_extractions"
        - "adapt_namespaces"
        - "resolve_dependencies"
        - "migrate_tests"
      outputs:
        - "extracted_components/"
        - "migration_log"

    - id: "integration"
      name: "Platform Integration"
      duration: "15min"
      agent: "gardener-supreme"
      actions:
        - "update_mix_dependencies"
        - "configure_supervision"
        - "run_compilation"
        - "execute_tests"
      outputs:
        - "integration_report"

    - id: "validation"
      name: "Quality Validation"
      duration: "10min"
      agent: "gardener-supreme"
      actions:
        - "run_quality_gates"
        - "verify_no_regressions"
        - "check_documentation"
        - "validate_knowledge_base"
      outputs:
        - "validation_report"

    - id: "documentation"
      name: "Knowledge Documentation"
      duration: "10min"
      agent: "chronic-documentation-specialist"
      actions:
        - "update_garden_catalog"
        - "update_knowledge_base"
        - "generate_cultivation_report"
        - "plan_next_cycle"
      outputs:
        - "garden/GARDEN_CATALOG.yaml"
        - ".aiad/knowledge/garden-knowledge-base.kb.md"
        - "cultivation_report.md"

  total_duration: "~95min"

  triggers:
    - event: "weekly_schedule"
      cron: "0 0 * * 0"
    - event: "manual"
      command: "/gardener cultivate"
    - event: "repository_update"
      condition: "upstream_changes_detected"

  outputs:
    - type: "sync_report"
      format: "markdown"
      location: ".claude/reports/garden/"
    - type: "analysis_report"
      format: "json"
      location: "garden/"
    - type: "cultivation_report"
      format: "markdown"
      location: ".claude/reports/garden/"

  metadata:
    category: "supreme-orchestration"
    priority: "critical"
    source: ".aiad/workflows/garden-cultivation.workflow.md"
    aiad_version: "1.0.0"
```

## Purpose

The Garden Cultivation Workflow provides a structured approach to maintaining and extracting value from the garden ecosystem. It ensures continuous improvement through regular cycles of synchronization, analysis, extraction, and documentation.

## Cultivation Phases

### Phase 1: Repository Synchronization (5 min)

**Agent**: GARDENER SUPREME

Ensure all garden repositories are current:

```bash
# Check status
git submodule status garden/

# Update all
git submodule update --remote garden/

# Verify integrity
for repo in garden/*/; do
  cd "$repo" && git status && cd -
done
```

**Outputs**:
- Repository sync status
- Upstream changes detected
- Health report

### Phase 2: Deep Analysis (15 min)

**Agent**: Garden Analyzer

Comprehensive analysis across all repositories:

```yaml
analysis_scope:
  patterns:
    - genserver_implementations
    - phoenix_patterns
    - ecto_schemas
    - test_organization

  architecture:
    - module_organization
    - layer_boundaries
    - dependency_graph

  evolution:
    - pattern_changes
    - technology_adoption
    - refactoring_history

  metrics:
    - file_counts
    - complexity_scores
    - test_coverage
```

**Outputs**:
- Pattern catalog updates
- New patterns discovered
- Dependency changes
- Metric trends

### Phase 3: Extraction Identification (10 min)

**Agent**: GARDENER SUPREME

Identify and prioritize extraction opportunities:

```yaml
prioritization_criteria:
  value:
    - code_reuse_potential
    - complexity_reduction
    - maintenance_benefit

  readiness:
    - adaptation_required
    - dependency_conflicts
    - test_coverage

  urgency:
    - blocking_features
    - technical_debt
    - security_concerns
```

**Outputs**:
- Prioritized extraction list
- Dependency map
- Effort estimates

### Phase 4: Component Extraction (30 min)

**Agent**: Garden Extractor

Execute planned extractions:

```yaml
extraction_process:
  per_component:
    - locate_source_files
    - analyze_dependencies
    - preview_extraction
    - execute_extraction
    - adapt_namespaces
    - migrate_tests
    - verify_compilation
```

**Outputs**:
- Extracted code files
- Adapted namespaces
- Migrated tests
- Migration log

### Phase 5: Platform Integration (15 min)

**Agent**: GARDENER SUPREME

Integrate extracted components:

```yaml
integration_steps:
  dependencies:
    - update_mix_exs
    - add_to_deps
    - fetch_deps

  configuration:
    - add_to_application
    - configure_supervision
    - set_runtime_config

  validation:
    - compile_project
    - run_tests
    - check_warnings
```

**Outputs**:
- Updated mix.exs
- Configuration changes
- Compilation result

### Phase 6: Quality Validation (10 min)

**Agent**: GARDENER SUPREME

Verify extraction quality:

```bash
mix compile --warnings-as-errors
mix test
mix credo --strict
mix dialyzer  # if applicable
```

**Quality Gates**:
- [ ] Zero compilation warnings
- [ ] All tests pass
- [ ] Credo clean
- [ ] No circular dependencies
- [ ] Documentation complete

### Phase 7: Knowledge Documentation (10 min)

**Agent**: Chronic Documentation Specialist

Update all knowledge artifacts:

```yaml
documentation_updates:
  - garden/GARDEN_CATALOG.yaml
  - garden/GARDEN_ANALYSIS.md
  - .aiad/knowledge/garden-knowledge-base.kb.md
  - .aiad/fragments/garden-*.frag.md

reports:
  - cultivation_report.md
  - extraction_log.md
  - next_cycle_plan.md
```

## Cultivation Report Template

```markdown
# Garden Cultivation Report

**Date**: YYYY-MM-DD
**Cycle**: #N
**Duration**: XX minutes

## Executive Summary
[Brief overview of cultivation results]

## Synchronization
- Repositories synced: X/12
- Upstream changes: [list]
- Health status: [OK/WARNING/ERROR]

## Analysis Results
- Patterns analyzed: X
- New patterns found: X
- Metric changes: [summary]

## Extractions Performed
| Component | Source | Target | Status |
|-----------|--------|--------|--------|
| ... | ... | ... | ... |

## Integration Status
- Compilation: [PASS/FAIL]
- Tests: X passed, Y failed
- Quality gates: [PASS/FAIL]

## Knowledge Updates
- Catalog updated: [YES/NO]
- Knowledge base updated: [YES/NO]
- Fragments updated: [YES/NO]

## Recommendations
1. [Next extraction priority]
2. [Pattern consolidation needed]
3. [Technical debt identified]

## Next Cycle
- Scheduled: YYYY-MM-DD
- Priority items: [list]
```

## Triggers

### Scheduled
- **Weekly**: Sunday at midnight
- **Monthly**: First day of month (comprehensive)

### Manual
```bash
/gardener cultivate
/gardener cultivate --scope=extraction
/gardener cultivate --scope=analysis
```

### Automatic
- On upstream repository changes
- After major platform updates
- On dependency conflicts

## Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| Sync Success Rate | 100% | Repos synced / Total repos |
| Pattern Coverage | 95%+ | Patterns cataloged / Total patterns |
| Extraction Success | 90%+ | Successful extractions / Attempted |
| Quality Gate Pass | 100% | Gates passed / Total gates |
| Documentation Coverage | 100% | Documented / Extracted |

---

**Classification**: Supreme Orchestration
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
**Last Updated**: 2025-12-15
**Maintained By**: GARDENER SUPREME

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
