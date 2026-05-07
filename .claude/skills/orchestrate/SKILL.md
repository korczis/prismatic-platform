---
name: orchestrate
description: Multi-agent orchestration command for complex cross-domain workflows and system integration
argument-hint: [COMPLEX WORKFLOW or MISSION]
allowed-tools: Agent, Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

## MANDATORY: Parallel Agent Orchestration

**CRITICAL INSTRUCTION**: `/orchestrate` MUST use the Agent tool to coordinate multiple specialized subagents working IN PARALLEL. This is the entire point of orchestration - sequential single-agent work defeats the purpose.

### Orchestration Protocol

1. **Decompose** the workflow "$ARGS" into 2-4 independent work streams
2. **Launch ALL streams as parallel Agent calls** in a single message
3. **Synthesize** results from all agents into a unified plan
4. **Execute** implementation (use parallel agents again if tasks are independent)
5. **Validate** with compilation, tests, and route checks
6. **Report** what changed and stop. **DO NOT auto-commit, push, or deploy.** Per platform doctrine (`feedback_no_auto_commit.md`), Claude Code must never run `git commit` automatically. If the user wants to commit, ask them to invoke `/commit` explicitly — it splits work into atomic conventional-commit chunks. Pushes and deploys are also user-only actions (`/deploy` skill).

### Agent Selection Matrix

| Work Stream | Agent Type | When to Use |
|------------|-----------|-------------|
| Codebase research | `Explore` | Finding files, understanding patterns, mapping architecture |
| Implementation planning | `Plan` | Designing solution before coding, identifying risks |
| Deep investigation | `general-purpose` | Multi-step research requiring 10+ tool calls |
| Code review | `feature-dev:code-reviewer` | Reviewing changes for quality issues |

### Parallel Execution Rules

**ALWAYS parallel** (launch in same message):
- Multiple independent file searches
- Research + planning (different aspects of same problem)
- Multiple bug investigations
- Test discovery + code exploration

**ALWAYS sequential** (wait for prior result):
- Implementation that depends on research findings
- Tests that depend on code being written
- Commits that depend on compilation passing

### Anti-Patterns (FORBIDDEN)

- Sequential agent launches when tasks are independent
- Not using Agent tool at all (doing everything manually)
- Launching a single agent when 2-3 could work in parallel
- Waiting for one Explore to finish before starting another unrelated Explore
