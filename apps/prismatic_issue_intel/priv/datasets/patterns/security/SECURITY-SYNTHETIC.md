# Pattern: security — Synthetic example modeled on canonical fixture GS-001 + gold_issue fixture

**Commit**: synthetic — `security(api): close CWE-285 authorization bypass via malformed header`
**Reference**: pattern matches `test/support/fixtures/gold_issue.ex` (authorization guard regression)

## Classification rationale

* Conventional commit prefix: `security`
* Issue type: `:bug` + title contains "security|CWE|OWASP" → `:security`
* Distinct from `:fix` due to security-boundary impact

## Autonomous execution flag

* `safe_for_autonomous_implementation`: false (security boundary)
* `requires_human_review`: true
* `requires_production_validation`: true
* `requires_migration_supervision`: false

## Validation commands

```bash
mix test apps/prismatic_api --only security
mix sobelow --strict
mix dialyzer
flyctl logs -a prismatic-api --since 5m | grep "AuthorizationGuard"
```

## Why this is the canonical `security` example

* CWE/OWASP reference in title
* SEAL pillar primary
* Highest review burden
* Production validation mandatory
* Mirrors gold_issue fixture used in scoring tests
