# /trinity - Trinity Integration Command

```yaml
command-spec:
  name: trinity
  version: "1.0.0"
  category: integration
  priority: 1
  classification: COSMIC SUPREME AUTHORITY
  doctrine: no-mercy-no-doubts

metadata:
  created: "2025-12-27"
  author: "ARCHER SUPREME"
  description: >
    Trinity Integration System management command.
    Provides unified CLI for GitLab + AIAD + Self-* coordination.

subcommands:
  - name: status
    description: Show Trinity system status and rigidity score
    usage: /trinity status [--brief] [--json]

  - name: validate
    description: Validate 10/10 rigidity deployment
    usage: /trinity validate [--verbose] [--repair] [--report FILE]

  - name: health
    description: Health check all Trinity components
    usage: /trinity health [--json]

  - name: hooks
    description: Manage Trinity git hooks
    usage: /trinity hooks [--install] [--uninstall] [--status]

  - name: report
    description: Generate comprehensive Trinity report
    usage: /trinity report [--format json|text] [--output FILE]

  - name: coordinate
    description: Trigger manual coordination cycle
    usage: /trinity coordinate [--emergency] [--component NAME]

  - name: metrics
    description: Show telemetry metrics
    usage: /trinity metrics [--json]

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Command Overview

The `/trinity` command provides unified management of the Trinity Integration System - the 10/10
rigidity coordination layer connecting GitLab, AIAD, and Self-* subsystems.

## Subcommands

### `/trinity status`

Shows current system status and rigidity score.

```bash
# Full status
mix trinity.status

# Brief one-liner
mix trinity.status --brief

# JSON output for automation
mix trinity.status --json
```

### `/trinity validate`

Validates 10/10 rigidity deployment with detailed checks.

```bash
# Full validation
mix trinity_integration_validator

# Verbose output
mix trinity_integration_validator --verbose

# Auto-repair mode
mix trinity_integration_validator --repair
```

### `/trinity health`

Performs comprehensive health checks.

```bash
mix trinity.health
```

### `/trinity hooks`

Manages Trinity git hooks installation.

```bash
# Install all hooks
mix trinity.hooks --install

# Show status
mix trinity.hooks --status
```

## Doctrine

**NO MERCY, NO DOUBTS** - Zero tolerance for rigidity drops

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
