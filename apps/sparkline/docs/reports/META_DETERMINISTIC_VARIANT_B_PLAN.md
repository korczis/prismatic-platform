# META_DETERMINISTIC_VARIANT_B_PLAN

## Executive Summary

This plan addresses the semantic ambiguity of `meta.deterministic` WITHOUT changing the contract. The field must remain `true` (HARD invariant per line 36 in `contract_enforcer.ex`). Instead, we add explicit LLM usage visibility through warnings.

**Solution**: Add `interpretation_llm_used` warning when LLM interpretation succeeds, creating a tri-state semantic through warnings while preserving contract invariants.

## Evidence Audit - Current Interpretation Flow

### LLM Call Path
- **File**: `lib/sparkline/analysis/response_formatter.ex`
- **Function**: `generate_interpretation_with_warnings/5` (lines 244-284)
- **Line 248**: Checks `if interpret do` to determine LLM attempt
- **Line 262**: Calls `InterpretationLLM.interpret(core_analysis)`
- **Lines 263-264**: On success, returns LLM result with `initial_warnings` only
- **Lines 266-276**: On error, adds `interpretation_fallback` warning

### Template Fallback Path
- **Lines 279-281**: When `interpret == false`, uses template directly
- **Line 280**: Calls `generate_template_interpretation/4`
- **Line 281**: Returns with `initial_warnings` (no fallback warning added)

### Warning Assembly
- **Line 245**: `initial_warnings = collect_warnings(result, input)`
- **Line 269-273**: Creates `interpretation_fallback` warning on LLM failure
- **Line 276**: Concatenates warnings: `initial_warnings ++ [warning]`
- **Line 48**: Warnings passed to `build_meta(input, analysis_result, warnings)`

### Meta Building
- **File**: `lib/sparkline/analysis/response_formatter.ex`
- **Function**: `build_meta/3` (lines 367-387)
- **Line 377**: `deterministic: true,` (hardcoded)
- **Line 384**: `warnings: warnings,` (passes warnings to response)

## Root Cause Analysis

### Why meta.deterministic Cannot Be Changed

**Evidence**: `lib/sparkline/analysis/contract_enforcer.ex`
- **Line 36**: `{:meta_deterministic, :hard, "meta.deterministic must be true"}`
- **Enforcement**: HARD violation - response rejected if false
- **Lines 145-148**: Validation checks `meta["deterministic"] === true`

This is a contract invariant that cannot be violated without breaking the JWT Golden Contract.

### Why Absence of Success Signal Creates Ambiguity

Currently:
- Template used directly → No warning
- LLM failed → `interpretation_fallback` warning
- LLM succeeded → No warning

The absence of a warning in both template and LLM success cases creates ambiguity. We cannot distinguish between:
1. Template interpretation (interpret == false)
2. LLM interpretation success (interpret == true, LLM worked)

## Proposed Fix (Variant B)

### Design Principle
Add `interpretation_llm_used` warning ONLY when LLM interpretation succeeds. This creates explicit tri-state semantics through warnings while preserving `meta.deterministic = true`.

### Implementation Location
- **File**: `lib/sparkline/analysis/response_formatter.ex`
- **Function**: `generate_interpretation_with_warnings/5`
- **Specific Branch**: Lines 263-264 (LLM success case)

### Warning Structure
```elixir
%{
  code: "interpretation_llm_used",
  message: "LLM interpretation was used for this response",
  details: %{provider: "anthropic"}
}
```

### Semantic Tri-State
1. **Template Used**: No interpretation warnings
2. **LLM Success**: `interpretation_llm_used` warning present
3. **LLM Failure**: `interpretation_fallback` warning present

## Proposed Diffs (Design-Level)

### File: `lib/sparkline/analysis/response_formatter.ex`

**BEFORE** (lines 262-265):
```elixir
case InterpretationLLM.interpret(core_analysis) do
  {:ok, llm_interpretation} ->
    {llm_interpretation, initial_warnings}
```

**AFTER** (lines 262-270):
```elixir
case InterpretationLLM.interpret(core_analysis) do
  {:ok, llm_interpretation} ->
    llm_success_warning = %{
      code: "interpretation_llm_used",
      message: "LLM interpretation was used for this response",
      details: %{provider: "anthropic"}
    }
    {llm_interpretation, initial_warnings ++ [llm_success_warning]}
```

## Test Plan (Minimal)

### Test 1: Template Interpretation
- **File**: `test/sparkline/analysis/response_formatter_test.exs` (new file)
- **Test Name**: `"template interpretation adds no interpretation warnings"`
- **Setup**: Call `format_response(result, input, false)`
- **Assertion**: No warnings with code `"interpretation_llm_used"` or `"interpretation_fallback"`
- **Assertion**: `response.meta.deterministic == true`

### Test 2: LLM Success
- **File**: `test/sparkline/analysis/response_formatter_test.exs`
- **Test Name**: `"LLM success adds interpretation_llm_used warning"`
- **Setup**: Mock `InterpretationLLM.interpret/1` to return `{:ok, interpretation}`
- **Call**: `format_response(result, input, true)`
- **Assertion**: Warning with code `"interpretation_llm_used"` present
- **Assertion**: No warning with code `"interpretation_fallback"`
- **Assertion**: `response.meta.deterministic == true`

### Test 3: LLM Failure
- **File**: `test/sparkline/analysis/response_formatter_test.exs`
- **Test Name**: `"LLM failure adds interpretation_fallback warning"`
- **Setup**: Mock `InterpretationLLM.interpret/1` to return `{:error, :timeout}`
- **Call**: `format_response(result, input, true)`
- **Assertion**: Warning with code `"interpretation_fallback"` present
- **Assertion**: No warning with code `"interpretation_llm_used"`
- **Assertion**: `response.meta.deterministic == true`

### Test 4: Contract Preservation
- **File**: `test/sparkline/analysis/contract_enforcer_test.exs` (existing)
- **Test Name**: Existing tests should continue passing
- **Verification**: All contract tests pass with new warning

## Validation Checklist (Human Review)

To validate a JSON response:

### Scenario 1: Template Interpretation
- [ ] `meta.deterministic == true`
- [ ] No warning with code `"interpretation_llm_used"`
- [ ] No warning with code `"interpretation_fallback"`
- [ ] Interpretation text uses template patterns

### Scenario 2: LLM Interpretation Success
- [ ] `meta.deterministic == true`
- [ ] Warning present with code `"interpretation_llm_used"`
- [ ] No warning with code `"interpretation_fallback"`
- [ ] Interpretation text appears contextual/dynamic

### Scenario 3: LLM Interpretation Failure
- [ ] `meta.deterministic == true`
- [ ] No warning with code `"interpretation_llm_used"`
- [ ] Warning present with code `"interpretation_fallback"`
- [ ] Warning details include failure reason
- [ ] Interpretation text uses template patterns

### Contract Invariants (MUST NEVER CHANGE)
- [ ] `meta.deterministic` is always `true`
- [ ] Response passes `ContractEnforcer.enforce!/1`
- [ ] All existing fields maintain their structure
- [ ] No new top-level keys added

## Implementation Notes

1. **Minimal Change**: Only 5-7 lines added in one location
2. **Reuses Infrastructure**: Uses existing warning system
3. **Backward Compatible**: Adds information without breaking consumers
4. **Testable**: Clear tri-state semantics easy to verify
5. **No Contract Changes**: Preserves all invariants

## Risk Assessment

- **Low Risk**: Adding a warning is non-breaking
- **No Contract Risk**: `meta.deterministic` remains `true`
- **Clear Semantics**: Explicit signal for LLM usage
- **Easy Rollback**: Remove warning creation if issues

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
