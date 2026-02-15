+++
title = "/ramon-mode"
weight = 1990
[extra]
category = "Framework"
description = "Ramon mode guardian for specialized help and assistance"
syntax = "/ramon-mode [options]"
authority = "L2+"
agent = "ramon-mode-guardian"
status = "Production"
usage = "low"
+++

## Overview

**/ramon-mode** is a production command in the **Framework** category of the Prismatic Platform. It activates a specialized assistance mode named after Ramon, providing guided, patient, step-by-step help for complex platform operations. While the platform's standard command interface assumes familiarity with the 216-command registry and the underlying [AIAD](@/glossary/aiad.md) architecture, Ramon Mode adapts the interaction style to the user's current needs, offering contextual explanations, safe defaults, and progressive disclosure of advanced features.

This command operates under the **L2+** authority level and is executed by the `ramon-mode-guardian` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The guardian agent monitors the interaction context, detects confusion or uncertainty, and adjusts its guidance level accordingly.

Ramon Mode serves multiple purposes within the platform ecosystem. For new team members, it provides onboarding assistance that would otherwise require synchronous mentoring. For experienced operators working in unfamiliar domains, it provides domain-specific context without requiring them to read extensive documentation. For complex multi-step operations, it provides checkpoint-based guidance that prevents partial completion or misconfiguration.

## Architecture

The Ramon Mode system operates as an interaction layer between the user and the platform's command infrastructure.

### Guardian Architecture

```
             /ramon-mode
                   |
          Context Analyzer
                   |
          +--------+--------+
          |        |        |
       User      Domain    History
       Profile   Detector  Tracker
          |        |        |
          +--------+--------+
                   |
          Guidance Engine
                   |
          +--------+--------+
          |        |        |
       Explain   Suggest   Validate
       Module    Module    Module
          |        |        |
          +--------+--------+
                   |
          Interaction Manager
                   |
          +--------+--------+
          |        |        |
       Progress  Safe     Checkpoint
       Tracker   Defaults  Manager
```

### Guidance Levels

| Level | Trigger | Behavior |
|-------|---------|----------|
| **Observing** | User executing commands confidently | Minimal intervention, background monitoring |
| **Suggesting** | User pausing or exploring unfamiliar territory | Contextual suggestions and relevant command hints |
| **Guiding** | User requests help or encounters errors | Step-by-step walkthrough with explanations |
| **Teaching** | New domain or complex multi-step operation | Full tutorial mode with concepts, examples, and validation |

## Usage

```bash
# Activate Ramon Mode
/ramon-mode

# Activate with specific guidance level
/ramon-mode --level guiding

# Activate for specific domain
/ramon-mode --domain quality

# Show Ramon Mode status
/ramon-mode --status

# Deactivate Ramon Mode
/ramon-mode --off

# Activate with teaching focus on a topic
/ramon-mode --teach "mycelial propagation"

# Activate for onboarding a new team member
/ramon-mode --onboarding

# Set checkpoint frequency
/ramon-mode --checkpoints frequent
```

### Practical Examples

```bash
# Get guided help with quality evolution
/ramon-mode --domain evolution --level guiding

# Onboarding walkthrough of the command registry
/ramon-mode --onboarding --focus commands

# Learn about the Trinity Gate system
/ramon-mode --teach "trinity gate verification"

# Guided security audit with safe defaults
/ramon-mode --domain security --level guiding --safe-defaults
```

## Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `--level` | `enum` | `suggesting` | Guidance level: `observing`, `suggesting`, `guiding`, `teaching` |
| `--domain` | `string` | auto | Focus domain for contextual guidance |
| `--teach` | `string` | none | Topic for teaching mode |
| `--onboarding` | `flag` | false | Activate onboarding mode |
| `--focus` | `string` | none | Specific focus area within domain |
| `--safe-defaults` | `flag` | true | Use safe defaults for all suggestions |
| `--checkpoints` | `enum` | `normal` | Checkpoint frequency: `minimal`, `normal`, `frequent` |
| `--status` | `flag` | false | Show current Ramon Mode state |
| `--off` | `flag` | false | Deactivate Ramon Mode |
| `--verbose` | `flag` | false | Detailed explanations for every action |
| `--history` | `flag` | false | Show guidance interaction history |

## Execution Flow

### Phase 1: Context Assessment

When activated, Ramon Mode assesses the current context: what the user has been working on, which commands were recently executed, what errors occurred, and which domains are involved. This builds a profile of the user's current needs.

### Phase 2: Guidance Configuration

Based on context assessment, the guidance engine configures itself with appropriate levels of explanation, safe defaults for commands, and checkpoint intervals. The configuration adapts dynamically as the interaction progresses.

### Phase 3: Active Guidance

During active operation, Ramon Mode intercepts command invocations and enriches them with contextual information. Before executing potentially destructive commands, it presents confirmation prompts with clear explanations of consequences. After command execution, it explains results and suggests logical next steps.

### Phase 4: Checkpoint Management

At configured intervals, Ramon Mode creates checkpoints summarizing progress, decisions made, and remaining steps. Checkpoints enable safe resumption if the session is interrupted and provide audit trails for complex operations.

### Phase 5: Learning Adaptation

The guidance engine tracks which explanations the user found helpful versus skipped. Over time, it adjusts its verbosity and focus areas to match the user's learning progression, gradually reducing guidance as expertise grows.

## Integration Points

| Component | Integration Type | Description |
|-----------|-----------------|-------------|
| [/seadf](@/commands/seadf.md) | Framework | SEADF provides the evolution context for guidance |
| [/quality-gates](@/commands/quality-gates.md) | Interception | Gates can trigger guided error resolution |
| [/stack](@/commands/stack.md) | Context | Stack conversation mode provides interaction history |
| [/quality-unified](@/commands/quality-unified.md) | Peer | Quality commands enriched with explanations |
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Runtime | Guardian agent coordinates with specialist agents |
| [Telemetry](@/glossary/telemetry.md) | Monitoring | Guidance effectiveness metrics |
| [NABLA Infinity](@/glossary/nabla-infinity.md) | Epistemic | Guidance backed by epistemic framework |

## Best Practices

### When to Activate Ramon Mode

Activate Ramon Mode when entering unfamiliar territory: a new quality domain, a complex deployment procedure, or a multi-step refactoring campaign. Deactivate it for routine operations where guidance would be distracting.

### Onboarding Usage

For new team members, activate `--onboarding` mode during their first week. The structured walkthrough covers platform architecture, command registry, quality standards, and development workflow in a progressive sequence.

### Safe Defaults in Production

When performing production-facing operations (deployments, migrations, data modifications), enable `--safe-defaults` to ensure all suggested commands use the most conservative options. This prevents accidental data loss or service disruption.

### Checkpoint Discipline

For multi-hour operations, set `--checkpoints frequent` to create regular progress snapshots. These checkpoints serve as both safety nets and documentation for the operation.

## Error Handling

| Error Code | Description | Resolution |
|------------|-------------|------------|
| `CONTEXT_UNAVAILABLE` | Cannot assess user context | Specify domain manually with `--domain` |
| `DOMAIN_UNKNOWN` | Specified guidance domain not recognized | Check available domains in command registry |
| `CHECKPOINT_SAVE_FAILURE` | Cannot save checkpoint | Check filesystem permissions and disk space |
| `GUIDANCE_CONFLICT` | Conflicting guidance from multiple sources | Ramon Mode arbitrates; most conservative wins |
| `SESSION_EXPIRED` | Guidance session timed out | Restart with `/ramon-mode`; checkpoints preserved |

## Advanced Usage

### Custom Guidance Profiles

Create domain-specific guidance profiles:

```bash
/ramon-mode --profile security-operations --level guiding
```

### Integration with CI/CD

Ramon Mode can generate guided runbooks for CI/CD operations:

```bash
/ramon-mode --generate-runbook "production deployment" --output ./runbooks/deploy.md
```

### Guided Troubleshooting

Activate focused troubleshooting mode for specific issues:

```bash
/ramon-mode --troubleshoot "compilation warnings in prismatic_web" --level teaching
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations. Guided operations maintain the same quality standards as direct command execution.
- **NO DOUBTS**: Full investigation before action, evidence-based results. Guidance is based on platform documentation and operational evidence, not assumptions.

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/stack](@/commands/stack.md) - Display complete conversation stack with all frames
- [/stack-utils](@/commands/stack-utils.md) - Advanced Stack Mode utility commands for maintenance and debugging
- [/quality-unified](@/commands/quality-unified.md) - Unified quality command with quick, full, pre-commit and CI modes
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/rc1-orchestrate](@/commands/rc1-orchestrate.md) - Complete RC1 delivery pipeline execution with ROC optimization
