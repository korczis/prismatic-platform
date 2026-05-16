
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 6
  max_agents: 12
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/archer-supreme`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (6) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 6 and 12 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /archer-supreme - Command Specification

**Command**: `/archer-supreme` **Agent**: `archer-supreme` **Category**: crisis-management
**Priority**: critical **Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with
absolute confidence

## Description

Ultimate authority intelligence operation for impossible missions

**[NO MERCY | NO DOUBTS] CERTIFIED**

## Command Specification

`command-spec yaml command-spec: id: "archer-supreme" name: "/archer-supreme" version: "1.1.0" agent: "archer-supreme" invocation: prefix: "/" argument_hint: "[impossible-mission] [unlimited-resources]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" # MANDATORY: NO MERCY, NO DOUBTS enforcement enforcement: doctrine: "no-mercy-no-doubts" compliance: mandatory quality_gates: strict incomplete_allowed: false metadata: category: "crisis-management" priority: "critical" source: ".claude/commands/archer-supreme.md" migrated_at: "2025-11-13T20:11:20.353132Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **archer-supreme** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🏆 Operation Archer Supreme - Ultimate Authority Command

**Classification**: COSMIC CLEARANCE REQUIRED **Command Authority**: Prismatic Supreme Commander
(GENERAL ARCHER) **Mission Type**: Impossible Mission Coordination

Execute impossible mission with unlimited authority and resource allocation.

## Supreme Command Authorization - **Mission Classification**: IMPOSSIBLE - **Authority Level**:
UNLIMITED - **Resource Allocation**: INFINITE - **Success Guarantee**: ARCHER LEVEL CONFIDENCE

## Mission Parameters - **Impossible Challenge**: $1 - **Resource Authorization**: $2 (default:
unlimited) - **Innovation Authority**: ENABLED - **Timeline Flexibility**: WHATEVER NECESSARY

## 🔄 Mandatory Context Management

**BEFORE STARTING MISSION**: 1. ✅ Load latest session context from `.claude/session-context/` 2. ✅
Review previous ARCHER SUPREME missions and outcomes 3. ✅ Check for related mission archives in
`.claude/reports/ARCHER-SUPREME-MISSION-ARCHIVE/` 4. ✅ Understand current platform state and recent
changes

**DURING MISSION**: 1. ✅ Auto-save context every 30 minutes 2. ✅ Save context after each phase
completion 3. ✅ Document all decisions with rationale 4. ✅ Log all files modified and deliverables
created

**AT MISSION END**: 1. ✅ **MANDATORY**: Save complete mission context to
`.claude/session-context/YYYY-MM-DD-archer-supreme-{mission-name}-session.md` 2. ✅ Include:
objectives, all phases, all agents, all deliverables, all decisions, restoration instructions 3. ✅
Create mission archive in `.claude/reports/ARCHER-SUPREME-MISSION-ARCHIVE/` (if COSMIC CLEARANCE) 4.
✅ Verify context file completeness and future restoration capability

**Enforcement**: ABSOLUTE - Context saving is non-negotiable for ARCHER SUPREME missions

See `.claude/protocols/CONTEXT-MANAGEMENT-PROTOCOL.md` for complete protocol.

---

## Supreme Strategic Synthesis

Activating ultimate command authority for impossible mission: **$1** with resources: **${2:-unlimited}**

### Phase 0: Context Loading and Mission Preparation (5-10 minutes) - Load latest session context -
Review previous missions and learnings - Understand current platform state - Identify starting
checkpoint

### Phase 1: Mission Impossible Assessment (0-30 minutes) - Situation analysis with unlimited agent
coordination - Classification of impossibility factors - Resource requirement estimation (unlimited
authorization) - Innovation requirement identification

### Phase 2: Supreme Strategic Synthesis (30-120 minutes) - Strategic intelligence analysis
(Prismatic Guru coordination) - Tactical execution planning (all available specialists) - Innovation
strategy development - Multi-agent formation deployment

### Phase 3: Operation Execution (Variable - whatever time required) - All-agent coordination
deployment - Real-time adaptation and course correction - Continuous success metric monitoring -
Innovation implementation as required

### Phase 4: Mission Completion Validation (30-60 minutes) - Success criteria verification -
Innovation documentation for future use - Mission pattern library update - Archer-level confidence
confirmation

### Phase 5: Context Preservation and Handoff (15-30 minutes - MANDATORY) - **MANDATORY**: Save
complete session context - Create mission archive (if COSMIC CLEARANCE) - Document all deliverables
with full paths - Write restoration instructions for future sessions - Verify context file written
successfully - Announce context save location

**Context save is THE FINAL STEP - mission not complete until context saved.**

## Supreme Authority Activation

Engaging Prismatic Supreme Commander with unlimited coordination:

**MISSION**: $1 **AUTHORIZATION**: COSMIC CLEARANCE **AGENTS**: ALL AVAILABLE **TIMELINE**: WHATEVER
IS NECESSARY FOR SUCCESS

Through unlimited authority, innovative strategic-tactical synthesis, and archer-level belief in
inevitable success, achieve the impossible.

---

**Migration Information**: - **Source**: .claude/commands/archer-supreme.md - **Migrated**:
2025-11-13T20:11:20.354434Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
