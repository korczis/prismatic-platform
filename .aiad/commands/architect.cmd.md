# Architect Command

**Comprehensive architectural analysis and design recommendations**

`command-spec yaml command-spec: id: architect name: Architect version: 1.0.0 description: Comprehensive architectural analysis and design recommendations category: architecture priority: P0 agent: system-architecture-specialist parameters: - name: scope type: string required: true description: Architecture scope (system/service/component) - name: depth type: string required: false description: Analysis depth (high-level/detailed/comprehensive) - name: output type: string required: false description: Output format (report/adr/diagram) usage: /architect [parameters] examples: - usage: /architect system description: Complete system architecture analysis - usage: /architect service payment-service detailed description: Detailed service architecture - usage: /architect component api-gateway comprehensive adr description: Comprehensive analysis with ADR quality_gates: - All validations pass - Best practices followed - Documentation complete - Performance acceptable related_commands:`

## Overview

The /architect command provides comprehensive architectural analysis and design recommendations.

## Parameters

### scope - **Type**: string - **Required**: True - **Description**: Architecture scope

(system/service/component)

### depth - **Type**: string - **Required**: False - **Description**: Analysis depth

(high-level/detailed/comprehensive)

### output - **Type**: string - **Required**: False - **Description**: Output format

(report/adr/diagram)

## Workflow

1. Analysis and validation 2. Strategy development 3. Implementation guidance 4. Quality verification
  5. Documentation generation

## Examples

### Complete system architecture analysis

```bash
/architect system

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Complete system architecture analysis

### Detailed service architecture

```bash
/architect service payment-service detailed
```

Detailed service architecture

### Comprehensive analysis with ADR

```bash
/architect component api-gateway comprehensive adr
```

Comprehensive analysis with ADR

## Quality Gates

- All validations pass - Best practices followed - Documentation complete - Performance acceptable

## Best Practices

1. Thorough analysis before execution 2. Comprehensive documentation 3. Incremental implementation
1. Continuous validation 5. Performance monitoring

## Related Commands

Related commands in the architecture category.

## Metadata

- **Created**: 2025-11-13 - **Wave**: 6 (Architecture & Integration Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
