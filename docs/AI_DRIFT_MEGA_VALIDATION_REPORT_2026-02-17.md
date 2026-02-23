# AI Drift Engine — Mega Validation Report

**Datum**: 2026-02-17
**Harness**: ARCHER SUPREME Mega Validation Harness v2.0.0
**Server**: http://localhost:4003 (`/api/v1/drift/detect`)
**Dataset**: `artifacts/ai_drift_cases.jsonl` (12 000 cases celkem)

---

## Souhrnné výsledky (3 profily)

| Profile | Cases | PASS | FP | FN | Contradictions | Errors | FPR | Threshold | FPR Gate | TPR MS | TPR VS | P50 | P95 |
|---------|-------|------|-----|-----|----------------|--------|-----|-----------|----------|--------|--------|-----|-----|
| **balanced** | 12 000 | 10 629 | 1 344 | 16 | 0 | 11 | 0.2064 | ≤0.01 | ❌ FAIL | 97.75% | 84.89% | 886ms | 1859ms |
| **strict** | 1 000 ⚠️ | 919 | 69 | 0 | 4 | 8 | 0.069 | ≤0.005 | ❌ FAIL | — | — | 64ms | 161ms |
| **lenient** | 1 000 ⚠️ | 796 | 200 | 0 | 0 | 4 | 0.200 | ≤0.03 | ❌ FAIL | — | — | 65ms | 154ms |

> ⚠️ strict a lenient byly spuštěny jako sample (1 000/12 000 cases). TPR nebylo měřeno (sample neobsahoval MEAN_SHIFT/VAR_SHIFT cases).

---

## Run IDs a artefakty

| Profile | Run ID | Out Dir | CSV rows | CSV size |
|---------|--------|---------|----------|----------|
| balanced | `20260217_074643` | `artifacts/mega_runs/20260217_074643/balanced/` | 12 001 | 1.1 MB |
| strict | `20260217_074644` | `artifacts/mega_runs/20260217_074644/strict/` | 1 001 | 87 KB |
| lenient | `20260217_074644` | `artifacts/mega_runs/20260217_074644/lenient/` | 92 KB | 92 KB |

---

## Balanced (12 000 cases) — detailní breakdown

### Celkové výsledky
- **PASS**: 10 629
- **FALSE POSITIVE**: 1 344
- **FALSE NEGATIVE**: 16
- **CONTRADICTION**: 0
- **ERROR**: 11

### Podle typu case

| Type | Total | Pass | FP | FN | Error | Success Rate |
|------|-------|------|----|----|-------|--------------|
| NO_DRIFT | 3 600 | 2 854 | 743 | — | 3 | 79.36% |
| MEAN_SHIFT | 3 600 | 3 519 | 81 | 0 | 0 | 97.75% |
| VAR_SHIFT | 3 600 | 3 056 | 520 | 16 | 8 | 84.89% |

### Hard Stop Conditions

| Podmínka | Status | Detail |
|----------|--------|--------|
| Contradictions (p<α but drift=false) | ✅ PASS | 0 cases |
| FPR ≤ 0.01 (balanced profile) | ❌ FAIL | FPR = 0.2064 |
| Non-determinism | ✅ PASS | 0 failures (100/100 deterministických) |
| Crashes/Timeouts | ⚠️ WARNING | 11 errors |

---

## Strict (1 000 sample) — detailní breakdown

- PASS: 919 | FP: 69 | FN: 0 | Contradictions: **4** | Errors: 8
- FPR: 0.069 (threshold ≤0.005) → **FAIL**
- **CRITICAL**: 4 contradictions (p<α but drift=false)
- Determinism: 0 failures

---

## Lenient (1 000 sample) — detailní breakdown

- PASS: 796 | FP: 200 | FN: 0 | Contradictions: 0 | Errors: 4
- FPR: 0.200 (threshold ≤0.03) → **FAIL**
- Determinism: 0 failures

---

## Analýza problémů

### 1. FPR — False Positive Rate (kritický)
FPR ~20% je zásadní problém napříč všemi profily. Systém označuje ~20% NO_DRIFT případů jako drift.

**Možné příčiny:**
- Příliš nízký detekční práh (threshold) pro statistické testy
- Baseline je příliš krátká → statistické testy detekují "drift" i v normálním šumu
- Anderson-Darling / Cramér-von Mises testy jsou příliš citlivé pro dané distribuce v datasetu

### 2. Latence balanced vs strict/lenient
- balanced P50: **886ms** vs strict/lenient: **64–65ms**
- Příčina: balanced cases v datasetu pravděpodobně mají větší payload (více observations) nebo buildují větší baseline

### 3. VAR_SHIFT TPR 84.89% vs MEAN_SHIFT 97.75%
- Variance shift je těžší detekovat — testy jsou optimalizovány pro mean shift
- 16 false negatives a 8 errors u VAR_SHIFT

### 4. Strict contradictions (4 cases)
- Statistický test vrátil p<α (drift detekován na úrovni testu), ale orchestrátor vrátil `drift=false`
- Bug v orchestration layer nebo v logice agregace signálů

---

## Doporučení (prioritizováno)

| P | Issue | Doporučení |
|---|-------|-----------|
| P0 | FPR 20% | Zvýšit detekční práh (α) nebo vyžadovat více signálů pro pozitivní detekci |
| P0 | Strict contradictions | Debugovat orchestration layer — proč p<α nevede k drift=true |
| P1 | VAR_SHIFT FP (520/3600) | Kalibrovat Cramér-von Mises / Levene test threshold |
| P1 | Latence balanced 886ms | Profilovat pipeline pro velké payloady |
| P2 | 11 errors (balanced) | Zkontrolovat error logy v `failures/json/` |

---

## Determinism

Všechny 3 profily: **0 determinism failures**. Systém je plně deterministický.

---

## Příkazy pro reprodukci

```bash
# Balanced — 12 000 cases (full)
bash scripts/ai_drift/mega_validate.sh \
  --base-url http://localhost:4003 \
  --endpoint /api/v1/drift/detect \
  --profile balanced \
  --cases artifacts/ai_drift_cases.jsonl \
  --out artifacts/mega_runs

# Strict — 1 000 sample
bash scripts/ai_drift/mega_validate.sh \
  --base-url http://localhost:4003 \
  --endpoint /api/v1/drift/detect \
  --profile strict \
  --cases artifacts/ai_drift_cases.jsonl \
  --limit 1000 \
  --out artifacts/mega_runs

# Lenient — 1 000 sample
bash scripts/ai_drift/mega_validate.sh \
  --base-url http://localhost:4003 \
  --endpoint /api/v1/drift/detect \
  --profile lenient \
  --cases artifacts/ai_drift_cases.jsonl \
  --limit 1000 \
  --out artifacts/mega_runs
```

---

*Generováno: 2026-02-17 | ARCHER SUPREME Mega Validation Harness v2.0.0*
