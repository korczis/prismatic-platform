# ENGINE COUNTERFACTUALS CONSISTENCY FIX REPORT
**Date**: 2026-01-25
**Squad**: ALPHA Squad
**Mission**: Fix meta.counterfactuals_total to match extensions.counterfactuals

## ISSUE IDENTIFICATION

### Primary Issue: meta.counterfactuals_total mismatch
- **Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- **Line**: 1511-1512 in `build_canonical_from_legacy/2`
- **Problem**: Counting from legacy `["counterfactuals", "scenarios"]` which is now null
- **Impact**: `meta.counterfactuals_total` always returns 0 while `extensions.counterfactuals` has items

### Root Cause Analysis
1. Legacy path calculates counterfactuals_total from `result["counterfactuals"]["scenarios"]`
2. But counterfactuals field is explicitly set to `nil` (line 1528)
3. Extensions.counterfactuals is populated by `add_stratified_counterfactuals_extension/3`
4. CounterfactualContractFixer doesn't update meta.counterfactuals_total

## SOLUTION DESIGN

### Option A: Update CounterfactualContractFixer (RECOMMENDED)
Update the fixer to sync `meta.counterfactuals_total` with the actual count from extensions:

```elixir
# In CounterfactualContractFixer.fix_counterfactuals_contract/1
defp sync_meta_counterfactuals_total(response) do
  total = calculate_total_counterfactuals(response)

  response
  |> ensure_meta_map()
  |> put_in(["meta", "counterfactuals_total"], total)
end

defp calculate_total_counterfactuals(response) do
  extensions_cf = get_in(response, ["extensions", "counterfactuals"])

  cond do
    # Use stratified.all if available (canonical)
    is_map(extensions_cf) && is_list(get_in(extensions_cf, ["stratified", "all"])) ->
      length(get_in(extensions_cf, ["stratified", "all"]))

    # Fallback to items_all
    is_map(extensions_cf) && is_list(extensions_cf["items_all"]) ->
      length(extensions_cf["items_all"])

    # Fallback to items
    is_map(extensions_cf) && is_list(extensions_cf["items"]) ->
      length(extensions_cf["items"])

    # Default to 0
    true ->
      0
  end
end
```

### Option B: Fix at Source (More Complex)
Update `build_canonical_from_legacy` to calculate from the right location, but this requires knowledge of what extensions will be added later.

## IMPLEMENTATION PLAN

### Phase 1: Update CounterfactualContractFixer
1. Add `sync_meta_counterfactuals_total/1` function
2. Call it as the last step in `fix_counterfactuals_contract/1`
3. Ensure it handles all counterfactual structures

### Phase 2: Test Coverage
1. Add test for meta.counterfactuals_total consistency
2. Test with various counterfactual structures
3. Verify staging endpoint compliance

### Phase 3: Deploy and Verify
1. Deploy to staging
2. Test with real JWT tokens
3. Verify meta.counterfactuals_total matches extensions.counterfactuals count

## CANONICAL DEFINITIONS

### items vs items_all vs stratified.all
- **stratified.all**: UI-ready flattened list, deterministically sorted, deduplicated
- **items**: Top N items (typically 5-7), subset of items_all
- **items_all**: All counterfactuals before filtering to items
- **Canonical total**: Should reflect `stratified.all` if present, otherwise `items_all`, otherwise `items`

### Sorting Order (Deterministic)
1. ui_priority (1=fundamentals, 2=strategic, 3=experimental)
2. tier_order (fundamentals < strategic < experimental)
3. impact/delta (descending)
4. confidence (descending)
5. content (lexicographic)

## RISK ASSESSMENT
- **Low Risk**: Only updating meta field, not changing counterfactual generation
- **JSON Contract**: Preserves existing structure, only fixes count consistency
- **Backwards Compatible**: Old clients ignoring meta.counterfactuals_total unaffected

## SUCCESS CRITERIA
- [ ] meta.counterfactuals_total equals length of extensions.counterfactuals.stratified.all
- [ ] Deterministic sorting preserved
- [ ] No breaking changes to JSON contract
- [ ] Staging tests pass
- [ ] Production deployment successful

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
