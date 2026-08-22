# prismatic_conversations — AI Conversation Intelligence Archive

## Summary

`prismatic_conversations` is a provider-agnostic, local-first archive of AI
conversations (ChatGPT, Claude, Gemini, Codex, and generic JSON/JSONL
exports) as an immutable, citable knowledge corpus. The message archive is
evidence, not memory: derived summaries, embeddings, and extracted facts
are separate, versioned, rebuildable layers on top — never confused with
the original transcript.

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [Research (Phase 0)](../../docs/conversations/RESEARCH.md) | Repository grounding: reusable abstractions, storage/provider model |
| [Prismatic DD](../prismatic_dd/README.md) | Precedent for the Client/Loader/content-hash-diff import pattern |
| [Prismatic OSINT Core](../prismatic_osint_core/README.md) | Precedent for the `use` + `register_*` + `@after_compile` self-registration pattern |

## Status

**Phase 1 (canonical domain) only.** No provider parser exists yet.

Implemented and tested:

- Canonical schemas: `Source`, `ImportRun`, `RawBlob` (content-addressed),
  `Conversation`, `Message` (DAG via `parent_id`/`branch_path`, not a flat
  array), `ContentBlock` (typed, forward-compatible — unrecognized content
  is preserved as `"unknown"` rather than dropped), `Attachment`
  (deduplicated by content hash)
- `Providers.Provider` — self-registration behaviour (`use` +
  `register_provider/1` + `@after_compile` into an ETS-backed
  `Providers.Registry` GenServer)
- `Provenance` — reconstructs the full chain (provider → source → import
  run → raw blob → canonical record) on demand and renders citable
  `prismatic://<type>/<uuid>` URIs
- `Ingest.Fingerprint` — deterministic raw/canonical/content hashing,
  key-order independence verified by property tests

Not implemented: any provider parser (ChatGPT/Claude/Gemini/Codex), the
import pipeline orchestration (`Ingest.Pipeline`/`Deduplicator`/
`Normalizer`/`Validator`), search/retrieval, API, MCP tools, UI.

See [`docs/conversations/RESEARCH.md`](../../docs/conversations/RESEARCH.md)
for the Phase 0 grounding this design is built on.

## Design principles

- **Provider neutrality**: the canonical domain never branches on
  `provider == :chatgpt`-style logic outside `providers/<provider_id>/`.
- **Evidence-first**: raw imports are immutable, content-addressed, and
  hashed. A canonical record is never mistaken for its own source.
- **Missing ≠ deleted**: a conversation absent from a new snapshot gets
  `state: "not_observed"`, never a silent `"deleted_confirmed"`, unless the
  provider genuinely signals deletion.

## Repository

Depends on `Prismatic.Repo` (the platform's shared PostgreSQL connection),
via `PrismaticConversations.Repo.repo/0` — same delegation pattern as
`PrismaticDd.Repo`.
