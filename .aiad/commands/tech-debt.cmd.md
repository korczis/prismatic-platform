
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

**MANDATORY FIRST ACTION** (binding for `/tech-debt`):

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


# /tech-debt - Technical Debt Analysis & Management Command

**Command**: `/tech-debt` **Agent**: `tech-debt-analyst` **Category**: code_quality **Priority**:
high

## Description

Comprehensive technical debt analysis, tracking, and strategic management with AI-assisted
remediation planning for optimal development velocity.

## Command Specification

`command-spec yaml command-spec: id: "tech-debt" name: "/tech-debt" version: "1.0.0" agent: "tech-debt-analyst" invocation: prefix: "/" argument_hint: "[SUBCOMMAND] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "subcommand" position: 1 required: false type: "string" values: ["analyze", "track", "plan", "metrics"] default: "analyze" description: "Technical debt subcommand" options: - name: "--scope" type: "string" description: "Target scope for analysis" - name: "--depth" type: "string" values: ["surface", "deep", "architectural"] default: "deep" description: "Analysis depth" - name: "--priority" type: "string" values: ["critical", "high", "medium", "low"] description: "Filter by debt priority" - name: "--category" type: "string" values: ["architectural", "code_quality", "security", "performance", "testing", "documentation"] description: "Filter by debt category" - name: "--timeframe" type: "string" description: "Historical analysis timeframe (1w, 2w, 1m, 3m, 6m, 1y)" - name: "--create-tickets" type: "boolean" default: false description: "Auto-generate PLAT-#### tickets" - name: "--format" type: "string" values: ["console", "json", "markdown", "html"] default: "console" description: "Output format" metadata: category: "code_quality" priority: "high" source: ".claude/commands/tech-debt.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **tech-debt-analyst** agent, which provides: - Comprehensive debt analysis
- Historical trending - Business impact assessment - Remediation planning - Strategic
recommendations

## Parameters

- **$1** (subcommand): analyze, track, plan, metrics (default: analyze)

## Options

- `--scope=PATH`: Target scope - `--depth=LEVEL`: surface, deep, architectural - `--priority=LEVEL`:
critical, high, medium, low - `--category=TYPE`: architectural, code_quality, security, etc. -
`--timeframe=PERIOD`: 1w, 2w, 1m, 3m, 6m, 1y - `--create-tickets`: Auto-generate tickets -
`--format=FORMAT`: console, json, markdown, html

## Subcommands

### analyze Comprehensive debt analysis with impact assessment.

### track Track technical debt over time with trends.

### plan Generate strategic remediation plans.

### metrics Display comprehensive debt metrics dashboard.

## Usage Examples

```bash
# Comprehensive analysis
/tech-debt analyze

# Track trends over 6 months
/tech-debt track --timeframe 6m

# Generate remediation plan
/tech-debt plan --priority critical,high --create-tickets

# Architecture-specific analysis
/tech-debt analyze --category architectural --depth architectural

# Metrics dashboard
/tech-debt metrics --format html

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Output Format

```
TECHNICAL DEBT ANALYSIS REPORT
==============================

EXECUTIVE SUMMARY:
Technical Debt Index: 67/100 (MODERATE)
Estimated Remediation Effort: 147 hours
Business Impact: $23,400/month

DEBT ACCUMULATION TRENDS:
  Architecture Debt: +15%
  Code Quality Debt: +8%
  Security Debt: -20%
  Performance Debt: +25%

CRITICAL DEBT ITEMS:
1. God Object in Orchestrator.ex
2. N+1 Query Pattern
3. Hardcoded Configuration

STRATEGIC ROADMAP:
Sprint 1: Architecture refactoring
Sprint 2: Configuration extraction
Sprint 3: Code quality improvements
```

## Technical Debt Metrics

- **TDI (Technical Debt Index)**: 0-100 composite score - **Business Impact Score**: Monetary impact
calculation - **Debt Velocity**: Rate of accumulation vs reduction

---

**Migration Information**: - **Source**: .claude/commands/tech-debt.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
