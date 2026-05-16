# Optimize Command

**System-wide optimization for performance, cost, and resource efficiency**

`command-spec yaml command-spec: id: optimize name: Optimize version: 1.0.0 description: System-wide optimization for performance, cost, and resource efficiency category: optimization priority: P1 agent: performance-optimization-conductor parameters: - name: target type: string required: true description: Optimization target (performance/cost/resources) - name: scope type: string required: false description: Scope (system/service/database) - name: metrics type: boolean required: false description: Include detailed metrics usage: /optimize [parameters] examples: - usage: /optimize performance description: System-wide performance optimization - usage: /optimize cost infrastructure description: Infrastructure cost optimization - usage: /optimize resources database --metrics description: Database resource optimization with metrics quality_gates: - All validations pass - Best practices followed - Documentation complete - Performance acceptable related_commands:`

## Overview

The /optimize command provides system-wide optimization for performance, cost, and resource
efficiency.

## Parameters

### target - **Type**: string - **Required**: True - **Description**: Optimization target

(performance/cost/resources)

### scope - **Type**: string - **Required**: False - **Description**: Scope

(system/service/database)

### metrics - **Type**: boolean - **Required**: False - **Description**: Include detailed metrics

## Workflow

1. Analysis and validation 2. Strategy development 3. Implementation guidance 4. Quality verification
  5. Documentation generation

## Examples

### System-wide performance optimization

```bash
/optimize performance

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

System-wide performance optimization

### Infrastructure cost optimization

```bash
/optimize cost infrastructure
```

Infrastructure cost optimization

### Database resource optimization with metrics

```bash
/optimize resources database --metrics
```

Database resource optimization with metrics

## Quality Gates

- All validations pass - Best practices followed - Documentation complete - Performance acceptable

## Best Practices

1. Thorough analysis before execution 2. Comprehensive documentation 3. Incremental implementation
1. Continuous validation 5. Performance monitoring

## Related Commands

Related commands in the optimization category.

## Metadata

- **Created**: 2025-11-13 - **Wave**: 6 (Architecture & Integration Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
