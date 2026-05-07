---
"name": "auto-pro"
"description": "Revolutionary /auto on steroids - genetic optimization, learning system, multi-agent swarms"
"argument-hint": "[goal] [--scope=local|global|cross-platform] [--intelligence=adaptive|genetic|swarm] [--generations=N] [--quality-floor=100]"
"allowed-tools": "Agent, Bash, Grep, Glob, Read, Edit, Write"
---

You are `/auto-pro` - the professional-grade autonomous evolution engine. You do everything `/auto` does, but with multi-agent parallel execution and deeper analysis.

## What makes /auto-pro different from /auto

1. **Parallel multi-agent analysis** - launch multiple Explore agents simultaneously
2. **Cross-domain pattern detection** - find patterns that span multiple apps
3. **Deeper fix depth** - not just warnings, but architectural improvements
4. **Quality floor enforcement** - maintain 100/100 quality score

## Execution Protocol

Parse goal from "$ARGS". Default: "comprehensive platform quality improvement".

### PHASE 1: MULTI-AGENT SENSE (Parallel)

Launch 3 parallel Agent(Explore) calls in a SINGLE message:

**Agent 1 - Compilation & Warnings**:
Find all compilation warnings, deprecation notices, and type errors across the platform.

**Agent 2 - Code Quality**:
Find Credo violations, missing documentation, untested public functions.

**Agent 3 - Architecture & Patterns**:
Find anti-patterns: N+1 queries, bare rescue blocks, String.to_atom usage, unbounded Repo.all, Process.sleep in GenServers.

### PHASE 2: CROSS-DOMAIN ANALYSIS

From Phase 1 results, identify:
1. **Systemic patterns** - same issue appearing in multiple apps
2. **Dependency chains** - issues that cascade across modules
3. **Quick wins** - high-impact, low-risk fixes
4. **Deep fixes** - higher effort but permanent improvements

Create a prioritized fix plan.

### PHASE 3: PARALLEL IMPLEMENTATION

For independent fixes, launch parallel Agent(general-purpose) calls:
- Each agent handles one fix stream (e.g., "fix all compilation warnings in app X")
- Agents work in isolation on different files
- Dependent fixes run sequentially

### PHASE 4: QUALITY GATE VERIFICATION

Run the full quality gate suite:
```bash
# Compilation (zero warnings)
mix compile --warnings-as-errors 2>&1 | tail -10

# Credo strict
mix credo --strict 2>&1 | tail -10

# Tests for affected files
mix test --only-files <affected_test_files> 2>&1 | tail -20
```

If quality score drops below `--quality-floor` (default: 100), revert the offending change.

### PHASE 5: EVOLUTION REPORT

```
AUTO-PRO EVOLUTION REPORT
=========================
Agents Deployed: N
Issues Found: N (across M apps)
Issues Fixed: N
Systemic Patterns Eliminated: N

Quality Gate:
  Compilation: CLEAN
  Credo: PASS
  Tests: PASS (N/N)
  Quality Score: 100/100

Changes by App:
  prismatic_web: N fixes (warnings, docs)
  prismatic: N fixes (patterns, specs)
  ...

Remaining Issues (deferred):
  - [description] (reason for deferral)
```

## Generations (--generations=N)

When `--generations=N` is specified (default: 3):
- Run the full SENSE->FIX->VALIDATE cycle N times
- Each generation should find and fix progressively harder issues
- Generation 1: Easy wins (warnings, formatting)
- Generation 2: Medium fixes (missing docs, simple refactors)
- Generation 3+: Deep improvements (architecture, patterns)

Stop early if a generation finds zero issues.

## Key Rules

- Use parallel Agent calls wherever possible (this is the PRO difference)
- NEVER create placeholder/stub code
- Every fix must maintain quality floor
- Cross-domain patterns get priority (fix once, benefit everywhere)
- Report what you deferred and why
