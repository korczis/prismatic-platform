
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

**MANDATORY FIRST ACTION** (binding for `/svihadlo`):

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


# /svihadlo - Rapid UI Feature Implementation Command

**Command**: `/svihadlo` **Agent**: `rapid-feature-specialist` **Category**: rapid_development
**Priority**: high

## Description

Ultra-fast visible feature implementation - from concept to working UI in 5-15 minutes. Philosophy:
"If it's not in UI, it doesn't exist."

## Command Specification

`command-spec yaml command-spec: id: "svihadlo" name: "/svihadlo" version: "1.0.0" agent: "rapid-feature-specialist" invocation: prefix: "/" argument_hint: "[FEATURE-DESCRIPTION]" model: "claude-sonnet-4-20250514" tools: [Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "feature" position: 1 required: true type: "string" description: "Feature description (what user should see/do)" options: - name: "--emergency" type: "boolean" default: false description: "Emergency mode (target: 3-5 minutes)" - name: "--template" type: "string" values: ["dashboard", "list", "form", "detail", "custom"] description: "UI template to use" metadata: category: "rapid_development" priority: "high" source: ".claude/commands/svihadlo.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **rapid-feature-specialist** agent, which provides: - Ultra-fast UI
implementation - Flowbite/TailwindCSS design - Phoenix LiveView integration - Navigation integration
- Rapid validation

## Parameters

- **$1** (feature): Feature description

## Options

- `--emergency`: Emergency mode (3-5 min target) - `--template=TYPE`: dashboard, list, form, detail,
custom

## Usage Examples

```bash
# Quick dashboard
/svihadlo "system resources monitoring dashboard"

# Investigation list
/svihadlo "investigation list with filters"

# New form
/svihadlo "form for creating new investigation"

# Emergency mode
/svihadlo --emergency "status page for system health"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Core Philosophy

```
VISIBILITY FIRST
- If it's not in UI -> doesn't exist
- If it's not clickable -> not implemented
- If it's not accessible -> not finished
- SPEED without compromising QUALITY
```

## Workflow

```
PHASE 1: RAPID ANALYSIS (30 seconds)
    - Parse feature description
    - Identify UI components
    - Determine fastest path
    - Select optimal agents

PHASE 2: PARALLEL IMPLEMENTATION (3-5 minutes)
    - Generate LiveView component
    - Add route to router.ex
    - Update navigation.ex
    - Create backend context (if needed)

PHASE 3: RAPID INTEGRATION (2-3 minutes)
    - Wire up components
    - Add to navigation menu
    - Ensure links work
    - Verify accessibility

PHASE 4: FAST VALIDATION (1-2 minutes)
    - mix compile (must pass)
    - Test routes with curl
    - Verify navigation links

PHASE 5: INSTANT DELIVERY
    - Show URL
    - Show navigation path
    - Brief summary
```

## Output Format

```
SVIHADLO COMPLETE
=================

FEATURE URL:
   http://localhost:4000/[path]

NAVIGATION PATH:
   Click: [Menu] -> [Submenu] -> [Feature]

FILES CREATED/MODIFIED:
   - lib/prismatic_web/live/[feature]_live.ex (NEW)
   - lib/prismatic_web/router.ex (MODIFIED)
   - lib/prismatic_web/components/navigation.ex (MODIFIED)

VALIDATION STATUS:
   - Compilation: PASS
   - Route test: PASS
   - Navigation: VISIBLE

IMPLEMENTATION TIME: [X] minutes

FEATURE IS LIVE AND ACCESSIBLE
```

## Speed vs Quality

**Optimizes:** - Time to visible feature - UI accessibility - Working state - User experience -
Basic functionality

**Defers:** - Comprehensive testing -> /test - Security hardening -> /security-audit - Performance
optimization -> /perf-profile - Documentation -> /doc

---

**Migration Information**: - **Source**: .claude/commands/svihadlo.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
