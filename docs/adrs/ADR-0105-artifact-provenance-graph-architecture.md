# ADR-031: Artifact, Provenance & Graph Architecture

> 🇨🇿 **Shrnutí**: Toto ADR krystalizuje výsledek 12-agentní PRODUCT REFOUNDATION analýzy
> (2026-07-21) a navazujícího provenance auditu (2026-07-20) do tří závazných architektonických
> rozhodnutí: (1) platforma má **tři storage roviny** — immutable **Artifact**, mutable
> **Working State** a immutable **Assertion** — a jedna Artifact rovina nahrazuje 6+ dnešních
> nekompatibilních reimplementací; (2) všechny odvozené objekty (execution, assertion, inference,
> report claim) sdílejí **jednu identickou provenance sémantiku** — žádný typ nemá zvláštní
> pravidla; (3) **graf NENÍ core storage doména** — je to Working State + Projection nad
> assertions, a tento verdikt je dokázán z kódu, ne předpokládán. Doktrína jednou větou:
> *state is mutable, record is immutable; every claim cites a record.*

- **Status**: Proposed
- **Date**: 2026-07-21
- **Phase**: Phase 07 (ARCHER SUPREME Phase 07A — case-centric consolidation)
- **Evidence**:
  - 12-agentní refoundation syntéza:
    `.claude/session-context/2026-07-21-archer-supreme-product-refoundation-session.md`
    (sekce „Tři storage roviny", Updates 2-3)
  - 7-agentní positioning audit:
    `.claude/session-context/2026-07-20-archer-supreme-case-intelligence-positioning-session.md`
    (sekce 3 — provenance, sekce 4 — entity graf)
- **Depends on**: [ADR-028](ADR-0102-provenance-spine-chain-of-custody.md) včetně Amendmentu 1
  (revidované znění: `provenance_artifacts` v `prismatic_osint_core` = RAW store;
  `artifact_storage` v `apps/prismatic` = derived store). ADR-031 nemění žádný workstream
  ADR-028 — dává jim doménový rámec.
- **Supersedes/relates**: rámuje budoucí konvergenci úložišť vyjmenovaných v Deprecation
  deklaracích ADR-028 Amendment 1; navazuje na `ArtifactContract`/`AssertionContract`
  (`apps/prismatic_storage_core/lib/prismatic_storage_core/contracts/`).

---

## Context

> 🇨🇿 Refoundation mise položila tři otázky: (a) může jeden artifact model nahradit dnešní
> množinu storage modelů?; (b) lze sjednotit provenance sémantiku napříč všemi odvozenými
> objekty?; (c) je entity graf core storage doména, nebo pohled? Odpovědi níže jsou
> evidence-backed — každé tvrzení má citaci do kódu nebo do validované session evidence.

Stav před tímto rozhodnutím (změřeno, ne odhadnuto):

1. **6+ nekompatibilních artifact reimplementací**, všechny už nezávisle konvergovaly na
   SHA-256 content addressing — konvergence je tedy levná (viz Decision 1).
2. **Provenance řetěz se lámal na hranici reportu** (ADR-028 Context) — ADR-028 W1-W3 to
   v worktree `claude-provenance-spine-20260720-221250` už řeší (W1 artifacts+producers ✅,
   W2 assertions ✅, W3 FK custody ✅, W4 transakční persistence ✅; W5 signed manifests zbývá).
3. **Grafová vrstva je fragmentovaná bez kanonického vlastníka**: 2 duplicitní graf enginy
   (KuzuDB `GraphAlgorithms` vs pure-Elixir `PowerGraph.GraphAnalytics`), 3 oddělené Cytoscape
   UI, 6+ entity-resolution implementací, 5+ entity-type enumů (positioning audit, sekce 4).

## Decision 1 — Tři storage roviny (ONE ARTIFACT platí jen pro record plane)

> 🇨🇿 Odpověď na otázku „can one artifact model replace multiple storage models?" zní:
> **ANO, ale jen pro rovinu záznamů**. Platforma má tři roviny s odlišnou mutabilitou
> a odlišným životním cyklem; sjednocuje se pouze první.

### 1a. Artifact — immutable content-addressed record ukončené operace

Artifact je **immutable, content-addressed (SHA-256) záznam operace, která skončila**:
raw fetch, tool output, report export, snapshot. Per ADR-028 Amendment 1 existují **dva
deklarované stores téhož record plane** (rozdělení vynucené směrem závislostí, ne sémantikou):

| Store | Domov | Role | Hash |
|---|---|---|---|
| `provenance_artifacts` (`PrismaticOsintCore.ProvenanceArtifacts`) | `prismatic_osint_core` | **RAW acquisition** — surová evidence před normalizací | `content_hash` přes kanonizovaný raw payload |
| `artifact_storage` (`Prismatic.ArtifactStorage`, `apps/prismatic/lib/prismatic/artifact_storage.ex`) | `apps/prismatic` | **Derived** — exekuční výstupy (ir_result, pvm_output, agent_output) | `checksum` SHA-256 unique, dedup |

Oba stores jsou uzly téhož provenance DAG; CI gate ADR-028 Amendment 1 platí: právě jeden
RAW store, právě jeden derived store, vznik dalšího selže.

**Jedna Artifact rovina NAHRAZUJE 6+ dnešních reimplementací.** Všechny už mají SHA-256 —
konvergence je levná, protože sémantický invariant (content addressing) je již sdílený:

| # | Dnešní reimplementace | Umístění | SHA-256 dnes | Cílový stav |
|---|---|---|---|---|
| 1 | `dd_fetch_records` (`PrismaticDd.Source`) | `apps/prismatic_dd` | `content_hash` | grandfathered model citizen; plní RAW read API přes projekci (ADR-028 W1) |
| 2 | `artifact_storage` (`Prismatic.ArtifactStorage`) | `apps/prismatic` | `checksum` unique | kanonický **derived** store (Amendment 1) |
| 3 | Catch evidence + signed manifests | `apps/prismatic/lib/prismatic/catch/{evidence,manifest}.ex` | `sha256` + ED25519 | pattern se generalizuje do W5 `report_manifests`; Catch zůstává doménový klient |
| 4 | Prompt `Execution.Result` content_hash | `Prismatic.PromptLibrary` (in-memory, persistence explicitně odložena) | content-hash struct | perzistence přes `transformation_runs` (charter P1), výstupy = derived artifacts |
| 5 | Perimeter `EvidencePackager` | `apps/prismatic_perimeter/lib/prismatic_perimeter/reporting/evidence_packager.ex` (+ CDUP duplikát v `prismatic_perimeter_web`) | ano | export = manifest artifact; duplikát k odstranění |
| 6 | `session_snapshots` | migrace `20251116033706` (`state_hash`, zstd) | `state_hash` | snapshot-on-decision-point artifact (viz Decision 1b) |

### 1b. Working State — mutable rovina, artifacty z ní vznikají v decision pointech

Working State je **mutable**: Case, entity graf, blackboard, run progress. Nesnaží se být
immutable — místo toho z něj v **decision pointech** vznikají immutable artifacty. Tento vzor
už v repu existuje dvakrát, nezávisle a shodně:

- `blackboard_snapshots` (migrace `20260506100000_create_blackboard_tables.exs`):
  append-only (`inserted_at` bez `updated_at`), `sequence` per board, materializovaná projekce
  event-sourced substrátu — mutable board, immutable snapshot.
- `session_snapshots` (migrace `20251116033706_create_session_snapshots.exs`):
  `state_hash` pro fidelity verifikaci, full+delta sekvence, unique `(session_id, sequence)` —
  mutable session, immutable hash-verifikovaný snapshot.

Dvojí nezávislý výskyt = vzor je reálný, ne spekulativní abstrakce. ADR-031 jej povyšuje na
normu: **mutable state se nikdy necituje přímo; cituje se jeho snapshot-artifact**.

### 1c. Assertion — immutable vztah artifact→claim

Assertion (`provenance_assertions`, ADR-028 W2 — implementováno) je **immutable hrana**:
`artifact_hash` + `subject_entity_ref` + `predicate` + `object` + `confidence` + `extractor`
+ `extracted_at`. Identita assertion je vztah, ne obsah — proto je to třetí rovina, ne
podtyp artifactu.

### Doktrína

> **State is mutable, record is immutable; every claim cites a record.**

## Decision 2 — Jednotná provenance sémantika (žádný typ nemá výjimku)

> 🇨🇿 Otázka mise: mají artifact, execution, assertion, inference a report claim odlišnou
> provenance sémantiku? **NE.** Všechny sdílejí IDENTICKÝ řetěz — rozdíl je jen v tom, který
> uzel DAG obsazují.

Každý provenance-nesoucí objekt nese tentýž kanonický tvar:

1. **`content_hash`** — SHA-256 přes kanonizovaný obsah (raw bytes pro acquisition,
   serializovaný výstup pro derived);
2. **lineage** — `input_hashes` / `input_artifact_hashes` (derived artifacts tvoří DAG,
   raw artifacts jsou listy);
3. **extractor identity** — modul/verze/adapter, který objekt vyprodukoval;
4. **temporal anchor** — `fetched_at` (acquisition) / `extracted_at` (derivation);
5. **(pouze exporty)** — ED25519 **signed manifest** (`Prismatic.Crypto.Signer`,
   generalizace Catch patternu, ADR-028 W5).

**Inference nemá zvláštní sémantiku**: inference = odvozená Assertion, jejíž `extractor` je
inference engine (per refoundation verdikt „Inference = odvozená Assertion (extractor =
engine)"). Report claim = strukturovaný záznam citující `ir_result_id`/`artifact_hash`
(W3 — implementováno v `EpistemicReport.claims`). Žádná pátá kategorie s vlastními pravidly
neexistuje a nesmí vzniknout.

### Mapování na ADR-028 workstreamy (stav k 2026-07-21)

| Workstream | Obsah | Stav |
|---|---|---|
| W1 | `provenance_artifacts` + producenti (`ToolExecutor`, DD projekce) | ✅ implementováno (worktree, 72/72 testů) |
| W2 | `provenance_assertions` | ✅ implementováno |
| W3 | FK chain of custody (`dd_evidence_items` custody ratchet, `ir_results.artifact_hashes`, `epistemic_reports.claims`) | ✅ implementováno (DD 276/276, custody 9/9) |
| W4 | transakční lossless persistence (`Ecto.Multi`, `{:error, :provenance_write_failed}`) | ✅ implementováno |
| W5 | `report_manifests` + ED25519 podpis + `ProvenanceManifests.verify/1` + E2E custody-walk (NCLB gate) | ⏳ zbývá |

## Decision 3 — GRAPH MODEL: Working State + Projection, NE core storage domain (dokázaný verdikt)

> 🇨🇿 Mise vyžadovala: „Do not assume. Prove." Verdikt: **entity graf není core storage
> doména**. Je to Working State (Decision 1b) + Projection nad assertions. Čtyři nezávislé
> důkazy z kódu:

**Důkaz (a) — KuzuDB nemá vlastní immutable historii.** `PrismaticStorageKuzudb.put/4`
(`apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb.ex:412-427`) je
**delete-then-insert**: `MATCH (n:KVStore {key: ...}) DELETE n` následované `CREATE`
(MERGE not fully supported); `delete/3` (`:463`) je destruktivní `DELETE`. Graf store tedy
konstrukčně **přepisuje minulost** — nemůže být record plane. Navíc je KuzuDB v produkci
disabled (GLIBC 2.38 nekompatibilita) s tichým JSON fallbackem — store, na kterém by stála
evidence, nesmí mít tichý fallback.

**Důkaz (b) — graf je rekonstruovatelný z assertions.** Assertion (W2) je hrana s plnou
provenance: `subject_entity_ref` —`predicate`→ `object`, ukotvená `artifact_hash`. Množina
assertions JE graf; libovolný graf engine jej z ní deterministicky zmaterializuje. Persistovat
graf zvlášť = persistovat derivát bez lineage — přímé porušení Decision 2.

**Důkaz (c) — žádný kanonický vlastník neexistuje.** 2 duplicitní graf enginy (KuzuDB
`GraphAlgorithms` vs `PowerGraph.GraphAnalytics` — duplicitní PageRank/centrality), 3 oddělené
Cytoscape UI, 6+ entity-resolution implementací (positioning audit, sekce 4). Kdyby graf byl
core storage doména, měl by jednoho vlastníka; roky organického růstu jej nevytvořily, protože
každý konzument potřebuje jinou **projekci**, ne jiný **store**.

**Důkaz (d) — snapshot vzor pro decision pointy už existuje.** Když je potřeba graf v čase T
zafixovat (příloha reportu, decision sign-off), správný mechanismus už v repu dvakrát je:
snapshot-with-hash (`blackboard_snapshots`, `session_snapshots` — Decision 1b). Graf snapshot
= derived artifact s `input_hashes` = hashe assertions, ze kterých byl zmaterializován.

### Verdikt v tabulce

| Role grafu | Verdikt |
|---|---|
| Core storage domain | **NE** |
| Projection (materializace z assertions) | **ANO** |
| Cache / query engine (KuzuDB pro traversal, centrality, UBO tracing) | **ANO** — obnovitelný, smazatelný, bez evidenční hodnoty |
| Visualization (jeden Cytoscape workspace místo 3) | **ANO** |
| Persistence | **NE** — persistence grafu = assertions |

**Entity identita je primitiv, graf je jeho pohled**: `PrismaticNexus.Entity.Canonical`
(deterministické `nexus:type:sha256:` ID, dnes osiřelé — adopce je charter P2) je identitní
primitiv, na který se assertions vážou. Merge/resolution entity je operace nad Working State;
graf ji pouze zobrazuje.

## Artifact Graph (kanonický provenance DAG)

```mermaid
graph LR
    S[Source] --> RQ[Request<br/>request_fingerprint]
    RQ --> A[Artifact RAW<br/>provenance_artifacts<br/>content_hash SHA-256]
    A --> EX[Extraction<br/>extractor identity + extracted_at]
    EX --> AS[Assertion<br/>provenance_assertions<br/>artifact_hash + predicate + confidence]
    AS --> EV[Evidence item<br/>dd_evidence_items<br/>custody link W3]
    AS --> IR[IRResult<br/>artifact_hashes W3]
    A -.->|input_hashes| DA[Artifact DERIVED<br/>artifact_storage<br/>checksum SHA-256]
    DA -.->|input_hashes| DA2[Artifact DERIVED<br/>další derivace - DAG]
    IR --> RC[Report claim<br/>epistemic_reports.claims<br/>ir_result_id + artifact_hash]
    EV --> RC
    RC --> M[Signed manifest<br/>report_manifests W5<br/>ED25519]

    WS[Working State<br/>Case / entity graf / blackboard] -.->|snapshot on decision point| DA
    AS -.->|projection| G[Graph view<br/>KuzuDB cache + Cytoscape]
```

Plné šipky = provenance řetěz (custody-walk W5 jej prochází pozpátku a přepočítává hashe);
tečkované = derivační lineage (`input_hashes` DAG), snapshot vzor a graf projekce.

## Hraniční případy

> 🇨🇿 Aby doktrína neměla šedé zóny, explicitně:

1. **Case = kontejner, ne artifact.** Case je mutable Working State (Decision 1b) —
   živý objekt s lifecycle. **Export case** (bundle, předání advokátovi, archiv) = **manifest
   artifact**: immutable, podepsaný, s hashi všech citovaných artifacts. Case sám se nikdy
   „nehashuje za živa".
2. **LiveView = efemérní.** UI stav (assigns, streams, socket) není žádná ze tří rovin —
   nepersistuje se, necituje se, neartifaktuje se. Co má přežít, jde do Working State;
   co má být citováno, jde přes snapshot-artifact.
3. **Timeline / visualization = render-Transformation výstupy.** Vyrenderovaná timeline,
   graf export (PNG/SVG/JSON) nebo report PDF jsou **derived artifacts** produkované
   render-Transformation: mají `input_hashes` (co bylo vyrenderováno), extractor identity
   (renderer + verze) a content_hash. Nejsou to zvláštní objekty — Decision 2 platí i pro ně.

## Consequences

- **Positive**: jedna odpověď na „kde je pravda" (record plane), jedna provenance sémantika
  bez výjimek, graf konsolidace přestává být storage problém (stačí zkonsolidovat projekce
  a UI — charter P2), 6+ reimplementací má deklarovaný cílový stav proti kterému CDUP/CI gate
  měří, snapshot vzor je pojmenovaná norma místo dvou ad-hoc řešení.
- **Negative/cost**: konvergence derived stores (řádky 3-6 tabulky 1a) je P1/P2 práce —
  toto ADR ji pouze deklaruje, neimplementuje; custody ratchet přidává frikci novým zápisům
  evidence (záměrně, per ADR-028); zákaz graf persistence znamená, že graf query výkon stojí
  na rematerializaci + cache (akceptováno — KuzuDB je beztak v produkci disabled).
- **Risk**: nízké — ADR nekóduje nic nového; krystalizuje již implementovaný stav (W1-W4)
  a validované verdikty. Jediný závazek do budoucna je negativní (co graf NESMÍ být), a ten
  se vynucuje levně: CI gate ADR-028 Amendment 1 („právě jeden RAW store, právě jeden derived
  store") pokrývá i pokus zavést graf jako třetí store.

## Non-goals

- Žádná implementace v tomto ADR (docs-only; W5 běží ve worktree
  `claude-provenance-spine-20260720-221250` per ADR-028 Rollout).
- Žádná konsolidace graf enginů/UI teď — verdikt Decision 3 ji rámuje, provedení je charter P2.
- Žádný nový graf store, žádná grafová „historie" — explicitně zakázáno Decision 3.
- Nedotýká se Phase 06 (ADR-027 boundary) ani nemění žádný workstream ADR-028.
