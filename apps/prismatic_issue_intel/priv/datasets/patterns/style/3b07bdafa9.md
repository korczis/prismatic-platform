# Pattern: style — Apply mix format to api_shield_test.exs

**Commit**: `3b07bdafa9` — `style(api): apply mix format to api_shield_test.exs`

## Classification rationale

* Conventional commit prefix: `style`
* Mechanical formatting change only
* No semantic change

## Autonomous execution flag

* `safe_for_autonomous_implementation`: true (idempotent format)
* `requires_human_review`: false (mechanical change)
* `requires_production_validation`: false

## Validation commands

```bash
mix format --check-formatted
mix test apps/prismatic_api/test/prismatic_api/api_shield_test.exs
```

## Why this is the canonical `style` example

* Single-file, single-purpose change
* Zero behavior impact
* Auto-applicable by `mix format`
* Lowest possible review burden (`requires_human_review: false`)
