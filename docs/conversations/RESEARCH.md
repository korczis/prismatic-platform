# RESEARCH.md — AI Conversation Intelligence Archive

Phase 0 research for a provider-agnostic, local-first, evidence-preserving archive of
human-AI conversations (ChatGPT, Claude, Gemini, Codex, generic JSON/JSONL) as a
citable knowledge corpus inside Prismatic. This document grounds the design in the
**actual** repository state as of 2026-08-20 — not aspiration, not the marketing copy
in README.md/CLAUDE.md.

Worktree: `wt/claude/conversation-archive/20260820-204635` (per WOS doctrine — no
non-trivial work in the shared root working copy).

---

## 1. Storage abstractions

`apps/prismatic_storage_core` defines a **trait/behaviour composition system**, not a
single storage interface. Adapters `use PrismaticStorageCore.Adapter, traits: [...]`
and mix in whichever capabilities they support:

- `PrismaticStorageCore.Traits.Storable` — `get/3`, `put/4`, `delete/3`, batch variants,
  `exists?/3`, `list_keys/2`, `clear/2`. (`apps/prismatic_storage_core/lib/prismatic_storage_core/traits/storable.ex`)
- `Traits.Identifiable`, `Traits.Queryable`, `Traits.Streamable`, `Traits.Transactional`,
  `Traits.Observable`, `Traits.Exportable`, `Traits.CanonicalStorable`
  (`traits/*.ex`)

`PrismaticStorageCore.Canonical` (`lib/prismatic_storage_core/canonical.ex`) already
defines a **generic canonical entity schema** used across OSINT/crawler data:
`base_canonical` with `canonical_id`, `canonical_type`, `version_info`,
`sources :: [source_attribution]` (source_type, source_id, confidence/reliability
scores, collection_method, timestamp), `semantic_tags`, `relationships`,
`storage_hints`, `quality_metrics`. `generate_canonical_id/2` hashes a primary key into
`"canonical:<type>:<sha256-prefix>"`.

Concrete adapters (`prismatic_storage_ecto`, `prismatic_storage_ets`,
`prismatic_storage_meilisearch`, `prismatic_storage_kuzudb`, `prismatic_storage_duckdb`,
`prismatic_storage_redis`) each `use PrismaticStorageCore.Adapter, traits: [...]` and
wrap a specific backend behind the same trait contract.

**Implication**: Do not invent a new storage abstraction. A `RawStore`/`ArchiveStore`
for conversations should be `PrismaticStorageCore.Adapter` instances (likely backed by
Ecto for canonical records, filesystem/blob for raw evidence, Meilisearch for full text).
The `Canonical.source_attribution` shape already matches most of what the mission calls
`ProvenanceRef` — extend it rather than re-deriving it, but conversations need a graph
(DAG) shape `Canonical` does not model (see §7 conflict).

## 2. Blackboard / memory / knowledge components

- `apps/prismatic_blackboard` (`lib/prismatic_blackboard.ex`) is a **biological memory
  architecture** (hot/warm/cold/pattern/stat ETS tiers) for agent coordination "frames"
  (`%{id, type, content, metadata}`), with a Mongo/Elasticsearch-inspired query DSL
  (`PrismaticBlackboard.Query.Builder`). This is agent working-memory, not a
  conversation transcript store. No conversation/session concept inside it.
- `apps/prismatic_claude/lib/prismatic_claude/session_context/` is the most relevant
  adjacent system (see §14 — critical prior art). It manages **this repo's own**
  `.claude/session-context/*.md` files (the SCTX doctrine artifacts), not external AI
  provider exports.
- `apps/prismatic_intelligence`, `prismatic_intelligence_fusion`, `prismatic_nexus`,
  `prismatic_meta_registry` were not found to contain any conversation/session/transcript
  domain concept (see grep results, §14).

**Implication**: No existing component owns "AI conversation as knowledge corpus."
This genuinely is new domain territory — safe to build a dedicated app, but must
integrate with (not duplicate) `PrismaticClaude.SessionContext`'s IR/PVM/replay
machinery conceptually, and must not collide with the blackboard's memory-frame concept.

## 3. Existing ingestion / provider patterns

**OSINT self-registration** (`apps/prismatic_osint_core/lib/prismatic_osint_core/tool.ex`)
is the canonical adapter pattern in this repo:

```elixir
defmodule PrismaticOsintSources.Adapters.Czech.Ares do
  use PrismaticOsintCore.Tool
  register_tool(%{slug: "czech-ares", name: "...", category: :czech, api_style: :search, ...})
  def search(query, opts), do: ...
end
```

`register_tool/1` stashes config as a module attribute, sets `@after_compile
PrismaticOsintCore.Tool`, and `__after_compile__/2` reads the BEAM chunk attributes and
calls `PrismaticOsintCore.ToolRegistry.register_tool(module, config)` — pure
compile-time self-registration into an ETS-backed registry, no explicit registration
list anywhere. Execution dispatch (`default_execute/4`) wraps every call in
`:telemetry.span([:prismatic_osint, :tool, :execute], metadata, fn -> ... end)` at the
single dispatch point, so all 128+ adapters get telemetry for free (satisfies the OTEL
pillar without per-adapter instrumentation).

**DD two-phase Client/Loader pipeline** (confirmed real, not just README marketing):

- `apps/prismatic_dd/lib/prismatic_dd/client.ex` — `fetch_group/2` resolves sources
  from `SourceRegistry`, calls `source.fetch(opts)`, stores raw payloads.
- `apps/prismatic_dd/lib/prismatic_dd/schemas/fetch_record.ex` — Ecto schema
  `dd_fetch_records`: `source_group, source_adapter, source_id, raw_data (map),
  content_hash, fetch_version, fetched_at, status ("pending"|"loaded"|"failed"|"skipped")`.
  `compute_hash/1` = `Jason.encode! |> sha256 |> hex`. Unique constraint on
  `[source_group, source_id, fetch_version]`.
- `apps/prismatic_dd/lib/prismatic_dd/loader.ex` — reads pending fetch records,
  computes `EntityRecord.compute_content_hash/1`, compares against existing entity's
  hash; if equal, marks `skipped` (no-op); otherwise normalizes into canonical
  entities/relationships. This is diff detection exactly as the mission's §12
  incremental-import requirement describes it, already implemented and battle-tested.
- `apps/prismatic_dd/lib/prismatic_dd/schemas/load_run.ex` — `LoadRun` tracks
  `phase, status, fetch_version, stats` per run — direct precedent for `ImportRun`.

**Implication**: The Conversation Archive's `ImportRun`/`fingerprint`/dedup design should
mirror `FetchRecord` + `LoadRun` almost directly (rename fields, same shape: raw
payload + content_hash + status lifecycle + per-run stats). The provider self-registration
macro should mirror `PrismaticOsintCore.Tool`'s `use` + `register_*` + `@after_compile`
pattern, adapted for `provider_id/capabilities/detect/normalize` instead of
`slug/api_style/search`.

## 4. Meilisearch integration

`apps/prismatic_storage_meilisearch/lib/prismatic_storage_meilisearch.ex`:
`use PrismaticStorageCore.Adapter, traits: [Storable, Identifiable, Queryable,
Streamable]`. Config: `host, api_key (from MEILISEARCH_MASTER_KEY env), index_name,
timeout, max_results, primary_key, searchable_attributes, filterable_attributes,
sortable_attributes, ranking_rules`. An adapter instance == one Meilisearch index; the
struct carries `adapter_id, client, config, metrics`. `.env.example` /
`.envrc` confirm `MEILISEARCH_URL` / `MEILISEARCH_API_KEY` as the standard env vars
(also listed in README's env table).

**Implication**: A conversations full-text index is just another
`PrismaticStorageMeilisearch.new(index_name: "prismatic_conversations", ...)` instance —
no new integration code needed, only index schema (searchable/filterable attributes
per §19 of the mission: provider, provider_variant, date, role, model, project, etc).

## 5. KuzuDB integration

`apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/` has `graph.ex`,
`graph_algorithms.ex`, `query_optimizer.ex`, `osint_graph.ex`, `connection_pool.ex`,
plus a Czech-registry seed system (`seeds/czech_seed_*.ex`). It's a real, working graph
backend already used for OSINT entity relationships (`osint_graph.ex`). Separately,
`prismatic_claude/lib/prismatic_claude/session_context/kuzudb_adapter.ex` already
stores **session-context** data as a graph (nodes/edges via
`session_context/ir_generator/{node_types,edge_types,graph_builder}.ex`).

**Implication**: The conversation-as-DAG requirement (mission §7) has a *very* close
precedent in `session_context`'s own IR graph builder — worth reading that module in
Phase 1 before designing `Conversation.linearize/2`, since it already solves
"tree/graph domain object with a linear view" for a structurally similar problem
(session frames with branches/checkpoints, per `stack_conversation.ex`, §14).

## 6. MCP API

`apps/prismatic_mcp/lib/prismatic/mcp/tool_spec.ex` — every MCP tool, any transport, is
one `%Prismatic.MCP.ToolSpec{}`: `name` (dot-namespaced, e.g. `"platform.describe"`),
`summary`, `category`, `read_only?`, `dangerous?`, `timeout_ms`, `auth_scope` (e.g.
`"mcp:read"`), `audit_class` (`:silent|:log|:persist`), `input_schema`/`output_schema`
(JSON Schema maps), `handler :: {module, function} | fun/2`, `tags`.
`ToolSpec.new/4` infers `category`/`taxonomy_category` from the name prefix. Registered
tools are collected via `Prismatic.MCP.ToolRegistry` / `Prismatic.MCP.Discovery`
(`tool_registry.ex`, `discovery.ex`, `aiad_discovery.ex`). There's also
`search_tools.ex` and `observe_tools.ex` as examples of read-only tool families, and a
separate `Prismatic.MCP.Blackboard` (`lib/prismatic/mcp/blackboard.ex`) bridging MCP to
the blackboard app.

**Implication**: `conversation_search`, `conversation_get`, `conversation_context`,
`conversation_provenance` (mission §26) should each be a `%ToolSpec{}` with
`read_only?: true, category: :conversations, audit_class: :log`, named
`"conversations.search"`, `"conversations.get"`, etc. (dot-namespace, plural domain
prefix matches `platform.*`/`runtime.*` convention).

## 7. REST / OpenAPI conventions

`apps/prismatic_api` exists with an OpenAPI spec builder
(`apps/prismatic_api/lib/prismatic_api/spec/tag_builder.ex` confirmed present).
Router/controller/schema conventions were not read in full depth this pass — defer
concrete route-module reading to Phase 4 (API/MCP exposure) rather than guessing the
shape now; do not invent `GET /v1/conversations` route registration mechanics without
reading `apps/prismatic_api/lib/prismatic_api_web/router.ex` and one real controller +
OpenAPI schema module first.

## 8. LiveView UI conventions

`apps/prismatic_web` hosts all hub dashboards (`/hub/dd`, `/hub/osint`, `/hub/academy`,
etc per README). Not read in depth this pass (UI is Phase 8 per the mission's own
phasing — explicitly after a stable canonical model). Defer.

## 9. Telemetry conventions

Confirmed convention across the codebase: `[:app_name_without_prismatic_prefix_dupe,
:domain, :event]`, e.g. `[:prismatic_academy, :case, :completed]`,
`[:prismatic_academy, :session, :created]`, `[:prismatic_agents, :adapter,
:metadata_not_found]`, `[:prismatic_osint, :tool, :execute]` (via `:telemetry.span/3`
at the OSINT dispatch point). Pattern is `[:prismatic_<domain>, :<subject>, :<event>]`,
present/past-tense event names (`:created`, `:completed`, `:execute` as a span name).

**Implication**: New events should be `[:prismatic_conversations, :import, :start]`,
`[:prismatic_conversations, :import, :stop]`, `[:prismatic_conversations, :parse,
:error]`, etc., matching mission §31's list — use `:telemetry.span/3` at the pipeline
dispatch point exactly like `PrismaticOsintCore.Tool.default_execute/4` does, rather
than manually emitting start/stop pairs everywhere.

## 10. Config conventions

Standard Elixir `config/*.exs` + `System.get_env/2` for secrets/hosts (see
Meilisearch's `api_key: System.get_env("MEILISEARCH_MASTER_KEY")`). DuckDB uses a
**relative repo path** for its database file: `database_path: "priv/data/analytics.duckdb"`
(`apps/prismatic_storage_duckdb/lib/prismatic_storage_duckdb.ex:22`).

**No `PRISMATIC_DATA_DIR` or equivalent XDG-style external data-root convention exists
anywhere in the repo** — grepped `.env.example`, `.envrc`, and all `config/*.exs` /
`apps/*/lib` for `DATA_DIR`, `_STORAGE_PATH`, `_ROOT_DIR`, `priv/data`, `var/data`,
`.local/share`, `xdg_data`, `storage_root`: zero hits for an established pattern. The
closest precedent is DuckDB's repo-relative `priv/data/*.duckdb`.

**Implication**: This is a real gap the mission must fill, not follow — inventing
`${PRISMATIC_DATA_DIR}` (mission §5/§0.5) is new precedent, not a violation of
existing convention. Given the privacy requirements (§0.1/§15 — raw personal transcripts
must never be committed), the archive's raw/blob/index roots should live **outside**
`priv/data` (which is inside the git tree) — under a new env var
(`PRISMATIC_CONVERSATIONS_DATA_DIR`, defaulting to something like
`~/.local/share/prismatic/conversations` or a sibling directory outside the repo root)
with `.gitignore` coverage as defense-in-depth even though it's outside the tree.

## 11. Test architecture

`apps/prismatic_storage_core/mix.exs` sets `test_coverage: [minimum_coverage: 100,
fail_on_minimum: true]` — full-coverage doctrine (NMND/TACH pillars) is enforced at
the `mix.exs` level per app, not just a convention. `elixirc_paths(:test)` adds
`"test/support"` for shared test helpers — standard umbrella-wide pattern. ExUnit +
ExCoveralls confirmed; `ExUnitProperties`/`StreamData` and `Wallaby` are declared in
README as platform-wide test infra (not independently re-verified this pass — trust
README here since it's operational tooling, not an architecture claim).

**Implication**: A new `apps/prismatic_conversations/mix.exs` should follow the same
`test_coverage: [tool: ExCoveralls, minimum_coverage: 100, fail_on_minimum: true]`
block from day one — TACH pillar will block commits otherwise.

## 12. Relevant ADRs

Three ADR directories exist: `docs/adr/`, `docs/adrs/`, `docs/architecture/adr/`
(fragmentation noted, not resolved — follow whichever the newest numbered ADRs use).
Relevant titles found:

- **ADR-0025 — OSINT Provider Architecture for Czech Registry Integration**: describes
  a `Sig.OSINT.Provider` behaviour (`provider_info/0`, `search/2`, ...). This predates
  and was **superseded** by the live `PrismaticOsintCore.Tool` self-registration system
  (§3 above) — the `Sig.*` namespace doesn't exist in current `apps/`. Historical
  context only; do not copy its behaviour shape, copy the live `Tool` pattern instead.
- **adr-0052 — Advanced Search System Architecture** and **adr-0053 — Meilisearch
  Vector Search Integration**: not read in full this pass; read before designing §20
  semantic retrieval — likely already defines chunking/embedding conventions to reuse.
- **ADR-028 — Meilisearch Vector/Memory Integration**: same — read before Phase 6.
- **ADR-015 — AIAD Knowledge Transfer System**: likely relevant to how derived
  knowledge (§22 of the mission) should surface into the AIAD agent ecosystem; not read
  in full this pass.

**Implication**: Phase 3 (retrieval) and Phase 6 (semantic) work must not start without
reading adr-0052/0053/ADR-028 in full — there is very likely an existing chunking/vector
convention that should be reused rather than reinvented, directly contradicting mission
§32's "no new vector database unless architecture genuinely requires it."

## 13. Docs conventions

Not exhaustively sampled this pass (time-boxed). The mission's prescribed
`docs/conversations/{README,ARCHITECTURE,DATA_MODEL,PROVIDERS,INGESTION,STORAGE,
RETRIEVAL,PRIVACY,OPERATIONS,ROADMAP}.md` split is reasonable and not contradicted by
anything found; adopt it as proposed, adjust only if a Phase 1 pass over
`docs/applications/` or `docs/guides/` reveals a conflicting established convention.

## 14. Existing "conversation" traces — prior art check (critical)

Exhaustive grep across `apps/`, `docs/`, `.aiad/` for `conversation_archive`,
`ConversationArchive`, `chatgpt_export`, `claude_code_local`, `gemini_takeout`, any
`Prismatic.Conversations`/`PrismaticConversations` namespace, and any
`apps/prismatic_conversations*` directory: **zero hits**. No prior/abandoned
implementation of this exact mission exists.

However, **`apps/prismatic_claude/lib/prismatic_claude/session_context/`** is
substantial adjacent prior art that must inform (not be duplicated by) this design:

- `session_context/storage.ex` — CRUD for **this repo's own**
  `.claude/session-context/*.md` files through **4 compression levels**: Level 1 full
  markdown, Level 2 compressed summaries (`compressed/*.json`), Level 3 IR JSON
  (`ir/*.json`), Level 4 PVM bytecode (`pvm/*`). Backed by
  `PrismaticIrPvm.Schemas.SessionMetadata` (Ecto, in `apps/prismatic_ir_pvm`).
- `session_context/replay_engine.ex`, `query_engine.ex`, `nl_query.ex`,
  `pattern_detector.ex`, `trend_analyzer.ex`, `analytics_engine.ex`,
  `kuzudb_adapter.ex`, `ir_generator/{node_types,edge_types,graph_builder}.ex` —
  full pipeline: markdown → compressed → IR graph → PVM, with replay and NL query
  already built.
- `prismatic_claude/stack_conversation.ex` — a **separate**, in-session (not
  persisted-provider-export) stack-of-frames model for the live Claude Code
  conversation itself (`/stack`, `/pop N`, `/fork N`, `/checkpoint` commands), ETS +
  disk-backed. This is about *this session's own* immediate working state, not an
  archival corpus.
- Grepped explicitly for ChatGPT/OpenAI-API/export-ZIP/`conversations.json` parsing
  logic anywhere in `prismatic_claude`: **zero hits** (one false-positive match in
  `societies/audit.ex`, an unrelated business term). Confirms scope boundary: this
  system ingests **Prismatic's own session-context authoring artifacts**, never
  external AI provider conversation exports.

**Implication**: This is the single most important research finding. The new
`Prismatic.Conversations` domain is genuinely novel territory (no duplicate risk for
its core mission — provider-agnostic external conversation ingestion), but:
1. Its raw→canonical→derived layering, and especially the "raw is never touched,
   derived is versioned/rebuildable" principle, should mirror
   `SessionContext.Storage`'s compression-level model conceptually.
2. Long-term, `PrismaticClaude.SessionContext` (internal session-context markdown) and
   the new Conversation Archive (external provider exports, *and eventually Claude Code
   session transcripts themselves* — mission's `claude_code_local` provider) will
   converge on overlapping subject matter (Claude Code sessions). Flag this explicitly
   in `docs/conversations/ARCHITECTURE.md` as a known future integration point, but do
   **not** attempt to merge or refactor `SessionContext` as part of this mission —
   out of scope, high blast radius, violates "one wedge first."
3. `stack_conversation.ex`'s branch/fork/checkpoint frame model is useful prior art for
   §7's DAG requirement but solves a different problem (live session state, not
   imported archive) — read it in Phase 1 for ideas, do not reuse its module directly.

## 15. CLI / Mix task conventions

Example read in full: `apps/prismatic_claude/lib/mix/tasks/prismatic.claude.import.ex`
— `Mix.Tasks.Prismatic.Claude.Import`, `use Mix.Task`, `@shortdoc`, `@impl true def
run([path]) do Mix.Task.run("app.start"); ... end`, error path via
`Mix.shell().error/1` + `System.halt(1)`, a fallback `run(_)` clause for usage help.
Other examples: `prismatic.decision_pipeline.audit`, `prismatic.i18n.audit`,
`prismatic.osint.czech.business`, `prismatic.tokens.issue` — task modules live at
`apps/<owning_app>/lib/mix/tasks/prismatic.<domain>.<verb>.ex`, one file per task,
dot-separated CLI name mirrors the file name.

**Implication**: `mix prismatic.conversations.import`,
`mix prismatic.conversations.stats`, `mix prismatic.conversations.search` should live
at `apps/prismatic_conversations/lib/mix/tasks/prismatic.conversations.<verb>.ex`,
following the `Prismatic.Claude.Import` task's shape exactly (`app.start` first, then
delegate to a context module, `Mix.shell().error` + `System.halt(1)` on failure).

## 16. `.env` / data directory conventions

`.env.example` and `.envrc` define `MEILISEARCH_URL`, `MEILISEARCH_API_KEY`,
`DATABASE_URL`, `SECRET_KEY_BASE`, `PHX_HOST`, etc. (README env table, confirmed
present in `.env.example`). No existing per-domain "local data root" variable pattern
was found (see §10 — this is the same gap, restated for completeness per the mission's
own 16-point checklist). New variable name to introduce:
`PRISMATIC_CONVERSATIONS_DATA_DIR` (mission's own suggested shape in §5), with a safe
default outside the git tree.

---

## Summary: what to reuse vs. what to build new

| Concern | Reuse | Build new |
|---|---|---|
| Storage trait contract | `PrismaticStorageCore.Adapter` + `Traits.*` | Conversation-specific schema records (Ecto) |
| Canonical entity envelope | `PrismaticStorageCore.Canonical` shape (source_attribution ≈ provenance) | Graph/DAG conversation model (Canonical has no graph concept) |
| Provider self-registration | `PrismaticOsintCore.Tool` `use` + `register_*` + `@after_compile` pattern | New `Prismatic.Conversations.Provider` behaviour, conversation-shaped |
| Import run / diff detection | `PrismaticDd.Client`/`Loader`/`FetchRecord`/`LoadRun` (content_hash + status lifecycle) | Conversation-specific `ImportRun`/fingerprint fields |
| Full-text search | `PrismaticStorageMeilisearch` adapter (new index) | Index schema, filters |
| Graph storage | `prismatic_storage_kuzudb` backend | Conversation graph schema |
| MCP tools | `Prismatic.MCP.ToolSpec` contract | `conversations.*` tool specs |
| Telemetry | `[:prismatic_<domain>, :<subject>, :<event>]` + `:telemetry.span/3` | `[:prismatic_conversations, ...]` events |
| Mix tasks | `Mix.Tasks.Prismatic.*` shape | `prismatic.conversations.*` tasks |
| Local data root | (no precedent — DuckDB's `priv/data/*` is in-tree, wrong for personal data) | `PRISMATIC_CONVERSATIONS_DATA_DIR`, out-of-tree |
| Session/graph pipeline ideas | `PrismaticClaude.SessionContext` (compression levels, IR graph, replay) — read for design inspiration only | Do not merge or depend on it directly |

## Open questions before Phase 1 implementation

1. Which of `docs/adr/`, `docs/adrs/`, `docs/architecture/adr/` is canonical for a new
   ADR ("Provider-Agnostic Conversation Intelligence Archive")? Not resolved this pass.
2. adr-0052, adr-0053, ADR-028 (Meilisearch vector/search) must be read in full before
   any semantic-retrieval (Phase 6) design decision — not yet done.
3. `apps/prismatic_api` router/controller/OpenAPI schema conventions must be read in
   full before Phase 4 route design — not yet done (only confirmed the app + a
   tag_builder module exist).
4. Confirm with the platform owner whether `apps/prismatic_conversations` is the
   correct umbrella app name/boundary before scaffolding `mix.exs` (matches
   `Prismatic.Conversations` namespace convention used elsewhere: `prismatic_dd` →
   `PrismaticDd`, `prismatic_academy` → `PrismaticAcademy`).

This document reflects Phase 0 only. No production code has been written yet.
