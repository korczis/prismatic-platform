---
name: route-test
description: Playwright end-to-end route/UI testing for Phoenix LiveView pages — auth flows, navigation, console errors, visual checks. Load when a route or LiveView page needs a browser-level test, not a unit test.
argument-hint: [SUITE] [--headed | --ui]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write
version: 2.0.0
category: quality-assurance
---

<command-name>route-test</command-name>

# /route-test — Playwright Route & UI Testing

Renamed from `route_test` (directory names may not contain underscores). Two real, independent
Playwright surfaces exist in this repo — use the one that matches the task:

1. **`e2e-playwright/`** — the primary suite: fixtures + page objects + spec files organized by
   domain (auth, navigation, console, user-journey, dashboards, dd, ai-drift, ...). This is what
   "add a route test" means by default.
2. **`apps/prismatic_browser/priv/playwright_bridge/`** — an Elixir-driven bridge (`mix
   prismatic.e2e.browser`) for scripted browser scenarios invoked from `just`. Use it when the
   scenario needs to be composed from Elixir/Mix rather than a standalone `.spec.ts` file.

---

## Suite 1: `e2e-playwright/` (standalone Playwright project)

```bash
cd e2e-playwright
npm install && npx playwright install        # one-time setup
npm test                                      # full suite
npm run test:headed                           # visible browser, local debugging
npm run test:ui                               # interactive Playwright UI mode
npm run test:auth                             # tests/auth/ only
npm run test:console                          # tests/console/ (JS/console error checks)
npm run test:journey                          # tests/user-journey/
npm run test:navbar                           # tests/navigation/navbar.spec.ts
npm run codegen                               # record a new test by clicking through the app
npm run report                                # open the last HTML report
```

Structure: `fixtures/test-data.ts` + `fixtures/page-objects.ts` hold shared selectors/page models;
`tests/<domain>/*.spec.ts` hold the specs. Some suites need a specific server port — check the
`PLAYWRIGHT_BASE_URL` env var used by that suite's npm script (e.g. `test:ai-drift` and
`test:control-tower` target non-default ports) before assuming `localhost:4000`.

**Adding a new route test**: put the spec under `tests/<domain>/`, reuse an existing page object
where one exists, add fixtures to `test-data.ts` instead of hardcoding selectors inline, and run it
headed once (`npx playwright test <file> --headed`) before trusting a headless green run.

---

## Suite 2: Elixir-driven bridge (`mix prismatic.e2e.browser`)

```bash
just e2e-browser-setup            # one-time: npm install + playwright install chromium in the bridge dir
just e2e-browser                  # run scripted scenarios against a running Phoenix server (:4000)
just e2e-browser-headed           # same, visible browser window
```

Requires a running Phoenix server on the target port — this suite drives the browser but does not
boot the app itself.

---

## Choosing between them

| Need | Use |
|------|-----|
| New LiveView page/route needs a browser-level regression test | `e2e-playwright/` |
| Auth flow, navigation, console-error, or visual check | `e2e-playwright/` (matching npm script) |
| A scenario expressed as Elixir/Mix orchestration, not a `.spec.ts` file | `mix prismatic.e2e.browser` via `just e2e-browser*` |

## Rules

- Every new user-facing route needs at minimum one `e2e-playwright` spec exercising it — do not
  ship a route with zero browser coverage.
- Run new/changed specs headed at least once before declaring them done; headless-only runs hide
  layout and timing issues that headed catches.
- Don't invent npm scripts — check `e2e-playwright/package.json` `scripts` before assuming one
  exists; add a new script there rather than a one-off `npx playwright test` incantation if the
  suite will be run again.
