# Runbook: Debugging Production

> 🇨🇿 Provozní runbook pro vyšetření poruch v produkci pomocí
> observability substrátu. Tabulky a kódové bloky v angličtině podle
> CZE pilíře.

## 0. Quick triage

```bash
mix logs.autoheal --window 30      # what is currently broken?
mix logs.errors --since 1h         # raw error timeline
mix logs.tail --follow             # live tail
```

Open `/admin/observability/logs` in the browser for a richer view.

## 1. "I have a request_id, what happened?"

```
mix logs.tail --request-id Fs1WAbcd...
```

Or in the UI: paste the id in the `request_id` filter and hit submit.
The detail page of any returned event has a "Same request" timeline
section showing every event sharing that id.

## 2. "Same error keeps appearing"

Find the fingerprint:

```
mix logs.search "** (DBConnection.ConnectionError)" --min-level error --limit 5
# Each result line shows the fingerprint.

mix logs.autoheal | grep <fingerprint>
```

Or use the UI: the fingerprint column on the list view, click any
matching row → the detail page surfaces fingerprint cluster +
classification + remediation hint.

## 3. "OSINT bootstrap reports 0 sources"

This is a known autoheal-candidate signature
(`:startup_zero_load`). Check:

1. `cwd` of the BEAM at boot — is it the repo root?
2. `config :prismatic, Prismatic.OSINT.Enrichment, base_dir: ...` —
   does the path exist?
3. `tmp/logs/<latest>.log` — search for `[OSINT Initializer]`.
4. If the directory exists but the count is wrong, the
   `phase_report` log line includes `expected:` and `count:` — look
   for the ratio.

## 4. "The log file under tmp/logs isn't being written"

```bash
mix logs.files                # is FileSink running? what's the active path?
ls -la tmp/logs/
```

Common causes:

- FileSink is in `:degraded` mode — check stdout for the warn line
  emitted on first failure ("[observability.file_sink] write failure
  ... — switching to degraded mode").
- Disk full or directory not writable.
- `Mix.env() == :test` and you didn't enable it in test config.

Restart with `mix phx.server` to reopen.

## 5. "I need everything related to a DD case"

```
mix logs.tail --case-id DD-2026-0042 --limit 1000 --json | jq .
```

The detail page of any event in that case has a "Same trace" timeline
if `trace_id` was set; useful when one DD pipeline spans multiple
processes.

## 6. JSON ingestion / external SIEM

Production logs are emitted as line-delimited JSON via the
`:json` formatter. Pipe `journalctl -u prismatic` (or whatever the
deploy uses) into your SIEM ingest. Schema:

```json
{
  "@timestamp": "2026-05-07T01:42:13.482Z",
  "level": "info",
  "msg": "...",
  "node": "prismatic@host",
  "request_id": "...",
  "trace_id": "...",
  "user_id": "...",
  "case_id": "...",
  "subsystem": "...",
  "module": "...",
  "function": "...",
  "line": 42,
  "duration_ms": 18,
  "fingerprint": "1a4d8b2c5e7f9a3b",
  "severity_score": 75,
  "autoheal_candidate": true
}
```

Useful jq:

```bash
# All errors in the last 5 minutes
jq 'select(.level == "error")' < /var/log/prismatic.log

# By request_id
jq 'select(.request_id == "Fs1WAbcd...")' < /var/log/prismatic.log

# Top 20 fingerprints
jq -r '.fingerprint' < /var/log/prismatic.log | sort | uniq -c | sort -rn | head -20
```

## 7. "PubSub broadcast topic for a custom subscriber"

```elixir
Phoenix.PubSub.subscribe(Prismatic.PubSub, "observability:events")

# receive {:observability_event, %Prismatic.Observability.LogEvent{} = event} -> ...
```

## 8. Retention

Currently **no automated retention** is configured — the table grows
unbounded. Operators should run a periodic delete (Oban job
recommended for production):

```elixir
import Ecto.Query
from(e in "observability_events", where: e.timestamp < ago(14, "day"))
|> Prismatic.Repo.delete_all()
```

Configurable retention via `mix logs.retention` is a planned Phase B
deliverable.

## 9. Recursive logger death spiral check

If you see a sudden flood of `[observability.writer] insert_all
failed:` lines on stderr, it means the Writer can't talk to Postgres.
Pipeline behavior:

1. The Writer logs the error via `:logger.error/2` — bypasses our own
   handler tree, so no recursion.
2. The bounded queue absorbs new events up to 5 000 entries, then
   drops with a counter bump.
3. Postgres recovers → the next `flush_tick` (every 1 s) catches up.

If recovery doesn't happen within a few minutes, check the Repo:

```elixir
Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1")
```

## 10. When in doubt

Open `/admin/observability/logs`. The dense table + live tail + filters
+ detail pages cover ~95 % of triage. The remaining 5 % is jq over the
JSON files.
