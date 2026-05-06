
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

**MANDATORY FIRST ACTION** (binding for `/fix`):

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


# /fix - Command Specification

**Command**: `/fix` **Agent**: `fix-specialist` **Category**: intelligence **Priority**: normal

## Description

Smart debugging with multi-agent root cause analysis, solution generation, and implementation
guidance

## Command Specification

`command-spec yaml command-spec: id: "fix" name: "/fix" version: "1.0.0" agent: "fix-specialist" invocation: prefix: "/" argument_hint: "[ERROR or ISSUE]" model: "claude-opus-4.5" tools: [Task, Read, Grep, Glob, Bash, Edit, Write] parameters: - name: "arg1" position: 1 required: true type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/fix.md" migrated_at: "2025-11-13T20:33:00.791923Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **fix-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required)

## Usage Examples

```bash
/fix "ETS adapter timeout on large queries with 10K+ records"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🔧 /fix - Smart Debugging Command

| Attribute | Value | |-----------|-------| | **Classification** | DEBUGGING & TROUBLESHOOTING | |
**Operational Authority** | Multi-Agent Root Cause Analysis | | **Mission Type** | Intelligent Error
Resolution | | **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** | ROOT CAUSE +
SOLUTIONS + IMPLEMENTATION |

Reduces debugging time dramatically with AI-powered root cause analysis and multi-agent solution
generation.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Error/Issue** | $1 (error message, bug description,
or issue to resolve) | | **Agent Discovery** | AUTOMATIC (debugging + domain experts) | | **Analysis
Depth** | COMPREHENSIVE (root cause + contributing factors) | | **Solution Options** | MULTIPLE
(ranked by effort/impact/risk) |

## Command Workflow

```
USER INPUT: /fix "ETS adapter timeout on large queries"
    ↓
PHASE 1: ERROR ANALYSIS & EXPERT DISCOVERY
    ├── Parse error message/issue description
    ├── Identify error domain (storage, web, database, etc.)
    ├── Extract error context (stack trace, logs, symptoms)
    ├── Discover debugging experts automatically
    ├── Select domain specialists
    └── Present expert team to user
    ↓
PHASE 2: ROOT CAUSE INVESTIGATION
    ├── Multi-agent code analysis
    ├── Pattern recognition (similar bugs)
    ├── Dependency analysis
    ├── State inspection
    ├── Hypothesis generation
    └── Root cause identification
    ↓
PHASE 3: SOLUTION GENERATION
    ├── Generate 2-3 solution approaches
    ├── Rank by effort/impact/risk
    ├── Identify pros/cons for each
    ├── Estimate implementation time
    └── Present solutions to user
    ↓
PHASE 4: INTERACTIVE SELECTION
    ├── Display solution options
    ├── Present next-step options:
    │   ├── [1] Implement Solution 1
    │   ├── [2] Implement Solution 2
    │   ├── [3] Implement Solution 3
    │   ├── [M] More analysis needed
    │   └── [E] Exit - save analysis
    └── Await user decision
    ↓
PHASE 5: IMPLEMENTATION
    ├── Implement selected solution
    ├── Create regression tests
    ├── Validate fix resolves issue
    ├── Document root cause
    └── Add prevention strategies
    ↓
PHASE 6: VERIFICATION & PREVENTION
    ├── Run test suite
    ├── Verify error resolved
    ├── Document lessons learned
    ├── Create prevention checklist
    └── Deliverable: Complete fix package
```

## Agent Discovery Algorithm

**Debugging Team Selection** based on error analysis:

1. **Error Domain Matching** (40%): - "timeout" → backend-performance-engineer,
database-core-specialist - "LiveView mount" → phoenix-liveview-specialist, web-interface-supreme -
"compilation" → elixir-core-specialist, qa-review-specialist - "memory leak" →
backend-performance-engineer, elixir-core-specialist

2. **Technology Matching** (35%): - "ETS" → storage-core-architect, elixir-core-specialist - "Ecto
query" → database-core-specialist, backend-performance-engineer - "JavaScript" →
frontend-dashboard-specialist, ui-flowbite-specialist

3. **Debugging Expertise** (25%): - Always include: elixir-core-specialist (general debugging) -
Performance issues: backend-performance-engineer - Code quality: qa-review-specialist -
Architecture: relevant architecture coordinator

## Usage Examples

### Example 1: Performance Issue

```bash
/fix "ETS adapter timeout on large queries with 10K+ records"
```

**Agent Discovery**: - `backend_performance_engineer` (performance debugging lead) -
`storage_core_architect` (ETS adapter design) - `elixir_core_specialist` (Elixir optimization) -
`database_core_specialist` (query optimization patterns)

**Output**:

```markdown
# 🔧 Fix Analysis: ETS Adapter Timeout

## 🎯 Root Cause Analysis (backend-performance-engineer)
The ETS adapter uses `:ets.match` which is O(n) for large tables...

[Performance analysis with profiling data]

## 💡 Solution Options

### Solution 1: Implement Pagination (Recommended)
**Effort**: Low | **Impact**: High | **Risk**: Low
- Add `:limit` and `:offset` support to ETS adapter
- Prevents loading all records at once
- Maintains backward compatibility

**Pros**:
- Quick implementation (2-3 hours)
- Solves immediate issue
- Low risk

**Cons**:
- Requires API changes in callers
- Not a complete performance solution

### Solution 2: Add ETS Indexing
**Effort**: Medium | **Impact**: Very High | **Risk**: Medium
- Create secondary ETS tables for common queries
- Use ordered sets for sorted access
- Implement composite key patterns

**Pros**:
- Dramatic performance improvement
- No API changes needed
- Scales to millions of records

**Cons**:
- More complex implementation (1-2 days)
- Increased memory usage
- Requires careful testing

### Solution 3: Migrate to Ecto Adapter
**Effort**: High | **Impact**: Very High | **Risk**: High
- Move large datasets to Ecto/PostgreSQL
- Use ETS only for small caches
- Leverage database indexing

**Pros**:
- Best long-term solution
- PostgreSQL query optimization
- ACID guarantees

**Cons**:
- Significant refactoring
- Data migration required
- 1-2 week timeline

## 🔄 Your Choice:
[1] Implement Solution 1
[2] Implement Solution 2
[3] Implement Solution 3
[M] More analysis needed
[E] Exit - save analysis
```

---

### Example 2: LiveView Error

```bash
/fix "LiveView mount error: ** (FunctionClauseError) no function clause matching in PrismaticWeb.DashboardLive.mount/3"
```

**Agent Discovery**: - `phoenix_liveview_specialist` (LiveView debugging lead) -
`elixir_core_specialist` (pattern matching analysis) - `web_interface_supreme` (UI architecture
context) - `qa_review_specialist` (code review for similar issues)

**Output**:

```markdown
# 🔧 Fix Analysis: LiveView Mount Error

## 🎯 Root Cause (phoenix-liveview-specialist)
Function clause mismatch in mount/3 - expected 3-tuple params but receiving different structure...

[Stack trace analysis with highlighted issue]

## 💡 Solution Options

### Solution 1: Fix Pattern Matching (Recommended)
**Effort**: Very Low | **Impact**: High | **Risk**: Very Low
- Update mount/3 pattern to handle all param structures
- Add guard clause for validation

**Implementation**:
```

def mount(_params, _session, socket) do # Handle any params structure end

```

**Pros**: Immediate fix, 5 minutes
**Cons**: Doesn't validate params

### Solution 2: Add Input Validation
**Effort**: Low | **Impact**: High | **Risk**: Low
- Implement changeset validation
- Type-safe param handling

## 🔄 Your Choice: [1/2/M/E]
```

---

### Example 3: Compilation Warning

```bash
/fix "Compilation warning: variable 'result' is unused"
```

**Agent Discovery**: - `elixir_core_specialist` (code quality lead) - `qa_review_specialist` (best
practices)

**Output**:

```markdown
# 🔧 Fix Analysis: Unused Variable

## 🎯 Root Cause (elixir-core-specialist)
Variable 'result' assigned but never used, indicates possible logic error...

## 💡 Solutions

### Solution 1: Prefix with Underscore
`result` → `_result` (suppresses warning)

### Solution 2: Remove Assignment
If truly unused, remove the assignment entirely

### Solution 3: Use the Result
Check if the variable should be used somewhere

## 🔄 Quick Fix: [1/2/3]
```

---

## Fix Deliverable Format

### Complete Fix Package

```
fix-deliverable-[issue-name]-[timestamp]/
├── analysis/
│   ├── root-cause-analysis.md
│   ├── error-context.txt
│   ├── stack-trace.txt
│   └── contributing-factors.md
├── solutions/
│   ├── solution-1-detailed.md
│   ├── solution-2-detailed.md
│   └── solution-3-detailed.md
├── implementation/
│   ├── code-changes/
│   │   ├── file1.ex
│   │   └── file2.ex
│   ├── tests/
│   │   ├── regression-test.exs
│   │   └── unit-tests.exs
│   └── IMPLEMENTATION-GUIDE.md
├── verification/
│   ├── test-results.txt
│   ├── verification-checklist.md
│   └── before-after-comparison.md
├── prevention/
│   ├── lessons-learned.md
│   ├── prevention-checklist.md
│   └── monitoring-recommendations.md
└── FIX-SUMMARY.md
```

### Fix Summary Report

```markdown
# 🔧 Fix Summary: [Issue Name]

## Issue Description
[Original error/issue description]

## Root Cause
[Identified root cause with explanation]

## Solution Implemented
**Approach**: [Selected solution number]
**Implementation Time**: [Actual time taken]

### Code Changes
- `[file1]` - [Changes made]
- `[file2]` - [Changes made]

### Tests Added
- Regression test: [description]
- Unit tests: [count] tests added

## Verification
✅ Error no longer occurs
✅ All tests passing (including new regression test)
✅ No new warnings introduced
✅ Performance impact: [measurement]

## Prevention Strategies
1. [Strategy 1]
2. [Strategy 2]
3. [Strategy 3]

## Lessons Learned
- [Lesson 1]
- [Lesson 2]

## Monitoring Recommendations
- [Monitoring suggestion 1]
- [Monitoring suggestion 2]
```

---

## Interactive Workflow

### Solution Selection

```typescript
interface FixWorkflow {
  async handleUserChoice(choice: string): Promise<void> {
    switch (choice) {
      case '1':
      case '2':
      case '3':
        return await implementSolution(parseInt(choice));
      case 'M':
        return await deeperAnalysis();
      case 'E':
        return await saveAnalysisAndExit();
    }
  }

  async implementSolution(solutionNumber: number): Promise<void> {
    const solution = solutions[solutionNumber - 1];

    // Implement code changes
    await applyCodeChanges(solution.changes);

    // Create regression test
    await createRegressionTest(solution);

    // Run tests
    const testResults = await runTests();

    // Verify fix
    const verified = await verifyFix();

    // Generate documentation
    await generateFixDocumentation(solution, testResults, verified);
  }
}
```

---

## Agent Selection Examples

| Error Type | Discovered Agents | Rationale | |------------|------------------|-----------| |
"timeout on large queries" | backend-performance-engineer, storage-core-architect,
database-core-specialist | Performance + storage + DB optimization | | "LiveView mount error" |
phoenix-liveview-specialist, elixir-core-specialist, web-interface-supreme | LiveView + pattern
matching + UI context | | "memory leak in GenServer" | elixir-core-specialist,
backend-performance-engineer | OTP + performance profiling | | "OSINT API rate limit" |
intel-osint-specialist, backend-performance-engineer, elixir-core-specialist | OSINT + backpressure
+ async patterns |

---

## Quality Gates

Every fix must pass:

```
GATE 1: ROOT CAUSE VALIDATION
├── Root cause clearly identified
├── Contributing factors documented
├── Evidence collected (logs, traces, profiling)
└── PASS/FAIL

GATE 2: SOLUTION VERIFICATION
├── Solution addresses root cause
├── No new issues introduced
├── Regression test created
└── PASS/FAIL

GATE 3: TEST SUITE
├── New regression test passes
├── All existing tests still pass
├── No new warnings
└── PASS/FAIL

GATE 4: DOCUMENTATION
├── Root cause documented
├── Fix documented
├── Prevention strategies recorded
└── PASS/FAIL
```

---

## Performance

- **Error Analysis**: <1s (parse + domain identification) - **Agent Discovery**: <500ms (expert
matching) - **Root Cause Analysis**: 1-5s (code analysis + hypothesis generation) - **Solution
Generation**: 2-5s (multiple solutions with ranking) - **Total (Analysis Only)**: 4-12s -
**Implementation**: Varies by solution (5 min to 2 weeks)

---

## Related Commands

- `/fix` → `/test` (add comprehensive tests after fix) - `/fix` → `/refactor` (refactor if fix
reveals design issues) - `/fix` → `/doc` (document the fix and prevention) - `/fix` →
`/perf-profile` (profile performance after performance fix)

---

## Configuration

**Customize via flags**:

```bash
/fix "error message" --depth=deep --solutions=5 --implement=auto
```

**Flags**: - `--depth=[quick|medium|deep]` - Analysis depth - `--solutions=N` - Number of solution
options to generate - `--implement=auto` - Automatically implement recommended solution -
`--no-tests` - Skip regression test creation (not recommended)

---

## Tips for Best Results

1. **Include Full Error**: Copy complete error message with stack trace 2. **Add Context**: Mention
what you were doing when error occurred 3. **Logs**: Include relevant log snippets if available 4.
**Reproducibility**: Describe steps to reproduce 5. **Environment**: Mention if issue is
environment-specific

**Good Examples**:

```bash
/fix "** (RuntimeError) ETS adapter timeout after 5000ms when querying 10K records. Stack trace: ..."
/fix "LiveView dashboard fails to mount when navigating from /home to /dashboard. Console shows FunctionClauseError..."
```

**Poor Examples**:

```bash
/fix "it's broken"
/fix "error"
```

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/fix.md - **Migrated**:
2025-11-13T20:33:00.793345Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
