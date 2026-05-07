---
"name": "consolidate"
"description": "command-spec yaml command-spec: id: consolidate name: Consolidate version: 1.0.0 description: System consolidation planning and deduplication analysis category: consolidation priority: P1 agent: cons"
---

# Consolidate Command

**System consolidation planning and deduplication analysis**

`command-spec yaml command-spec: id: consolidate name: Consolidate version: 1.0.0 description: System consolidation planning and deduplication analysis category: consolidation priority: P1 agent: consolidation-architect parameters: - name: target type: string required: true description: Consolidation target (services/code/dependencies) - name: analysis_type type: string required: false description: Analysis type (duplication/redundancy/optimization) - name: report type: boolean required: false description: Generate detailed report usage: /consolidate [parameters] examples: - usage: /consolidate services description: Analyze service consolidation opportunities - usage: /consolidate code duplication description: Identify code duplication - usage: /consolidate dependencies --report description: Dependency consolidation with report quality_gates: - All validations pass - Best practices followed - Documentation complete - Performance acceptable related_commands:`

## Overview

The /consolidate command provides system consolidation planning and deduplication analysis.

## Parameters

### target - **Type**: string - **Required**: True - **Description**: Consolidation target

(services/code/dependencies)

### analysis_type - **Type**: string - **Required**: False - **Description**: Analysis type

(duplication/redundancy/optimization)

### report - **Type**: boolean - **Required**: False - **Description**: Generate detailed report

## Workflow

1. Analysis and validation 2. Strategy development 3. Implementation guidance 4. Quality verification
  5. Documentation generation

## Examples

### Analyze service consolidation opportunities

```bash
/consolidate services
```

Analyze service consolidation opportunities

### Identify code duplication

```bash
/consolidate code duplication
```

Identify code duplication

### Dependency consolidation with report

```bash
/consolidate dependencies --report
```

Dependency consolidation with report

## Quality Gates

- All validations pass - Best practices followed - Documentation complete - Performance acceptable

## Best Practices

1. Thorough analysis before execution 2. Comprehensive documentation 3. Incremental implementation
1. Continuous validation 5. Performance monitoring

## Related Commands

Related commands in the consolidation category.

## Metadata

- **Created**: 2025-11-13 - **Wave**: 6 (Architecture & Integration Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
