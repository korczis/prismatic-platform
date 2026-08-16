# Local GitLab Runner First CI workflow

> **Principle**: Remote CI/CD is not the first validator. Remote CI/CD is the **final witness**.

## 1. Proč je remote CI pozdě / Why remote CI is too late

Remote GitLab CI/CD spouštěné až po `git push` způsobuje:

- Ztrátu CI minut (každý selhavší pipeline stojí čas a peníze)
- Zdržení ostatních vývojářů (blokuje merge queue)
- Zbytečné iterace Claude/AI (každá oprava = nový push = nový wait)
- Falešný pocit bezpečí (lokální pre-commit hook != CI)
- Drift: lokální hooky a remote CI mohou detekovat různé selhání

**Cíl**: Chytit všechny opravitelné problémy lokálně za < 5 minut, než se remote CI vůbec spustí.

## 2. Povinné lokální příkazy / Required local commands

```bash
# Jednorázové nastavení
scripts/ci/install-hooks.sh

# Před každým commitem
scripts/ci/quality-fast.sh          # < 30s

# Před každým pushem
scripts/ci/quality-parity-check.sh  # ověř, že lokální != remote drift
scripts/ci/quality-full.sh          # kompletní quality gate
scripts/ci/quality-merge-result.sh  # ověř merge výsledek (branch + origin/main)
scripts/ci/local-gitlab-quality.sh  # spusť všechny quality CI jobs lokálně

# Přes justfile (ekvivalent)
just install-hooks
just ci-parity-check
just ci-local-full
just ci-local-merge-result
just ci-local-gitlab-quality
```

## 3. Local GitLab Runner setup

### Prerequisites

```bash
# Check
gitlab-runner --version
docker --version
docker info

# Install GitLab Runner (macOS)
brew install gitlab-runner

# Start Docker Desktop
open -a Docker
```

### Runner status

```bash
scripts/ci/local-gitlab-runner.sh doctor
# or:
just ci-runner-doctor
```

### Current runner configuration

Platforma má zaregistrovaný lokální runner s tagy:
`["local", "macos", "docker-local", "development"]`

Tento runner NEspustí SaaS joby (ty mají tag `saas-linux-medium-amd64`).
Pro spuštění quality jobů lokálně použij canonical scripts.

## 4. Spuštění jednoho CI jobu lokálně / Running one CI job locally

```bash
# Zobraz dostupné joby
just ci-local-gitlab-list

# Spusť konkrétní job
just ci-local-gitlab-job quality:unified
just ci-local-gitlab-job doctrine:enforcement

# Nebo přes script
scripts/ci/local-gitlab-runner.sh run quality:unified
```

## 5. Spuštění všech quality jobů lokálně / Running all quality jobs locally

```bash
scripts/ci/local-gitlab-quality.sh
# nebo:
just ci-local-gitlab-quality
```

Tento script:
- Iteruje všechny required quality CI joby
- Spustí je přes local runner NEBO přes canonical script equivalent
- Dokumentuje remote-only joby (secret-dependent, SaaS-only)
- Selže, pokud jakýkoli lokálně spustitelný required job selže

## 6. Merge-result validation / Validace merge výsledku

```bash
scripts/ci/quality-merge-result.sh
# nebo:
just ci-local-merge-result
```

Co to dělá:
1. Odmítne dirty working tree (commit nebo stash nejdřív)
2. Fetchne čerstvý `origin/main`
3. Vytvoří izolovaný worktree pod `tmp/ci-local/merge-result-<ts>`
4. Simuluje merge branch → temp/main
5. Spustí `quality-full.sh` na výsledku merge
6. Při selhání zachová worktree pro debugging
7. Při úspěchu smaže worktree automaticky

## 7. Doctrines a M5M / Doctrines and M5M

Všechny quality skripty respektují 24-pilířovou doktrínu platformy:

```bash
mix check.doctrines          # všech 24 pilířů via CI
mix check.precommit          # pre-commit subset (rychlá verze)
```

M5M operační model je součástí každé implementační fáze:
- **Map** — inventory CI jobů a hooků
- **Measure** — změř lokální reprodukovatelnost a drift
- **Model** — navrhni canonical script architekturu
- **Modify** — implementuj skripty, hooky, CI, docs
- **Monitor** — parity checker + negative testy zabrání regresím

## 8. Požadované lokální služby / Required services

```bash
scripts/ci/service-profile.sh       # Start local services for CI jobs
```

Požadované služby pro integration testy:
- PostgreSQL 17 (TimescaleDB) — port 5432
- Redis 8 — port 6379

Homebrew status:
```bash
brew services list | grep -E "postgresql|redis"
```

## 9. Remote-only joby / Remote-only jobs

Tyto joby **nemohou** lokálně běžet a jsou remote CI-only:

| Job | Důvod |
|-----|-------|
| `security:secrets` | Vyžaduje GITLEAKS_LICENSE (GitLab SaaS secret) |
| `deploy:production` | Vyžaduje FLY_API_TOKEN + production secrets |
| `deploy:staging` | Vyžaduje FLY_API_TOKEN + staging secrets |
| `quality:coverage-report` | Artifact z paralelních test shardů (SaaS CI only) |
| `docker:build` | SaaS runner s privilegovaným Docker přístupem |
| `deploy:review-app` | GitLab-managed review environments |

Tyto joby jsou dokumentovány v `scripts/ci/local-gitlab-quality.sh` a jsou explicitně označeny jako `[remote-only]`.

## 10. Troubleshooting

### Merge worktree zůstalo po selhání

```bash
# Zobraz stávající merge worktrees
git worktree list

# Odstraň konkrétní worktree
git worktree remove --force tmp/ci-local/merge-result-<timestamp>

# Odstraň všechny stale merge worktrees
find tmp/ci-local -name "merge-result-*" -type d | xargs -I{} git worktree remove --force {}
```

### Pre-commit selhal, nevím proč

```bash
# Spusť s verbose výstupem
bash -x .githooks/pre-commit

# Spusť specifický hook manuálně
bash .githooks/pre-commit.d/22-zero-enforcement
```

### Parity check selhal

```bash
scripts/ci/quality-parity-check.sh --strict
# Viz výstup pro konkrétní chybu, pak oprav a spusť install-hooks.sh
```

### Hook se nespustí

```bash
# Zkontroluj, že core.hooksPath je správně nastaven
git config core.hooksPath    # musí vrátit ".githooks"

# Oprav
git config core.hooksPath .githooks
scripts/ci/install-hooks.sh
```

## 11. Claude Code operating rules

**MANDATORY**: Before marking any MR as ready or pushing:

```bash
scripts/ci/install-hooks.sh          # ensure hooks are configured
scripts/ci/quality-parity-check.sh   # ensure no local/remote drift
scripts/ci/quality-full.sh           # all quality gates must pass
scripts/ci/quality-merge-result.sh   # merged code must be valid
scripts/ci/local-gitlab-quality.sh   # all local CI quality jobs must pass
```

**NEVER push until these pass**, unless remaining failures are:
1. Explicitly classified as remote-only
2. Documented in the MR description
3. Cannot be fixed locally (e.g., require GitLab-protected secrets)

If you see a CI failure on a remote pipeline for a quality job that could have been caught locally, the workflow has failed.

## 12. Jak aktualizovat CI bez parity driftu / Updating CI without drift

1. Aktualizuj canonical script (`scripts/ci/quality-full.sh`)
2. Aktualizuj `.gitlab-ci.yml` aby volal canonical script
3. Spusť `scripts/ci/quality-parity-check.sh` — musí projít
4. Spusť `scripts/ci/quality-parity-self-test.sh` — musí projít
5. Commitni obě změny ve stejném commitu

**Nikdy** neaktualizuj CI YAML bez aktualizace canonical scriptu (a naopak).

## 13. Co blokuje push / What blocks push

Pre-push hook (`.githooks/pre-push`) blokuje push pokud:

1. `scripts/ci/quality-merge-result.sh` selže
2. `mix compile --warnings-as-errors` selže
3. `mix performance.check` selže (pokud aplikace běží)
4. Quality gates selžou

Bypass mechanismy (TEAM doctrine — pouze dokumentované emergency případy):
- `SKIP_MERGE_RESULT_CHECK=1` — přeskočí merge-result validaci (WIP push)
- `SKIP_PERFORMANCE_CHECK=1` — přeskočí perf check (build lock contention)

**`SKIP_HEAVY_GATES=1` bypass NENÍ a nikdy nebyl.** Tenhle seznam ho dřív
uváděl, ale v `.githooks/pre-push` je `SKIP_HEAVY_GATES` hook-lokální proměnná
natvrdo nastavená na `0`; zvednout ji umí jedině OVĚŘENÝ Zola deploy lock.
Export `SKIP_HEAVY_GATES=1` do `git push` nikdy neměl žádný efekt.

Dokumentovaný bypass, který neexistuje, je horší než zastaralá dokumentace:
někdo ho použije, uvěří, že heavy gates byly vědomě přeskočeny, a bude se mýlit
v tom, které kontroly vlastně proběhly. Tvrzení proto mizí — přepínač se
nedoplňuje, aby dokumentace začala platit. To by byl nový bezpodmínečný
vypínač pro compile/perf/quality, což pilíř TEAM (#22) zakazuje.

## 14. Co stále vyžaduje GitLab server-side protection

Tyto věci **nemohou** být lokálně vynuceny a vyžadují GitLab server-side konfiguraci:

- Protected branches (main nemůže být force-pushed)
- Protected variables (FLY_API_TOKEN, GITLEAKS_LICENSE)
- Merge trains a pipeline requirements
- Required CI jobs pro merge approval
- Deploy environments approval workflows
- Audit log pro bypass použití

---

*Dokument aktualizován: 2026-06-02 — Local GitLab Runner First CI Enforcement mission*
*Verze: 1.0.0*
