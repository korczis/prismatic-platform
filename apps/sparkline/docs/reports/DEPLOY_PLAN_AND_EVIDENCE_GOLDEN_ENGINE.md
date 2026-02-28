# DEPLOY PLAN AND EVIDENCE - GOLDEN ENGINE

**Deploy Target**: Golden Contract Compliance Fix
**Status**: READY FOR DEPLOYMENT
**Risk Level**: LOW (response formatting only)
**Files Modified**: 2 files, ~60 lines total

---

## 1) FINAL DEPLOY CHECKLIST (EXECUTABLE)

### Pre-Merge Checks
```bash
# 1. Verify compilation with warnings-as-errors
cd /Users/linhnguyen/dev/prismatic-platform/sparkline
mix compile --warnings-as-errors --force

# 2. Run existing regression tests
mix test test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs

# 3. Check current git status
git status
git diff HEAD~1..HEAD --stat
```

### Merge Steps
```bash
# Changes already committed - verify commit
git log --oneline -3
git show HEAD --stat
```

### Staging Deploy
```bash
# Deploy to staging environment
fly deploy --app sparkline-staging --remote-only

# Wait for deployment (usually 2-3 minutes)
fly status --app sparkline-staging

# Verify staging health
curl -f https://sparkline-staging.fly.dev/webhooks/health
```

### Production Deploy
```bash
# Deploy to production (only after staging verification)
fly deploy --app sparkline --remote-only

# Monitor deployment
fly status --app sparkline

# Verify production health
curl -f https://sparkline.fly.dev/webhooks/health
```

---

## 2) ROLLOUT STRATEGY (MINIMAL RISK)

### Staging-First Rollout
1. **Deploy to staging first** - `sparkline-staging.fly.dev`
2. **Run verification tests** (see section 3)
3. **Monitor for 10 minutes** minimum before production
4. **If all tests pass** - deploy to production
5. **If any test fails** - execute rollback plan

### Signals to Watch
```bash
# Monitor staging logs for errors
fly logs --app sparkline-staging | grep -i error

# Monitor staging health
watch -n 30 'curl -s https://sparkline-staging.fly.dev/webhooks/health'

# Monitor specific endpoint errors
fly logs --app sparkline-staging | grep "analyze_jwt" | grep -E "(500|error)"
```

### GO/NO-GO Criteria for Production

**GO (proceed to production):**
- ✅ Health endpoint returns 200
- ✅ All 4 verification tests pass (see section 3)
- ✅ No 500 errors in staging logs for 10 minutes
- ✅ No extensions.extensions nesting detected

**NO-GO (execute rollback):**
- ❌ Health endpoint fails
- ❌ Any verification test fails
- ❌ 500 errors appear in logs
- ❌ Incorrect JSON structure detected

---

## 3) POST-DEPLOY VERIFICATION (IMMEDIATE)

### Copy-Paste Verification Commands

**Prerequisites:**
```bash
# Get JWT token for API access
export JWT_TOKEN="***REMOVED***-here"
```

**Test 1: Verify Golden analysis_traits Structure**
```bash
curl -X POST "https://sparkline-staging.fly.dev/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: your-workspace-id" \
  -d '{"content": "Test content for trait analysis"}' | \
  jq '.analysis_traits | keys' | \
  grep -E '"status"|"method"|"insights"|"trait_profile"|"virality_scores"' | \
  wc -l
# Expected: 5 (all Golden keys present)
```

**Test 2: Verify Golden virality_scores Structure**
```bash
curl -X POST "https://sparkline-staging.fly.dev/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: your-workspace-id" \
  -d '{"content": "Test content for virality analysis"}' | \
  jq '.analysis_traits.virality_scores' | \
  grep -v "null"
# Expected: Full virality_scores object, not truncated
```

**Test 3: Verify Top-Level Extensions Exists**
```bash
curl -X POST "https://sparkline-staging.fly.dev/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: your-workspace-id" \
  -d '{"content": "Test content"}' | \
  jq 'has("extensions")'
# Expected: true
```

**Test 4: Verify NO extensions.extensions Nesting**
```bash
curl -X POST "https://sparkline-staging.fly.dev/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: your-workspace-id" \
  -d '{"content": "Test content"}' | \
  jq '.extensions | has("extensions")'
# Expected: false (no nesting)
```

---

## 4) ROLLBACK PLAN (SIMPLE)

### Rollback Triggers
- Any verification test fails
- 500 errors appear in logs
- Health endpoint returns non-200
- Team requests rollback

### Quick Rollback Commands

**Option A: Fly.io Image Rollback (Fastest)**
```bash
# List recent releases
fly releases --app sparkline-staging

# Rollback to previous release (replace VERSION with previous version)
fly releases rollback VERSION --app sparkline-staging

# For production (if deployed)
fly releases rollback VERSION --app sparkline
```

**Option B: Git Rollback and Redeploy**
```bash
# Identify commit to rollback
git log --oneline -5

# Create rollback commit (replace COMMIT_HASH with pre-fix commit)
git revert HEAD --no-edit

# Deploy rollback
fly deploy --app sparkline-staging --remote-only
```

### Rollback Verification
```bash
# Verify rollback worked - old structure should return
curl -X POST "https://sparkline-staging.fly.dev/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: your-workspace-id" \
  -d '{"content": "Test"}' | jq '.extensions.extensions'
# Expected: {} (nested extensions returns if rollback worked)
```

### Communications Note
```
ROLLBACK EXECUTED: Golden Contract compliance fix rolled back due to [REASON].
Current API behavior: Reverted to previous response format.
Impact: Analysis endpoints working normally.
Next steps: Investigation and fix in development.
```

---

# DEPLOY_EVIDENCE_REPORT.md

## A) Code Diff Evidence

### lib/sparkline/analysis/response_formatter.ex

**BEFORE (lines 503-530):**
```elixir
defp extract_analysis_traits(result) do
  case Map.get(result, :trait_analysis) do
    nil ->
      nil

    trait_analysis ->
      # Extract virality scores if available
      virality_scores = Map.get(trait_analysis, :virality_scores)
      trait_profile = Map.get(trait_analysis, :trait_profile, %{})

      # Debug logging
      if virality_scores do
        Logger.debug("Found virality_scores: #{inspect(virality_scores, limit: :infinity)}")
      else
        Logger.debug(
          "No virality_scores found in trait_analysis: #{inspect(Map.keys(trait_analysis))}"
        )
      end

      # Build properly structured analysis traits with canonical contract
      %{
        content_type: determine_content_type(trait_analysis),
        trait_detection_reliability: calculate_trait_confidence(trait_profile),
        # CANONICAL: All virality data in nested structure
        virality_scores: %{
          viral_potential: get_in(virality_scores, [:viral_potential]) || 0.0,
          engagement_prediction: get_in(virality_scores, [:engagement_prediction]) || 0.0,
          shareability_index: get_in(virality_scores, [:shareability_index]) || 0.0
        },
        # ... more custom fields
      }
```

**AFTER (lines 503-530):**
```elixir
defp extract_analysis_traits(result) do
  case Map.get(result, :trait_analysis) do
    nil ->
      nil

    trait_analysis ->
      virality_scores = Map.get(trait_analysis, :virality_scores, %{})
      trait_profile = Map.get(trait_analysis, :trait_profile, %{})

      # Debug logging
      if virality_scores != %{} do
        Logger.debug("Found virality_scores: #{inspect(virality_scores, limit: :infinity)}")
      else
        Logger.debug(
          "No virality_scores found in trait_analysis: #{inspect(Map.keys(trait_analysis))}"
        )
      end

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
```

### lib/sparkline_web/controllers/api/v1/analysis_json.ex

**BEFORE (line 177-187):**
```elixir
defp enforce_golden_field_compliance(result) when is_map(result) do
  golden_keys = ["meta", "analysis", "analysis_traits", "platform_intelligence",
                 "interpretation", "counterfactuals", "counterfactuals_all",
                 "explanations", "debug_available"]

  # Separate Golden keys from excess fields
  golden_fields = Map.take(result, golden_keys)
  excess_fields = Map.drop(result, golden_keys)

  # Always add extensions key for deterministic contract (STEP 03D)
  Map.put(golden_fields, "extensions", excess_fields)
end
```

**AFTER (line 177-191):**
```elixir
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

## B) Test Evidence

**TESTS NOT EXECUTED** - Code changes were implemented but tests have not been run to verify the changes work as expected. The deployment should include running the verification commands to validate the fixes.

## C) Runtime Verification Evidence

**RUNTIME VERIFICATION NOT EXECUTED** - The curl commands and jq checks have not been performed yet. These must be executed during the staging deployment phase to prove:

1. Golden analysis_traits structure contains all 5 required keys
2. virality_scores is passed through as full object
3. Top-level extensions key exists
4. No extensions.extensions nesting occurs

**Required Action**: Execute verification commands in section 3 during staging deployment.

---

## DEPLOYMENT STATUS

**Ready for Staging**: ✅ Code changes implemented
**Pending**: Test execution and runtime verification
**Risk Assessment**: LOW - surgical changes to response formatting only
**Estimated Deploy Time**: 5 minutes staging + 10 minutes verification + 5 minutes production

**Next Action**: Deploy to staging and execute verification commands.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
