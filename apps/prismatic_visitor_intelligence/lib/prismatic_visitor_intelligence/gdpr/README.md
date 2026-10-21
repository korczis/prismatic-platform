# Gdpr

Source folder under the umbrella app's lib tree. Documents the modules grouped here.

_Path: `apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/gdpr`_

## Navigation

- **Parent**: [prismatic_visitor_intelligence/](../README.md)
- **Children**: (leaf directory) # RDME:NO_CHILDREN

## Modules

- `DataExportService` - Art. 15/20 access and portability export (JSON, CSV), with an
  optional `:from`/`:to` date range and a transaction `:timeout`.
- `DataDeletionService` - Art. 17 erasure, then the permanent suppression list.
- `SubjectSessions` - maps a subject identifier (fingerprint, or a canonical UUID
  `visitor_id`/`session_id`) to `visitor_sessions.session_id` by stored identifier
  only. It never recomputes `sha256("ip:ua")[0, 16]` from a row, because everyone
  behind one NAT with the same browser build shares that value.
- `SuppressionList`, `AuditLogger`, `TokenSecret` - suppression, audit trail and the
  signing secret for the self-service tokens.

## Where visitor personal data lives

| Store | Key | Export | Erasure |
|---|---|---|---|
| `visitor_sessions` (Postgres) | `session_id`; subject via `fingerprint`, `visitor_id` | yes | yes |
| `visitor_events` (Postgres) | `session_id` | yes | yes |
| `visitor_inferences` (Postgres) | `session_id` | yes | yes |
| `visitor_candidates` (Postgres) | `session_id` | no (open question: third-party identities) | yes |
| `Cache` `:visitor_sessions` | visitor identifier, session id, `"session:<id>"` | profile; `cached_sessions` for attributed sessions; a count of unattributed ones | yes, including entries whose cached ip and user agent hash to the fingerprint |
| `Cache` enrichment, company and rate-limit tables | visitor identifier | profile, enrichment inferences | yes |
| `ConsentManager` (ETS only) | fingerprint | yes | revoked |

The tables come from
`apps/prismatic/priv/repo/migrations/20251216195134_add_visitor_intelligence_tables.exs`.
The child tables have no `visitor_id` column, so both services go through
`SubjectSessions` first. No migration creates `visitor_features`, `candidate_scores`,
`visitor_enrichments` or `visitor_consents`, and neither service touches them.

`Pipeline.DatabaseStorage.store_batch/1` writes no rows on the current schema (its
`VisitorSession` schema selects `person_verified`, which no migration creates), and the
`fingerprint` it would store, `sha256("ip:ua:screen")[0, 16]`, is not the consent
fingerprint. Both need fixing in that writer before pipeline sessions can be exported.

CSV export prefixes a field that starts with `=`, `+`, `-`, `@`, a tab or a carriage
return with an apostrophe, so a spreadsheet reads it as text.

A database failure is returned as `{:error, {:database_error, %{operation: ..., ...}}}`.
It is never reported as empty data or as zero deleted rows.

---

[Up to prismatic_visitor_intelligence](../../../README.md)
