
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

**MANDATORY FIRST ACTION** (binding for `/fofr`):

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


# /fofr - Fit or Fix or Refactor Command

**Command**: `/fofr` **Agent**: `code-quality-commander` **Category**: code_quality **Priority**:
high

## Description

Intelligent code quality command that analyzes code and determines whether it fits quality
standards, needs fixing, or requires refactoring.

## Command Specification

`command-spec yaml command-spec: id: "fofr" name: "/fofr" version: "1.0.0" agent: "code-quality-commander" invocation: prefix: "/" argument_hint: "[TARGET] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "target" position: 1 required: false type: "string" description: "Target file, module, or directory" options: - name: "--action" type: "string" values: ["auto", "fit", "fix", "refactor"] default: "auto" description: "Action to perform (auto-detect by default)" - name: "--depth" type: "string" values: ["quick", "standard", "deep"] default: "standard" description: "Analysis depth" - name: "--dry-run" type: "boolean" default: false description: "Preview changes without applying" metadata: category: "code_quality" priority: "high" source: ".claude/commands/fofr.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **code-quality-commander** agent, which provides: - Code quality assessment
(FIT check) - Bug and issue fixing (FIX action) - Structural improvement (REFACTOR action) -
Intelligent action selection (AUTO mode)

## Parameters

- **$1** (target): Target file, module, or directory

## Options

- `--action=ACTION`: auto, fit, fix, refactor (default: auto) - `--depth=DEPTH`: quick, standard,
deep (default: standard) - `--dry-run`: Preview changes without applying

## Usage Examples

```bash
# Auto-detect best action
/fofr apps/prismatic/lib/orchestrator.ex

# Check if code fits standards
/fofr apps/prismatic_web --action fit

# Fix issues
/fofr lib/storage/adapter.ex --action fix

# Refactor for better structure
/fofr apps/prismatic/lib/agents --action refactor

# Deep analysis with preview
/fofr . --depth deep --dry-run

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Decision Matrix

```
FOFR ANALYSIS
=============

FIT (Code meets standards)
  - Passes all quality gates
  - No compilation warnings
  - Meets complexity thresholds
  - Good test coverage
  -> Action: None required

FIX (Code needs bug fixes)
  - Compilation warnings/errors
  - Failing tests
  - Runtime errors
  - Security vulnerabilities
  -> Action: Targeted fixes

REFACTOR (Code needs structural improvement)
  - High complexity
  - Duplicate code
  - Poor cohesion
  - Tight coupling
  -> Action: Structural changes
```

## Output Format

```markdown
## FOFR Analysis Report

### Target
[Target path]

### Assessment: [FIT | FIX | REFACTOR]

### Analysis
- Quality Score: XX/100
- Complexity: Low/Medium/High
- Test Coverage: XX%
- Warnings: X

### Findings
1. [Finding 1]
2. [Finding 2]
3. [Finding 3]

### Recommended Action
[Detailed recommendation]

### Changes (if applied)
- [Change 1]
- [Change 2]
```

## Workflow

```
/fofr [target]
    |
    v
PHASE 1: ANALYSIS
    - Scan target code
    - Check quality gates
    - Measure complexity
    - Identify issues
    |
    v
PHASE 2: DECISION
    - Compare against thresholds
    - Classify as FIT/FIX/REFACTOR
    - Prioritize actions
    |
    v
PHASE 3: ACTION (unless --dry-run)
    - Apply fixes (FIX)
    - Apply refactoring (REFACTOR)
    - Validate changes
    |
    v
PHASE 4: VERIFICATION
    - Run quality gates
    - Run tests
    - Confirm improvement
```

---

**Migration Information**: - **Source**: .claude/commands/fofr.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
