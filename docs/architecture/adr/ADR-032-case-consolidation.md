# ADR-032: Case Consolidation — jeden kanonický Case (Phase 07, slice P1.3)

> 🇨🇿 **Shrnutí**: Platforma dnes drží **šest až devět paralelních implementací pojmu „Case"** —
> čtyři Ecto tabulky, jeden duplicitní plain struct, dva filesystem stores, jeden in-code katalog
> a jedno homonymum ve workflow kompilátoru. Žádná z nich nemá skutečné user FK, každá má vlastní
> lifecycle a vlastní slovník. Toto ADR krystalizuje rozhodnutí Phase 07 charteru (všech pět open
> questions vyřešeno 2026-07-20): **nestavět další Case — zmapovat všechny existující, prohlásit
> `Prismatic.Investigations.Case` za kanonický, přifoldovat analytickou vrstvu `DecisionCase`,
> adoptovat `prismatic_power_graph` jako graph backend, ponechat `Catch.Case` jako separátní
> bounded context a zbytek migrovat nebo smazat.** Migrace je schema merge, ne live data
> migration — produkční data neexistují, risk LOW.

- **Status**: Proposed
- **Date**: 2026-07-21
- **Phase**: Phase 07 P1.3 (charter:
  `.claude/session-context/2026-07-20-phase-07-case-centric-consolidation-charter.md` — OQ1-OQ5
  všechny RESOLVED)
- **Evidence**: dual-fork discovery + 7-agentní positioning audit (2026-07-20) + 12-agentní
  PRODUCT REFOUNDATION stress-test
  (`.claude/session-context/2026-07-21-archer-supreme-product-refoundation-session.md`)
- **Depends on**: ADR-028 (provenance spine, P0) — FK custody sloupce z ADR-028 W3 míří na
  *existující* tabulky a konsolidaci nepředjímají; toto ADR na ně navazuje, nemění je
- **Relates**: ADR-027 (Phase 06 prompt runtime — nedotýkat), charter kroky P1

## Mandát

> **Do NOT build another. Map every existing Case implementation.**

Historický vzor selhání platformy (deleční audit, agent 3): každá feature vznikla jako nová app
místo jako operace nad sdíleným substrátem. Výsledkem je 6 Case sil v DB/kódu + filesystem korpusy.
Toto ADR proto začíná úplnou mapou — každé další „Case" schema mimo tento seznam je CDUP violation.

## 1. Kompletní mapa Case implementací

| # | Implementace | Úložiště | Co má (evidence) | Disposition |
|---|---|---|---|---|
| 1 | `Prismatic.Investigations.Case` | tabulka `investigation_cases` (`apps/prismatic/lib/prismatic/investigations/case.ex:79`) | `identifier` + `identifier_type` (8 typů), status FSM (4 stavy), priority, tags, metadata; **reálné asociace** `has_many :epistemic_runs` / `:epistemic_reports` (`case.ex:100-101`) — jediná linka, jejíž asociace už modelují pipeline Case→Execution→Evidence→Report; in-memory `GraphInferenceEngine` + `EntityUnificationLayer`. Slabina: `assigned_to` je volný string (`case.ex:97`), žádný user/tenant FK, žádný persistentní graf | **CANONICAL** (OQ1) |
| 2 | `PrismaticDd.Schemas.DecisionCase` | tabulka `dd_decision_cases` (`apps/prismatic_dd/lib/prismatic_dd/schemas/decision_case.ex:37`) | Nejsilnější **analytický** model v repu: `has_many` evidence_items / hypotheses / score_cards / recommendations / outcome_records (`decision_case.ex:46-50`), guarded FSM `can_transition?/2` (`decision_case.ex:88-99`), 6-stavový lifecycle open→…→closed. Slabina: `case_id` je volný string (`:38`), status je string, ne enum | **FOLD-IN** — sub-schémata se stanou analytickou vrstvou kanonického Case; obálka `dd_decision_cases` zaniká |
| 3 | `PrismaticDd.Schemas.CaseRecord` | tabulka `dd_cases` (`apps/prismatic_dd/lib/prismatic_dd/schemas/case_record.ex:14`) | Write-through projekce filesystem store (`prismatic_dd/case/store.ex`, `persistence/write_through.ex` gated na `repo_available?/0`); mělké `entity_ids` array; napojení na `PowerGraphBridge`; REST API + LiveView (`/hub/dd/*`) | **MIGRATION SOURCE → deprecated** (per ADR-028 deprecation ledger); routy/API se přesměrují na kanonický Case |
| 4 | `PrismaticDd.Case` (plain struct) | in-memory (`apps/prismatic_dd/lib/prismatic_dd/case/case.ex:33` `defstruct`) | Duplicitní ne-Ecto reprezentace téhož pojmu vedle `CaseRecord` — CDUP violation „in spirit" (charter) | **DELETE** |
| 5 | `Prismatic.Catch.Case` | tabulka `catch_cases` (`apps/prismatic/lib/prismatic/catch/case.ex:21`) | Consent tracking (`consent`/`consent_text` + changeset enforcement, `catch/case.ex:25-27,59-67`), evidence sha256 + soft-delete (`catch/evidence.ex:27-34`), podepsané immutable export manifesty (`catch/manifest.ex:18-29`, ED25519 `catch.ex:353-389`); `created_by` je binary_id bez asociace | **KEEP SEPARATE** (OQ5) — odlišný bounded context; link přes nullable FK, patterny se adoptují |
| 6 | `PrismaticIrPvm.Schemas.IRCase` | tabulka `ir_cases` (`apps/prismatic_ir_pvm/lib/prismatic_ir_pvm/schemas/ir_case.ex:16`) | **Jediná case tabulka se skutečnými FK**: `belongs_to :tenant` + `belongs_to :created_by_user` (`ir_case.ex:27-28`) — vzor pro Actor/Tenant dimenzi. Sémanticky ale není investigation case, nýbrž workflow definition (nodes/edges/outputs) | **ADOPT PATTERN, TABLE RETIRED** — FK vzor se převezme; tabulka sdílí osud IR/PVM disposition (deleční audit) |
| 7 | `PrismaticPresales.CaseManager` | filesystem (`apps/prismatic_presales/lib/prismatic_presales/case_manager.ex`; `data/presales/cases/` je prázdný — jen `.gitkeep`, OQ2) | Case-like silo pro presales opportunity tracking | **ABSORB** — stane se case *typem* kanonického Case, ne vlastním storem |
| 8 | `PrismaticAcademy.Case` | in-code katalog (`apps/prismatic_academy/lib/prismatic_academy/case.ex` — hardcoded `case_config` list, ETS-less) | Výukové scénáře se známým outcome | **ABSORB** — „Case v sandbox režimu se známým outcome" (rekonstrukční test, agent 6); katalog se stane seed dat kanonického Case |
| 9 | `IR.Case` / `LIR.Case` (structs) | in-memory (`apps/prismatic_ir_pvm/lib/ir/case.ex`, `lib/lir/case.ex`) | **Homonymum** — DAG workflow reprezentace kompilátoru, ne doménový Case | **RENAME-ONLY concern** — mimo scope merge; řeší se s IR/PVM disposition, aby jméno přestalo kolidovat |
| — | Filesystem korpusy | `.claude/dd-cases/` (2 aktivní reálné DD cases per INDEX.md; uzavřené v gitignored `apps/prismatic_web/priv/dd_cases/`) + `cases/` (5 × `manifest.json` bundle — ověřeno) | **Jediná skutečná case data platformy** (OQ2) | **IMPORT KORPUS** přes `PrismaticDd.CanonicalCase.from_manifest_path/1` (existuje, `canonical_case.ex:25`) |

## 2. Rozhodnutí: canonical owner + cílové schéma

### Canonical owner: `Prismatic.Investigations.Case` (OQ1)

Rationale (discovery fork 2026-07-20): jediná implementace, jejíž **Ecto asociace už dnes
modelují cílový pipeline** (Case→EpistemicRun→IRResult→EpistemicReport); má nejsilnější graph
algoritmy (`GraphInferenceEngine`: PageRank, Louvain, A*, anomaly detection) a
`EntityUnificationLayer`. Žádné blokery merge nenalezeny — všechny kandidátní linky jsou plain
Ecto schemas ve standardních Phoenix kontextech. Jediný reálný gap (chybí persistentní graf) řeší
adopce `prismatic_power_graph` (viz níže).

### Cílové schéma a lifecycle

Kanonický Case = dnešní `investigation_cases` rozšířené o to, co ostatní sila umí lépe:

1. **Identita**: `identifier` + `identifier_type` (zachováno; enum se rozšíří o typy
   z DecisionCase `subject_types` — company/person/asset/deal/domain — mapované na existující
   identifier typy).
2. **Question jako atribut**: `title`/`description` nesou rozhodovací otázku (DecisionCase
   `title` = „human-readable decision question"). Question NENÍ samostatná entita
   (stress-test, agent 2) — operacionalizuje se přes Hypothesis vrstvu.
3. **Status FSM**: převzít **guarded transition pattern** z `DecisionCase.can_transition?/2`
   (`decision_case.ex:88-99`) — dnes kanonický Case přechody nijak nehlídá. Cílový lifecycle
   sjednocuje oba: `initialized → evidence_gathering → scoring → decided → outcome_recorded →
   closed` (+ `failed`), přechody vynucené changeset vrstvou, statusy jako `Ecto.Enum`
   (ne string jako v DecisionCase).
4. **Lifecycle policy**: `lifecycle` pole `episodic | continuous` — episodic = dnešní
   jednorázová investigace; continuous = Watchlist sémantika (charter P2/P1,5: „Watchlist =
   Case s re-run politikou"). Konsolidace politiku jen *založí* jako pole, re-run engine je
   samostatný build.
5. **Consent (Catch pattern, OQ5)**: nullable `consent` + `consent_text`; changeset vynucuje
   consent pro `identifier_type: :person` (GDPR lawful-basis, vzor `catch/case.ex:25-27,59-67`).
   Pro ne-person typy zůstává nullable.
6. **User FK + tenant (vzor `ir_cases`)**: `created_by` a `assigned_to` jako skutečné
   `belongs_to` FK na users + `tenant_id` FK — přesně podle `ir_case.ex:27-28`, jediného
   správného vzoru v repu. Nahrazuje free-text `assigned_to` (`investigations/case.ex:97`).
   Tvrdý byznys prerekvizit (T2 tier, refoundation agent 10): **žádná case entita dnes user FK
   nemá — kolaborace/role/membership neexistují a musí být součástí návrhu, ne dodatkem.**
7. **Analytická vrstva = DecisionCase sub-schémata přes FK fold-in**: `dd_evidence_items`,
   `dd_hypotheses` (evidence↔hypothesis s provenance/reliability/direction, prior/posterior
   confidence — nejsilnější epistemický model v repu), `dd_score_cards`, `dd_recommendations`,
   `dd_outcome_records` dostanou `investigation_case_id` FK a přestanou viset na
   `dd_decision_cases`. Obálková tabulka zaniká; sub-schémata se **nemergují ani nepřepisují**,
   jen přepojí.
8. **Graph backend = `prismatic_power_graph`** (OQ1+OQ4): KuzuDB-backed, v produkci ověřený
   přes DD `PowerGraphBridge`. Podmínka: odstranit DD-coupling — přesun `dd_cross_reference.ex`
   (invertovaná runtime závislost přes `apply(PrismaticDd..., ...)`,
   `dd_cross_reference.ex:160,174,343,429`) do `prismatic_dd` + smazání 3 facade delegací
   (`prismatic_power_graph.ex:293-320`). Rozsah: **~3 soubory, 0 broken external callers**
   (ověřeno OQ4). Nezávisle: rozšířit 5 hardcoded 10-typových ontology listů o Investigations
   identifier typy (`entity.ex:9-20,298-311`, `kuzu_sync.ex:409-420,495-506`,
   `coordinator.ex:375-387`). `osint_entity_mapper.ex`/`osint_ingestion.ex` zůstávají
   v power_graph (žádné upward deps).

## 3. Migration strategy (OQ2: schema merge, risk LOW)

Klíčový fakt: **žádná produkční data neexistují.** Platforma nikdy nedosáhla produkce (deployment
BLOCKED na ZERO baseline), žádné seedy neplní case tabulky, žádné data-migration skripty
neexistují. Všechny čtyři DB tabulky (`dd_cases`, `investigation_cases`, `catch_cases`,
`dd_decision_cases`) drží nanejvýš lokální dev/test řádky. „Migrace" je proto merge schémat +
additive import, ne live ETL:

1. **`dd_cases` = migration source → deprecated** (per ADR-028 deprecation ledger; slovník
   záměrně není „deprecated" v kódu kvůli NWB grep pravidlu — status je deklarován zde a
   v ADR-028). `dd_cases` je rebuildable write-through projekce filesystem store — nic
   nenávratného v ní není.
2. **Filesystem korpus = additive import**: `.claude/dd-cases/` + `cases/*/manifest.json`
   (jediná reálná data) se importují přes existující normalizační most
   `PrismaticDd.CanonicalCase.from_manifest_path/1`. Red-team podmínka (agent 7): konsolidace
   je „merge tažený importem korpusu" — import reálných case bundles je akceptační test merge,
   ne dodatek.
3. **`Catch.Case` zůstává separátní bounded context** (OQ5): consent-gated manuální evidence
   capture + signed legal export ≠ identifier-driven investigation; `Catch.Society` FK-uje na
   `catch_cases` (`society/society.ex:45`). Propojení: nullable `investigation_case_id` FK na
   `catch_cases` — **link, ne merge**. Kanonický Case si z Catch bere tři patterny
   (consent enforcement, signed immutable manifest, evidence sha256 + soft-delete) — první dva
   už materializuje ADR-028 (W5 manifesty, W3 custody), consent přidává toto ADR (bod 2.5).
4. **DecisionCase fold-in**: migrace = přidat `investigation_case_id` na 5 sub-tabulek,
   přepojit changesety, smazat `dd_decision_cases` + schema. Guarded FSM se přenese do
   kanonického Case *před* smazáním obálky (regression testy na transition matici — NMND).
5. **Pořadí** (bezpečné, každý krok samostatně shippable): (a) user/tenant FK + consent +
   lifecycle sloupce na `investigation_cases`; (b) DecisionCase fold-in; (c) power_graph
   decoupling + adopce jako backend; (d) korpus import; (e) přesměrování DD rout/API;
   (f) fyzická likvidace deletion kandidátů (kompilátor jako rozhodčí — red-team pravidlo).

## 4. Compatibility (NWB — žádná cesta zpět)

- **Žádné compat shimy, žádné aliasy, žádná zpětná kompatibilita** mezi starými a kanonickým
  Case (NWB pilíř). Callers starých kontextů se přepisují na kanonický kontext v témže slice,
  který silo ruší; kompilátor je rozhodčí úplnosti.
- **String `case_id` sloupce → FK švy** (z charteru/auditu; každý dostane skutečný FK nebo
  explicitní zdůvodněnou výjimku): `dd_decision_cases.case_id` (string, `decision_case.ex:38`) —
  zaniká s fold-inem; `ir_cases.case_id` (string, `ir_case.ex:17`) — zaniká s tabulkou;
  `osint_tool_runs.dd_case_id` → přesměrovat na kanonický Case id (souběžně s ADR-028
  custody sloupci); `artifact_storage.case_id` (migrace `20251126015338`) → FK na kanonický
  Case v rámci P1/P2 konvergence derived store (ADR-028 Amendment 1).
- **Graph backend**: `prismatic_power_graph` po odstranění DD-couplingu (bod 2.8) je jediný
  persistentní graph backend kanonického Case; in-memory `GraphInferenceEngine` zůstává jako
  analytická vrstva nad ním, ne jako paralelní store.
- **Red-team podmínka pro „ONE Case"** (agent 7 — hřbitov unifikací): iniciativa platí jen s
  (a) fyzickým smazáním konkurenčních Case implementací, (b) testem/CI gatem, který selže při
  vzniku nového schématu s case sémantikou mimo kanonický (rozšíření CDUP gate — vzor
  ADR-028 gate „právě jeden raw store").

## 5. Deletion candidates

| Kandidát | Důvod | Kdy |
|---|---|---|
| `PrismaticDd.Case` plain struct (`case/case.ex`) | duplicitní reprezentace vedle `CaseRecord` (CDUP) | s krokem 3e/3f |
| `dd_decision_cases` tabulka + `DecisionCase` schema | obálka nahrazena fold-inem sub-schémat | po kroku 3b |
| `dd_cases` tabulka + `CaseRecord` | migration source vyčerpán importem/přesměrováním | po kroku 3e |
| `ir_cases` tabulka | FK vzor adoptován (bod 2.6); tabulka sdílí IR/PVM disposition (deleční audit — HISTORICAL cluster) | s IR/PVM rozhodnutím, ne dříve |
| `PrismaticAcademy.Case` in-code katalog | Academy → sandbox režim kanonického Case (seed data + known outcome) | P2 (absorb) |
| `PrismaticPresales.CaseManager` filesystem store | presales → case typ kanonického Case; store je dnes prázdný | P2 (absorb) |

`Catch.Case` na seznamu **není** — zůstává (OQ5). `IR.Case`/`LIR.Case` structs nejsou case
sémantika — jen rename concern při IR/PVM disposition.

## 6. Migration Graph

```mermaid
flowchart TB
    subgraph SILOS["Dnešní sila (6-9 implementací)"]
        DDC["dd_cases<br/>CaseRecord + plain struct"]
        DEC["dd_decision_cases<br/>DecisionCase (FSM, hypotézy)"]
        IRC["ir_cases<br/>(tenant/user FK vzor)"]
        ACA["Academy.Case<br/>(in-code katalog)"]
        PRE["Presales CaseManager<br/>(filesystem)"]
        FS[".claude/dd-cases/ + cases/*<br/>manifest.json korpus"]
        CATCH["catch_cases<br/>Catch.Case (consent, manifesty)"]
    end

    subgraph CANON["Kanonický model"]
        CASE["Investigations.Case<br/>investigation_cases<br/>+ user/tenant FK + consent<br/>+ guarded FSM + lifecycle policy"]
        ANA["Analytická vrstva (fold-in FK)<br/>dd_evidence_items · dd_hypotheses<br/>dd_score_cards · dd_recommendations<br/>dd_outcome_records"]
        PG["prismatic_power_graph<br/>(KuzuDB, po DD-decouplingu)"]
        RUNS["epistemic_runs → ir_results<br/>→ epistemic_reports<br/>(existující asociace)"]
    end

    DDC -- "migration source<br/>→ deprecated, DELETE" --> CASE
    DEC -- "fold-in sub-schémat,<br/>FSM pattern, DELETE obálky" --> ANA
    IRC -- "adopce FK vzoru,<br/>tabulka zaniká s IR/PVM" --> CASE
    ACA -- "absorb: sandbox case typ" --> CASE
    PRE -- "absorb: presales case typ" --> CASE
    FS -- "additive import<br/>CanonicalCase.from_manifest_path/1" --> CASE
    CATCH -- "KEEP SEPARATE<br/>nullable investigation_case_id link<br/>+ adopce consent/manifest/sha256 patternů" --> CASE

    CASE --- ANA
    CASE --- RUNS
    CASE --- PG
```

## Consequences

- **Positive**: ~6 case schémat → 1 (+1 separátní Catch) — přímý zásah do stress-testem
  změřené redukce „~40 paralelních schémat → ~14"; Case se stává reálnou jednotkou produktu
  (byznys: jednotka prodeje a meteringu); user/tenant FK odemyká kolaboraci a T2 tier;
  guarded FSM + consent + provenance (ADR-028) dávají kanonickému Case vlastnosti, které dnes
  žádné silo nemá pohromadě.
- **Negative/cost**: přepojení DD rout/API a callers (kompilátorem vynucené, ale pracné);
  fold-in migrace 5 sub-tabulek; power_graph decoupling (~3 soubory); CDUP gate rozšíření.
- **Risk**: LOW (OQ2) — žádná produkční data, additive import, každý krok samostatně
  shippable; jediná nevratnost je fyzické mazání, které je záměrem (NWB), sekvencované až po
  úspěšném importu korpusu.

## Rollout

1. Vlastní worktree per WOS (`just wt-new claude case-consolidation`); disjunktní scope vůči
   provenance-spine worktree (charter: P1.1 ∥ P1.3 v oddělených worktrees).
2. Pořadí kroků dle §3.5; korpus import jako akceptační test merge (red-team podmínka).
3. Každý krok s regression testy (NMND/TACH); FSM transition matice, consent enforcement,
   FK integrita, custody kompatibilita s ADR-028 W3.
4. CDUP gate: CI selže při vzniku nového schématu/structu s case sémantikou mimo kanonický
   Case + `catch_cases`.
5. GITL: implementační commity linkují GitLab issue pro P1.3 slice.
