# PRISMATIC CONSTITUTION v1

> 🇨🇿 **Postavení tohoto dokumentu**: Toto NENÍ ADR. Toto je nad ADR. Každé budoucí ADR musí
> odvozovat svou legitimitu z tohoto dokumentu — musí citovat, který ústavní zákon (§21) naplňuje
> nebo jaký ústavní princip rozšiřuje. Tento dokument sám sebe nezakládá na prázdném místě: **ratifikuje
> a povyšuje na ústavní status** existující ADR-029 (Canonical Cognitive Domain Model), ADR-030
> (Transformation Architecture) a ADR-031 (Artifact/Provenance Graph Architecture) — tři ADR ze dne
> 2026-07-21, dosud ve stavu *Proposed*, které vzešly z 12-agentního PRODUCT REFOUNDATION review a
> nezávisle konvergovaly na stejné odpovědi, jakou hledá tento dokument. Dále rozšiřuje ADR-033
> (competitive positioning) a ADR-034 (migration/deletion strategy) o chybějící ústavní rámec
> (Delete Test, 2035 Test, explicitní produktové hranice, Repository Alignment Matrix).
>
> Status: **Ratifying / Constitutional**. Datum: 2026-07-23. Autorita: tento dokument, ne jednotlivé
> ADR pod ním.

---

## 0. Otázka

> Kdyby Prismatic zítra zmizel, které myšlenky by si zasloužily přežít?

Tyto myšlenky tvoří Ústavu. Vše ostatní — konkrétní schema, konkrétní LLM, konkrétní framework,
konkrétní UI — je nahraditelná implementace. Tento dokument odpovídá na otázku evidence-backed
způsobem: nikdy nezachovává abstrakci proto, že už existuje, nikdy neodmítá abstrakci proto, že je
nová. Zachovává pouze koncepty, které maximalizují dlouhodobou kognitivní páku.

Evidence použitá v tomto dokumentu pochází ze tří zdrojů: (1) skutečný, již implementovaný kód
platformy (ne aspirace), (2) ADR-029/030/031/033/034 jako již proběhlá 12-agentní deliberace, (3)
`docs/doctrine/OPERATIONAL_DISCIPLINE.md`'s Anti-Mythology Posture addendum jako tónový rámec.

---

## 1. Fundamentální zákony (Immutable Laws)

Mise navrhla příkladový seznam kandidátních zákonů. Zde je verdikt pro každý — se zdůvodněním,
proč přežil nebo proč byl zamítnut.

| Kandidát | Verdikt | Zdůvodnění |
|---|---|---|
| Evidence is immutable | **Zamítnuto jako samostatný zákon** | ADR-029 correctly demotes "Evidence" to *Assertion in a citing role* — není to primitivum, je to pojmenování role. Nahrazeno zákonem níže o Assertion. |
| Every decision has provenance | **Přijato, upřesněno** | Ne "provenance" obecně (NCLB embargo na "full provenance" dokud neprojde W5 custody-walk test), ale: *každé Decision musí citovat konkrétní Assertions, které ho zdůvodňují, a musí nést podpis*. |
| Everything is a transformation | **Přijato jako centrální zákon** | Ne doslova "vše" (Case není transformace, je to kontejner), ale: *každá operace, která bere vstup a produkuje výstup s dopadem na systém, MUSÍ být modelována jako Transformation*. Viz §10. |
| Cases never lose history | **Přijato** | Case je append-only pracovní stav — status/priority/assigned_to se mění, ale historie změn (a zejména historie zamítnutých hypotéz) se nikdy nemaže. |
| Graphs describe relationships, not storage | **Přijato** | Graf (KuzuDB, `prismatic_power_graph`) je vždy *projekce* nad Entity/Assertion vztahy, nikdy není zdrojem pravdy sám o sobě. Viz §6. |
| Narratives are projections | **Přijato** | Žádný report, dashboard, LiveView, export ani markdown výstup není zdrojem pravdy. Viz §6. |
| Reports are disposable | **Přijato** | Report lze regenerovat z Case + Transformation + Artifact + Assertion + Decision kdykoliv; jeho ztráta není ztrátou dat. |
| Artifacts are permanent | **Přijato, s upřesněním** | Artifact je content-addressed (SHA-256) a jednou zapsaný se nemění — ale "permanentní" neznamená "nikdy nemazatelné" (viz GDPR/retence); znamená *immutable, dokud existuje*. |
| Trust is computed | **Zamítnuto jako samostatný objekt, přijato jako vlastnost** | ADR-029 explicitně odmítá Trust jako objekt/store. Trust není entita — je to odvozená vlastnost Confidence algebry nad Assertion.reliability. Není "Trust Store". |
| Uncertainty is explicit | **Přijato, s upřesněním umístění** | Uncertainty žije jako pole na Assertion (confidence, source quality, konflikt s jinými Assertions), ne jako samostatný store. Viz §9. |

### Doplňkové zákony objevené evidencí (ne v původním seznamu mise, ale nutné)

- **Actor/Tenant je dimenze, ne primitivum.** `Workspace` v mise byla navržena jako kandidát na
  domain gravity — ADR-023/029 ji správně klasifikují jako *realizaci* dimenze Actor/Tenant, ne
  jako soutěžící primitivum. Workspace nikdy nesmí být povýšen na vlastní ontologickou třídu
  paralelní k Case.
- **Duplicitní Case silo je protiústavní dluh, ne architektura.** Platforma má dnes ≥6 paralelních
  case silo (`investigation_cases`, `investigations`, `dd_cases`, `catch_cases`,
  `dd_decision_cases`, `ir_cases` — jen `ir_cases` má reálné tenant/user FK). To není akceptovaný
  pluralismus — je to porušení §21 Zákona 3, jehož náprava je řízena ADR-034's ABSP mechanismem.

---

## 2. Kanonická ontologie

Šest primitiv (potvrzeno nezávislou 12-agentní konvergencí v ADR-029, zde ratifikováno) + dvě
povinné dimenze. Pro každé primitivum: proč existuje, jaký problém zmizí bez něj, kdo ho vlastní,
zda může splynout s jiným, zda může být projekcí, zda může být implementačním detailem.

### 2.1 `Case`

- **Proč existuje**: je to jednotka prodeje, jednotka práce a jediné místo, kde se hromadí
  institucionální paměť vyšetřování (včetně zamítnutých hypotéz — to je přesně to, co odlišuje
  Prismatic od poradenské firmy, jejíž ekonomika paměť opětovného použití trestá).
- **Jaký problém zmizí bez něj**: bez Case se každá otázka řeší od nuly; paměť umírá s autorem
  souboru (Excel-model, viz §15).
- **Kdo vlastní**: Actor/Tenant dimenze — Case je vždy scoped, nikdy globální.
- **Může splynout?** Ne. Case je jediný objekt v ontologii, který NESMÍ splynout s ničím jiným —
  je to kotva, na kterou se vše ostatní váže.
- **Může být projekcí?** Ne — je to primární pracovní stav, ne odvozený pohled.
- **Může být implementačním detailem?** Ne — je to jediné primitivum viditelné zákazníkovi jako
  produkt ("sells the ability to defend a decision").

### 2.2 `Entity`

- **Proč existuje**: reálný svět (osoba, firma, doména, adresa, IČO) potřebuje stabilní
  identifikátor napříč Transformations a Cases, jinak se každý fakt váže jen k jednomu běhu.
- **Jaký problém zmizí**: bez Entity nelze provést cross-case korelaci ("tato osoba se objevila i
  v jiném vyšetřování") — což je přesně schopnost, kterou North Data/OpenCorporates nemají
  (nemají Case, tedy nemají co korelovat).
- **Kdo vlastní**: globální (cross-tenant) rejstřík identity, ale viditelnost dat o Entity je
  tenant-scoped přes Assertion.
- **Může splynout?** Ne s Case (jiná kardinalita — jedna Entity, mnoho Cases). Může se sloučit s
  jinými Entity záznamy přes entity resolution (to je featura, ne architektonická chyba).
- **Může být projekcí?** Ne.
- **Může být implementačním detailem?** Ne — je to nutný uzel grafu.

### 2.3 `Transformation`

- **Proč existuje**: je to univerzální exekuční primitivum — vezme Input, produkuje Artifact.
  Viz §10 pro plný důkaz (Prompt-disappears stress test).
- **Jaký problém zmizí**: bez Transformation existují tři nekompatibilní implementace téhož vzoru
  (`PrismaticPromptLibrary`, OSINT Tool registry, DD Source registry) — každá se svým vlastním
  run-store (`osint_tool_runs`, in-memory `Execution.Result`, `epistemic_runs`). To je přesně
  entropie, kterou má Ústava minimalizovat.
- **Kdo vlastní**: definice Transformation je globální (verzovaná, sdílená), běh (`run`) je
  tenant/case-scoped.
- **Může splynout?** Prompt s ním splývá (Prompt = Transformation configuration typu
  `:derivation`) — to už rozhodlo ADR-030.
- **Může být implementačním detailem?** Ne — je to viditelný audit trail ("jak jsme se sem
  dostali").

### 2.4 `Artifact`

- **Proč existuje**: je to content-addressed (SHA-256), immutable záznam dokončené operace —
  jediný způsob, jak "Reports are disposable" nekoliduje s "něco musí přežít."
- **Jaký problém zmizí**: bez jednotného Artifactu existují dva nekoordinované stores
  (`artifact_storage` pro derived výstupy, `provenance_artifacts` pro raw acquisition) s odlišnou
  sémantikou hashe (re-serializovaný JSON vs. kanonizovaný raw payload) — ADR-028/031 už tento gap
  identifikovaly a řeší.
- **Kdo vlastní**: producent (Transformation run), ale referenčně patří Case.
  namespace RAW (`prismatic_osint_core`) běží u producenta, ne centrálně — to je záměrné
  (viz ADR-028 Amendment 1: závislostní směr `prismatic_osint_core` nesmí záviset na `apps/prismatic`).
- **Může splynout?** Raw a derived Artifact jsou jeden ontologický typ se dvěma rolemi, ne dva typy.
- **Může být projekcí?** Ne — je to primární záznam. Report NAD Artifactem je projekce.

### 2.5 `Assertion` (dříve "Evidence")

- **Proč existuje**: je to atomická, citovatelná tvrzení s vlastní confidence/reliability —
  jednotka, kterou Decision cituje.
- **Jaký problém zmizí**: bez Assertion jako samostatné vrstvy nad Artifact nelze rozlišit "surová
  data, která jsme stáhli" od "co z toho tvrdíme, že je pravda, a s jakou jistotou."
- **Kdo vlastní**: Case (přes Transformation run, který ji vyprodukoval).
- **Může splynout s Artifact?** Ne — kardinalita je jiná (jeden Artifact může podpořit více
  Assertions, jedna Assertion může citovat více Artifacts).
- **Je "Evidence" mrtvé slovo?** Ne jako uživatelsky čitelný pojem (zůstává v UI a v NCLB-embarged
  frázi "auditable record of sources and steps"), ale jako architektonický primitiv je nahrazeno
  Assertion.

### 2.6 `Decision`

- **Proč existuje**: je to jediný objekt, který nese lidský podpis — "AI does the work, the human
  owns the signature." Bez něj nelze nikdy tvrdit "defensible decision" (což je samotné jádro
  prodejní pozice, viz §15).
- **Jaký problém zmizí**: dnes existuje 8 nesouvisejících významů slova "Decision" v repozitáři
  (crisis-management schema, HR-bias schema, pipeline audit, contestability artifact...). Žádný z
  nich není to, co Ústava vyžaduje: podepsaný závěr citující konkrétní Assertions.
- **Kdo vlastní**: Case, ale podpis vlastní konkrétní Actor (osoba, ne systém).
- **Může být implementačním detailem?** Nikdy — je to jediné primitivum, které explicitně
  NESMÍ být automatizováno bez lidského podpisu (viz NCLB embargo na "autonomous decision-making").

### 2.7 Povinné dimenze (ne primitiva, ale povinné vlastnosti napříč vším)

- **Actor/Tenant** — každý záznam (kromě globálního Entity rejstříku) musí být scoped. Workspace
  je realizace této dimenze, ne vlastní primitivum.
- **Confidence** — každá Assertion musí nést vypočítanou míru jistoty; Trust a Uncertainty nejsou
  objekty, jsou to odvozené vlastnosti této dimenze.

### 2.8 Test ontologické inflace

Žádný nový objekt nesmí být přidán do ontologie, pokud neprojde všemi šesti otázkami výše. Pokud
odpověď na "může se stát projekcí" nebo "může se stát implementačním detailem" zní ano, NENÍ to
primitivum — je to derivát.

---

## 3. Domain Gravity

**Case** je centrum gravitace. Ne Prompt (ADR-030 explicitně: "Prompt is NOT the platform's
primary axis" — Prompt zmizí a nic se nezhroutí, protože je to jen konfigurace Transformation).
Ne Evidence (samostatně neexistuje — je to role Assertion). Ne Workspace (je to dimenze, ne
objekt). Ne Artifact ani Transformation (jsou to kroky uvnitř Case, ne kontejner sám).

Vše ostatní obíhá kolem Case:

```
                         ┌─────────────┐
                         │    Case     │  ← centrum gravitace
                         └──────┬──────┘
                    ┌───────────┼───────────┐
              Transformation  Entity      Decision
                    │                        │
                Artifact ──────────────► Assertion
```

Toto NENÍ nová volba — je to ratifikace toho, co ADR-029's 12-agentní review už nezávisle
potvrdilo napříč 12 analytickými úhly pohledu.

---

## 4. Permanentní osy

```
Question
   ↓
Case
   ↓
Transformation  (:acquisition | :derivation)
   ↓
Artifact  (immutable, content-addressed)
   ↓
Assertion  (citovatelné tvrzení + confidence)
   ↓
Decision  (lidsky podepsaný závěr)
   ↓
Action
```

Tato osa se nesmí nikdy zkrátit uprostřed (např. "Case → přímo Decision" bez Assertion by byla
neobhajitelná — přesně to, co odlišuje Prismatic od ChatGPT: *"ChatGPT remembers; Prismatic
proves."*). Nesmí se ani nikdy vygenerovat Artifact bez Transformation, která ho vyprodukovala —
to by porušilo provenance zákon z §1.

---

## 5. Projekční model

Vše následující JE projekce. Žádná projekce není a nikdy nesmí být zdrojem pravdy:

- LiveView UI (`prismatic_web`, `prismatic_hawkeye_web`, `prismatic_perimeter_web`, ...)
- REST/GraphQL API (`prismatic_api`)
- Grafová vizualizace (`prismatic_power_graph`'s Cytoscape/KuzuDB rendering, reference-graph
  browser z ADR-035)
- Report/PDF export, dashboard, narativní shrnutí generované LLM
- `reference_nodes`/`reference_edges` (ADR-035) — dokumentační/kódový graf je projekce nad
  skutečnými soubory, ne nová autorita

Test projekce: pokud smažete projekci a znovu ji vygenerujete z Case + Transformation + Artifact
+ Assertion + Decision, dostanete identický (nebo lepší) výsledek. Pokud ne, něco, co jste
považovali za projekci, je ve skutečnosti primitivum, které jste zapomněli modelovat.

---

## 6. Storage model

Store si zaslouží existovat, pouze pokud odpovídá jednomu primitivu nebo jedné dimenzi.
Zamítnuté kandidáty z mise ("Narrative Store", "Trust Store") jsou zamítnuty, protože Narrative a
Trust nejsou primitiva (§1, §2).

| Store | Odpovídá | Status |
|---|---|---|
| Case Store | Case | **Existuje, fragmentovaně** (≥6 silo) — ústavní dluh, cíl konsolidace přes ADR-034 ABSP |
| Entity Store | Entity | Existuje (entity resolution v `prismatic_nexus`, `prismatic_osint_core`) |
| Transformation Registry + Run Store | Transformation | **Aspirační** — 3 nekoordinované implementace, `transformation_runs` je P1 build item (ADR-030) |
| Artifact Store | Artifact | **Existuje, rozděleně** — `artifact_storage` (derived) + `provenance_artifacts` (raw, ADR-028) — cíl: jednotný pohled, ne jednotná tabulka (dependency-direction constraint je legitimní) |
| Assertion Store | Assertion | **Aspirační** — dnes rozptýleno jako "Evidence" v `Prismatic.Evidence.Node` |
| Decision Store | Decision | **Aspirační** — ED25519 signed manifest je W5 cíl ADR-028, dnes 8 nesouvisejících "Decision" modulů |
| Graph Store (KuzuDB) | — (projekce Entity/Assertion vztahů) | Existuje, správně klasifikován jako **derived index**, ne autorita — a explicitně vypnutý v produkci (GLIBC 2.38 konflikt), což mimochodem dokazuje, že je to bezpečně nahraditelný derivát, ne zdroj pravdy |
| Narrative Store | *(žádné primitivum)* | **Zamítnuto** — narativ se generuje on-demand z primitiv |
| Trust Store | *(žádné primitivum)* | **Zamítnuto** — trust je vypočítaná vlastnost Confidence algebry |

---

## 7. Časový model

- **Case** — eviluje (status/priority se mění), ale historie (včetně zamítnutých hypotéz) se
  nikdy nemaže. Append-only changelog, ne mutace bez stopy.
- **Artifact** — jednou zapsaný, nikdy se nemění. Nová verze = nový Artifact s novým content
  hashem, propojený přes lineage, ne přepsání starého.
- **Assertion** — může expirovat nebo být nahrazena (`supersede`, ne `delete`) — stará Assertion
  zůstává čitelná jako "co jsme si mysleli tehdy", nová ji nahrazuje pro aktuální dotazy.
  `valid_from`/`valid_to` sémantika (viz ADR-035's minimum viable temporal layer jako precedens).
- **Decision** — jakmile je podepsáno, **zamrzá**. Nová okolnost nevede k editaci podepsaného
  Decision, vede k novému Decision, které to staré cituje/supersedne.
- **Report** — je vždy timestamp-scoped snapshot; nikdy se needituje na místě, regeneruje se.

---

## 8. Model nejistoty

Nejistota žije výhradně jako vlastnost **Assertion** (§2.5, §1): `confidence`, `source_quality`,
`conflicting_evidence` (odkaz na jiné Assertions, které si odporují), `lineage` (řetěz
Transformation → Artifact → Assertion). Trust je odvozená agregace Confidence napříč Assertions
citovanými v Decision — vypočítaná při čtení, nikdy uložená jako nezávislý fakt.

---

## 9. Transformation Constitution

**Tvrzení mise**: Transformation je potenciálně univerzální exekuční primitivum. **Ověřeno**:
ANO — ADR-030's "Prompt disappears" stress test už toto dokázal: pokud smažete Prompt, nic se
nezhroutí, protože Prompt = pojmenovaná, verzovaná konfigurace jedné Transformation typu
`:derivation`. Tři nezávislé stacky (`PrismaticPromptLibrary`, OSINT Tool registry, DD Source
registry) konvergovaly na izomorfní tvar (registry + executor + run-record) nezávisle na sobě —
to je silný evidenční signál, že jde o skutečně univerzální primitivum, ne o vynucenou abstrakci.

**Zákon**: Každá schopnost platformy MUSÍ být modelována jako:

```
Input → Transformation → Artifact
```

Bez výjimky, pokud nová schopnost nedoloží evidencí, proč tento tvar nesedí (a taková evidence
zatím nebyla nalezena — 0 hits na vlastní `Transformation` modul dnes, ale 3 nezávislé
izomorfní implementace čekající na sjednocení).

Dva druhy: `:acquisition` (svět → Artifact, např. OSINT stažení) a `:derivation` (Artifact(y) →
Artifact, např. LLM analýza, Prompt execution).

---

## 10. Artifact Constitution

Artifact je immutable, content-addressed (SHA-256) záznam JEDNÉ dokončené Transformation. Dva
role (raw acquisition / derived output), jeden ontologický typ. Artifact nikdy nevzniká bez
Transformation, která ho vyprodukovala (porušení = porušení §1 provenance zákona). Artifact se
nikdy needituje — nová verze je nový Artifact s lineage odkazem (`input_artifact_hashes`) na
předchozí.

---

## 11. Case Constitution

Case je tenant-scoped, append-only pracovní stav — jednotka prodeje i jednotka paměti. Case
NIKDY neztrácí historii, včetně zamítnutých hypotéz (to je přímo prodejní diferenciátor vs.
poradenské firmy, jejichž ekonomika paměť trestá — viz §15). Dnešní fragmentace na ≥6 silo je
**protiústavní dluh** s jasnou nápravnou cestou: ADR-034's ABSP mechanismus (fyzické, jedno-po-
druhém slučování, kompilátor jako rozhodčí, nikdy "architektonické smazání deklarací").

---

## 12. Decision Constitution

Decision je jediné primitivum, které nese lidský podpis (ED25519 manifest, cíl ADR-028 W5).
Musí citovat konkrétní Assertions. Nesmí být plně automatizované — "AI does the work, the human
owns the signature" není slogan, je to ústavní zákon: **žádné Decision nesmí existovat bez
explicitního lidského podpisu.** To je přímo v souladu s NCLB embargem na frázi "autonomous
decision-making" a s Anti-Mythology Posture zákazem "replaces investigators/consultants."

---

## 13. Produktové hranice (co Prismatic NIKDY nebude)

Rozšiřuje tenčí seznam z ADR-033 (§1 "not a BI tool, not workflow automation, not a generic AI
wrapper...") o explicitní zakázané evoluční cesty požadované touto misí:

| Zakázaná cesta | Proč je zakázaná |
|---|---|
| **CRM** | CRM ukládá vztahy se zákazníky jako primární cíl; Prismatic ukládá Case jako jednotku vyšetřování o *třetích stranách*. Kdyby se stal CRM, Case by přestal být o vnějším světě a stal by se o vlastních zákaznících — ztráta domain gravity. |
| **ERP** | ERP orchestruje interní podnikové procesy; Prismatic orchestruje Transformations nad vnějším světem. Jiná gravitace. |
| **Chatbot wrapper** | "ChatGPT remembers; Prismatic proves" — obalení LLM chatu bez Case/Assertion/Decision vrstvy je přesně ta komoditizovaná kategorie, proti které se Prismatic vymezuje (viz NotebookLM/ChatGPT Enterprise v §15). |
| **BI dashboard** | Dashboard je projekce (§6), nikdy nesmí být prodáván jako produkt sám o sobě — to by povýšilo projekci na primitivum. |
| **Ticketing system** | Ticket nemá Assertion/Decision vrstvu ani cross-case Entity korelaci — je to workflow nástroj, ne rozhodovací infrastruktura. |
| **Data lake** | Data lake ukládá surová data bez Case kontextu — přesně to, co odlišuje Prismatic od North Data/OpenCorporates (§15). |
| **Spreadsheet replacement** | Excel-model (§15) je přesně anti-vzor: case umírá se souborem, žádná provenance, žádná verze pravdy. |
| **Low-code platform** | Low-code prodává schopnost stavět cokoliv; Prismatic prodává schopnost obhájit konkrétní rozhodnutí. Univerzální stavebnice by rozpustila domain gravity do nuly. |

**Scope-Creep Kill Criteria** (z `docs/doctrine/OPERATIONAL_DISCIPLINE.md`, zde ratifikováno jako
ústavní test): *pokud nová schopnost zvyšuje konceptuální sílu, ale snižuje operační důvěru —
odmítni, přepiš, nebo odlož.*

---

## 14. Competitive Position Paper

Filosofie, ne feature-matrix (jak vyžaduje mise). Plně zdrojováno z ADR-033 — zde ratifikováno,
ne přepisováno od nuly.

**Jádrová pozice**: Prismatic ukotví Otázku do trvalého Case, nechá Transformations přeměnit
vnější svět na ověřitelné Artifacts propojené s rozpoznanými Entity, a destiluje obhajitelné
Decision z tohoto auditovatelného řetězu. *"Prismatic sells the ability to defend a decision, not
access to data."*

| Konkurent | Kde mají pravdu | Kde jsou strukturálně omezeni | Kam se Prismatic záměrně odklání |
|---|---|---|---|
| **Palantir** | Dělá vše, co potřebujeme, feature-wise | Nemůže prodávat SME cenovku bez rozbití services-heavy byznysu | Diferenciátor je procurement/cena, ne schopnost |
| **North Data** | Solidní lookup databáze | Žádný Case v datovém modelu — "paměť vyšetřování" žije v zákazníkově Excelu | Case je primitivum, ne dodatek |
| **Maltego** | Provenance a spolupráce existují | Zamčeno za Enterprise tier; desktop-expert DNA | Self-service SME cíl |
| **Linkurious** | Dobrá vizualizace | Jen vizualizace nad cizí graph DB, žádná vlastní akvizice | Artifact/Transformation vrstva je vlastní |
| **Aleph/OCCRP** | Nejbližší software rival, má reálné živé "Investigations" | Document-centric, žádná registry-native akvizice, žádné deterministické skórování, žádná podepsaná custody | #1 rival ke sledování — timing risk, komercializuje stejný pohyb v 2026 |
| **OpenCorporates** | Solidní data/API licencing | Provenance je per-record, ne per-decision; žádný Case | Jednotka je Decision, ne record |
| **Hebbia** | Transformuje dokumenty, které mu dáte | Neakviruje externí registry/OSINT data sama; provenance = in-document citace | Akviziční vrstva navíc |
| **NotebookLM Enterprise** | Dobrý research UX | Notebooky jsou záměrně izolované, žádná cross-notebook paměť, žádný Entity model | Case přežívá napříč sezeními |
| **ChatGPT Enterprise** | Největší narativní/rozpočtová hrozba | *"ChatGPT remembers; Prismatic proves."* | Assertion/Decision vrstva s podpisem |
| **Harvey** | Dominantní v legal AI nad datarooms | Pracuje jen s tím, co je v datroomu, neověřuje realitu vůči registrům/OSINT | **Komplementární, ne konkurenční**: "Harvey reads the dataroom, Prismatic investigates the world outside it." |
| **Excel** | Nulové friction adopce | Žádná provenance, žádná jedna verze pravdy, case umírá s autorem souboru | Case přežívá autora |
| **Poradenské firmy** | Hluboká doménová expertíza | Anti-reuse ekonomika — institucionální paměť snižuje fakturovatelné hodiny | Prismatic obrací tento vztah — reuse-rate paměti je north-star metrika |

**Moat** (explicitně NE LLM, NE grafová vizualizace, NE prompty, NE dashboardy): kontinuální
paměť vyšetřování (včetně zamítnutých hypotéz), lineage transformací, provenance rozhodnutí,
trvalé Cases, kalibrovaný úsudek (hypothesis ledger), institucionální paměť, která se zhušťuje s
používáním.

**NCLB embargované fráze** (dokud neprojde W5 custody-walk test): "full provenance", "complete
chain of custody", "court-admissible evidence" — povolená fráze do té doby: *"auditable record of
sources and steps."* **Trvale zakázáno**: "Cognitive OS"/"Operating System", "autonomous
decision-making", "replaces investigators/consultants".

---

## 15. Simplicity Test

*Lze celou platformu vysvětlit pomocí Case, Transformation, Artifact, Decision?*

Skoro — ale ne úplně upřímně. Chybí dva termíny, které musí zůstat explicitní, protože jejich
vynechání by skrylo skutečnou strukturu:

- **Entity** — bez ní by "Transformation → Artifact" neřeklo, PROČ artefakty různých Transformací
  patří k sobě (cross-case korelace by byla nemožná).
- **Assertion** — bez ní by "Artifact → Decision" přeskočilo krok, kde se surová data stávají
  tvrzením s jistotou — a přesně tento krok je to, co odlišuje Prismatic od "ChatGPT remembers."

Upřímná odpověď na Simplicity Test: **šest primitiv, ne čtyři** — Case, Entity, Transformation,
Artifact, Assertion, Decision. Čtyři by byla hezčí věta, ale nepravdivé zjednodušení.

---

## 16. Delete Test

Systematicky smazat každý kandidát a zjistit, co přežije:

| Smazat | Co zbyde |
|---|---|
| **Prompt** | Nic nezmizí — Prompt je konfigurace Transformation (§9, ADR-030 už to dokázalo). |
| **Graph** (KuzuDB/vizualizace) | Case/Transformation/Artifact/Assertion/Decision zůstávají netknuté — Graph je projekce (§5), ostatně dnes je v produkci vypnutý a nic se nerozbilo. |
| **Report** | Regenerovatelný z primitiv — nic trvalého nezmizí (§1, §5). |
| **Dashboard** | Totéž — je to projekce. |
| **Narrative** | Totéž — generováno on-demand, nikdy není zdroj pravdy. |
| **AI / LLM** | Transformation typu `:derivation` by ztratila svého nejčastějšího vykonavatele, ale samotný tvar (Input → Transformation → Artifact) přežívá — Transformation nebyla nikdy definována jako "AI volání", byla definována jako typovaná operace. Toto je přímý most k §17 (2035 Test). |
| **Search** | Search je způsob, jak najít Entity/Case/Artifact — je to index (projekce), ne primitivum. |
| **Database** (konkrétní Postgres/KuzuDB) | Ontologie (Case/Entity/Transformation/Artifact/Assertion/Decision) je databázově agnostická po designu — proto ADR-035 mohlo zvolit Postgres jako primary store nezávisle na KuzuDB bez porušení žádného zákona. |

**Přeživší koncepty** (a tedy skutečně fundamentální): **Case, Entity, Transformation, Artifact,
Assertion, Decision** — přesně šest primitiv z §2. Nic víc, nic míň. Test potvrzuje ontologii,
nevytváří novou.

---

## 17. 2035 Test

*Předpokládejme, že Claude, Phoenix i současné LLM přestanou existovat. Které koncepty zůstávají
platné?*

- **Case** zůstává — je to organizační jednotka práce, nezávislá na tom, kdo/co ji vykonává.
- **Transformation** zůstává — `:acquisition`/`:derivation` je typový tvar, ne implementace
  konkrétním modelem. Transformation, která dnes volá Claude, může v roce 2035 volat cokoliv jiného
  beze změny ontologie — mění se `executor`, ne `Transformation` jako koncept.
- **Artifact** zůstává — content-addressing (SHA-256) je matematická vlastnost, ne závislá na
  frameworku.
- **Assertion** zůstává — tvrzení s confidence je epistemologický koncept, ne technický.
- **Decision** zůstává — lidský podpis nad tvrzeními je nejstarší koncept v tomto dokumentu,
  starší než počítače.
- **Entity** zůstává — identita v reálném světě nezávisí na tom, jaký framework ji sleduje.

Co NEZŮSTÁVÁ (a proto nesmí být ústavní): konkrétní LLM API, konkrétní Phoenix LiveView
komponenta, konkrétní KuzuDB verze, konkrétní `mix refs.*` CLI syntaxe. Toto vše jsou
implementační detaily podřízené primitivům, ne naopak.

---

## 18. Repository Alignment Matrix

Mapování 96 umbrella aplikací (`apps/*`, stav k 2026-07-23) na klasifikaci ADR-034 (KEEP/CORE,
KEEP/ORCHESTRATION, MERGE/ABSORB, HISTORICAL — **nikdy "deprecated"**, to slovo koliduje s NWB
grep enforcementem) rozšířenou o Core/Supporting/Projection/Experimental/Unclear z perspektivy
této Ústavy.

> 🇨🇿 Toto je momentka, ne trvalý seznam — autoritativní zdroj pravdy pro migraci zůstává
> ADR-034's ABSP mechanismus (fyzické, jedno-po-druhém slučování, kompilátor jako rozhodčí).
> Tato tabulka slouží jako **ústavní kontrolní bod**: každá aplikace by měla být buď (a) přímou
> implementací jednoho z šesti primitiv, (b) podpůrnou infrastrukturou pro primitivum, nebo
> (c) projekcí. Aplikace, které nelze takto zařadit, jsou kandidáti na ABSP.

| Aplikace | Účel (jednořádkově) | Ústavní třída |
|---|---|---|
| prismatic | Centrální umbrella doména: účty, ADR, koordinace agentů | **Core** — hostitel Case/Decision infrastruktury |
| prismatic_core | Centrální jádro: adaptivní supervisor, chování | **Core** — infrastruktura primitiv |
| prismatic_kernel | AI platform kernel, ADR, core, health | **Core** |
| prismatic_dd | Due diligence case management, kapitál, AI analýza | **Core** — jeden z Case silo (kandidát ABSP konsolidace) |
| prismatic_hawkeye | Multi-tenant účty + enrichment platforma | **Core** — HISTORICAL cluster dle ADR-034 |
| prismatic_hawkeye_web | Web/LiveView UI pro Hawkeye | **Projection** — HISTORICAL |
| prismatic_evidence (v `prismatic`) | Node/Relation/Graph/Vault/ChainValidator | **Core** — implementace Assertion primitiva |
| prismatic_storage_core | Kanonický storage adapter contract | **Supporting** — ArtifactContract/AssertionContract domov |
| prismatic_storage_{kuzudb,ecto,ets,redis,meilisearch,duckdb} | Storage adaptéry | **Supporting** — implementační detail za primitivy |
| prismatic_power_graph | Grafová analytika, KuzuDB sync | **Supporting/Projection** — projekce Entity/Assertion vztahů (§6), nikdy autorita |
| prismatic_agents | Agentí mesh, capability, koordinace | **Core** — exekutor Transformation |
| prismatic_prompt_library (v `prismatic`) | Verzované, content-hashed prompt šablony | **Supporting** — implementace Transformation `:derivation` konfigurace (§9) |
| prismatic_osint_core | OSINT koordinace agentů, extrakce entit | **Core** — Transformation `:acquisition` exekutor |
| prismatic_osint_{business_financial,czech_legal,eu_institutions,network,social_media,sources} | OSINT doménoví adaptéři | **Projection/Supporting** — konkrétní Transformation implementace |
| prismatic_web | Hlavní Phoenix web aplikace | **Projection** |
| prismatic_api | REST API | **Projection** |
| prismatic_perimeter* | External Attack Surface Management | **Projection/Core** — produktová vertikála nad primitivy |
| prismatic_academy | Learning/case obsah | **Projection** |
| prismatic_auth | Autentizace/autorizace | **Supporting** — implementace Actor/Tenant dimenze |
| prismatic_supervisor | Platform-wide app registry | **Supporting** |
| prismatic_telemetry | Telemetrie: alerting, anomálie | **Supporting** |
| prismatic_mycelial_nx | Mycelial pattern propagation | **HISTORICAL** dle ADR-034 (0 referencí) |
| prismatic_transcendence | Anticipation/predictive-defense enginy | **HISTORICAL** — explicitně porušuje Anti-Mythology Posture (§13, "weapon-system framing") |
| prismatic_embodiment | Avatar identita, persona signature | **Experimental** — bez jasné vazby na primitivum, kandidát ABSP review |
| app_ai_* (6 aplikací) + prismatic_ai_alignment_core | AI alignment ostrov | **Supporting** — HISTORICAL cluster dle ADR-034 |
| sparkline | Samostatný účet/AIAD/analytický produkt | **Unclear** — dle ADR-034 HISTORICAL; vyžaduje explicitní ABSP rozhodnutí, ne mlčení |
| prismatic_flatzone | Auth/cache/DD bridge, minimální obsah | **Unclear** — kandidát ABSP review |
| *(zbývajících ~55 aplikací)* | Viz plná inventura v discovery evidence této mise | Váže se na tutéž tabulku ADR-034; tento dokument neduplikuje plný seznam, cituje ho |

**Ústavní princip pro tuto matici**: žádná aplikace nesmí zůstat "Unclear" natrvalo. Nejasná
klasifikace je sama o sobě signál ABSP kandidatury (buď se ukáže jako implementace primitiva, a
zůstává, nebo ne, a jde do HISTORICAL).

---

## 19. Migration Constitution

Jediný ústavně platný mechanismus přechodu je **ABSP (Absorption & Sunset Protocol)** z
ADR-034: fyzické, jedno-po-druhém mazání aplikací, kompilátor jako rozhodčí (pokud po smazání
kompiluje, byla aplikace skutečně mrtvá kód; pokud ne, nebyla). **Nikdy** "architektonické smazání
deklarací" — tj. nikdy netvrdit, že je něco mrtvé, aniž by to bylo fyzicky odstraněno a ověřeno
kompilací.

Klasifikace ADR-034 (KEEP/CORE, KEEP/ORCHESTRATION, MERGE/ABSORB, HISTORICAL) je zde ratifikována
jako jediná legitimní taxonomie migrace. Tento dokument nepřidává novou terminologii — "Legacy" z
mise navrhovaného seznamu je nahrazeno "HISTORICAL" (ADR-034's již existující, grep-enforcement-safe
termín).

---

## 20. Architektonické zákony (číslované, závazné)

1. **Žádná schopnost nesmí obejít tvar `Input → Transformation → Artifact`** bez evidencí
   podloženého odůvodnění, proč tento tvar nesedí.
2. **Žádný Artifact nesmí existovat bez Transformation, která ho vyprodukovala.**
3. **Žádné Decision nesmí existovat bez lidského podpisu a bez citace konkrétních Assertions.**
4. **Žádná projekce (UI, report, dashboard, graf, export) nesmí být zdrojem pravdy.** Pokud se
   projekce a primitivum rozejdou, primitivum vyhrává vždy.
5. **Žádný nový store nesmí vzniknout, pokud neodpovídá jednomu primitivu nebo dimenzi** (§6).
6. **Žádné duplicitní Case silo nesmí vzniknout.** Existující fragmentace je dluh k vyřešení, ne
   precedens k opakování.
7. **Trust a Uncertainty nesmí být modelovány jako objekty/stores** — jsou to vypočítané
   vlastnosti Confidence algebry na Assertion.
8. **Žádná aplikace nesmí zůstat trvale neklasifikovaná** v Repository Alignment Matrix (§18).
9. **Žádné mazání aplikace nesmí proběhnout jinak než přes ABSP** (§19) — fyzicky, jednotlivě,
   s kompilátorem jako rozhodčím.
10. **Žádné externí tvrzení nesmí porušit NCLB embargo** (§14) ani Anti-Mythology Posture zákaz
    "Cognitive OS"/weapon-system framingu.
11. **Každé budoucí ADR musí explicitně citovat, který zákon z tohoto seznamu naplňuje nebo který
    ústavní princip rozšiřuje.** ADR bez takové citace není platné doktrínou tohoto dokumentu.
12. **Workspace/tenant nesmí být povýšen na primitivum** paralelní k Case — zůstává realizací
    Actor/Tenant dimenze.

---

## 21. Zakázané vzory (Forbidden Patterns)

- Paralelní Case implementace bez FK na tenant/actor (dnešní `assigned_to` jako holý string je
  příklad porušení, které je třeba opravit, ne kopírovat).
- Narativ/report ukládaný jako by byl primárním zdrojem pravdy (např. cachovaný LLM souhrn bez
  odkazu zpět na Assertions, ze kterých vznikl).
- Nepodepsané "Decision" objekty vydávané za rozhodnutí.
- Nový "*_Store" modul, který neodpovídá žádnému primitivu z §2 nebo dimenzi z §2.7.
- Slovo "deprecated" v kódu/komentářích místo ADR-034's HISTORICAL/ABSORB terminologie (koliduje s
  NWB grep enforcementem).
- Marketing/dokumentační jazyk porušující Anti-Mythology Posture (secret-agency cosplay,
  weapon-system framing, "Cognitive OS").
- Grafová vizualizace prezentovaná jako zdroj pravdy místo projekce nad Entity/Assertion vztahy.

---

## 22. Product Evolution Roadmap (skrz primitiva)

- **Krátkodobě**: dokončit `transformation_runs` (P1, ADR-030) — sjednotit tři nekoordinované
  run-stores do jedné implementace Transformation primitiva. Dokončit ED25519 signed Decision
  manifest (W5, ADR-028).
- **Střednědobě**: ABSP konsolidace ≥6 Case silo do jednoho (§11, §19). Sjednotit
  `artifact_storage`/`provenance_artifacts` pod jednotný koncepční model (ne nutně jednu tabulku —
  viz dependency-direction constraint v §6).
- **Dlouhodobě**: každá nová produktová vertikála (Perimeter, DD, Academy, CER, Property
  Intelligence, ...) se stává tenkou projekční vrstvou nad stejnými šesti primitivy — ne novou
  paralelní ontologií. Test úspěchu: nová vertikála by měla vyžadovat nulové nové primitivy, jen
  nové Transformation definice a projekce.

---

## 23. Ratifikace a vztah k existujícím ADR

Tento dokument **povyšuje ADR-029, ADR-030 a ADR-031** ze stavu *Proposed* na **Constitutional —
Accepted by ratification**, protože jejich závěry jsou zde nezávisle re-verifikovány evidencí a
přijaty beze změny jádra (šest primitiv, dvě dimenze). Tento dokument **rozšiřuje ADR-033**
(Competitive Position Paper, §14) a **ADR-034** (Migration Constitution, §19) o chybějící ústavní
rámec, který v nich nebyl — Delete Test, 2035 Test, explicitní produktové hranice (§13),
Repository Alignment Matrix (§18) — beze změny jejich vlastních závěrů.

Žádné budoucí ADR nesmí navrhnout sedmý primitiv, aniž by prošlo testem z §2.8, ani nesmí
navrhnout smazání jednoho ze šesti primitiv, aniž by prošlo Delete Testem z §17 s jiným výsledkem,
než jaký je zde zdokumentován.

---

*Prismatic Constitution v1. Napsáno 2026-07-23. Evidence-backed, ne aspirační. Podléhá jen
budoucímu dokumentu stejné váhy, který výslovně projde stejnými testy a dojde k jinému závěru.*
