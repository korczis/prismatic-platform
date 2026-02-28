# STRATIFIED COUNTERFACTUALS EXTENSION - PRODUCTION READINESS REPORT

**Generated**: 2026-01-19
**Phase**: Implementation Design (Continuing Work)
**Status**: Production-ready contract definition and rollout strategy
**Scope**: Add-only extension with zero regression risk

---

## 1. Scope of This Iteration

### What EXACTLY is Being Added

**Single Addition**: `extensions.counterfactuals` field to existing JSON response structure when feature flag is enabled.

**Specific Changes**:
- New function `add_stratified_counterfactuals_extension/3` in `analysis_json.ex` (following existing `add_decision_layer_extension/3` pattern)
- Environment variable feature flag `STRATIFIED_COUNTERFACTUALS`
- Post-processing stratification logic that reads existing JSON fields and computes tiered counterfactuals
- Extension added at line 52 in `canonical/1` function after golden compliance enforcement

### What is Explicitly NOT Being Changed

**Existing Fields (Guaranteed Identical)**:
- `meta` - metadata remains unchanged
- `analysis` - core analysis results unchanged
- `analysis_traits` - psychological trait scores unchanged
- `platform_intelligence` - platform gates and decision logic unchanged
- `interpretation` - interpretation text unchanged
- `counterfactuals` - existing counterfactual array unchanged
- `counterfactuals_all` - extended counterfactual array unchanged
- `explanations` - explanation objects unchanged
- `debug_available` - debug availability flag unchanged
- `extensions.decision_layer` - existing extension unchanged

**Existing Logic (No Modifications)**:
- Core analysis engine pipeline
- Canonical decision computation (`analysis.decision`)
- Trait scoring algorithms
- Platform gate probability calculations
- Counterfactual generation in `CounterfactualEngine`
- Response formatting in `ResponseFormatter`

### Why This Step is Safe and Reversible

**Safety Guarantees**:
1. **Add-only principle**: No existing data structures modified
2. **Feature flag control**: Instant disable without code deployment
3. **Post-processing approach**: Runs after all existing logic completes
4. **Extension pattern**: Proven architecture used by `decision_layer`
5. **Golden compliance**: Extension added after existing field validation

**Reversibility**:
- Set `STRATIFIED_COUNTERFACTUALS=false` → extension immediately disappears
- Remove feature flag code → system returns to exact previous state
- No database migrations, no schema changes, no data corruption risk

---

## 2. Extension Contract (Final, Stable)

### Complete JSON Structure

**When Enabled** (`STRATIFIED_COUNTERFACTUALS=true`):
```json
{
  "extensions": {
    "decision_layer": { /* existing decision_layer if enabled */ },
    "counterfactuals": {
      "version": "v1",
      "generation_method": "post_processing_stratified",
      "stratified": {
        "tier_1": [
          {
            "id": "t1_format_bullet_points",
            "description": "Add bullet points for improved readability",
            "category": "structural",
            "tier": 1,
            "confidence": 0.85,
            "effort": "low",
            "impact": "medium",
            "canonical_compliant": true,
            "implementation": "Convert key points to • bullet format",
            "source_signals": null
          }
        ],
        "tier_2": [
          {
            "id": "t2_expertise_authority",
            "description": "Strengthen expertise through authoritative sources",
            "category": "trait_based",
            "tier": 2,
            "confidence": 0.78,
            "effort": "medium",
            "impact": "high",
            "canonical_compliant": true,
            "implementation": "Reference industry reports or recognized authorities",
            "source_signals": {
              "type": "trait",
              "trait_name": "expertise_demonstration",
              "current_score": 0.62,
              "target_score": 0.78,
              "improvement_delta": 0.16
            }
          }
        ],
        "tier_3": [
          {
            "id": "t3_audience_pivot_entrepreneurial",
            "description": "Reframe for entrepreneurial audience",
            "category": "transformational",
            "tier": 3,
            "confidence": 0.65,
            "effort": "high",
            "impact": "high",
            "canonical_compliant": true,
            "implementation": "Focus on business model and startup ecosystem relevance",
            "source_signals": null
          }
        ],
        "summary": {
          "total_counterfactuals": 7,
          "tier_distribution": {"tier_1": 3, "tier_2": 3, "tier_3": 1},
          "categories_covered": ["structural", "trait_based", "platform_strategic", "transformational"],
          "canonical_decision": "revise_content",
          "language_compliance": "enforced"
        }
      },
      "debug": {
        "enabled": true,
        "signal_sources": {
          "traits_analyzed": ["expertise_demonstration", "authority_signals", "resilience_display"],
          "platform_gates_analyzed": ["linkedin_professional", "twitter_engagement"],
          "psychological_triggers": ["social_proof", "authority"]
        },
        "filtering_applied": {
          "canonical_language_filter": true,
          "semantic_deduplication": {"threshold": 0.70, "removed": 2},
          "diversity_enforcement": true
        },
        "computation_metadata": {
          "processing_time_ms": 45,
          "candidate_pool_size": 12,
          "selected_count": 7
        }
      }
    }
  }
}
```

### Versioning Strategy

**Version Field**: `"version": "v1"`
- **v1**: Initial stratified implementation (this release)
- **Future versions**: `v2`, `v3` etc. for non-breaking enhancements
- **Breaking changes**: New extension key (e.g. `counterfactuals_v2`)

### Omission Rules

**When Feature Flag Disabled**:
- `extensions.counterfactuals` key completely absent (not `null`, not `{}`)
- `extensions` object may exist with other extensions (e.g. `decision_layer`)
- If no extensions enabled, `extensions` object itself may be absent

**Debug Section Rules**:
- Only included when `debug_available: true` in main response
- When `debug_available: false`, debug section completely omitted
- Debug section never affects production behavior

---

## 3. Deterministic Computation From Existing JSON

### Input Data Sources (Read-Only)

**Primary Fields Read**:
1. `analysis.decision` → Canonical decision for language compliance
2. `counterfactuals` → Existing counterfactuals for enhancement/restructuring
3. `counterfactuals_all` → Extended counterfactuals if available
4. `analysis_traits.*` → Trait scores for Tier 2 signal attachment
5. `platform_intelligence.decision_gates.*` → Gate probabilities for platform optimization
6. `debug_available` → Controls debug section inclusion

### Tier Assignment Logic

**Tier 1 (Fundamentals - 2-3 counterfactuals)**:
- **Source**: Existing `counterfactuals` with low effort, high confidence
- **Criteria**: Effort ≤ 0.3, Confidence ≥ 0.80, Universal applicability
- **Categories**: `structural`, `format`, `timing`, `hashtag`
- **Examples**: Bullet points, hashtag additions, punctuation improvements

**Tier 2 (Strategic - 2-4 counterfactuals)**:
- **Source**: Signal-driven generation from traits and platform gates
- **Traits Signal Wiring**: For each trait in `analysis_traits` with score 0.4-0.8:
  ```
  IF trait_score >= 0.4 AND trait_score <= 0.8 THEN
    target_score = MIN(trait_score + 0.15, 0.85)
    GENERATE counterfactual with source_signals = {
      type: "trait",
      trait_name: trait_name,
      current_score: trait_score,
      target_score: target_score,
      improvement_delta: target_score - trait_score
    }
  ```
- **Platform Gates Signal Wiring**: For each gate with probability 0.3-0.7:
  ```
  IF gate_probability >= 0.3 AND gate_probability <= 0.7 THEN
    target_probability = gate_probability + 0.2
    GENERATE counterfactual with source_signals = {
      type: "platform_gate",
      gate_name: gate_name,
      current_probability: gate_probability,
      target_probability: target_probability
    }
  ```

**Tier 3 (Experimental - 1-2 counterfactuals)**:
- **Source**: High-impact transformational changes from existing counterfactuals
- **Criteria**: Impact ≥ 1.3 OR category = "transformational"
- **Categories**: `transformational`, `audience_pivot`, `major_structural`
- **Examples**: Complete audience reframing, structural overhauls

### Canonical Decision Language Filtering

**Language Compliance Rules**:
```
SWITCH analysis.decision:
  CASE "do_not_post":
    ALLOW: ["strengthen", "improve", "address", "enhance", "clarify"]
    REJECT: ["maximize", "optimize", "boost", "viral", "growth-hack"]

  CASE "revise_content":
    ALLOW: ["clarify", "enhance", "refine", "adjust", "modify"]
    REJECT: ["maximize engagement", "viral optimization"]

  CASE "post":
    ALLOW: all language variants
```

**Enforcement**:
- Pre-filter all generated counterfactuals through language compliance
- Mark surviving counterfactuals as `"canonical_compliant": true`
- Reject any counterfactual containing prohibited language patterns

### Count and Diversity Rules

**Hard Constraints**:
- **Total Count**: 6-9 counterfactuals exactly
- **Tier Distribution**: Tier 1 (2-3) + Tier 2 (2-4) + Tier 3 (1-2) = 6-9
- **Category Minimum**: ≥3 distinct categories
- **Headline Limit**: ≤1 headline-type counterfactual

**Selection Algorithm**:
1. Generate candidate pool from all sources
2. Apply canonical language filtering
3. Calculate priority scores: `confidence × impact × canonical_compliance`
4. Select highest scoring while enforcing tier quotas and diversity
5. Apply semantic deduplication (70% similarity threshold)

---

## 4. Feature Flag & Rollback Plan

### Feature Flag Configuration

**Flag Name**: `STRATIFIED_COUNTERFACTUALS`
**Type**: Environment Variable
**Location**: System environment, read per-request
**Values**:
- `"true"` → Extension enabled
- `"false"` or unset → Extension disabled (default)

### Flag Reading Logic

**Implementation Pattern** (in `analysis_json.ex`):
```elixir
defp stratified_counterfactuals_enabled?() do
  System.get_env("STRATIFIED_COUNTERFACTUALS") == "true"
end
```

**Integration Point**: Called from `canonical/1` at line 52 after `add_decision_layer_extension/3`

### Default Behavior

**Default State**: **DISABLED**
- No environment variable = disabled
- Any value except `"true"` = disabled
- Fresh deployments = disabled by default
- Staging environments = disabled until explicitly enabled

### Rollback Mechanisms

**Instant Rollback (No Deployment)**:
```bash
# Disable immediately on all servers
export STRATIFIED_COUNTERFACTUALS=false
# or
unset STRATIFIED_COUNTERFACTUALS
```

**Verification**: Call `/api/v1/analyze_jwt` and confirm `extensions.counterfactuals` key is absent

**Emergency Rollback**: If critical issues occur, environment variable provides immediate mitigation without code deployment or server restarts

---

## 5. Integrity & Regression Protection

### Automated Test Strategy

**Test File**: `test/sparkline_web/controllers/api/v1/analysis_json_test.exs`
**New Test Module**: `StratifiedCounterfactualsExtensionTest`

### Critical Test Cases

**Test 1: Baseline Preservation**
```elixir
test "existing JSON identical when extension disabled" do
  analysis = create_completed_analysis_with_full_data()

  # Ensure extension disabled
  System.delete_env("STRATIFIED_COUNTERFACTUALS")

  baseline_response = render_canonical_json(analysis)

  # Enable then disable to ensure clean state
  System.put_env("STRATIFIED_COUNTERFACTUALS", "false")
  disabled_response = render_canonical_json(analysis)

  # Must be byte-identical
  assert baseline_response == disabled_response
  assert not Map.has_key?(baseline_response["extensions"] || %{}, "counterfactuals")
end
```

**Test 2: Extension Isolation**
```elixir
test "only extensions.counterfactuals differs when enabled" do
  analysis = create_completed_analysis_with_full_data()

  # Generate both versions
  System.delete_env("STRATIFIED_COUNTERFACTUALS")
  baseline = render_canonical_json(analysis)

  System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
  extended = render_canonical_json(analysis)

  # Extract and compare
  {extended_without_cf, cf_extension} =
    pop_nested_key(extended, ["extensions", "counterfactuals"])

  # Baseline must equal extended without the new extension
  assert baseline == extended_without_cf

  # Extension must be valid
  assert cf_extension != nil
  assert cf_extension["version"] == "v1"
  assert Map.has_key?(cf_extension, "stratified")
end
```

**Test 3: Determinism Verification**
```elixir
test "extension output deterministic for identical input" do
  analysis = create_completed_analysis_with_full_data()
  System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

  response1 = render_canonical_json(analysis)
  response2 = render_canonical_json(analysis)

  ext1 = get_nested(response1, ["extensions", "counterfactuals"])
  ext2 = get_nested(response2, ["extensions", "counterfactuals"])

  assert ext1 == ext2
end
```

### Snapshot Strategy

**Golden Files**: Store JSON snapshots for regression testing
- `test/fixtures/golden_responses/baseline_without_extension.json`
- `test/fixtures/golden_responses/with_stratified_extension.json`

**Diff Validation**: Automated comparison ensuring only `extensions.counterfactuals` differs

### Failing Test Criteria

**Test FAILS if**:
- Any existing field value changes (not just structure)
- Extension appears when flag disabled
- Extension structure doesn't match contract
- Non-deterministic output for identical inputs
- Response time degradation >20%

---

## 6. Incremental Rollout Strategy

### Phase 1: Staging Deployment

**Step 1**: Deploy to staging with extension disabled
```bash
# staging deployment
fly deploy --app sparkline-staging
export STRATIFIED_COUNTERFACTUALS=false  # explicit disable
```

**Step 2**: Verify baseline functionality
- Run full test suite
- Manual Swagger UI verification at `https://api.viral.expert/docs`
- Confirm existing API responses unchanged

### Phase 2: Staging Feature Validation

**Enable Extension**:
```bash
export STRATIFIED_COUNTERFACTUALS=true
```

**Swagger UI Testing**:
1. Navigate to `POST /api/v1/analyze_jwt`
2. Use JWT token from `GET /api/v1/staging/mint_token`
3. Submit test request:
   ```json
   {
     "content": "Launching our revolutionary AI analytics platform! This will transform how startups understand their audience.",
     "platform": "x"
   }
   ```
4. Verify response contains `extensions.counterfactuals` with proper structure
5. Verify all existing fields unchanged

### Phase 3: A/B Verification

**Disable/Enable Comparison**:
```bash
# Test with extension disabled
export STRATIFIED_COUNTERFACTUALS=false
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -d '{"content":"test content","platform":"x"}' > baseline.json

# Test with extension enabled
export STRATIFIED_COUNTERFACTUALS=true
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -d '{"content":"test content","platform":"x"}' > extended.json

# Verify diff shows only new extension
jq 'del(.extensions.counterfactuals)' extended.json > extended_without_cf.json
diff baseline.json extended_without_cf.json  # should be empty
```

### Lovable Integration Strategy

**Backwards Compatibility**: Lovable can safely ignore `extensions.counterfactuals`
**Progressive Enhancement**: Lovable can optionally consume extension when ready
**No Breaking Changes**: Existing integration points unchanged

### Production Rollout

**Phase 1**: Deploy with feature disabled (default state)
**Phase 2**: Enable for 1% traffic, monitor for 24 hours
**Phase 3**: Gradual rollout 10% → 50% → 100%
**Monitoring**: Response times, error rates, payload sizes

---

## 7. Risks & Guardrails

### Non-Blocking Risks

**Performance Impact (LOW)**
- **Risk**: Extension computation adds ~30-80ms latency
- **Mitigation**: Only enabled when flag set, optimize algorithms
- **Monitoring**: P95 response time alerts
- **Acceptable**: <100ms added latency for enhanced functionality

**Payload Size Increase (LOW)**
- **Risk**: JSON response 15-25% larger (~3-7KB increase)
- **Mitigation**: Optional debug section, efficient JSON structure
- **Monitoring**: Response size percentiles
- **Acceptable**: <10KB increase for valuable extension data

**Signal Data Dependency (MEDIUM)**
- **Risk**: Missing trait scores or platform gates reduce extension quality
- **Mitigation**: Graceful degradation to format-based counterfactuals
- **Monitoring**: Extension generation success rates
- **Acceptable**: Extension may have fewer Tier 2 counterfactuals

### Blocking Risks

**None Identified** - Add-only extension with feature flag eliminates blocking risks

### Guardrails

**Automatic Safeguards**:
1. **Feature flag instant disable**: Zero-deployment rollback capability
2. **Extension isolation**: Existing fields protected by golden compliance
3. **Graceful degradation**: System continues if extension fails
4. **Comprehensive testing**: 100% regression coverage

**Monitoring Alerts**:
- Response time P95 > baseline + 100ms
- Error rate > 0.1% above baseline
- Extension generation failure rate > 5%

---

## 8. Next Safe Step

### Immediate Implementation Step

**Task**: Implement core extension function in `analysis_json.ex`

**Specific Changes**:
1. Add `stratified_counterfactuals_enabled?/0` function
2. Add `add_stratified_counterfactuals_extension/2` function
3. Integrate call at line 52 in `canonical/1` after decision layer extension
4. Implement stratification logic using existing JSON fields

**Evidence Required to Proceed**:
1. **All existing tests pass** without modification
2. **New tests pass** for both enabled/disabled states
3. **Manual Swagger verification** shows identical baseline responses
4. **Performance benchmark** confirms <100ms overhead

### Implementation Validation Checklist

**Pre-Commit Requirements**:
- [ ] Existing test suite: 100% passing
- [ ] New regression tests: All passing
- [ ] Manual API verification: Baseline responses identical
- [ ] Feature flag testing: Clean enable/disable functionality
- [ ] Performance testing: Acceptable overhead confirmed

**Code Review Focus Areas**:
- Extension isolation (no existing field modifications)
- Feature flag implementation (clean disable behavior)
- Deterministic computation (no randomness in output)
- Error handling (graceful degradation)

### Production Readiness Criteria

**Required Before Production**:
1. Staging deployment successful with A/B verification
2. Performance benchmarks within acceptable ranges
3. Integration testing with representative data sets
4. Documentation updates for API consumers
5. Monitoring and alerting configured

**Post-Production Monitoring**:
- Extension adoption rates (when enabled)
- User feedback on extension utility
- Performance impact measurement
- Error rates and degradation patterns

---

**This report is additive, reversible, and preserves the integrity of the existing engine and JSON contract.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
