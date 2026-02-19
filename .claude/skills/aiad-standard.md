# AIAD Standard Skill

The AIAD (AI-Augmented Development) standard governs all agents, commands, and pipelines on the Prismatic Platform.

## Component Types

| Type | Location | Format |
|------|----------|--------|
| Agents | `.aiad/agents/*.agent.md` | YAML frontmatter + markdown |
| Commands | `.aiad/commands/*.cmd.md` | YAML frontmatter + markdown |
| Policies | `.aiad/policies/*.policy.md` | Enforcement rules |
| Guides | `.aiad/guides/*.md` | Integration guides |
| Doctrine | `.aiad/doctrine/*.doctrine.md` | Core principles |

## Agent Specification Format

```markdown
---
agent-spec: "1.0"
name: agent-name
role: Agent Role Description
level: L2  # L1=Strategic, L2=Tactical, L3=Operational, L4=Specialist
domain: domain-name
capabilities:
  - capability-1
  - capability-2
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
---

# Agent Name

## Purpose
Description of what the agent does.

## Capabilities
- Capability details

## Workflows
Step-by-step operational procedures.
```

## Command Specification Format

```markdown
---
command-spec: "1.0"
name: command-name
description: What the command does
trigger: /command-name
category: category-name
---

# /command-name

## Usage
How to use the command.

## Examples
Concrete examples.
```

## Agent Count

- Total: 561 agents (531 AIAD + 30 runtime)
- Commands: 217 (214 AIAD + 3 runtime)
- Across 16 domains
- Architecture: Canonical files in `.aiad/agents/`, symlinks in `.claude/agents/` for backward compatibility

## Key Registries

- Agent Registry: `.claude/AGENT_REGISTRY.md`
- Command Registry: `.claude/COMMAND_REGISTRY.md`
- AIAD Index: `.claude/aiad-index.json`

## Auto-Indexing

After creating or modifying AIAD components:

```bash
./.aiad/bin/aiad index
```

## Enforcement Rules

All AIAD components must include:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Skills vs Commands vs Agents

- **Skills** (`.claude/skills/*.md`): Passive knowledge loaded as context
- **Commands** (`.claude/commands/*/`): Interactive slash commands invoked by user
- **Agents** (`.aiad/agents/*.agent.md`): Specialized AI agent definitions with roles and capabilities
