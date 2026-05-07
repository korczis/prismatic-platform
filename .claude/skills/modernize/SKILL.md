---
"name": "modernize"
"description": "command-spec yaml command-spec: id: modernize name: Modernize version: 1.0.0 description: Technology stack modernization and platform upgrade guidance category: modernization priority: P1 agent: mode"
---

# Modernize Command

**Technology stack modernization and platform upgrade guidance**

`command-spec yaml command-spec: id: modernize name: Modernize version: 1.0.0 description: Technology stack modernization and platform upgrade guidance category: modernization priority: P1 agent: modernization-specialist parameters: - name: component type: string required: true description: Component to modernize - name: target_stack type: string required: false description: Target technology stack - name: roadmap type: boolean required: false description: Generate modernization roadmap usage: /modernize [parameters] examples: - usage: /modernize legacy-app description: Legacy application modernization plan - usage: /modernize database postgresql-16 description: Database version upgrade - usage: /modernize platform --roadmap description: Full platform modernization roadmap quality_gates: - All validations pass - Best practices followed - Documentation complete - Performance acceptable related_commands:`

## Overview

The /modernize command provides technology stack modernization and platform upgrade guidance.

## Parameters

### component - **Type**: string - **Required**: True - **Description**: Component to modernize

### target_stack - **Type**: string - **Required**: False - **Description**: Target technology stack

### roadmap - **Type**: boolean - **Required**: False - **Description**: Generate modernization

roadmap

## Workflow

1. Analysis and validation 2. Strategy development 3. Implementation guidance 4. Quality verification
  5. Documentation generation

## Examples

### Legacy application modernization plan

```bash
/modernize legacy-app
```

Legacy application modernization plan

### Database version upgrade

```bash
/modernize database postgresql-16
```

Database version upgrade

### Full platform modernization roadmap

```bash
/modernize platform --roadmap
```

Full platform modernization roadmap

## Quality Gates

- All validations pass - Best practices followed - Documentation complete - Performance acceptable

## Best Practices

1. Thorough analysis before execution 2. Comprehensive documentation 3. Incremental implementation
1. Continuous validation 5. Performance monitoring

## Related Commands

Related commands in the modernization category.

## Metadata

- **Created**: 2025-11-13 - **Wave**: 6 (Architecture & Integration Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
