# LiveView Mount Performance Pattern

**Authority**: PERF pillar (page load <250ms, server render <100ms, LiveView mount <150ms)
**Reference**: `2026-05-08-landing-mount-blocking-io` memory; canonical fix at `apps/prismatic_web/lib/prismatic_web/live/landing/decision_landing_live.ex:55`

## Problem

LiveView `mount/3` runs **twice** per page load:
1. **HTTP dead-render** (server-side, blocking the response)
2. **WebSocket-connected mount** (after channel join)

If `mount/3` does blocking IO (DB queries, Tesla HTTP, GenServer.call, File.read, filesystem walks), the HTTP dead-render becomes slow (~1-2s+). Chromium's `domcontentloaded` window starves, layout shifts on switch, browser feels sluggish.

## Canonical Pattern

```elixir
def mount(_params, _session, socket) do
  data =
    if connected?(socket) do
      LiveData.bundle()   # heavy IO — only runs over WS
    else
      LiveData.skeleton() # compile-time defaults, returns instantly
    end

  socket =
    socket
    |> assign(:data, data)

  if connected?(socket) do
    # Subscribe to PubSub only when WS-connected
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "topic")
    # Schedule deferred work after mount
    send(self(), :load_secondary_data)
  end

  {:ok, socket}
end

def handle_info(:load_secondary_data, socket) do
  # Async load — doesn't block initial render
  {:noreply, assign(socket, secondary: load_secondary())}
end
```

## Skeleton Requirements

The `skeleton/0` function must:
1. Return the SAME map shape as `bundle/0`
2. Use compile-time defaults (no IO)
3. Mark `ok?: false` so the template can show loading state if needed
4. Never call DB, HTTP, GenServer, File operations

Example:
```elixir
@default_app_count 95
@default_osint_count 130

def skeleton do
  %{
    platform: %{ok?: false, apps: @default_app_count, loc: 0},
    osint: %{ok?: false, total: @default_osint_count, categories: []},
    updated_at: DateTime.utc_now()
  }
end
```

## Defensive Async Pattern

For operations that MIGHT be slow (filesystem walks, etc.), even if rare, wrap in Task with timeout:

```elixir
defp safe_arch_graph do
  task = Task.async(fn -> ArchitectureGraph.build() end)

  case Task.yield(task, 1500) || Task.shutdown(task, :brutal_kill) do
    {:ok, graph} -> graph
    _ -> empty_graph()
  end
rescue
  _ -> empty_graph()
end
```

## Detection (Static Analysis)

```bash
# Find LV files with heavy ops in mount but no connected? guard
cd apps/prismatic_web/lib/prismatic_web/live
for f in $(find . -name "*_live.ex"); do
  if grep -q "def mount" "$f"; then
    if ! grep -q "connected?(socket)" "$f"; then
      heavy=$(grep -cE "Repo\.|GenServer\.call|Task\.async|File\.read|System\.cmd|HTTPoison\.|Tesla\.|Req\." "$f")
      [ "$heavy" -gt "0" ] && echo "$f (heavy ops: $heavy)"
    fi
  fi
done
```

## Audit Results (2026-05-12)

**21+ files identified** as needing the pattern. Priority ranked by visibility:

### P0 — Sidebar-Visible Routes
- `investigation_pipeline_live.ex` — `/hub/investigation-pipeline`
- `czech_entities_live.ex` — `/hub/czech-entities`
- `investigation_console_live.ex` — `/hub/investigations/console/*`

### P1 — Admin Routes (less visible)
- `admin/rollout_live.ex`, `admin/hygiene_live.ex`, `admin/chaos_live.ex`
- `dev/dashboard_live.ex`, `routes_diagnostics_live.ex`

### P2 — Specialized Tools
- `ide_live.ex` (22 heavy ops), `ide/inspector_live.ex` (19)
- `prompt_library_*.ex`, `system_info_live.ex`

## Deferred-Load Pattern (LiveView)

When the heavy load is too complex to fold into a single `connected?(socket)`
branch, schedule it after mount and render the skeleton synchronously:

```elixir
def mount(_params, _session, socket) do
  socket = assign(socket, data: skeleton())

  if connected?(socket) do
    Process.send_after(self(), :async_load, 0)
  end

  {:ok, socket}
end

def handle_info(:async_load, socket) do
  {:noreply, assign(socket, data: real_data())}
end
```

The `connected?(socket)` guard is required: `Process.send_after` from the
HTTP dead-render would fire on a short-lived process and starve the
response.

### LiveComponent note

LiveComponents do **not** have their own process — `self()` inside a
component's `update/2` is the parent LiveView's pid, and components have no
`handle_info/2`. To defer work inside a component, either:

1. Send a message from the parent LiveView's `mount/3` (above pattern) and
   pipe results into the component via `send_update/3`, or
2. Use `Phoenix.LiveView.send_update_after/3` from the parent to schedule a
   future component update.

## Anti-Patterns

❌ **Don't** call `Repo.all` directly in mount
❌ **Don't** use `GenServer.call(server, msg)` without timeout
❌ **Don't** use `Task.await(task, :infinity)` 
❌ **Don't** use `rescue _` to mask slow IO — fix the root cause
❌ **Don't** use `if Mix.env() != :test` guards — use compile-time config

## References

- Memory: `2026-05-08-landing-mount-blocking-io.md`
- Memory: `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md` (Phoenix.CodeReloader 215ms→0.7ms)
- Canonical fix: `apps/prismatic_web/lib/prismatic_web/live/landing/decision_landing_live.ex:55`
- Doctrine: PERF pillar (CLAUDE.md)
