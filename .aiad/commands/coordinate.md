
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

**MANDATORY FIRST ACTION** (binding for `/coordinate`):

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


# /coordinate - Command Specification

**Command**: `/coordinate` **Agent**: `multi-agent-coordinator` **Category**: coordination
**Priority**: P0

## Description

Orchestrate complex multi-agent operations with sequential and parallel execution for problems
requiring specialist collaboration

## Command Specification

`command-spec yaml command-spec: id: "coordinate" name: "/coordinate" version: "1.0.0" agent: "multi-agent-coordinator" invocation: prefix: "/" argument_hint: "[problem-description]" model: "claude-opus-4.5" tools: [Read, Grep, Glob, Bash, Edit, Write] parameters: - name: "problem" position: 1 required: true type: "string" description: "Problem description requiring multi-agent coordination" metadata: category: "coordination" priority: "P0" source: "Operation Type Inference Fix success pattern" aiad_version: "1.0.0" created_at: "2025-11-24"`

## Agent Association

This command invokes the **multi-agent-coordinator** agent, which provides: - Sequential agent
deployment - Parallel verification orchestration - Inter-agent communication via MCP - Specialist
squad coordination - Comprehensive result aggregation

## Parameters

- **$1** (problem): Problem description (required)

## Coordination Patterns

### Pattern 1: Sequential + Parallel (Recommended) Used for complex problems with dependencies: -
**Alpha Squad** → Initial implementation (sequential) - **Bravo Squad** → Verification and discovery
(sequential after Alpha) - **Audit Team** → Platform-wide validation (parallel)

### Pattern 2: Pure Parallel Used for independent verification tasks: - Multiple audit teams scan
different areas simultaneously

### Pattern 3: Pure Sequential Used for strictly dependent operations: - Each step builds on
previous results

## Workflow


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
USER INPUT: /coordinate "Fix type inference + pattern matching bugs"
    ↓
PHASE 1: PROBLEM ANALYSIS
    ├── Parse problem description
    ├── Assess complexity (simple/medium/complex)
    ├── Identify required specialist domains
    └── Determine coordination pattern
    ↓
PHASE 2: AGENT SELECTION
    ├── Alpha Squad: Primary specialists (P0)
    ├── Bravo Squad: Verification specialists (P1)
    ├── Audit Team: Platform validators (P2)
    └── Present team to user for approval
    ↓
PHASE 3: EXECUTION PLAN
    ├── Sequential: Alpha → Bravo (dependent)
    ├── Parallel: Audit (independent)
    ├── Handoff points defined
    └── Success criteria established
    ↓
PHASE 4: EXECUTE COORDINATION
    ├── Launch Alpha Squad
    ├── Monitor progress via MCP blackboard
    ├── Handoff to Bravo Squad
    ├── Launch Audit Team (parallel)
    └── Track all operations
    ↓
PHASE 5: AGGREGATE RESULTS
    ├── Collect outputs from all agents
    ├── Verify no conflicts
    ├── Check for regressions
    ├── Validate success criteria
    └── Generate unified report
    ↓
PHASE 6: COMPREHENSIVE REPORT
    ├── Problem summary
    ├── Agent contributions
    ├── Fixes implemented
    ├── Verification results
    └── Operation success metrics
```

## Usage Examples

### Example 1: Type System Bug (from real operation)

```bash
/coordinate "Fix type inference causing Dialyzer warnings + pattern matching causing FunctionClauseError"
```

**Output**:

```markdown
# 🎯 Multi-Agent Coordination: Type System Bug Fix

## Problem Analysis
- **Complexity**: HIGH (type system + runtime issues)
- **Domains**: Type inference, Pattern matching, Platform validation
- **Pattern**: Sequential + Parallel

## Agent Team Selected

### Alpha Squad (P0) - Type System Specialists
- **type-inference-debugger**: Fix Dialyzer typespec conflicts
- **Status**: Ready

### Bravo Squad (P1) - Verification & Discovery
- **pattern-matching-auditor**: Verify patterns, discover additional bugs
- **Status**: Waiting for Alpha handoff

### Audit Team (P2) - Platform Validation
- **systematic-verifier**: Platform-wide regression check
- **Status**: Parallel execution after Bravo

## Execution Plan
```

Alpha Squad (Fix typespecs) ↓ HANDOFF Bravo Squad (Verify patterns, discover more bugs) ↓ PARALLEL
Audit Team (Platform-wide validation)

```

## Proceed? [Y/n]

---

# 🚀 Executing Coordination...

## Alpha Squad: Type Inference Fix
✅ Analyzed Dialyzer warnings
✅ Found 4 conflicting typespecs
✅ Removed vague term() :: term() declarations
✅ Verified Dialyzer now passes
**Duration**: 8 minutes

## Bravo Squad: Pattern Matching Audit
✅ Scanned all LLM client calls
✅ Found 3 arity mismatches (2-tuple vs 3-tuple)
✅ Fixed pattern matching to use 3-tuple
✅ Added regression tests
**Duration**: 12 minutes

## Audit Team: Platform Validation
✅ Compiled all 24 apps (zero warnings)
✅ Ran complete test suite (100% passing)
✅ Quality gates passing
✅ Zero regressions detected
**Duration**: 15 minutes (parallel)

## Operation Summary
- **Total Duration**: 20 minutes (with parallelization)
- **Agents Used**: 3 specialists
- **Issues Fixed**: 7 total (4 typespec + 3 pattern)
- **Tests Added**: 5 regression tests
- **Regressions**: 0
- **Success Rate**: 100%

## Deliverables
- Alpha Squad Report: .claude/session-context/alpha-squad-fix.md
- Bravo Squad Report: .claude/session-context/bravo-squad-audit.md
- Audit Team Report: .claude/session-context/audit-team-validation.md
- Unified Report: .claude/reports/multi-agent-operation-complete.md

✅ **OPERATION COMPLETE - 100% SUCCESS**
```

### Example 2: Performance Investigation

```bash
/coordinate "Investigate and fix ETS adapter timeout on large queries"
```

**Agent Team**: - Alpha: performance-specialist - Bravo: database-specialist - Audit:
systematic-verifier

### Example 3: Security Audit

```bash
/coordinate "Comprehensive security audit for production deployment"
```

**Agent Team**: - Alpha: security-audit-specialist - Bravo: vulnerability-scanning-specialist -
Audit: systematic-verifier

## MCP Blackboard Integration

```elixir
# Agents communicate via MCP blackboard
# Alpha Squad writes status
PrismaticMcp.Blackboard.write("alpha_status", "typespec_fixes_complete")

# Bravo Squad reads and proceeds
case PrismaticMcp.Blackboard.read("alpha_status") do
  "typespec_fixes_complete" -> start_pattern_audit()
end
```

## Quality Gates

All coordinated operations MUST: - All agents complete successfully - Sequential dependencies
respected - Parallel operations synchronized - Zero regressions introduced - Comprehensive
documentation

## Success Metrics

- **Agent Efficiency**: Parallel execution saves time - **Problem Coverage**: Multiple perspectives
catch more - **Quality**: Independent verification ensures correctness - **Documentation**: Complete
audit trail

## Related Commands

- `/coordinate` → generates multiple specialist reports - Works with `/debug-types`,
`/verify-patterns`, `/verify-impact`

## Performance

- **Analysis**: 1-2 minutes - **Agent Selection**: <1 minute - **Execution**: Varies by problem
(10-60 minutes) - **Parallelization Benefit**: 30-50% time savings

---

**Command Status**: ✅ Validation Phase **Version**: 1.0.0 **Created**: 2025-11-24 **Source**:
Operation Type Inference Fix success pattern

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
