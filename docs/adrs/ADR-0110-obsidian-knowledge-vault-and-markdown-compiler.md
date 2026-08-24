# ADR-0110: Obsidian Knowledge Vault + Markdown Knowledge Compiler (Phase 1)

**Status:** Accepted
**Date:** 2026-08-23
**Authors:** Claude Code Agent (session-driven, `wt/claude/obsidian-vault/20260823-165349`)
**Reviewers:** Tomáš Korcak (korczis) — pending review
**Supersedes:** None
**Superseded by:** None

## Context

The repository holds 21,714 tracked Markdown files (excluding the `garden/`
submodule) with no unified cross-referenced knowledge layer — `docs/`,
`.aiad/`, and `apps/*/docs/` each have their own local structure, ADR
numbering is not globally consistent (see `_system/conflicts.md` in the
generated vault for live-detected drift examples), and there is no single
place a person or an LLM can open to understand the platform's
architecture, decisions, and research history without already knowing
where to look.

The mission asked for two things: (1) a curated Obsidian vault generated
from the Markdown corpus, and (2) a longer-term "knowledge synchronization
system" — a compiler-shaped pipeline (discover → extract → normalize →
resolve → graph → render → validate) that could eventually also index
Elixir source (`@moduledoc`, `@doc`, typespecs, behaviours) and cross-link
to ExDoc, not just Markdown.

### Prior art discovered during implementation: `Prismatic.Evidence.Reference.*`

`ADR-035` (`docs/adrs/ADR-0109-reference-topology-core.md` — filename/title
numbering mismatch pre-existing in the corpus, itself an instance of the
class of drift this vault's `_system/conflicts.md` now detects
automatically) already introduced a platform-wide, Postgres/Ecto-backed
typed reference graph: `Prismatic.Evidence.Reference.{Node, Edge, EdgeType,
Resolver}` under `apps/prismatic/lib/prismatic/evidence/reference/`. It has:

- canonical, alias-surviving node IDs (`Reference.Node.upsert/1`,
  idempotent by design),
- a registered edge-type taxonomy with declared inverses, cycle policy,
  and transitivity (`Reference.EdgeType`) — materially richer than a flat
  edge-type atom,
- an intended `mix refs.scan` / `mix refs.orphans` CLI surface.

Per its own ADR, this is explicitly scoped to "core: schema + resolver +
NLLB validator" — **no platform-wide populate step (scanner) exists yet**,
and it depends on the umbrella application booting (`Prismatic.Repo`,
migrations, Ecto).

This is not the same system as what this ADR introduces, but the naming
overlap (`Node`, `Edge`, canonical IDs, provenance-tracked relations) is
close enough that the relationship must be explicit rather than left for
a future reader to puzzle out or, worse, assume interchangeable.

## Decision

### 1. Build a separate, file-based, stateless knowledge compiler (`Knowledge.*`) rather than extending `Prismatic.Evidence.Reference.*`

Three reasons, in order of weight:

1. **Different operational shape.** `Prismatic.Evidence.Reference` is a
   live, database-backed, queryable graph meant to be populated
   incrementally and queried by running platform code. The Obsidian vault
   compiler needs to run standalone, without booting the umbrella
   application (`Ecto.Repo`, Phoenix endpoints, 90+ sibling apps) — a
   multi-second-to-minutes tax per invocation for a tool whose entire job
   is "read Markdown files, write Markdown files." `Knowledge.*` depends
   only on `Jason` and `YamlElixir`, both root-level deps, and runs via
   bare `elixir`/a narrowly-scoped `mix knowledge.sync` task that
   deliberately skips `Mix.Task.run("app.start", [])`.
2. **Different scope, same moment.** Extending `Reference.Node`/`Edge` to
   also model Markdown-document-level concerns (frontmatter, ADR
   bold-line metadata, wikilink rewriting, Obsidian-specific note
   placement) would either bloat a schema meant to stay minimal and
   platform-generic, or require a second, format-specific extraction
   layer sitting on top of it anyway — at which point the "extension" is
   really this same design, just wired through Ecto for no operational
   benefit at this scope.
3. **Respecting ADR-035's explicit scope boundary.** ADR-035 states its
   own "core" phase deliberately excludes a platform-wide populate step.
   Building a second scanner against it now would be scope creep on a
   decision this repository already made deliberately narrow.

### 2. Document the relationship explicitly (this ADR + `obsidian/README.md`) rather than let it stand unremarked

Both are recorded as "sibling systems, not duplicates, with a real future
integration point" — see Consequences below. `mix check.doctrines`'s CDUP
pillar concerns new definitions of *existing* components; `Knowledge.Node`
is not a redefinition of `Prismatic.Evidence.Reference.Node` (different
module, different persistence model, different invocation path), but the
naming similarity is exactly the kind of thing CDUP exists to make
someone write down, so it's written down here.

### 3. Curated-core scope, not all 21,714 files

See `Knowledge.Source` moduledoc for the exact glob rules. Rendering the
full corpus as individual Obsidian notes was rejected — mostly session
logs and per-module READMEs that would dominate Graph View without adding
navigable knowledge. Session/archive logs get one compact timeline index
note instead of ~2,662 individual ones.

### 4. Phase 1 ships the Markdown extractor only; Elixir/ExDoc extraction is designed, not built

`Knowledge.Extractor` is a `@behaviour` (`name/0`, `discover/2`,
`extract/3`) that `Knowledge.Graph.build/1` iterates over generically.
`Knowledge.Extractor.Markdown` is the only registered implementation.
AST-based Elixir extraction (`Code.fetch_docs/1`, module/behaviour/
typespec introspection — never regex-as-a-parser) and ExDoc cross-linking
are real, multi-week deliverables on their own and are explicitly out of
scope for this pass — see `obsidian/README.md`'s "Phase 2" section.

## Consequences

**Positive:**

- A real, generated, browsable Obsidian vault exists today, with
  provenance, MOCs, a machine-readable graph (`knowledge-graph.json`), and
  quality reports (duplicates, conflicts, orphans, broken links) generated
  directly from the live corpus.
- The compiler is incremental and idempotent (content-hash-driven
  manifest); a second `mix knowledge.sync` run with no source changes is a
  no-op.
- The `Knowledge.Extractor` behaviour means adding Elixir/ExDoc extraction
  later does not require touching `Knowledge.Graph`, `Knowledge.Resolver`,
  or any renderer — only a new extractor module plus a line in
  `Knowledge.Graph`'s `@extractors` list.

**Negative / accepted debt:**

- Two systems now use the words "Node" and "Edge" for related-but-distinct
  concepts (`Knowledge.Node` vs. `Prismatic.Evidence.Reference.Node`).
  Mitigated by this ADR and cross-referencing READMEs, not eliminated.
- The Obsidian vault's graph is Markdown-only; it has no visibility into
  code-level relationships (`implements`, `behaviour_of`, module
  dependencies) until Phase 2's Elixir extractor exists.
- If `Prismatic.Evidence.Reference` is later populated platform-wide (its
  own ADR-035's deferred future phase), there will be two graphs with
  partial overlap (both would know about ADRs, both might know about
  documents) until a deliberate integration decision is made — see Future
  work.

## Future work (explicitly not decided here)

- Whether `Knowledge.Graph`'s JSON output (`knowledge-graph.json`) should
  eventually be *imported into* `Prismatic.Evidence.Reference` via a
  `mix refs.import.knowledge-graph`-shaped task, once the latter has a
  real populate step — making the Obsidian vault a documentation-focused
  *view* over the same canonical graph rather than a fully separate one.
- Whether `mix knowledge.sync --check` becomes a blocking or advisory CI
  gate (this repo already runs 9 blocking + 17 CI-enforced doctrine
  pillars — adding a 10th blocking gate is a decision for a human, not a
  default this ADR makes).
- Elixir AST extractor design (module discovery via `Code.fetch_docs/1` vs.
  compile-time tracer, behaviour/protocol implementation detection,
  supervision-tree relationship extraction).
