# Integrate Command

**Integration strategy development and implementation guidance**

`command-spec yaml command-spec: id: integrate name: Integrate version: 1.0.0 description: Integration strategy development and implementation guidance category: integration priority: P1 agent: cross-domain-integration-orchestrator parameters: - name: source type: string required: true description: Source system/service - name: target type: string required: true description: Target system/service - name: pattern type: string required: false description: Integration pattern (adapter/gateway/mesh) usage: /integrate [parameters] examples: - usage: /integrate legacy-system new-api description: Legacy to modern API integration - usage: /integrate payment-service order-service gateway description: Service integration via gateway - usage: /integrate external-api internal-service adapter description: External integration with adapter quality_gates: - All validations pass - Best practices followed - Documentation complete - Performance acceptable related_commands:`

## Overview

The /integrate command provides integration strategy development and implementation guidance.

## Parameters

### source - **Type**: string - **Required**: True - **Description**: Source system/service

### target - **Type**: string - **Required**: True - **Description**: Target system/service

### pattern - **Type**: string - **Required**: False - **Description**: Integration pattern

(adapter/gateway/mesh)

## Workflow

1. Analysis and validation 2. Strategy development 3. Implementation guidance 4. Quality verification
  5. Documentation generation

## Examples

### Legacy to modern API integration

```bash
/integrate legacy-system new-api

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Legacy to modern API integration

### Service integration via gateway

```bash
/integrate payment-service order-service gateway
```

Service integration via gateway

### External integration with adapter

```bash
/integrate external-api internal-service adapter
```

External integration with adapter

## Quality Gates

- All validations pass - Best practices followed - Documentation complete - Performance acceptable

## Best Practices

1. Thorough analysis before execution 2. Comprehensive documentation 3. Incremental implementation
1. Continuous validation 5. Performance monitoring

## Related Commands

Related commands in the integration category.

## Metadata

- **Created**: 2025-11-13 - **Wave**: 6 (Architecture & Integration Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
