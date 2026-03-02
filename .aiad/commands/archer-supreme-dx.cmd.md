# /archer-supreme-dx - ARCHER SUPREME Developer Experience Command

**Command**: `/archer-supreme-dx` **Agent**: `archer-supreme-dx-commander` **Category**:
developer_experience **Priority**: critical

## Description

ARCHER SUPREME Developer Experience command for ultimate development workflow optimization,
productivity enhancement, and seamless platform interaction.

## Command Specification

`command-spec yaml command-spec: id: "archer-supreme-dx" name: "/archer-supreme-dx" version: "1.0.0" agent: "archer-supreme-dx-commander" invocation: prefix: "/" argument_hint: "[ACTION] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "action" position: 1 required: false type: "string" values: ["setup", "optimize", "enhance", "diagnose", "status"] default: "status" description: "DX action to perform" options: - name: "--profile" type: "string" default: "default" description: "DX profile to use" - name: "--verbose" type: "boolean" default: false description: "Enable verbose output" metadata: category: "developer_experience" priority: "critical" source: ".claude/commands/archer-supreme-dx.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **archer-supreme-dx-commander** agent, which provides: - Development
environment optimization - Workflow automation setup - Productivity enhancement tools - Developer
experience diagnostics - Seamless platform integration

## Parameters

- **$1** (action): setup, optimize, enhance, diagnose, status (default: status)

## Options

- `--profile=name`: DX profile to use (default, minimal, full) - `--verbose`: Enable verbose output

## Usage Examples

```bash
# Check DX status
/archer-supreme-dx status

# Setup development environment
/archer-supreme-dx setup

# Optimize workflows
/archer-supreme-dx optimize

# Enhance with additional tools
/archer-supreme-dx enhance

# Diagnose DX issues
/archer-supreme-dx diagnose --verbose

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## DX Enhancement Areas

### Environment Setup - Shell integration (zsh/bash) - Git hooks configuration - Editor integration
- MCP server setup

### Workflow Optimization - Command shortcuts - Alias configuration - Auto-completion - Quick
navigation

### Productivity Tools - Session context management - Quality gate automation - Test runner
integration - Documentation generation

## Status Output

```
ARCHER SUPREME DX STATUS
========================

Environment:
  Shell: zsh (integrated)
  Git hooks: Installed
  MCP servers: 14 active
  Quality gates: Enabled

Workflows:
  Auto-commit: Ready
  Auto-test: Ready
  Auto-doc: Ready

Productivity Score: 95/100
  - Session management: Excellent
  - Command efficiency: High
  - Integration level: Full

Recommendations:
  - Enable auto-evolution for continuous improvement
  - Configure custom aliases for frequent operations
```

---

**Migration Information**: - **Source**: .claude/commands/archer-supreme-dx.cmd.md - **AIAD
Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
