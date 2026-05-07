# LiveView Navigation Architecture

**Version**: 1.0.0 (2026-05-07)
**Authority**: Prismatic Web — `apps/prismatic_web`
**Status**: Active (enforced by tests in `apps/prismatic_web/test/prismatic_web/nav_test.exs`)

---

## 🇨🇿 Manažerské shrnutí

Phoenix LiveView má dvě navigační primitivy: měkký `navigate=` (přechod přes WebSocket
bez přenačtení stránky) a tvrdý `href=` (klasická HTTP navigace). `navigate=` funguje
**jen mezi stránkami, které sdílejí stejnou `live_session`**. Pokud LiveView zjistí,
že cílová cesta patří do jiné `live_session`, vyhodí runtime varování a stejně provede
plné přenačtení — což je horší ze všech variant: jak ošklivé varování v logu, tak
přerušený socket, tak ztráta SPA chování.

Naše umbrella aplikace má **10 různých `live_session` bloků** (landing, platform_pages,
cer_public, public_tools, osint_public, demo, cfo_demo, monitoring, hub, dev_tools).
Sdílení `<.link navigate=>` mezi nimi tedy generuje varování. Tento dokument popisuje
**jediný správný způsob** navigace: použití komponenty `PrismaticWeb.Nav.smart_link/1`,
která automaticky volí mezi `navigate=` a `href=` podle toho, zda zdrojová a cílová
live_session jsou shodné. Bez další kognitivní zátěže pro vývojáře.

---

## Why this matters

Phoenix LiveView's runtime emits the warning:

> `[warning] navigate event to "..." failed because you are redirecting across live_sessions. A full page reload will be performed instead`

every time a user clicks a `<.link navigate={...}>` whose target lives in a *different* `live_session` than the source. The warning is benign but signals a real problem: the developer expected an SPA-style soft transition (no reload, persistent socket, snappy UX) and got a hard reload. The user notices the flicker, the socket disconnects, and any in-page state (form drafts, scroll position) is lost.

The warning is **not** a Phoenix bug. It is the runtime telling us: *your routing topology disagrees with your link semantics, please reconcile them.*

## The fix in one sentence

Use **`<Nav.smart_link from={@live_session} navigate={...}>`** instead of `<.link navigate={...}>` in any component that may be rendered across more than one live_session, or whose links may target a different live_session.

`PrismaticWeb.Nav` owns a compile-time `path → live_session` map and emits:

| Source vs target session | Renders as |
|--------------------------|------------|
| Same session             | `<.link navigate>` (LiveView soft transition) |
| Different session        | `<.link href>` (clean full reload, **no warning**) |
| External URL (`https://`, `mailto:`)  | `<a href>` |
| In-page anchor (`#foo`)              | `<a href>` |
| Explicit `href={...}` or `patch={...}` | unchanged from `<.link>` |

## Live session inventory

Source: `apps/prismatic_web/lib/prismatic_web/router.ex` (10 `live_session` blocks).

| Name | Pipeline | Root layout | Inner layout | Auth | Notes |
|------|----------|-------------|--------------|------|-------|
| `:landing` | `:browser` | `Layouts.landing` | (none) | public | Marketing pages, custom dark theme |
| `:platform_pages` | `:browser` | `Layouts.root` | (none) | public | `/blog`, `/glossary`, `/developers`, `/sdk` |
| `:cer_public` | `:browser` | `Layouts.root` | `Layouts.app` | public | `/cer/*` (CER dashboard) |
| `:public_tools` | `:browser` | `Layouts.root` | `Layouts.app` | public | `/investigate` (Golden Path) |
| `:osint_public` | `:secure_browser` | `Layouts.root` | `Layouts.app` | public + rate-limit | `/osint/demo`, `/osint/public/email`, `/osint/tools` |
| `:demo` | `:secure_browser` | `Layouts.root` | `Layouts.app` | public | Demo hub |
| `:cfo_demo` | `:secure_browser` | `Layouts.root` | `Layouts.app` | public | CFO demo |
| `:monitoring` | `:secure_authenticated_browser` | inherited | `Layouts.app` | auth | `/monitoring/*` (2 routes) |
| `:hub` | `:secure_authenticated_browser` | inherited | `Layouts.app` | auth | All `/hub/*`, `/admin/*` (1000+ routes) |
| `:dev_tools` | `:browser` (dev only) | inherited | `Layouts.app` | dev only | `/dev/*` |

A click from `/` (in `:landing`) to `/blog` (in `:platform_pages`) crosses sessions — that is a cross-session navigate.

## Allowed navigation methods

| Situation | Use |
|-----------|-----|
| Inside the same LiveView (URL change, no remount) | `<Nav.smart_link patch={...} ...>` or `<.link patch={...}>` |
| Same `live_session`, different LiveView | `<Nav.smart_link navigate={...} from={@live_session}>` (becomes `<.link navigate>`) |
| Different `live_session` (intentional full reload) | `<Nav.smart_link navigate={...} from={@live_session}>` (becomes `<.link href>`) — **same call site, the helper handles it** |
| External URL / `mailto:` / `tel:` | `<Nav.smart_link navigate={url} ...>` (auto-detected) — or plain `<a href>` is fine |
| In-page anchor (`#section`) | `<a href="#section">` (or `<Nav.smart_link>` with the anchor — also fine) |

**Rule of thumb**: use `<Nav.smart_link from={@live_session} navigate={path}>` for every internal target, and let the helper pick the right primitive. You don't need to know which session the target belongs to.

> ⚠️ **`@live_session` vs `assigns[:live_session]`**: Top-level LiveView templates can use `@live_session` directly because `mount/3` (or the `LiveSessionHook`) sets that assign. **Private function components** (`defp my_card(assigns) do ~H"...")` get their own scoped assigns map containing only their declared `attr` slots — they will raise `KeyError` on `@live_session`. Inside such helpers, either:
>
>   1. **Hard-code** the source: `from={:landing}` if the helper is only ever rendered from one session (e.g. landing-page-private cards), **or**
>   2. **Add a passthrough attr**: `attr :live_session, :atom, default: nil` and read `@live_session` (now safe), **or**
>   3. **Read defensively**: `from={assigns[:live_session]}` — returns `nil` for missing key, which downgrades to `href` (the safe option). Use this when the helper is rendered from many sessions and you don't want to thread an attr through every call site (e.g. shared navbar).

## How `:live_session` reaches `@live_session`

Each `live_session` declaration in `router.ex` includes a tagged `LiveSessionHook`:

```elixir
live_session :landing,
  root_layout: {PrismaticWeb.Layouts, :landing},
  on_mount: [
    PrismaticWeb.LocaleHook,
    PrismaticWeb.SocialMetaHook,
    {PrismaticWeb.LiveSessionHook, :landing}     # ← this line
  ] do
  live "/", Landing.DecisionLandingLive, :index
  ...
end
```

`PrismaticWeb.LiveSessionHook.on_mount/4` assigns `:live_session` to the socket. The
landing root layout then forwards it to the navbar:

```heex
<.main_navbar
  current_user={Map.get(assigns, :current_user)}
  live_session={Map.get(assigns, :live_session)}
  ...
/>
```

Inside the navbar (and inside any LiveView template that links to other pages),
`<Nav.smart_link>` reads `from={@live_session}` and decides per-link whether to emit
`navigate` or `href`.

## Anti-patterns (do not do)

```heex
<%!-- ❌ BAD: hard-coded navigate to a cross-session route. Triggers the warning. --%>
<.link navigate={~p"/hub/dd/cases"}>Cases</.link>

<%!-- ❌ BAD: <a href> to an INTERNAL same-session route. Loses SPA transition. --%>
<a href={~p"/decisions"}>Decisions</a>

<%!-- ❌ BAD: <.link navigate=> with String.to_atom on user input → ZERO doctrine breach. --%>
<.link navigate={~p"/#{String.to_atom(slug)}"}>X</.link>
```

```heex
<%!-- ✅ GOOD: smart_link decides per-link. --%>
<Nav.smart_link from={@live_session} navigate={~p"/hub/dd/cases"}>Cases</Nav.smart_link>
<Nav.smart_link from={@live_session} navigate={~p"/decisions"}>Decisions</Nav.smart_link>

<%!-- ✅ GOOD: explicit href when full reload is intentional (e.g. logout). --%>
<.link href={~p"/users/log_out"} method="delete">Log out</.link>
```

## Adding a new `live_session`

When you add a new `live_session :foo`:

1. Add it to `apps/prismatic_web/lib/prismatic_web/router.ex` with the standard
   `on_mount` triple including `{PrismaticWeb.LiveSessionHook, :foo}`.
2. Open `apps/prismatic_web/lib/prismatic_web/nav.ex` and add the route prefix or
   exact paths to the `@exact_paths` / `@prefix_paths` map. Pick the most-specific
   path-key that uniquely identifies the session.
3. Add the new mappings to `apps/prismatic_web/test/prismatic_web/nav_test.exs`
   (`session_for/1` cases). The test will fail if the map and the router disagree.
4. If your new session shares all attributes (pipeline, layout, on_mount) with an
   existing session, **prefer merging** instead of declaring a new session.

## Adding a new internal link in a shared component

```heex
<Nav.smart_link
  from={@live_session}
  navigate={~p"/some/path"}
  class="text-blue-500 hover:text-blue-700"
  data-test="some-link"
>
  Link text
</Nav.smart_link>
```

Pass `from={@live_session}` always — even when you "know" both sides are in the same
session. The helper still emits `<.link navigate>` and the assign is cheap. If you
forget `from`, the helper falls back to `<.link href>` (safe — no warning, just
slower).

## Regression tests

Three test surfaces protect this architecture:

1. **`apps/prismatic_web/test/prismatic_web/nav_test.exs`** — `session_for/1`,
   `same_session?/2`, `external?/1`, `anchor?/1`, `smart_link/1` rendering modes.
2. **`apps/prismatic_web/test/prismatic_web/live/landing/decision_landing_live_test.exs`**
   *cross-session navigation safety* describe block — asserts that landing-page
   module cards to other sessions render as `<a href>` (not `data-phx-link="redirect"`)
   and that same-session cards keep `navigate=`.
3. **`apps/prismatic_web/test/prismatic_web/live/landing/decision_landing_live_test.exs`**
   *section visual grammar* describe block — asserts every landing section uses the
   canonical `max-w-7xl px-4 sm:px-6 lg:px-8` shell + `border-t border-white/[0.08]
   py-20 sm:py-24` rhythm. Visual drift will fail CI.

## Migration checklist (existing components)

When refactoring an existing navbar or shared component:

```bash
# Step 1: add the import
import PrismaticWeb.Nav, only: [smart_link: 1]

# Step 2: add the live_session attr to the component
attr :live_session, :atom, default: nil

# Step 3: bulk-rename
perl -i -pe 's|</\.link>|</.smart_link>|g' path/to/component.ex
perl -i -0777 -pe 's|<\.link\b|<.smart_link from={\@live_session}|g' path/to/component.ex

# Step 4: update the layout that renders this component to forward the assign
<.your_component live_session={Map.get(assigns, :live_session)} ... />

# Step 5: add the on_mount hook to every live_session in router.ex
on_mount: [..., {PrismaticWeb.LiveSessionHook, :session_name}]

# Step 6: verify
mix compile --warnings-as-errors
mix test apps/prismatic_web/test/prismatic_web/nav_test.exs
mix test --only :navigation
```

## Compatibility class merge candidates

Sessions identical on (pipeline, root_layout, layout, on_mount). Merging them removes
cross-session boundaries entirely.

| Class | Sessions | Risk | Notes |
|-------|----------|------|-------|
| A | `:public_tools` + `:cer_public` | SAFE | Identical attributes; merge into `:public_app` |
| B | `:cfo_demo` + `:demo` | SAFE | Identical demo attributes |
| C | `:monitoring` + `:hub` | SAFE | Same auth, layout, hooks (only 2 monitoring routes) |
| — | `:landing` + `:platform_pages` | UNSAFE | Different root layouts (marketing vs platform) |
| — | `:hub` + `:landing` | UNSAFE | Different auth requirements |

Class A/B/C merges are deferred to a separate work item (see GitLab `#1632`). The
`smart_link` solution makes them optional rather than urgent.

## References

- Router: `apps/prismatic_web/lib/prismatic_web/router.ex`
- Nav module: `apps/prismatic_web/lib/prismatic_web/nav.ex`
- Hook: `apps/prismatic_web/lib/prismatic_web/live/live_session_hook.ex`
- Navbar: `apps/prismatic_web/lib/prismatic_web/components/navigation.ex`
- Landing layout: `apps/prismatic_web/lib/prismatic_web/components/layouts/landing.html.heex`
- Root layout: `apps/prismatic_web/lib/prismatic_web/components/layouts/root.html.heex`
- Section primitive: `apps/prismatic_web/lib/prismatic_web/components/landing_section.ex`
- Tests: `apps/prismatic_web/test/prismatic_web/nav_test.exs`,
  `apps/prismatic_web/test/prismatic_web/live/landing/decision_landing_live_test.exs`
