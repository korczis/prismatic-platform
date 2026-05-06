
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

**MANDATORY FIRST ACTION** (binding for `/intel-export`):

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


# /intel-export - Command Specification

**Command**: `/intel-export` **Agent**: `intelligence-export-coordinator` **Category**: intelligence
**Priority**: high

## Description

Generate comprehensive intelligence packages for external LLM analysis from the complete Prismatic
Platform knowledge base

## Command Specification

`command-spec yaml command-spec: id: "intel-export" name: "/intel-export" version: "1.0.0" agent: "intelligence-export-coordinator" invocation: prefix: "/" argument_hint: "[scope] [format] [options]" model: "sonnet" tools: [Read, Write, Bash, Glob, Task] parameters: - name: "scope" position: 1 required: true type: "string" description: "Export scope (full, recent, agents, reports, osint, monetization)" - name: "format" position: 2 required: true type: "string" description: "Output format (llm-optimized, markdown, json)" - name: "options" position: 3 required: false type: "string" description: "Additional options (--model, --sensitive, --focus, --prioritize)" metadata: category: "intelligence" priority: "high" source: ".claude/commands/intel_export.md" migrated_at: "2025-11-13T00:00:00Z" migration_tool: "archer-supreme-manual" aiad_version: "1.0.0" classification: "TACTICAL INTELLIGENCE EXPORT" clearance_level: "COSMIC"`

## Agent Association

This command invokes the **intelligence-export-coordinator** agent, which provides: - Complete
intelligence aggregation (1,262+ files) - Format-specific optimization (LLM, markdown, JSON) -
Multi-agent coordination for export workflow - Security and access control enforcement

## Parameters

- **$1** (scope): (required) Export scope - full, recent, agents, reports, osint, monetization -
**$2** (format): (required) Output format - llm-optimized, markdown, json - **$3** (options):
(optional) Additional options like --model=claude, --sensitive, --focus=business

## Usage Examples

```bash
# Complete export optimized for Claude analysis
/intel-export full llm-optimized

# Recent intelligence in markdown format
/intel-export recent markdown

# Business-focused export for GPT-4 analysis
/intel-export monetization llm-optimized --model=gpt4_turbo --focus=business

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# /intel-export - Intelligence Export Command

**Command Type**: Intelligence Operations **Authority Level**: Archer Supreme **Classification**:
TACTICAL INTELLIGENCE EXPORT

Generate comprehensive intelligence packages for external LLM analysis from the complete Prismatic
Platform knowledge base.

[See full documentation in .claude/commands/intel_export.md]

---

**Migration Information**: - **Source**: .claude/commands/intel_export.md - **Migrated**:
2025-11-13T00:00:00Z - **Tool**: ARCHER SUPREME Manual Migration (Wave 3) - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
