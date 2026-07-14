# Prompt Library

> Canonical prompt definition, versioning, safe rendering, and output-contract
> validation for the Prismatic Platform. Owned by `apps/prismatic`.

## What this is

The **Prompt Library** is the canonical home for prompts on the platform: a
stable, human-addressable prompt identity (`Definition`) whose executable content
lives in immutable, content-hashed `Version` rows, plus the pure functions that
turn a version + supplied variables into an ordered list of role/content messages
ready to send to a provider, and that validate the raw model output against a
declared contract.

It exists as a **consolidation** effort, not a greenfield feature. The Phase 0
audit ([`../architecture/prompt-library-current-state.md`](../architecture/prompt-library-current-state.md))
found that the platform already contained roughly **9 independent, mutually
disconnected prompt subsystems**, 5+ independent LLM provider client stacks, 4
overlapping response caches, and 10+ inconsistent hardcoded pricing tables spread
across several umbrella apps. The Prompt Library is the new, distinctly-named
canonical layer those systems will migrate onto — built on *new* tables
(`prompt_library_definitions`, `prompt_library_versions`) that deliberately do
**not** collide with any of the legacy `prompts` / `llm_prompts` tables. See the
audit for the full duplication inventory and the ownership decision.

## Current status (Phase 1/2 — landed)

The following modules are real, committed, and safe to depend on today. All live
under `apps/prismatic/lib/prismatic/prompt_library/`:

| Module | File | Responsibility |
|--------|------|----------------|
| `Prismatic.PromptLibrary.Definition` | `definition.ex` | Stable prompt identity (slug/name/category/visibility/status) + lifecycle state machine. Ecto schema `prompt_library_definitions`. |
| `Prismatic.PromptLibrary.Version` | `version.ex` | Immutable executable content of a prompt at a point in time (templates, typed `variable_schema`, defaults, output contract). Ecto schema `prompt_library_versions`. |
| `Prismatic.PromptLibrary.Error` | `error.ex` | Typed, closed-set error struct for every recoverable domain failure. |
| `Prismatic.PromptLibrary.ContentHash` | `content_hash.ex` | Deterministic, order-independent SHA-256 content hash over a version's executable content. Pure. |
| `Prismatic.PromptLibrary.VariableValidator` | `variable_validator.ex` | Render-time variable **value** validation/coercion against a typed schema (15 types). Pure. |
| `Prismatic.PromptLibrary.Renderer` | `renderer.ex` | Safe `{{identifier}}`-only template rendering into an ordered role/content message list. Pure, no code execution. |
| `Prismatic.PromptLibrary.OutputContract` | `output_contract.ex` | Validates raw LLM output against `plain_text` / `json_object` / `json_schema` contracts. Pure. |
| `Prismatic.PromptLibrary.RenderCacheKey` | `render_cache_key.ex` | Deterministic render cache-key derivation (anticipates the Phase 5 cache; does not build it). Pure. |

Everything in this list is a **pure function or a schema module** — none of them
open a DB connection or make a network call. That is what makes them directly
benchmarkable (see `apps/prismatic/bench/prompt_library_benchmark.exs`).

## In progress (parallel tracks — NOT yet integrated)

Seven other tracks are being built in parallel in this mission. They are **not
yet wired together** and should not be assumed present when reading the modules
above:

- **Provider adapters** (`Prismatic.PromptLibrary.Providers.*`) — real provider
  dispatch (Anthropic/OpenAI/Ollama/LM Studio). In progress.
- **Cache layer** — render/response caching (`RenderCacheKey` above computes the
  key material now; the cache store itself is separate). In progress.
- **Execution engine** — the orchestration that takes a rendered message list,
  calls a provider, and validates the response. In progress.
- **Evaluation framework** — golden-dataset / assertion-based output evaluation
  (a genuine platform gap per the audit §4). In progress.
- **CRUD facade / context** — the public `Prismatic.PromptLibrary` context that
  ties definitions + versions + execution together. In progress.
- **CLI mix tasks** — operator-facing task surface. In progress.
- **Seed prompt content** — migrating real production prompts onto the canonical
  model. In progress.

Treat any function outside the "Current status" table as **not landed yet**. In
particular there is no `Prismatic.PromptLibrary.execute/3` in this window.

## How to use what's already here

You can render a prompt today with nothing more than a `%Version{}` struct built
in memory — no database required, because `Renderer.render/3` takes a struct:

```elixir
alias Prismatic.PromptLibrary.{Renderer, Version}

version = %Version{
  user_template: "Summarize {{topic}} for a {{audience}} audience.",
  variable_schema: %{
    "topic" => %{"type" => "string", "required" => true},
    "audience" => %{"type" => "string", "required" => false, "default" => "general"}
  }
}

Renderer.render(version, %{"topic" => "quantum computing"})
#=> {:ok, [%{role: :user, content: "Summarize quantum computing for a general audience."}]}
```

Validating raw model output against a contract is equally direct:

```elixir
alias Prismatic.PromptLibrary.OutputContract

OutputContract.validate(%{"type" => "json_object"}, ~s({"answer": 42}))
#=> {:ok, %{"answer" => 42}}
```

And you can compute a deterministic content hash of a version (order-independent):

```elixir
alias Prismatic.PromptLibrary.ContentHash

ContentHash.compute(version)
#=> "a1b2c3…"  (64-char lowercase SHA-256 hex)
```

## Related docs

- [`architecture.md`](architecture.md) — ownership decision, table design, module map, data flow.
- [`variables.md`](variables.md) — the typed variable system (15 types, schema shape, semantics).
- [`security.md`](security.md) — what safety properties are already enforced (and what is not yet).
- [`../architecture/prompt-library-current-state.md`](../architecture/prompt-library-current-state.md) — the full Phase 0 audit.

## Benchmarks

`apps/prismatic/bench/prompt_library_benchmark.exs` benchmarks the pure-function
hot paths (content hashing, variable validation, rendering, cache-key derivation,
output-contract validation). Run it with:

```bash
mix run --no-start apps/prismatic/bench/prompt_library_benchmark.exs
```

`--no-start` skips booting the umbrella (the benchmarked modules are pure and need
no Repo). HTML reports are written under `tmp/benchmarks/`.
