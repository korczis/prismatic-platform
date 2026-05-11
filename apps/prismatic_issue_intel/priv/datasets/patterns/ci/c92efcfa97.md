# Pattern: ci — Runner-routing policy and self-check + diagnostic jobs

**Commit**: `c92efcfa97` — `feat(ci): add runner-routing policy and self-check + diagnostic jobs`

## Classification rationale

* Conventional commit prefix: `ci` (scope) — though `feat()` for class
* Adds CI pipeline jobs + policy enforcement
* Touches `.gitlab-ci.yml` + runner tagging

## Autonomous execution flag

* `safe_for_autonomous_implementation`: true (CI yaml + scripts)
* `requires_human_review`: true (security boundary for runners)
* `requires_production_validation`: false (CI environment)

## Validation commands

```bash
bash scripts/ci/lint_gitlab_ci.sh
yamllint .gitlab-ci.yml
gitlab-ci-multi-runner exec docker self-check
```

## Why this is the canonical `ci` example

* Pure CI infrastructure
* Runner tagging is a security-relevant choice
* Self-check job validates the policy it enforces
* Policy-as-code (yaml + lint script)
