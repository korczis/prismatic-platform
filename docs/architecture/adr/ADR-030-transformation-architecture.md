# ADR-030: Transformation Architecture — One Engine, Two Kinds, Explicit Escapes (Phase 07, P1)

> 🇨🇿 **Shrnutí**: Platforma má tři nezávisle vzniklé, téměř izomorfní exekuční stacky
> (PromptLibrary executor · OSINT Tool dispatch · DD Source fetch/normalize) — každý má vlastní
> registry, vlastní span-wrapped executor a vlastní run record. Toto ADR krystalizuje verdikt
> 12-agentního PRODUCT REFOUNDATION auditu (2026-07-21): **Transformation JE kanonická exekuční
> abstrakce platformy**, ale přijímá se v zúžené, red-teamem přeživší formě **„One Engine,
> Two Kinds, Explicit Escapes"** — behaviour `PrismaticCore.Transformation` se dvěma kind-y
> (`:acquisition` Request→Artifacts, `:derivation` Artifacts→Artifacts), s explicitně
> vyjmenovaným, co transformace NENÍ. Prompt ztrácí roli primární osy: Prompt = Transformation
> configuration, jeho execution = Transformation run. Migrace je adapter-first — 272 tool
> modulů se nemění; engine vynucuje provenance by-construction a `transformation_runs` je
> zároveň provenance ledger i cost ledger.

- **Status**: Proposed
- **Date**: 2026-07-21
- **Phase**: Phase 07 P1 (charter: `.claude/session-context/2026-07-20-phase-07-case-centric-consolidation-charter.md`, OQ3 resolved)
- **Evidence**: 12-agent ARCHER SUPREME product-refoundation synthesis
  (`.claude/session-context/2026-07-21-archer-supreme-product-refoundation-session.md`,
  sekce „ONE ENGINE" a „ONE WORKFLOW"; red-team podmínky pro „ONE X" iniciativy)
- **Depends on**: ADR-028 (Provenance Spine, P0) — engine staví NAD spine, nesmí jej předběhnout;
  ADR-027 (Phase 06 Prompt Runtime API) — PromptLibrary adapter až po dokončení Phase 06
- **Supersedes/relates**: formalizuje charter kroky 2-3 („Introduce a formal `Transformation`
  behaviour" + „Wire `Prismatic.PromptLibrary` as the first implementation via an adapter")

## Context (evidence-backed)

Tři exekuční stacky konvergovaly na izomorfní tvar **nezávisle** — to je empirický důkaz, že
abstrakce je reálná, ne vymyšlená:

1. **PromptLibrary** — `Prismatic.PromptLibrary.Execution.Executor.execute/3`
   (`apps/prismatic/lib/prismatic/prompt_library/execution/executor.ex:75-77`):
   `ExecutionRequest` → injected provider module → `{:ok, %Result{}} | {:error, %Error{}}`,
   retry s exponential backoff, per-attempt telemetry spans. `Execution.Result` už nese
   provenance strukturu (`prompt_content_hash` `"sha256:<hex>"`, `attempts`, `latency_ms` —
   `execution/result.ex:52,60`) — ale **pouze in-memory**, nic se neperzistuje.
2. **OSINT Tool** — `PrismaticOsintCore.Tool.default_execute/4` (`apps/prismatic_osint_core/
   lib/prismatic_osint_core/tool.ex:206-224`): ETS registry 272 self-registering modulů,
   jediný dispatch bod obalený `:telemetry.span/3`, dual-layer `ToolRunStore` persistence.
   Perzistuje (`osint_tool_runs` s `entity_id`/`dd_case_id`), ale ztrátově a fire-and-forget.
3. **DD Source** — `PrismaticDd.Source` behaviour (`apps/prismatic_dd/lib/prismatic_dd/
   source.ex:108,116`): `fetch(opts) :: {:ok, [map()]} | {:error, term()}` +
   `normalize(raw_data) :: entity_attrs()` — nejčistší existující oddělení akvizice od
   derivace; `dd_fetch_records` je „model citizen" raw store (ADR-028).

Známé vady na cestě (opraví se migrací, ne jako samostatný projekt):

- **Arity bug**: behaviour deklaruje `@callback run(subject(), state())` — `run/2`
  (`behaviours/provider.ex:176`), ale dispatch volá `module.run(client, query, params)` —
  `run/3` (`tool.ex:236`). Provider-style adaptéry implementující behaviour přesně tedy
  dispatch nikdy nezavolá korektně.
- **Fire-and-forget persistence**: `ToolRunStore.persist_run_async` (`tool_run_store.ex:263`),
  `on_conflict: :nothing` (`:295`) — audit řádek může tiše zmizet (řeší ADR-028 W4;
  engine to dědí jako povinnost, ne jako option).

**Red-team podmínka (závazná)**: každá „ONE X" iniciativa musí mít (a) fyzické smazání
konkurenčních X, (b) test, který selže při obejití. Repo má doložený hřbitov unifikací
(3 „unified Artifact" modely bez adopce, `Nexus.Canonical` osiřelá, prompt-hub smazán
v `4a6c46e1c1`, −12 857 řádků). Toto ADR proto definuje forcing function (viz Acceptance).

## Decision

### 1. `PrismaticCore.Transformation` — kanonická exekuční abstrakce (zúžená forma)

Transformation je **jediná** kanonická abstrakce pro exekuci „práce, která produkuje
persistovatelný, provenance-nesoucí výstup". Přijímá se ve formě **One Engine, Two Kinds,
Explicit Escapes**:

- **`:acquisition`** — Request→Artifacts: dotaz do vnějšího světa (API, registr, crawl);
  výstupem je raw, content-addressed evidence (ADR-028 `provenance_artifacts`).
- **`:derivation`** — Artifacts→Artifacts: čistě vnitřní odvození (extrakce, scoring, LLM
  reasoning, render); výstup nese `input_hashes` lineage na vstupní artifacty.

Domov: **`prismatic_core`** (charter OQ3 — zero-umbrella-dep leaf, na kterém všichni
kandidátní implementátoři už závisí; Investigations-local by vytvořil cyklus).

Behaviour (Elixir pseudokód — normativní tvar kontraktu; přesné názvy polí smí implementace
upřesnit, sémantika ne):

```elixir
defmodule PrismaticCore.Transformation do
  @moduledoc """
  Kanonická exekuční abstrakce platformy (ADR-030).
  Jeden engine, dva kind-y: :acquisition (Request→Artifacts),
  :derivation (Artifacts→Artifacts). Vše ostatní je explicitní escape.
  """

  @type kind :: :acquisition | :derivation

  @typedoc "Content-addressed odkaz na existující artifact (ADR-028)."
  @type artifact_ref :: %{content_hash: String.t()}

  @typedoc """
  Vstup exekuce. :acquisition dostává :request (subject + params, žádné
  artifact vstupy); :derivation dostává :artifacts (content-addressed).
  :context nese case/entity ukotvení — engine je propaguje do runs/artifacts.
  """
  @type input :: %{
          required(:kind) => kind(),
          optional(:request) => %{subject: term(), params: map()},
          optional(:artifacts) => [artifact_ref()],
          optional(:context) => %{
            case_id: String.t() | nil,
            entity_ref: String.t() | nil,
            actor: String.t() | nil
          }
        }

  @typedoc """
  Výstup exekuce. Artifacts jdou do content-addressed store (raw u
  :acquisition, derived s input_hashes lineage u :derivation); assertions
  jsou immutable claims s artifact_hash (ADR-028 W2). Nic mimo output
  se nepovažuje za výsledek — side-effecty jsou zakázané.
  """
  @type output :: %{
          artifacts: [map()],
          assertions: [map()],
          metadata: map()
        }

  @typedoc """
  Statický popis transformace — registrační metadata pro registry,
  UI generování a policy rozhodnutí enginu.
  """
  @type spec :: %{
          id: String.t(),                # "osint.whois", "dd.ares", "prompt.<definition_id>"
          kind: kind(),
          name: String.t(),
          version: String.t(),
          deterministic?: boolean(),     # idempotence je POLICY, ne předpoklad
          input_schema: map(),
          output_schema: map(),
          cost_class: :free | :metered | :llm,
          timeout_ms: pos_integer(),
          tags: [String.t()]
        }

  @doc "Statická sebedeklarace — jediný zdroj pravdy pro registry."
  @callback spec() :: spec()

  @doc """
  Vlastní exekuce. Implementace NEperzistuje, NEretryuje a NEemituje
  telemetrii — to vše dělá engine kolem ní. Vrací čistý output nebo
  strukturovanou chybu (ZERO: žádné bare raise/rescue).
  """
  @callback run(input(), opts :: keyword()) ::
              {:ok, output()} | {:error, term()}

  @doc """
  Deterministický cache klíč pro daný input, nebo :nocache.
  Engine smí cache použít JEN pokud spec().deterministic? == true —
  LLM transformace vrací :nocache, každý run se zapisuje.
  """
  @callback cache_key(input()) :: {:ok, String.t()} | :nocache

  @optional_callbacks cache_key: 1
end
```

### 2. Mapování kandidátů na model + explicit escapes

| Kandidát | Kind | Fit | Poznámka |
|---|---|---|---|
| Prompt execution | `:derivation` | ✅ přímý | `Execution.Result` je už dnes nejbohatší provenance struct (content-hash, attempts) — jen in-memory; adapter po Phase 06 |
| WHOIS | `:acquisition` | ✅ přímý | klasický Request→raw Artifact; existující OSINT adapter |
| DNS | `:acquisition` | ✅ přímý | dtto |
| Registry lookup (ARES, OR, ISIR…) | `:acquisition` | ✅ přímý | `PrismaticDd.Source.fetch/1` je dnes nejčistší akviziční kontrakt v repu |
| NER (entity extraction) | `:derivation` | ✅ přímý | Artifact(text) → Assertions; extractor identity ve spec().version |
| OCR | `:derivation` | ✅ přímý | Artifact(scan) → Artifact(text); binární payload čeká na blob-store ADR (ADR-028 non-goal) |
| Weak signal extraction | `:derivation` | ✅ přímý | signal engine = derivace nad artifacty; 3 soupeřící implementace konvergují sem |
| LLM reasoning | `:derivation` | ✅ s policy | `deterministic?: false`, `cache_key → :nocache` — každý run se zapisuje, cost_class `:llm` |
| Narrative generation | `:derivation` | ✅ přímý | Narrative = sekce Reportu; render-Transformation |
| Risk scoring | `:derivation` | ✅ přímý | Artifacts/Assertions → skóre jako Assertion s confidence |
| Financial enrichment | `:acquisition` | ✅ přímý | externí datový fetch (metered) |
| Export (report/PDF/MD) | `:derivation` | ✅ přímý | render-Transformation; výstup = Artifact + signed manifest (ADR-028 W5) |
| Graph expansion | — | ❌ **escape** | query/projekce nad sdíleným entity store — nemá vlastní artifact výstup, viz níže |
| Monitoring | — | ❌ **escape** | orchestrace (Continuous Case, charter P2) — *plánuje* transformace, není jí |
| Alerting | — | ❌ **escape** | dtto — reakce na diff mezi runs, vrstva NAD enginem |

**Explicit escapes — co Transformation NENÍ a proč** (bez tohoto výčtu by abstrakce zdegenerovala
na „všechno je transformace", což red-team identifikoval jako cestu ke hřbitovu unifikací):

1. **Graph expansion + entity resolution** — operace nad *sdíleným, mutable* entity store
   (Working State rovina, ne Artifact rovina). Nemají tvar `input → immutable output`; jsou to
   queries/projekce s merge sémantikou. Vynucení do transformace by buď zfalšovalo immutabilitu
   výstupu, nebo rozbilo merge. Zůstávají API sdíleného store (Entity jako 6. primitiv, P2).
2. **Streaming progress** — PubSub progress eventy (`osint:run:#{run_id}`) jsou UX kanál, ne
   výsledek. Kontrakt `run/2` je synchronní `input → output`; streaming zůstává MIMO behaviour
   (engine smí emitovat telemetry/progress kolem, implementace ne).
3. **Monitoring / Alerting** — to je orchestrace: rozhodování *kdy a co* spustit a *jak reagovat*
   na výsledek. Patří do Continuous Case vrstvy (charter P2, revenue-kriticky P1,5), která je
   klientem enginu, ne jeho součástí.
4. **Stavové session** (chat session, LiveView stav, blackboard) — mutable Working State;
   artifacty z nich *vznikají* v decision pointech (snapshot pattern), ale session sama
   transformací není.

### 3. Prompt model — verdikt (výzva „challenge the assumption that Prompt is primary")

**Prompt NENÍ primární osa platformy.** Objektový stress-test refoundation mise provedl test
„Prompt zmizí": celý perzistovaný řetěz Case→Transformation→Artifact→Assertion→Decision přežije
beze změny sémantiky. Závěr:

- **Prompt = Transformation configuration** — pojmenovaná, verzovaná konfigurace jedné konkrétní
  `:derivation` transformace (`spec().id = "prompt.<definition_id>"`, template + output contract
  = `input_schema`/`output_schema`).
- **Prompt execution = Transformation run** — jeden řádek `transformation_runs`, nic víc.

Prompt Library tím neztrácí hodnotu — stává se *knihovnou konfigurací* jednoho druhu
transformace, místo aby byla souřadnicovým systémem celé platformy. Produktová osa je Case
(charter, positioning session 2026-07-20); tento verdikt je s ní konzistentní a uzavírá
původní zadání uživatele („Prompt demoted to one implementation of a generic Transformation").

### 4. Engine povinnosti (co engine vynucuje kolem každé implementace)

Engine — tenká vrstva v `prismatic_core` volaná adaptery — garantuje vlastnosti, které dnes
každý stack řeší (nebo neřeší) po svém:

1. **Provenance by-construction**: každý run zapíše `content_hash` výstupních artifactů
   (u `:acquisition` přes raw bytes, ADR-028), u `:derivation` navíc `input_hashes` lineage;
   persistence je **transakční** (`Ecto.Multi`: run + artifacts v jedné transakci; selhání =
   `{:error, :provenance_write_failed}`, run bez provenance je failed run — ADR-028 W4, ZERO).
2. **Idempotence jako policy, ne předpoklad**: `spec().deterministic?` řídí cache. Deterministické
   transformace smí engine zodpovědět z cache přes `cache_key/1`; nedeterministické (LLM) vrací
   `:nocache` a **každý run se zapisuje** — nedeterminismus je důvod pro víc evidence, ne míň.
3. **Retry + telemetry**: retry policy (exponential backoff, per-attempt záznam — generalizace
   `Execution.RetryPolicy` + attempt ledgeru z `Execution.Result`) a jednotný telemetry span
   (generalizace `[:prismatic_osint, :tool, :execute]` z `tool.ex:220`); implementace samy
   neretryují a neemitují.
4. **`transformation_runs` tabulka (P1)** — sjednocuje `Execution.Result` (in-memory) a
   `ToolRunStore.ToolRun` do jednoho perzistentního záznamu. **Cost ledger = provenance ledger**
   (byznys agent refoundation mise: per-case marže se stává SQL dotazem):

   | Sloupec | Význam |
   |---|---|
   | `id`, `transformation_id`, `transformation_version`, `kind` | identita běhu |
   | `status`, `started_at`, `completed_at`, `duration_ms` | lifecycle |
   | `input_hashes` (array), `output_artifact_hashes` (array) | lineage (provenance spine) |
   | `case_id`, `entity_ref`, `actor` | ukotvení (Actor/Tenant dimenze) |
   | `attempts` (jsonb) | per-attempt ledger (z `Execution.Result.attempts`) |
   | `error` | strukturovaná chyba posledního pokusu |
   | `provider`, `model` | kdo práci fyzicky vykonal |
   | `token_usage` (jsonb), `cost_estimate` (numeric), `cost_currency` | metering — jeden řádek je současně auditní a účetní záznam |

   Deprecation dráha dle ADR-028 Amendment 1: `osint_tool_runs.result` = normalizovaná projekce
   `transformation_runs`; žádný třetí run store nevznikne (CI gate).

### 5. Transformation Graph

```mermaid
flowchart TB
    subgraph ORCH["Orchestrace — MIMO engine (AI klient, workflow, Continuous Case, UI)"]
        AI["AI orchestrátor / dd-investigate v2 / LiveView"]
    end

    REG["Transformation Registry\n(spec/0 sebedeklarace)"]

    subgraph ENGINE["PrismaticCore.Transformation Engine (prismatic_core)"]
        VAL["validate input_schema"] --> CACHE{"deterministic?\n+ cache_key/1"}
        CACHE -- "hit" --> REPLAY["replay persisted run"]
        CACHE -- "miss / :nocache" --> RUN["run/2\n+ retry + telemetry span"]
        RUN --> PERSIST["transakční persist\ntransformation_runs + artifacts\n(Ecto.Multi)"]
    end

    AI -- "invoke(spec_id, input)" --> ENGINE
    REG --> ENGINE

    ENGINE -- ":acquisition\nRequest → Artifacts" --> RAW["provenance_artifacts\n(raw, content_hash — ADR-028 W1)"]
    ENGINE -- ":derivation\nArtifacts → Artifacts" --> DER["derived artifacts\n(input_hashes lineage)"]

    RAW --> ASSERT["provenance_assertions\n(claim + artifact_hash — ADR-028 W2)"]
    DER --> ASSERT
    ASSERT --> CASE["Case → Decision\n(signed manifest — ADR-028 W5)"]

    STORE[("Sdílený entity store\n(Working State)")]
    STORE -. "escape: queries/projekce\ngraph expansion, entity resolution" .-> AI
```

Orchestrace (kdy, co, v jakém pořadí, jak reagovat) je **klient** enginu — v souladu s ONE
WORKFLOW verdiktem („veškerá produktová orchestrace = Case→Transformation→Artifact→Decision na
jednom Elixir enginu; AI orchestrace je klient enginu; dev tooling mimo tezi").

### 6. Adapter-first migrace

Žádný big-bang rewrite (non-goal roadmapy: „žádný rewrite 272 tools"):

1. **`PrismaticOsintCore.Tool` deleguje** — `default_execute/4` se stane adapterem: postaví
   `input` (`kind: :acquisition`), zavolá engine, engine zavolá stávající `search/2` resp.
   `init/1`+`run/2` beze změny adaptérů. **272 tool modulů se nemění a dál kompilují.**
   Cestou se opraví arity bug (`run/3` dispatch na `tool.ex:236` vs `run/2` callback na
   `provider.ex:176`) — v adapteru, s regresním testem (NMND).
2. **`PrismaticDd.Source` deleguje** — `fetch/1` = `:acquisition`, `normalize/1` = `:derivation`
   emitující assertions (ADR-028 W2); `dd_fetch_records` zůstává grandfathered raw store za
   jednotným read API.
3. **Fire-and-forget umírá cestou** — adaptery persistují výhradně přes engine, který dědí
   transakční záruky ADR-028 W4; `persist_run_async` (`tool_run_store.ex:263`) se stává
   projekční zápis, ne jediný záznam.
4. **`Prismatic.PromptLibrary` = první first-class implementace** — ale **až po dokončení
   Phase 06** (ADR-027 boundary: de-mock, EEx removal; nedotýkat se in-flight worktree).
   Adapter obalí `Executor.execute/3`; `Execution.Result` se namapuje na `transformation_runs`
   řádek (P1.4 roadmapy).
5. **Pořadí** (roadmap P1): P1.1 behaviour + engine v `prismatic_core` ∥ P1.3 Case konsolidace
   (disjunktní worktrees) → P1.2 `transformation_runs` → P1.4 PromptLibrary adapter.

## Acceptance criteria (red-team forcing function)

„ONE ENGINE" bez forcing function by skončil na hřbitově unifikací. Proto:

1. **Adopční test (NCLB)**: CI test selže, existuje-li v produktové cestě exekuční dispatch,
   který obchází engine (whitelist: escapes ze sekce 2; dev tooling mimo tezi). Claim
   „one engine" je VERIFIED až když unmapped == 0.
2. **Fyzické mazání**: po P1.4 se legacy `PromptEngine.Executor` (bez provenance) fyzicky maže —
   kompilátor je rozhodčí; delegující adaptery (`Tool.default_execute`, `Source` dispatch)
   nesmí mít druhou, ne-engine cestu.
3. **Provenance walk**: E2E test — spusť jednu `:acquisition` a jednu `:derivation`; z ČISTĚ
   perzistovaných dat zrekonstruuj lineage run → output_artifact_hashes → input_hashes → raw
   artifact, přepočítej SHA-256, srovnej content_hash (rozšíření custody-walk testu ADR-028).
4. **Cost query**: `SELECT sum(cost_estimate) FROM transformation_runs WHERE case_id = $1`
   vrací smysluplný výsledek pro case s aspoň jedním LLM runem (metering je akceptační
   kritérium, ne dodatek).

## Non-goals

- **Žádné předběhnutí ADR-028 P0** — engine staví na `provenance_artifacts`/assertions; dokud
  P0 nedoběhne (W5 zbývá), z tohoto ADR se implementuje nic.
- **Žádný rewrite 272 tool modulů** — adapter-first je závazný; změna adaptérů je selhání návrhu.
- **Žádné force-fit escapes** — graph expansion, entity resolution, monitoring, alerting,
  streaming, stavové session se do behaviour NEtlačí (viz sekce 2).
- **Žádné dotčení Phase 06 in-flight souborů** (ADR-027 boundary); PromptLibrary adapter až po ní.
- **Žádná nová umbrella app** — engine žije v existující `prismatic_core`.
- **Žádná orchestrace v enginu** — DAGy, plánování, re-runs, diff/alert patří klientům
  (Continuous Case, charter P2/P1,5).

## Consequences

- Pozitivní: jedna abstrakce místo tří stacků; provenance a metering by-construction (jeden
  řádek = auditní i účetní záznam); „Prompt zmizí" test drží — platforma přestává být rukojmím
  jednoho feature typu; nové schopnosti (OCR, NER, scoring) se přidávají jako implementace,
  ne jako nové apps (léčí vzor selhání z delečního auditu: „každá feature = nová app").
- Negativní/cost: +1 behaviour + engine modul + `transformation_runs` tabulka; dvojí zápis
  během přechodu (`osint_tool_runs` jako projekce); adaptery přidávají jednu vrstvu nepřímosti
  na hot path (měřit proti PERF budgets); forcing function přidává CI friction (záměrně).
- Riziko: střední — hlavní riziko není technické, ale adopční (hřbitov unifikací); mitigace
  = acceptance criteria výše + adapter-first (žádný big-bang okamžik, kdy „všechno musí
  přejít najednou").

## Rollout

1. Vlastní worktree per WOS (`just wt-new claude transformation-engine`); scope claim na
   `apps/prismatic_core`, `apps/prismatic_osint_core`, `apps/prismatic_dd`; PromptLibrary
   scope až v P1.4 (po Phase 06).
2. Pořadí: behaviour + spec typy → engine (validate/cache/retry/telemetry/persist) →
   `transformation_runs` migrace → Tool adapter (+ oprava arity bugu s regresním testem) →
   Source adapter → PromptLibrary adapter → fyzické smazání legacy `PromptEngine.Executor` →
   adopční CI test.
3. Každý krok s regresními testy (NMND/TACH); `mix format`, `--warnings-as-errors`,
   ZERO/SEAL grep gates per pre-commit; PERF měření adapterové vrstvy na hot path.
4. GITL: implementační commity linkují GitLab issue P1 slice (založit při kickoffu).
