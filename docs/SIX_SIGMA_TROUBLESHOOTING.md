# Six Sigma Quality Gates - Troubleshooting Guide

**Version**: 1.0.0 | **Status**: Production | **Doctrine**: NO MERCY, NO DOUBTS

---

## Table of Contents

1. [Dialyzer Issues](#dialyzer-issues)
2. [Compilation Issues](#compilation-issues)
3. [Credo Issues](#credo-issues)
4. [Test Suite Issues](#test-suite-issues)
5. [Memory Safety Issues](#memory-safety-issues)
6. [Timing Pattern Issues](#timing-pattern-issues)
7. [Pre-Commit Hook Issues](#pre-commit-hook-issues)
8. [CI/CD Pipeline Issues](#cicd-pipeline-issues)
9. [Performance Issues](#performance-issues)
10. [Emergency Bypass Procedures](#emergency-bypass-procedures)

---

## Dialyzer Issues

### Problem: Phantom Violations (Violations That Do Not Exist in Code)

**Symptom**: Dialyzer reports type violations that you cannot find in the source code.

**Root Cause**: Stale PLT (Persistent Lookup Table) or corrupted beam files.

**Solution - Nuclear Cache Invalidation**:
```bash
# Remove app-specific beam files
rm -rf _build/dev/lib/YOUR_APP/ebin

# Remove Dialyzer PLT
rm -rf priv/plts/dialyzer.plt

# Rebuild PLT and run analysis
mix dialyzer
```

**Prevention**: Run full clean build periodically:
```bash
rm -rf _build/ deps/
mix deps.get
mix compile
mix dialyzer
```

---

### Problem: "Total errors: X, Skipped: Y" Shows Violations

**Symptom**: Dialyzer summary shows violations even though individual files look clean.

**Solution**:
1. Check for skipped violations (pre-existing issues in ignore file)
2. Review the full output for actual violations
3. Focus on remaining violations (Total - Skipped)

```bash
# Run with verbose output to see all details
mix dialyzer --format dialyxir
```

---

### Problem: Vague Typespec Warnings

**Symptom**: Dialyzer complains about `term()` or overly broad types.

**Example Violation**:
```
lib/my_module.ex:42:no_return
The created fun has no local return.
```

**Solution**: Replace vague types with specific unions:

```elixir
# BAD - Too vague
@spec process(term()) :: term()

# GOOD - Specific types
@spec process(String.t() | integer() | map()) :: {:ok, result()} | {:error, String.t()}
```

---

### Problem: Conflicting @spec Declarations

**Symptom**: Multiple `@spec` for the same function cause type inference failures.

**Solution**: Use single `@spec` with union types:

```elixir
# BAD - Multiple @spec
@spec foo(String.t()) :: String.t()
@spec foo(integer()) :: integer()

# GOOD - Single @spec with unions
@spec foo(String.t() | integer()) :: String.t() | integer()
```

---

### Problem: Dialyzer Takes Too Long

**Symptom**: Dialyzer runs for 10+ minutes.

**Solutions**:

1. **Use PLT caching** (default behavior):
```bash
mix dialyzer  # Uses cached PLT
```

2. **Skip in development** when not needed:
```bash
mix quality.gates --skip-dialyzer  # If available
```

3. **Optimize PLT size** by excluding unnecessary dependencies:
```elixir
# .dialyzer_ignore.exs
[
  {:ignore, ~r/deps\/some_large_dep/}
]
```

---

## Compilation Issues

### Problem: Lock Contention During Compilation

**Symptom**: "Could not compile" errors, compilation hangs indefinitely.

**Solution**:
```bash
# Kill hanging mix processes
pkill -f "mix"

# Remove lock file
rm -f _build/.mix_lock

# Clean and recompile
mix clean
mix compile
```

---

### Problem: Unused Variable Warnings

**Symptom**: `warning: unused variable "foo"`

**Solutions**:

```elixir
# OPTION 1: Prefix with underscore
def process(data) do
  _unused = compute_value()
  use_data(data)
end

# OPTION 2: Remove entirely if not needed
def process(data) do
  use_data(data)
end

# OPTION 3: If intentionally unused for pattern matching
def handle_call({:get, _key}, _from, state) do
  # _key and _from are intentionally unused
  {:reply, :ok, state}
end
```

---

### Problem: Module Attribute Warnings

**Symptom**: `warning: module attribute @some_attr was set but never used`

**Solution**:
```elixir
# Either use the attribute
@some_attr "value"
def get_attr, do: @some_attr

# Or prefix with underscore if intentionally unused
@_some_attr "value"
```

---

### Problem: Deprecated Function Warnings

**Symptom**: `warning: List.zip/1 is deprecated. Use Enum.zip/1 instead`

**Solution**: Replace with recommended alternative:
```elixir
# BAD
List.zip([a, b])

# GOOD
Enum.zip([a, b])
```

---

### Problem: Environment-Specific Compilation Failures

**Symptom**: Code compiles in dev but fails in test or prod.

**Solution**: Run all three environments:
```bash
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
```

Check for environment-specific code:
```elixir
# Ensure all branches compile
if Mix.env() == :prod do
  # This code must compile even if Mix.env() != :prod
  some_prod_only_function()
end
```

---

## Credo Issues

### Problem: High Cyclomatic Complexity

**Symptom**: Credo reports "Function is too complex (cyclomatic complexity of X)"

**Solution**: Extract into smaller functions:

```elixir
# BAD - Complex function
def process(data) do
  if condition1 do
    if condition2 do
      if condition3 do
        # Deep nesting
      end
    end
  end
end

# GOOD - Extracted functions
def process(data) do
  data
  |> validate_condition1()
  |> validate_condition2()
  |> validate_condition3()
end

defp validate_condition1(data) when condition1, do: data
defp validate_condition1(_data), do: {:error, :condition1_failed}
```

---

### Problem: Missing @moduledoc

**Symptom**: `Modules should have a @moduledoc tag`

**Solution**:
```elixir
defmodule MyApp.SomeModule do
  @moduledoc """
  Brief description of what this module does.

  ## Examples

      iex> MyApp.SomeModule.some_function()
      :ok
  """
end
```

---

### Problem: Inconsistent Naming

**Symptom**: Credo reports naming convention violations.

**Solution**: Follow Elixir naming conventions:
```elixir
# Module names: PascalCase
defmodule MyApp.UserAccount do

# Function names: snake_case
def get_user_by_id(id), do: ...

# Variables: snake_case
user_name = "John"

# Constants: @SCREAMING_SNAKE_CASE for module attributes
@MAX_RETRIES 3
```

---

## Test Suite Issues

### Problem: Database Connection Errors in Tests

**Symptom**: `DBConnection.ConnectionError` during test runs.

**Solution**:
```bash
# Reset test database
MIX_ENV=test mix ecto.reset

# Or drop and recreate
MIX_ENV=test mix ecto.drop
MIX_ENV=test mix ecto.create
MIX_ENV=test mix ecto.migrate
```

---

### Problem: Tests Hang or Timeout

**Symptom**: Tests never complete or timeout after long periods.

**Solutions**:

1. **Check for Process.sleep in tests**:
```bash
grep -r "Process.sleep" test/
```

2. **Add explicit timeouts**:
```elixir
@tag timeout: 5000
test "my test" do
  # Test code
end
```

3. **Use async: false for problematic tests**:
```elixir
use ExUnit.Case, async: false
```

---

### Problem: Flaky Tests (Intermittent Failures)

**Symptom**: Tests pass sometimes, fail other times.

**Common Causes and Solutions**:

1. **Shared state**: Use proper test isolation
2. **Timing issues**: Replace Process.sleep with Process.send_after or awaits
3. **External dependencies**: Mock external services

```elixir
# Use Mox for mocking
Mox.defmock(MyApp.ExternalServiceMock, for: MyApp.ExternalService)

setup do
  expect(MyApp.ExternalServiceMock, :call, fn _ -> {:ok, :mocked} end)
  :ok
end
```

---

## Memory Safety Issues

### Problem: String.to_atom Detected

**Symptom**: Quality gate fails with memory safety violation.

**Solution**: Replace with safe alternatives:

```elixir
# BAD
String.to_atom(user_input)

# GOOD - Option 1: Use existing atoms only
String.to_existing_atom(validated_input)

# GOOD - Option 2: Use a whitelist map
@valid_atoms %{"foo" => :foo, "bar" => :bar}
Map.get(@valid_atoms, user_input, :default)

# GOOD - Option 3: Keep as string
user_input  # Just use the string directly
```

---

## Timing Pattern Issues

### Problem: Process.sleep Detected in lib/

**Symptom**: Timing pattern violation for Process.sleep.

**Solution**: Replace with non-blocking alternatives:

```elixir
# BAD
def process do
  do_work()
  Process.sleep(1000)
  do_more_work()
end

# GOOD - Option 1: Use Process.send_after
def process do
  do_work()
  Process.send_after(self(), :continue, 1000)
end

def handle_info(:continue, state) do
  do_more_work()
  {:noreply, state}
end

# GOOD - Option 2: Use GenServer timeout
def handle_call(:work, _from, state) do
  do_work()
  {:reply, :ok, state, 1000}  # 1000ms timeout triggers handle_info(:timeout, ...)
end

# GOOD - Option 3: Use Task with timeout
Task.async(fn -> do_work() end)
|> Task.await(5000)
```

---

## Pre-Commit Hook Issues

### Problem: Hook Not Running

**Symptom**: Commits proceed without quality checks.

**Solution**:
```bash
# Check if hook exists and is executable
ls -la .git/hooks/pre-commit

# Reinstall hooks
./scripts/setup-quality-gates.sh

# Make executable if needed
chmod +x .git/hooks/pre-commit
```

---

### Problem: Hook Fails But Should Pass

**Symptom**: Pre-commit hook blocks commits incorrectly.

**Debug Steps**:
```bash
# Run gates manually with verbose output
mix quality.gates --verbose

# Check specific gate
mix compile --warnings-as-errors --force 2>&1 | head -50
```

---

## CI/CD Pipeline Issues

### Problem: Pipeline Fails But Works Locally

**Symptom**: CI fails but `mix quality.gates` passes locally.

**Common Causes**:

1. **Different Elixir/OTP version**:
```yaml
# Ensure CI uses same version as local
elixir-version: '1.19'
otp-version: '27'
```

2. **Missing dependencies**:
```yaml
# Ensure deps are fetched
- mix deps.get
```

3. **Stale cache**:
```yaml
# Add cache invalidation
cache:
  key: deps-${CI_COMMIT_REF_SLUG}-v2  # Increment version
```

---

### Problem: Dialyzer PLT Not Cached in CI

**Symptom**: Dialyzer takes 10+ minutes on every CI run.

**Solution**: Cache the PLT:
```yaml
dialyzer:
  cache:
    key: dialyzer-plt-${CI_COMMIT_REF_SLUG}
    paths:
      - priv/plts/
```

---

## Performance Issues

### Problem: Quality Gates Take Too Long

**Symptom**: `mix quality.gates` takes >10 minutes.

**Solutions**:

1. **Skip tests for quick checks**:
```bash
mix quality.gates --skip-tests
```

2. **Run specific gates only**:
```bash
mix quality.memory_safety  # ~5 seconds
mix quality.timing_patterns  # ~5 seconds
mix credo --strict  # ~30 seconds
```

3. **Parallelize in CI**:
```yaml
quality:
  parallel:
    matrix:
      - GATE: [compilation, credo, dialyzer, tests]
  script:
    - mix quality.$GATE
```

---

## Emergency Bypass Procedures

### DANGER: Only Use in Genuine Emergencies

**Authorized Scenarios**:
- Production hotfix with Tech Lead approval
- External dependency issue blocking release
- False positive confirmed by Quality Commander

**Bypass Steps**:

1. **Create Emergency Issue**:
```bash
gh issue create --title "[EMERGENCY BYPASS] Description" \
  --body "Reason: ... Estimated fix: ... Risk: ..."
```

2. **Get Written Approval** (Slack/Email with screenshot)

3. **Commit with Audit Trail**:
```bash
git commit -m "fix(hotfix): Emergency fix

EMERGENCY_BYPASS: Approved by [NAME]
ISSUE: #123
REASON: [Description]
FOLLOW_UP: [Ticket for proper fix]

Co-Authored-By: Claude <noreply@anthropic.com>"
```

4. **Create Follow-up Ticket Within 48 Hours**:
```bash
gh issue create --title "[FOLLOW-UP] Resolve bypass #123" \
  --body "Proper fix required: ..."
```

---

## Quick Diagnostic Commands

```bash
# Check overall gate status
mix quality.gates --verbose

# Debug specific gate
DEBUG=1 mix quality.memory_safety

# Check mix task availability
mix help quality.gates

# Verify Credo configuration
mix credo info

# Check PLT status
ls -la priv/plts/

# View recent compilation output
mix compile --force 2>&1 | tail -100

# Run tests with coverage
mix test --cover --verbose

# Check for stale builds
ls -la _build/dev/lib/*/ebin/*.beam | head -20
```

---

## Getting Help

**Resources**:
- [AIAD SIX SIGMA Documentation](./AIAD_SIX_SIGMA.md) - Complete reference
- [Quick Reference](./SIX_SIGMA_QUICK_REFERENCE.md) - Command cheat sheet
- [Quality Gates Workflow](../.aiad/workflows/quality-gate-enforcement.workflow.md) - Workflow details

**Contacts**:
- Quality gate issues: File GitLab issue with `quality` label
- Bypass requests: Contact Tech Lead + Quality Commander

---

**Doctrine**: NO MERCY, NO DOUBTS | **Standard**: Six Sigma (3.4 DPMO) | **Target**: 100/100

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
