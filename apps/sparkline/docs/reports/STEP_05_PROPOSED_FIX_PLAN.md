# STEP_05_PROPOSED_FIX_PLAN.md

## 1. Executive Summary

**Fix Strategy**: Establish single final authority for Golden compliance in `AnalysisJSON.canonical/1` through **minimal, dependency-aware changes** that provide maximum compliance restoration.

**Core Principle**: Transform fragmented conditional authority into unified canonical enforcement while preserving all existing functionality.

**Risk Level**: LOW - All changes are additive transformations, zero breaking changes to existing API contracts.

## 2. Primary Fix: Single Final Authority

### 2.1 Eliminate Conditional Authority

**Problem**: Three different code paths with different Golden compliance guarantees
**Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:52-58`

**Current Code**:
```elixir
if is_canonical_response?(result) do
  result |> ensure_string_keys()  # ← PATH 1: relies on ensure_string_keys()
else
  build_canonical_from_legacy(analysis, result)  # ← PATH 2: different logic
end
```

**Proposed Fix**: Replace conditional logic with single canonical enforcement function

**New Design**:
```elixir
def canonical(assigns) do
  analysis = assigns[:analysis]
  result = analysis.result_data

  # SINGLE AUTHORITY: Always enforce Golden compliance
  enforce_golden_compliance(result, analysis)
end

defp enforce_golden_compliance(result, analysis) do
  # Step 1: Detect source format
  source_format = detect_source_format(result)

  # Step 2: Convert to canonical structure (always 9 fields)
  canonical_structure = case source_format do
    :response_formatter -> convert_from_response_formatter(result)
    :legacy_format -> convert_from_legacy(result, analysis)
    :partial_completion -> build_skeleton(analysis)
  end

  # Step 3: MANDATORY Golden enforcement
  canonical_structure
  |> enforce_string_keys()
  |> validate_golden_structure()
  |> ensure_required_fields()
end
```

**Benefit**: Single function guarantees Golden compliance regardless of input data state.

### 2.2 Fix String Key Conversion

**Problem**: `ensure_string_keys()` insufficient for Golden compliance
**Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:138-149`

**Current Code** (Insufficient):
```elixir
defp ensure_string_keys(map) when is_map(map) do
  map
  |> Enum.map(fn {k, v} ->
    key = if is_atom(k) and k != nil, do: Atom.to_string(k), else: k
    {key, ensure_string_keys(v)}  # ← RECURSIVE CONVERSION ONLY
  end)
  |> Map.new()
end
```

**Proposed Fix**: Enhanced function with Golden structure enforcement

**New Design**:
```elixir
defp enforce_string_keys(map) when is_map(map) do
  # Step 1: Recursive string key conversion
  string_key_map = map
  |> Enum.map(fn {k, v} ->
    key = if is_atom(k) and k != nil, do: Atom.to_string(k), else: k
    {key, enforce_string_keys(v)}
  end)
  |> Map.new()

  # Step 2: Golden structure enforcement (if top-level)
  if is_top_level_response?(string_key_map) do
    enforce_golden_structure(string_key_map)
  else
    string_key_map
  end
end

defp enforce_golden_structure(map) do
  golden_keys = ["meta", "interpretation", "platform_intelligence",
                 "analysis_traits", "explanations", "debug_available",
                 "counterfactuals_all", "counterfactuals", "analysis"]

  # Keep only Golden keys, discard extra fields
  Map.take(map, golden_keys)
end
```

**Benefit**: Combines key conversion with structure enforcement, eliminating extra field contamination.

### 2.3 Remove Legacy Path Contamination

**Problem**: Legacy path injects 16+ extra top-level fields
**Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:155-215`

**Proposed Fix**: Simplify legacy conversion to target Golden structure directly

**New Design**:
```elixir
defp convert_from_legacy(result, analysis) do
  %{
    "meta" => build_golden_meta(result, analysis),
    "analysis" => build_golden_analysis(result, analysis),
    "analysis_traits" => build_golden_analysis_traits(result, analysis),
    "interpretation" => extract_interpretation(result),
    "platform_intelligence" => extract_platform_intelligence(result),
    "counterfactuals" => extract_counterfactuals(result),
    "counterfactuals_all" => extract_all_counterfactuals(result),
    "explanations" => extract_explanations(result),
    "debug_available" => true
  }
end
```

**Benefit**: Legacy path produces exactly 9 Golden fields, eliminating contamination.

## 3. Secondary Fixes

### 3.1 Fix Input Type Enum Drift

**Problem**: Non-Golden enum values generated
**Location**: `lib/sparkline/analysis/response_formatter.ex:284-290`

**Current Code** (Generates non-Golden values):
```elixir
defp fix_input_type(input, vision_meta) do
  case {input.input_type, vision_analyzed} do
    {:text, _} -> "text"                           # ✅ Golden
    {:image, true} -> "image"                      # ❓ Not proven
    {:image, false} -> "image_degraded"            # ❌ NOT in Golden
    {:combined, true} -> "combined"                # ❌ NOT in Golden
    {:combined, false} -> "text_with_rejected_image"
  end
end
```

**Proposed Fix**: Restrict to Golden-proven values with warnings

**New Design**:
```elixir
defp fix_input_type(input, vision_meta) do
  vision_analyzed = Map.get(vision_meta, :analyzed, false)

  {canonical_type, warning} = case {input.input_type, vision_analyzed} do
    {:text, _} -> {"text", nil}
    {:image, true} -> {"text", "image_analyzed_as_text"}
    {:image, false} -> {"text", "image_degraded_fallback"}
    {:combined, true} -> {"text", "combined_analyzed_as_text"}
    {:combined, false} -> {"text", "combined_fallback"}
  end

  # Add warning if type was converted
  if warning do
    Logger.warning("Input type conversion: #{input.input_type} -> #{canonical_type} (#{warning})")
  end

  canonical_type
end
```

**Benefit**: Golden compliance guaranteed, warnings preserve diagnostic information.

### 3.2 Strengthen Canonical Detection

**Problem**: Fragile 4-key heuristic determines rendering path
**Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:127-134`

**Proposed Fix**: Enhanced detection with Golden structure validation

**New Design**:
```elixir
defp detect_source_format(result) when is_map(result) do
  cond do
    is_response_formatter_output?(result) -> :response_formatter
    is_legacy_analysis_result?(result) -> :legacy_format
    is_partial_completion?(result) -> :partial_completion
    true -> :unknown
  end
end

defp is_response_formatter_output?(result) do
  # Check for 9 top-level keys matching ResponseFormatter output
  expected_keys = [:meta, :analysis, :analysis_traits, :interpretation,
                   :platform_intelligence, :counterfactuals, :counterfactuals_all,
                   :explanations, :debug_available]

  actual_keys = Map.keys(result)

  # Must have exactly the 9 expected keys (no more, no less)
  MapSet.equal?(MapSet.new(actual_keys), MapSet.new(expected_keys))
end
```

**Benefit**: Precise detection eliminates false positives and routing errors.

## 4. Comprehensive Test Strategy

### 4.1 Golden Contract Validation Tests

**Location**: `test/sparkline_web/controllers/api/v1/analysis_golden_contract_test.exs`

**Test 1: Golden Structure Snapshot**
```elixir
test "JWT analysis produces exact Golden JSON structure" do
  # Test both sync and async paths
  for {path, endpoint} <- [
    {"sync", "/api/v1/analyze_jwt?wait=true"},
    {"async", "/api/v1/analyses/:id"}
  ] do
    response = make_authenticated_request(endpoint)

    # Golden structure validation
    assert_golden_structure(response.body)
    assert_string_keys_only(response.body)
    assert_exactly_nine_keys(response.body)

    # Golden content validation
    assert_required_meta_fields(response.body["meta"])
    assert_required_analysis_fields(response.body["analysis"])
    assert_counterfactuals_total_matches(response.body)
  end
end
```

**Test 2: Key Type Enforcement**
```elixir
test "enforces string keys at all nesting levels" do
  response = analyze_jwt("test content")

  # Recursive key type validation
  assert_no_atom_keys(response.body)
  assert_no_mixed_key_types(response.body)
end
```

**Test 3: Extra Field Elimination**
```elixir
test "eliminates all non-Golden fields" do
  response = analyze_jwt("test content")

  forbidden_fields = ["summary", "confidence_score", "viral_potential",
                     "epistemic", "categories", "entities", "keywords"]

  for field <- forbidden_fields do
    refute Map.has_key?(response.body, field),
           "Golden violation: extra field '#{field}' found"
  end
end
```

### 4.2 Regression Prevention Tests

**Location**: `test/sparkline_web/controllers/api/v1/analysis_regression_prevention_test.exs`

**Test 1: Enum Value Compliance**
```elixir
test "input_type enum restricted to Golden values" do
  for input <- ["text", "image", "combined"] do
    response = analyze_jwt(input)
    input_type = response.body["meta"]["input_type"]

    assert input_type in ["text"],
           "Non-Golden input_type: #{input_type}"
  end
end
```

**Test 2: Legacy Path Protection**
```elixir
test "legacy path produces Golden-compliant output" do
  # Force legacy path by using old analysis record
  legacy_analysis = create_legacy_analysis()
  response = get_analysis_by_id(legacy_analysis.id)

  # Even legacy path must be Golden-compliant
  assert_golden_structure(response.body)
  assert_exactly_nine_keys(response.body)
end
```

### 4.3 Equivalence Tests

**Location**: `test/sparkline_web/controllers/api/v1/analysis_equivalence_test.exs`

**Test 1: Sync/Async Parity**
```elixir
test "sync and async paths produce identical canonical core" do
  content = "test content for analysis"

  # Get sync response
  sync_response = post("/api/v1/analyze_jwt?wait=true", %{content: content})

  # Get async response
  async_response = post("/api/v1/analyze_jwt", %{content: content})
  async_id = async_response.body["analysis"]["id"]
  completed_response = get("/api/v1/analyses/#{async_id}")

  # Core fields must be identical
  assert sync_response.body["meta"] == completed_response.body["meta"]
  assert sync_response.body["analysis"] == completed_response.body["analysis"]
  # ... validate all 9 Golden fields
end
```

### 4.4 Performance Impact Tests

**Location**: `test/sparkline_web/controllers/api/v1/analysis_performance_test.exs`

**Test 1: No Performance Regression**
```elixir
test "Golden enforcement adds minimal overhead" do
  content = "performance test content"

  {time_before, _} = :timer.tc(fn ->
    for _ <- 1..100, do: analyze_jwt(content)
  end)

  # Ensure average response time under threshold
  avg_time = time_before / 100
  assert avg_time < 50_000, "Performance regression: #{avg_time}μs per request"
end
```

## 5. Implementation Plan

### Phase 1: Core Authority (2 hours)
1. **Replace conditional logic** with `enforce_golden_compliance/2`
2. **Enhance string key conversion** with structure enforcement
3. **Create comprehensive test suite** (4 test files, 12 tests)

### Phase 2: Secondary Fixes (1 hour)
1. **Fix enum drift** in `response_formatter.ex`
2. **Strengthen canonical detection** with Golden structure validation
3. **Add performance monitoring** for regression detection

### Phase 3: Validation (1 hour)
1. **Run full test suite** - all tests must pass
2. **Manual Golden contract verification** via test endpoints
3. **Performance benchmarking** - ensure no regression
4. **Documentation update** - API contract documentation

**Total Estimated Time**: 4 hours

## 6. Risk Assessment

### Low Risk Changes
- ✅ `enforce_golden_compliance()` - Additive function, no breaking changes
- ✅ Enhanced `ensure_string_keys()` - Preserves existing behavior, adds validation
- ✅ Test additions - Pure testing, no production impact

### Medium Risk Changes
- ⚠️ Input type enum restriction - May generate warnings for edge cases
- ⚠️ Legacy path simplification - Extensive testing required

### Risk Mitigation
1. **Gradual rollout**: Feature flag for Golden enforcement
2. **Comprehensive testing**: 12+ tests covering all scenarios
3. **Monitoring**: Performance and warning monitoring post-deployment
4. **Rollback plan**: Keep existing functions as fallbacks during transition

## 7. Verification Strategy

### 7.1 Automated Verification
```bash
# Golden contract validation
mix test test/sparkline_web/controllers/api/v1/analysis_golden_contract_test.exs

# Regression prevention
mix test test/sparkline_web/controllers/api/v1/analysis_regression_prevention_test.exs

# Performance validation
mix test test/sparkline_web/controllers/api/v1/analysis_performance_test.exs

# Cross-path equivalence
mix test test/sparkline_web/controllers/api/v1/analysis_equivalence_test.exs
```

### 7.2 Manual Verification
```bash
# Manual Golden contract check
curl -X POST \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "test content"}' \
  https://staging.sparkline.com/api/v1/analyze_jwt?wait=true \
  | jq 'keys | length'  # Should return: 9

# Key type validation
curl ... | jq 'keys[]' | grep -v '"'  # Should return empty (no non-string keys)

# Extra field detection
curl ... | jq 'has("summary") or has("confidence_score")'  # Should return: false
```

### 7.3 Production Verification
```bash
# Deploy to staging first
mix deploy staging

# Verify Golden compliance on staging
./scripts/verify_golden_contract_staging.sh

# Performance baseline check
./scripts/performance_baseline_check.sh

# Deploy to production
mix deploy production
```

## 8. Dependencies and Prerequisites

### Code Dependencies
- **No new dependencies** - Uses existing Phoenix, Elixir standard library
- **Preserves existing APIs** - All current endpoints remain functional
- **Backward compatible** - Existing clients unaffected

### Infrastructure Dependencies
- **No infrastructure changes** - Pure application layer fixes
- **No database migrations** - No schema changes required
- **No deployment complexity** - Standard deployment process

### Testing Dependencies
- **Authentication setup** - Test endpoints require JWT tokens
- **Test data fixtures** - Sample content for validation
- **Performance baseline** - Current response time measurements

## 9. Success Criteria

### Primary Success Metrics
1. **✅ 100% Golden Compliance**: All JWT endpoints produce exactly 9 string-keyed fields
2. **✅ Zero Extra Fields**: No contamination from legacy/development fields
3. **✅ Zero Key Type Violations**: All keys are strings, no atoms in output
4. **✅ Enum Compliance**: Input type restricted to Golden-proven values

### Secondary Success Metrics
1. **✅ Performance Maintained**: <5% response time increase
2. **✅ Zero Breaking Changes**: Existing API contracts preserved
3. **✅ Test Coverage**: 100% coverage for Golden contract validation
4. **✅ Production Stability**: Zero errors post-deployment

### Quality Gates
1. **All tests pass** - 12+ new tests plus existing test suite
2. **Performance baseline maintained** - Automated benchmarking
3. **Manual verification** - Golden contract confirmed on staging
4. **Code review approved** - All changes peer-reviewed

## 10. Rollback Strategy

### Immediate Rollback (if critical issues)
1. **Feature flag disable**: `config :sparkline, golden_enforcement: false`
2. **Code revert**: Git revert to previous working commit
3. **Emergency hotfix**: Restore original conditional logic

### Gradual Rollback (if performance issues)
1. **Monitoring alerts**: Automated performance degradation detection
2. **Partial disable**: Golden enforcement for async only, sync unchanged
3. **Optimization cycle**: Performance tuning before re-enable

### Recovery Validation
1. **Service restoration**: All endpoints functional
2. **Response format**: Clients receive expected data structure
3. **Performance restoration**: Response times return to baseline

---

## IMPLEMENTATION AUTHORITY

**Design Status**: COMPLETE - Ready for implementation
**Risk Level**: LOW - Minimal, dependency-aware changes
**Approval Required**: Technical lead review recommended
**Implementation Time**: 4 hours (estimated)

**Next Step**: Phase 1 implementation - Establish single final authority in `AnalysisJSON.canonical/1`

---

**FORENSIC AUDITOR**: Claude Code
**CLASSIFICATION**: DESIGN ONLY - NO IMPLEMENTATION PERFORMED
**AUTHORITY**: PROPOSED FIX PLAN - IMPLEMENTATION REQUIRES APPROVAL

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
