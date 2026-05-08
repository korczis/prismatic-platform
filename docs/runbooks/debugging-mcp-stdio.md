# Debugging MCP stdio Mode

**Audience**: developers debugging Prismatic Platform's MCP gateway in stdio
mode (the transport used by Claude Code integration).

**Last Updated**: 2026-05-08 (logger substrate hardening session)

---

## 🇨🇿 Krátké shrnutí

V MCP stdio režimu je **stdout vyhrazen výhradně pro JSON-RPC protokol**.
Cokoli jiného zapsané na stdout (Logger, IO.puts, debug výpisy z child
procesů) **rozbije celý protokol** — Claude Code dostane nevalidní JSON a
celá relace se rozpadne.

Tento dokument popisuje invariant, jeho mechanismus, a postup ladění když
stdout corruption nastane.

---

## 1. The invariant

In MCP stdio mode (activated by `mix mcp.stdio` or by Claude Code spawning
the BEAM with `MCP_STDIO_MODE=1`):

> **Only `Prismatic.MCP.StdioTransport.write_response/1`
> (`apps/prismatic_mcp/lib/prismatic/mcp/stdio_transport.ex:91`) may write
> to stdout. All other writes — Logger lines, debug `IO.puts`, child process
> stdout, exception printouts — go to stderr or are suppressed entirely.**

Any violation produces interleaved bytes in the JSON-RPC stream and Claude
Code reports a parse error.

## 2. Mechanism

### 2.1 Logger redirect

`StdioTransport.configure_stderr_logging/0`
(`apps/prismatic_mcp/lib/prismatic/mcp/stdio_transport.ex:96-103`) runs
during `run/1` startup and:

1. Calls `:logger.update_handler_config(:default, :config, %{type: :standard_error})`
   — every Logger event flows to fd 2 (stderr) instead of fd 1 (stdout).
2. Calls `Logger.configure(level: :warning)` — drops `:debug` and `:info`
   to reduce stderr volume during normal operation.

The redirect is global to the BEAM. Any further `Logger.info/warning/error`
call in any application uses stderr.

### 2.2 Mode detection (compile-time + runtime)

- **`MCP_STDIO_MODE` env var** is set by `mix mcp.stdio` (`apps/prismatic_mcp/lib/mix/tasks/mcp.stdio.ex:40`)
  before `Mix.Task.run("app.start")`.
- Runtime config (`config/runtime.exs`) reads the env var to set
  `pool_size: 1` for the Postgres repo (avoids subscription contention in
  single-conn mode).

### 2.3 Stdout write inventory (verified 2026-05-08)

| Path | Line | Device | Reason |
|---|---|---|---|
| `apps/prismatic_mcp/lib/prismatic/mcp/stdio_transport.ex` | 91 | stdout | **Intentional, JSON-RPC protocol** (`IO.puts(json)` inside `write_response/1`) |
| `apps/prismatic_mcp/lib/mix/tasks/mcp.tools.ex` | 95+ | stdout | Mix CLI task output, not in MCP runtime |

All other `IO.puts` / `IO.write` / `IO.binwrite` matches in `prismatic_mcp/`
are inside `@moduledoc` heredoc examples (no runtime code) or inside
`mix/tasks/` files (CLI context, not MCP runtime).

The previous `IO.puts("Agent started!")` at
`apps/prismatic_mcp/lib/prismatic_mcp/client/event_stream.ex:72` was
removed in the 2026-05-08 hardening session even though it lived inside a
`@moduledoc` heredoc, on the principle that copy-paste of doctring examples
is a real risk.

## 3. What corrupts stdout (anti-patterns)

| Anti-pattern | Why it breaks the protocol |
|---|---|
| `IO.puts(...)` in any module loaded by the MCP server | Writes plain text to fd 1 |
| `IO.write(:stdio, ...)` | Same |
| `IO.inspect(value)` left over from debugging | Writes inspect output to fd 1 |
| Spawning a child process that inherits stdout (e.g. `System.cmd("foo", [], into: IO.stream(:stdio, :line))`) | Child output streams onto fd 1 |
| Erlang `io:format/2` without explicit device argument | Defaults to `:standard_io` (fd 1) |
| Crash dump / progress reports if `:logger` handler is reset | Bypasses the stderr redirect |
| `Mix.shell().info(...)` during runtime (mix task internals) | Writes to fd 1 |

**Permitted writes**:

- `IO.puts(:standard_error, ...)` ✓ (explicit stderr device)
- `:io.format(:standard_error, format, args)` ✓ (Erlang stderr)
- `Logger.info/warning/error` ✓ (after `configure_stderr_logging/0`)
- `Prismatic.MCP.StdioTransport.write_response/1` ✓ (the protocol exit path)

## 4. Symptoms of stdout corruption

- Claude Code reports `Parse error` (-32700 in JSON-RPC error code)
- Claude Code shows the response with garbage prefix bytes
- The MCP session hangs after the first request
- Logs in stderr show `MCP stdio transport: read error: ...`

## 5. Debugging procedure

### Step 1 — capture stdout in isolation

Run the MCP server with stdout piped to a file:

```bash
mix mcp.stdio < /dev/null > /tmp/mcp-stdout.log 2> /tmp/mcp-stderr.log
```

Send a single `tools/list` request via Claude Code (or by piping JSON to
stdin manually). Then inspect:

```bash
# Each line in /tmp/mcp-stdout.log MUST be a complete valid JSON-RPC response
while IFS= read -r line; do
  echo "$line" | jq -e . > /dev/null 2>&1 || echo "INVALID: $line"
done < /tmp/mcp-stdout.log
```

Any `INVALID:` line is a corruption.

### Step 2 — locate the offender

Grep recently changed code for stdout writes:

```bash
# Find all explicit stdout writes in the MCP app + its deps
grep -rn 'IO\.\(puts\|write\|binwrite\|inspect\)' \
  apps/prismatic_mcp/lib \
  apps/prismatic_core/lib \
  apps/prismatic_kernel/lib \
  | grep -v '/lib/mix/tasks/' \
  | grep -v '@moduledoc' \
  | grep -v 'IO\.\(puts\|write\|binwrite\|inspect\)(:standard_error'
```

The output should match the **Stdout write inventory** in §2.3 — anything
extra is suspect.

### Step 3 — verify Logger redirect

If logs are leaking to stdout:

```elixir
# In an iex --sname session attached to the running BEAM:
:logger.get_handler_config(:default)
# Look for the `type:` key — should be `:standard_error`.
```

If `type:` is missing or `:standard_io`, the redirect failed. Check whether
`StdioTransport.run/1` actually executed — most likely a panic during app
boot prevented `configure_stderr_logging/0` from running.

### Step 4 — check for child process inheritance

If a port or `System.cmd` call inherits stdout:

```bash
# trace fd inheritance via lsof
lsof -p $(pgrep -f mcp.stdio) | grep ' 1[urw]'
# fd 1 should point to a pipe or terminal owned by the parent (Claude Code)
```

Child processes of the MCP server should NOT have fd 1 pointing to the
same device. Use `Port.open(..., [:stderr_to_stdout])` only with explicit
`:standard_error` redirect for the inner output.

## 6. Adding new code that needs to log in stdio mode

```elixir
# WRONG — writes to fd 1
IO.puts("debug: state = #{inspect(state)}")

# WRONG — even if level filter would drop it, the formatter still
# evaluates and may have side effects.
Logger.debug("state = #{inspect(state)}")

# CORRECT — bounded inspect, stderr-routed via Logger redirect, level-respecting
require Logger
alias Prismatic.Logger, as: PrismaticLogger
Logger.warning("state changed: #{PrismaticLogger.safe_inspect(state)}")
```

The `Prismatic.Logger.safe_inspect/2` helper bounds output at 50 elements /
512 printable bytes by default — use it instead of bare `inspect/1` in
**any** logging path, MCP or otherwise.

## 7. Regression prevention

- **Audit added to this runbook**: §2.3 Stdout write inventory must stay
  accurate. PRs that add `IO.puts` outside the listed paths should fail
  review.
- **Consider a pre-commit hook**: `grep -rn 'IO\.\(puts\|write\)'
  apps/prismatic_mcp/lib | grep -v ':standard_error\|/lib/mix/tasks/\|@moduledoc'`
  — non-empty output = potential corruption risk. Not yet wired into
  `.githooks/pre-commit.d/` (follow-up).
- **End-to-end test**: a small integration test that spawns `mix mcp.stdio`,
  pipes a `tools/list` request, captures stdout, validates each line via
  `Jason.decode`. Not yet added (follow-up).

## 8. Related

- `apps/prismatic_mcp/CLAUDE.md` — module overview
- `docs/architecture/logger-substrate-audit.md` — Phase 0 logger audit
- `apps/prismatic_mcp/lib/prismatic/mcp/stdio_transport.ex:96-103` —
  `configure_stderr_logging/0` source of truth

---

*If protocol corruption persists after the steps above, capture both
stdout and stderr to file, attach them to a GitLab issue, and tag
`@korczis` for triage.*
