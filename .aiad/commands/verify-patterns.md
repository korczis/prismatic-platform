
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

**MANDATORY FIRST ACTION** (binding for `/verify-patterns`):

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


# /verify-patterns - Command Specification

**Command**: `/verify-patterns`
**Agent**: `pattern-matching-auditor`
**Category**: quality
**Priority**: P1

## Description

Verify pattern matching correctness, detect arity mismatches (2-tuple vs 3-tuple), validate return types, and prevent FunctionClauseError crashes

## Command Specification

```command-spec yaml
command-spec:
  id: "verify-patterns"
  name: "/verify-patterns"
  version: "1.0.0"
  agent: "pattern-matching-auditor"

  invocation:
    prefix: "/"
    argument_hint: "[file|module|all]"
    model: "claude-opus-4.5"
    tools: [Read, Grep, Glob, Bash, Edit, Write]
    parameters:
      - name: "scope"
        position: 1
        required: false
        type: "string"
        description: "Scope to audit (file, module, or all)"

  metadata:
    category: "quality"
    priority: "P1"
    source: "Operation Type Inference Fix learnings (Bravo Squad)"
    aiad_version: "1.0.0"
    created_at: "2025-11-24"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Agent Association

This command invokes the **pattern-matching-auditor** agent, which provides:
- Pattern match arity verification
- Unreachable clause detection
- Return type validation
- Documentation consistency checking
- FunctionClauseError prevention

## Parameters

- **$1** (scope): Audit scope - file path, module name, or "all" (optional, defaults to all)

## Workflow

```
USER INPUT: /verify-patterns apps/prismatic_agents/
    ↓
PHASE 1: EXTRACT PATTERNS
    ├── Scan for case/with/receive
    ├── Extract all pattern matches
    ├── Identify LLM client calls
    └── Build pattern database
    ↓
PHASE 2: VERIFY ARITY
    ├── Check 2-tuple vs 3-tuple consistency
    ├── Verify pattern matches return type
    ├── Detect missing destructuring elements
    └── Identify arity mismatches
    ↓
PHASE 3: CROSS-REFERENCE DOCS
    ├── Compare @doc with actual code
    ├── Verify @spec matches patterns
    ├── Check examples are correct
    └── Detect documentation drift
    ↓
PHASE 4: DETECT UNREACHABLE
    ├── Analyze clause ordering
    ├── Find catch-alls before specifics
    ├── Identify unreachable patterns
    └── Recommend reordering
    ↓
PHASE 5: FIX VIOLATIONS
    ├── Update arity mismatches
    ├── Reorder unreachable clauses
    ├── Sync documentation
    └── Add missing error handling
    ↓
PHASE 6: GENERATE REPORT
    ├── Summary of violations
    ├── Fixes applied
    ├── Verification results
    └── Compliance status
```

## Usage Examples

### Example 1: Specific App
```bash
/verify-patterns apps/prismatic_agents/
```

**Output**:
```markdown
# 🔍 Pattern Matching Audit: prismatic_agents

## Scan Summary
- Files scanned: 156
- Patterns found: 1,234
- Violations: 5
- Critical: 3 (arity mismatches)
- Warning: 2 (unreachable clauses)

## Critical Violations

### 1. LLM Client Arity Mismatch ⚠️
**File**: apps/prismatic_agents/lib/reasoning_agent.ex:123
**Issue**: 2-tuple pattern, but LLMClient.run returns 3-tuple
**Risk**: FunctionClauseError at runtime

**Current Code**:
```elixir
case LLMClient.run(provider, prompt) do
  {:ok, content} -> {:ok, content}  # ← WRONG: 2-tuple
  {:error, reason} -> {:error, reason}
end
```

**Fix**:
```elixir
case LLMClient.run(provider, prompt) do
  {:ok, response, _usage} -> {:ok, response}  # ← CORRECT: 3-tuple
  {:error, reason} -> {:error, reason}
end
```

✅ **Fixed automatically**

### 2. Documentation Drift 📄
**File**: apps/prismatic_agents/lib/llm_client.ex:89
**Issue**: Comment says 3-tuple, code matches 2-tuple

**Comment**:
```elixir
# TODO: Current LLM client returns {:ok, content, usage}  # 3-tuple!
```

**Code**:
```elixir
{:ok, content} -> {:ok, content}  # 2-tuple pattern!
```

**Analysis**: Comment is correct, code is wrong!
✅ **Fixed: Updated pattern to match 3-tuple**

## Fix Summary
- Arity mismatches fixed: 3
- Unreachable clauses reordered: 2
- Documentation synced: 2
- Tests added: 5

## Verification
✅ All tests passing
✅ Zero FunctionClauseError risks
✅ Documentation consistent
✅ Quality gates passing
```

### Example 2: Specific File
```bash
/verify-patterns apps/prismatic_agents/lib/llm_client.ex
```

Focuses audit on single file.

### Example 3: Platform-Wide
```bash
/verify-patterns all
```

Comprehensive audit of entire codebase.

## Common Violations Detected

### Violation 1: 2-Tuple vs 3-Tuple Mismatch
Most common - LLM client calls with wrong arity.

### Violation 2: Unreachable Clauses
General patterns before specific ones.

### Violation 3: Missing Error Handling
Success cases handled, errors ignored.

### Violation 4: Documentation Drift
@doc examples don't match implementation.

## Quality Gates

All pattern fixes MUST:
- Match actual function return arity
- Have all clauses reachable
- Include error handling
- Match documentation
- Be tested thoroughly

## Related Commands

- `/verify-patterns` → `/debug-types` (fix type issues first)
- `/verify-patterns` → `/test` (add pattern tests)
- `/verify-patterns` → `/doc` (update documentation)

## Integration with LLM Client Pattern Specialist

This command automatically uses the `llm-client-pattern-specialist` for LLM-specific pattern validation, ensuring 3-tuple return compliance.

## Performance

- Scan: ~1s per 100 files
- Analysis: ~2s per 1000 patterns
- Fix: ~1s per violation
- Total: ~30s for typical app

---

**Command Status**: ✅ Validation Phase
**Version**: 1.0.0
**Created**: 2025-11-24
**Source**: Operation Type Inference Fix learnings (Bravo Squad)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
