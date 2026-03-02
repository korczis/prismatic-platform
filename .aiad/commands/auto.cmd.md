# /auto - Autonomous Development Command

**Command**: `/auto` **Agent**: `autonomous-evolution-commander` **Category**: automation
**Priority**: critical

## Description

Autonomous self-improving development command that automatically evolves and enhances the platform
through intelligent code analysis, improvement identification, and implementation.

## Command Specification

`command-spec yaml command-spec: id: "auto" name: "/auto" version: "1.0.0" agent: "autonomous-evolution-commander" invocation: prefix: "/" argument_hint: "[ACTION] [SCOPE] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "action" position: 1 required: false type: "string" values: ["evolve", "analyze", "improve", "status", "report"] default: "evolve" description: "Autonomous action to perform" - name: "scope" position: 2 required: false type: "string" description: "Scope of autonomous operation" options: - name: "--cycles" type: "integer" default: 3 description: "Number of evolution cycles" - name: "--dry-run" type: "boolean" default: false description: "Preview changes without applying" metadata: category: "automation" priority: "critical" source: ".claude/commands/auto.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **autonomous-evolution-commander** agent, which provides: - Autonomous code
improvement identification - Quality-preserving evolution cycles - Self-healing capabilities -
Intelligent pattern discovery - Continuous enhancement

## Parameters

- **$1** (action): evolve, analyze, improve, status, report (default: evolve) - **$2** (scope):
Scope of operation (module, app, platform)

## Options

- `--cycles=N`: Number of evolution cycles (default: 3) - `--dry-run`: Preview changes without
applying

## Usage Examples

```bash
# Start autonomous evolution (default)
/auto

# Evolve specific scope
/auto evolve apps/prismatic

# Analyze without making changes
/auto analyze --dry-run

# Check autonomous system status
/auto status

# Generate evolution report
/auto report

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Evolution Workflow

```
/auto evolve
    |
    v
PHASE 1: ANALYSIS
    - Scan codebase for improvement opportunities
    - Identify quality debt
    - Detect patterns and anti-patterns
    |
    v
PHASE 2: PLANNING
    - Prioritize improvements by impact
    - Create evolution roadmap
    - Estimate effort and risk
    |
    v
PHASE 3: IMPLEMENTATION
    - Apply safe improvements
    - Verify quality gates
    - Run tests
    |
    v
PHASE 4: VALIDATION
    - Confirm zero regressions
    - Update documentation
    - Log evolution metrics
```

## Quality Preservation

- Maintains 100/100 quality score - Zero regression policy - Automatic rollback on failures - Test
coverage requirements

---

**Migration Information**: - **Source**: .claude/commands/auto.cmd.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
