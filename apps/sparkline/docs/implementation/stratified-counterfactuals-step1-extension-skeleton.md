# STRATIFIED COUNTERFACTUALS - STEP 1: EXTENSION SKELETON

**Generated**: 2026-01-19
**Phase**: Implementation Step 1
**Status**: Extension skeleton + feature flag + regression protection
**Scope**: Minimal implementation to prove zero regression and safe rollout

---

## 1. Scope of Step 1

### What is Added in This Step

**Single Minimal Addition**: `extensions.counterfactuals` field containing only skeleton metadata when feature flag is enabled.

**Specific Changes**:
- New function `add_stratified_counterfactuals_extension/3` in `analysis_json.ex`
- Environment variable feature flag `STRATIFIED_COUNTERFACTUALS` with proper read logic
- Extension added at line 52 in `canonical/1` function after existing extension processing
- Basic skeleton JSON structure with version and enabled status only

**Integration Points**:
- Follows exact same pattern as existing `add_decision_layer_extension/3` function
- Uses same extension merge logic as decision layer
- Respects existing golden field compliance

### What is Explicitly NOT Added Yet

**Stratification Logic**: No tier assignment, no signal processing, no counterfactual computation
**Content Generation**: No analysis of traits, platform gates, or existing counterfactuals
**Complex JSON Structure**: No tier_1/tier_2/tier_3 arrays, no debug sections
**Algorithm Implementation**: No ranking, filtering, or deduplication logic

**Unchanged Systems**:
- Core analysis engine remains untouched
- Existing counterfactual generation unchanged
- All existing fields and their values preserved
- Response formatting and golden compliance unchanged

### Why This Step is Intentionally Minimal

**Risk Mitigation**: Proves extension infrastructure works without algorithm complexity
**Regression Safety**: Minimal code change reduces chance of unintended side effects
**Debugging Clarity**: Simple skeleton makes flag behavior immediately visible
**Rollback Speed**: Minimal implementation enables fastest possible rollback
**Validation Focus**: All effort concentrated on proving JSON integrity and flag behavior

This step exists solely to establish that we can add extensions safely without any behavioral changes.

---

## 2. Extension Skeleton Contract

### JSON Structure When Enabled

**When `STRATIFIED_COUNTERFACTUALS=true`**:
```json
{
  "meta": { /* existing meta unchanged */ },
  "analysis": { /* existing analysis unchanged */ },
  "analysis_traits": { /* existing traits unchanged */ },
  "platform_intelligence": { /* existing platform_intelligence unchanged */ },
  "interpretation": { /* existing interpretation unchanged */ },
  "counterfactuals": [ /* existing counterfactuals unchanged */ ],
  "counterfactuals_all": [ /* existing counterfactuals_all unchanged */ ],
  "explanations": { /* existing explanations unchanged */ },
  "debug_available": false,
  "extensions": {
    "decision_layer": { /* existing decision_layer if enabled */ },
    "counterfactuals": {
      "version": "v1",
      "enabled": true,
      "status": "skeleton_only",
      "message": "Stratified counterfactuals extension active - skeleton implementation"
    }
  }
}
```

### JSON Structure When Disabled

**When `STRATIFIED_COUNTERFACTUALS=false` or unset**:
```json
{
  "meta": { /* existing meta unchanged */ },
  "analysis": { /* existing analysis unchanged */ },
  "analysis_traits": { /* existing traits unchanged */ },
  "platform_intelligence": { /* existing platform_intelligence unchanged */ },
  "interpretation": { /* existing interpretation unchanged */ },
  "counterfactuals": [ /* existing counterfactuals unchanged */ ],
  "counterfactuals_all": [ /* existing counterfactuals unchanged */ ],
  "explanations": { /* existing explanations unchanged */ },
  "debug_available": false,
  "extensions": {
    "decision_layer": { /* existing decision_layer if enabled */ }
    /* NO counterfactuals key - completely omitted */
  }
}
```

### Skeleton Fields Specification

**version**: `"v1"` - Fixed string for this implementation phase
**enabled**: `true` - Always true when extension is present (redundant but explicit)
**status**: `"skeleton_only"` - Clear indicator this is not full implementation
**message**: Descriptive text explaining current implementation state

### Omission Rules

**Critical Behavior**: When feature flag is disabled, `extensions.counterfactuals` key is **completely absent** from JSON response, not set to `null`, not set to `{}`.

**Extension Object Behavior**:
- If other extensions exist (e.g., `decision_layer`), `extensions` object contains only those
- If no extensions enabled, `extensions` object may be absent entirely
- Extension skeleton never affects presence/absence of `extensions` object itself

---

## 3. Feature Flag Wiring

### Flag Definition

**Name**: `STRATIFIED_COUNTERFACTUALS`
**Type**: Environment Variable
**Read Location**: `analysis_json.ex` - new function `stratified_counterfactuals_enabled?/0`

### Flag Reading Implementation

**Function Location**: Add to `analysis_json.ex` after existing extension helper functions

**Implementation Pattern**:
```elixir
defp stratified_counterfactuals_enabled?() do
  System.get_env("STRATIFIED_COUNTERFACTUALS") == "true"
end
```

**Reading Behavior**:
- Environment variable read on every request (no caching)
- Only string `"true"` enables extension
- Any other value (`"false"`, `"1"`, `null`, unset) disables extension
- Case sensitive: `"True"` or `"TRUE"` will not enable

### Default Value

**Default State**: **DISABLED**
- Fresh deployments: extension disabled
- Local development: extension disabled unless explicitly set
- Staging: extension disabled until explicitly enabled
- Production: extension disabled until explicitly enabled

### Runtime Toggle Mechanism

**Enable Extension**:
```bash
export STRATIFIED_COUNTERFACTUALS=true
```

**Disable Extension**:
```bash
export STRATIFIED_COUNTERFACTUALS=false
# or
unset STRATIFIED_COUNTERFACTUALS
```

**No Application Restart Required**: Changes take effect immediately on next request.

### Integration Point

**Location**: `analysis_json.ex`, `canonical/1` function at line 52
**Call Pattern**: After `add_decision_layer_extension/3` call
**Implementation**:
```elixir
# Line 52 in canonical/1 function
response_with_extensions = base_response
  |> add_decision_layer_extension(analysis, assigns)
  |> add_stratified_counterfactuals_extension(analysis, assigns)
```

### Flag Verification

**Manual Verification Commands**:
```bash
# Check current flag state
echo $STRATIFIED_COUNTERFACTUALS

# Verify flag is read correctly
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -d '{"content":"test","platform":"x"}' | jq '.extensions.counterfactuals'

# Should return extension object when enabled, null when disabled
```

---

## 4. JSON Integrity Guarantee (Critical)

### Automated Test Strategy

**Test File**: `test/sparkline_web/controllers/api/v1/analysis_json_test.exs`
**New Test Module**: `describe "stratified counterfactuals extension skeleton"`

### Primary Regression Test

**Test Name**: `test "existing JSON identical when extension disabled"`
**Purpose**: Prove existing response payload unchanged when flag disabled

**Test Logic**:
1. Create completed analysis with full data (traits, gates, counterfactuals)
2. Ensure `STRATIFIED_COUNTERFACTUALS` unset or false
3. Generate canonical JSON response
4. Compare with known golden baseline
5. Assert byte-for-byte identical match

### Extension Isolation Test

**Test Name**: `test "only extensions.counterfactuals differs when enabled"`
**Purpose**: Prove extension addition doesn't affect existing fields

**Test Logic**:
1. Generate response with extension disabled → `baseline_response`
2. Generate response with extension enabled → `extended_response`
3. Extract `extensions.counterfactuals` from extended response
4. Remove `extensions.counterfactuals` from extended response
5. Assert modified extended response equals baseline response
6. Assert extracted extension has correct skeleton structure

### Determinism Validation Test

**Test Name**: `test "skeleton extension deterministic across requests"`
**Purpose**: Prove extension doesn't introduce randomness

**Test Logic**:
1. Enable extension flag
2. Generate response for identical input → `response_1`
3. Generate response for identical input → `response_2`
4. Assert `response_1["extensions"]["counterfactuals"] == response_2["extensions"]["counterfactuals"]`

### Snapshot Strategy

**Golden Files**:
- `test/fixtures/golden_responses/baseline_step1_disabled.json` - Response with extension disabled
- `test/fixtures/golden_responses/step1_skeleton_enabled.json` - Response with skeleton extension

**Snapshot Validation**:
- Tests compare actual responses against committed golden files
- Any deviation from golden files = test failure
- Golden files updated only when intentional changes made

### Diff Validation Rules

**Allowed Differences** (when extension enabled vs disabled):
- Presence of `extensions.counterfactuals` key with skeleton content
- If `extensions` object was absent, it may now be present

**Forbidden Differences**:
- Any change to existing field values
- Any change to field ordering
- Any change to nested object structures
- Any change to array contents or ordering
- Changes to `extensions.decision_layer` or other existing extensions

### Failure Conditions

**Test MUST FAIL if**:
- Any existing field value changes
- Extension appears when flag disabled
- Extension structure doesn't match skeleton contract
- Extension contains non-skeleton fields (tiers, debug, etc.)
- Response includes any stratification logic or processing
- Performance degradation >10ms

---

## 5. Determinism & Safety

### Determinism Guarantees

**Static Skeleton**: Extension contains only hardcoded values (version, status, message)
**No Analysis Dependencies**: Skeleton doesn't read traits, gates, or counterfactuals
**No External State**: No database calls, no external API calls, no time-dependent values
**Identical Inputs → Identical Outputs**: Same analysis always produces same skeleton extension

### State Safety

**No Hidden State**: Extension function is pure, no module attributes or process state
**No Side Effects**: No logging, no metrics, no database writes beyond existing functionality
**No External Dependencies**: Uses only existing analysis data and environment variables
**Stateless Implementation**: Each request processes extension independently

### Ordering Preservation

**Field Ordering**: Extension added after existing fields, preserves existing order
**Array Ordering**: No arrays in skeleton extension, no ordering changes to existing arrays
**Object Key Ordering**: Uses existing Map merge patterns, maintains JSON key stability

### Error Safety

**Graceful Failure**: If extension function fails, system continues without extension
**No Breaking Changes**: Extension failure never prevents existing response generation
**Silent Degradation**: Missing extension treated as disabled flag, not system failure

---

## 6. Verification Checklist

### Pre-Deployment Verification

**Local Testing**:
- [ ] All existing tests pass without modification
- [ ] New skeleton tests pass (disabled, enabled, determinism)
- [ ] Flag toggle works: disabled → enabled → disabled
- [ ] Extension structure matches exact skeleton contract
- [ ] No performance regression in response times

**Code Review Checklist**:
- [ ] Extension follows exact same pattern as `decision_layer`
- [ ] Feature flag reading implemented correctly
- [ ] No stratification logic included
- [ ] Error handling preserves existing behavior
- [ ] Function placement and naming consistent

### Staging Verification Steps

**Step 1: Deploy with Extension Disabled**
```bash
# Deploy to staging
fly deploy --app sparkline-staging

# Verify extension disabled by default
export STRATIFIED_COUNTERFACTUALS=false
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $(curl -s https://api.viral.expert/api/v1/staging/mint_token | jq -r .jwt_token)" \
  -H "Content-Type: application/json" \
  -d '{"content":"Test content","platform":"x"}' > baseline_response.json

# Verify no extension present
jq '.extensions.counterfactuals' baseline_response.json  # Should return null
```

**Step 2: Enable Extension and Verify Skeleton**
```bash
# Enable extension
export STRATIFIED_COUNTERFACTUALS=true

# Get response with extension
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $(curl -s https://api.viral.expert/api/v1/staging/mint_token | jq -r .jwt_token)" \
  -H "Content-Type: application/json" \
  -d '{"content":"Test content","platform":"x"}' > extended_response.json

# Verify skeleton structure
jq '.extensions.counterfactuals' extended_response.json
# Should return: {"version": "v1", "enabled": true, "status": "skeleton_only", "message": "..."}
```

**Step 3: A/B Comparison**
```bash
# Remove extension from extended response
jq 'del(.extensions.counterfactuals)' extended_response.json > extended_without_cf.json

# Compare baseline with modified extended
diff baseline_response.json extended_without_cf.json
# Should return: no differences (empty output)
```

### Swagger UI Inspection

**Manual Verification**:
1. Navigate to `https://api.viral.expert/docs`
2. Use `POST /api/v1/analyze_jwt` endpoint
3. Submit test request with JWT from staging mint endpoint
4. With extension disabled: verify no `extensions.counterfactuals` in response
5. With extension enabled: verify skeleton structure present
6. Verify all existing fields unchanged between disabled/enabled states

### Performance Validation

**Response Time Monitoring**:
```bash
# Measure baseline response time
time curl -X POST https://api.viral.expert/api/v1/analyze_jwt [...]

# Enable extension and measure
export STRATIFIED_COUNTERFACTUALS=true
time curl -X POST https://api.viral.expert/api/v1/analyze_jwt [...]

# Difference should be <10ms
```

---

## 7. Rollback Procedure

### Instant Rollback (No Code Deployment)

**Action**: Disable feature flag
```bash
# On all servers simultaneously
export STRATIFIED_COUNTERFACTUALS=false
# or
unset STRATIFIED_COUNTERFACTUALS
```

**Expected Behavior After Rollback**:
- `extensions.counterfactuals` key immediately disappears from all responses
- All existing functionality continues unchanged
- Response JSON returns to exact pre-Step-1 state
- No application restart required
- No data loss or corruption

### Rollback Verification

**Immediate Verification**:
```bash
# Test API endpoint after rollback
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -d '{"content":"test","platform":"x"}' | jq '.extensions.counterfactuals'

# Should return: null (key absent)
```

**Complete Verification**: Run same checklist as pre-deployment with extension disabled

### Emergency Rollback for Code Issues

**If Code Changes Cause Problems**:
1. **Primary**: Disable flag immediately (instant mitigation)
2. **Secondary**: Revert code deployment to previous version
3. **Verification**: Confirm system returns to pre-Step-1 state

**Rollback Safety Proof**:
- Feature flag provides instant disable without deployment
- Code changes are add-only, removing them cannot break existing functionality
- Extension follows proven pattern used by existing `decision_layer`
- All changes isolated to single function with no external dependencies

---

## 8. Exit Criteria for Step 1

### Required Evidence for Completion

**Functional Verification**:
- [ ] Extension skeleton appears when flag enabled
- [ ] Extension completely absent when flag disabled
- [ ] Skeleton structure matches exact contract specification
- [ ] Feature flag toggle works without application restart
- [ ] All existing functionality unchanged in both states

**Regression Testing**:
- [ ] All existing test suite passes (100% pass rate)
- [ ] New skeleton tests pass (disabled, enabled, determinism)
- [ ] Golden file comparison shows only expected differences
- [ ] Performance regression <10ms confirmed via benchmarking
- [ ] Memory usage unchanged confirmed via profiling

**Production Readiness**:
- [ ] Staging deployment successful with A/B verification
- [ ] Manual Swagger UI verification completed
- [ ] Rollback procedure tested and confirmed effective
- [ ] Code review completed with focus on extension isolation
- [ ] Documentation updated with Step 1 implementation details

### Specific Test Evidence

**JSON Integrity Tests**:
- `test "existing JSON identical when extension disabled"` ✅ PASS
- `test "only extensions.counterfactuals differs when enabled"` ✅ PASS
- `test "skeleton extension deterministic across requests"` ✅ PASS

**Golden File Validation**:
- Baseline response matches committed golden file exactly
- Extended response differs only by presence of skeleton extension
- Skeleton content matches specification exactly

### Step 2 Readiness Criteria

**Before Proceeding to Step 2**:
- All Step 1 exit criteria met
- Extension infrastructure proven stable in staging for 24+ hours
- No unexpected behavior or edge cases discovered
- Performance benchmarks within acceptable ranges
- Team confidence in rollback procedures

**What Must Be True**:
- Feature flag behavior is deterministic and reliable
- JSON integrity is mathematically proven via automated tests
- Extension pattern is established and ready for content addition
- No existing functionality has regressed in any measurable way

---

**Step 1 complete when extension skeleton is present, feature-flagged, and JSON integrity is proven unchanged.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
