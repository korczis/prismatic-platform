# MCP runtime modes and process lifecycle

Canonical description of which process may start an MCP server, when, and who owns the
result. It also records the two self-replication incidents (2026-09-01 and 2026-10-06) that
shaped the current guards, and the runbook for the next time a machine slows down.

The repository has no dedicated incident-report directory, so the incident record lives in
this document ("Incident record" below).

Source of truth is the code. This document cites file paths, not line numbers, and does not
state counts of servers or readers; measure them with the commands given.

## Two runtime modes

```
MCP client (Claude Code)             Prismatic platform
        |                                   |
        | reads .mcp.json                   | mix phx.server
        v                                   v
  mix mcp.stdio                      Prismatic.MCP.Application
        |                                   |
        v                                   v
  Prismatic.MCP.Application          AutoBootOrchestrator (opt-in)
        |                                   |
        +-- AutoBootOrchestrator            v
        |   (dormant: stdio mode)     ServerManager  <- the spawn boundary
        |                                   |
        +-- serves JSON-RPC on its          v
            own stdin/stdout          external MCP server (npx ...)
            and starts no MCP
            servers
```

**Platform mode** (`mix phx.server`, `iex -S mix phx.server`, `mix mcp.autoboot`): the
platform may manage the external MCP servers listed in `.claude/mcp-servers.json`, but only
when auto-boot is enabled (#2089, see "Dormancy"). By default the orchestrator in a platform
node is dormant too.

**Stdio mode** (`mix mcp.stdio`): the BEAM serves exactly one MCP client over stdin/stdout
and manages nothing. `Mix.Tasks.Mcp.Stdio.run/1`
(`apps/prismatic_mcp/lib/mix/tasks/mcp.stdio.ex`) sets `PRISMATIC_MCP_STDIO_PARENT` and
`MCP_STDIO_MODE=1` before `Mix.Task.run("app.start")`, so the mode is known before the
supervision tree boots.

Both modes boot the same supervision tree. `Prismatic.MCP.Application`
(`apps/prismatic_mcp/lib/prismatic/mcp/application.ex`) starts `ServerManager`,
`HealthAggregator` and `AutoBootOrchestrator` unconditionally; the only child it withholds
in stdio mode is the one-shot `OrphanReaper` task. Mode-specific behaviour is therefore
decided inside each process, not by the supervisor. That is the structural reason the
incidents were possible: a stdio server carries a complete, live copy of the machinery that
starts servers.

## Configuration ownership

| File | Owner | Meaning |
|---|---|---|
| `.mcp.json` | MCP client (Claude Code) | The command the client runs to obtain an MCP server. Contains `prismatic` -> `mix mcp.stdio`. |
| `.claude/mcp-servers.json` | Prismatic platform | Registry of servers the platform may manage, with `priority`, `enabled` and `autoLoad` per entry. |

These are different concerns. The platform never reads `.mcp.json` as an autostart
registry. `.claude/mcp-servers.json` does, however, contain an entry `prismatic-mcp-stdio`
whose command is `mix mcp.stdio`, the platform's own entry point, at priority 0 with
`"autoLoad": false`. That entry is what both incidents spawned.

`.claude/mcp-servers.json` has several independent readers across umbrella applications,
each interpreting it on its own. List them with:

```sh
grep -rl mcp-servers.json apps/*/lib
```

Consolidating those readers behind one policy owner is outstanding work.

## Which processes spawn MCP servers

- **The MCP client.** Claude Code launches `mix mcp.stdio` from `.mcp.json`, one per client
  session. Nothing in this repository controls that spawn.
- **`Prismatic.MCP.ServerManager`**
  (`apps/prismatic_mcp/lib/prismatic/mcp/server_manager.ex`). `do_start_stdio_server/2` is
  the only `Port.open/2` call under `apps/prismatic_mcp/lib`. Entries of type `http` are
  never spawned; `start_http_server/2` returns `{:ok, :external}`.
- **`Prismatic.MCP.AutoBootOrchestrator`**
  (`apps/prismatic_mcp/lib/prismatic/mcp/auto_boot_orchestrator.ex`) never spawns. It
  requests starts through `ServerManager.start_server/1` from three places: the priority
  phase (priorities 1 to 5, sequential), the external phase (priorities 6 to 20, parallel),
  and health-check recovery. The phases run only after a boot begins: `start_all_servers/0`
  (callers: `mix mcp.autoboot`, `PrismaticWeb.McpInfrastructureLive`,
  `PrismaticWeb.McpApiController`), or `init/1` itself when the `:prismatic_mcp, :autoboot`
  application env is `true`. The health-check timer is armed when the boot begins, and
  `stop_all_servers/0` cancels it together with any pending boot step, so a stop is never
  followed by a late phase that starts servers again. Recovery restarts only names in the
  orchestrator's `:started` set: the servers a boot phase asked `ServerManager` to start.
  Before #2089 the timer was armed in `init/1`, ran in every non-dormant orchestrator, and
  turned never-started entries into `:failed` ones that recovery then started.
- **Configuration root.** The orchestrator and `ServerManager` both read
  `.claude/mcp-servers.json` from `Prismatic.MCP.PathGuard.project_root/0` (the umbrella
  root), and `ServerManager` spawns stdio servers in that directory. The root is the nearest
  ancestor of the Mix project (or, in a release, of the working directory) holding both
  `mix.exs` and `apps/`. It is not derived from `Mix.Project.build_path/0`, which returns
  `MIX_BUILD_PATH` verbatim; the worktree env sets that outside the checkout. Before #2089 the
  orchestrator used `File.cwd!/0` and `ServerManager` used `PWD`.
- **`Prismatic.MCP.HealthAggregator`**
  (`apps/prismatic_mcp/lib/prismatic/mcp/health_aggregator.ex`) only observes. It has its
  own periodic timer, asks the orchestrator for its status and `ServerManager` for its
  server list, and starts nothing.

- **`PrismaticWeb.Mcp.ServerLive`**
  (`apps/prismatic_web/lib/prismatic_web/live/mcp/server_live.ex`). The operator-triggered
  connection test opens its own short-lived port for a stdio entry instead of going through
  `ServerManager`. It asks `stdio_spawn_decision/1` first, which applies
  `ServerManager.self_spawn?/1` and refuses with `{:error, :self_spawn_refused}`, and
  `close_test_port/1` terminates the child (SIGTERM, then SIGKILL) on every exit path.

`Prismatic.MCP.ExternalServerManager` and `PrismaticClaude.McpAutoLoader` also read the
registry and model a server lifecycle, but neither calls `Port.open/2`, and
`ExternalServerManager` is not a child of `Prismatic.MCP.Application`.

## Autostart eligibility

One predicate decides whether the platform may start a registry entry on its own
initiative:

```
AutoBootOrchestrator.autoloadable?/1
  "enabled" is not false  AND  "autoLoad" is not false     (a missing key means true)
```

It is applied at three call sites, and all three matter:

| Call site | Function | Effect of omitting it there |
|---|---|---|
| Boot phases | `get_servers_by_priority_range/3` | An opted-out entry is started at boot. |
| Essential list | `get_essential_server_names/1` | An opted-out entry at priority 5 or below counts as a failed essential server and triggers recovery every health check. |
| Recovery | `get_failed_servers/1` | Recovery restarts every failed entry once any essential entry fails, including opted-out ones. |

Recovery eligibility is a subset of startup eligibility. Before the fix the recovery call
site selected on `status == :failed` alone, which is how an entry marked
`"autoLoad": false` was started automatically.

A predicate that is correct but not wired into a call site protects nothing. The regression
suite therefore tests the call sites, not only the predicate
(`apps/prismatic_mcp/test/prismatic/mcp/stdio_self_spawn_regression_test.exs`), and a
contract test fails any registry change that makes a self-spawning entry autoloadable
(`apps/prismatic_mcp/test/prismatic/mcp/mcp_servers_config_contract_test.exs`).

## Dormancy

`AutoBootOrchestrator.dormant_reason/0` returns why the orchestrator must stay dormant, or
`nil` when it may manage servers:

| Return value | Cause |
|---|---|
| `{:mcp_disabled, message}` | `PRISMATIC_MCP_DISABLED` is `"1"` or `"true"`. |
| `{:stdio_mode, message}` | `MCP_STDIO_MODE` is `"1"`: this BEAM is a `mix mcp.stdio` server. |
| `{:not_enabled, message}` | Auto-boot is opt-in (#2089) and is not enabled. |
| `nil` | Active. |

The causes are checked in that order. Auto-boot is enabled by `init/1` option
`autoboot: true` or by `config :prismatic_mcp, autoboot: true`. The application env also
boots the fleet as soon as the orchestrator initialises; the `init/1` option only enables
it (tests drive the phases by hand). Root `config/config.exs` sets the key to `false`;
`config/runtime.exs` sets it from `PRISMATIC_MCP_AUTOBOOT` (`1` or `true`) at boot, outside
the test env, so a release honours the variable of the environment it runs in;
`config/test.exs` pins it to `false`; and `mix mcp.autoboot start` sets it for its own run.
`dormant_reason/1` takes the `start_link/1` options; `dormant_reason/0` reads only the
environment and the application env. `HealthAggregator` reports a dormant orchestrator as
`:inactive`, and every server tier with it, which raises no alarm and no recommendation.
`stop_all_servers/0` leaves a dormant orchestrator dormant.

A dormant orchestrator holds an empty server map, schedules no health check,
ignores a `:health_check` message if one arrives, and answers `start_all_servers/0` with
`{:error, reason}`. With no health check there is no failed-server detection and so no
recovery: dormancy closes all three request paths at once.

The process stays in the supervision tree rather than being removed, because
`HealthAggregator` and `mix mcp.autoboot` look it up by name, and the `:dormant` phase
already meant "never start anything".

## The three recursion guards

Three independent guards exist. Each is sufficient on its own to stop the recursion, each
sits in a different layer, and each has its own regression test.

| # | Layer | Location | What it protects against |
|---|---|---|---|
| 1 | Policy (who asks) | `AutoBootOrchestrator`: `dormant_reason/0`, `autoloadable?/1`, `normalize_start_result/1` | A stdio server running orchestration at all; any orchestrator starting an entry the registry opted out; a successful start being recorded as a failure and retried. |
| 2 | Spawn boundary (who executes) | `ServerManager.self_spawn?/1`, checked in `start_stdio_server/2` | Any caller, present or future, asking for a launch that would boot this umbrella again, whatever the registry says. |
| 3 | Child (who is started) | `Mix.Tasks.Mcp.Stdio.run/1` via `PRISMATIC_MCP_STDIO_PARENT` | Any spawn path the first two cannot see, including ones outside `ServerManager`. |

**Guard 1, orchestrator.** Dormancy and `autoloadable?/1` are described above.
`normalize_start_result/1` maps the `ServerManager.start_server/1` reply to
`:ok | {:error, reason}`. `start_server/1` replies `{:ok, port}` on success; the previous
code matched only `:ok`, so every successful spawn raised `CaseClauseError`, a bare `rescue`
turned it into a failure, and recovery started another live child at the next health check.
`{:error, :already_running}` normalises to `:ok`; `{:skipped, missing_envs}` normalises to
an error so the entry is not reported as running.

**Guard 2, `ServerManager`.** `self_spawn?/1` refuses a config with
`{:error, :self_spawn_refused}` before any process is created. The first version was a
denylist of two task names and missed `mix mcp.daemon`, `mix mcp.autoboot`,
`mix phx.server` and `mix run`, which boot the same supervision tree. The rule is now that
no mix launch is allowed at all, since no legitimate external MCP server is a mix task:

- command basename `mix`, whatever the arguments;
- command basename `elixir` or `iex` with a `mix` argument;
- a wrapper launcher (a shell, `env`, `just`, `nohup`, `exec`, `xargs`, `timeout`, `nice`,
  `time`, `sudo`, `asdf`, `direnv`) whose joined arguments contain `mix`, `iex` or `elixir`
  as a command word (word-bounded, so `mixer` does not match). The cost is a possible
  false positive on a foreign server with one of those words as an ordinary argument.

Known limit: indirection that does not spell out the launcher is invisible from the config.
`just serve`, or a script file that runs mix internally, is not refused here. Guard 3 covers
the MCP task for those cases.

**Guard 3, mix task.** `mix mcp.stdio` writes its own OS pid into
`PRISMATIC_MCP_STDIO_PARENT`, which every process it spawns inherits. When the variable is
already set at startup the task calls `Mix.raise/1` before `app.start`. Nesting depth is
capped at one regardless of which code path attempted the spawn. This guard is specific to
`mix mcp.stdio`; it does not stop a stdio server from spawning some other mix task.

## Process ownership and server states

`ServerManager` tracks each entry in the `:mcp_servers` ETS table with its port and OS pid.

- **Duplicate starts are refused.** `start_server/1` returns `{:error, :already_running}`
  without spawning when the entry's tracked port is still open. A second start used to open
  a new port and overwrite the tracked pid, leaving the first OS process untracked and
  unreapable by `terminate/2`. `restart_server/1` is the way to replace a running server.
  A tracked port that has closed does not block a start.
- **Missing credentials are a skip, not a failure.** An entry whose `skipIfMissingEnv`
  variables are unset replies `{:skipped, missing_envs}` and is recorded as `:skipped`.

In the orchestrator, recovery runs on the health-check interval. Every recovery attempt
counts against `@max_recovery_attempts`, including one whose start succeeded, because a
start only proves the port opened; the counter resets only when a later health check
observes the server healthy. An entry that uses up the budget without that becomes
`:exhausted`. A probe that times out or crashes is inconclusive and changes nothing
(`probe_outcome/1`). When recovery finds the server's process still alive, the start is
refused with `:already_running` and recovery restarts it through
`ServerManager.restart_server/1` (`recover_server/1`); counting the refusal as a success
would spend the budget without one real restart.

`:exhausted` and `:skipped` are terminal for automatic management: the health check does
not probe them and no phase or recovery path rewrites them. Only `stop_all_servers/0`
(which resets every entry) or an orchestrator restart releases them. A failing health check
used to rewrite them to `:failed`, which made the entry eligible for recovery again, so the
retry budget was written and immediately discarded. This is the same defect class as the
recursion itself:
a limit that cannot hold because another code path resets the state it depends on. It was
first observed on 2026-09-01, when a soak of the then-fixed server still showed the same
entries being marked `:exhausted` every 30 seconds.

## Shutdown

- `ServerManager.terminate/2` sends SIGTERM to every tracked OS pid, waits a grace period,
  and escalates to SIGKILL for survivors. It can only reap what it tracks, which is why
  duplicate starts are refused.
- A stdio server exits when its stdin reaches EOF, which is what a cleanly exiting client
  produces. `Prismatic.MCP.ParentWatchdog`
  (`apps/prismatic_mcp/lib/prismatic/mcp/parent_watchdog.ex`) is the fallback for a parent
  that dies without closing stdin: it polls the parent pid and halts the BEAM when the
  parent is gone.
- `Prismatic.MCP.OrphanReaper` (`apps/prismatic_mcp/lib/prismatic/mcp/orphan_reaper.ex`)
  runs once when a platform-mode BEAM boots and kills stale `mix mcp.stdio` processes of
  this checkout. It is skipped in stdio mode so that one client session's server does not
  kill another session's server.

Neither `ParentWatchdog` nor `OrphanReaper` could have stopped the incidents, and both
behaved to contract. They target orphans. Every process in the runaway tree had a live
parent: the previous BEAM in the chain.

## Incident record

### Mechanism

Three defects compounded:

1. `AutoBootOrchestrator` ran in every BEAM, including `mix mcp.stdio`. Its periodic health
   check marked never-started essential entries (priority 5 or below) as `:failed` and
   attempted to recover them.
2. Recovery ignored `"autoLoad": false`. The priority-0 entry `prismatic-mcp-stdio`, which
   is `mix mcp.stdio` itself, was therefore started. The child booted the full umbrella,
   including another orchestrator, which did the same.
3. The orchestrator matched `:ok` where `ServerManager.start_server/1` replies
   `{:ok, port}`. Each successful spawn was counted as a failure and retried at the next
   health check, up to `@max_recovery_attempts` times per node. Each retry was another live
   child, so the chain branched into a tree.

No ancestor's retry cap could bound the tree, because every child started with a fresh
counter of its own.

### Timeline

| Date | Event |
|---|---|
| 2026-09-01 | First occurrence, rooted at `mix phx.server`. Symptom: a permanent LiveView `Reconnecting...`; the Phoenix server accepted TCP connections but did not answer HTTP. About 30 BEAMs, load average 186, 11 of 12 GB swap in use. Filed as GitLab issue #2069. |
| 2026-09-01 | A fix and documentation were written on `wt/claude/mcp-stdio-fork-bomb/20260901-125109` (docs commit `689de7a368`). The branch was never pushed or merged, so `main` stayed vulnerable. |
| 2026-10-06 | Second occurrence, rooted at the `prismatic` stdio server that one Claude Code session started from `.mcp.json`. 26 nested `mix mcp.stdio` BEAMs, each with npx children and a `mix format` child; swap at about 65 of 66.5 GB; the tree grew by one level every one to two minutes. Other client sessions on the machine slowed to a crawl. |
| 2026-10-06 | Recovery: the whole tree was frozen with SIGSTOP, then killed with SIGKILL, including orphans re-parented to launchd. |
| 2026-10-06 | Fix commit `1c7a6d1cbb` (`fix(mcp): stop mix mcp.stdio from spawning itself recursively`), MR !95, closing #2069. It supersedes the unlanded September branch and adds the reply-shape fix and the task-level nesting guard, which that branch did not have. |
| after `1c7a6d1cbb` | Follow-up hardening: `self_spawn?/1` broadened from two task names to every mix launch and wrapper form; duplicate starts refused with `{:error, :already_running}`; `:exhausted` and `:skipped` made sticky; the scheduled formatter made non-mutating; this document ported. |

### Why it recurred

The September fix was correct in its own worktree and was never landed. A fix that exists
only on an unmerged branch protects nothing, and the handover that recorded it was not a
substitute for the merge. The September investigation also showed that the first regression
suite passed while a mutation unwiring the predicate from recovery survived; the current
suite is mutation-checked at each call site for that reason.

### Related finding: scheduled `mix format`

Each BEAM in the 2026-10-06 tree also carried a `mix format` child. The source is
`PrismaticQualityIntelligence`
(`apps/prismatic_quality_intelligence/lib/prismatic_quality_intelligence.ex`): its
scheduled healing cycle ran on a 15-minute timer in every BEAM that boots the umbrella, and
its `:run_formatter` fix shelled out to `mix format` with no file arguments, rewriting the
working tree of whichever checkout the BEAM was started in. The process listing from the
incident agrees with the timer: each `mix format` child was started about 17 minutes after
its parent BEAM (one about 33 minutes after, a second cycle).

The cycle always found a `:format` violation because every quality gate errors:
`Prismatic.Autoevolve.QualityGates` passes an invalid `timeout:` option to `System.cmd/3`
(issue #2088). Removing that option without gating the caller would make every BEAM run
`mix compile --force` and `mix test --cover` on the same timer.

This did not cause the recursion and was bounded by the tree, but it is a defect in its own
right: a background timer in a server process mutated source files without being asked, and
multiplied by the number of BEAMs it added a full Mix boot per node to an already swapping
machine. Scheduled cycles are now detection-only: `:run_formatter` runs only for an
explicit `heal/2` call, which applies fixes unless it passes `dry_run: true` or
`apply_fixes: false` (`fix_permitted?/3`). Under `MCP_STDIO_MODE=1` the GenServer arms no
timers at all (`PrismaticQualityIntelligence.dormant_reason/0`, `schedule_plan/2`), and the
healing and GitLab-sync loops are off unless configured on. A gate that ends in `:error` or
`:timeout` is reported as `gates_inconclusive`, so a cycle in which no gate could run does
not read as zero violations.

## Stopgap: `PRISMATIC_MCP_DISABLED=1` in `.mcp.json`

During recovery on 2026-10-06 the `prismatic` entry in the root checkout's `.mcp.json` was
given `"PRISMATIC_MCP_DISABLED": "1"` in its `env` block. This makes
`dormant_reason/0` return `{:mcp_disabled, _}` in the stdio server, so the orchestrator
stays dormant even on code that predates the fix. It does not disable the stdio server
itself; MCP tools keep working.

It is a local, uncommitted edit of the root checkout, not part of the fix, and it is
redundant once the fix is in effect, because `MCP_STDIO_MODE=1` already produces dormancy.
Once #2089 is on the code the root checkout runs, every orchestrator is also dormant unless
auto-boot is enabled, so the stopgap then guards nothing that the default does not. Note that `apps/prismatic/lib/prismatic/health.ex`
also reads `PRISMATIC_MCP_DISABLED` (it skips the Blackboard health check).

Remove it when all of the following hold:

1. `1c7a6d1cbb` (MR !95) and the follow-up hardening are on the branch the root checkout
   actually runs. `.mcp.json` pins `cwd` to the root checkout, so the code that matters is
   that checkout's, not a worktree's.
2. Every MCP client session started before that point has been restarted. A session keeps
   the BEAM it launched, with the code it compiled at launch.
3. The count in "Diagnostics" shows at most one stdio server per client session and stays
   flat across several minutes (longer than a few health-check intervals).

Until then leave it in place. Removing it early on old code re-arms the recursion.

## Diagnostics

### Count running stdio servers

```sh
ps -axo pid=,args= \
  | awk '$2 ~ /beam\.smp$/ && /-extra .*mix mcp\.stdio/ {n++} END {print n + 0}'
```

Expect at most one per running MCP client session. A number that grows between two samples
a minute apart is the incident.

Positive control: with one MCP client session open this must print at least 1; a 0 in that
situation means the pattern no longer matches the BEAM command line, not that nothing is
running. The pattern was checked on 2026-10-07 against the unfixed code, where it counted
1, 2 and then 3 servers over 80 seconds.

The match is deliberately narrow. The second field must be the BEAM executable, and the
arguments must carry `mix mcp.stdio` after `-extra`, which is where the BEAM receives the
Mix command line.

Do not use `pgrep -f 'mix mcp.stdio'` inside a script or a one-line `sh -c`. `pgrep -f`
matches full command lines, and the shell running the script has the pattern in its own
command line, so the count includes the script itself. The result is a false positive of at
least one, which reads as "a server is still running" after a successful cleanup. The `awk`
form cannot self-match, because neither `ps` nor `awk` nor the shell is `beam.smp`.

### Establish ancestry

```sh
ps -o pid=,ppid=,args= -p <pid>
```

A stdio server whose parent is `erl_child_setup` was spawned by another BEAM, not by an MCP
client. That is the signature of the recursion. A parent of 1 (launchd) is an orphan.

### Freeze, then kill

Use this when the count is growing. It terminates every `mix mcp.stdio` server on the
machine, including healthy ones belonging to other client sessions; those sessions lose
their `prismatic` MCP tools until restarted. Never use `killall beam.smp`, which also kills
unrelated work such as a running `mix phx.server` or a test run.

Freeze first because a growing tree cannot be killed reliably while it runs: each surviving
node spawns a replacement within one health-check interval, and killing a parent re-parents
its children to launchd, where they keep running and keep spawning. SIGSTOP cannot be
caught, stops growth immediately, and costs no memory. SIGTERM is the wrong tool here: it
starts a graceful shutdown that waits on each child, which on a swapping machine does not
finish.

```sh
stdio_pids() {
  ps -axo pid=,args= \
    | awk '$2 ~ /beam\.smp$/ && /-extra .*mix mcp\.stdio/ {print $1}'
}

# 1. Freeze the whole tree. Repeat until two consecutive runs print the same set:
#    a node that was mid-spawn during the first pass appears in the second.
stdio_pids | xargs kill -STOP
stdio_pids

# 2. Kill the frozen set.
stdio_pids | xargs kill -KILL

# 3. Repeat steps 1 and 2 until this prints nothing. Children of killed nodes are
#    re-parented to launchd and are found by argv, not by ancestry.
stdio_pids
```

Then check what the tree left behind. The npx, node and `mix format` children of the killed
BEAMs do not match the pattern above and are now orphans:

```sh
ps -axo pid=,ppid=,args= | awk '$2 == 1 && /npx|node|mix format/'
```

Review that list before killing anything in it; launchd also parents unrelated node
processes. Kill only entries that are recognisably MCP servers from
`.claude/mcp-servers.json` or a `mix format` started from this checkout.

Finally, stop the runtime that rooted the tree (the client session, or `mix phx.server`) and
restart it from fixed code. This procedure is incident response, not the fix.

### Measurement traps

Two measurements in the September investigation produced confident and false results. Both
were caught by a positive control.

- **Measuring a process that was already dead.** A stdin-EOF test reported that the child
  exited shortly after stdin closed. The child had died earlier, killed by a concurrent
  compile in the same worktree replacing beam files under it. Do not compile in a worktree
  while measuring a live process from it, and assert that the subject is alive immediately
  before the stimulus.
- **A stimulus that never arrived.** A second test held stdin open through a FIFO opened
  read-write and closed that descriptor to signal EOF. The child never saw EOF, which was
  first read as "stdin EOF does not terminate the runtime". The FIFO was the bug; a closing
  pipe writer terminates the runtime promptly.

An absent signal and a broken mechanism look identical. Every negative result in this area
needs a control proving the measurement could have detected what it claims is absent. The
`pgrep -f` self-match above is the mirror image: a present signal that is not the one being
measured.

## Outstanding work

- Consolidate the readers of `.claude/mcp-servers.json` behind one policy owner
  (`grep -rl mcp-servers.json apps/*/lib`).
- `PrismaticClaude.McpAutoLoader`
  (`apps/prismatic_claude/lib/prismatic_claude/mcp_auto_loader.ex`) independently
  implements priority ordering, health checking, retry and recovery over the same registry.
  The September investigation found that it records a `:loaded` status for servers it never
  started. It was not a factor in either incident. Fold it into the canonical policy or
  delete it.
- Decide whether `Prismatic.MCP.Application` should withhold the orchestrator, and other
  timer-driven background services such as `PrismaticQualityIntelligence`, from a stdio
  server entirely, instead of relying on each process to recognise the mode.
- Remove the `prismatic-mcp-stdio` entry from `.claude/mcp-servers.json` if no reader needs
  it. It describes a server the platform must never start.
