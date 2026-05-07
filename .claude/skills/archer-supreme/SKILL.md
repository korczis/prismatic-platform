---
"name": "archer-supreme"
"description": "Ultimate authority intelligence operation for impossible missions"
"argument-hint": "[impossible-mission] [unlimited-resources]"
"allowed-tools": "Agent, Task, WebFetch, Bash, Grep, Glob, Read, Edit, Write"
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

### Step 4: Validate

- Run compilation check (`mix compile --warnings-as-errors`)
- Run relevant tests
- **DO NOT commit or push.** Per platform doctrine (`feedback_no_auto_commit.md`), Claude Code must never run `git commit` or `git push` automatically. Report what changed; the user invokes `/commit` (atomic commits) and `/deploy` (push/deploy) explicitly.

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

## Health-Aware Orchestration (168h Velocity Learning)

Every ARCHER SUPREME mission SHOULD be health-aware. This prevents working on features while the system is broken (identified as velocity killer in 6/10 sessions over 168h).

### Pre-Mission Health Check

Before launching parallel agents, check system health via the ErrorLedger PatternTracker:

```bash
mix run -e 'IO.puts Prismatic.OrchestrationHealth.summary_line()'
```

**Interpret the output:**
- `[CLEAN]` - System healthy, proceed with full mission
- `[ERRORS_PRESENT]` - Errors exist but manageable, proceed with awareness
- `[HIGH_ERROR_RATE]` - 10+ errors in 5min, consider stabilization before feature work
- `[NEW_ERRORS]` - New patterns detected, investigate before proceeding

### Post-Mission Health Verification

After completing work and before committing, verify no regressions were introduced:

```elixir
# Compare before/after snapshots
{:ok, after_snap} = Prismatic.OrchestrationHealth.quick_snapshot()
delta = Prismatic.OrchestrationHealth.compare(before_snap, after_snap)
# delta.regressed? == true means new error patterns appeared
```

### Real-Time Error Feed

During mission execution, errors are visible at `/admin/error-feed` in real-time. The PatternTracker deduplicates and highlights NEW patterns that have never been seen before.

### LiveView Mount Hardening

When fixing LiveView routes that return 500, apply the defensive mount pattern:

```elixir
# Wrap data-loading in mount with try/rescue
# ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
socket =
  try do
    socket |> load_data()
  rescue
    e ->
      Logger.warning("Mount data load failed: #{inspect(e)}")
      socket |> assign_safe_defaults()
  end
```

This pattern was applied to 29+ LiveViews across the last 168h and eliminated 65+ route failures.
