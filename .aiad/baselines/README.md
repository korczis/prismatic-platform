# Ratchet Baselines

This directory holds **count baselines** for the platform's quality ratchets. Each `*.count` file is the lower bound the ratchet enforces — current count must be `<=` baseline, never higher.

## 🇨🇿 Manažerské shrnutí

Adresář obsahuje pouze numerické baseline soubory, jeden řádek = jedno celé číslo. Ratchety porovnávají aktuální stav vůči těmto hodnotám a blokují push, pokud se počet zvýší. Hodnoty se aktualizují pouze směrem dolů přes `bash scripts/validate-<X>.sh --update` po doložené redukci dluhu.

## Active baselines (2026-05-03)

| File | Pillar | Validator | Current Value | What it counts |
|------|--------|-----------|---------------|----------------|
| `promo-broken-refs.count` | NLLB | `scripts/validate-promo-broken-refs.sh` | 0 | Host-absolute markdown link refs that don't resolve |
| `promo-broken-refs-unique.count` | NLLB | (same) | 0 | Unique broken target paths (vs total occurrences) |
| `fllm-fouc.count` | FLLM | `scripts/validate-fllm-fouc.sh` | 33 | Templates with `x-show` but no `x-cloak` (FOUC vulnerability) |
| `zero-bare-rescue.count` | ZERO | `scripts/validate-zero-bare-rescue.sh` | 5400 | Bare `rescue` clauses in Elixir (no typed exception class) |
| `tach-missing-tests.count` | TACH | `scripts/validate-tach-missing-tests.sh` | 2579 | Lib modules without corresponding `_test.exs` |

## Ratchet semantics

1. **Check**: `bash scripts/validate-<X>.sh check` — exits 0 if `current <= baseline`, exits 1 otherwise
2. **Update**: `bash scripts/validate-<X>.sh --update` — overwrites baseline with `current` (only ratchets DOWN; refuse if `current > baseline`)
3. **Report**: `bash scripts/validate-<X>.sh --report` — full distribution by section/file

## Wiring layers (5/5 parity per pillar)

Each ratchet wired into:
1. **Validator script** in `scripts/`
2. **Baseline file** in `.aiad/baselines/`
3. **mix.exs** `check.precommit` + `check.ci` aliases
4. **Pre-push hook** `.githooks/pre-push-validation` (with `<X>_RATCHET_SKIP=1` escape hatch)
5. **CI workflow** standalone job in `.github/workflows/ci.yml`

## Pattern reference

Full ratchet pattern documentation: [`.claude/patterns/RATCHET_PATTERN.md`](../../.claude/patterns/RATCHET_PATTERN.md)

## Reduction roadmap

Each baseline represents ACCUMULATED legacy debt. Reduction campaigns (multi-week per-app) drive baselines downward; ratchet enforcement prevents regression.

| Pillar | Goal | Effort estimate |
|--------|------|-----------------|
| NLLB | Stay at 0 | Maintenance |
| FLLM | 33 → <10 | x-cloak addition to ~25 templates (1-2 sessions) |
| ZERO | 5400 → <1000 | Per-app typed exception campaign (4-6 weeks) |
| TACH | 2579 → <500 | Test scaffolding for top-3 apps (prismatic+web+sparkline = 1392, ~54%) |

## Pre-existing pillar enforcement

Ratchets COMPLEMENT (don't replace) existing pre-commit doctrine hooks in `.githooks/pre-commit.d/`:
- `42-nllb-enforcement` — per-staged-file blocking for NLLB violations
- `10-fllm-compliance` — per-staged-file FLLM gate
- `22-zero-enforcement` — per-staged-file ZERO checker
- `20-tach-enforcement` — per-staged-file TACH checker

Pre-commit hooks block NEW violations at commit time. Ratchets enforce baseline invariant at push/CI time across full content scan.

## HYGIENE Root-Artifact Check (advisory, no baseline)

**Type**: Advisory only (does NOT block push). No `.count` baseline file — this is a state-cleanup helper, not a regression ratchet.

**Pattern**: build/test/deploy loops repeatedly drop `*.tar.gz`, `*.log`, `*.tmp`, `tar.gz.manifest.json` at repo root. All gitignored, but accumulate disk space (167MB observed in cycle-7 cleanup, four separate cleanups in 8h).

**Wiring**:
- Script: `scripts/hygiene-root-artifacts.sh` (modes: `--dry-run` / `--force` / `--check`)
- Pre-push: `.githooks/pre-push-validation` runs `--check` (advisory output, exit 0 always)
- Manual cleanup: `bash scripts/hygiene-root-artifacts.sh --force`
- Skip in pre-push: `HYGIENE_RATCHET_SKIP=1 git push`

**Why advisory, not blocking**: artifacts are gitignored — they never leave the local working tree, so cannot regress on remote. Goal is reclamation reminder, not regression prevention.

**🇨🇿 Účel**: pravidelné připomenutí, že v pracovním stromu se hromadí lokální artefakty (sestavovací archivy, logy z hooků). Push neblokuje, jen zobrazí výpis a velikost. Cleanup odpaluje vývojář ručně pomocí `--force` po vlastním uvážení.
