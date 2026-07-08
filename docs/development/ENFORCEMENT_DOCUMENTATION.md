# Static Analysis Enforcement Documentation

**Version**: 1.0
**Last Updated**: 2025-10-19
**Maintainer**: Static Gatekeeper Agent

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Enforcement Mechanisms](#enforcement-mechanisms)
3. [Violation Reference](#violation-reference)
4. [Remediation Guide](#remediation-guide)
5. [Whitelist Management](#whitelist-management)
6. [Troubleshooting](#troubleshooting)
7. [CI/CD Integration](#cicd-integration)
8. [Best Practices](#best-practices)

---

## Quick Start

### For Developers

**Setup (one-time)**:
```bash
# Install pre-commit hook
cp .githooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

# Verify installation
git commit --allow-empty -m "Test pre-commit hook"
# Should see: 🏹 ARCHER SUPREME PRE-COMMIT ENFORCEMENT
```

**Daily Workflow**:
```bash
# Make changes
vim lib/my_module.ex

# Check before committing (optional)
mix hygiene.scan

# Commit (pre-commit hook runs automatically)
git add lib/my_module.ex
git commit -m "Add feature"

# If violations found:
# 1. Review error messages
# 2. Fix violations
# 3. Retry commit
```

### For CI/CD

**GitHub Actions** (`.github/workflows/quality-gates.yml`):
```yaml
- name: Run Quality Gates
  run: |
    mix hygiene.scan --strict
```

**GitLab CI** (`.gitlab-ci.yml`):
```yaml
quality-gates:
  script:
    - mix hygiene.scan --strict
  allow_failure: false
```

---

## Enforcement Mechanisms

### 1. Pre-Commit Hook

**Location**: `.githooks/pre-commit`
**Trigger**: Every `git commit`
**Scope**: All Elixir files in commit
**Blocking**: Yes (cannot commit with violations)

**Enforces**:
- ✅ Code formatting (`mix format --check-formatted`)
- ✅ Zero warnings (dev, test environments)
- ✅ Credo strict mode
- ✅ Memory safety (String.to_atom)
- ✅ Timing patterns (Process.sleep)
- ✅ Guard functions (Decimal.*)
- ✅ TODO format
- ⚠️ TODO count (warning only)
- ✅ Test suite passing

**Bypass** (use sparingly):
```bash
# Emergency bypass (requires explanation)
git commit --no-verify -m "EMERGENCY: Production hotfix"
# ⚠️ WARNING: CI will still enforce - this is temporary only
```

### 2. Mix Task

**Command**: `mix hygiene.scan`
**Trigger**: Manual or CI
**Scope**: Entire codebase
**Blocking**: Only with `--strict` flag

**Usage**:
```bash
# Non-blocking scan
mix hygiene.scan

# Blocking scan (exits 1 on violations)
mix hygiene.scan --strict

# Generate baseline report
mix hygiene.scan --baseline

# JSON output for tooling
mix hygiene.scan --format json

# Combined: baseline + strict
mix hygiene.scan --baseline --strict
```

### 3. CI/CD Pipeline

**Workflow**: `.github/workflows/quality-gates.yml`
**Trigger**: Every push, every PR
**Scope**: Entire codebase
**Blocking**: Yes (required to pass for merge)

**Pipeline Steps**:
1. Format check
2. Compilation (dev, test, prod) - zero warnings
3. Credo strict mode
4. Static analysis (memory safety, timing, guards, TODOs)
5. Hygiene scan (comprehensive)
6. Test suite
7. Server start verification

**Artifacts Generated**:
- `static-analysis-report.md`
- `HygieneBaseline.json`

---

## Violation Reference

### Memory Safety: String.to_atom

**Severity**: 🔴 Critical (Error)
**Impact**: Memory exhaustion → application crash
**Penalty**: 10 points

#### Problem

```elixir
# ❌ FORBIDDEN: Unbounded atom creation
def process_event(event_name) when is_binary(event_name) do
  String.to_atom(event_name)  # User can create unlimited atoms
end
```

**Why Forbidden**:
- Atoms are NOT garbage collected
- Each unique atom consumes memory permanently
- Malicious input: `"event_1"`, `"event_2"`, ... `"event_999999"` → OOM
- Production outage risk

#### Solution

**Option 1: Whitelist with Existing Atoms**
```elixir
# ✅ CORRECT: Use String.to_existing_atom/1
@valid_events ~w(user_created user_updated user_deleted)a

def process_event(event_name) when is_binary(event_name) do
  try do
    atom = String.to_existing_atom(event_name)
    if atom in @valid_events do
      {:ok, atom}
    else
      {:error, :invalid_event}
    end
  rescue
    ArgumentError -> {:error, :invalid_event}
  end
end
```

**Option 2: Keep as String**
```elixir
# ✅ CORRECT: Don't convert to atom at all
def process_event(event_name) when is_binary(event_name) do
  case event_name do
    "user_created" -> handle_user_created()
    "user_updated" -> handle_user_updated()
    "user_deleted" -> handle_user_deleted()
    _ -> {:error, :invalid_event}
  end
end
```

**Option 3: Whitelist Exception** (only if legitimately safe):
```elixir
# config/hygiene_whitelist.exs
%{
  string_to_atom: [
    "lib/mix/tasks/my_cli_task.ex"  # CLI args from trusted source
  ]
}
```

#### Detection

**Pre-commit Hook**:
```bash
grep -rn "String\.to_atom(" lib/ apps/*/lib/ | grep -v "^test/"
```

**Mix Task**:
```bash
mix hygiene.scan
# Output:
# ❌ STRING_TO_ATOM: String.to_atom creates unbounded atoms (memory leak vulnerability)
#    Count: 1
#    lib/my_module.ex:42
#      String.to_atom(user_input)
```

---

### Timing Patterns: Process.sleep

**Severity**: 🔴 Critical (Error)
**Impact**: Process blocking → throughput degradation
**Penalty**: 5 points

#### Problem

```elixir
# ❌ FORBIDDEN: Blocks calling process
def retry_request(url, attempt \\ 1) do
  case HTTP.get(url) do
    {:ok, response} -> response
    {:error, _reason} when attempt < 3 ->
      Process.sleep(1000)  # Blocks process for 1 second
      retry_request(url, attempt + 1)
    {:error, reason} -> {:error, reason}
  end
end
```

**Why Forbidden**:
- Blocks the calling process (no work done during sleep)
- In GenServer: blocks all other requests
- In Phoenix controller: holds connection open
- Under load: exhausts process pool → cascading failures

#### Solution

**Option 1: Process.send_after/3 (Async)**
```elixir
# ✅ CORRECT: Non-blocking delay
def retry_request(url, attempt \\ 1) do
  case HTTP.get(url) do
    {:ok, response} ->
      {:ok, response}
    {:error, _reason} when attempt < 3 ->
      backoff = :math.pow(2, attempt) * 100 |> round()
      Process.send_after(self(), {:retry, url, attempt + 1}, backoff)
      {:ok, :retrying}
    {:error, reason} ->
      {:error, reason}
  end
end

def handle_info({:retry, url, attempt}, state) do
  retry_request(url, attempt)
  {:noreply, state}
end
```

**Option 2: Task with Timeout**
```elixir
# ✅ CORRECT: Use Task.async with timeout
def retry_request_sync(url) do
  task = Task.async(fn ->
    Enum.reduce_while(1..3, nil, fn attempt, _acc ->
      case HTTP.get(url) do
        {:ok, response} -> {:halt, {:ok, response}}
        {:error, _} when attempt < 3 ->
          :timer.sleep(:math.pow(2, attempt) * 100 |> round())
          {:cont, nil}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end)

  Task.await(task, 30_000)
end
```

**Option 3: Support.Scheduler Module** (recommended infrastructure)
```elixir
# ✅ CORRECT: Use shared scheduler
defmodule Support.Scheduler do
  use GenServer

  def schedule_retry(module, function, args, delay_ms) do
    GenServer.cast(__MODULE__, {:schedule, module, function, args, delay_ms})
  end

  def handle_cast({:schedule, m, f, a, delay}, state) do
    Process.send_after(self(), {:execute, m, f, a}, delay)
    {:noreply, state}
  end

  def handle_info({:execute, m, f, a}, state) do
    apply(m, f, a)
    {:noreply, state}
  end
end
```

**Option 4: Whitelist for Tests**
```elixir
# ✅ CORRECT: Only in test files
# test/my_module_test.exs
test "async operation completes" do
  start_async_operation()
  Process.sleep(100)  # Allowed in tests
  assert_operation_completed()
end
```

#### Detection

**Pre-commit Hook**:
```bash
grep -rn "Process\.sleep\|:timer\.sleep" lib/ apps/*/lib/
```

**Mix Task**:
```bash
mix hygiene.scan
# Output:
# ❌ PROCESS_SLEEP: Process.sleep/:timer.sleep blocks processes (kills throughput)
#    Count: 1
#    lib/my_module.ex:42
#      Process.sleep(1000)
```

---

### Guard Functions: Decimal.* in Guards

**Severity**: 🔴 Critical (Error)
**Impact**: Compilation failure
**Penalty**: 8 points

#### Problem

```elixir
# ❌ FORBIDDEN: Function calls not allowed in guards
def process_payment(amount) when Decimal.positive?(amount) do
  # This will NOT compile
  {:ok, amount}
end
```

**Why Forbidden**:
- Elixir guards only allow **BIFs** (Built-In Functions)
- `Decimal.*` are NOT BIFs → compilation error
- Guard clause optimization requires pure, side-effect-free functions

**Allowed in Guards**:
- `is_atom/1`, `is_binary/1`, `is_integer/1`, etc.
- `elem/2`, `hd/1`, `tl/1`, `length/1`
- Arithmetic: `+`, `-`, `*`, `/`
- Comparison: `==`, `!=`, `<`, `>`, `<=`, `>=`
- Boolean: `and`, `or`, `not`

#### Solution

**Option 1: Move Logic to Function Body**
```elixir
# ✅ CORRECT: Check in function body
def process_payment(amount) do
  if Decimal.positive?(amount) do
    {:ok, amount}
  else
    {:error, :invalid_amount}
  end
end
```

**Option 2: Pattern Match on Struct**
```elixir
# ✅ CORRECT: Pattern match sign field
def process_payment(%Decimal{sign: 1} = amount) do
  {:ok, amount}
end

def process_payment(%Decimal{sign: -1}) do
  {:error, :negative_amount}
end

def process_payment(%Decimal{sign: 0}) do
  {:error, :zero_amount}
end
```

**Option 3: Create Helper with Guard-Safe Logic**
```elixir
# ✅ CORRECT: Extract to separate function
def process_payment(amount) when is_struct(amount, Decimal) do
  if valid_amount?(amount) do
    {:ok, amount}
  else
    {:error, :invalid_amount}
  end
end

defp valid_amount?(%Decimal{sign: sign}) when sign == 1, do: true
defp valid_amount?(_), do: false
```

#### Detection

**Pre-commit Hook**:
```bash
grep -rn "when.*Decimal\." lib/ apps/*/lib/
```

**Mix Task**:
```bash
mix hygiene.scan
# Output:
# ❌ DECIMAL_GUARD: Decimal.* function call in guard clause (compilation failure)
#    Count: 1
#    lib/my_module.ex:42
#      def process_payment(amount) when Decimal.positive?(amount) do
```

---

### TODO Format: Ticket References

**Severity**: ⚠️ Warning
**Impact**: Technical debt tracking
**Penalty**: 2 points

#### Problem

```elixir
# ❌ FORBIDDEN: No ticket reference
# TODO: fix this later

# ❌ FORBIDDEN: No priority
# TODO(PLAT-123): Refactor module

# ❌ FORBIDDEN: Informal format
# FIXME: broken
```

**Why Required**:
- TODOs without context become stale and forgotten
- No way to track ownership or priority
- Can't link to issue tracking system
- Can't measure technical debt age

#### Solution

**Correct Format**:
```elixir
# ✅ CORRECT: Complete TODO with ticket and priority
# TODO(PLAT-456): Implement rate limiting [priority:high, security]

# ✅ CORRECT: FIXME with severity
# FIXME(PLAT-789): Race condition in concurrent updates [priority:critical, correctness]

# ✅ CORRECT: Technical debt
# TODO(PLAT-123): Refactor using new API [priority:medium, refactoring, deadline:2025-12-31]

# ✅ CORRECT: Performance optimization
# TODO(PERF-42): Replace O(n²) with O(n log n) algorithm [priority:low, performance]
```

**Format Rules**:
1. **Prefix**: `TODO` or `FIXME`
2. **Ticket**: `(PROJECT-NUMBER)` - must match pattern `\([A-Z]+-\d+\)`
3. **Description**: Clear, actionable description
4. **Tags** (optional but recommended): `[priority:level, category1, category2]`

**Valid Priorities**: `critical`, `high`, `medium`, `low`
**Valid Categories**: `security`, `performance`, `correctness`, `refactoring`, `technical-debt`, `ux`

#### Whitelist Exception

Documentation files and examples don't need strict format:

```elixir
# config/hygiene_whitelist.exs
%{
  malformed_todo: [
    ~r/\.md$/,        # Markdown files
    ~r/examples?\//,  # Example code
    ~r/docs?\//       # Documentation
  ]
}
```

#### Detection

**Pre-commit Hook**:
```bash
grep -rn "# TODO[^(]" lib/ apps/*/lib/
```

**Mix Task**:
```bash
mix hygiene.scan
# Output:
# ⚠️  MALFORMED_TODO: TODO without ticket reference (tracking requirement)
#    Count: 1
#    lib/my_module.ex:42
#      # TODO: fix this
```

---

## Remediation Guide

### Step-by-Step Fix Process

#### 1. Identify Violation Type

Run hygiene scan:
```bash
mix hygiene.scan

# Example output:
# ❌ STRING_TO_ATOM: String.to_atom creates unbounded atoms
#    Count: 2
#    lib/my_module.ex:42
#    lib/my_module.ex:87
```

#### 2. Review Violation Context

Open file and understand the code:
```bash
# View specific line
sed -n '40,45p' lib/my_module.ex

# Or open in editor
vim +42 lib/my_module.ex
```

#### 3. Choose Remediation Strategy

**Ask**:
1. Is this violation legitimate? (rare)
2. Can I refactor to avoid the pattern?
3. Do I need a whitelist exception?

#### 4. Apply Fix

**Refactor** (preferred):
```elixir
# Before
def config(key), do: String.to_atom(key)

# After
@valid_keys ~w(api_key base_url timeout)a
def config(key) when key in @valid_keys do
  String.to_existing_atom(key)
end
```

**Whitelist** (if legitimately safe):
```elixir
# config/hygiene_whitelist.exs
%{
  string_to_atom: [
    "lib/my_cli_task.ex"  # CLI args from trusted source
  ]
}
```

#### 5. Verify Fix

```bash
# Run hygiene scan again
mix hygiene.scan

# Verify violation removed
# ✅ No violations detected
```

#### 6. Commit

```bash
git add lib/my_module.ex
git commit -m "Fix String.to_atom violation in my_module"
# Pre-commit hook verifies fix
```

---

## Whitelist Management

### When to Whitelist

**Legitimate Reasons**:
1. ✅ **Test Files**: Process.sleep for timing control
2. ✅ **Configuration**: String.to_atom in config files (loaded once)
3. ✅ **Mix Tasks**: CLI argument conversion (trusted input)
4. ✅ **Migrations**: One-time scripts with controlled scope
5. ✅ **Documentation**: Informal TODOs in `.md` files

**Invalid Reasons**:
1. ❌ "Too much work to fix"
2. ❌ "Legacy code, will refactor later"
3. ❌ "Works fine in production"
4. ❌ "Just this once"

### Whitelist Configuration

**File**: `config/hygiene_whitelist.exs`

**Structure**:
```elixir
%{
  string_to_atom: [
    "config/",                      # Directory (all files under)
    "test/support/",                # Test helpers
    "lib/mix/tasks/my_task.ex",     # Specific file
    ~r/lib\/legacy\/.*\.ex$/        # Regex pattern
  ],
  process_sleep: [
    "test/",                        # All test files
    "_test.exs"                     # Test file pattern
  ],
  decimal_guard: [],                # No legitimate cases
  malformed_todo: [
    ~r/\.md$/                       # Markdown files
  ]
}
```

### Adding Whitelist Entry

**Process**:

1. **Identify legitimate exception**:
   ```bash
   # Find violation
   mix hygiene.scan --strict
   # lib/my_cli_task.ex:42
   #   String.to_atom(cli_arg)
   ```

2. **Verify it's safe**:
   - CLI args from trusted source? ✅
   - Limited scope (one task)? ✅
   - No user input? ✅

3. **Add to whitelist**:
   ```elixir
   # config/hygiene_whitelist.exs
   %{
     string_to_atom: [
       # ... existing entries ...
       "lib/my_cli_task.ex"  # CLI args from trusted source
     ]
   }
   ```

4. **Document justification**:
   ```elixir
   %{
     string_to_atom: [
       # Justification: CLI args are from trusted developer input,
       # not user-provided data. Limited to specific task scope.
       "lib/my_cli_task.ex"
     ]
   }
   ```

5. **Verify**:
   ```bash
   mix hygiene.scan
   # ✅ No violations (whitelisted)
   ```

6. **Commit with explanation**:
   ```bash
   git add config/hygiene_whitelist.exs
   git commit -m "Whitelist String.to_atom in my_cli_task

   Justification: CLI args are from trusted developer input only.
   Task has limited scope and controlled execution environment.
   No risk of unbounded atom creation."
   ```

### Removing Whitelist Entry

**When to Remove**:
- Code has been refactored
- File no longer exists
- Original justification no longer applies

**Process**:

1. **Verify entry unused**:
   ```bash
   mix hygiene.scan
   # Note violations count with whitelist
   ```

2. **Comment out entry**:
   ```elixir
   %{
     string_to_atom: [
       # "lib/old_task.ex",  # TODO: Remove if no violations after 1 sprint
       "lib/current_task.ex"
     ]
   }
   ```

3. **Wait 1-2 weeks** (ensure no one adding violations back)

4. **Remove permanently**:
   ```elixir
   %{
     string_to_atom: [
       "lib/current_task.ex"
     ]
   }
   ```

### Whitelist Audit

**Periodic Review** (monthly):

```bash
# Check for unused whitelist entries
mix hygiene.whitelist.audit --suggest-prune

# Example output:
# ✅ "config/" - Active (3 violations)
# ❌ "priv/repo/migrations/" - UNUSED (0 violations)
# ⚠️  "lib/mix/tasks/" - TOO BROAD (39 violations)
```

---

## Troubleshooting

### Common Issues

#### Issue 1: Pre-Commit Hook Not Running

**Symptoms**:
- Commits succeed without hygiene checks
- No "🏹 ARCHER SUPREME" message

**Diagnosis**:
```bash
# Check hook exists
ls -la .git/hooks/pre-commit

# Check hook is executable
file .git/hooks/pre-commit
# Should show: executable
```

**Fix**:
```bash
# Reinstall hook
cp .githooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

# Test
git commit --allow-empty -m "Test hook"
```

#### Issue 2: False Positive in Comments

**Symptoms**:
- Comment with code example flagged as violation

**Example**:
```elixir
# Don't use String.to_atom(user_input) - memory leak
# ^^^ Flagged as violation
```

**Diagnosis**:
- Current scanner uses regex, doesn't understand comments

**Workaround**:
```elixir
# Don't use String.to_atom - memory leak
# (avoid mentioning function with parentheses)
```

**Permanent Fix**:
- Use AST-based scanner (Enhancement #5)

#### Issue 3: Git Blame Slow for TODO Age

**Symptoms**:
- `mix hygiene.scan --todo-analysis` very slow

**Diagnosis**:
- Git blame runs on every TODO

**Workaround**:
```bash
# Skip TODO age tracking
mix hygiene.scan  # Without --todo-analysis flag
```

**Permanent Fix**:
- Cache git blame results in baseline file

#### Issue 4: Whitelist Not Working

**Symptoms**:
- Entry in whitelist but violation still detected

**Diagnosis**:
```bash
# Check whitelist syntax
cat config/hygiene_whitelist.exs

# Common issues:
# - Missing comma
# - Wrong path (relative vs absolute)
# - Typo in file path
```

**Debug**:
```bash
# Add debug output to hygiene.scan.ex
IO.inspect(whitelist, label: "Loaded whitelist")
IO.inspect(file, label: "Checking file")
```

**Fix**:
```elixir
# Verify paths match scan paths
# Scan paths: "apps/*/lib/**/*.ex"
# Whitelist: "apps/prismatic/lib/my_module.ex"

# Use relative paths from project root
%{
  string_to_atom: [
    "apps/prismatic/lib/mix/tasks/my_task.ex"  # ✅ Correct
    # NOT: "/full/path/to/apps/..."            # ❌ Won't match
  ]
}
```

#### Issue 5: CI Failing but Pre-Commit Passed

**Symptoms**:
- Pre-commit hook passes
- CI pipeline fails on same violation

**Diagnosis**:
- Pre-commit only checks **staged files**
- CI checks **entire codebase**

**Fix**:
```bash
# Run full scan locally before pushing
mix hygiene.scan --strict

# If violations found, fix and commit
```

---

## CI/CD Integration

### GitHub Actions

**File**: `.github/workflows/quality-gates.yml`

**Full Workflow**:
```yaml
name: Quality Gates

on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main, develop ]

jobs:
  static-analysis:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.15'
          otp-version: '26'

      - name: Install dependencies
        run: mix deps.get

      - name: Run hygiene scan
        run: |
          cd apps/prismatic
          mix hygiene.scan --strict --baseline

      - name: Upload baseline
        uses: actions/upload-artifact@v3
        with:
          name: hygiene-baseline
          path: apps/prismatic/HygieneBaseline.json

      - name: Check for violations
        run: |
          cd apps/prismatic
          if [ -f HygieneBaseline.json ]; then
            violations=$(jq '.summary | to_entries | map(select(.value > 0)) | length' HygieneBaseline.json)
            if [ "$violations" -gt 0 ]; then
              echo "::error::Quality gates failed: $violations violation types detected"
              exit 1
            fi
          fi
```

### GitLab CI

**File**: `.gitlab-ci.yml`

```yaml
quality-gates:
  stage: test
  script:
    - cd apps/prismatic
    - mix deps.get
    - mix hygiene.scan --strict --baseline
  artifacts:
    reports:
      junit: apps/prismatic/HygieneBaseline.json
    paths:
      - apps/prismatic/HygieneBaseline.json
    expire_in: 30 days
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
    - if: $CI_COMMIT_BRANCH == "main"
```

### Status Badges

**GitHub Actions**:
```markdown
[![Quality Gates](https://github.com/user/repo/actions/workflows/quality-gates.yml/badge.svg)](https://github.com/user/repo/actions/workflows/quality-gates.yml)
```

**Custom Badge**:
```markdown
[![Code Quality](https://img.shields.io/badge/quality-95%2F100-brightgreen)](../reports/STATIC_GATEKEEPER_AUDIT.md)
```

---

## Best Practices

### For Developers

1. **Run Hygiene Scan Before Committing**
   ```bash
   # Quick check
   mix hygiene.scan

   # Full validation (what CI runs)
   mix hygiene.scan --strict --baseline
   ```

2. **Fix Violations Immediately**
   - Don't accumulate technical debt
   - Easier to fix in context
   - Prevents blocking others

3. **Use Pre-Commit Hook**
   - Catches issues before they reach CI
   - Faster feedback loop
   - Saves CI minutes

4. **Understand the "Why"**
   - Don't just bypass violations
   - Learn the underlying issue
   - Ask for help if unclear

5. **Document Whitelist Entries**
   - Always include justification comment
   - Link to ticket if possible
   - Review quarterly

### For Teams

1. **Regular Whitelist Audits**
   ```bash
   # Monthly team review
   mix hygiene.whitelist.audit --suggest-prune
   ```

2. **Track Quality Metrics**
   ```bash
   # Generate weekly report
   mix hygiene.scan --baseline --score

   # Compare to previous week
   mix hygiene.scan --compare
   ```

3. **Zero Tolerance for New Violations**
   - Block PRs with violations
   - Require fixes before merge
   - No "will fix later" exceptions

4. **Educate on Patterns**
   - Share remediation examples
   - Code review focus on anti-patterns
   - Pair programming for complex fixes

5. **Celebrate Improvements**
   - Recognize developers who reduce violations
   - Track quality score trend
   - Share success stories

### For CI/CD Maintainers

1. **Preserve Baseline History**
   ```yaml
   # Keep baselines for trend analysis
   - uses: actions/upload-artifact@v3
     with:
       retention-days: 90  # 3 months of history
   ```

2. **Generate Trend Reports**
   ```bash
   # Weekly job to compare baselines
   compare_last_7_baselines.sh > trend_report.md
   ```

3. **Alert on Regressions**
   ```yaml
   - name: Notify on regression
     if: steps.hygiene.outputs.regression == 'true'
     uses: slackapi/slack-github-action@v1
     with:
       payload: |
         {
           "text": "Quality regression detected in ${{ github.repository }}"
         }
   ```

4. **Fail Fast**
   ```yaml
   # Run hygiene scan early in pipeline
   - run: mix hygiene.scan --strict
     # Before expensive steps like building Docker images
   ```

5. **Provide Actionable Feedback**
   ```yaml
   - name: Comment on PR with violations
     uses: actions/github-script@v6
     with:
       script: |
         const violations = require('./HygieneBaseline.json');
         const body = formatViolationsForPR(violations);
         github.rest.issues.createComment({
           issue_number: context.issue.number,
           body: body
         });
   ```

---

## Appendix A: Quick Reference

### Violation Summary Table

| Violation | Severity | Penalty | Whitelist Allowed |
|-----------|----------|---------|-------------------|
| String.to_atom | 🔴 Critical | 10 pts | Config, tests, migrations, Mix tasks |
| Process.sleep | 🔴 Critical | 5 pts | Test files only |
| Decimal guards | 🔴 Critical | 8 pts | NEVER (compilation failure) |
| Malformed TODO | ⚠️ Warning | 2 pts | Documentation, examples |

### Command Reference

```bash
# Scan entire codebase
mix hygiene.scan

# Strict mode (exit 1 on violations)
mix hygiene.scan --strict

# Generate baseline report
mix hygiene.scan --baseline

# JSON output
mix hygiene.scan --format json

# Combined flags
mix hygiene.scan --strict --baseline --format json

# Audit whitelist
mix hygiene.whitelist.audit

# Suggest whitelist improvements
mix hygiene.whitelist.audit --suggest-prune
```

### File Locations

```
.githooks/pre-commit                              # Pre-commit hook
apps/prismatic/lib/mix/tasks/hygiene.scan.ex      # Hygiene scanner
config/hygiene_whitelist.exs                      # Whitelist config
.github/workflows/quality-gates.yml               # CI workflow
apps/prismatic/HygieneBaseline.json               # Baseline report (generated)
```

---

## Appendix B: Migration Checklist

### Project Setup

- [ ] Install pre-commit hook: `cp .githooks/pre-commit .git/hooks/pre-commit`
- [ ] Make hook executable: `chmod +x .git/hooks/pre-commit`
- [ ] Test hook: `git commit --allow-empty -m "Test"`
- [ ] Generate initial baseline: `mix hygiene.scan --baseline`
- [ ] Review whitelist: `cat config/hygiene_whitelist.exs`
- [ ] Run initial scan: `mix hygiene.scan --strict`

### Existing Codebase Migration

- [ ] Run full scan: `mix hygiene.scan --baseline`
- [ ] Review violation count: Check `HygieneBaseline.json`
- [ ] Prioritize fixes: Start with Decimal guards (compilation failure)
- [ ] Fix critical violations: String.to_atom, Process.sleep
- [ ] Update whitelist: Add legitimate exceptions
- [ ] Re-scan: Verify fixes: `mix hygiene.scan --strict`
- [ ] Commit fixes: `git commit -am "Fix hygiene violations"`
- [ ] Enable CI enforcement: Update `.github/workflows/quality-gates.yml`
- [ ] Monitor baseline: Track improvements over time

---

## Appendix C: Contact & Support

**Maintainer**: Static Gatekeeper Agent
**Documentation**: `/Users/korczis/dev/prismatic-platform/ENFORCEMENT_DOCUMENTATION.md`
**Issues**: File GitHub issue with label `quality-gates`
**Questions**: Ask in `#code-quality` Slack channel

**Related Documentation**:
- [CLAUDE.md](../../CLAUDE.md) - Overall project requirements
- [STATIC_GATEKEEPER_AUDIT.md](../reports/STATIC_GATEKEEPER_AUDIT.md) - Infrastructure audit
- [HYGIENE_ENHANCEMENT_PROPOSAL.md](../reports/HYGIENE_ENHANCEMENT_PROPOSAL.md) - Planned improvements

---

**Document Version**: 1.0
**Last Updated**: 2025-10-19
**Next Review**: 2025-11-19

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
