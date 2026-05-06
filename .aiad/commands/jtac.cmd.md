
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

**MANDATORY FIRST ACTION** (binding for `/jtac`):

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


# /jtac - Joint Tactical Analysis Commander

**Command**: `/jtac` **Agent**: `marksman-jtac` **Category**: analysis **Priority**: high

## Description

Deep semantic codebase analysis with intelligent TODO generation, architectural reconnaissance, and
remediation roadmaps.

## Command Specification

`command-spec yaml command-spec: id: "jtac" name: "/jtac" version: "1.0.0" agent: "marksman-jtac" invocation: prefix: "/" argument_hint: "[SCOPE] [ANALYSIS-MODE] [FOCUS-AREAS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "scope" position: 1 required: true type: "string" description: "Analysis target (app, directory, file, module)" - name: "analysis_mode" position: 2 required: false type: "string" values: ["quick", "standard", "deep"] default: "standard" description: "Depth of analysis" - name: "focus_areas" position: 3 required: false type: "string" description: "Specific analysis dimensions (comma-separated)" options: - name: "--threshold" type: "string" description: "Custom thresholds (e.g., 'latency:100ms,queries:5')" - name: "--create-tickets" type: "boolean" default: false description: "Auto-generate PLAT-#### tickets" - name: "--inject-todos" type: "boolean" default: false description: "Inject TODO comments into code" metadata: category: "analysis" priority: "high" source: ".claude/commands/jtac.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **marksman-jtac** agent, which provides: - Semantic code analysis (not just
pattern matching) - Smart TODO generation with prioritization - Architectural intelligence - Impact
assessment and ROI calculations - Remediation roadmaps

## Parameters

- **$1** (scope): Analysis target (app, directory, file, module) - **$2** (analysis_mode): quick,
standard, deep (default: standard) - **$3** (focus_areas): performance, security, quality,
architecture, documentation, testing, all

## Options

- `--threshold=THRESHOLDS`: Custom analysis thresholds - `--create-tickets`: Auto-generate PLAT-####
tickets - `--inject-todos`: Inject TODO comments into code

## Usage Examples

```bash
# Analyze entire app
/jtac apps/prismatic_web

# Quick reconnaissance
/jtac apps/prismatic_web quick

# Deep security analysis
/jtac apps/prismatic security deep

# Performance focus with tickets
/jtac apps/prismatic_web performance --create-tickets

# Multi-focus analysis
/jtac apps/prismatic "performance,security,quality"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Analysis Modes

| Mode | Duration | Coverage | |------|----------|----------| | quick | 5-10 min | Reconnaissance,
hot zones, basic metrics | | standard | 15-30 min | Full semantic analysis, TODO generation | | deep
| 45-60 min | Multi-layer intelligence, dependency tracing |

## Focus Areas

- **performance**: Bottlenecks, N+1 queries, inefficient algorithms - **security**: Vulnerabilities,
input validation, authentication - **quality**: Code smells, complexity, maintainability -
**architecture**: Coupling, cohesion, pattern violations - **documentation**: Missing docs, unclear
naming, outdated comments - **testing**: Coverage gaps, missing edge cases, flaky tests - **all**:
Complete multi-dimensional analysis

## Output Files

- **Intelligence Report**: `.claude/jtac-analysis/YYYY-MM-DD-{module}-analysis.md` - **TODO List**:
`.claude/todos/YYYY/MM/DD/jtac-generated-todos.md` - **Remediation Roadmap**: `.claude/jtac-analysis/YYYY-MM-DD-remediation-roadmap.md`

## Integration

- Syncs to MCP Blackboard for agent coordination - Triggers quality gate validation - Provides
intelligence to QA, security, and performance agents

---

**Migration Information**: - **Source**: .claude/commands/jtac.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
