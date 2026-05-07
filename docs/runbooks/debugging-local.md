# Runbook: Debugging Locally

> 🇨🇿 Krátký dev runbook pro práci s observability stackem během
> lokálního vývoje (`mix phx.server`, `iex -S mix phx.server`).

## Where do my logs go?

Three places by default in `:dev`:

1. **Console / stdout** — pretty-formatted single-line ANSI via the
   `Prismatic.Observability.Formatter`.
2. **`tmp/logs/<iso>-prismatic-dev.log`** — text-line file written by
   `Prismatic.Observability.FileSink`. Path is announced once on
   startup. Survives `mix phx.server` restarts (a new file each run,
   pruned after 20 files / 25 MB each).
3. **Postgres `observability_events` table** — every Logger event, plus
   structured metadata, plus fingerprint, plus autoheal flag.

Plus the LiveView log explorer at `/admin/observability/logs`.

## "I want a `tail -f` window in another terminal"

```
mix logs.tail --file --follow
```

Or:

```
ls -t tmp/logs/*.log | head -1 | xargs tail -f
```

## "I just want errors as I work"

```
mix logs.errors        # list recent
mix logs.tail --follow --min-level warning
```

## "I want to grep raw"

```
rg --line-number "DBConnection" tmp/logs/
```

The file format is single-line text — works great with `rg`/`grep`.

## "I broke something during the session and want to clean up the logs dir"

```
mix logs.clean       # removes archived files, keeps active
```

Or just `rm tmp/logs/*.log` when the dev server is stopped.

## "FileSink not writing"

Check:

1. `mix logs.files` — is it running? what's the active path?
2. `ls -la tmp/logs/` — is the directory writable?
3. Is there a "[observability.file_sink] write failure ... degraded
   mode" line at the top of stdout? If yes, the sink saw a write
   failure and gave up; restart `mix phx.server`.
4. Is `Mix.env() == :test`? If so, FileSink is disabled by default —
   enable in `config/test.exs` if you need it.

## "Tests don't see the structured logger"

`config/test.exs` keeps `level: :warning` to avoid noisy test output.
The new formatter is wired via `:default_formatter`, so JSON / pretty
output mode follows `Mix.env()`. To force JSON in test:

```elixir
# in your test setup
Application.put_env(:prismatic, :observability_format, :json)
```

## "I changed metadata.ex but `Logger.metadata()` still doesn't see my key"

Restart the dev server. The Erlang `:logger` config is read once at
boot. Hot reload picks up new code, but the formatter's metadata
allow-list (in `config/config.exs`) only reloads on full restart.
