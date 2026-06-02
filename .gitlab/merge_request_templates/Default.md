## Popis změn / Summary of changes

<!-- Stručný popis co a proč se změnilo. / Brief description of what and why. -->

## Typ změny / Change type

- [ ] `feat` – nová funkce / new feature
- [ ] `fix` – oprava chyby / bug fix
- [ ] `refactor` – refaktoring / refactoring
- [ ] `test` – testy / tests
- [ ] `docs` – dokumentace / documentation
- [ ] `infra` / `ci` / `build` – infrastruktura / infrastructure

---

## ✅ Local GitLab CI/CD quality validation (MANDATORY)

> Remote CI/CD is not the first quality detector — it is the **final witness**.
> Merge requests MUST NOT be marked ready until local validation passes.

### Required commands (run in order)

```bash
scripts/ci/install-hooks.sh
scripts/ci/quality-parity-check.sh
scripts/ci/quality-full.sh
scripts/ci/quality-merge-result.sh
scripts/ci/local-gitlab-quality.sh
```

Or via justfile:

```bash
just install-hooks
just ci-parity-check
just ci-local-full
just ci-local-merge-result
just ci-local-gitlab-quality
```

### Evidence

| Field | Value |
|-------|-------|
| Base branch | `origin/main` |
| Base SHA | <!-- paste here --> |
| Source branch | <!-- paste here --> |
| Source SHA | <!-- paste here --> |
| Local full quality result | <!-- PASSED / FAILED --> |
| Local merge-result result | <!-- PASSED / FAILED --> |
| Local GitLab quality result | <!-- PASSED / FAILED --> |
| Remote-only jobs (if any) | <!-- list or "none" --> |
| Validation timestamp | <!-- ISO 8601 --> |
| Operator | <!-- your name --> |

### Checklist

- [ ] `scripts/ci/install-hooks.sh` passed
- [ ] `scripts/ci/quality-parity-check.sh` passed — no drift detected
- [ ] `scripts/ci/quality-full.sh` passed — all quality gates green
- [ ] `scripts/ci/quality-merge-result.sh` passed — merged code is valid
- [ ] `scripts/ci/local-gitlab-quality.sh` passed — all local CI quality jobs green
- [ ] All doctrines passed locally (`mix check.doctrines`)
- [ ] Remote CI passed **after** local validation

---

## Regresní testy / Regression tests

<!-- Pokud se opravuje chyba, přidej odkaz na regresní test. / If fixing a bug, link to regression test. -->

## Vazby / Links

- GitLab issue: #
- Closes / Fixes: #
