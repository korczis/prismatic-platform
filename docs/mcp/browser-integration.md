# Browser MCP integration

> 🇨🇿 **Účel**: Tento dokument popisuje, jak Prismatic vystavuje řízení prohlížeče přes Model Context Protocol (MCP), aby se externí agenti — typicky **Atlas GPT Browser** nebo jiné MCP-kompatibilní klienty — mohli v reálném prohlížeči pohybovat, klikat, vyplňovat formuláře a sbírat důkazy.

## What this is

`prismatic_mcp` registers a `browser.*` toolset that any MCP client can call. Internally those tools delegate to a pluggable `Prismatic.MCP.Tools.Browser.Driver` behaviour. The default driver is backed by the platform's existing `prismatic_browser` Playwright stack; Atlas (or any other engine) plugs in via configuration with **no recompile** of `prismatic_mcp`.

## Tool surface

All tools live under the `browser.*` namespace.

| Tool | Description |
|---|---|
| `browser.session.open` | Open a new browser session, return `session_id` |
| `browser.session.close` | Close a session |
| `browser.navigate` | Navigate to a URL |
| `browser.click` | Click an element by CSS / text / role / test_id |
| `browser.fill` | Fill an input field |
| `browser.screenshot` | Capture a PNG screenshot, returned as base64 |
| `browser.snapshot` | URL + title + visible-text-summary snapshot |
| `browser.events.drain` | Return and clear console / page error / failed response events |

Schema for every tool is published by `Prismatic.MCP.Tools.Browser.list_tools/0`. A typical MCP client discovers them via `tools/list` and calls them via `tools/call`.

### Example MCP `tools/call`

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "tools/call",
  "params": {
    "name": "browser.session.open",
    "arguments": {"headless": true, "viewport_width": 1280, "viewport_height": 720}
  }
}
```

Response:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "result": {
    "success": true,
    "tool": "browser.session.open",
    "data": {"session_id": "session_1"},
    "metadata": {
      "duration_ms": 412.3,
      "timestamp": "2026-05-01T18:24:13Z",
      "driver": "Prismatic.MCP.Tools.Browser.Drivers.PrismaticBrowser"
    }
  }
}
```

### Targets

Every action that addresses an element accepts a target:

```json
{
  "session_id": "session_1",
  "strategy": "role",
  "value": "link",
  "role_name": "Vyzkouset Zdarma"
}
```

Strategies: `css`, `text`, `role`, `test_id`. The `role_name` field is optional and only used with `role`.

## Default driver

`Prismatic.MCP.Tools.Browser.Drivers.PrismaticBrowser` is the default. It:

1. Lazily starts the `PrismaticBrowser.Adapters.Playwright` GenServer if needed.
2. Translates MCP target maps to `PrismaticBrowser.Types.Target` structs.
3. Forwards calls to the existing JSON-RPC bridge in `apps/prismatic_browser/priv/playwright_bridge/index.js`.

There is no compile-time dependency: `prismatic_mcp` does not list `prismatic_browser` in its umbrella deps. Resolution happens via `Code.ensure_loaded?/1` and `apply/3` at runtime. If `prismatic_browser` is not in the running release, the tools return `{:error, %{"code" => ..., "message" => "driver_unavailable"}}` instead of crashing.

## Plugging in Atlas GPT Browser

Atlas does not have an Elixir SDK. Wire it in by writing a thin driver that speaks Atlas's HTTP / MCP / CDP transport and implements the `Driver` behaviour.

### 1. Implement the behaviour

```elixir
defmodule MyApp.AtlasBrowserDriver do
  @behaviour Prismatic.MCP.Tools.Browser.Driver

  @impl true
  def open_session(opts) do
    # POST {atlas_endpoint}/sessions with opts
    # return {:ok, session_id} on 200
  end

  @impl true
  def navigate(session_id, url), do: ...

  @impl true
  def click(session_id, target), do: ...

  @impl true
  def fill(session_id, target, text), do: ...

  @impl true
  def screenshot(session_id, opts), do: ...

  @impl true
  def snapshot(session_id), do: ...

  @impl true
  def drain_events(session_id), do: ...

  @impl true
  def close_session(session_id), do: ...
end
```

### 2. Configure

```elixir
# config/runtime.exs (or environment-specific)
config :prismatic_mcp,
  browser_driver: MyApp.AtlasBrowserDriver

config :my_app,
  atlas_endpoint: System.fetch_env!("ATLAS_ENDPOINT"),
  atlas_api_key: System.fetch_env!("ATLAS_API_KEY")
```

### 3. Verify

```bash
iex -S mix
iex> Prismatic.MCP.Tools.Browser.execute_tool("browser.session.open", %{"headless" => true})
{:ok, %{"data" => %{"session_id" => "atlas_..."}, ...}}
```

That's it. No changes to `prismatic_mcp` source. Drop-in.

## CDP fallback

If Atlas exposes a Chrome DevTools Protocol endpoint instead of (or in addition to) its MCP API, you can reuse the existing Playwright bridge by setting:

```bash
export PRISMATIC_BROWSER_CDP_URL=http://atlas-host:9222
```

A future enhancement (tracked in [docs/testing/browser-e2e.md](../testing/browser-e2e.md) hardening list) will teach the bridge to call `chromium.connectOverCDP(url)` instead of `chromium.launch()` when this var is set.

## Security

- Tool inputs are JSON-Schema-validated by the MCP server before they reach the handler.
- Targets are typed; arbitrary JavaScript evaluation is **never** exposed as an MCP tool. The default driver's bridge explicitly refuses `page.evaluate`-style calls.
- Sessions are referenced by opaque IDs scoped to the MCP server process.
- The `prismatic_browser` policy guard layer (`PrismaticBrowser.PolicyGuard`) enforces domain allowlists; Atlas drivers should honor an equivalent policy or whitelist before navigating.

## Failure shape

All error responses use this envelope:

```json
{
  "success": false,
  "tool": "browser.click",
  "error": {
    "code": "CLICK_FAILED",
    "message": "..."
  },
  "metadata": {"duration_ms": 12.4, "timestamp": "..."}
}
```

Error codes:

- `INVALID_TOOL` — unknown tool name
- `MISSING_PARAM` — required input missing
- `SESSION_OPEN_FAILED` / `SESSION_CLOSE_FAILED`
- `NAVIGATE_FAILED`, `CLICK_FAILED`, `FILL_FAILED`, `SCREENSHOT_FAILED`, `SNAPSHOT_FAILED`, `DRAIN_FAILED`

## See also

- [docs/testing/browser-e2e.md](../testing/browser-e2e.md) — local runner that uses the same stack
- [docs/architecture/adr/ADR-024-browser-e2e-mcp-integration.md](../architecture/adr/ADR-024-browser-e2e-mcp-integration.md) — design rationale
- `apps/prismatic_mcp/lib/prismatic/mcp/tools/browser.ex` — tool source
- `apps/prismatic_mcp/lib/prismatic/mcp/tools/browser/driver.ex` — behaviour
- `apps/prismatic_browser/lib/prismatic_browser/adapters/playwright.ex` — default backend
