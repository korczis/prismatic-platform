# Prismatic Platform - Workflow Discovery Guide

**Total Workflows**: 83 (46 Claude + 37 AIAD)
**Last Updated**: 2025-12-22
**Purpose**: Quick navigation to the right workflow for any task

---

## Quick Workflow Finder

### I need to...

| Task | Recommended Workflow | Location |
|------|---------------------|----------|
| **Start a new feature** | AI-Assisted Feature Development | `.claude/workflows/AI-ASSISTED-FEATURE-DEVELOPMENT.md` |
| **Debug an issue** | AI-Assisted Debugging | `.claude/workflows/AI-ASSISTED-DEBUGGING.md` |
| **Review code** | AI-Assisted Code Review | `.claude/workflows/AI-ASSISTED-CODE-REVIEW.md` |
| **Refactor code** | AI-Assisted Refactoring | `.claude/workflows/AI-ASSISTED-REFACTORING.md` |
| **Write tests** | AI-Assisted Testing | `.claude/workflows/AI-ASSISTED-TESTING.md` |
| **Investigate target** | OSINT Investigation | `.claude/workflows/osint-investigation-workflow.md` |
| **Deploy to production** | Deployment Workflow | `.claude/workflows/deployment/` |
| **Fix compilation issues** | Fix Workflow | `.claude/workflows/fix-workflow.md` |
| **Create documentation** | Doc Workflow | `.claude/workflows/doc-workflow.md` |
| **Manage technical debt** | Tech Debt Workflow | `.claude/workflows/tech-debt-workflow.md` |
| **Czech legal due diligence** | Czech Due Diligence Standard | `.claude/workflows/czech-due-diligence-standard.md` |
| **M&A deal lifecycle** | M&A Workflows | `.claude/workflows/ma-*.md` |

---

## Workflow Categories

### Development Workflows

Core development lifecycle workflows.

| Workflow | Purpose | Trigger |
|----------|---------|---------|
| **AI-Assisted Feature Development** | Full feature implementation cycle | `/orchestrate "implement feature"` |
| **AI-Assisted Debugging** | Systematic bug resolution | `/fix` |
| **AI-Assisted Refactoring** | Code improvement patterns | `/refactor` |
| **AI-Assisted Testing** | Test creation and coverage | `/test` |
| **AI-Assisted Code Review** | Comprehensive code review | `/review` |
| **AI Pair Programming** | Collaborative development | `/code` |
| **Fix Workflow** | Quick fix patterns | `/fix` |
| **Doc Workflow** | Documentation updates | `/doc` |
| **Validate Workflow** | Validation and verification | `/validate` |
| **Quickstart Workflow** | New developer onboarding | `/quickstart` |

### OSINT & Intelligence Workflows

Intelligence gathering and analysis workflows.

| Workflow | Purpose | Agents |
|----------|---------|--------|
| **OSINT Investigation** | Target intelligence gathering | `ghost-recon`, `navy-seal` |
| **European OSINT Coordination** | EU-wide intelligence ops | OSINT specialists |
| **Czech Due Diligence** | Czech business investigation | Czech legal agents |
| **Investigation Workflow** | General investigation process | `investigate-specialist` |
| **Reconnaissance Workflow** | Initial target reconnaissance | `/reconnaissance` |
| **Green Beret Operations** | Specialized ops | `green-beret` |

### Integration & Architecture Workflows

System integration and architecture workflows.

| Workflow | Purpose | Scope |
|----------|---------|-------|
| **Ultimate Platform Integration** | Cross-domain development | Full platform |
| **Flowbite LLM Integration** | UI + LLM integration | Web + AI |
| **Storage Adapter Workflow** | Create new storage adapter | Storage layer |
| **Cross-Repository Development** | Multi-repo features | GARDEN repos |
| **Legacy Repository Consolidation** | Legacy code migration | GARDEN integration |
| **Mycelial Orchestrator Integration** | Mycelial pattern setup | Agent coordination |

### Operations & Infrastructure Workflows

Deployment and operational workflows.

| Workflow | Purpose | Environment |
|----------|---------|-------------|
| **GitLab CI/CD Recovery** | Pipeline recovery procedures | CI/CD |
| **ADR Management** | Architecture Decision Records | Documentation |
| **Session Startup Enforcement** | Session protocol compliance | Claude Code |
| **Debrief Workflow** | Session debrief generation | End of session |
| **Health Workflow** | System health checks | Operations |

### Quality & Validation Workflows

Quality assurance workflows.

| Workflow | Purpose | Gates |
|----------|---------|-------|
| **Granular Execution Methodology** | Step-by-step quality | All stages |
| **Milestone Validation** | Milestone checkpoint validation | Quality gates |
| **Evolution Workflow** | AIAD ecosystem evolution | `/evolve` |
| **Self-Development Workflow** | Platform self-improvement | Autonomous |

### M&A Workflows

Merger and acquisition workflows.

| Workflow | Purpose | Phase |
|----------|---------|-------|
| **M&A Deal Lifecycle** | Full deal management | All phases |
| **M&A Due Diligence** | Due diligence process | Discovery |

---

## Workflow Structure

Every workflow follows this standard structure:

```markdown
# Workflow Name

## Overview
Brief description and scope

## Prerequisites
Required tools, permissions, knowledge

## Agents Involved
Primary, supporting, and review agents

## Process Steps
1. Step 1 (with details)
2. Step 2 (with details)
...

## Quality Gates
Validation checkpoints

## Deliverables
Expected outputs

## Common Issues
Known problems and solutions
```

---

## Usage Patterns

### Starting a Workflow

```bash
# Via slash command
/orchestrate "execute feature development workflow"

# Direct workflow reference
/workflow AI-ASSISTED-FEATURE-DEVELOPMENT

# Via agent
/deploy code-specialist with feature-development-workflow
```

### Workflow Execution

1. **Read completely** - Review entire workflow before starting
2. **Check prerequisites** - Ensure all requirements met
3. **Follow sequence** - Execute steps in defined order
4. **Document progress** - Record decisions and outcomes
5. **Validate gates** - Never skip quality checkpoints

### Combining Workflows

Complex tasks may require combining workflows:

```bash
# Example: New feature with full quality
1. Execute: AI-Assisted Feature Development
2. Then: AI-Assisted Testing
3. Then: AI-Assisted Code Review
4. Finally: Deployment Workflow
```

---

## AIAD Pipelines (37 Workflows)

AIAD-standard pipelines for automated execution.

| Pipeline | Location | Purpose |
|----------|----------|---------|
| Agent Evolution | `.aiad/pipelines/` | Agent optimization |
| Command Enhancement | `.aiad/pipelines/` | Command improvement |
| Mycelial Propagation | `.aiad/pipelines/` | Pattern distribution |
| Quality Gates | `.aiad/pipelines/` | Quality enforcement |

---

## Finding the Right Workflow

### By Domain

| Domain | Recommended Workflows |
|--------|----------------------|
| **Development** | Feature, Debugging, Testing, Review |
| **OSINT** | Investigation, Reconnaissance, Due Diligence |
| **Quality** | Granular Execution, Milestone Validation |
| **Operations** | Deployment, Health, CI/CD Recovery |
| **Documentation** | Doc, ADR Management |

### By Complexity

| Complexity | Workflow Examples |
|------------|------------------|
| **Simple** (< 1 hour) | Fix, Doc, Health |
| **Medium** (1-4 hours) | Feature, Refactoring, Testing |
| **Complex** (> 4 hours) | Investigation, Integration, M&A |

### By Agent Count

| Agent Count | Workflow Examples |
|-------------|------------------|
| **Single** | Fix, Doc, Validate |
| **Few (2-3)** | Feature, Testing, Review |
| **Many (4+)** | Investigation, Integration, Evolution |

---

## Quick Start Commands

```bash
# View all workflows
ls .claude/workflows/

# Search workflows by keyword
grep -l "OSINT" .claude/workflows/*.md

# Get workflow summary
head -50 .claude/workflows/WORKFLOW_NAME.md

# Execute via orchestrator
/orchestrate "run investigation workflow for target X"
```

---

## Related Documentation

- [COMMAND_REGISTRY.md](../.claude/COMMAND_REGISTRY.md) - All 173 commands
- [AGENT_REGISTRY.md](../.claude/AGENT_REGISTRY.md) - All 350 agents
- [CLAUDE.md](../CLAUDE.md) - Main platform documentation
- [Developer Quickstart](DEVELOPER_QUICKSTART.md) - New developer guide

---

*CHARLIE Squad - Developer Experience Excellence*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
