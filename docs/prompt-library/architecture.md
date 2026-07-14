# Prompt Library — Architecture

This document describes the canonical Prompt Library domain model as it stands
after Phase 1/2. It is deliberately scoped to what has **landed**; in-progress
tracks (execution engine, cache store, evaluation, provider adapters, CRUD facade)
are noted where the seams are but are not described as if complete.

For the full Phase 0 discovery — the 9 legacy prompt systems, the duplication
inventory, and the reasoning behind the ownership call — see
[`../architecture/prompt-library-current-state.md`](../architecture/prompt-library-current-state.md).
This doc summarizes rather than re-derives it.

## Ownership decision (from Phase 0)

The canonical Prompt Library is owned by **`apps/prismatic`**:

- **`apps/prismatic`** owns the **domain model, execution, and provider
  dispatch**. It already holds the only production-supervised durable execution
  queue, the governance-mandated LLM entry point (Cluster A1 `RuntimeAdapter`),
  the richest existing domain-model design, and the majority of real production
  LLM-prompt callers.
- **`apps/prismatic_web`** remains the **UI / API presentation layer only**,
  calling into `apps/prismatic`'s canonical API rather than owning domain logic.

This preserves the existing direction of dependency (`prismatic_web` LiveViews
already call into `prismatic`'s prompt queue) and avoids creating a new umbrella
app. See audit §8 for the full rationale.

## New tables (no legacy collision)

The subsystem introduces two **new, distinctly-named** tables:

| Table | Schema module | Purpose |
|-------|---------------|---------|
| `prompt_library_definitions` | `Prismatic.PromptLibrary.Definition` | Stable, human-addressable prompt identity + lifecycle. |
| `prompt_library_versions` | `Prismatic.PromptLibrary.Version` | Immutable executable content, one row per version. |

These names were chosen specifically to avoid collision with the **6 legacy
prompt tables** catalogued in the audit, which already conflict with each other:

- `prompts` — mapped by *two* incompatible Ecto schemas (`Prismatic.Prompts.Prompt`
  and `PrismaticWeb.Schemas.Prompt`) over one physical DB.
- `prompt_versions` — the `prismatic_web` prompt-hub versioning table.
- `prompt_runs`, `prompt_queue`, `prompt_queue_runs` — the durable execution queue.
- `prompt_collections` — prompt-hub grouping.
- `llm_prompts`, `llm_prompt_versions`, `llm_prompt_analytics`,
  `llm_prompt_tests`, `llm_prompt_usage` — the second, independent CRUD/API system
  (with a known duplicate-timestamp migration conflict on `llm_prompt_analytics`
  and a disabled `llm_prompt_usage` migration).

Because the canonical tables are net-new, Phase 1/2 adds no migration conflict to
the existing set; consolidation/deprecation of the legacy tables is deferred to a
later phase and is explicitly gated on the ownership review (audit §7–§8).

## Module map (landed)

All paths are under `apps/prismatic/lib/prismatic/prompt_library/`.

### `Definition` — `definition.ex`
The stable identity of a prompt: `slug`, `name`, `category`, `tags`, `visibility`
(`private`/`workspace`/`platform`), ownership (`owner_id`/`tenant_id`), and a
lifecycle `status`. The executable content is *not* here — a definition points at
its currently selected default via `default_version_id`. Enforces a lifecycle
state machine via `status_transition_changeset/2`: `draft → active`,
`active → deprecated`, `active → archived`, `deprecated → archived`; any other
transition (including self-transitions and backward moves) is rejected. Ecto
schema over `prompt_library_definitions`.

### `Version` — `version.ex`
The immutable executable content of a prompt at a point in time: the four message
templates (`system_template`, `developer_template`, `user_template` — required —
and `assistant_prefill_template`), the typed `variable_schema`, `defaults`,
`execution_defaults`, and an optional `output_contract`, plus descriptive metadata
(`examples`, `changelog`). Versions are immutable once published: a `draft`
transitions exactly once to `published` via `publish_changeset/2` (which computes
the deterministic `content_hash`), and published rows are never edited. `changeset/2`
shape-validates `variable_schema` (every entry must be a map with a `"type"` from
the closed set in `variable_types/0`). Ecto schema over `prompt_library_versions`.

### `Error` — `error.ex`
Typed error struct for every recoverable domain failure. `code` is drawn from a
**closed set** of atoms (`Error.codes/0`), so callers can pattern-match
exhaustively and tests can assert no stray codes leak. Fields: `code`, `message`
(human-readable, may be Czech for user-facing text), `details` (structured
context), `path` (data path the error refers to), `retryable?`, and `cause`
(underlying error). `Error.new/3` raises `ArgumentError` on an out-of-set code —
an out-of-set code is treated as a programmer error, not a runtime condition.

### `ContentHash` — `content_hash.ex`
Deterministic SHA-256 (lowercase hex) content hash over a version's **executable**
content only (`system_template`, `developer_template`, `user_template`,
`assistant_prefill_template`, `variable_schema`, `defaults`, `execution_defaults`,
`output_contract`). Descriptive metadata (`changelog`, `examples`) is excluded, so
editing a changelog does not change the hash. The input is recursively
canonicalized — every map at every depth is sorted by a canonical string form of
its key before JSON encoding — so two logically-identical versions built with
different map insertion order produce byte-identical JSON and an identical digest.
`compute/1` accepts either a `%Version{}` struct or a plain map; `canonicalize/1`
is public and reused by `RenderCacheKey`. Pure.

### `VariableValidator` — `variable_validator.ex`
Render-time variable **value** validation and coercion. Distinct from
`Version.changeset/2` (which shape-validates the schema definition): this takes an
already-shape-valid `variable_schema` and a `supplied` value map and validates/
coerces those values against the declared types and constraints, producing a
`resolved` map the renderer consumes. Supports 15 types (see
[`variables.md`](variables.md)). Collects all per-variable problems into one
`Error`. Also exposes `redact/2` (mask sensitive values) and `sensitive?/2`. Never
raises — every failure returns `{:error, %Error{}}`. Pure.

### `Renderer` — `renderer.ex`
Safe template renderer. Takes a `%Version{}` plus supplied variables, validates
them via `VariableValidator`, then renders each present template field into an
ordered list of `%{role:, content:}` messages in fixed role order
(`system → developer → user → assistant`; a role is omitted only when its template
is absent). Only `{{identifier}}` substitution is supported — **no EEx, no code
evaluation on untrusted input**. Enforces a 100_000-byte per-template size guard,
rejects unbalanced braces / non-identifier expressions / references to undeclared
variables as `:template_parse_error`. Never raises for a recoverable condition.
Pure.

### `OutputContract` — `output_contract.ex`
Validates raw LLM output text against a version's `output_contract`. Contract is
one of `nil` (anything goes), `%{"type" => "plain_text"}`,
`%{"type" => "json_object"}`, or
`%{"type" => "json_schema", "schema" => %{...}}` (validated with `ExJsonSchema`).
Returns `{:ok, validated}` (raw string for text contracts, decoded term for JSON
contracts) or `{:error, %Error{code: :output_contract_error}}`. Validate/reject
only — no repair pass (deliberately out of scope for Phase 2). Error messages are
short and fixed; a bounded (~200 char) output snippet lives in `details`, never in
`message`. Pure.

### `RenderCacheKey` — `render_cache_key.ex`
Deterministic render cache-key derivation (anticipates the Phase 5 cache without
building the cache itself). `compute/3` returns a SHA-256 hex digest over the
version's content hash, the resolved variables (canonicalized), and the
canonicalized `opts`. Sensitive variables are **not** literally redacted here
(that would collide two distinct secrets into one key); instead each sensitive
value is replaced with a fixed-salt keyed HMAC placeholder, so distinct secrets
yield distinct keys while the raw secret never enters the key material. Reuses
`ContentHash.canonicalize/1`. Pure.

## Data flow (landed + seams to in-progress work)

```
Definition (prompt_library_definitions)
    │  default_version_id
    ▼
Version (prompt_library_versions, immutable, content-hashed)
    │
    │  Renderer.render(version, supplied_variables)
    ▼
VariableValidator.validate(variable_schema, supplied)   ── {:error, %Error{}} on bad input
    │  {:ok, resolved}
    ▼
render each present template field ({{identifier}} only, size-guarded)
    │
    ▼
messages :: [%{role: :system|:developer|:user|:assistant, content: String.t()}]
    │
    ▼
[ execution engine ]  ◀── IN PROGRESS (separate track): call provider,
    │                       optionally consult cache keyed by
    │                       RenderCacheKey.compute(version, resolved, opts)
    ▼
raw model output (String.t())
    │
    ▼
OutputContract.validate(version.output_contract, raw_output)
    │
    ▼
{:ok, validated} | {:error, %Error{code: :output_contract_error}}
```

Everything from `Definition` down to the `messages` list, and the
`OutputContract.validate/2` step, is landed and pure. The bracketed **execution
engine** stage (provider call + cache store) is a separate in-progress track;
`RenderCacheKey` already produces the key material that stage will use, but the
cache store and the provider dispatch themselves are not in this window.
