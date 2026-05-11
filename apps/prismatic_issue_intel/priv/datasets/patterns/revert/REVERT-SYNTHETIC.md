# Pattern: revert — Synthetic example (no canonical revert in 90-day window)

**Commit**: synthetic — `revert(api): revert "tighten APIShield health bypass to exact + sub-paths only"`
**Reference**: pattern of `1fa0a647cb` if it had been reverted

## Classification rationale

* Conventional commit prefix: `revert`
* Restores prior state of a specific commit
* No 90-day-window match in actual history (good sign — high-quality commits are not reverted)

## Autonomous execution flag

* `safe_for_autonomous_implementation`: false (reverts are governance-sensitive)
* `requires_human_review`: true
* `requires_production_validation`: true (verify reverted state behaves as expected)

## Validation commands

```bash
git log --grep "Revert" --since="90 days ago"  # 0 expected
mix test  # full suite
mix performance.check  # verify performance baseline restored
flyctl status -a prismatic-api
```

## Why this is the canonical `revert` example

* Demonstrates revert as last-resort governance action
* Requires explicit rationale (governance-required)
* Highest production-validation requirement
* Note: a healthy codebase has FEW reverts (this corpus correctly shows zero in 90 days)
