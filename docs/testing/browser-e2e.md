# Browser end-to-end testing

> 🇨🇿 **Proč existuje**: Chceme mít možnost spustit jeden příkaz, který v reálném prohlížeči ověří, že kritické LiveView stránky platformy fungují end-to-end. Žádné simulace, žádné mocky, žádné HTTP fixtures — skutečný Chromium ovládaný přes Playwright.

## Why this exists

The platform already has Wallaby unit/feature tests inside ExUnit, but those run inside the test sandbox with `server: false`. They do not exercise the production-shaped code paths a real browser hits (asset pipeline, real PubSub, JS hooks, MetaMask SES guard). This pipeline complements them with **real browser, real Phoenix, real network, real artifacts**.

| Concern | Wallaby/ExUnit | This pipeline |
|---|---|---|
| Phoenix endpoint | `server: false` (in-process) | `mix phx.server` (port 4000) |
| Browser engine | Chrome via WebDriver | Chromium via Playwright JSON-RPC bridge |
| Asset pipeline | mocked / skipped | full esbuild / tailwind output |
| Failure detection | `assert` | assertions + JS console + page errors + HTTP 5xx |
| Artifacts | screenshots only | screenshots + DOM HTML + console.log + network.jsonl + report.{json,md} |

## Architecture

```
+------------------------+        +-----------------------------+
|  mix prismatic.e2e.    |        |  mix phx.server             |
|  browser               |        |  (Phoenix on :4000)         |
+-----------+------------+        +--------------+--------------+
            |                                    ^
            v                                    | HTTP
+------------------------+                       |
|  Prismatic.E2E.Runner  |-----------------------+
|  (Elixir orchestrator) |
+-----------+------------+
            |
            v
+------------------------+   Erlang Port (packet:4)   +------------------------+
|  PrismaticBrowser.     |  <----- JSON-RPC ------>   |  Node.js bridge        |
|  Adapters.Playwright   |                            |  priv/playwright_      |
|  (GenServer)           |                            |  bridge/index.js       |
+------------------------+                            +-----------+------------+
                                                                  |
                                                                  v
                                                            +-----------+
                                                            | Chromium  |
                                                            +-----------+
```

The runner is engine-agnostic. The adapter is the only Playwright-specific piece. To plug in Atlas GPT Browser (or any CDP/MCP browser backend) see [docs/mcp/browser-integration.md](../mcp/browser-integration.md).

## One-time setup

```bash
just e2e-browser-setup
```

That recipe runs:

```bash
cd apps/prismatic_browser/priv/playwright_bridge
npm install
npx playwright install chromium
```

Requirements verified by the recipe:

- Node.js 24.x (pinned via `.tool-versions`)
- Internet access for the Chromium download (~150 MB)

## Usage

Start the Phoenix dev server in one terminal:

```bash
mix phx.server     # serves http://localhost:4000
```

Then in another terminal:

```bash
# All built-in scenarios
just e2e-browser

# Or directly
mix prismatic.e2e.browser

# Headed mode (visible browser window)
just e2e-browser-headed

# Single scenario
mix prismatic.e2e.browser --scenario=health_check
mix prismatic.e2e.browser --scenario=corporate_dd_landing

# Custom base URL (e.g., staging)
mix prismatic.e2e.browser --base-url=https://staging.example.com
```

## Environment variables

| Var | Default | Effect |
|---|---|---|
| `PRISMATIC_BROWSER_BASE_URL` | `http://localhost:4000` | Phoenix endpoint to test |
| `PRISMATIC_BROWSER_HEADLESS` | `true` | `false` / `0` opens a visible window |
| `PRISMATIC_BROWSER_MODE` | `playwright` | `playwright` (launch fresh Chromium), `cdp` (attach to existing CDP endpoint at `PRISMATIC_BROWSER_CDP_URL`), or `mcp` (delegate to a Browser-MCP-compatible driver configured separately) |
| `PRISMATIC_BROWSER_CDP_URL` | (none) | Chrome DevTools Protocol endpoint when `PRISMATIC_BROWSER_MODE=cdp`, e.g. `http://localhost:9222` |
| `PRISMATIC_BROWSER_TRACING` | `false` | `true` / `1` enables Playwright tracing (artifacts → `tmp/e2e/browser/<run_id>/traces/`) |
| `PRISMATIC_E2E_ARTIFACT_DIR` | `tmp/e2e/browser` | Artifact root |

## Built-in scenarios

| Name | Module | Purpose |
|---|---|---|
| `health_check` | `PrismaticBrowser.E2E.Scenarios.HealthCheck` | Pure HTTP `GET /health`, asserts 200 |
| `corporate_dd_landing` | `PrismaticBrowser.E2E.Scenarios.CorporateDdLanding` | Drives `/corporate-dd` LiveView, asserts `<h1>` text + CTA + zero JS errors |
| `cfo_demo_wedge` | `PrismaticBrowser.E2E.Scenarios.CfoDemoWedge` | Drives `/cfo-demo/cyber-risk/new` (mount path) + [klientský případ] sample UUID, asserts form renders, no 5xx, no console errors |

## Artifacts

After each run, evidence lives at:

```
tmp/e2e/browser/<run_id>/
  screenshots/
    corporate_dd_landing.png
  corporate_dd_landing.dom.html
  corporate_dd_landing.console.log
  corporate_dd_landing.network.jsonl
  corporate_dd_landing.page_errors.jsonl
  report.json
  report.md
```

`report.md` is a human-readable summary you can paste into a PR. `report.json` is machine-readable and stable enough for CI to parse.

## Failure semantics

The Mix task exits non-zero if any of these conditions hold:

1. The base URL is unreachable.
2. Any scenario returns `{:error, _}`.
3. Any assertion fails.
4. Any JS `console.error(...)` was logged.
5. Any uncaught page exception was raised.
6. Any HTTP response has status >= 500.

This matches the doctrine pillars **ZERO** (zero error runtime) and **NCLB** (no claim left behind — a green run means no hidden 5xx).

## Adding a new scenario

```elixir
# apps/prismatic_browser/lib/prismatic_browser/e2e/scenarios/my_flow.ex
defmodule PrismaticBrowser.E2E.Scenarios.MyFlow do
  @behaviour PrismaticBrowser.E2E.Scenario

  alias PrismaticBrowser.Adapters.Playwright, as: PWAdapter
  alias PrismaticBrowser.Types.Target

  @impl true
  def name, do: "my_flow"

  @impl true
  def description, do: "Drive /my/path and assert X"

  @impl true
  def run(%{base_url: base, driver: PWAdapter}, _opts) do
    {:ok, sid} = PWAdapter.new_session(headless: true)

    try do
      {:ok, _} = PWAdapter.goto(sid, base <> "/my/path")
      {:ok, target} = Target.new(%{strategy: :css, value: "h1"})
      {:ok, _} = PWAdapter.wait_for(sid, target, 5_000)
      {:ok, events} = PWAdapter.drain_events(sid)

      {:ok,
       %{
         url: base <> "/my/path",
         assertions: [%{ok: true, label: "page rendered", detail: nil}],
         console: events["console"],
         page_errors: events["page_errors"],
         failed_responses: events["failed_responses"]
       }}
    after
      PWAdapter.close_session(sid)
    end
  end
end
```

Register the scenario in `Mix.Tasks.Prismatic.E2e.Browser` under `@scenario_registry`.

## CI

GitHub Actions snippet (not yet enabled by default):

```yaml
e2e-browser:
  runs-on: ubuntu-latest
  steps:
    - uses: actions/checkout@v4
    - uses: erlef/setup-beam@v1
      with:
        otp-version: '27'
        elixir-version: '1.17'
    - uses: actions/setup-node@v4
      with:
        node-version: '24'
    - run: mix deps.get && mix compile
    - run: just e2e-browser-setup
    - run: |
        mix phx.server &
        SERVER_PID=$!
        sleep 8
        mix prismatic.e2e.browser
        kill $SERVER_PID
    - uses: actions/upload-artifact@v4
      if: always()
      with:
        name: e2e-browser-artifacts
        path: tmp/e2e/browser/
```

## Known limitations

1. **Chromium only.** Firefox/WebKit can be added trivially (Playwright supports them) but are not wired in yet.
2. **Single browser process.** The bridge spawns one Chromium per `Playwright` GenServer; sessions inside it are isolated `BrowserContext` objects.
3. **No Phoenix auto-start.** The runner expects you to have `mix phx.server` running; it does *not* manage the Phoenix lifecycle. This is intentional — local devs already have a server up; CI starts one explicitly. A `--start-server` flag is a candidate enhancement.
4. **No video / trace.zip.** Screenshot + DOM + console + network is enough for ~95 % of debugging. Playwright's `tracing.start()` can be wired into the bridge in a follow-up.

## Next hardening steps

1. Wire `--start-server` so the task can boot Phoenix itself when needed.
2. Add Playwright `tracing.start()` / `tracing.stop()` to the bridge so traces drop into `tmp/e2e/browser/<run_id>/traces/`.
3. Extend `cfo_demo_wedge` from mount-only smoke to a full form-submit scenario covering the PrismaticDd assessment pipeline (fill company/domain → submit → assert redirect → assert score panel).
4. Auto-seed the [klientský případ] sample case in `MIX_ENV=test` so the [klientský případ] UUID step passes without requiring `mix prismatic.dd.persist_case` to be run beforehand.
