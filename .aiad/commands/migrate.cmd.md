# Migrate Command

**Data and system migration planning and execution orchestration**

`command-spec yaml command-spec: id: migrate name: Migrate version: 1.0.0 description: Data and system migration planning and execution orchestration category: migration priority: P0 agent: data-migration-architect parameters: - name: source type: string required: true description: Source system/database - name: target type: string required: true description: Target system/database - name: strategy type: string required: false description: Migration strategy (incremental/big-bang/strangler) - name: dry_run type: boolean required: false description: Perform dry run validation usage: /migrate [parameters] examples: - usage: /migrate mysql-legacy postgresql description: Database migration planning - usage: /migrate monolith microservices strangler description: Monolith migration with strangler pattern - usage: /migrate old-db new-db incremental --dry-run description: Dry run migration test quality_gates: - All validations pass - Best practices followed - Documentation complete - Performance acceptable related_commands:`

## Overview

The /migrate command provides data and system migration planning and execution orchestration.

## Parameters

### source - **Type**: string - **Required**: True - **Description**: Source system/database

### target - **Type**: string - **Required**: True - **Description**: Target system/database

### strategy - **Type**: string - **Required**: False - **Description**: Migration strategy

(incremental/big-bang/strangler)

### dry_run - **Type**: boolean - **Required**: False - **Description**: Perform dry run validation

## Workflow

1. Analysis and validation 2. Strategy development 3. Implementation guidance 4. Quality verification
  5. Documentation generation

## Examples

### Database migration planning

```bash
/migrate mysql-legacy postgresql

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Database migration planning

### Monolith migration with strangler pattern

```bash
/migrate monolith microservices strangler
```

Monolith migration with strangler pattern

### Dry run migration test

```bash
/migrate old-db new-db incremental --dry-run
```

Dry run migration test

## Quality Gates

- All validations pass - Best practices followed - Documentation complete - Performance acceptable

## Best Practices

1. Thorough analysis before execution 2. Comprehensive documentation 3. Incremental implementation
1. Continuous validation 5. Performance monitoring

## Related Commands

Related commands in the migration category.

## Metadata

- **Created**: 2025-11-13 - **Wave**: 6 (Architecture & Integration Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
