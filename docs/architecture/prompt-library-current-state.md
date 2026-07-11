# Prompt Library — Current State Architecture Map

**Status**: Phase 0 discovery output. Produced 2026-07-10 in worktree `wt/claude/prompt-library/20260710-212150`
(base `main`@`7f074a47432161ecacc059e5acaff16d7bb4dc37`) before any production code was written, per the Phase 0
exit gate ("no production code changes before the ownership decision is documented").

**🇨🇿 Shrnutí**: Průzkum ukázal, že platforma už obsahuje minimálně **6 nezávislých, vzájemně nepropojených
"prompt library" implementací**, **5+ nezávislých LLM provider klientů**, **4 překrývající se odpovědní
cache** a fragmentovanou telemetrii/cost-tracking napříč 6+ jmennými prostory s **10+ neshodujícími se
hardcoded ceníky**. Než se postaví nová "Prompt Library" nadstavba, je nutné rozhodnout o vlastnictví a
konsolidační strategii — to je obsahem tohoto dokumentu a je to rozhodnutí, které vyžaduje schválení
uživatele dřív, než začne Phase 1.

---

## 0. Headline finding

This is **not** a greenfield feature. It is a **consolidation problem disguised as a greenfield feature
request**. The mission brief's own anti-patterns section explicitly forbids "leave duplicate providers and
prompt structs with no migration plan" and "create UI screens disconnected from real execution" — and the
codebase, right now, already violates both, repeatedly, independently, in at least four different apps.
Building a 7th prompt-library system without consolidating the existing 6 would make the platform's
documented duplication problem categorically worse, not better.

Five discovery agents ran in parallel across the full `apps/` tree (95 apps). Their raw findings are folded
into the tables below. Every module listed was read (not guessed from its name), and every "no callers
found" claim is a grep-verified negative, not an absence of search effort.

---

## 1. Existing "Prompt Library" systems (prompt definition + storage)

| # | Module/path | Owning app | Responsibility | Storage | Callers | Tests | Status | Disposition |
|---|---|---|---|---|---|---|---|---|
| 1 | `PrismaticCore.Schema.LLM.Prompt` — `apps/prismatic_core/lib/prismatic_core/schema/llm/prompt.ex` | prismatic_core | Full Ecto schema, typed variables (string/int/float/bool/array/object), Mustache-style `render/2`, cross-validates template vs. variable schema, deterministic UUID | Ecto schema `llm_prompts`, **never wired to a Repo anywhere** | none outside itself/tests | property test | **Dead** (reference impl, not integrated) | deprecate after migration / fold design into canonical model |
| 2 | `Prismatic.PromptEngine` (+`Registry`,`TemplateEngine`,`Executor`,`ResultStore`) — `apps/prismatic/lib/prismatic/prompt_engine/` | prismatic | Filesystem markdown (`.claude/prompts/**/*.md`) + hand-rolled YAML frontmatter parser + hand-rolled Mustache-like renderer + multi-provider executor | ETS + filesystem, no DB | `mix prompt.run`, supervised GenServer (Registry+ResultStore started in `application_supervisor.ex`), `PromptLibraryLive` (unrouted) | 3 test files | **Production-wired** (CLI + supervision), narrow scope | reuse the CLI/registry pattern; retire the duplicate `{{var}}` substitution in `Executor.build_prompt_from_template/2` (own admission: "Future enhancement: Load templates from Prismatic.Prompts.Storage when available") |
| 3 | `Prismatic.Prompts` (+`Core.Types.*`,`DSL`,`Scorer`,`Storage.{Adapter,Filesystem,PrismaticAdapter}`) — `apps/prismatic/lib/prismatic/prompts/` | prismatic | Elaborate fragment/overlay/version domain model, pluggable multi-backend storage (ETS/Ecto/Meilisearch/KuzuDB), authoring DSL | Abstract KV-namespace over `PrismaticStorage` trait, not relational | **Functionally orphaned** — only one incidental type-reference caller found | 1 test file for `core/types` only; `dsl.ex`/`scorer.ex`/`storage/*.ex` largely untested | Self-documented in-repo as **"73% complete (~5,801 lines implemented)"** (`apps/prismatic/PROMPT_IDE_ARCHITECTURE.md`) | reuse the type system (fragments/overlays/versioning is the richest design found) as the *conceptual* basis for the canonical model; delete the unused storage adapters after migration |
| 4 | `Prismatic.Prompts.{Prompt,PromptRun,PromptQueue,QueueItem,QueueRun,PromptExecutor}` — same `prismatic/lib/prismatic/prompts/` dir, different files | prismatic | **Durable Postgres-backed FIFO queue** for prompt execution — at-least-once delivery, retry, horizontal scaling via 2 supervised executor workers | Postgres tables `prompts`, `prompt_runs`, `prompt_queue`, `prompt_queue_runs` | `Prismatic.Prompts.PromptQueue`/`PromptExecutor` **actively supervised** in `application_supervisor.ex`; consumed by 7 `prismatic_web` LiveViews + MCP executor worker + replay subsystem | 4 test files | **The real production execution backbone** | **reuse as the execution/queue layer** — this is the strongest production-proven piece in the whole audit |
| 5 | `Prismatic.LLM.PromptLibrary` — `apps/prismatic/lib/prismatic/llm/prompt_library.ex` | prismatic | Minimal ETS KV store, explicit `# @todo: wire real persistent store (Repo/Mnesia)` | ETS only | none outside itself/tests | 1 test file | **Orphaned dev stub** | delete after migration (no callers to break) |
| 6 | `Prismatic.PromptLibrary.PromptIndexer` (+`PromptLibraryContext`) — `apps/prismatic/lib/prismatic/prompt_library/prompt_indexer.ex` | prismatic | Parses TOML-frontmatter markdown corpus (`apps/prismatic/priv/prompts/`, ~50 files, part of a larger 27k-prompt OSINT corpus), indexes into Meilisearch index `"prompt_library"` | Meilisearch only, no DB row per prompt | `PrismaticWeb.Contexts.PromptLibraryContext` → routed `LlmPromptLibraryLive` (`/llm/prompts`) | 1 test file | **Production-wired**, routed UI | reuse as the *search projection* pattern (Meilisearch-over-canonical-store), not as the source of truth |
| 7 | `PrismaticWeb.Schemas.Prompt` + `Contexts.Prompts` + `Prompts.{Renderer,VariableParser,VariableValidator,EexTransformer,Executor,ExecutionSupervisor,Adapters.*}` — `apps/prismatic_web/lib/prismatic_web/{schemas/prompt.ex, prompts/, contexts/prompts.ex}` | prismatic_web | **The most sophisticated rendering pipeline found**: typed/defaulted variable syntax `{{NAME:TYPE=DEFAULT}}`, real `EEx.eval_string/2` with prompt-injection guarding (`detect_code_injection/1`), draft/publish workflow, version diff/rollback, per-run execution supervision | Postgres tables `prompts`, `prompt_versions`, `prompt_runs`, `prompt_collections` (migration `20251006020000_create_prompt_hub_system.exs`) | Only `PromptEditorLive` — **which is not mounted in the router in this checkout** | Extensive (renderer_test, eex_transformer_test, variable_validator_test, executor_test, execution_supervisor_test, adapters/*_test, contexts/*_test — best-tested subsystem found) | **Best-engineered, but currently unreachable via HTTP** (orphaned route) | **strongest candidate for the canonical rendering engine** — `EexTransformer` is the only real, safety-guarded EEx-for-LLM-prompts implementation in the repo |
| 8 | `PrismaticWeb.Schemas.LlmPrompts` (+`LlmPromptVersions`,`LlmPromptUsage`,`LlmPromptTests`,`LlmPromptAnalytics`) + `PrismaticWeb.PromptLibrary` + `PromptApiController` | prismatic_web | Second, independent CRUD/search system over a **different table** (`llm_prompts`, no `variables`/`engine` column — no rendering logic at all on this schema) | Postgres tables `llm_prompts`, `llm_prompt_versions`, `llm_prompt_analytics`, `llm_prompt_tests`, `llm_prompt_usage` (**usage migration disabled via `.exs.skip`**) | `PromptApiController` (routed `/v1/prompts`), `PromptManagerLive` (routed `/llm/manager`), IDE LiveViews | Yes, multiple | **Production-wired REST API**, but has a `when false do` dead guard clause (`list_prompts/1:67`) and a **table-schema migration conflict**: two different migrations at the identical timestamp `20250930213834` create `llm_prompt_analytics` in both `prismatic` and `prismatic_web` with contradictory DDL and contradictory assumptions about whether the tables share a database (they do, confirmed via `PrismaticWeb.Repo` delegating to `Prismatic.Repo`) | **This is the system the current public REST API (`/v1/prompts`) actually serves** — any new canonical API must either replace this surface deliberately (with a migration plan for existing API consumers) or be told this table is out of scope |
| 9 | `Prismatic.OSINT.Enrichment.PromptBuilder` — `apps/prismatic/lib/prismatic/osint/enrichment/prompt_builder.ex` | prismatic | Real `EEx.eval_file/2` template compile/eval with caching and `include/2` composition, from `.md.eex` files | Filesystem, 1 template file present | **No callers found anywhere** (some agent config paths derive template names for files that don't exist on disk) | 1 test file | Built but seemingly abandoned mid-integration | fold into canonical renderer's EEx-composition design, then delete |

**Net**: 9 distinct definition/storage/rendering subsystems, of which exactly **2 are genuinely
production-load-bearing end-to-end** (#4 the Postgres queue/executor, #6 the Meilisearch OSINT corpus
browse), **1 is production-wired but scoped to CLI** (#2), **1 serves the current public REST API** (#8),
**1 is the best-engineered but currently unroutable** (#7), and the rest (#1, #3, #5, #9) are dead or
orphaned code with no external callers.

---

## 2. LLM provider client stacks

Five largely independent clusters, each re-implementing provider selection, request/response normalization,
and (in 4 of 5 cases) their own rate limiter and/or circuit breaker:

| Cluster | Location | Providers | Production status | Notable defects |
|---|---|---|---|---|
| **A1** `Prismatic.LLM` facade + `RuntimeAdapter` | `apps/prismatic/lib/prismatic/llm/{runtime_adapter,client/*,clients/*}.ex` | Anthropic (Anthropix hex pkg), OpenAI (Finch+hand-rolled SSE), OpenRouter, Ollama (delegates to Cluster D), LM Studio (Req), Mock/Local | **Governance-mandated sole entry point** — enforced by a custom Credo rule (`dev/credo/check/llm_adapter_enforcement.ex`) that **does not cover clusters A2/B/E**, so the enforcement is only partial | LM Studio streaming returns full response as one chunk, not real token streaming |
| **A2** `Prismatic.LLM.ProviderBehaviour`/`Adapters.*`/`ProviderRegistry`/`Router`/`RouterV2` | same tree, parallel files | Claude/OpenAI/Ollama/LM Studio/llm.cpp, second independent client set | Used by OSINT agents + web dashboards (different caller set than A1) | `ProviderRegistry` docstrings reference Gemini/Mistral/DeepSeek that are **not implemented anywhere**; `FallbackChain` has **zero callers found**; `RouterV2` ships a full genetic-algorithm provider-selection optimizer (crossover/mutation/genomes) with no confirmed production caller beyond its own supervisor |
| **B** `PrismaticWeb.LLM.*` (Gateway/Providers/Orchestrator/IntelligentRouter/RateLimiter/CircuitBreaker) | `apps/prismatic_web/lib/prismatic_web/llm/` (~140 files) | Anthropic/OpenAI/Ollama/LlamaCpp/LM Studio/OpenRouter | **Actively supervised**, booted in `prismatic_web/application.ex`; consumed cross-app by `prismatic_crawler`, `prismatic_czech_courts` | `CostTracker` is an **explicit stub always returning $0**, still wired into the dashboard and orchestrator; `cancel_request/1` on Anthropic adapter is `{:error, :not_supported}`; two separate circuit-breaker structs in the same app |
| **D** `PrismaticOllama` (standalone app) | `apps/prismatic_ollama/` | Ollama only | Real Req-based client, own failover/model-selection logic independent of A2/B | consumed by A1's Ollama path and `PrismaticDd.AiAnalysis` |
| **E** `LLM.*` (bare, no app prefix) | `apps/prismatic_ir_pvm/lib/llm/` | Claude/OpenAI/Ollama/LM Studio/Local/Mock | Self-contained, **100% coverage enforced** via ExCoveralls, used only inside the IR/PVM compiler pipeline | Top-level unprefixed module names (`LLM.Config`, `LLM.ClientBehaviour`) — latent collision risk; independent rate limiter decorated with formal invariant annotations not used elsewhere |

No Bedrock or Vertex AI integration exists anywhere (`grep` confirmed zero hits). `Prismatic.LLM.Telemetry`
explicitly documents itself as replacing "fragmented telemetry ... scattered across" 6 prior namespaces —
and, per the telemetry audit below, that consolidation did not actually happen; new fragmentation was added
on top of it.

**Rate limiters/circuit breakers found**: at least 7 independent hand-rolled implementations (no
`:fuse`/`:ex_rated` or similar hex package used anywhere for LLM traffic).

---

## 3. Caching layers

Four independent LLM-response caches, plus ~15 general-purpose caches in adjacent domains:

| # | Module | Backend | Key scheme | Callers | Status |
|---|---|---|---|---|---|
| A1 | `Prismatic.LLM.Cache` (+`SemanticCache` L2) | Redis (`Prismatic.Cache.Redis`) + ETS (semantic L2) | SHA-256 of normalized `{messages, model, temperature, max_tokens, ...}` | `prismatic/llm/provider.ex`, `prismatic_web/llm/orchestrator.ex` | Production, has telemetry, **no single-flight** |
| A2 | `PrismaticWeb.Redis.LLMCache` | Redis (`PrismaticWeb.Redis`, a **second, independent** Redis pool) | SHA-256(16 hex chars) of `provider|model|prompt|system|temp` string | `dashboard_live.ex` | Production, own stats storage, **no single-flight** |
| A3 | `Prismatic.LLM.Bridges.ChatGPT.Cache` | ETS | model+content-hash+bucketed params | **none found outside its own file/tests** | Dead/orphaned |
| A4 (proposed, unbuilt) | "BRAVO SQUAD" design doc, `apps/prismatic_ir_pvm/.claude/reports/2025-11-16-bravo-squad-llm-cache-strategy.md` | — | — | — | Never implemented — a 5th design that would have overlapped A1-A3 |

`PrismaticIrPvm.Cache` (explicitly named as a discovery anchor in the mission brief) is confirmed to be a
**general-purpose** ETS namespace cache (workflow/case lookups), **not currently used for LLM data at all**
— it is a plausible reusable L1 backend, not an existing LLM cache to preserve behavior for.

**Three independent Redis connection pools exist** (`Prismatic.Cache.Redis`, `PrismaticWeb.Redis`,
`PrismaticStorageRedis`) — a new cache layer should reuse one of these rather than opening a fourth pool.

`Prismatic.Cache.IntelligenceHooks` is a pre-existing telemetry-aggregation hub that already expects to
listen to `Prismatic.LLM.SemanticCache` — a new cache's telemetry should either feed this hook or be added
to its `@caches` list, per the mission's own "no second telemetry universe" rule.

**No single-flight/stampede protection exists anywhere in the codebase** (`grep` for
`single_flight|stampede` returned zero hits across all 95 apps) — this is a genuine gap the mission's
cache-layer requirements (§8.4) would newly fill, not duplicate.

---

## 4. Evaluation, cost tracking, telemetry

- **Evaluation**: `Prismatic.Prompts.Scorer` scores execution *mechanics* (latency/reliability/token/cost
  efficiency), not output correctness — it is not a golden-dataset/assertion evaluator. The only genuine
  "LLM-judges-content" pattern found is `Sparkline.Analysis.LLMJudgeV1` (Claude Haiku at temp=0, JSON
  schema output, content-hash cached) — real but scoped to one product feature, not reusable. **No
  golden-dataset/deterministic-assertion evaluation framework exists anywhere in the repo.** This is a
  genuine gap the mission would fill net-new.
- **Cost tracking**: **at least 10 independent hardcoded pricing tables** across `prismatic`,
  `prismatic_web`, `prismatic_ollama`, `prismatic_ir_pvm`, with materially inconsistent $/token figures for
  the *same* models (e.g. Claude Sonnet priced 5× differently between two of them).
  `PrismaticWeb.LLM.CostTracker` is a **production-wired stub that always returns $0** — actively
  misleading the dashboard it feeds. `Prismatic.LLM.CostTracker` (the `prismatic`-app one) is the only full
  GenServer implementation with quota enforcement and real telemetry.
- **Telemetry**: `Prismatic.LLM.Telemetry` declares itself canonical (`@events`, 6 event names) but the
  actual `:telemetry.execute` call sites found across the repo number **40+ distinct `[:prismatic, :llm,
  *]` events** plus **6 other top-level namespaces** (`prismatic_web`, `prismatic_crawler`, `prismatic_ir_pvm`,
  bare `app`, `mycelial`, bare `llm`) — the stated consolidation did not happen. No OpenTelemetry usage
  exists anywhere for LLM calls (confirmed zero hits); all observability is `:telemetry` + Logger + two
  Ecto-persisted event/cost sink tables (`llm_telemetry_events`, `llm_costs`) in `prismatic_web`.
- **Token counting**: one heuristic (non-tiktoken) estimator, `Prismatic.LlmPvm.Tokenizer`, scoped to the
  IR-PVM compiler pipeline; everywhere else, token counts come directly from provider API `usage` fields.
- **Benchmarking**: no dedicated suite benchmarks real LLM API latency/cost/quality across providers. The
  one Benchee suite found (`PrismaticWeb.LLM.Providers.OpenRouterBenchmarks`) only benchmarks local adapter
  code paths (token estimation, validation), not live calls.

---

## 5. Real production callers (migration candidates)

Ranked by migration readiness (low-complexity first):

| Rank | Module | App | Prompt construction today | LLM client used | Tests | Notes |
|---|---|---|---|---|---|---|
| 1 | `Prismatic.OSINT.Enrichment.PromptBuilder` + 6 agents | prismatic | EEx templates on disk | `Enrichment.ClaudeClient` (raw HTTP) | yes | Already template-shaped; lowest-friction migration |
| 2 | `Prismatic.Trust.Prompts.ContradictionAnalyzer` | prismatic | Hardcoded system/developer/user heredocs, ships its own response-contract validation + 3 canned examples | `PrismaticWeb.LLM.Orchestrator` via `apply/3` | yes | Already bundles prompt+contract+examples — closest thing to a "seed prompt" in the repo today |
| 3 | `LLM.Prompts` (IR generation + refinement) — matches mission brief's `ir.generate.workflow` / `ir.repair.validation_errors` almost exactly | prismatic_ir_pvm | Hardcoded heredocs + `Enum.join` | Pluggable (6 client modules) | yes, + 3 property tests | Refinement-loop iteration logic is entangled with prompt selection — needs care to preserve semantics |
| 4 | `Prismatic.Investigations.IR.EntityExtractor` | prismatic | `@extraction_prompt <> text` | Multi-provider dispatch | yes | Provider-selection logic needs separating from prompt text before migration |
| 5 | `PrismaticDd.AiAnalysis` | prismatic_dd | Raw heredoc + JSON interpolation | Ollama-only (deliberate, local-first for DD data sovereignty) | yes | Preserve the intentional no-cloud-fallback design |
| 6 | `Prismatic.Trust.ContradictionEngine` (4 inline detectors) | prismatic | **4 near-duplicate raw heredocs**, only parameter is the contradiction `type` | `PrismaticWeb.LLM.Orchestrator` via `apply/3` | **no dedicated unit tests found** | Highest value-per-effort: migrating also deduplicates 4→1 parameterized template |
| 7 | `PrismaticCrawler.LLMExtractor`/`LLMValidator` + `PrismaticCzechCourts.Extraction.LLMEntityExtractor` | prismatic_crawler, prismatic_czech_courts | `build_extraction_prompt/2`, `build_validation_prompt/3` (near-identical pattern in 3 places) | `PrismaticWeb.LLM.Providers.AnthropicAdapter` (+ Ollama/OpenAI for czech_courts) | yes | Consolidation opportunity, not just migration |
| 8 | `Prismatic.RAG` (2 copies: `catch/rag.ex`, `search/rag.ex`) | prismatic | Duplicated `build_prompt/2` in two modules | `Prismatic.LLM.Client.run(:openrouter, ...)` | not found | Dedupe the two RAG modules as part of migration |

**Report generation (executive summary / technical findings)**: checked ~15 candidate modules across
compliance/perimeter/CER/DD/crisis-intelligence apps — **none of them call an LLM**; they are deterministic
string/template builders. The mission brief's assumption that a dedicated "LLM-generated report" module
exists in this domain is **not borne out by the code** — this seed prompt category (`report.*`) would be
genuinely new capability, not a migration.

**`prismatic_nabla`**: checked per the mission brief's epistemic hint — **no LLM prompt call sites exist**
there at all; it is a formal-verification (Lean4/Bayesian) subsystem, unrelated to LLM prompting.

---

## 6. Real data-flow path today (for the strongest existing pipeline, #4 + #7 combined conceptually — they are not actually connected to each other)

```
PrismaticWeb.PromptEditorLive (unrouted)
  -> PrismaticWeb.Contexts.Prompts.render/3
  -> PrismaticWeb.Prompts.Renderer
       -> VariableParser.parse/1
       -> VariableValidator.validate/2
       -> EexTransformer.transform/1 + render/3   (real EEx.eval_string/2, injection-guarded)
  -> [dead end: no execution wiring from here to a provider client]

Prismatic.Prompts.PromptQueue (Postgres-backed, supervised)
  -> Prismatic.Prompts.PromptExecutor (2 supervised workers)
  -> Prismatic.LLM.Client (Cluster A1)
  -> Provider HTTP call
  -> Prismatic.Blackboard (result logging)
  -> Repo (prompt_runs)
  -> PubSub -> prismatic_web LiveViews (queue dashboard, run/result views)
```

The best rendering engine (`EexTransformer`) and the best execution backbone (`PromptQueue`/`PromptExecutor`)
are in **different apps and are not wired to each other**. Building the canonical Prompt Library likely
means connecting these two rather than writing either from scratch.

---

## 7. Duplication summary (facts, not recommendations, per mission §4.2)

1. Two Ecto schemas map to the **same `prompts` table** with incompatible field sets
   (`Prismatic.Prompts.Prompt` vs `PrismaticWeb.Schemas.Prompt`), confirmed sharing one physical DB.
2. Two migrations at the **identical timestamp** `20250930213834` create `llm_prompt_analytics` in two
   different apps with contradictory DDL and contradictory database-topology assumptions.
3. `llm_prompt_usage` migration is disabled (`.exs.skip`) while its schema module still references the table.
4. Dead `when false do` guard clause in `PrismaticWeb.PromptLibrary.list_prompts/1`.
5. `PrismaticWeb.Schemas.Prompt` advertises 5 rendering engines (`eex|liquid|mustache|handlebars|plain`) but
   only implements 2 (naive `eex` substitution, not real EEx; `plain`) — no `liquid_ex`/`solid`/mustache dep
   exists anywhere in the repo.
6. Two dead `render/2` functions (`Schemas.Prompt`, `PrismaticCore.Schema.LLM.Prompt`) relative to what's
   actually exercised.
7. Three fully-built, tested LiveViews (`PromptIdeLive`, `PromptEditorLive`, `PromptLibraryLive`) have **no
   route** in `router.ex` — their test suites presumably pass against unmounted code.
8. At least 5 independent multi-provider LLM execution wrappers, each re-implementing provider
   selection/normalization for the same 4 providers.
9. At least 4 independent LLM-response caches with 3 different key schemes and 2 different Redis pools.
10. At least 10 independent hardcoded LLM pricing tables with inconsistent per-token rates for identical models.
11. A production-wired cost tracker (`PrismaticWeb.LLM.CostTracker`) that is an explicit stub always
    returning $0.
12. 40+ LLM telemetry events across 6+ top-level namespaces despite an explicit prior "unification" module
    that only covers 6 of them.
13. 4 near-duplicate hardcoded contradiction-detection prompts in one module (`ContradictionEngine`) with no
    dedicated tests.

---

## 8. Canonical ownership — decision required before Phase 1

Two structurally sound candidates emerged, and neither app owns the *whole* problem today:

- **`apps/prismatic`** owns: the only production-supervised durable execution queue (`Prismatic.Prompts.PromptQueue`/`PromptExecutor`), Cluster A1 (`RuntimeAdapter`, the governance-mandated LLM entry point with partial Credo enforcement), the richest (if unfinished) domain model (`Prompts.Core.Types`), the Meilisearch OSINT corpus, and the majority of real production LLM-prompt callers (OSINT enrichment, IR generation, trust/contradiction, DD analysis).
- **`apps/prismatic_web`** owns: the best-engineered rendering pipeline (`EexTransformer`/`VariableParser`/`Renderer`, currently unrouted), the current public REST API surface (`/v1/prompts` via the `llm_prompts` table), Cluster B (the most cross-app-depended-on provider stack), and all existing prompt-related LiveViews/routes.

Recommended disposition (for user review, **not yet acted on**): **`apps/prismatic` as the canonical owner**
of the domain model, execution engine, and provider dispatch (it already has the governance-enforced LLM
entry point and the only real supervised execution backbone), with `apps/prismatic_web` continuing to own
the **UI/API presentation layer only**, calling into `apps/prismatic`'s canonical API — mirroring the
existing (if incomplete) direction of dependency where `prismatic_web` LiveViews already call into
`prismatic`'s `Prompts.PromptQueue`. This avoids a new umbrella app (per mission §17/§4.2 anti-pattern
guidance) and avoids inverting the current dependency direction between the two apps that already own the
most load-bearing pieces.

This recommendation is **not self-executing** — per the mission's Phase 0 exit gate, no consolidation,
deprecation, or new schema work should begin until this ownership call, and the ~13 duplication points in
§7, have been reviewed.

---

## 9. Provider availability for later real-backend validation (Phase 9)

Per user attestation (2026-07-10), all four target backends are configured/reachable this session:
Anthropic, OpenAI, Ollama (local), LM Studio (local). Config references confirmed present (booleans only,
no secrets read) in `config/runtime.exs`, `config/config.exs`, `config/dev.exs`, `config/test.exs`.
