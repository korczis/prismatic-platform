# 🛡️ Placeholder Contamination Prevention Strategy

**Status**: ✅ ACTIVE
**Last Incident**: 2026-01-15 (RESOLVED)
**Prevention Level**: ZERO TOLERANCE

---

## 📋 Executive Summary

This document establishes a **multi-layer defense system** to prevent placeholder contamination in API responses. The 2026-01-15 incident revealed how "nil" strings and "metadata" placeholders broke frontend contracts. **This must NEVER happen again.**

---

## 🎯 Zero Tolerance Policy

### What Are Placeholders?

❌ **FORBIDDEN VALUES**:
- Literal string `"nil"` (when `null` was intended)
- Literal string `"metadata"` (fake platform value)
- Literal string `"unknown"` (fake uncertainty indicator)
- Empty shell objects like `%{gate_type: "nil", reasons: []}`
- Zero-value numerics pretending to be meaningful data

✅ **ALLOWED VALUES**:
- `null` (JSON null, Elixir `nil`)
- Valid domain values only (e.g., `"x"`, `"linkedin"` for platforms)
- Explicit absence markers with structured explanations

---

## 🔍 Root Cause Analysis

### The 2026-01-15 Incident

**What Happened**:
```elixir
# BROKEN CODE:
defp normalize_platform_value(nil), do: Atom.to_string(nil)
# Result: "nil" string ❌

# This created:
{
  "platform_intelligence": {
    "platform": "nil",           # ❌ String instead of null
    "optimal_platform": "metadata"  # ❌ Fake placeholder
  }
}
```

**Root Causes**:
1. **Atom → String Conversion Bug**: `Atom.to_string(nil)` returns `"nil"` string
2. **Defensive Programming Gone Wrong**: Fallback chains ended in fake data
3. **Missing Contract Tests**: No validation of actual values
4. **Async Migration Side Effect**: "Safety" fallbacks added without value verification

**Impact**:
- Frontend received invalid data
- Type checks passed (truthy string) but runtime failed
- Contract violation undetected until production

---

## 🛡️ Multi-Layer Defense System

### Layer 1: Unit Tests (Immediate Detection)

**File**: `test/sparkline_web/controllers/api/v1/analysis_json_placeholder_test.exs`

**8 Contract Tests**:

1. **Nil Handling - Platform Fields**
   Verifies `nil` atom → actual JSON `null`, NOT `"nil"` string

2. **Nil Handling - Gate Type**
   Verifies gate_type normalization doesn't create string placeholders

3. **Empty Placeholder Rejection - Complete Gates**
   Filters out completely empty decision_gates objects

4. **Empty Placeholder Rejection - Partial Gates**
   Removes gates with only `reasons: []` and no meaningful data

5. **Canonical Pass-Through**
   Ensures result_data is returned 1:1 without reconstruction

6. **Meta Warnings Consistency**
   Validates warnings are always arrays, never mixed types

7. **Empty Warnings Default**
   Confirms empty warnings default to `[]`, not `nil`

8. **Regression Prevention - Recursive Scan**
   **CRITICAL**: Scans entire JSON response recursively for literal `"nil"` or `"metadata"` strings

```elixir
# Test 8 is the guardian:
test "no placeholder strings as VALUES in critical fields" do
  # Recursively scan JSON for forbidden strings
  assert_no_placeholder_strings(json_response)
end

defp assert_no_placeholder_strings(data) when is_map(data) do
  Enum.each(data, fn {_key, value} ->
    refute value == "nil", "Found literal 'nil' string in response"
    refute value == "metadata", "Found 'metadata' placeholder in response"
    assert_no_placeholder_strings(value)  # Recurse
  end)
end
```

**Run Tests**:
```bash
mix test test/sparkline_web/controllers/api/v1/analysis_json_placeholder_test.exs
```

**Expected**: ✅ 8 tests, 0 failures

---

### Layer 2: CI/CD Integration (Automated Enforcement)

**GitHub Actions / GitLab CI**:

```yaml
# .github/workflows/api-contract-tests.yml
name: API Contract Tests

on: [push, pull_request]

jobs:
  placeholder-prevention:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Setup Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.15'
          otp-version: '26'

      - name: Install dependencies
        run: mix deps.get

      - name: Run Placeholder Contract Tests
        run: |
          mix test test/sparkline_web/controllers/api/v1/analysis_json_placeholder_test.exs \
            --max-failures 1

      - name: Fail on ANY placeholder test failure
        if: failure()
        run: |
          echo "❌ CRITICAL: Placeholder contamination detected!"
          echo "Contract tests MUST pass before merge."
          exit 1
```

**Enforcement**:
- ❌ PR cannot merge if placeholder tests fail
- ✅ 100% test pass requirement
- 📊 Test results visible in PR checks

---

### Layer 3: Property-Based Testing (Comprehensive Coverage)

**File**: `test/sparkline_web/controllers/api/v1/analysis_json_property_test.exs`

```elixir
defmodule SparklineWeb.Api.V1.AnalysisJSONPropertyTest do
  use ExUnit.Case
  use ExUnitProperties

  @forbidden_strings ["nil", "metadata", "unknown", "placeholder"]

  property "no API response contains forbidden placeholder strings" do
    check all(
      # Generate random analysis result_data
      result_data <- random_result_data_generator(),
      max_runs: 100
    ) do
      analysis = build_analysis(result_data)
      json = AnalysisJSON.show(%{analysis: analysis})

      # Property: No forbidden strings anywhere
      assert_no_forbidden_strings(json.data)
    end
  end

  defp assert_no_forbidden_strings(data) do
    json_string = Jason.encode!(data)

    for forbidden <- @forbidden_strings do
      refute String.contains?(json_string, ~s("#{forbidden}")),
        "Found forbidden placeholder: #{forbidden}"
    end
  end
end
```

**Benefits**:
- Tests 100+ random input combinations
- Catches edge cases unit tests might miss
- Validates property holds across entire input space

---

### Layer 4: Runtime Monitoring (Production Safety)

**Telemetry Integration**:

```elixir
# lib/sparkline_web/controllers/api/v1/analysis_controller.ex
defmodule SparklineWeb.Api.V1.AnalysisController do
  def show(conn, %{"id" => id}) do
    analysis = Analysis.get!(id)
    json = AnalysisJSON.show(%{analysis: analysis})

    # Runtime placeholder detection
    :telemetry.execute(
      [:sparkline, :api, :response],
      %{placeholder_scan: scan_for_placeholders(json)},
      %{endpoint: "GET /api/v1/analyses/:id"}
    )

    json(conn, json)
  end

  defp scan_for_placeholders(data) do
    json_string = Jason.encode!(data)

    [
      {"nil", String.contains?(json_string, ~s("nil"))},
      {"metadata", String.contains?(json_string, ~s("metadata"))}
    ]
  end
end
```

**Alerts**:
- 🚨 Datadog alert if placeholders detected in production
- 📊 Metrics dashboard tracking placeholder occurrences
- 🔔 Slack notification to #api-alerts channel

---

### Layer 5: Code Review Checklist (Human Verification)

**Mandatory PR Review Questions**:

- [ ] Does this PR modify `analysis_json.ex` or related formatters?
- [ ] Are there any new `Atom.to_string()` calls without `nil` guards?
- [ ] Are there any fallback chains ending in string literals?
- [ ] Do all new helper functions have explicit `nil` handling?
- [ ] Have placeholder contract tests been run and passed?
- [ ] Is there documentation explaining any new default values?

**Auto-comment on PRs**:
```yaml
# .github/workflows/pr-review-reminder.yml
- name: Add placeholder prevention reminder
  uses: actions/github-script@v6
  with:
    script: |
      if (context.payload.pull_request.changed_files.includes('analysis_json.ex')) {
        github.rest.issues.createComment({
          issue_number: context.issue.number,
          body: '⚠️ **Placeholder Prevention Reminder**\n\n' +
                'This PR modifies API response formatting code.\n\n' +
                'Please verify:\n' +
                '- ✅ No `Atom.to_string(nil)` without guards\n' +
                '- ✅ No fallback strings like "nil", "metadata"\n' +
                '- ✅ Placeholder contract tests pass\n\n' +
                'See: [PLACEHOLDER_PREVENTION_STRATEGY.md](../blob/main/sparkline/PLACEHOLDER_PREVENTION_STRATEGY.md)'
        });
      }
```

---

## 📚 Developer Guidelines

### ✅ DO:

```elixir
# Return actual nil
defp normalize_platform_value(nil), do: nil

# Explicit presence check
case platform do
  nil -> nil
  platform when is_atom(platform) -> Atom.to_string(platform)
end

# Filter out empty objects
gates
|> Enum.filter(fn gate ->
  gate.score > 0 or length(gate.reasons) > 0
end)
```

### ❌ DON'T:

```elixir
# Convert nil to string ❌
defp normalize_platform_value(nil), do: Atom.to_string(nil)

# Fallback to fake data ❌
platform = result["platform"] || "metadata"

# Return empty shells ❌
def default_gate do
  %{gate_type: "nil", reasons: []}
end
```

---

## 🚨 Incident Response

**If placeholder contamination is detected**:

### 1. **Immediate Actions** (< 5 minutes)
- [ ] Trigger incident in PagerDuty
- [ ] Post in #incidents Slack channel
- [ ] Check production metrics for affected users

### 2. **Investigation** (< 15 minutes)
- [ ] Identify which endpoint is affected
- [ ] Check recent deployments (last 24h)
- [ ] Run placeholder contract tests locally
- [ ] Examine git history for `analysis_json.ex`

### 3. **Rollback** (< 30 minutes)
- [ ] Identify last known good deployment
- [ ] Execute rollback: `fly deploy --image <previous-image>`
- [ ] Verify placeholder tests pass on rolled-back version
- [ ] Monitor production for 15 minutes

### 4. **Root Cause Fix** (< 2 hours)
- [ ] Reproduce locally with failing test
- [ ] Identify exact line introducing placeholder
- [ ] Apply surgical fix (no reconstruction)
- [ ] Verify all 8 contract tests pass
- [ ] Deploy to staging
- [ ] Verify on staging
- [ ] Deploy to production

### 5. **Post-Mortem** (< 24 hours)
- [ ] Document incident timeline
- [ ] Explain how placeholder bypassed tests
- [ ] Identify gaps in defense layers
- [ ] Add new tests to prevent recurrence
- [ ] Update this document with lessons learned

---

## 📊 Metrics Dashboard

**Track these metrics**:

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| Placeholder Contract Tests Passing | 100% | < 100% |
| Production Placeholder Detection | 0 | > 0 |
| API Response Validation Failures | 0 | > 10/hour |
| Nil String Occurrences in Logs | 0 | > 5/day |

**Datadog Query**:
```
sum:sparkline.api.placeholder_detected{env:prod}.as_count()
```

---

## 🔄 Continuous Improvement

### Quarterly Review
- [ ] Analyze placeholder test coverage
- [ ] Review false positive/negative rates
- [ ] Update forbidden string list if needed
- [ ] Check for new API endpoints needing protection

### Annual Audit
- [ ] Full codebase scan for `Atom.to_string` usage
- [ ] Review all fallback logic chains
- [ ] Update property-based test generators
- [ ] Training session for new engineers

---

## 📖 References

- **Incident Report**: `.claude/incidents/2026-01-15-placeholder-contamination.md`
- **Contract Tests**: `test/sparkline_web/controllers/api/v1/analysis_json_placeholder_test.exs`
- **Fix Commit**: `2ce9d5560` (2026-01-15)

---

## ✅ Certification

This strategy was reviewed and approved by:

- **ARCHER SUPREME Agent** - 2026-01-15
- **Engineering Lead** - [Pending]
- **QA Lead** - [Pending]

**Next Review Date**: 2026-04-15

---

**Remember**: Placeholders are NEVER acceptable in production APIs. When in doubt, return `null`. Honest APIs > "helpful" fake data. 🎯

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
