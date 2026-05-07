# Logger & Observability — Architecture

> 🇨🇿 Tento dokument popisuje architekturu observability substrátu platformy
> Prismatic. Krátce: každý log → strukturovaný `LogEvent` → konzole + JSON
> + Postgres + PubSub + dev filesystem soubor + autoheal bridge. Tabulky
> a kódové bloky zůstávají v angličtině podle pilíře CZE pro technickou
> interoperabilitu.

## 1. Pipeline

```
                    Logger.info(...) / Logger.error(...)
                                │
                                ▼
              ┌──────────────────────────────────────────┐
              │  Logger handler tree                       │
              │  ────────────────                          │
              │  • :default (stdout/stderr) → Formatter    │
              │  • :prismatic_observability → Normalizer   │
              └──────────────┬─────────────┬─────────────┘
                             │             │
              format/4       │             │ EventNormalizer.normalize/4
                             ▼             ▼
                     ┌──────────────┐  ┌──────────────────┐
                     │  Formatter   │  │  Redactor        │
                     │  (pretty/JSON)│  │  Fingerprint     │
                     └──────┬───────┘  │  severity score  │
                            │          │  autoheal flag    │
                            ▼          └────────┬─────────┘
                     stdout / stderr            │
                                                ▼
                                       ┌────────────────┐
                                       │   LogEvent     │
                                       └───┬─────┬──────┘
                                           │     │
                              ┌────────────┘     └────────┐
                              │                            │
                              ▼                            ▼
                       ┌──────────────┐           ┌──────────────┐
                       │   Writer     │           │  FileSink    │
                       │  (Postgres + │           │ (dev tmp/logs│
                       │   PubSub)    │           │  multiplex)  │
                       └─┬────────────┘           └──────────────┘
                         │
        ┌────────────────┼────────────────────┐
        │                │                    │
        ▼                ▼                    ▼
   observability_   PubSub topic        AutohealBridge
   events table     "observability:     (queries Postgres)
                     events"
                                              │
                                              ▼
                                  Mix tasks   LiveView UI explorer
                                  /admin/observability/logs
```

## 2. Components

| Module | Role | File |
|--------|------|------|
| `Prismatic.Observability` | Top-level facade | `apps/prismatic/lib/prismatic/observability.ex` |
| `Prismatic.Observability.Defaults` | Canonical metadata key + redaction lists | `.../observability/defaults.ex` |
| `Prismatic.Observability.Formatter` | Logger formatter (pretty + JSON) | `.../observability/formatter.ex` |
| `Prismatic.Observability.Metadata` | Async-safe metadata propagation | `.../observability/metadata.ex` |
| `Prismatic.Observability.Context` | Plug/LiveView/case context attach helpers | `.../observability/context.ex` |
| `Prismatic.Observability.LogEvent` | Ecto schema + JSON map | `.../observability/log_event.ex` |
| `Prismatic.Observability.Redactor` | Secret-stripping for metadata | `.../observability/redactor.ex` |
| `Prismatic.Observability.Fingerprint` | Deterministic clustering hash | `.../observability/fingerprint.ex` |
| `Prismatic.Observability.EventNormalizer` | Logger event → LogEvent | `.../observability/event_normalizer.ex` |
| `Prismatic.Observability.Bootstrap` | Startup phase diagnostic helpers | `.../observability/bootstrap.ex` |
| `Prismatic.Observability.Writer` | Persistent sink (batched, backpressured) | `.../observability/writer.ex` |
| `Prismatic.Observability.FileSink` | Dev filesystem multiplex | `.../observability/file_sink.ex` |
| `Prismatic.Observability.LoggerHandler` | OTP `:logger` bridge | `.../observability/logger_handler.ex` |
| `Prismatic.Observability.Queries` | Read-side query API | `.../observability/queries.ex` |
| `Prismatic.Observability.AutohealBridge` | Autoheal candidate detection | `.../observability/autoheal_bridge.ex` |
| `Prismatic.Observability.FailureClassifier` | Classify event categories | `.../observability/failure_classifier.ex` |
| `Prismatic.Observability.RemediationHint` | Static playbook per category | `.../observability/remediation_hint.ex` |
| `Prismatic.Observability.Supervisor` | Supervises Writer + FileSink | `.../observability/supervisor.ex` |

## 3. Mode selection

The Formatter compiles two output modes — `:pretty` (dev/test) and
`:json` (prod) — and selects between them at format time:

```elixir
case Mix.env() do
  :prod -> :json
  _    -> :pretty
end
```

Override at runtime via `Application.put_env(:prismatic, :observability_format, :json | :pretty)`.

## 4. Persistence schema

Backed by `observability_events` table with indexes on:

- `timestamp` — for tail/range queries
- `level`, `subsystem`, `event_type` — for filters
- `request_id`, `trace_id`, `case_id` — for correlation
- `fingerprint` — for clustering / autoheal lookups
- `autoheal_candidate` (partial, `WHERE autoheal_candidate = TRUE`) — for the autoheal dashboard
- `severity_score` — for severity-ranged dashboards
- GIN on `tags` and `metadata` JSONB
- Best-effort GIN trigram on `message` for fast `ILIKE` searches

Migration: `apps/prismatic/priv/repo/migrations/20260507000000_create_observability_events.exs`.

Run with `mix ecto.migrate`.

## 5. PubSub topic

The Writer fans out every persisted event on PubSub topic
`observability:events` as `{:observability_event, %LogEvent{}}` —
the LiveView log explorer subscribes and prepends new events to the
live tail buffer.

## 6. FileSink (dev filesystem multiplex)

Write a human-readable text file per `mix phx.server` run under
`tmp/logs/<iso8601>-prismatic-dev.log`. Default behavior:

- **Enabled in `:dev`** — auto-on, no setup
- **Disabled in `:test`** — opt-in via config
- **Disabled in `:prod`** — opt-in via config

Rotation defaults: 25 MB per file, 20 files retained.

```elixir
config :prismatic, Prismatic.Observability.FileSink,
  enabled: true,
  dir: "tmp/logs",
  rotation: [max_bytes: 25_000_000, max_files: 20]
```

`tmp/` is gitignored. Inspect with `mix logs.files`, prune with
`mix logs.clean`, tail with `mix logs.tail --file --follow`.

## 7. Failure isolation

The pipeline is designed to never bring down the host application:

1. The LoggerHandler wraps the entire pipeline in `try/rescue + try/catch`.
2. The Writer absorbs Repo failures (logged via bare `:logger.error`
   to bypass our own handler tree, preventing recursive death spirals).
3. The FileSink switches to `:degraded` mode after a single write
   failure and warns once.
4. Bounded queues (Writer: 5 000 events default) drop on overflow
   rather than memory-grow.

## 8. Operator commands

| Command | Purpose |
|---------|---------|
| `mix logs.tail` | Tail recent events (Postgres or file). |
| `mix logs.tail --follow` | Live-poll loop. |
| `mix logs.tail --file --follow` | `tail -f` the FileSink file. |
| `mix logs.errors` | Shorthand for `--min-level warning`. |
| `mix logs.search "term"` | Postgres `ILIKE` over messages with filters. |
| `mix logs.autoheal` | List autoheal candidates with hints. |
| `mix logs.files` | Inspect FileSink files + active marker. |
| `mix logs.clean` | Remove archived FileSink files (keeps active). |

UI: navigate to `/admin/observability/logs`.

## 9. Audit trail

This system was designed in the audit `docs/architecture/logger-observability-audit.md`
(2026-05-07). The audit, implementation plan, and roadmap are all in
that document.
