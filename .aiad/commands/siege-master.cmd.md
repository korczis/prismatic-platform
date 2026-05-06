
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

**MANDATORY FIRST ACTION** (binding for `/siege-master`):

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


# /siege-master - Command Specification

**Command**: `/siege-master` **Agent**: `strategic-command` **Category**: deployment **Priority**:
normal

## Description

Long-term intelligence siege with systematic target analysis

## Command Specification

`command-spec yaml command-spec: id: "siege-master" name: "/siege-master" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[fortress-target] [siege-duration]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash, Grep, Glob, Read] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "deployment" priority: "normal" source: ".claude/commands/siege-master.md" migrated_at: "2025-11-13T21:04:59.413825Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🏰 Operation Siege Master - Long-term Intelligence Campaign

**Classification**: SECRET **Operational Authority**: Migration Orchestration Specialist **Mission
Type**: Extended Intelligence Operations

Execute long-term intelligence siege with systematic target analysis and gradual penetration.

## Mission Parameters - **Fortress Target**: $1 - **Siege Duration**: $2 (default: long-term) -
**Intelligence Blockade**: COMPREHENSIVE - **Penetration Strategy**: SYSTEMATIC

## Siege Establishment Protocol

Establishing intelligence siege against target: **$1** for duration: **${2:-long-term}**

### Phase 1: Reconnaissance and Target Assessment (7-14 days) - **Objective**: Fortress mapping and
defensive analysis - **Approach**: Comprehensive target reconnaissance - **Deliverable**: Complete
target profile and vulnerability assessment

### Phase 2: Perimeter Establishment and Isolation (14-21 days) - **Objective**: Information
blockade establishment - **Approach**: Comprehensive surveillance deployment - **Deliverable**:
Monitoring perimeter with full coverage

### Phase 3: Systematic Weakness Exploitation (30-60 days) - **Objective**: Gradual defensive
weakening - **Approach**: Systematic vulnerability exploitation - **Deliverable**: Progressive
access expansion

### Phase 4: Infiltration and Intelligence Extraction (60-90 days) - **Objective**: Deep
intelligence collection - **Approach**: Sustained intelligence gathering - **Deliverable**:
Comprehensive intelligence portfolio

### Phase 5: Fortress Capitulation and Intelligence Domination (Variable) - **Objective**: Complete
intelligence dominance - **Approach**: Total information control - **Deliverable**: Strategic
intelligence superiority

## Siege Operations Execution

Deploying Migration Orchestration Specialist for extended siege operations:

### Intelligence Perimeter Establishment - **Monitoring Networks**: Continuous surveillance of
target activities - **Data Collection Points**: Strategic intelligence gathering positions -
**Analysis Coordination**: Real-time intelligence processing - **Threat Assessment**: Ongoing
security and risk evaluation

### Systematic Penetration Campaign - **Entry Vector Analysis**: Identification of access
opportunities - **Progressive Access**: Gradual expansion of intelligence reach - **Relationship
Mapping**: Complete network analysis and correlation - **Behavioral Pattern Analysis**: Long-term
behavioral intelligence

### Siege Success Metrics - **Intelligence Coverage**: Comprehensive target understanding - **Access
Expansion**: Progressive intelligence gathering capability - **Threat Neutralization**: Risk
mitigation and security assurance - **Strategic Advantage**: Long-term intelligence superiority

Engaging Migration Orchestration Specialist for sustained siege operations...

---

**Migration Information**: - **Source**: .claude/commands/siege-master.md - **Migrated**:
2025-11-13T21:04:59.415172Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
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
