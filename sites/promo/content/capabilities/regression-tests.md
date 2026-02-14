+++
title = "Regression Testing"
weight = 6
[extra]
icon = "refresh"
color = "emerald"
description = "Every bug fix includes a regression test that would have caught it"
+++

## Overview

The Mandatory [Regression Test](@/glossary/regression-test.md) [Protocol](@/glossary/protocol.md) ensures that every bug fixed is a bug that can never return. No exception, no bypass - every fix includes the test that would have prevented it.

## Protocol Requirements

### Before Fixing

1. **Identify root cause** - Understand exactly why the bug occurred
2. **Document failure mode** - Describe how the bug manifests
3. **Design regression test** - Create test that catches this specific bug

### During Fix

1. **Write regression test first** - Test must fail with unfixed code
2. **Verify test fails** - Proves the test is valid
3. **Apply the fix** - Implement the solution
4. **Verify test passes** - Proves the fix works

### After Fix

1. **Run full test suite** - No other tests broken
2. **Document in commit** - Include test reference
3. **Report completion** - Generate regression report

## Mandatory Report Format

```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [brief description]
Root Cause: [what caused the bug]
Test Added: [test file path and test name]
Validation: ✅ Test fails before fix, passes after fix
Coverage: [what scenarios the test covers]
```

## Test Requirements

| Type | Requirement |
|------|-------------|
| **Unit Test** | Isolated test for the specific fix |
| **Integration Test** | If fix spans modules |
| **Property Test** | If fix involves edge cases |
| **E2E Test** | If fix affects user flow |

## Example

```elixir
# The bug: Empty list caused crash
# The fix: Handle empty case

defmodule RegressionsTest do
  describe "fix: handle empty asset list (#1234)" do
    test "returns empty result for empty input" do
      # This test would have caught the bug
      assert {:ok, []} = AssetProcessor.process([])
    end

    test "does not crash on nil input" do
      assert {:error, :invalid_input} = AssetProcessor.process(nil)
    end
  end
end
```

## Enforcement

| Violation | Consequence |
|-----------|-------------|
| Fix without test | ❌ BLOCKED - Commit rejected |
| Test doesn't fail first | ❌ BLOCKED - Invalid test |
| Missing report | ⚠️ WARNING - Report required |

## Commands

| Command | Purpose |
|---------|---------|
| `/regression-add` | Create regression test template |
| `/regression-validate` | Verify test validity |
