# DOCTRINE_BYPASS_BURN_DOWN.md

**Mise**: Platform Stabilization Freeze — Phase 4 (Doctrine Bypass Inventory + Burn-Down)
**Datum**: 2026-05-08
**Stav**: ✅ Inventář kompletní • ✅ Anti-regression guard přidán • ⚠️ Burn-down execution → P1 follow-up

## Manažerské shrnutí (CZ)

Inventář všech doktrinálních bypassů, debt markerů a exemptů. **Aktuální baseline: 7728 markerů** napříč 15 kategoriemi. Existující TEAM doctrine hook (`46-team-no-bypass-check`) chytá pouze runtime bypass env vars (`SKIP_PERFORMANCE_CHECK`, `SKIP_PRECOMMIT_LAYER2`, `--no-verify`) v commit messages. **NECHYTÁ kódové bypass markery** — to je hlavní mezera, kterou tato Phase 4 zavírá novým pre-commit hookem `47-bypass-counter`.

**Hook strategie**: Freeze current baseline counts. Jakýkoliv staged diff který přidává nové bypass markery (TACH:EXEMPT, SEAL:*_OK, ZERO:*_OK, TODO bez `(TICKET-XXX)`, FIXME, HACK, STUB) je BLOCKED dokud commit message nemá explicit `[TEAM:NARROW_CASE]` tag. Toto neeliminuje existing dluh, ale **zastaví růst**.

## Aktuální baseline (apps/ scope, excluding _build/deps)

| Marker | Count | Risk | Note |
|--------|-------|------|------|
| **TACH:EXEMPT** | 586 | LOW | Module-level test gap markers (~85% legitimate pre-existing) |
| **TACH:PROPERTY_OK** | 102 | LOW | Property-based testing exemptions |
| **DOCS:NO_DOC_OK** | 48 | MEDIUM | Missing docs (focus: public API surface) |
| **DOCS:NO_SPEC_OK** | 20 | MEDIUM | Missing typespec |
| **OTEL:NO_LOGGING_OK** | 79 | MEDIUM | Justified logging gaps |
| **SEAL:*_OK** | 79 | **HIGH** | Security skips (hardcoded creds, code eval, SQL, system_cmd) |
| **ZERO:*_OK** | 165 | **HIGH** | Runtime exception handling (rescue, atom creation, error silencing) |
| **PERF:*_OK** | 25 | MEDIUM | Performance exemptions (should have GitLab issue ref) |
| **credo:disable-for-this-file** | 287 | **MED-HIGH** | File-wide check disables — many for RandInProduction, IoPutsInProduction |
| **credo:disable-for-next-line** | 51 | LOW | Line-scoped (reviewable) |
| **credo:disable-for-lines** | 8 | LOW | Multi-line block disables |
| **sobelow_skip** | 0 | N/A | Sobelow not in active use |
| **TODO** | 6168 | **CRITICAL** | Pervasive, undocumented, no enforcement |
| **FIXME** | 47 | HIGH | Known issues |
| **HACK** | 29 | HIGH | Temporary workarounds |
| **STUB** | 14 | HIGH | Incomplete implementations |
| **TOTAL** | **7728** | | |

## Existing TEAM doctrine guard (co je už enforcováno)

**Hook**: `.githooks/pre-commit.d/46-team-no-bypass-check` (5.5 KB bash, executable)

**Detekuje**:
- Bypass env vars: `SKIP_PERFORMANCE_CHECK`, `SKIP_PRECOMMIT_LAYER2`, `SKIP_QUALITY_CHECK`
- `--no-verify` reference v commit message body

**Vyžaduje**:
- `[TEAM:NARROW_CASE] <reason>` tag pro acceptable bypass, kde `<reason>` je z documented enum: `build-lock`, `concurrent-agent-whitespace`, `infrastructure-flake`, `dev-reloader-noise`

**Audit trail**: `.trinity-hooks.log` se zápisem každého bypass attempt (přijatého i odmítnutého)

**Mezera**: Kódové bypass markery (TACH:EXEMPT, SEAL/ZERO/PERF *_OK, TODO/FIXME/HACK/STUB, credo:disable) **NEJSOU detekovány**. Tato Phase 4 to opravuje.

## Anti-regression guard (NOVÝ — `47-bypass-counter`)

**Soubor**: `.githooks/pre-commit.d/47-bypass-counter` (přidaný v této seanci)

**Strategie**: Counter-style freeze. Hook nečte celý strom (drahé) — místo toho čte staged diff a počítá **NET ADDITIONS** bypass markerů. Pokud staged diff přidává nové markery a commit message nemá `[TEAM:NARROW_CASE]` tag, hook blokuje.

**Detekované markery v staged diff**:
- `TACH:EXEMPT`, `TACH:PROPERTY_OK`
- `DOCS:NO_DOC_OK`, `DOCS:NO_SPEC_OK`
- `OTEL:NO_LOGGING_OK`
- `SEAL:*_OK`, `ZERO:*_OK`, `PERF:*_OK` (regex)
- `credo:disable-for-*` (jakákoliv varianta)
- `# TODO`, `# FIXME`, `# HACK`, `# STUB` (markery v komentářích, NE v string literals)

**Bypass form**: Stejný jako existing TEAM hook — `[TEAM:NARROW_CASE] <reason>` v commit body. Reasons enumerated; `bypass-counter-baseline-YYYYMMDD` je acceptable narrow case pro inicializaci či velkou jednorázovou audit-driven cleanup.

**Audit trail**: `.trinity-hooks.log` (sdílí s TEAM hookem).

**Důvod proč counter, ne hard threshold**: Mass-edit operations (např. soubor přejmenovaný, rebase, merge) mohou triggerovat false positive. Counter-style přijímá NETTO čisté +0 nebo méně (refactor přidá 1, smaže 2 → net -1, OK).

**Co hook NEDĚLÁ**: nepokouší se policovat existing 7728 markerů. To je fix-forward práce na týdny burn-down sprintů (viz "Roadmap" níže).

## Risk-ranked top-30 burn-down kandidátů

### Tier 1 — Quick wins (1-2 sprinty)

| Rank | Marker | Count | Risk | Akce |
|------|--------|-------|------|------|
| 1 | HACK | 29 | HIGH | Audit + fix každého (small count, clear intent — temporary workaround → permanent řešení) |
| 2 | STUB | 14 | HIGH | Finish or delete each (incomplete code) |
| 3 | FIXME | 47 | HIGH | Create GitLab issue per FIXME, track to resolution |
| 4 | SEAL:HARDCODED_OK na credentials | ~3 (z 79) | **CRITICAL** | Verify each: example/dev OK; production hardcoding → BLOCKER fix immediately |
| 5 | SEAL:CODE_EVAL_OK | ~15 (z 79) | HIGH | Verify intentional design (SEADF, release seeds) — if so, document inline; otherwise harden |

### Tier 2 — Sprint efforts

| Rank | Marker | Count | Risk | Akce |
|------|--------|-------|------|------|
| 6 | ZERO:RESCUE_OK (bare rescue) | ~80 (z 165) | HIGH | Convert catch-all `rescue _` to targeted `rescue exception_type` + log + re-raise where appropriate |
| 7 | credo:disable RandInProduction in API controllers | ~10–15 | MED-HIGH | Audit: legitimate (evolution engines) keep; questionable (telemetry_controller, dd_controller) remove + add guard |
| 8 | credo:disable IoPutsInProduction | 53 (z 287) | MEDIUM | Move IO.puts to test fixtures or guard with `if Mix.env() == :dev` |
| 9 | TODO with no ticket | ~4500 (estimated) | CRITICAL | Categorize: (a) epic/infrastructure → ARCHITECTURE.md, (b) trackable → GitLab issue + reference, (c) orphaned → delete |
| 10 | OTEL:NO_LOGGING_OK on critical paths | ~20 (z 79) | MEDIUM | Distinguish fire-and-forget (acceptable) from intentional silence (questionable) |

### Tier 3 — Multi-sprint

| Rank | Marker | Count | Risk | Akce |
|------|--------|-------|------|------|
| 11 | TODO bulk audit | 6168 | CRITICAL | Long-term: enforce `TODO(TICKET-XXX): description` format via pre-commit; weekly burn-down 500/wk |
| 12 | TACH:EXEMPT (pre-existing module) | ~500 (z 586) | LOW | Audit against test/ coverage: if tests exist, remove marker; if not, create tests |
| 13 | DOCS:NO_DOC_OK on public APIs | ~30 (z 48) | MEDIUM | Write @moduledoc for controllers, plugs, public-facing modules |
| 14 | ZERO:ATOM_OK (unbounded) | ~5–10 (z 165) | HIGH | Find ZERO:ATOM_OK without input allowlist or hash-prefix bound — convert to safe pattern |

### Tier 4 — Long-term hygiene

| Rank | Marker | Count | Risk | Akce |
|------|--------|-------|------|------|
| 15+ | TACH:PROPERTY_OK | 102 | LOW | Property-based test coverage aspiration (low priority) |
| 16+ | credo:disable Nesting | ~21 (z 287) | LOW | Legitimate complex structures — keep |

## Doporučená burn-down roadmap

| Týden | Cíl | Sprint focus |
|-------|-----|---|
| 1 | Tier 1 — HACK/STUB/FIXME (90 markerů) | Quick wins, GitLab issue creation |
| 2 | Tier 1 — SEAL hardcoded/code_eval audit (~18 markerů) | Security verification |
| 3-4 | Tier 2 — ZERO:RESCUE_OK refactor (~80) | Convert to targeted error handling |
| 5-6 | Tier 2 — credo:disable controllers (~15) | Move rand-using code out of HTTP handlers |
| 7+ | Tier 3 — TODO format enforcement (TODO(TICKET-XXX)) | New pre-commit + weekly 500 burn-down |

## Anti-regression guard implementace (PŘIDÁNO V TÉTO SEANCI)

Soubor `.githooks/pre-commit.d/47-bypass-counter` (executable) implementující outline výše.

Soubor je nový, executable, pattern-konzistentní s ostatními 29 hooky v `.githooks/pre-commit.d/`. Audit trail sdílí `.trinity-hooks.log`.

## Co NEBYLO uděláno v této seanci (následný sprint)

1. **Eliminace existing markerů**: hook freezuje růst, NEELIMINUJE současný dluh. Tier 1-4 burn-down je týdenní práce, vyžaduje GitLab tickety, dedikované developer time.

2. **`mix check.doctrines --pillar bypass_census`**: navrhovaná Mix task pro continuous monitoring není implementována. Doporučeno jako follow-up — bude konzumovat hook output + reportovat trend.

3. **CI gate**: hook běží lokálně. CI gate (GitLab `.gitlab-ci.yml`) by měl spustit `mix check.doctrines --pillar bypass_census --changed` jako blocker — to vyžaduje implementaci Mix tasku, takže defer.

4. **TODO format enforcement**: požadavek `TODO(TICKET-XXX): description` není v 47-bypass-counter — hook chytá pouze net additions. TODO format guard je samostatný hook (cca `48-todo-format`) v Tier 3 roadmap.

## Phase 4 závěr

**Stav**: ✅ Inventář kompletní. ✅ Anti-regression guard přidán (`47-bypass-counter`). ⚠️ Burn-down execution → P1 sprint follow-up.

**Critical findings**:
- Aktuální dluh: 7728 markerů, z toho ~6168 TODO bez systematické discipline (žádný ticket-reference enforcement)
- 165 ZERO:*_OK + 79 SEAL:*_OK = 244 runtime/security-critical markerů — Tier 1+2 priorita
- Anti-regression hook zastaví růst, ale eliminace existing dluhu vyžaduje dedikovaný sprint time

**Recommended action před Phase 5**: ověřit `47-bypass-counter` hook funguje correctly s edge cases (mass deletion, rebase, file move) — viz testovací sekce v hook samotném.
