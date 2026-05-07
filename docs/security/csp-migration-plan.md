# CSP migration plan — phased path to strict nonce-only enforcement

**Owner**: web platform · **Pillars**: SEAL, FLLM · **Last updated**: 2026-05-05

This is the canonical roadmap for tightening the Prismatic page CSP. Each phase is independently shippable and reversible. Phases 1 and the architecture for 2 are in `main`; the per-template work and the Alpine swap are still TODO.

## Why we phase it

Phoenix LiveView has ~26 `*_live.html.heex` templates with inline `<script>` blocks (Chart.js init, D3 bootstraps, page-specific glue). Per CSP3, the moment a `'nonce-...'` source appears in `script-src` modern browsers **ignore** `'unsafe-inline'` even if it is also listed. So we cannot flip the nonce switch in CSP until every inline script in the codebase carries `nonce={@csp_nonce}`. Doing it in one big-bang would silently break every chart, every D3 graph, every per-page hook.

## Phase 1 — Nonce infrastructure (DONE in `main`)

- [x] `PrismaticWeb.Plugs.CSPNonce` generates a 144-bit base64url nonce per request and assigns it to both `conn.assigns[:csp_nonce]` and `conn.private[:csp_nonce]`.
- [x] Plug wired in `endpoint.ex` immediately before `Plugs.SecurityHeaders`.
- [x] `ContentSecurityPolicy.generate_csp_header/1` accepts an optional nonce parameter (currently ignored — see Phase 2 flip).
- [x] `SecurityHeaders.call/2` reads the nonce from `conn.assigns` and threads it through.
- [x] `root.html.heex`, `landing.html.heex` inline `<script>` and `<style>` blocks carry `nonce={assigns[:csp_nonce]}`.
- [x] Doctrine: SEAL pillar still passes; the `'unsafe-inline'` and `'unsafe-eval'` directives are unchanged from before, so no runtime regression.

**Acceptance**: `curl -sI http://localhost:4000/ | grep content-security-policy` shows the same directives as before Phase 1; the page loads identically. Inline `<script nonce=...>` attributes are present in HTML output but the browser does not yet enforce them.

## Phase 2 — Migrate inline scripts and flip nonce enforcement

For each of the 26 templates listed by:

```bash
grep -rln "<script>" apps/prismatic_web/lib/prismatic_web/live/ apps/prismatic_web/lib/prismatic_web/components/ \
  | grep -v "/security/\|/csp_nonce" \
  | sort -u
```

per-template checklist:

1. Add `nonce={@csp_nonce}` to every inline `<script>` and `<style>` opening tag.
2. Ensure the live_session for the route configures nonce propagation:

   ```elixir
   live_session :name,
     csp_nonce_assign_key: %{img: :csp_nonce, style: :csp_nonce, script: :csp_nonce},
     # … existing on_mount, layout, etc.
   ```
3. Verify the LiveView's `mount/3` does not strip `:csp_nonce` from socket assigns.
4. Manually load the route, open DevTools → Console, confirm zero `Refused to execute inline script` violations.

When all 26 templates are green, flip the global switch in **one** commit:

- `ContentSecurityPolicy.@default_config[:script_sources]`: drop `"'unsafe-inline'"`.
- `ContentSecurityPolicy.build_csp_header/2`: append `nonce_source(nonce)` (the helper was deleted at the end of Phase 1; restore from the Phase 1 diff).
- `SecurityHeaders.fallback_csp_header/1`: drop `'unsafe-inline'`, splice `'nonce-#{nonce}'`.
- Add a regression test that fetches `/`, parses CSP, asserts `'nonce-' in script-src` and `'unsafe-inline' not in script-src`.

After this commit, **any** inline `<script>` without a nonce will be blocked by Chromium-based browsers. CI must be configured to fail if the per-template checklist regresses.

## Phase 3 — Alpine.js → CSP build, drop `'unsafe-eval'`

`'unsafe-eval'` exists exclusively because the standard Alpine bundle compiles `x-data` / `x-on` / `x-show` expressions via the `Function` constructor. The `@alpinejs/csp` build replaces the compiler with a safe interpreter at the cost of forbidding inline function expressions; named components must be registered via `Alpine.data('name', factory)`.

Audit:

```bash
grep -rh 'x-data="[a-zA-Z][a-zA-Z0-9_]*()"' apps/prismatic_web/lib/prismatic_web/ | sort -u
```

At time of writing (2026-05-05):

| `x-data` reference | `Alpine.data/2` registered? |
|--------------------|-----------------------------|
| `academyDashboard()` | ✅ `assets/js/academy_dashboard.js:10` |
| `interconnectionMiniGraph()` | ✅ `assets/js/academy_dashboard.js:308` |
| `topicFilter()` | ✅ `assets/js/academy_components.js:283` |
| `skillsDashboard()` | ❌ — must be added before Phase 3 |
| `systemMonitoring()` | ❌ — must be added before Phase 3 |
| `transcendenceControl()` | ❌ — must be added before Phase 3 |

Steps:

1. `cd apps/prismatic_web/assets && npm install @alpinejs/csp`.
2. In `assets/js/app.js`, swap `import Alpine from 'alpinejs'` → `import Alpine from '@alpinejs/csp'`.
3. Register the three missing components via `Alpine.data(...)` next to their existing siblings.
4. Smoke-test every route that uses inline `x-on:click`, `x-show`, etc. The CSP build accepts only a restricted expression grammar (member access, basic arithmetic, comparisons); anything richer must move into a registered method.
5. Drop `"'unsafe-eval'"` from `ContentSecurityPolicy.@default_config[:script_sources]` and the fallback header.
6. Add a regression test asserting `'unsafe-eval'` is **not** in the response CSP.

## Phase 4 — `frame-src`, `connect-src` tightening (later)

Out of scope for this document. Track in `apps/prismatic_web/test/prismatic_web/security/csp_header_regression_test.exs` once the higher-impact phases are done.

## Non-goals

- **Silencing the MetaMask `lockdown-install.js` "eval blocked" warning** — see [csp-metamask-ses-warning.md](./csp-metamask-ses-warning.md). That warning is generated by an extension content script running under the extension's own CSP and is unfixable from the page side.
- **Removing `style-src 'unsafe-inline'`** — Tailwind/Flowbite generate inline `style="..."` attributes that are practically impossible to nonce-tag. The risk profile of `style-src 'unsafe-inline'` is materially lower than the script-side equivalent (no script execution, only style injection), and the CSP3 spec keeps `'unsafe-inline'` permissive on the style side specifically for this reason.

## Verifying the current state

```bash
# Headers
curl -sI http://localhost:4000/ | grep -i content-security-policy

# Inline-script audit (target = 0 after Phase 2)
grep -rln "<script>" apps/prismatic_web/lib/prismatic_web/ \
  | grep -v "/security/\|/csp_nonce" | wc -l

# Alpine eval-dependent expression count (target = 0 after Phase 3)
grep -rho 'x-data="[a-zA-Z][a-zA-Z0-9_]*()"' apps/prismatic_web/lib/prismatic_web/ | sort -u | wc -l
```
