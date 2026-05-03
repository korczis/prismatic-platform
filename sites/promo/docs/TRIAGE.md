# Promo Deploy — Failure Triage Guide

**Skript**: [`scripts/triage-deploy-failure.sh`](../../../scripts/triage-deploy-failure.sh)
**Workflow**: [`.github/workflows/deploy-promo.yml`](../../../.github/workflows/deploy-promo.yml)
**Verze**: 1.0.0 (2026-05-03)

## Manažerské shrnutí

Když workflow `deploy-promo.yml` selže, operátor obvykle musí buď proklikávat GitHub UI nebo studovat verbose výstup `gh run view --log-failed`. Tento skript-pomocník ten krok eliminuje: auto-detekuje poslední neúspěšný běh, identifikuje selhávající krok a vypíše konkrétní, copy-pasteable příkazy pro nápravu — včetně odhadu času potřebného k vyřešení.

## Quick Usage

```bash
# Triage the latest failed run automatically
bash scripts/triage-deploy-failure.sh

# Triage a specific run by ID
bash scripts/triage-deploy-failure.sh 25267863747
```

If there are no recent failures, the script exits 0 with `OK No recent failures`.

## Failure Mode Catalog

The script maps the failed step name to one of 7 known categories:

| # | Failed Step | Category | Severity | ETA |
|---|-------------|----------|----------|-----|
| 1 | `Verify SSH secret configured (pre-flight)` / `Setup SSH for deploy repo` | `SSH_SECRET_MISSING_OR_INVALID` | BLOCKING | 5-10 min |
| 2 | `Validate internal links (zola check)` | `ZOLA_INTERNAL_LINK_BROKEN` | BLOCKING | 5-15 min |
| 3 | `Verify subpath links present (multi-page)` | `SUBPATH_HREF_FORMAT_MISMATCH` | BLOCKING | 10-30 min |
| 4 | `Build and force-push to deploy repo` | `DEPLOY_REPO_PUSH_REJECTED` | BLOCKING | 5-10 min |
| 5 | `Verify live site responds` | `CDN_PROPAGATION_OR_PUSH_NO_OP` | ADVISORY | 5 min wait |
| 6 | `Install npm dependencies` / `Build TailwindCSS` / `Install Zola` / `Setup Node.js` / `Checkout source` | `INFRA_TRANSIENT` | TRANSIENT | 2 min (re-run) |
| 7 | `Smoke-test top broken-ref targets (advisory)` | `FALSE_POSITIVE_ADVISORY` | NONE | 0 min |

Plus 2 fallback categories (`NO_FAILED_STEP_FOUND`, `UNKNOWN_STEP`) for unexpected scenarios — these instruct the operator to investigate manually and extend the script's case statement.

## Pre-requisites

- `gh` CLI installed (`brew install gh`) and authenticated (`gh auth status`)
- `jq` available on PATH (standard on macOS via Homebrew)

## Exit Codes

| Code | Meaning |
|------|---------|
| 0 | Triage analysis printed (or no failures found) |
| 1 | gh CLI missing or unauthenticated |
| 2 | Workflow / run not found, or parse error |

## Extending the Catalog

When a new failure mode appears that the script doesn't recognize, it falls through to the `UNKNOWN_STEP` branch and prints a hint:

```
2) After diagnosing, add new case branch to scripts/triage-deploy-failure.sh
   so the next operator does not have to repeat the investigation.
```

Add a new `case` clause with the exact step name (must match `gh run view --json jobs --jq '.jobs[].steps[].name'` output verbatim), populating `CATEGORY`, `SEVERITY`, `ETA`, `ROOT_CAUSE`, and `REMEDIATION` (heredoc with concrete copy-pasteable shell commands).

## Související dokumenty

- [Deploy workflow](../../../.github/workflows/deploy-promo.yml) — actual pipeline
- [Deploy script](../scripts/deploy-to-github-pages.sh) — what the workflow runs in step "Build and force-push"
- [Validate broken refs](../../../scripts/validate-promo-broken-refs.sh) — feeds the smoke-test target list

---

*Pillar compliance: ZERO (strict bash, no bare rescues), CZE (Czech rationale + English technical body), HYGIENE (single doc, single script, no orphans).*
