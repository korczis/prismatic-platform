# ADR-034: Migration Roadmap & Deletion Strategy (Phase 07)

> 🇨🇿 **Shrnutí**: Toto ADR krystalizuje výstup 12-agentní PRODUCT REFOUNDATION mise (2026-07-21)
> do závazné migrační mapy: **v jakém pořadí** se platforma konsoliduje na case-centric osu
> s provenance páteří, **které apps** to zasáhne, **jaká rizika** to nese a **jak se maže** —
> fyzicky, po jedné app, s kompilátorem jako rozhodčím, nikdy deklarativně. Klíčový red-team
> poznatek, který toto ADR kodifikuje: repo má doložený *hřbitov unifikací* (3 „unified Artifact"
> modely bez adopce, osiřelá `Nexus.Canonical`, prompt-hub smazaný v `4a6c46e1c1` s −12 857 řádky) —
> proto každá „ONE X" iniciativa musí mít (a) fyzické smazání konkurenčních X a (b) test, který
> selže při obejití. Cílový stav se vyjadřuje **měřitelnými ratchety, ne stop-the-world programem**.

- **Status**: Proposed
- **Date**: 2026-07-21
- **Phase**: Phase 07 (migration & deletion umbrella — navazuje na P0 slice ADR-028)
- **Evidence**:
  - 12-agentní syntéza: `.claude/session-context/2026-07-21-archer-supreme-product-refoundation-session.md`
    (roadmap agent 9, deleční audit agent 3, doktrinální agent 11, red-team agent 7; Updates 1-3 = aktuální stav implementace)
  - Charter: `.claude/session-context/2026-07-20-phase-07-case-centric-consolidation-charter.md` (5/5 OQ vyřešeno)
  - [ADR-028 — Provenance Spine — Chain of Custody](./ADR-028-provenance-spine-chain-of-custody.md) vč. Amendmentu 1 (revidovaného)
- **Depends on**: ADR-028 (P0 spine); nedotýká se Phase 06 (ADR-027 boundary)
- **Relates to**: `docs/doctrine/OPERATIONAL_DISCIPLINE.md` (one wedge first, anti-mythology, no uncontrolled sprawl)

---

## 1. Migration sequence (stav k 2026-07-21)

> 🇨🇿 Pořadí přebírá charter (P0→P1→P1,5→P2→P3) a aktualizuje jej o reálný stav: **P0 workstreamy
> W1, W4, W2 a W3 jsou HOTOVÉ** ve worktree `claude-provenance-spine-20260720-221250`
> (necommitnuto; validováno: `mix compile --warnings-as-errors` čistý, provenance testy 72/72,
> DD emission 6/6, DD suite 276/276, custody 9/9). Zbývá W5 a commit/merge.

Náročnost: S (< 1 den) · M (1-3 dny) · L (1-2 týdny) · XL (rozprostřeno přes více cyklů).

| # | Slice | Obsah | Náročnost | Riziko | Závislosti | Doktríny |
|---|-------|-------|-----------|--------|------------|----------|
| ✅ | **P0.W1** | `provenance_artifacts` + append-only kontext `ProvenanceArtifacts` v `prismatic_osint_core`, producenti `ToolExecutor` + DD | — (hotovo) | — | ADR-028 Am. 1 (revidovaný) | ZERO, NMND |
| ✅ | **P0.W4** | Transakční `ToolRunStore` (`Ecto.Multi`, bounded retry, `{:error, :provenance_write_failed}`) | — (hotovo) | — | W1 | ZERO, PERF |
| ✅ | **P0.W2** | `provenance_assertions` + emise z normalizace | — (hotovo) | — | W1 | ZERO, TACH |
| ✅ | **P0.W3** | FK chain of custody: `dd_evidence_items` custody sloupce + ratchet changeset, `ir_results.artifact_hashes`, `epistemic_reports.claims` | — (hotovo) | — | W1, W2 | NMND, TACH |
| 1 | **P0.W5** | `report_manifests` (immutable, ED25519 přes `Crypto.Signer`, generalizace Catch patternu) + `ProvenanceManifests.verify/1` + **E2E custody-walk akceptační test = NCLB gate** | **M** | nízké (aditivní; cross-repo custody je logická reference — test to musí explicitně krýt) | W1-W4 | NCLB, SEAL, TACH |
| 2 | **P0.commit** | Commit + merge worktree do main (`just wt-merge`), GITL issue linkage | **S** | nízké | W5 zelený | GITL, WOS, TEAM |
| 3 | **P0.doktrína** | ZERO move-detekce (`git diff -M -C` v ratchet hooku) + ABSP pilíř (policy/hook/manifest) + NCLB primitives manifest (`compute_primitives/0`) | **M** | střední (změna enforcement infrastruktury) | žádné (∥ s W5) | ZERO, NCLB, ABSP (nový) |
| 4 | **P1.1** | `PrismaticCore.Transformation` behaviour — „One Engine, Two Kinds, Explicit Escapes" (`:acquisition`, `:derivation`); adapter-first: `Tool`/`Source` delegují, 272 tools kompiluje beze změn; forcing function dle red-teamu | **M/L** | střední (hřbitov unifikací — viz risk matrix) | P0.commit | NMND, NWB, CDUP |
| 5 | **P1.3** | Case konsolidace: `Investigations.Case` kanonický; `DecisionCase` fold-in (evidence↔hypothesis vrstva); **user FK** (prerekvizit T2 revenue); oprava CDUP `dd_findings` (2 schémata / 1 tabulka); import korpusu `.claude/dd-cases/` + `cases/` přes `CanonicalCase.from_manifest_path/1` | **L** | střední (merge tažený importem reálného korpusu — ne deklarace) | P0.commit; **∥ s P1.1 v disjunktním worktree** | CDUP, NMND, WOS |
| 6 | **P1.2** | `transformation_runs` — jednotná run tabulka **s cost sloupci** (provenance spine A cost ledger v jednom řádku; per-case marže = SQL dotaz) | **M** | nízké | P1.1 | ZERO, PERF, OTEL |
| 7 | **P1.4** | `PromptLibrary` adapter jako první first-class Transformation — **až po dokončení Phase 06** (de-mock, EEx removal) | **M** | nízké | P1.1 + Phase 06 done | NWB (žádné reopening Phase 06) |
| 8 | **P1,5** | **Continuous Case** (watchlist = Case s re-run politikou, scheduled re-runs, diff/alert) — jediný genuinní new build; **start vázaný na první platící episodické zákazníky** (byznys korekce: revenue-kriticky podhodnocen) | **L** | střední | P1.2, P1.3 | ZERO, PERF |
| 9 | **P2.1** | Entity ontologie: Entity jako 6. primitiv, adopce `Nexus.Canonical` ID space, jedna relationship vocabulary, 1 confidence algebra (místo 3+) | **L/XL** | vysoké (dnes 5+ enum systémů, 6+ resolution implementací) | P1.3 | CDUP, NMND |
| 10 | **P2.2** | Workflow konsolidace: 5 orchestrátorů → 1 (napojit existující `Prismatic.Orchestrator.Artifact` + `WorkflowEngine`, ne stavět znovu); `dd-investigate` freeze v1.0.0 → rozřez na 3 části → v2 | **L** | střední | P1.1, P1.2 | NWB, CDUP |
| 11 | **P2.3** | **Fyzické mazání HISTORICAL apps** — po jedné, kompilátor jako rozhodčí, ABSP ratchet (`active_apps.count` smí jen klesat); vč. konvergence `artifact_storage` do jednotného artifact modelu (P2 rozhodnutí per ADR-028 Am. 1) | **XL** (rozprostřeno) | střední per app / nízké kumulativně | P0.doktrína (ZERO move-detekce!), průběžně od P1 | ABSP, ZERO, HYGIENE |
| 12 | **P3.1** | UI: jeden Case workspace LiveView (hypothesis ledger, approval queue, 1 Cytoscape místo 3, transformation log, ED25519 decision sign-off); 577 live routes → ~25 route definic | **L** | nízké (až po doméně) | P1.3, P2.1 | FLLM, PERF |
| 13 | **P3.2** | Externí positioning: sankcionovaný slovník (`sites/promo/config.toml`); „Cognitive OS" nikdy externě; „full provenance" claim až po NCLB gate (P0.W5) | **S/M** | nízké | P0.W5 (claim), P3.1 | NCLB, anti-mythology |

**Kritická cesta**: P0.W5 → P0.commit → (P1.1 ∥ P1.3) → P1.2 → P1,5. Zdržení P0 se měří ve dnech,
ne týdnech — Aleph Pro obsazuje stejný trh v 2026.

---

## 2. Repository impact matrix

> 🇨🇿 Dotčené apps per fáze — z delečního auditu (agent 3) a roadmap agenta (agent 9). „Dotčené"
> = mění se kód/schéma; mazání je samostatně v sekci 5.

| Fáze | Dotčené apps | Charakter zásahu |
|------|--------------|------------------|
| **P0** (spine) | `prismatic_osint_core` · `prismatic_dd` · `prismatic` (migrations, investigations/report moduly) · `prismatic_web` (migrace PrismaticWeb.Repo) · `prismatic_storage_core` (contracts, read-only reference) | Aditivní: +3 tabulky, custody sloupce, transakční hot-path v `ToolRunStore` |
| **P0.doktrína** | `.githooks/pre-commit.d/` · `.aiad/policies/` · `.aiad/absorption/` · PlatformTruth moduly | Enforcement infrastruktura (ZERO move-detekce, ABSP, primitives manifest) |
| **P1** | `prismatic_core` (Transformation behaviour — zero-dep leaf, OQ3) · `prismatic_osint_core` (Tool adapter, 272 tools beze změny) · `prismatic_dd` (Source adapter; `dd_cases` = migration source; CDUP fix `dd_findings`; DecisionCase fold-out) · `prismatic` (`Investigations.Case` kanonický, user FK, PromptLibrary adapter) · `prismatic_power_graph` (generalizace: `dd_cross_reference.ex` → `prismatic_dd`, type-widening, OQ4) | Konsolidační: adapter-first, merge tažený importem korpusu |
| **P1,5** | `prismatic` (watchlist/re-run/diff-alert nad kanonickým Case) | Nový build (jediný) |
| **P2** | `prismatic_nexus` (`Canonical` adopce) · `prismatic_power_graph` (1 graf engine) · orchestrační vrstva (5→1) · **ABSORB set 25 apps** (fold-in do CORE) · **HISTORICAL set 38 apps** (freeze → fyzické mazání) | Absorpce + mazání pod ABSP ratchetem |
| **P3** | `prismatic_web` (577 routes → ~25) · `sites/promo` (positioning) | UI + externí jazyk |

**Nedotčené (invariant)**: Phase 06 worktree/soubory (ADR-027 boundary) až do jeho dokončení;
`Catch.Case` zůstává samostatný bounded context (OQ5 — adoptují se jeho patterny, ne app).

---

## 3. Risk matrix

| # | Riziko | Dopad | Pravděpodobnost | Mitigace |
|---|--------|-------|-----------------|----------|
| 1 | **ZERO ratchet bez move-detekce** — přesun souboru se počítá jako nová violation; absorpce `apps/prismatic` (~65 % z 5 303 baseline violations) je bez toho ekonomicky nemožná | **P0 doktrinální blocker** celé deleční strategie | jistota (změřeno agentem 11) | `git diff -M -C` move-detekce v ratchet hooku **před první absorpcí** (slice P0.doktrína); žádná absorpce CORE-dotčených apps dřív |
| 2 | **Hřbitov unifikací** — „ONE X" deklarace bez adopce; doloženo: 3 „unified Artifact" modely bez producenta, `Nexus.Canonical` osiřelá (1 konzument), prompt-hub postavený a nikdy nezapojený (smazán `4a6c46e1c1`, −12 857 řádků) | nová abstrakce = 4. paralelní implementace místo náhrady | vysoká (base rate v tomto repu) | **Red-team pravidlo (závazné)**: každá „ONE X" iniciativa musí mít (a) fyzické smazání konkurenčních X v témže tažení, (b) CI test, který selže při obejití (např. „právě 1 RAW artifact store") |
| 3 | **Aleph Pro timing** — OCCRP komercializuje tutéž motion (living case workspace) do téhož trhu v 2026 | ztráta wedge (Czech DD SME) dřív, než existuje provenance claim | střední-vysoká | Shipnout P0 okamžitě (dny, ne měsíce); refoundation jako ratchety, ne stop-the-world; „full provenance" claim odemknout NCLB gatem co nejdřív |
| 4 | **Solo kapacita** — jeden vývojář, 96 apps, XL mazací program | rozpracované fronty, nic doručeno | střední | Shippable slices S/M s vlastními gaty; disjunktní worktrees (WOS) pro ∥ práci (P1.1 ∥ P1.3); mazání po jedné app; ratchety drží pokrok i při přerušení |
| 5 | **Artifact store konvergence** — `artifact_storage` (derived, `apps/prismatic`) vs `provenance_artifacts` (raw, `osint_core`); riziko 5. paralelního store; směr závislostí zakazuje jediný store v `apps/prismatic` | fragmentace evidence vrstvy = zborcení provenance claimu | střední | ADR-028 Amendment 1 (revidovaný): právě **jeden RAW acquisition store** (CI gate), `artifact_storage` evidován jako derived store, fold-in = explicitní P2 rozhodnutí |
| 6 | **Kolize s Phase 06** — předčasné force-fit PromptLibrary do Transformation | reopening rozpracované fáze, dvojí rozbité | nízká | P1.4 sekvencován **až po** Phase 06 done; adapter, ne zásah do internals (ADR-027 non-goals) |
| 7 | **Mazání podle deklarace místo kompilace** — smazat app, na kterou něco živého sahá | runtime breakage, rollback churn | střední | Red-team zásada: mazat po jedné app, `mix compile --warnings-as-errors` + testy jako rozhodčí; ABSP tombstone + manifest drží auditní stopu |

---

## 4. Compatibility strategy

> 🇨🇿 Platforma je pre-launch (OQ2: žádná produkční data, schema-merge režim, riziko LOW) —
> kompatibilitní strategie proto **není** o zpětné kompatibilitě běžících nasazení, ale o tom,
> jak migrovat 272+ implementací a legacy data bez big-bang přepisů a bez porušení NWB.

1. **NWB — žádné shimy, žádná zpětná kompatibilita.** Nezavádí se kompatibilitní vrstvy „na
   přechodnou dobu". Jediná povolená forma koexistence je **adapter jako permanentní
   architektura**: `PrismaticOsintCore.Tool` a `PrismaticDd.Source` delegují na
   `PrismaticCore.Transformation`, takže 272 tool modulů kompiluje beze změny — adapter je cílový
   stav (behaviour + doménová specializace), ne dočasný můstek, který by NWB zakazoval.
2. **Grandfathering přes ratchet changesety** (vzor ZERO bare-rescue baseline,
   `.aiad/baselines/zero-bare-rescue.count`): existující řádky/violations se nedotýkají, **nové
   zápisy musí splnit nový kontrakt**. Už nasazeno v P0.W3 (`EvidenceItem` custody ratchet:
   `changeset.data.id == nil` ⇒ vynucení; `epistemic_reports.claims` prázdný seznam
   grandfathered). Stejný vzor platí pro `transformation_runs` coverage a case schema check.
3. **Slovník: ABSORBED / HISTORICAL, nikdy „deprecated".** Slovo „deprecated" koliduje s NWB grep
   enforcementem (falešné poplachy banned-pattern skenů). Lifecycle stavy app:
   `ACTIVE → ABSORBED → smazána` (funkce pohlcena CORE app) nebo `ACTIVE → HISTORICAL (frozen) →
   smazána` (funkce se nepřenáší). Deprecation *deklarace* datových objektů z ADR-028 Amendmentu 1
   (`osint_tool_runs.result` = projekce, `dd_cases` = migration source, `Orchestrator.Artifact` =
   pohled, `EvidenceLedger`+`PrismaticAudit` = superseded, filesystem bundles = import korpus)
   zůstávají architektonický ledger, proti kterému měří CDUP/CI gate.
4. **Data**: jediná skutečná migrace je **aditivní import** filesystem korpusu
   (`.claude/dd-cases/`, `cases/`) přes `PrismaticDd.CanonicalCase.from_manifest_path/1` do
   kanonického `Investigations.Case` — DB tabulky drží jen dev/test řádky (OQ2).

---

## 5. Deletion strategy + Deletion Graph

### 5.1 Klasifikace (deleční audit, 96 apps)

| Třída | Počet | Osud | Mechanismus |
|-------|-------|------|-------------|
| **KEEP (CORE)** | 8 | zůstávají — cílový substrát (case/provenance/transformation jádro) | běžný vývoj |
| **KEEP (ORCHESTRATION)** | 25 | zůstávají prozatím; interní konsolidace v P2.2 (5 orchestrátorů → 1) | CDUP + P2.2 |
| **MERGE (ABSORB)** | 25 | funkce se pohltí do CORE, pak fyzické smazání app | ABSP: `ACTIVE → ABSORBED → smazána` |
| **DEPRECATE (HISTORICAL, frozen)** | 38 | zmrazeno (žádný nový vývoj), poté fyzické smazání bez přenosu funkce | ABSP: `ACTIVE → HISTORICAL → smazána` |

Cílový stav: **~28-33 apps** (z 96). ~66 % platformy nemá existovat jako samostatné jednotky —
vzor selhání: každá feature vznikala jako nová app místo jako Transformation nad sdíleným
substrátem; meta-apps existují jen na lepení fragmentace.

### 5.2 Top-20 jmenovitě (z auditu; ~20 app jednotek)

| Položka | Apps | Evidence |
|---------|------|----------|
| `sparkline` | 1 | 318 souborů, **invertovaná závislost** na platformě |
| AI-alignment ostrov | 9 | `ai_compliance_audit`, `ai_drift`, `app_ai_evo_monitor`, `app_ai_interpretability`, `app_ai_metacognitive`, `app_ai_safety`, `app_ai_transparency`, `app_ai_value_align`, `prismatic_ai_alignment_core` — izolovaný cluster bez produktové vazby |
| HAWKEYE cluster | 4 | `prismatic_hawkeye`, `prismatic_hawkeye_web` + 2 satelitní apps dle plného auditu |
| `prismatic_mycelial_nx` | 1 | **0 referencí** v repu |
| `prismatic_transcendence` | 1 | porušuje anti-mythology doktrínu (`OPERATIONAL_DISCIPLINE.md`) |
| `prismatic_intelligence_fusion` | 1 | meta-app existující jen na lepení fragmentace |
| `prismatic_meta_registry` | 1 | meta-app existující jen na lepení fragmentace |
| Monte Carlo duplicita | 1 | `prismatic_monte_carlo` — 1 ze 3 Monte Carlo implementací |
| Health duplicita | 1 | `prismatic_health` — 1 ze 4 health implementací |

Duplicitní clustery s určenými přeživšími (fold-in cíle pro ABSORB třídu): 5 orchestrátorů,
8 report generátorů, 3 signal enginy, 2-3 graf enginy, 3 Cytoscape UI, 6+ entity resolution,
3 Monte Carlo, 5 akvizičních implementací, 4× health. Plný 96-řádkový katalog s klasifikací per
app: task output delečního auditu (agent 3), rekonstruovatelný ze session syntézy.

### 5.3 Mechanismus: pilíř ABSP (Absorption & Sunset Protocol)

- **Manifest**: `.aiad/absorption/absorbed-apps.manifest.json` — každá app se stavem
  ABSORBED/HISTORICAL, kdo ji pohltil, datum, odkaz na commit smazání.
- **Hook**: `.githooks/pre-commit.d/57-absorption-guard` — blokuje nové commity do
  ABSORBED/HISTORICAL apps (mimo tombstone).
- **Validace**: `mix absorption.validate` — konzistence manifestu vs. realita stromu.
- **Tombstone README**: smazaná app zanechá README s odkazem na absorbující modul + manifest.
- **PlatformTruth filtr**: statistiky (apps count, agents, commands) počítají jen ACTIVE.
- **Ratchet**: `active_apps.count` **smí jen klesat** (vzor ZERO baseline) — CI selže při růstu.

**Zásada z red-teamu (nadřazená)**: mazání je **fyzické, po jedné app, s kompilátorem jako
rozhodčím** (`mix compile --warnings-as-errors` + testy po každém smazání). „Architektonické
smazání" (deklarace bez odstranění kódu) je zakázaný vzor — přesně tak vznikl hřbitov unifikací.
Prerekvizit celé ABSORB třídy: ZERO move-detekce (risk #1).

### 5.4 Deletion Graph

```mermaid
flowchart TB
    subgraph LIFECYCLE["ABSP lifecycle (per app)"]
        A[ACTIVE] -->|"funkce pohlcena CORE<br/>(manifest zápis)"| B[ABSORBED]
        A -->|"bez přenosu funkce<br/>(freeze, manifest zápis)"| H["HISTORICAL (frozen)"]
        B -->|"fyzické smazání<br/>kompilátor + testy zelené<br/>tombstone README"| D[SMAZÁNA]
        H -->|"fyzické smazání<br/>kompilátor + testy zelené<br/>tombstone README"| D
        D -->|"active_apps.count −1<br/>(ratchet: jen dolů)"| R[(ABSP ratchet + PlatformTruth)]
    end

    subgraph CLASSES["96 apps → ~28-33"]
        CORE["KEEP · CORE (8)<br/>case/provenance/transformation jádro"]
        ORCH["KEEP · ORCHESTRATION (25)<br/>interní konsolidace P2.2: 5 orchestrátorů → 1"]
        ABS["MERGE · ABSORB (25)<br/>fold-in do CORE, pak smazat"]
        HIST["DEPRECATE · HISTORICAL (38)<br/>freeze, pak smazat"]
    end

    ABS -->|"po jedné app<br/>(P1-P2, vyžaduje ZERO move-detekci)"| B
    HIST -->|"po jedné app (P2.3)"| H
    ORCH -.->|"duplicitní clustery:<br/>8 report gen · 3 signal · 2-3 graf<br/>3 Cytoscape · 6+ entity res · 3 MC · 4 health"| ABS

    subgraph TOP["Top HISTORICAL příklady"]
        T1["sparkline (318 souborů,<br/>invertovaná závislost)"]
        T2["AI-alignment ostrov (9 apps)"]
        T3["HAWKEYE cluster (4 apps)"]
        T4["mycelial_nx (0 referencí)"]
        T5["transcendence (anti-mythology)"]
        T6["intelligence_fusion ·<br/>meta_registry (meta-lepidla)"]
    end
    TOP -.-> HIST
```

---

## 6. Acceptance gates (NCLB — měřitelné, per fáze) + non-goals

> 🇨🇿 Žádný claim „hotovo" bez zeleného gate; žádný externí produktový claim bez příslušného
> NCLB gate. Gaty jsou testy/CI checky, ne prohlášení.

| Fáze | Gate | Měření |
|------|------|--------|
| **P0** | **E2E custody-walk test** (TACH: unit+property+integration): fresh case → 1 OSINT tool run + 1 DD fetch → finding → report → export s manifestem; pouze z persistovaných dat projít claim → `ir_result` → `artifact_hash` → artifact, přepočíst SHA-256 nad `raw_data`, ověřit podpis manifestu. Jakýkoli zlomený link = fail. | test zelený v CI; do té doby je externí „full provenance" claim blokován NCLB |
| **P0** | **„Právě 1 RAW artifact store" CI test**: vznik další tabulky/schématu s raw-evidence sémantikou = fail (`provenance_artifacts` kanonický; `dd_fetch_records` grandfathered přes projekci; `artifact_storage` evidován jako derived) | CI check per ADR-028 Am. 1 |
| **P0.doktrína** | **NCLB primitives manifest**: `compute_primitives/0`, claim o primitivech = VERIFIED až **unmapped == 0** | `mix` task v CI |
| **P1** | **`transformation_runs` 100% coverage**: každý produktový run (prompt, OSINT tool, DD source) zapisuje řádek s cost sloupci; run bez řádku = fail | ratchet test (nové cesty; vzor ZERO baseline) |
| **P1** | **Jedno case schema CI check**: žádné nové Ecto schema nad case tabulkami mimo kanonický `Investigations.Case`; CDUP `dd_findings` (2 schémata / 1 tabulka) opraveno | CDUP CI gate |
| **P2** | **`active_apps.count` ratchet**: smí jen klesat; `mix absorption.validate` zelený; smazaná app = kompilace + testy zelené | ABSP CI |
| **P3** | Routes: 577 → ~25 route definic; externí jazyk pouze ze sankcionovaného slovníku | route count check + docs review |

### Top-5 non-goals (z roadmap agenta, závazné)

1. **Žádný nový artifact store** — konvergence na `provenance_artifacts` (raw) + `artifact_storage` (derived); nic dalšího.
2. **Žádný rewrite 272 tools** — adapter-first, tools kompilují beze změny.
3. **Žádné UI/branding před P1** — UI je P3; „Cognitive OS" nikdy externě.
4. **Žádný big-bang ontologie** — entity ontologie je P2, inkrementálně přes `Nexus.Canonical` adopci.
5. **Nedotýkat Phase 06** — ADR-027 boundary; PromptLibrary adapter až po jeho dokončení.

---

## 7. Future roadmap (2026-2028, orientační výhled)

> 🇨🇿 Stručný horizont — směr, ne závazek. Pořadí je invariant: **provenance → consolidation →
> continuous → UI → positioning** (positioning stojí a padá s provenance; NCLB to vynucuje).

| Horizont | Téma | Obsah |
|----------|------|-------|
| **2026 H2** | Provenance + Consolidation | P0 dokončit a mergnout (dny); P1 Transformation behaviour ∥ Case konsolidace; `transformation_runs` s cost ledgerem; doktrinální konsolidace 24 → 11 pilířů (RUNTIME/INTEGRITY/DOCS+/CANON/HYGIENE+) jako podmínka udržitelnosti solo enforcement |
| **2027 H1** | Continuous + Revenue | P1,5 Continuous Case navázaný na první platící episodické zákazníky; per-case marže ze SQL; T2 tier (podepsané manifesty, role — user FK prerekvizit splněn v P1.3); metrika memory-reuse rate |
| **2027 H2** | Ontologie + dokončení mazání | P2 entity ontologie (Entity 6. primitiv), workflow konsolidace (5→1, dd-investigate v2), HISTORICAL set fyzicky smazán, `active_apps.count` → ~28-33 |
| **2028** | UI + Positioning | P3 Case workspace (577 routes → ~25), externí positioning v sankcionovaném slovníku, „full provenance" jako code-backed claim; GTM sekvence M&A/advisory → advokáti → compliance SME → kritická infra |

## Consequences

- **Pozitivní**: cílový stav je vyjádřen ratchety s CI gaty — pokrok přežívá přerušení a solo
  kapacitu; deleční program má auditní stopu (ABSP manifest + tombstones) a nemůže zopakovat
  hřbitov unifikací; byznys instrumentace (cost sloupce) vzniká jako vedlejší produkt P1, ne
  jako samostatný projekt.
- **Negativní/cena**: ratchet friction u nových zápisů (záměr); ABSP přidává nový pilíř do už
  širokého doktrinálního povrchu (mitigováno konsolidací 24 → 11); XL mazací program poběží přes
  více cyklů a bude soutěžit o kapacitu s P1/P2 feature prací.
- **Riziková pozice**: největší jednotlivá závislost je ZERO move-detekce (risk #1) — bez ní se
  celá ABSORB třída (25 apps) zastaví; proto je součástí P0.doktrína slice, ne P2.
