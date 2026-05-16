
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

**MANDATORY FIRST ACTION** (binding for `/debug-types`):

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


# /debug-types - Command Specification

**Command**: `/debug-types` **Agent**: `type-inference-debugger` **Category**: quality **Priority**:
P1

## Description

Troubleshoot Dialyzer type inference issues, detect conflicting typespecs, identify vague type
declarations, and optimize type system usage

## Command Specification

`command-spec yaml command-spec: id: "debug-types" name: "/debug-types" version: "1.0.0" agent: "type-inference-debugger" invocation: prefix: "/" argument_hint: "[file|module]" model: "claude-opus-4.5" tools: [Read, Grep, Glob, Bash, Edit, Write] parameters: - name: "target" position: 1 required: false type: "string" description: "File or module to analyze (optional, defaults to all)" metadata: category: "quality" priority: "P1" source: "Operation Type Inference Fix learnings" aiad_version: "1.0.0" created_at: "2025-11-24"`

## Agent Association

This command invokes the **type-inference-debugger** agent, which provides: - Dialyzer type
inference troubleshooting - Conflicting typespec detection - Vague typespec identification - Type
system optimization - Quality-assured type fixes

## Parameters

- **$1** (target): File or module to analyze (optional)

## Workflow


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
USER INPUT: /debug-types apps/prismatic_agents/lib/llm_client.ex
    ↓
PHASE 1: CAPTURE DIALYZER OUTPUT
    ├── Run Dialyzer on target
    ├── Capture all warnings
    ├── Identify type inference issues
    └── Extract conflicting typespecs
    ↓
PHASE 2: ANALYZE CONFLICTS
    ├── Find multiple @spec for same function
    ├── Detect vague term() :: term() patterns
    ├── Identify override relationships
    └── Trace delegation chains
    ↓
PHASE 3: RECOMMEND FIXES
    ├── Determine authoritative typespec
    ├── Identify vague specs to remove
    ├── Suggest specific union types
    └── Plan fix strategy
    ↓
PHASE 4: IMPLEMENT FIXES
    ├── Remove conflicting vague typespecs
    ├── Preserve specific union types
    ├── Update delegation chain types
    └── Add @typedoc for complex types
    ↓
PHASE 5: VERIFY
    ├── Run Dialyzer again
    ├── Confirm zero warnings
    ├── Validate type inference correct
    └── Generate fix report
```

## Usage Examples

### Example 1: Specific Module

```bash
/debug-types apps/prismatic_agents/lib/llm_client.ex
```

**Output**:

```markdown
# 🔍 Type Inference Debug: LLMClient

## Dialyzer Warnings Found
```

warning: Function run/3 has conflicting typespecs Line 51: @spec run(provider(), prompt(),
options()) :: result() Line 54: @spec run(term(), term(), term()) :: term()

```

## Root Cause Analysis
Vague typespec at line 54 overrides specific typespec at line 51.
Dialyzer infers most restrictive type (term() :: term()).

## Recommended Fix
**Action**: Remove vague typespec at line 54
**Keep**: Specific typespec at line 51
**Reason**: Preserve type information for callers

## Implementation
Removing conflicting typespec...
✅ Fixed: apps/prismatic_agents/lib/llm_client.ex:54

## Verification
Running Dialyzer...
✅ Zero warnings!
✅ Type inference now correct

## Fix Summary
- Removed: 1 vague typespec
- Preserved: 1 specific typespec
- Warnings: 1 → 0
```

### Example 2: All Modules

```bash
/debug-types
```

Analyzes entire codebase for type inference issues.

### Example 3: Specific App

```bash
/debug-types apps/prismatic_agents/
```

Scans all modules in prismatic_agents app.

## Common Issues Detected

### Issue 1: Conflicting Typespecs

```elixir
# DETECTED:
@spec run(provider(), prompt(), options()) :: result()
@spec run(term(), term(), term()) :: term()  # ← Conflict!

# FIX: Remove vague typespec
```

### Issue 2: Vague Public API Types

```elixir
# DETECTED:
@spec public_function(term()) :: term()  # ← Too vague!

# FIX: Use specific types
@spec public_function(String.t()) :: {:ok, result()} | {:error, atom()}
```

### Issue 3: Delegation Chain Type Loss

```elixir
# DETECTED:
# Public API has specific types, but delegation uses term()
@spec run(provider(), prompt()) :: result()
def run(provider, prompt), do: do_run(provider, prompt)

defp do_run(term(), term()) :: term()  # ← Type info lost!

# FIX: Preserve types through delegation
```

## Quality Gates

All type fixes MUST: - Zero Dialyzer warnings - One @spec per function - No term() :: term() in
public APIs - Specific union types preserved - Delegation chains type-safe

## Related Commands

- `/debug-types` → `/verify-patterns` (check pattern matches after fix) - `/debug-types` → `/test`
(add tests for type safety) - `/debug-types` → `/doc` (document type decisions)

## Performance

- Analysis: <2s per module - Fix: <1s per typespec - Verification: ~10s Dialyzer run - Total: ~15s
for typical module

## Tips for Best Results

1. **Run After Warnings** - Use when Dialyzer shows confusing warnings 2. **Focus on Public APIs** -
Start with public functions first 3. **Verify Thoroughly** - Always run Dialyzer after fixes 4.
**Document Decisions** - Add @typedoc for complex types 5. **Prevent Recurrence** - Add quality gate
checks

---

**Command Status**: ✅ Validation Phase **Version**: 1.0.0 **Created**: 2025-11-24 **Source**:
Operation Type Inference Fix learnings

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
