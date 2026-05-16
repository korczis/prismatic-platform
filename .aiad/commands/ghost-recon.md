
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/ghost-recon`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /ghost-recon - Command Specification

**Command**: `/ghost-recon` **Agent**: `tactical-command` **Category**: intelligence **Priority**:
normal

## Description

Stealth OSINT reconnaissance with maximum operational security

## Command Specification

`command-spec yaml command-spec: id: "ghost-recon" name: "/ghost-recon" version: "1.0.0" agent: "tactical-command" invocation: prefix: "/" argument_hint: "[target] [stealth-level]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/ghost-recon.md" migrated_at: "2025-11-13T21:04:48.324544Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **tactical-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🕵️ Operation Ghost Recon - Stealth Intelligence Collection

**Classification**: TOP SECRET **Operational Authority**: Intel OSINT Specialist (GHOST ACTUAL)
**Mission Type**: Stealth Reconnaissance

Execute stealth OSINT reconnaissance operation with maximum operational security.

## Mission Parameters - **Target**: $1 - **Stealth Level**: $2 (default: maximum-stealth) -
**Operational Security**: MAXIMUM - **Evidence Chain**: Immutable audit trail

## Tactical Execution

Initiating Ghost Recon operation against target: **$1** with stealth level: **${2:-maximum-stealth}**

### Phase 1: Stealth Preparation Activating maximum operational security protocols: - Attribution
obfuscation: ACTIVE - Proxy rotation: AGGRESSIVE - Timing randomization: ENABLED - Trail
elimination: AUTOMATIC

### Phase 2: Intelligence Collection Deploying Intel OSINT Specialist for stealth collection...

I'll execute this operation using the Intel OSINT Specialist with maximum stealth protocols:

1. **Target Analysis**: $1 2. **Stealth Configuration**: ${2:-maximum-stealth} 3. **Multi-source
Intelligence Gathering** 4. **Evidence Chain Documentation** 5. **Tactical Situation Report (SITREP)**

Let me engage the Intel OSINT Specialist for this operation...

---

**Migration Information**: - **Source**: .claude/commands/ghost-recon.md - **Migrated**:
2025-11-13T21:04:48.325796Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
