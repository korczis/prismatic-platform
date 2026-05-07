# Logger Metadata Schema

> 🇨🇿 Kanonický seznam metadata klíčů, které prochází `Logger`em a
> systémem observability. Cíl: jednotná korelace napříč HTTP / LiveView /
> Ecto / Task / PubSub.

## Canonical keys

| Key | Type | Source | Notes |
|-----|------|--------|-------|
| `request_id` | binary | `Plug.RequestId` | Per-HTTP-request unique id. Survive into LV via on_mount + into tasks via `Metadata.task_async/1`. |
| `trace_id` | binary | OTel-compatible 16-byte hex | Distributed tracing root. |
| `span_id` | binary | OTel-compatible 8-byte hex | Within-trace span id. |
| `correlation_id` | binary | legacy alias for `trace_id` | Kept for backward compatibility. |
| `user_id` | integer/binary | Auth hook | Who initiated the work. |
| `session_id` | binary | Phoenix session | Multi-request correlation. |
| `case_id` | binary | DD case context | Set in the case pipeline entry. |
| `entity_id` | binary | DD entity context | Set when work is scoped to one entity. |
| `tool` | binary/atom | OSINT/MCP | Specific tool/adapter id. |
| `app` | atom | Umbrella app | E.g. `:prismatic_dd`. |
| `subsystem` | atom | Logical layer | E.g. `:storage`, `:llm`, `:osint`. |
| `domain` | atom | Optional sub-classification | E.g. `:czech_courts`. |
| `module`, `function`, `line` | mfa | Logger built-in | Set automatically. |
| `pid`, `node`, `hostname` | term | Process identity | Set by formatter. |
| `registered_name`, `initial_call`, `crash_reason` | term | OTP supervisor | Crash reports. |
| `view` / `live_view` | atom/binary | LiveView module | Set by `Context.attach_liveview_context/2`. |
| `transport` | atom | HTTP / websocket / longpoll | Set in LV mount. |
| `route` / `method` | binary | Plug.Conn | Set by `Context.attach_request_context/2`. |
| `status` | integer | Plug response | Set by request stop telemetry. |
| `duration_ms` | integer | Telemetry stop | Set by handler. |

## Redacted keys

The following keys are **always replaced with `"[REDACTED]"`** before
they reach any sink (console / JSON / Postgres / FileSink):

```
:password, :passwd, :secret, :api_key, :apikey,
:authorization, :auth_token, :access_token, :refresh_token,
:session_token, :cookie, :anthropic_api_key, :openai_api_key,
:stripe_secret, :credit_card, :ssn
```

Plus any key whose name matches the regex
`(password|secret|token|api[-_]?key|auth(?:orization)?|credit[-_]?card|ssn)`
(case-insensitive). Plus any value that matches the bearer-token shape
heuristic (≥32 chars of base64-ish content).

Source of truth: `Prismatic.Observability.Defaults.redacted_keys/0`.

## Propagation rules

| Boundary | Rule |
|----------|------|
| HTTP request entry | `Context.attach_request_context(conn, %{request_id: ...})` |
| LiveView `on_mount` | `Context.attach_liveview_context(socket, %{request_id: ..., user_id: ..., view: ...})` |
| DD case entry | `Context.attach_case_context(%{case_id: ..., entity_id: ...})` |
| `Task.async` | Replace with `Metadata.task_async(fn -> ... end)` |
| `Task.Supervisor.async_nolink` | Replace with `Metadata.task_supervisor_async(sup, fn -> ... end)` |
| `with_context` block | `Context.with_context([...] , fn -> ... end)` (auto-restores prior metadata, even on raise) |

## What NOT to put in metadata

- **Free-text messages** — those are the message body, not metadata.
- **Large structs** (`%Plug.Conn{}`, `%Ecto.Changeset{}`, full state) —
  extract specific fields.
- **PII not flagged for redaction** — explicitly add the field name to
  the redaction list before logging.
- **Multi-line strings** — the formatter collapses them but ingestion
  often won't.

## Adding a new canonical key

1. Add to `Prismatic.Observability.Defaults.metadata_keys/0`.
2. Add to the metadata list in `config/config.exs` (mirrors the
   default — drift is asserted in tests).
3. If sensitive, also add to `Defaults.redacted_keys/0`.
4. Document the key here.
5. Update the migration if the key should be a top-level
   `observability_events` column rather than a JSONB key — column
   filters are far faster than JSONB ones.
