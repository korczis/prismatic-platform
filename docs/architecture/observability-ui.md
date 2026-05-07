# Observability UI Explorer

LiveView log workbench for the Prismatic Platform. Built into
`prismatic_web` under the existing admin scope.

## Routes

| Path | LiveView | Purpose |
|------|----------|---------|
| `/admin/observability/logs` | `PrismaticWeb.Admin.ObservabilityLogsLive` | Searchable list + live tail |
| `/admin/observability/logs/:id` | `PrismaticWeb.Admin.ObservabilityLogDetailLive` | Single event detail |

Both routes pipe through `:secure_authenticated_browser`.

## List view

Filters available on the list:

- text search (Postgres `ILIKE` on `message`)
- minimum level (`info` ≥ … ≥ `emergency`)
- subsystem (exact match)
- request_id (exact match)
- trace_id
- case_id
- fingerprint
- autoheal candidates only (checkbox)

Layout: dense operator-grade table — timestamp / level chip / subsystem /
message / correlation pill (req=… case=…) / fingerprint short id.
Autoheal-candidate rows are tinted amber. Clicking a row opens the
detail page. The "Live" toggle (top right) subscribes to the
`observability:events` PubSub topic and prepends new matching events
into a 500-event capped buffer.

## Detail view

Sections:

- **Canonical fields** — every primary column from `observability_events`
  rendered as a definition list.
- **Autoheal analysis** (only when present) — classification,
  recurrence, worsening trend, suggested actions, files of interest.
- **Metadata** — pretty-printed JSON.
- **Raw JSON** — full `LogEvent.to_map/1` output, copy-friendly.
- **Fingerprint cluster** — last 10 events sharing the same fingerprint.
- **Same request** — timeline of events sharing `request_id`.
- **Same trace** — timeline of events sharing `trace_id`.

## CSS

Pure Tailwind utilities — no inline styles (FLLM pillar). Theme is
operator-dark (gray-950 backdrop, gray-100 text, level-coded chips).

## Future enhancements

- Stacktrace expander with line-number anchor
- Permalink copy button
- Export-to-CSV for filtered set
- "Open file" deep links via the iTerm/VSCode hyperlink protocols
- Saved filters per user
