# GOLDEN CONTRACT COMPLIANCE DEPLOYMENT RUNBOOK

**Mission**: Deploy Golden Contract alignment fixes to staging then production
**Commander**: Claude
**Date**: January 17, 2026
**Risk Level**: LOW (surgical changes, no engine modifications)

## DEPLOYMENT STATUS TRACKER

### Pre-Deployment Checklist
- [ ] Code changes implemented
- [ ] Tests passing locally
- [ ] Git commits created
- [ ] Staging deployment completed
- [ ] Staging verification passed
- [ ] Production deployment approved
- [ ] Production verification passed
- [ ] Rollback plan tested

## PHASE 1: CODE IMPLEMENTATION

### 1.1 Response Formatter Fix (analysis_traits structure)

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Lines**: 503-570
**Change**: Restore Golden structure for analysis_traits

```elixir
# FIXED IMPLEMENTATION
defp extract_analysis_traits(result) do
  case Map.get(result, :trait_analysis) do
    nil ->
      nil

    trait_analysis ->
      virality_scores = Map.get(trait_analysis, :virality_scores, %{})
      trait_profile = Map.get(trait_analysis, :trait_profile, %{})

      # GOLDEN STRUCTURE RESTORATION
      %{
        status: Map.get(trait_analysis, :status, "complete"),
        method: Map.get(trait_analysis, :method, "direct_trait_scoring"),
        insights: extract_insights_from_analysis(trait_analysis, virality_scores),
        trait_profile: trait_profile,  # Full trait profile as-is
        virality_scores: virality_scores  # Full virality scores as-is
      }
  end
end

defp extract_insights_from_analysis(trait_analysis, virality_scores) do
  insights = Map.get(trait_analysis, :insights, [])

  if Enum.empty?(insights) do
    viral_potential = Map.get(virality_scores, :viral_potential, 0)
    dominant_category = Map.get(virality_scores, :dominant_category)

    base_insights = []

    base_insights = if viral_potential > 0.7 do
      ["HIGH viral potential - strong engagement indicators" | base_insights]
    else
      if viral_potential > 0.4 do
        ["MODERATE viral potential - content has good shareability factors" | base_insights]
      else
        ["LOW viral potential - limited engagement indicators" | base_insights]
      end
    end

    if dominant_category do
      ["Top viral driver: #{dominant_category}" | base_insights]
    else
      base_insights
    end
  else
    insights
  end
end
```

### 1.2 Analysis JSON Fix (extensions double-nesting)

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**Lines**: 176-187
**Change**: Fix extensions double-nesting bug

```elixir
# FIXED IMPLEMENTATION
defp enforce_golden_field_compliance(result) when is_map(result) do
  golden_keys = ["meta", "analysis", "analysis_traits", "platform_intelligence",
                 "interpretation", "counterfactuals", "counterfactuals_all",
                 "explanations", "debug_available", "extensions"]  # ADD extensions to golden

  golden_fields = Map.take(result, golden_keys)

  # Ensure extensions exists and is properly structured
  final_result = if Map.has_key?(golden_fields, "extensions") do
    golden_fields
  else
    Map.put(golden_fields, "extensions", %{})
  end

  final_result
end
```

## PHASE 2: LOCAL TESTING

### 2.1 Run Regression Tests
```bash
# Run Golden Contract regression tests
mix test test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs

# Run full test suite
mix test

# Expected output:
# 5 tests, 0 failures
```

### 2.2 Manual Verification
```bash
# Start local server
mix phx.server

# Test endpoint (separate terminal)
curl -X POST http://localhost:4000/api/v1/analyze_jwt \
  -H "Authorization: Bearer $TEST_JWT" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content for Golden validation"}' | jq '.'
```

## PHASE 3: STAGING DEPLOYMENT

### 3.1 Pre-Deployment Commands
```bash
# Verify clean working directory
git status

# Create deployment branch
git checkout -b golden-contract-fixes

# Add and commit changes
git add lib/sparkline/analysis/response_formatter.ex
git add lib/sparkline_web/controllers/api/v1/analysis_json.ex
git add test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs
git commit -m "fix: Restore Golden Contract compliance for analysis_traits and extensions

- Fix analysis_traits to use Golden structure (status, method, insights, trait_profile, virality_scores)
- Pass through full virality_scores and trait_profile without modification
- Fix extensions double-nesting bug by including it in golden_keys
- Add comprehensive regression tests for Golden Contract compliance"

# Push to origin
git push -u origin golden-contract-fixes
```

### 3.2 Deploy to Staging
```bash
# Deploy to staging
fly deploy --app sparkline-staging --remote-only

# Monitor deployment
fly logs --app sparkline-staging

# Check deployment status
fly status --app sparkline-staging
```

### 3.3 Staging Verification Commands

#### Verification Script 1: Extensions Shape
```bash
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $STAGING_JWT" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test extensions shape"}' | \
  jq '.extensions | {has_extensions: (. != null), is_map: (type == "object"), has_nested_extensions: (.extensions != null)}'

# EXPECTED OUTPUT:
# {
#   "has_extensions": true,
#   "is_map": true,
#   "has_nested_extensions": false
# }
```

#### Verification Script 2: Analysis Traits Structure
```bash
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $STAGING_JWT" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test traits structure"}' | \
  jq '.analysis_traits | {status: .status, method: .method, has_insights: (.insights | type == "array"), has_trait_profile: (.trait_profile != null), has_virality_scores: (.virality_scores != null)}'

# EXPECTED OUTPUT:
# {
#   "status": "complete",
#   "method": "direct_trait_scoring",
#   "has_insights": true,
#   "has_trait_profile": true,
#   "has_virality_scores": true
# }
```

#### Verification Script 3: Virality Scores Completeness
```bash
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $STAGING_JWT" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test virality completeness"}' | \
  jq '.analysis_traits.virality_scores | {viral_potential: .viral_potential, has_subscores: (.subscores != null), has_modality_scores: (.modality_scores != null), modality_count: (.modality_scores | length)}'

# EXPECTED OUTPUT:
# {
#   "viral_potential": <number>,
#   "has_subscores": true,
#   "has_modality_scores": true,
#   "modality_count": 25+
# }
```

### 3.4 GO/NO-GO Decision Criteria

**GO Criteria** (ALL must pass):
- ✅ No extensions.extensions double-nesting
- ✅ analysis_traits has status, method, insights, trait_profile, virality_scores
- ✅ virality_scores contains subscores and modality_scores (25+ fields)
- ✅ No 500 errors or crashes
- ✅ Response time < 500ms for standard requests

**NO-GO Criteria** (ANY triggers rollback):
- ❌ Extensions double-nesting detected
- ❌ Missing Golden structure fields
- ❌ Virality scores incomplete (< 20 modality fields)
- ❌ Server errors or crashes
- ❌ Response time > 1000ms

## PHASE 4: PRODUCTION DEPLOYMENT

### 4.1 Pre-Production Checklist
- [ ] Staging verification passed (all GO criteria met)
- [ ] No NO-GO criteria triggered
- [ ] Team approval obtained
- [ ] Maintenance window scheduled (if needed)

### 4.2 Production Deployment Commands
```bash
# Merge to main
git checkout main
git merge golden-contract-fixes
git push origin main

# Deploy to production
fly deploy --app sparkline --remote-only

# Monitor deployment
fly logs --app sparkline

# Check deployment status
fly status --app sparkline
```

### 4.3 Production Verification
```bash
# Use same verification scripts as staging but with production URL
# Replace api.viral.expert with production domain
```

## PHASE 5: ROLLBACK PLAN

### 5.1 Quick Rollback (< 2 minutes)
```bash
# Rollback to previous version
fly releases --app sparkline-staging
fly deploy --app sparkline-staging --image <previous-image-id>

# For production
fly releases --app sparkline
fly deploy --app sparkline --image <previous-image-id>
```

### 5.2 Git Rollback
```bash
# Revert the commit
git revert HEAD
git push origin main

# Re-deploy
fly deploy --app sparkline --remote-only
```

## EVIDENCE COLLECTION

### Evidence Report Template
```markdown
## GOLDEN CONTRACT DEPLOYMENT EVIDENCE

**Date**: [DATE]
**Environment**: [staging/production]
**Deployment ID**: [deployment-id]

### Pre-Deployment State
- Git commit: [hash]
- Previous deployment: [version]

### Code Changes Applied
- [ ] response_formatter.ex modified (lines 503-570)
- [ ] analysis_json.ex modified (lines 176-187)
- [ ] regression tests added

### Test Results
- Local tests: [PASS/FAIL] - [test count]
- Staging tests: [PASS/FAIL] - [verification scripts output]

### Verification Evidence
1. Extensions shape: [JSON output]
2. Analysis traits: [JSON output]
3. Virality scores: [JSON output]

### Performance Metrics
- Response time P50: [ms]
- Response time P95: [ms]
- Error rate: [%]

### Decision
- [ ] GO - Deploy to production
- [ ] NO-GO - Rollback required

### Notes
[Any observations or issues]
```

## MONITORING POST-DEPLOYMENT

### Key Metrics to Watch
1. **Error Rate**: Should remain at 0%
2. **Response Time**: P95 < 500ms
3. **JSON Structure**: Monitor for any malformed responses
4. **Client Errors**: Watch for any 4xx increase

### Alert Thresholds
- Error rate > 0.1% - INVESTIGATE
- Response time P95 > 1000ms - WARNING
- Response time P95 > 2000ms - CRITICAL
- Any 500 errors - IMMEDIATE ROLLBACK

## CONTACTS

- **On-Call Engineer**: [Name]
- **Product Owner**: [Name]
- **DevOps Team**: [Channel/Contact]

---

**END OF RUNBOOK**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
