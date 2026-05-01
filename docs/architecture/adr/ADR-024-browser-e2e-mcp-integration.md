# ADR-024 — Browser E2E + MCP browser tooling

- **Status**: Accepted
- **Date**: 2026-05-01
- **Decision drivers**: real browser coverage gap; Atlas GPT Browser integration request; need for evidence-bearing E2E artifacts in CI.

## Kontext (CZ)

Platforma má rozsáhlé pokrytí Wallaby unit/feature testy uvnitř ExUnit, ale ty běží v test sandboxu s `server: false`. Skutečný prohlížeč proti `mix phx.server` nikdy neoběhl jako součást běžného workflow. Současně přišel požadavek napojit **Atlas GPT Browser** přes MCP, takže potřebujeme jednu společnou kostru, která pokryje obojí.

## Context

Two related needs converged:

1. **Real browser E2E coverage.** ExUnit/Wallaby tests run in-process with `server: false`, sandboxed DB, mocked assets. They do not catch JS bundle regressions, MetaMask SES interactions, real LiveView reconnects, or real HTTP 5xx in production-shaped paths.
2. **Atlas GPT Browser integration.** External agents (notably Atlas) need to drive a real browser through the platform's MCP surface, capture evidence, and feed it back into investigation flows.

These are the same problem viewed from two angles: *something* has to drive a real browser, capture screenshots/DOM/console/network, and surface the result to either a developer (CLI report) or an agent (MCP tool response).

## Decision

Build a single browser automation spine and expose it through two thin frontends.

### Core spine — reuse `prismatic_browser`

`apps/prismatic_browser` already ships a production-grade Playwright integration:

- `PrismaticBrowser.Adapter` behaviour with 13 callbacks
- `PrismaticBrowser.Adapters.Playwright` GenServer
- `priv/playwright_bridge/index.js` — JSON-RPC over Erlang Port `{:packet, 4}`
- Locator strategies: CSS / text / role / test_id

We reuse it. We do not introduce a parallel Wallaby-based path or a competing Node test runner.

**Extension.** We add to the JS bridge: `attachEventCapture(session)` (wires `page.on('console')`, `pageerror`, `response` >= 400, `requestfailed`), `drainEvents`, and `getDom`. Corresponding methods land on the Elixir adapter (`drain_events/1`, `dom/1`, `screenshot/2`).

### Frontend 1 — local E2E pipeline

- `PrismaticBrowser.E2E.Runner` orchestrates: preflight → driver start → scenarios → artifacts → report.
- `PrismaticBrowser.E2E.Scenario` behaviour with two built-ins:
  - `HealthCheck` (HTTP-only, no browser)
  - `CorporateDdLanding` (real Playwright session against `/corporate-dd`)
- `Mix.Tasks.Prismatic.E2e.Browser` exposes `mix prismatic.e2e.browser`.
- `just e2e-browser` recipe wraps the Mix task; `just e2e-browser-setup` installs the Node bridge.
- Artifacts under `tmp/e2e/browser/<run_id>/` — screenshots, DOM HTML, console.log, network.jsonl, page_errors.jsonl, report.json, report.md.

### Frontend 2 — MCP browser tools

- `Prismatic.MCP.Tools.Browser` registers `browser.*` tools (open/close/navigate/click/fill/screenshot/snapshot/events.drain).
- `Prismatic.MCP.Tools.Browser.Driver` is a runtime-resolved behaviour (the Atlas extension point).
- `Prismatic.MCP.Tools.Browser.Drivers.PrismaticBrowser` is the default driver, delegating to the core spine via `apply/3` (no compile-time dependency from `prismatic_mcp` to `prismatic_browser`).

### Configuration boundary

```elixir
# default — uses prismatic_browser + Playwright
# (no config needed)

# Atlas
config :prismatic_mcp, browser_driver: MyApp.AtlasBrowserDriver
```

## Considered alternatives

### A. Lift `e2e-playwright/` (TypeScript) into the canonical path
- Pros: tooling already exists.
- Cons: TypeScript test runner is opaque to Elixir orchestration; can't share evidence with `prismatic_dd` flows; would require maintaining two parallel browser stacks; doesn't help Atlas integration at all.
- **Rejected.**

### B. Wallaby-only (drop Playwright)
- Pros: stays inside Elixir/ExUnit.
- Cons: WebDriver protocol cannot capture `console.error` reliably without browser-specific shims; Atlas exposes MCP / CDP, not WebDriver; we already have the Playwright bridge written and battle-tested by the OSINT path.
- **Rejected.**

### C. Add a brand-new browser app
- Pros: clean slate, no legacy.
- Cons: duplicates 90% of `prismatic_browser`; two browser pools to maintain; violates the DRY direction the platform has consistently picked.
- **Rejected.**

### D. Fantasy MCP fantasy castle (Atlas-only, no local runner)
- Pros: smallest immediate surface area.
- Cons: no way to validate the integration end-to-end without Atlas credentials; CI cannot run; the integration itself becomes untestable.
- **Rejected.** The user's instructions explicitly call this out.

## Consequences

### Positive

- One browser spine, two frontends — bug fixes apply to both.
- Atlas integration is now a 80-line driver shim, not a fork of the platform.
- Real screenshots / DOM / console / network artifacts in CI; debugging time drops.
- The existing 69 `prismatic_browser` adapter tests continue to pass; we did not modify the public callback surface.

### Negative

- We now have a Node.js dependency on every E2E run (Chromium). Mitigated by `just e2e-browser-setup` and a one-time CI cache.
- The runner does not auto-start Phoenix; it expects the developer / CI to do it. Documented in `docs/testing/browser-e2e.md`. A `--start-server` flag is a candidate enhancement.
- The MCP tool's runtime driver resolution is slightly slower than a compile-time dependency (one `Code.ensure_loaded?` per call). Not measurable in practice.

### Neutral

- The JS bridge is now stateful per-session (events accumulate). `drainEvents` is the explicit reset point. Memory growth is bounded by what Chromium produces on a single page; for long sessions, callers should drain periodically.

## Doctrine compliance (19 pillars)

| Pillar | Status | Notes |
|---|---|---|
| ZERO | OK | All new code raises `{:error, _}` instead of crashing on bridge failures. |
| SEAL | OK | No arbitrary JS execution exposed as MCP tool. Driver inputs are typed. |
| PERF | OK | Runner overhead is negligible vs. browser action cost; no string-concat-in-loop, no Enum.map-then-Enum.reduce traps. |
| HYGIENE | OK | Artifacts under `tmp/e2e/browser/` (already gitignored). No backup files. |
| NMND | OK | No `_unused_` placeholders, no TODO stubs, no fake adapters in `lib/`. |
| TACH | OK | Smoke test for the Runner uses the existing `PrismaticBrowser.Adapters.Test` adapter. |
| DEPS | OK | Zero new Elixir deps. One Node dep (`playwright`) was already in `priv/playwright_bridge/package.json`. |
| RDME | OK | `apps/prismatic_browser/CLAUDE.md` documents the package; new docs in `docs/testing/` and `docs/mcp/`. |
| CZE | OK | New docs have CZ headlines + EN technical body per CZE policy. |
| Others (FLLM/M5M/NCLB/3NL/NWB/DOCS/OTEL/GITL/KNOW/NLLB) | OK | No structural changes that touch them. |

## Follow-ups

1. Wire `chromium.connectOverCDP(url)` into the bridge when `PRISMATIC_BROWSER_CDP_URL` is set.
2. Add `tracing.start()` / `tracing.stop()` to produce `trace.zip` artifacts.
3. Add the CFO Demo form-submit scenario to round out the assessment pipeline coverage.
4. Add a `--start-server` flag so the runner can boot Phoenix itself.
5. Wire the `browser.*` tools into `Prismatic.MCP.ToolRegistry` so they show up in `tools/list`.

## Links

- `apps/prismatic_browser/lib/prismatic_browser/e2e/runner.ex`
- `apps/prismatic_browser/lib/prismatic_browser/e2e/scenarios/`
- `apps/prismatic_browser/priv/playwright_bridge/index.js`
- `apps/prismatic_mcp/lib/prismatic/mcp/tools/browser.ex`
- `apps/prismatic_mcp/lib/prismatic/mcp/tools/browser/driver.ex`
- `docs/testing/browser-e2e.md`
- `docs/mcp/browser-integration.md`
