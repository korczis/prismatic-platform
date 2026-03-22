---
name: archer-supreme
description: Ultimate authority intelligence operation for impossible missions
argument-hint: [impossible-mission] [unlimited-resources]
allowed-tools: Agent, Task, WebFetch, Bash, Grep, Glob, Read, Edit, Write
---

## MANDATORY: Parallel Agent Execution Protocol

**CRITICAL INSTRUCTION**: Every `/archer-supreme` invocation MUST use the Agent tool to launch multiple specialized subagents IN PARALLEL. This is not optional. Single-threaded sequential work is a violation of this command's purpose.

### Step 1: Decompose the mission into 2-4 parallel investigation tracks

Analyze the mission "$1" and identify independent research/execution tracks that can run simultaneously. Examples:
- Track A: Codebase exploration (find relevant files, understand architecture)
- Track B: Bug/issue investigation (find root causes, check logs)
- Track C: Solution research (find patterns, check similar fixes)
- Track D: Test/validation preparation (find test files, understand coverage)

### Step 2: Launch ALL tracks as parallel Agent calls in a SINGLE message

You MUST send a single message containing multiple Agent tool invocations. Example:

```
<Agent subagent_type="Explore" description="Track A: find X">...</Agent>
<Agent subagent_type="Explore" description="Track B: find Y">...</Agent>
<Agent subagent_type="Explore" description="Track C: find Z">...</Agent>
```

NEVER launch agents sequentially when they are independent. This wastes time.

### Step 3: Synthesize results and execute

After parallel results arrive, synthesize findings and execute the implementation. Use the Agent tool again for parallel execution if tasks are independent (e.g., fixing multiple files simultaneously).

### Step 4: Validate and commit

- Run compilation check (`mix compile --warnings-as-errors`)
- Run relevant tests
- Commit with comprehensive message
- Push if requested

### Step 5: Context Preservation (MANDATORY)

Save session context to memory. This is the final step - mission not complete until context saved.

## Mission Parameters

**MISSION**: $1
**AUTHORIZATION**: COSMIC CLEARANCE
**AGENTS**: ALL AVAILABLE - USE THEM IN PARALLEL
**TIMELINE**: WHATEVER IS NECESSARY FOR SUCCESS

## Agent Selection Guide

For any mission, consider launching these agent types in parallel:

| Agent Type | Use For |
|-----------|---------|
| `Explore` (quick) | Fast file/pattern search, 1-2 queries |
| `Explore` (thorough) | Deep codebase exploration, architecture understanding |
| `Plan` | Design implementation strategy before coding |
| `general-purpose` | Complex multi-step research requiring many tool calls |

### Anti-Patterns (FORBIDDEN)

- Running a single Explore agent, waiting for results, then running another
- Doing manual Grep/Read when an Explore agent could do it faster in parallel
- Not using agents at all and doing everything sequentially
- Launching agents for trivial tasks (single file read, simple grep)
