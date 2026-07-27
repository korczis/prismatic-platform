# ADR-029: Canonical Cognitive Domain Model (Phase 07A)

> 🇨🇿 **Shrnutí**: Platforma dnes implementuje tentýž kognitivní řetěz „od otázky k obhajitelnému
> rozhodnutí" ve 4-6 paralelních silech (~40 paralelních schémat: Case 6×, run records 3×,
> Evidence 6×, Finding 7×, Report generátory 8×). Toto ADR krystalizuje výsledek 12-agentní
> PRODUCT REFOUNDATION syntézy (2026-07-21) do **kanonického doménového modelu**:
> **6 primitivů — Case · Entity · Transformation · Artifact · Assertion/Evidence · Decision —
> a 2 povinné dimenze — Actor/Tenant a Confidence**. Vše ostatní (Question, Workspace, Trust,
> Uncertainty, Finding, Narrative, Report, …) je atribut, projekce, nebo derivát těchto primitivů.
> ADR zároveň rozhoduje tři dosud otevřené koncepty: **Workspace** (= realizace Actor/Tenant
> dimenze dle ADR-023, ne konkurent Case), **Trust** (= source reliability atribut Assertion +
> Confidence algebra, ne entita) a **Uncertainty** (= jedna kanonická Confidence algebra
> s prior/posterior sémantikou, ne entita). Redukce není konceptuální, ale implementační:
> ~40 schémat → ~14, bez ztráty vyjadřovací síly (destroy&rebuild test prošel 7/7 use-casů).

- **Status**: Proposed
- **Date**: 2026-07-21
- **Phase**: Phase 07A (Canonical Domain Consolidation) — navazuje na charter
  `.claude/session-context/2026-07-20-phase-07-case-centric-consolidation-charter.md` (5/5 OQ vyřešeno)
- **Evidence**:
  - 12-agentní PRODUCT REFOUNDATION syntéza, 2026-07-21
    (`.claude/session-context/2026-07-21-archer-supreme-product-refoundation-session.md`) — PRIMÁRNÍ
  - 7-agentní positioning audit, 2026-07-20
    (`.claude/session-context/2026-07-20-archer-supreme-case-intelligence-positioning-session.md`)
  - Phase 07 charter s rezolucí OQ1-5, 2026-07-20
  - Spot-check citace kódu v tomto dokumentu (file:line) ověřeny 2026-07-21 proti main root
- **Depends on**: [ADR-028 — Provenance Spine — Chain of Custody](./ADR-028-provenance-spine-chain-of-custody.md)
  (Artifact/Assertion instance vrstva; P0 in-flight ve worktree `claude-provenance-spine-20260720-221250`)
- **Relates**: [ADR-023 — Workspace Scoping Architecture](./ADR-023-workspace-scoping-architecture.md)
  (rozhodnutí o Workspace níže); sesterská ADR této mise (Phase 07A, 2026-07-21):
  [ADR-030 Transformation Architecture](./ADR-030-transformation-architecture.md),
  [ADR-031 Artifact, Provenance & Graph Architecture](./ADR-031-artifact-provenance-graph-architecture.md),
  [ADR-032 Case Consolidation](./ADR-032-case-consolidation.md),
  [ADR-033 Product Positioning & Competitive Landscape](./ADR-033-product-positioning-competitive-landscape.md),
  [ADR-034 Migration Roadmap & Deletion Strategy](./ADR-034-migration-roadmap-deletion-strategy.md);
  plánované (P2, zatím neexistuje): **ADR-035 „Entity Ontology & Confidence Algebra"**
- **Non-goals**: žádný kód, žádné migrace, žádné mazání apps — toto ADR je doménová ústava,
  implementační pořadí určuje roadmap refoundation session (P0 provenance → P1 Case+Transformation
  → P2 ontologie → P3 UI)

## Context (evidence-backed)

Refoundation teze („5 primitivů, ONE ENGINE, ONE ARTIFACT, ONE WORKFLOW") byla podrobena
dvouvlnnému stress-testu 12 nezávislých agentů (vize 2032, objektový model, deleční audit 96 apps,
engine, artifact, destroy&rebuild rekonstrukce, red-team, workflow, roadmap, byznys, doktrína, UI).
Verdikt: **osa je správná, forma „refoundation program" ne** — cílový model se zapisuje jako
tato doménová ústava + měřitelné ratchety, ne jako stop-the-world přepis.

Klíčová evidence (spot-check proti kódu, 2026-07-21):

1. **Case existuje v ≥6 silech**: `dd_cases`
   (`apps/prismatic_dd/lib/prismatic_dd/schemas/case_record.ex:14`), `investigation_cases`
   (`apps/prismatic/lib/prismatic/investigations/case.ex:79`), `catch_cases`
   (`apps/prismatic/lib/prismatic/catch/case.ex:21`), `dd_decision_cases`
   (`apps/prismatic_dd/lib/prismatic_dd/schemas/decision_case.ex:37`), `ir_cases`
   (`apps/prismatic_ir_pvm/lib/prismatic_ir_pvm/schemas/ir_case.ex:16`), plus filesystem sila
   (`PrismaticPresales.CaseManager`, `.claude/dd-cases/`, `cases/`).
2. **Žádná case entita nemá user FK** — `Investigations.Case` má `field :assigned_to, :string`
   (`apps/prismatic/lib/prismatic/investigations/case.ex:97`), volný string, ne FK. Jediný
   existující vzor tenancy je irelevantní `ir_cases`: `belongs_to :tenant` +
   `belongs_to :created_by_user` (`ir_case.ex:27-28`). Odtud povinná dimenze **Actor/Tenant**.
3. **CDUP hard-violation jako symptom fragmentace**: tabulku `dd_findings` mapují dvě nezávislá
   Ecto schémata ve dvou apps — `apps/prismatic/lib/prismatic/osint/dd_finding.ex:17` a
   `apps/prismatic_dd/lib/prismatic_dd/schemas/finding_record.ex:15`.
4. **Žádná `Transformation` abstrakce neexistuje** — `grep "defmodule.*Transformation"` nad
   `apps/**` (mimo testy): 0 zásahů. Přitom tři stacky (PromptLibrary / OSINT Tool / DD Source)
   konvergovaly na izomorfní tvar registry + executor + run record nezávisle — abstrakce je
   reálná, jen nepojmenovaná. Známý bug cestou: `Provider.run/2` behaviour vs `run/3` dispatch
   (`apps/prismatic_osint_core/lib/prismatic_osint_core/tool.ex:234-239`).
5. **Artifact rovina už má konvergenční body**: `artifact_storage` se SHA-256 unique checksumem
   (`apps/prismatic/lib/prismatic/artifact_storage.ex:120`, migrace
   `apps/prismatic/priv/repo/migrations/20251126015338_create_artifact_storage.exs`) drží
   derivované výstupy; `dd_fetch_records` (`apps/prismatic_dd/lib/prismatic_dd/schemas/fetch_record.ex:30`)
   je model citizen pro raw acquisition; ADR-028 (Amendment 1, revidovaný) přidává
   `provenance_artifacts` jako kanonický RAW store.
6. **Custody se láme na free-textu**: `dd_evidence_items.source_ref` je `field :source_ref, :string`
   (`apps/prismatic_dd/lib/prismatic_dd/schemas/evidence_item.ex:46`) — řeší ADR-028 W3.
7. **Nejsilnější analytický model v repu je Hypothesis**: `dd_hypotheses` s `prior_confidence` /
   `posterior_confidence` a validací rozsahu 0.0-1.0
   (`apps/prismatic_dd/lib/prismatic_dd/schemas/hypothesis_record.ex:34,38,51,64`) — odtud
   rozhodnutí, že Question se operacionalizuje jako Hypothesis, ne jako vlastní entita.
8. **Working-state → Artifact vzor už existuje 2×**: `session_snapshots`
   (`apps/prismatic/lib/prismatic/session_snapshot.ex`) a `blackboard_snapshots`
   (`apps/prismatic/lib/prismatic/blackboard/schemas/snapshot.ex`) — mutable stav se v decision
   pointech materializuje do immutable záznamu.
9. **Zamýšlená entity unifikace je osiřelá**: `PrismaticNexus.Entity.Canonical`
   (`apps/prismatic_nexus/lib/prismatic_nexus/entity/canonical.ex`, deterministické
   `nexus:type:sha256:` ID) nemá žádného konzumenta mimo `prismatic_nexus` — spolu s 6+
   paralelními entity-resolution implementacemi důkaz, že Entity potřebuje být primitiv,
   ne vedlejší produkt.
10. **Red-team hřbitov unifikací**: 3 „unified Artifact" modely bez adopce, osiřelá
    `Nexus.Canonical`, prompt-hub postavený a nikdy nezapojený (smazán `4a6c46e1c1`,
    −12 857 řádků). Odtud pravidlo: každá „ONE X" iniciativa musí mít (a) fyzické smazání
    konkurenčních X, (b) test, který selže při obejití.

## Decision

### 1. Kanonických 6 primitivů + 2 povinné dimenze

Doménový model platformy tvoří právě **šest primitivů**. Primitiv = objekt, který má vlastní
identitu, vlastní lifecycle a nelze jej bezztrátově odvodit z ostatních.

| # | Primitiv | Rovina | Definice | Proč primitiv (evidence) |
|---|----------|--------|----------|--------------------------|
| 1 | **Case** | working state (mutable) | Persistentní jednotka práce: ukotvuje Question, drží hypothesis ledger, entity graf, transformation log a epistemickou trajektorii (Case Memory — včetně zavržených hypotéz a negativních zjištění) | Všech 12 pohledů konverguje: Case je primární objekt, vše ostatní projekce; zároveň jednotka prodeje (per-case / subskripce) |
| 2 | **Entity** | working state (mutable) | Uzel identity s **merge sémantikou** (resolution, alias, split); Relationship = Assertion mezi dvěma Entity | Povýšena na primitiv (agent 6): merge sémantiku mutable identity **nelze odvodit z immutable Artifactu** — rekonstrukce bez Entity padá ve 4/7 use-casů; 6+ paralelních resolution implementací = důkaz potřeby; produktový claim doslova zní „resolved **entity** graph" |
| 3 | **Transformation** | operace | Typovaná operace se dvěma kind-y: `:acquisition` (Request → Artifacts, proměna vnějšího světa v záznam) a `:derivation` (Artifacts → Artifacts) — „One Engine, Two Kinds, Explicit Escapes" | Tři stacky (PromptLibrary / OSINT Tool / DD Source) konvergovaly na izomorfní tvar nezávisle; graph expansion a entity resolution jsou explicitní úniky (queries nad store, ne transformace); idempotence je policy, ne axiom (LLM nedeterminismus) |
| 4 | **Artifact** | record (immutable) | Content-addressed (SHA-256) immutable záznam ukončené operace: raw fetch, tool output, report, export, snapshot | 6+ nekompatibilních reimplementací, všechny už mají SHA-256 → konvergence je levná; instance vrstva = ADR-028 (`provenance_artifacts` RAW + `artifact_storage` derived) |
| 5 | **Assertion/Evidence** | record (immutable) | Immutable vztah artifact → claim (subject, predicate, object, confidence, extractor); identita tvrzení je **hrana, ne obsah** | Nejlépe navržená vrstva v repu (`ArtifactContract`/`AssertionContract`) existovala bez producenta; Evidence je Assertion v roli podkladu — jeden primitiv, ne dva |
| 6 | **Decision** | record (immutable, podepsaný) | Lidsky vlastněný, podepsaný závěr citující Assertions; AI dělá práci, člověk nese podpis (approval gate, kalibrační záznam, ED25519 manifest dle ADR-028 W5) | Invariant vize 2032 #3; Decision se neprodává (liability) — prodává se obhajitelnost řetězu pod ním |

Doktrína storage rovin (agent 5): ***state is mutable, record is immutable; every claim cites
a record.*** Case a Entity žijí ve working state; Artifact, Assertion a Decision jsou append-only
záznamy; artifacty z working state *vznikají* v decision pointech (vzor `session_snapshots` /
`blackboard_snapshots` už existuje).

**Dvě povinné dimenze** (nejsou entity — jsou to povinné atributy/algebra napříč primitivy):

| Dimenze | Definice | Evidence |
|---------|----------|----------|
| **Actor/Tenant** | Každý primitiv nese, kdo jej vlastní (tenant) a kdo za akci odpovídá (actor) — reálné FK, ne free-text | Dnes žádná case entita nemá user FK (`investigations/case.ex:97` — `assigned_to` string); jediný vzor `ir_cases` (`ir_case.ex:27-28` — `belongs_to :tenant`, `belongs_to :created_by_user`); user FK je tvrdý prerekvizit T2 tieru (byznys agent 10) |
| **Confidence** | Jedna kanonická algebra jistoty: prior/posterior na Hypothesis, confidence na Assertion, kalibrace na Decision | Dnes 3+ soupeřící formule; nejsilnější existující model `dd_hypotheses` prior/posterior (`hypothesis_record.ex:38,51`); algebra detailně v plánovaném ADR-035 (P2) |

**Jedna věta modelu**: *Prismatic je systém, který Question ukotví do persistentního Case, nechá
Transformations proměnit vnější svět v content-addressed Artifacts navázané na resolved Entities,
a z tohoto auditovatelného řetězu destiluje obhajitelnou Decision.*

### 2. Klasifikace všech kandidátních konceptů

Verdikt slovník: **Required** (primitiv/dimenze) · **Optional** (legitimní součást primitivu,
ne samostatný objekt) · **Duplicate** (existující koncept, který se skládá do primitivu) ·
**Wrong abstraction** (koncept se zamítá v navrhované roli) · **Derived** (projekce/derivát
primitivů, žádný vlastní storage).

| Koncept | Verdikt | Zdůvodnění (jedna věta) |
|---------|---------|--------------------------|
| **Case** | **Required** (primitiv 1) | Persistentní jednotka práce a paměti; 6 sil → 1 kanonické schéma (`Investigations.Case` páteř dle OQ1). |
| **Entity** | **Required** (primitiv 2) | Mutable identita s merge sémantikou neodvoditelná z immutable Artifactu (padá 4/7 use-casů). |
| **Transformation** | **Required** (primitiv 3) | Jediná pojmenovaná operace platformy (`:acquisition`/`:derivation`); dnes 0 modulů — jediná genuinně chybějící abstrakce. |
| **Artifact** | **Required** (primitiv 4) | Immutable content-addressed record ukončené operace; instance vrstva ADR-028. |
| **Assertion** | **Required** (primitiv 5, spolu s Evidence) | Immutable hrana artifact→claim; jediný nosič tvrzení v systému. |
| **Evidence** | **Duplicate** (= Assertion v roli podkladu) | `dd_evidence_items`/`EvidenceLedger`/catch evidence jsou instance téhož — Evidence je Assertion citovaná Hypothesis/Decision, ne vlastní třída. |
| **Decision** | **Required** (primitiv 6) | Podepsaný lidský závěr citující Assertions; dnes 8 nesouvisejících významů v repu → právě proto potřebuje kanonickou definici. |
| **Workspace** | **Wrong abstraction** (jako primitiv) → **realizace Actor/Tenant dimenze** | Dle ADR-023 je Workspace „user-as-workspace" scoping (`workspace_id = user.id`, aplikační izolace dat) — je to jednotka *izolace a přístupu*, zatímco Case je jednotka *práce*; Workspace se stává implementací Actor/Tenant dimenze (budoucí true multi-tenancy dle ADR-023 migration path, fáze 2-4), nikdy konkurentem Case. |
| **Question** | **Derived** (atribut Case) | 0 modulů v repu (red-team); otázka je vstupní atribut Case a operacionalizuje se jako Hypothesis. |
| **Hypothesis** | **Optional** (analytická vrstva Case) | Nejsilnější model v repu (`dd_hypotheses` prior/posterior, `hypothesis_record.ex:38`); skládá se do kanonického Case (DecisionCase fold-in, P1), nese Confidence dimenzi. |
| **Relationship** | **Derived** (= Assertion mezi dvěma Entity) | 9+ relationship slovníků se redukuje na predikáty Assertion; hrana grafu je tvrzení s provenance a confidence jako každé jiné. |
| **Execution** | **Duplicate** (= run record Transformation) | 3 run records (`osint_tool_runs`, in-memory `Execution.Result`, `epistemic_runs`) → 1 `transformation_runs` (P1); zároveň cost ledger (metering = provenance v jednom řádku). |
| **Inference** | **Derived** (= odvozená Assertion) | Inference je Assertion, jejímž extractorem je engine (`:derivation` Transformation) — liší se producentem, ne typem. |
| **Finding** | **Duplicate** (= promoted Assertion/cluster) | 7 finding schémat → 1, včetně CDUP hard-violation (`dd_findings` mapují 2 schémata: `osint/dd_finding.ex:17` vs `schemas/finding_record.ex:15`). |
| **Narrative** | **Wrong abstraction** (jako objekt) | Narrative je sekce Reportu (prezentace), ne doménový objekt — nemá vlastní lifecycle ani identitu. |
| **Recommendation** | **Derived** (kandidát Decision) | Recommendation je nepodepsaný návrh Decision (výstup scoringu, `DecisionCase` sub-schéma) — v approval queue čeká na promote, samo o sobě nic netvrdí. |
| **Report** | **Derived** (= Artifact z render-Transformation) | 8 report generátorů → 1 render-Transformation; Report je Artifact kind `report` se signed manifestem (ADR-028 W5), ne vlastní primitiv. |
| **Trust** | **Derived** (Confidence dimenze + source reliability) | Trust není entita: source reliability je atribut Assertion (vzor `DecisionCase` reliability/direction) a důvěra v tvrzení je funkce Confidence algebry nad koroborací — materializovat Trust jako objekt by duplikovalo Confidence dimenzi. |
| **Provenance** | **Derived** (strukturální vlastnost grafu) | Provenance je vlastnost každého tvrzení, ne feature ani entita (invariant vize 2032 #2) — je plně reprezentována hranami Assertion→Artifact a FK custody řetězem ADR-028; „Provenance objekt" by byl jen denormalizovaný pohled. |
| **Uncertainty** | **Derived** (= Confidence algebra) | Uncertainty není objekt, ale počítání: prior/posterior na Hypothesis, confidence na Assertion, kalibrace na Decision — jedna kanonická algebra (plánované ADR-035, P2) nahrazuje 3+ soupeřící formule; ukládá se hodnota na primitivech, ne samostatná tabulka. |

**Rozhodnutí tří dosud otevřených konceptů (závazné)**:

1. **Workspace ≠ Case.** Workspace je tenancy/access scope (ADR-023: dnes `workspace_id = user.id`,
   zítra true multi-tenancy s týmy a rolemi). Kanonický Case nese `workspace_id`/`tenant_id` FK
   jako součást Actor/Tenant dimenze. Jeden Workspace obsahuje mnoho Cases; Workspace nikdy nedrží
   epistemický obsah (hypotézy, assertions) — ten patří Case.
2. **Trust = Confidence dimenze + source reliability.** Žádná `trusts` tabulka; reliability je
   atribut na Assertion (per-source, vzor DecisionCase), agregovaná důvěra je čistá funkce
   (koroborace × reliability × extractor kalibrace) definovaná Confidence algebrou.
3. **Uncertainty = Confidence algebra.** Prior/posterior lifecycle hypotéz (`dd_hypotheses` je
   kanonický vzor) + confidence propagace přes derivační řetěz; jedna algebra, jedna implementace,
   vlastní plánované ADR-035 (P2) pro matematiku a kalibraci.

### 3. Current Domain Graph vs Canonical Domain Graph

**Current (2026-07-21)** — fragmenty a paralelní sila (výběr; plný deleční audit v refoundation
session):

```mermaid
graph TB
    subgraph CASE_SILA["Case sila (6+)"]
        DDC[dd_cases<br/>case_record.ex:14]
        IC[investigation_cases<br/>investigations/case.ex:79]
        CC[catch_cases<br/>catch/case.ex:21]
        DCC[dd_decision_cases<br/>decision_case.ex:37]
        IRC[ir_cases<br/>ir_case.ex:16<br/>jediná s tenant FK]
        FS[filesystem sila<br/>.claude/dd-cases/ · cases/ · presales]
    end

    subgraph RUNS["Execution records (3)"]
        OTR[osint_tool_runs<br/>tool_run.ex:46]
        ER[epistemic_runs<br/>epistemic_run.ex:98]
        EXR[Execution.Result<br/>in-memory only]
    end

    subgraph EVID["Evidence/Artifact schémata (6+)"]
        DEI[dd_evidence_items<br/>source_ref = free text]
        DFR[dd_fetch_records<br/>model citizen SHA-256]
        AS[artifact_storage<br/>artifact_storage.ex:120]
        EL[EvidenceLedger<br/>ETS-only]
        CE[catch evidence<br/>sha256 + soft-delete]
        AC[ArtifactContract/AssertionContract<br/>bez producenta → ADR-028]
    end

    subgraph FIND["Finding (7 schémat)"]
        DF1[osint/dd_finding.ex:17]
        DF2[schemas/finding_record.ex:15]
        DFx[+5 dalších]
    end

    DF1 -. CDUP violation:<br/>2 schémata / 1 tabulka .- DF2

    IC --> ER
    DDC --> DFR
    DDC -. bare-string case_id,<br/>ne FK .- OTR
    DEI -. free-text source_ref,<br/>řetěz custody přerušen .- OTR
    ER --> EVID
    FIND --> REP[8 report generátorů]
    ENT[6+ entity-resolution implementací<br/>Nexus.Canonical osiřelá] -.-> CASE_SILA
```

**Canonical (cílový stav)** — 6 primitivů, 2 dimenze, 3 storage roviny:

```mermaid
graph TB
    subgraph DIM["Povinné dimenze (na každém primitivu)"]
        ACT["Actor/Tenant<br/>reálné FK — vzor ir_cases"]
        CONF["Confidence<br/>jedna kanonická algebra"]
    end

    subgraph WS["Working state (mutable)"]
        CASE["Case<br/>Question atribut · hypothesis ledger ·<br/>Case Memory · transformation log"]
        ENT["Entity<br/>merge sémantika · resolved graph"]
        HYP["Hypothesis (vrstva Case)<br/>prior/posterior"]
    end

    subgraph OP["Operace"]
        TA["Transformation :acquisition<br/>Request → Artifacts"]
        TD["Transformation :derivation<br/>Artifacts → Artifacts"]
    end

    subgraph REC["Record (immutable, append-only)"]
        ART["Artifact<br/>content-addressed SHA-256<br/>raw · derived · report · snapshot"]
        ASSERT["Assertion/Evidence<br/>artifact → claim<br/>subject·predicate·object·confidence"]
        DEC["Decision<br/>podepsaný (ED25519) ·<br/>cituje Assertions · lidský vlastník"]
    end

    CASE -->|"ukotvuje"| HYP
    CASE -->|"spouští"| TA
    CASE -->|"spouští"| TD
    TA -->|"produkuje"| ART
    TD -->|"čte + produkuje"| ART
    ART -->|"extrakce (derivation)"| ASSERT
    ASSERT -->|"o Entity / mezi Entity<br/>(Relationship = Assertion)"| ENT
    ASSERT -->|"aktualizuje posterior"| HYP
    HYP -->|"destiluje se v"| DEC
    ASSERT -->|"citována"| DEC
    CASE -->|"snapshot v decision pointu"| ART
    DEC -->|"export = Artifact + signed manifest<br/>(ADR-028 W5)"| ART

    ACT -.-> WS
    ACT -.-> REC
    CONF -.-> HYP
    CONF -.-> ASSERT
    CONF -.-> DEC
```

Odvozené koncepty se do grafu nekreslí, protože jsou projekcemi: Source = akviziční
Transformation, Watchlist = Case s re-run politikou, Consent = Artifact + precondition policy
(vzor Catch, OQ5), Report = Artifact z render-Transformation, Finding = promoted Assertion,
Workspace = Actor/Tenant scope nad tím vším.

### 4. Test 2035: co přežije, co zanikne

Otázka: co z modelu musí platit i v roce 2035, nezávisle na Elixiru, Postgresu i dnešní
organizaci repa?

**Přežije — koncepty a jejich invarianty**:

| Koncept | Invariant, který přežívá |
|---------|--------------------------|
| Case | Jednotka práce a paměti je persistentní a živá, ne snapshot; paměť roste používáním a přežívá session/analytika/nástroj; epistemická trajektorie (včetně zavržených hypotéz a negativních zjištění) je nejdražší informace, kterou žádný report nedrží. |
| Entity | Identita je mutable a mergovatelná; tvrzení se vážou na resolved identitu, ne na string. |
| Transformation | Každá operace je typovaná a zaznamenaná; acquisition a derivation jsou odlišné druhy; každý run se zapisuje (nedeterminismus AI ⇒ záznam, ne cache). |
| Artifact | Záznam je immutable a content-addressed; hash je identita obsahu. |
| Assertion/Evidence | *Every claim cites a record* — tvrzení bez citace záznamu neexistuje; identita tvrzení je hrana, ne obsah. |
| Decision | AI dělá práci, člověk nese podpis; rozhodnutí je podepsané, auditovatelné a cituje svůj podklad. |
| Actor/Tenant | Každý objekt má vlastníka a odpovědného aktéra; izolace tenantů je vlastnost modelu, ne feature. |
| Confidence | Jistota je explicitní číslo s definovanou algebrou (prior → posterior → kalibrace), ne adjektivum v textu. |
| Provenance | Vlastnost každého tvrzení, ne feature — regulatorní vítr (AMLR 2027, NIS2/CER, AI Act) tento invariant jen zesiluje. |

**Zanikne — implementační detaily bez nároku na rok 2035**:

- 98-app umbrella topologie (deleční audit: cíl ~28-33 apps; 38 HISTORICAL),
- 6 case schémat, 3 run records, 7 finding schémat, 8 report generátorů, 6+ evidence stores —
  vše konverguje na ~14 schémat,
- volba KuzuDB vs `PowerGraph.GraphAnalytics`, 3 Cytoscape UI, 5 orchestrátorů, 3 signal enginy,
- prompt subsystém jako produktová identita („Prompt Library") — test „zmizí Prompt" prošel:
  celý perzistovaný řetěz přežije, Prompt je jen jedna implementace Transformation,
- 13-wave `dd-investigate` skill jako paralelní implementace produktu (freeze v1.0.0, rozřezat
  na metodiku/klienta/export),
- mythology vrstva (`transcendence`, `/archer-supreme` routes, „Cognitive OS" label — zakázán
  doktrínou i trhem),
- 577 live routes → ~25 route definic; 5 paralelních vstupů → jeden „Nová otázka".

### 5. Vazby na ostatní ADR

- **ADR-028 (Provenance Spine)** — instanciuje primitivy 4 a 5: `provenance_artifacts` (RAW
  Artifact store, domov `prismatic_osint_core`), `artifact_storage` (derived store),
  `provenance_assertions` (Assertion rows), FK custody (W3), signed manifests (W5 = podpisová
  mechanika primitivu Decision). ADR-029 je doménová ústava, ADR-028 její první implementační
  slice — žádný konflikt; P0 běží ve worktree nezávisle na přijetí tohoto ADR.
- **ADR-023 (Workspace Scoping)** — zůstává platné jako implementace Actor/Tenant dimenze;
  jeho migration path (Phase 2-4: workspaces tabulka → multi-workspace → týmy s rolemi) je
  cesta, kterou Actor/Tenant dimenze doroste do plné podoby.
- **[ADR-030 Transformation Architecture](./ADR-030-transformation-architecture.md)** (sesterská) —
  behaviour `PrismaticCore.Transformation` (`:acquisition`/`:derivation`, explicit escapes), domov
  `prismatic_core` dle OQ3; adapter-first pro 272 OSINT tools + `PrismaticDd.Source` +
  `PromptLibrary`; jednotná `transformation_runs` (provenance + cost ledger).
- **[ADR-031 Artifact, Provenance & Graph Architecture](./ADR-031-artifact-provenance-graph-architecture.md)**
  (sesterská) — tři storage roviny (Artifact/Working State/Assertion), jednotná provenance
  sémantika, dokázaný graph verdikt (projection + working state, ne core storage domain).
- **[ADR-032 Case Consolidation](./ADR-032-case-consolidation.md)** (sesterská) —
  `Investigations.Case` páteř dle OQ1, `DecisionCase` fold-in (hypothesis/evidence/scorecard
  vrstva), user/tenant FK, string→FK švy, import filesystem korpusů dle OQ2, oprava CDUP
  `dd_findings`, `Catch.Case` zůstává separátní bounded context dle OQ5 (adoptují se jeho
  consent/manifest/sha256 vzory).
- **[ADR-033 Product Positioning & Competitive Landscape](./ADR-033-product-positioning-competitive-landscape.md)**
  (sesterská) — target product, jobs-to-be-done 16 alternativ, moat, NCLB embargo.
- **[ADR-034 Migration Roadmap & Deletion Strategy](./ADR-034-migration-roadmap-deletion-strategy.md)**
  (sesterská) — migrační sekvence, risk matice, ABSP mechanismus, deletion graph 96→~28-33 apps.
- **ADR-035 „Entity Ontology & Confidence Algebra"** (plánované, P2 — zatím neexistuje) — adopce
  `Nexus.Canonical` ID prostoru, jeden relationship slovník (predikáty Assertion), deklarativní
  transform registry, a kanonická Confidence algebra (prior/posterior propagace, source
  reliability, kalibrace) rozhodnutá tímto ADR jako dimenze.

## Consequences

- **Positive**: jedna doménová ústava ukončuje spor „co je objekt a co projekce" — každý budoucí
  návrh schématu se měří proti tabulce v §2; NCLB dostává měřitelný cíl (primitives manifest,
  claim „6 primitivů" = VERIFIED až unmapped == 0); CDUP/ABSP gate má proti čemu měřit; byznys
  model dostává jednotku prodeje (Case) a metering (Transformation runs) přímo z modelu.
- **Negative/cost**: klasifikace v §2 zavazuje k rozsáhlé konsolidaci (~40 → ~14 schémat,
  P1-P2 práce v řádu týdnů); „Wrong abstraction" verdikty (Workspace-jako-primitiv, Narrative)
  mohou kolidovat s intuicí budoucích přispěvatelů — proto jsou zdůvodněny evidencí, ne vkusem.
- **Risk (red-team podmínka)**: tento dokument sám o sobě je „ONE X" deklarace — hřbitov
  unifikací v repu dokazuje, že deklarace bez vynucení umírá. Každá implementační iniciativa
  odvozená z tohoto ADR MUSÍ mít (a) fyzické smazání konkurenčních implementací (kompilátor
  jako rozhodčí), (b) test/CI gate, který selže při obejití (vzor: ADR-028 gate „právě jeden
  RAW store"). Bez obou podmínek se ADR-029 nesmí citovat jako hotový stav.

## Rollout

1. Toto ADR je docs-only (WOS main-root výjimka); přijetí = review uživatelem.
2. Implementační pořadí se nemění: P0 provenance spine (ADR-028, in-flight) → P1 ADR-030/032 →
   P2 ADR-035 (plánované) + fyzické mazání HISTORICAL apps (ABSP ratchet) → P3 UI (sekvence
   detailně v ADR-034).
3. NCLB: žádný externí claim „6 primitivů / canonical domain model" dokud neexistuje primitives
   manifest s unmapped == 0 (doktrinální P0 z refoundation session).
