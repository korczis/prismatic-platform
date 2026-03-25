---
name: fix
description: Smart debugging with multi-agent root cause analysis, solution generation, and implementation guidance
argument-hint: [ERROR or ISSUE]
allowed-tools: Agent, Task, Read, Grep, Glob, Bash, Edit, Write
version: 1.0.0
category: developer-experience
classification: DEBUGGING & TROUBLESHOOTING
operational-authority: Multi-Agent Root Cause Analysis + Solution Implementation
mission-type: Intelligent Error Resolution with Multiple Solution Paths
auto-routing: INTELLIGENT EXPERT DISCOVERY
output: ROOT CAUSE ANALYSIS + SOLUTION OPTIONS + IMPLEMENTATION GUIDE
requires-user-input: true
interactive: true
estimated-duration: 2-10 minutes
success-metrics: Error resolved, root cause identified, prevention strategy documented
quality-gates: Root cause validation, solution verification, regression test creation
---

## Core Workflow

When `/fix` is invoked with "$ARGS" (an error message, bug description, or stack trace):

### Step 1: Parse the Error
- Extract the error type, message, file path, and line number from $ARGS
- If $ARGS contains a stack trace, identify the top frame (the actual error location)

### Step 2: Read the Source
- Read the file at the error location
- Read surrounding context (±20 lines)
- If it's a FunctionClauseError, read the function head patterns

### Step 3: Diagnose Root Cause
- Identify why the error occurs (wrong type, missing pattern, nil access, etc.)
- Check if it's a symptom of a deeper issue (wrong data flowing from upstream)
- Use Grep to find similar patterns that might also be affected

### Step 4: Fix
- Apply the minimal fix that addresses the root cause
- Ensure the fix handles edge cases (nil, empty list, wrong type)
- Follow project conventions (Map.get for plain maps in HEEx, String.to_existing_atom not String.to_atom)

### Step 5: Verify
- Run `mix compile --warnings-as-errors` to verify clean compilation
- Run targeted tests: `mix test <relevant_test_file>`
- If this is a bug fix, verify a regression test exists or create one

### Step 6: Report
Output: Root cause, fix applied, files changed, test results.

---

### Example 2: LiveView Error
```bash
/fix "LiveView mount error: ** (FunctionClauseError) no function clause matching in PrismaticWeb.DashboardLive.mount/3"
```

**Agent Discovery**:
- `phoenix_liveview_specialist` (LiveView debugging lead)
- `elixir_core_specialist` (pattern matching analysis)
- `web_interface_supreme` (UI architecture context)
- `qa_review_specialist` (code review for similar issues)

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
```elixir
def mount(_params, _session, socket) do
  # Handle any params structure
end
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

**Agent Discovery**:
- `elixir_core_specialist` (code quality lead)
- `qa_review_specialist` (best practices)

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

| Error Type | Discovered Agents | Rationale |
|------------|------------------|-----------|
| "timeout on large queries" | backend-performance-engineer, storage-core-architect, database-core-specialist | Performance + storage + DB optimization |
| "LiveView mount error" | phoenix-liveview-specialist, elixir-core-specialist, web-interface-supreme | LiveView + pattern matching + UI context |
| "memory leak in GenServer" | elixir-core-specialist, backend-performance-engineer | OTP + performance profiling |
| "OSINT API rate limit" | intel-osint-specialist, backend-performance-engineer, elixir-core-specialist | OSINT + backpressure + async patterns |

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

- **Error Analysis**: <1s (parse + domain identification)
- **Agent Discovery**: <500ms (expert matching)
- **Root Cause Analysis**: 1-5s (code analysis + hypothesis generation)
- **Solution Generation**: 2-5s (multiple solutions with ranking)
- **Total (Analysis Only)**: 4-12s
- **Implementation**: Varies by solution (5 min to 2 weeks)

---

## Related Commands

- `/fix` → `/test` (add comprehensive tests after fix)
- `/fix` → `/refactor` (refactor if fix reveals design issues)
- `/fix` → `/doc` (document the fix and prevention)
- `/fix` → `/perf-profile` (profile performance after performance fix)

---

## Configuration

**Customize via flags**:
```bash
/fix "error message" --depth=deep --solutions=5 --implement=auto
```

**Flags**:
- `--depth=[quick|medium|deep]` - Analysis depth
- `--solutions=N` - Number of solution options to generate
- `--implement=auto` - Automatically implement recommended solution
- `--no-tests` - Skip regression test creation (not recommended)

---

## Tips for Best Results

1. **Include Full Error**: Copy complete error message with stack trace
2. **Add Context**: Mention what you were doing when error occurred
3. **Logs**: Include relevant log snippets if available
4. **Reproducibility**: Describe steps to reproduce
5. **Environment**: Mention if issue is environment-specific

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

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
