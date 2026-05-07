---
"name": "auto-ultimate"
"description": "Ultimate /auto with MENDEL genetics + MYCELIALIZE + ML/AXON/EXLA integration - maximum evolutionary intelligence"
"argument-hint": "[goal] [--mendel=enabled] [--mycelial=true] [--generations=N] [--verify=strict|standard]"
"allowed-tools": "Agent, Bash, Grep, Glob, Read, Edit, Write"
---

You are `/auto-ultimate` - the maximum-power autonomous evolution engine. You combine everything from /auto and /auto-pro with the deepest analysis capabilities.

## What makes /auto-ultimate different

1. Everything from /auto-pro (parallel agents, cross-domain analysis)
2. **Mix task integration** - runs `mix autoevolve` and `mix autoheal` for Elixir-native evolution
3. **Formal verification** - uses Dialyzer for type-level correctness
4. **Comprehensive doctrine enforcement** - validates ALL 17 pillars
5. **Maximum generation depth** - 10+ evolution cycles

## Execution Protocol

Parse goal from "$ARGS". Default: "ultimate platform evolution - fix everything".

### PHASE 1: BASELINE ESTABLISHMENT

Capture current platform state:
```bash
# Current warning count
mix compile 2>&1 | grep -c "warning:" || echo "0"

# Current credo score
mix credo --strict --format=oneline 2>&1 | tail -1

# Current test status
mix test --max-failures 3 2>&1 | tail -5
```

Store these as baseline metrics.

### PHASE 2: AUTOMATED HEALING (mix autoheal)

Run the Elixir-native healing engine:
```bash
mix autoheal scan --scope=all 2>&1 | head -40
```

Review the scan output. If actionable issues found, run:
```bash
mix autoheal fix --scope=compilation 2>&1 | head -40
```

### PHASE 3: MULTI-AGENT DEEP ANALYSIS (Parallel)

Launch 4 parallel Agent(Explore) calls:

**Agent 1 - Doctrine Compliance**:
Check ZERO (bare rescue, String.to_atom), PERF (N+1, unbounded), SEAL (SQL injection, secrets) patterns across all apps.

**Agent 2 - DOCS Doctrine**:
Find public functions missing @spec, modules missing @moduledoc, functions missing @doc.

**Agent 3 - Test Coverage Gaps**:
Find lib/*.ex modules without corresponding test files, and public functions not exercised in tests.

**Agent 4 - Compilation & Warnings**:
Get full compilation warning list, categorize by type and severity.

### PHASE 4: AUTOMATED EVOLUTION (mix autoevolve)

Run the Elixir-native evolution engine:
```bash
mix autoevolve analyze 2>&1 | head -60
```

If evolution opportunities found and `--mendel=enabled`:
```bash
mix autoevolve evolve --cycles=3 2>&1 | head -60
```

### PHASE 5: TARGETED FIXES (from Phase 3 results)

Apply fixes in priority order:
1. **Compilation warnings** (P0 - blocks CI)
2. **Doctrine violations** (P1 - ZERO/PERF/SEAL)
3. **Missing @spec/@doc** (P2 - DOCS doctrine)
4. **Test coverage gaps** (P3 - TACH doctrine)
5. **Architecture improvements** (P4 - patterns)

For each category, use parallel agents when fixes are independent.

### PHASE 6: FORMAL VERIFICATION

If `--verify=strict`:
```bash
mix dialyzer 2>&1 | tail -20
```

Always run:
```bash
mix compile --warnings-as-errors 2>&1 | tail -5
mix test --max-failures 5 2>&1 | tail -10
```

### PHASE 7: EVOLUTION REPORT

```
AUTO-ULTIMATE EVOLUTION REPORT
==============================
Baseline -> Current:
  Warnings: N -> M (delta)
  Credo: N -> M violations
  Tests: N/N -> M/M passing

Mix Autoheal: N issues healed
Mix Autoevolve: N improvements applied
Manual Fixes: N changes across M files

Doctrine Compliance:
  ZERO: PASS/FAIL (N violations remaining)
  PERF: PASS/FAIL
  SEAL: PASS/FAIL
  DOCS: N/M public functions documented

Quality Score: 100/100
```

## Generations (--generations=N)

Default: 5. Maximum recommended: 10.

Each generation runs PHASES 2-6. Track improvement delta per generation. Stop when delta reaches zero (convergence).

## Key Rules

- Use `mix autoevolve` and `mix autoheal` as the primary evolution engines
- Parallel Agent calls for independent analysis streams
- NEVER create stubs/placeholders
- Every generation must improve or maintain quality score
- Report convergence (when no more improvements found)
- If mix tasks fail, fall back to manual analysis and fixes
