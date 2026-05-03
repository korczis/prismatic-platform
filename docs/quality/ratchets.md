# Ratchety: provoz a údržba kvalitních bran

**Verze**: 1.0.0
**Naposledy aktualizováno**: 2026-05-03
**Pilíř**: Quality enforcement (cross-pillar — NLLB / FLLM / ZERO / TACH)
**Doktrína**: Monotónní pokles — počet porušení může klesat, ale nesmí růst

---

## 🇨🇿 Manažerské shrnutí

**Ratchet (rohatka)** je validátor sledující baseline, který povoluje POUZE monotónní snižování počitatelné metriky kvality. Počet porušení může klesat nebo stagnovat, ale jakýkoli RŮST zablokuje pre-commit / pre-push / CI. Doplňuje per-soubor blokační hooky (které brání NOVÉ špíně) tím, že sleduje **REMEDIAČNÍ pokrok** na celém stromu.

**Tento dokument** je **operátorská příručka** — návod, jak existující ratchety udržovat, jak interpretovat selhání, a jak bezpečně aktualizovat baseline. Pro **návrh nových ratchetů** (klonování patternu, decision matrix) viz [`.claude/patterns/RATCHET_PATTERN.md`](../../.claude/patterns/RATCHET_PATTERN.md).

---

## English Summary

A **ratchet** is a baseline-tracking validator that allows ONLY monotonic decrease of a counted quality metric. Violation count can drop or stay flat, but ANY increase blocks pre-commit / pre-push / CI. Complements per-file blocking hooks (which prevent NEW dirt) by tracking **REMEDIATION progress** on the full tree.

**This document** is the **operator runbook** — how to maintain active ratchets, interpret failures, and safely update baselines. For **designing new ratchets** (pattern cloning, decision matrix), see [`.claude/patterns/RATCHET_PATTERN.md`](../../.claude/patterns/RATCHET_PATTERN.md).

---

## Aktivní ratchety / Active ratchets

| Pilíř / Pillar | Metrika / Metric | Baseline | Validator | Baseline file |
|---|---|---|---|---|
| **NLLB** broken refs | Host-absolute `/section/slug/` 404s | 0 | `validate-promo-broken-refs.sh` | `.aiad/baselines/promo-broken-refs.count` |
| **NLLB** broken images | Markdown image refs to missing assets | 161 | `validate-promo-broken-images.sh` | `.aiad/baselines/promo-broken-images.count` |
| **FLLM** FOUC | Alpine.js `x-show` without `x-cloak` | 33 | `validate-fllm-fouc.sh` | `.aiad/baselines/fllm-fouc.count` |
| **ZERO** bare rescue | `rescue _ ->` / `rescue e ->` without typed exception | 5400 | `validate-zero-bare-rescue.sh` | `.aiad/baselines/zero-bare-rescue.count` |
| **TACH** missing tests | Lib modules without `_test.exs` companion | 2579 | `validate-tach-missing-tests.sh` | `.aiad/baselines/tach-missing-tests.count` |

Total enforced metric: **8,173 violations** across all baselines (as of 2026-05-03).

---

## Tři režimy validátorů / Three modes

Každý validátor má stejný 3-režim kontrakt:

```bash
bash scripts/validate-<pillar>.sh check     # Default — exit 1 if current > baseline
bash scripts/validate-<pillar>.sh --update  # Overwrite baseline with current count
bash scripts/validate-<pillar>.sh --report  # Full violation distribution
```

**Exit codes:**
- `0` — current ≤ baseline (no regression)
- `1` — current > baseline (REGRESSION; commit/push blocked)
- `2` — usage error (unknown mode)

---

## Bezpečná aktualizace baseline / Safe baseline updates

### Kdy aktualizovat / When to update

1. **Po dokumentované remediaci** — opravil jsi 50 broken refs? Spusť `--update` po každém zelném commitu, ne před.
2. **Vlastní feature větev**, NIKDY na main bez review.
3. **S commit message** popisujícím dělta: `refactor: reduce NLLB baseline 100 → 50 (50 refs fixed)`.

### Jak aktualizovat / How to update

```bash
# 1. Validate the reduction is real
bash scripts/validate-<pillar>.sh check
bash scripts/validate-<pillar>.sh --report  # Visual sanity check

# 2. Update baseline file
bash scripts/validate-<pillar>.sh --update

# 3. Commit with explicit reduction in message
git add .aiad/baselines/<pillar>.count
git commit -m "refactor(<scope>): reduce <pillar> baseline N → M"
```

### Anti-patterny / Anti-patterns

❌ **NEAKTUALIZUJ baseline ke skrytí regrese.** Pokud `current > baseline`, oprav porušení, neaktualizuj číslo.

❌ **NEAKTUALIZUJ baseline na sdílené větvi bez review.** Tým nezíská přehled, kdy debt klesl.

❌ **NEPOUŽÍVEJ `--no-verify` k obejití pre-commit.** Trénuje to tým bypassovat — ratchet tím přestane mít smysl.

✅ **DEKREMENTUJ baseline jen po validaci, že redukce je skutečná** (ne přeskupený kód, ne přejmenovaný soubor, ne smazaný soubor jako "fix").

---

## Triage selhání / Failure triage

### Symptom: Pre-commit/pre-push blokuje s "ratchet failed"

```
[FAIL] validate-zero-bare-rescue.sh: baseline 5400 exceeded (5417 found)
```

**Co dělat:**

1. Spusť report: `bash scripts/validate-zero-bare-rescue.sh --report`
2. Diff vs. last-good: `git stash && bash scripts/validate-zero-bare-rescue.sh --report > /tmp/before.txt && git stash pop && bash scripts/validate-zero-bare-rescue.sh --report > /tmp/after.txt && diff /tmp/before.txt /tmp/after.txt`
3. Najdi nově přidané porušení v diffu → oprav v místě nebo doplň marker (`# ZERO:RESCUE_OK`).
4. Re-run check: `bash scripts/validate-zero-bare-rescue.sh check`

### Symptom: Marker nefunguje (porušení stále počítáno)

Markery jsou **line-scoped ±3 řádků** (ZERO, FLLM) NEBO **file-scoped** (TACH:EXEMPT, NLLB:IMG_OK). Verifikuj:

| Pilíř | Marker | Scope |
|---|---|---|
| ZERO | `# ZERO:RESCUE_OK` / `# ZERO:BARE_RESCUE_OK` | Line ±3 |
| ZERO | `# ZERO:EXEMPT` | File-scoped |
| FLLM | `<!-- FLLM:FOUC_OK -->` | Line ±3 |
| TACH | `# TACH:EXEMPT` (in lib file) | File-scoped |
| NLLB-images | `<!-- NLLB:IMG_OK -->` | File-scoped |
| NLLB-refs | `<!-- NLLB:ABS_OK -->` | File-scoped |

**Pokud marker selhává**, zkontroluj že je v rozsahu (line ±3) a spusť `--report` — ratchety markery přeskakují, takže by se porušení nemělo objevit ve výpisu.

### Symptom: False positive (count nesouhlasí s vizuální kontrolou)

```
$ validate-zero-bare-rescue.sh --report
[WARN] Counted 5450, but visual inspection shows ~40 real violations
```

**Příčina:** edge case v awk look-ahead logice (např. multi-line rescue blok přes lambda hranice).

**Co dělat:**
1. Spusť test suite validátoru: `bash test/scripts/test-validate-<pillar>.sh`
2. Pokud testy projdou, ale skutečný kód false-positivuje, otevři issue se sample souborem.
3. Dočasné řešení: aplikuj file-scoped marker se zdůvodněním.

---

## Triple defense / Trojitá obrana

Každý ratchet pilíř má 3 vrstvy enforcementu:

1. **Per-file hook** (`.githooks/pre-commit.d/`) — blokuje NOVÉ porušení v staged souborech (pre-commit)
2. **Ratchet validator** (`.aiad/baselines/<pillar>.count` + `scripts/validate-<pillar>.sh`) — vynucuje monotónní pokles na celém stromu (pre-push + CI)
3. **CI self-test** (`test/scripts/test-validate-<pillar>.sh` přes job v `.github/workflows/ci.yml`) — chrání samotný validátor před refactoringem

Ani jeden bez ostatních. Pokud jeden selže, druhé dva zachytí. Pokud potřebuješ výjimku, použij marker, ne `--no-verify`.

---

## CI integration points

### Where ratchets run / Kde se ratchety spouštějí

| Vrstva / Layer | Kdy / When | Konfigurace / Config |
|---|---|---|
| Pre-commit (advisory) | Před commitem / Before commit | `.githooks/pre-commit.d/` |
| Pre-push (blocking) | Před push / Before push | `.githooks/pre-push-validation` |
| CI standalone (blocking) | Na PR/main push | `.github/workflows/ci.yml` jobs `nllb-ratchet-test`, `fllm-ratchet`, `zero-ratchet`, `tach-ratchet`, `nllb-broken-images-ratchet` |
| Local dev | Kdykoli / Any time | `mix check.precommit` + `mix check.ci` |

### Escape hatches (pre-push only)

Per-pilíř environment proměnná pro skip během onboardingu:

```bash
ZERO_RATCHET_SKIP=1 git push   # Skip ZERO bare-rescue ratchet
TACH_RATCHET_SKIP=1 git push   # Skip TACH missing-tests ratchet
FLLM_RATCHET_SKIP=1 git push   # Skip FLLM x-cloak ratchet
NLLB_RATCHET_SKIP=1 git push   # Skip NLLB broken-refs ratchet
```

**CI ratchety nemají skip env var** — záměrně. Local skip je advisory; CI ne.

---

## Roadmap redukce / Reduction roadmap

| Pilíř | Current | Target | ETA |
|---|---|---|---|
| NLLB broken refs | 0 | 0 (maintain) | — |
| NLLB broken images | 161 | < 50 | 2026-Q3 |
| FLLM FOUC | 33 | 0 | 2026-Q2 |
| ZERO bare rescue | 5400 | < 1000 | 2026-Q4 (per-app campaign, ~150-200/týden) |
| TACH missing tests | 2579 | < 500 | 2026-Q4 (top-3 apps = 54% debt: prismatic 768 + prismatic_web 454 + sparkline 170) |

**Top reduction opportunities:**
- ZERO: per-app typed-exception sweep (start with prismatic_claude/healing_engine.ex pattern from cycle 7)
- TACH: prioritize apps with highest absolute count
- FLLM: zero-target reachable in 1 sprint (33 files, mechanical x-cloak addition)

---

## Časté chyby / Common mistakes

### Mistake 1: Aktualizace baseline bez remediace / Update without remediation

```bash
# ❌ ŠPATNĚ — current 5450, ty updateneš baseline na 5450
bash scripts/validate-zero-bare-rescue.sh --update
# Výsledek: ratchet teď vynucuje 5450 (vyšší debt floor!)

# ✅ SPRÁVNĚ — nejdřív redukuj 5450 → 5300, pak update
git checkout -b refactor/zero-typed-exceptions
# ... fix violations ...
bash scripts/validate-zero-bare-rescue.sh --update  # Now writes 5300
git commit -m "refactor: typed exceptions, ZERO 5450 → 5300"
```

### Mistake 2: File-scoped marker pro line problem / File-scoped marker for line problem

```elixir
# ❌ Marker exemption se vztahuje na CELÝ soubor, ale chceš jen 1 řádek
# defmodule MyMod do
#   # ZERO:EXEMPT  # <-- exempts the whole file!
#   def foo do
#     try do x rescue _ -> :ok end  # bare rescue here
#     try do y rescue _ -> :ok end  # AND here — both exempted!
#   end
# end

# ✅ Použij line-scoped marker (±3 lines):
def foo do
  try do
    x
  rescue
    # ZERO:RESCUE_OK — explicit reason: callback may raise UncaughtThrowError
    _ -> :ok
  end
end
```

### Mistake 3: `--no-verify` jako "rychlá oprava" / `--no-verify` as "quick fix"

```bash
# ❌ git push --no-verify
# Trains team to bypass; ratchet eventually broken-by-default; debt grows silently.

# ✅ Buď oprav porušení, nebo přidej marker se zdůvodněním, nebo použij ENV skip
# (skip je advisory pre-push only, CI vždy enforces)
```

---

## Validační testy / Validator tests

Každý ratchet má self-test v `test/scripts/test-validate-<pillar>.sh`. Testy ověřují **load-bearing invariants** (typicky 5–10 invariantů per validator). Spustit lokálně:

```bash
bash test/scripts/test-validate-promo-broken-refs.sh   # 8 invariants, ~10s
bash test/scripts/test-validate-fllm-fouc.sh           # ~5s
# etc.
```

CI běží `nllb-ratchet-test` job na každém PR (mirror pattern propagovat na ostatní pilíře).

---

## Viz také / See also

- [`.claude/patterns/RATCHET_PATTERN.md`](../../.claude/patterns/RATCHET_PATTERN.md) — Generator spec (architects designing new ratchets)
- [`.aiad/baselines/README.md`](../../.aiad/baselines/README.md) — Active baselines + tracking
- [`.aiad/policies/cze-czech-language-excellence.policy.md`](../../.aiad/policies/cze-czech-language-excellence.policy.md) — CZE pilíř #19 governance docs standard
- Validator scripts: `scripts/validate-<pillar>.sh`
- Validator tests: `test/scripts/test-validate-<pillar>.sh`
