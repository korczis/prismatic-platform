---
name: orchestrate
description: Multi-agent orchestration command for complex cross-domain workflows and system integration
argument-hint: [COMPLEX WORKFLOW or MISSION]
allowed-tools: Agent, Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
model: claude-haiku-4-5-20251001
---

## Parallel Agent Orchestration (when warranted)

Use the Agent tool to coordinate specialized subagents in parallel **when the work genuinely decomposes into 2+ independent streams**. Single-agent or inline execution is correct for the rest.

### When to spawn parallel agents

| Situation | Action |
|----|----|
| Work has 2-4 truly independent streams (research + planning, multi-bug investigation, multi-area code search) | Launch parallel `Agent` calls in one message |
| Single straightforward investigation (≤5 tool calls, single area) | Run inline — don't spawn |
| Meta-question, advice, small surgical edit, conversational reply | Run inline — don't spawn |
| Implementation that depends on prior research output | Sequential, not parallel |

**Default to inline.** Spawn agents only when the wall-clock or context-window cost of inline work clearly exceeds the cost of fan-out.

### Cost discipline

When you do spawn agents, pass a cheaper model for routine work:

- **`model: "haiku"`** for: `Explore` (file/grep search), `general-purpose` (routine multi-step research), code-reviewer/comment-analyzer/test-analyzer (rubric-based reviews)
- **Default model** (inherits parent) for: `Plan`, `feature-dev:code-architect`, `silent-failure-hunter`, `type-design-analyzer`, anything requiring real reasoning

Pass via the `model` parameter on the `Agent` tool call:

```
Agent(subagent_type="Explore", model="haiku", description="…", prompt="…")
```

### Orchestration Protocol

1. **Decide** whether the workflow "$ARGS" actually decomposes — if not, work inline
2. **Decompose** into 2-4 independent streams (only when warranted)
3. **Launch** parallel `Agent` calls in a single message, with `model: "haiku"` where appropriate
4. **Synthesize** results into a unified plan
5. **Execute** implementation (parallel if independent, sequential if dependent)
6. **Validate** with compilation, tests, route checks
7. **Report** what changed and stop. **DO NOT auto-commit, push, or deploy.** Per platform doctrine (`feedback_no_auto_commit.md`), Claude Code must never run `git commit` automatically. If the user wants to commit, ask them to invoke `/commit` explicitly. Pushes and deploys are also user-only actions (`/deploy` skill).

### Agent Selection Matrix

| Work Stream | Agent Type | Model | When to Use |
|------------|-----------|-------|-------------|
| Codebase research | `Explore` | haiku | Finding files, patterns, mapping architecture |
| Implementation planning | `Plan` | default | Designing solution before coding, identifying risks |
| Deep investigation | `general-purpose` | haiku | Multi-step research requiring 10+ tool calls |
| Code review | `feature-dev:code-reviewer` | haiku | Reviewing changes for quality issues |
| Architecture design | `feature-dev:code-architect` | default | Cross-cutting design with real tradeoffs |

### Parallel Execution Rules

**Parallel-when-independent** (single message, multiple `Agent` calls):
- Multiple independent file searches in different areas
- Research + planning on different aspects of same problem
- Multiple bug investigations across separate modules

**Sequential-when-dependent**:
- Implementation that depends on prior research findings
- Tests that depend on code being written
- Validation that depends on compilation passing

### Anti-Patterns

- Spawning agents for tasks that need ≤5 tool calls and fit inline
- Spawning multiple agents whose findings will all be re-read sequentially anyway
- Using default Opus model for routine search/review work
- Auto-committing or auto-pushing after agents return (always user-triggered)
