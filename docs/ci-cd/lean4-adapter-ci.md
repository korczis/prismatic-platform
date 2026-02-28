# Lean4 Adapter CI/CD Integration

**Version**: 1.0.0
**Last Updated**: 2025-11-17
**Status**: Production Ready

---

## Table of Contents

1. [Overview](#overview)
2. [CI/CD Pipeline Integration](#cicd-pipeline-integration)
3. [Quality Gate Configuration](#quality-gate-configuration)
4. [Test Execution Strategy](#test-execution-strategy)
5. [Performance Monitoring](#performance-monitoring)
6. [Troubleshooting Failed CI Runs](#troubleshooting-failed-ci-runs)
7. [Adding New Tests](#adding-new-tests)
8. [Best Practices](#best-practices)

---

## Overview

The Lean4 adapter is fully integrated into the Prismatic platform's CI/CD pipeline with comprehensive quality checks, automated testing, and performance monitoring.

**Pipeline Platforms**:
- **Primary**: GitLab CI (`.gitlab-ci.yml`)
- **Secondary**: GitHub Actions (`.github/workflows/ci.yml`)

**Quality Enforcement**:
- Zero compilation warnings
- 30+ @spec typespec annotations
- 100% test pass rate
- Dialyzer type safety
- Performance regression detection

---

## CI/CD Pipeline Integration

### GitLab CI Configuration

**Location**: `.gitlab-ci.yml`

#### Stage: Quality

**Job**: `quality:lean4:typespec`

```yaml
quality:lean4:typespec:
  stage: quality
  script:
    - echo "🔍 Checking Lean4 adapter typespec coverage..."
    - ./scripts/ci/verify-lean4-integration.sh
  needs: ["setup:deps"]
  allow_failure: false
  artifacts:
    reports:
      junit: reports/lean4-quality.xml
    paths:
      - reports/
    expire_in: 7 days
  rules:
    - if: $CI_PIPELINE_SOURCE == "push"
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
```

#### Stage: Test

**Job**: `test:lean4:unit`

```yaml
test:lean4:unit:
  stage: test
  script:
    - echo "🧪 Running Lean4 unit tests..."
    - mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_test.exs --color
  needs: ["quality:compile:test"]
  allow_failure: false
  artifacts:
    reports:
      junit: reports/lean4-unit-tests.xml
  coverage: '/\d+\.\d+\%\s+\|\s+Total/'
```

**Job**: `test:lean4:integration`

```yaml
test:lean4:integration:
  stage: test
  script:
    - echo "🔗 Running Lean4 integration tests..."
    - mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_integration_test.exs --color
  needs: ["quality:compile:test"]
  allow_failure: false
  artifacts:
    reports:
      junit: reports/lean4-integration-tests.xml
```

**Job**: `test:lean4:property`

```yaml
test:lean4:property:
  stage: test
  script:
    - echo "🎲 Running Lean4 property-based tests..."
    - export PROPCHECK_NUMTESTS=50  # Fewer cases in CI for speed
    - mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_property_test.exs --color
  needs: ["quality:compile:test"]
  allow_failure: true  # Property tests can be flaky
  artifacts:
    reports:
      junit: reports/lean4-property-tests.xml
```

#### Stage: Analysis

**Job**: `analysis:lean4:dialyzer`

```yaml
analysis:lean4:dialyzer:
  stage: analysis
  script:
    - echo "🔬 Running Dialyzer on Lean4 adapter..."
    - mix dialyzer --format github 2>&1 | tee dialyzer.log
    - grep -i "reference_lean_adapter" dialyzer.log || echo "No Lean4 warnings"
  needs: ["quality:compile:dev"]
  allow_failure: true  # Dialyzer warnings are informational
  artifacts:
    paths:
      - dialyzer.log
    expire_in: 7 days
```

### GitHub Actions Configuration

**Location**: `.github/workflows/ci.yml`

#### Job: Lean4 Quality Checks

```yaml
lean4-quality-checks:
  name: Lean4 Quality Checks
  runs-on: ubuntu-latest
  needs: setup

  steps:
    - name: Checkout code
      uses: actions/checkout@v4

    - name: Setup Elixir
      uses: erlef/setup-beam@v1
      with:
        elixir-version: ${{ env.ELIXIR_VERSION }}
        otp-version: ${{ env.OTP_VERSION }}

    - name: Download artifacts
      uses: actions/download-artifact@v4
      with:
        name: build-artifacts

    - name: Run Lean4 CI verification
      run: |
        chmod +x ./scripts/ci/verify-lean4-integration.sh
        ./scripts/ci/verify-lean4-integration.sh

    - name: Upload test results
      if: always()
      uses: actions/upload-artifact@v4
      with:
        name: lean4-test-results
        path: |
          /tmp/lean4_*.log
        retention-days: 7
```

---

## Quality Gate Configuration

### Mix Task Integration

**Location**: `lib/mix/tasks/quality.gates.ex`

**Function**: `check_lean4_adapter/0`

The Lean4 adapter is integrated into the platform's unified quality gates as a **critical gate** (exit code 2 on failure).

**Checks Performed**:
1. ✅ Typespec coverage ≥30 @spec annotations
2. ✅ All unit tests passing
3. ✅ All integration tests passing
4. ⚠️ Doctests (informational)

**Usage**:
```bash
# Run all quality gates (includes Lean4)
mix quality.gates

# Run with verbose output
mix quality.gates --verbose

# Save baseline
mix quality.gates --save-baseline

# Compare with baseline
mix quality.gates --compare-baseline
```

**Exit Codes**:
- `0`: All gates passed (including Lean4)
- `1`: Non-critical gate failed
- `2`: **Critical gate failed** (Lean4 typespec or tests)

**Quality Score Impact**:
- **Lean4 failure**: -20 points (critical violation)
- **Lean4 warning**: -2 points (minor issue)

### Pre-Commit Hook Integration

**Location**: `.githooks/pre-commit`

The Lean4 adapter checks are **automatically included** in the pre-commit hook via the quality gates integration.

**What It Checks**:
- ✅ Lean4 modules compile without warnings
- ✅ Lean4 tests pass
- ✅ Code formatting

**Bypass** (emergency only):
```bash
# NOT RECOMMENDED - bypasses ALL quality checks
git commit --no-verify
```

---

## Test Execution Strategy

### Test Suite Organization

```
apps/prismatic/test/prismatic/validation/adapters/
├── reference_lean_adapter_test.exs           # Unit tests (~40 cases)
├── reference_lean_adapter_integration_test.exs # Integration tests (~20 cases)
├── reference_lean_adapter_property_test.exs   # Property tests (50-100 cases)
└── reference_lean_adapter/
    ├── parser_test.exs                        # Parser unit tests
    ├── type_checker_test.exs                  # Type checker unit tests
    └── proof_checker_test.exs                 # Proof checker unit tests
```

### Test Execution Modes

#### 1. Full Test Suite (Local Development)

**When**: Developer working on Lean4 adapter
**Duration**: ~10-15 seconds

```bash
# Run all Lean4 tests
mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter*

# Run with coverage
mix test --cover apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter*
```

#### 2. CI Mode (Fast)

**When**: Every commit/push
**Duration**: ~5-10 seconds

```bash
# Reduced property test cases
export PROPCHECK_NUMTESTS=50
mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter*
```

#### 3. Nightly Mode (Exhaustive)

**When**: Scheduled nightly runs
**Duration**: ~30-60 seconds

```bash
# Maximum property test cases
export PROPCHECK_NUMTESTS=500
mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter*
```

### Test Parallelization

**Async Tests**:
```elixir
# Enable parallel execution where safe
use ExUnit.Case, async: true
```

**CI Configuration**:
```yaml
# Run test suites in parallel
test:lean4:
  parallel:
    matrix:
      - TEST_SUITE: unit
      - TEST_SUITE: integration
      - TEST_SUITE: property
  script:
    - mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_${TEST_SUITE}_test.exs
```

### Test Coverage Requirements

**Target**: 100% test coverage

**Coverage Report**:
```bash
# Generate coverage report
mix test --cover apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter*

# View HTML report
open cover/excoveralls.html
```

**CI Enforcement**:
```yaml
test:lean4:unit:
  script:
    - mix test --cover apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_test.exs
    - mix test.coverage.check --threshold 100  # Fail if <100%
```

---

## Performance Monitoring

### Benchmark Execution

**Location**: `benchmarks/lean4_adapter_benchmark.exs`

**Metrics**:
- Compilation time
- Test execution time
- Memory usage
- Type checking performance
- Proof validation performance

**Usage**:
```bash
# Run benchmarks
mix run benchmarks/lean4_adapter_benchmark.exs

# Quick benchmarks (CI)
mix run benchmarks/lean4_adapter_benchmark.exs --quick

# Compare with baseline
mix run benchmarks/lean4_adapter_benchmark.exs --compare-baseline

# Save new baseline
mix run benchmarks/lean4_adapter_benchmark.exs --save-baseline
```

### Performance Regression Detection

**Threshold**: 25% regression triggers CI failure

**Configuration**:
```yaml
lean4:benchmark:
  stage: benchmark
  script:
    - mix run benchmarks/lean4_adapter_benchmark.exs --compare-baseline --fail-on-regression
  only:
    changes:
      - apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/**/*
```

**See**: [Performance Monitoring Guide](../../.claude/ci/lean4-performance-monitoring.md)

---

## Troubleshooting Failed CI Runs

### Issue 1: Typespec Coverage Failure

**Error**:
```
❌ Lean4 Adapter Quality
   Insufficient typespec coverage (28 < 30 required)
```

**Diagnosis**:
```bash
# Count current @spec annotations
grep -r "@spec" apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/
```

**Solution**:
1. Add @spec to public functions
2. Add @spec to significant private functions (>10 LOC)
3. Verify with: `./scripts/ci/verify-lean4-integration.sh`

### Issue 2: Test Failures

**Error**:
```
❌ Lean4 Adapter Quality
   Lean4 adapter tests failed
```

**Diagnosis**:
```bash
# Run tests locally with verbose output
mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter* --trace
```

**Common Causes**:
- Breaking changes in Lean4 adapter API
- Missing test fixtures
- Flaky property tests
- Environment-specific issues

**Solution**:
1. Fix failing tests
2. Update test expectations if API changed
3. For property tests: adjust generators or reduce `PROPCHECK_NUMTESTS`

### Issue 3: Dialyzer Warnings

**Error**:
```
⚠️ Dialyzer Analysis
   Type warnings found in reference_lean_adapter
```

**Diagnosis**:
```bash
# Run Dialyzer locally
mix dialyzer --format dialyzer
```

**Common Warnings**:
- `no_return` - Function never returns
- `contract_diff` - @spec doesn't match implementation
- `unused_fun` - Private function never called

**Solution**:
1. Fix @spec annotations to match implementation
2. Add missing guards/type checks
3. Remove dead code

### Issue 4: Compilation Warnings

**Error**:
```
❌ Compilation (test)
   Compilation failed with warnings
```

**Diagnosis**:
```bash
# Compile with warnings
MIX_ENV=test mix compile --force
```

**Common Warnings**:
- Unused variables
- Clauses that can never match
- Deprecated functions

**Solution**:
1. Fix all warnings (zero-warning policy)
2. Use `_variable` for intentionally unused variables
3. Update deprecated function calls

### Issue 5: CI Script Failure

**Error**:
```
./scripts/ci/verify-lean4-integration.sh: line 123: syntax error
```

**Diagnosis**:
```bash
# Test script locally
bash -x ./scripts/ci/verify-lean4-integration.sh
```

**Solution**:
1. Fix shell script syntax
2. Test locally before pushing
3. Ensure script is executable: `chmod +x scripts/ci/verify-lean4-integration.sh`

---

## Adding New Tests

### 1. Add Unit Test

**Location**: Create new file or add to existing `reference_lean_adapter_test.exs`

```elixir
defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

  describe "new_feature/2" do
    test "validates new feature correctly" do
      {:ok, state} = ReferenceLeanAdapter.init([])
      input = %{"theorem" => "...", "proof" => "..."}

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
    end
  end
end
```

### 2. Add Integration Test

**Location**: `reference_lean_adapter_integration_test.exs`

```elixir
test "integrates with external system" do
  {:ok, state} = ReferenceLeanAdapter.init([])

  # Test full workflow
  result = ReferenceLeanAdapter.validate_workflow(input, state)

  assert {:ok, _} = result
end
```

### 3. Add Property Test

**Location**: `reference_lean_adapter_property_test.exs`

```elixir
property "all valid proofs are accepted" do
  check all proof <- valid_proof_generator() do
    {:ok, state} = ReferenceLeanAdapter.init([])
    {:ok, result, _state} = ReferenceLeanAdapter.validate(proof, state)

    assert result.status == :validated
  end
end
```

### 4. Update CI Configuration

**If adding new test file**:

1. Update GitLab CI:
   ```yaml
   test:lean4:new:
     stage: test
     script:
       - mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_new_test.exs
   ```

2. Update GitHub Actions (if needed)

3. Update quality gates if critical

---

## Best Practices

### 1. Test Hygiene

✅ **DO**:
- Write tests before implementation (TDD)
- Use descriptive test names
- Test edge cases and error paths
- Keep tests fast (<1s per test)
- Use `async: true` where safe

❌ **DON'T**:
- Skip tests with `@tag :skip`
- Use `Process.sleep/1` in tests
- Hard-code absolute paths
- Depend on test execution order

### 2. CI/CD Hygiene

✅ **DO**:
- Run quality gates locally before pushing
- Fix all warnings immediately
- Keep CI fast (<10 minutes total)
- Monitor performance baselines
- Document CI failures

❌ **DON'T**:
- Push without running tests
- Bypass pre-commit hooks
- Ignore Dialyzer warnings
- Skip property tests in CI
- Commit broken code

### 3. Quality Gates

✅ **DO**:
- Maintain 30+ @spec annotations
- Keep test coverage at 100%
- Fix Dialyzer warnings promptly
- Update baselines after intentional changes

❌ **DON'T**:
- Lower typespec requirements
- Reduce test coverage
- Ignore quality score drops
- Skip quality gates in CI

### 4. Performance

✅ **DO**:
- Monitor compilation time
- Track test execution time
- Use property test limits (50 in CI, 100 local, 500 nightly)
- Profile slow tests

❌ **DON'T**:
- Add expensive operations without benchmarking
- Ignore performance regressions
- Run exhaustive tests in every CI run
- Skip benchmark comparisons

---

## Related Documentation

- **[Performance Monitoring](../../.claude/ci/lean4-performance-monitoring.md)** - Performance baselines and alerts
- **[Quality Gates](../../lib/mix/tasks/quality.gates.ex)** - Unified quality checks
- **[Lean4 Adapter README](../../apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/README.md)** - Module documentation
- **[CI/CD Pipeline](../../.gitlab-ci.yml)** - Full pipeline configuration

---

## Contact

**Owner**: Platform Team
**Maintainer**: Lean4 Integration Squad
**CI/CD Support**: @devops-team
**Escalation**: @platform-lead

---

**Last Reviewed**: 2025-11-17
**Next Review**: 2026-02-17 (Quarterly)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
