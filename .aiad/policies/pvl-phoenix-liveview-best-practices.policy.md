# PVL Phoenix-View-LiveView Best Practices Policy

**Full Name**: Phoenix + LiveView Best Practices Doctrine
**Acronym**: PVL
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: Level 2 MODERATE — Pre-commit advisory + CI advisory (escalates to Level 3 BLOCKING in v2.0)
**Version**: 1.0.0
**Created**: 2026-05-04
**Author**: Tomáš Korčák (korczis)
**Motto**: *"Phoenix + LiveView excellence — žádné anti-patterns, jen kanonické idiomy"*

---

## Doctrine Statement (česky)

**Veškerý Phoenix + LiveView kód v Prismatic Platform MUSÍ následovat oficiální best practices upstreamem dokumentované v `phoenix-1.7+`, `phoenix_live_view-0.20+` a `phoenix_html-4.0+` ekosystému. Anti-patterns jsou ZAKÁZANÉ — pull-request s nimi MUSÍ být odmítnut.**

PVL je 20. doktrínní pilíř: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE+PVL**

## Doctrine Statement (English mirror)

**All Phoenix + LiveView code in Prismatic Platform MUST follow the official best practices documented upstream in the `phoenix-1.7+`, `phoenix_live_view-0.20+`, and `phoenix_html-4.0+` ecosystem. Anti-patterns are FORBIDDEN — pull requests containing them MUST be rejected.**

---

## Hard Invariants (BANNED PATTERNS — automatic rejection)

The following are categorically banned in any file under `apps/*_web/lib/**/*.ex` and any module that `use`s `Phoenix.LiveView`, `Phoenix.LiveComponent`, `Phoenix.LiveViewTest`, or `Phoenix.Component`:

### 1. Socket assigns mutation outside `assign/3`

```elixir
# ❌ BANNED
socket = %{socket | assigns: Map.put(socket.assigns, :foo, 1)}
socket = put_in(socket.assigns.foo, 1)

# ✅ REQUIRED
socket = assign(socket, :foo, 1)
```

### 2. Subscribe / connect work without `connected?(socket)` guard

```elixir
# ❌ BANNED — runs twice (HTTP mount + WS mount)
def mount(_params, _session, socket) do
  Phoenix.PubSub.subscribe(MyApp.PubSub, "topic")
  {:ok, socket}
end

# ✅ REQUIRED
def mount(_params, _session, socket) do
  if connected?(socket), do: Phoenix.PubSub.subscribe(MyApp.PubSub, "topic")
  {:ok, socket}
end
```

### 3. `redirect/2` to internal LiveView routes

```elixir
# ❌ BANNED — full reload, lost socket state
{:noreply, redirect(socket, to: ~p"/posts/#{id}")}

# ✅ REQUIRED — push_navigate (across LV) or push_patch (same LV, URL-only update)
{:noreply, push_navigate(socket, to: ~p"/posts/#{id}")}
{:noreply, push_patch(socket, to: ~p"/posts/#{id}?filter=open")}
```

### 4. Heavy lists in `assigns` instead of streams

```elixir
# ❌ BANNED for >100 items — re-renders entire DOM
assign(socket, :items, items)

# ✅ REQUIRED for collections
stream(socket, :items, items)
# template uses phx-update="stream" id="items" + stream(...) iteration
```

### 5. Raw HTML strings or `Phoenix.HTML.raw/1` on user input

```elixir
# ❌ BANNED — XSS risk
~H"<div>{Phoenix.HTML.raw(@user_input)}</div>"

# ✅ REQUIRED — use HEEX with default escaping
~H"<div>{@user_input}</div>"
```

### 6. `inspect/1` or stringified data in templates

```elixir
# ❌ BANNED — leaks internal struct shape, not localizable
~H"<p>{inspect(@user)}</p>"

# ✅ REQUIRED — explicit field rendering
~H"<p>{@user.email}</p>"
```

### 7. Form changesets without `to_form/2`

```elixir
# ❌ BANNED — Phoenix 1.7+ deprecates passing changesets directly
~H"<.form for={@changeset} let={f}>...</.form>"

# ✅ REQUIRED
def mount(_, _, socket) do
  {:ok, assign(socket, form: to_form(MyApp.Posts.change_post(%Post{})))}
end

# template:
~H"<.form for={@form} phx-submit=\"save\">...</.form>"
```

### 8. `live_redirect`/`live_patch` (deprecated since Phoenix 1.7)

```elixir
# ❌ BANNED
<.live_redirect to={~p"/users"}>Users</.live_redirect>

# ✅ REQUIRED — JS link with navigate or patch
<.link navigate={~p"/users"}>Users</.link>
<.link patch={~p"/users?page=2"}>Page 2</.link>
```

### 9. `apply/3` or runtime atom-from-string in event handlers

```elixir
# ❌ BANNED — unsafe atom creation, bypasses dialyzer
def handle_event("dispatch", %{"action" => action}, socket) do
  apply(MyModule, String.to_atom(action), [socket])
end

# ✅ REQUIRED — explicit pattern match
def handle_event("save", _, socket), do: do_save(socket)
def handle_event("cancel", _, socket), do: do_cancel(socket)
```

### 10. Heavy work synchronously in `mount/3` blocking first render

```elixir
# ❌ BANNED — blocks LV mount, slow TTFB
def mount(_, _, socket) do
  data = expensive_query()
  {:ok, assign(socket, data: data)}
end

# ✅ REQUIRED — assign_async (LV 0.20+)
def mount(_, _, socket) do
  {:ok, assign_async(socket, :data, fn -> {:ok, %{data: expensive_query()}} end)}
end
```

### 11. `phx-click` without `phx-value-*` for variable args

```elixir
# ❌ BANNED — string-builds value, fragile
~H"<button phx-click=\"toggle:#{@id}\">Toggle</button>"

# ✅ REQUIRED — phx-value-* attribute
~H"<button phx-click=\"toggle\" phx-value-id={@id}>Toggle</button>"
```

### 12. Inline JS handlers (`onclick=`, etc.) in HEEX templates

```elixir
# ❌ BANNED — bypasses Phoenix.LiveView.JS, breaks CSP
~H"<button onclick=\"doStuff()\">Click</button>"

# ✅ REQUIRED — Phoenix.LiveView.JS commands
import Phoenix.LiveView.JS
~H"<button phx-click={JS.toggle(to: \"#menu\")}>Click</button>"
```

### 13. Storing `Process` references / PID / Ref in socket assigns

```elixir
# ❌ BANNED — non-serializable, breaks reconnect / hibernate
assign(socket, :timer_ref, Process.send_after(self(), :tick, 1000))

# ✅ REQUIRED — store opaque tokens, recreate on reconnect
{:ok, assign(socket, :tick_count, 0)}
# track timer separately via `handle_info(:tick, ...)` cycle
```

### 14. LiveView modules without `@moduledoc` / `@doc`

```elixir
# ❌ BANNED — DOCS pillar overlap; PVL extends specifically to LV mount/render
defmodule MyAppWeb.PostLive.Index do
  use MyAppWeb, :live_view
  def mount(_, _, socket), do: {:ok, socket}
end

# ✅ REQUIRED
defmodule MyAppWeb.PostLive.Index do
  @moduledoc \"\"\"
  Posts index page.
  Subscribes to `posts:lobby` topic for real-time updates.
  \"\"\"
  use MyAppWeb, :live_view
  ...
end
```

### 15. Missing `@spec` on public LiveView callbacks (mount/3, handle_event/3, handle_info/2)

Required when callback contains domain logic (>10 LoC). Trivial wrappers exempt.

---

## Recommended Patterns (advisory but encouraged)

1. **`Phoenix.Component` for shared UI** — extract `<.button>`, `<.card>`, `<.modal>` to `MyAppWeb.CoreComponents`
2. **`stream/3` for collections** — anything >50 items
3. **`assign_async/3` for slow data** — DB joins, external API calls
4. **`temporary_assigns: [...]`** — for write-heavy LiveViews to avoid re-render cost
5. **`handle_params/3` for URL state** — filters, pagination, search; not `mount`
6. **`Phoenix.LiveView.JS`** for all client-side toggles, animations, DOM manipulation
7. **`phx-debounce` / `phx-throttle`** on input + click handlers to avoid spam
8. **`<.live_component>`** for stateful component reuse; `<.function_component>` for stateless
9. **PubSub broadcast scoping** — broadcast to specific topics like `"posts:#{post_id}"`, not global firehose
10. **LiveView tests via `Phoenix.LiveViewTest`** — `live(conn, ~p"/posts")`, `render_click/2`, `render_submit/2`

---

## Scope Tiers

PVL has 3 enforcement levels. **Currently active: Level 2 MODERATE** (advisory pre-commit + CI).

### Level 1 — MINIMAL (baseline, current default)

**Scope**: All `apps/*_web/lib/**/*.ex` files using `Phoenix.LiveView` or `Phoenix.Component`.
**Hooks**: Pre-commit advisory grep for top-5 banned patterns (1, 2, 3, 7, 12).
**Failure**: Warning only, commit proceeds.

### Level 2 — MODERATE (active)

**Scope**: All Level 1 + LiveComponent files + LiveViewTest files.
**Hooks**: Pre-commit advisory grep for all 15 banned patterns; CI gate via `mix check.doctrines`.
**Failure**: CI advisory; pre-commit warning; commit proceeds.

### Level 3 — STRICT (planned for v2.0, gated behind CI green-week)

**Scope**: Level 2 + heading-towards mandatory `assign_async`/`stream` for >100-item lists.
**Hooks**: Pre-commit BLOCKING for banned patterns 1-9; CI BLOCKING for all 15.
**Failure**: Commit rejected; CI fail-fast.

---

## Bypass Mechanisms

1. **Per-file**: `# PVL:OK` comment in module head with justification (max 200 chars)
2. **Per-commit**: `[skip-pvl]` in commit subject — emergency only, must be followed by remediation commit within 7 days
3. **Emergency env**: `PVL_BYPASS=1 git commit ...` — logged to `.aiad/audit/pvl-bypasses.log`

Per-file bypass example:
```elixir
defmodule MyAppWeb.LegacyLive do
  # PVL:OK — pre-Phoenix-1.7 module pending migration to to_form/2 (issue #1234)
  use MyAppWeb, :live_view
  ...
end
```

---

## Detection Algorithm (pre-commit hook)

```bash
# Banned pattern grep (each rule is independent)
git diff --cached --name-only --diff-filter=ACM | \
  grep -E 'apps/[^/]+_web/lib/.*\.ex$|apps/[^/]+/lib/.*_live\.ex$' | \
  while read file; do
    # Rule 1: socket assigns mutation
    grep -nE 'put_in\(socket\.assigns|%\{socket \| assigns:' "$file" && violations++

    # Rule 2: subscribe without connected?
    grep -nE 'PubSub\.subscribe' "$file" | \
      grep -v 'connected?(socket)' && violations++

    # Rule 3: redirect to LV
    grep -nE 'redirect\(socket,\s*to:\s*~p' "$file" && violations++

    # Rule 7: changeset directly in form
    grep -nE '<\.form for=\{@changeset\}' "$file" && violations++

    # Rule 12: inline JS
    grep -nE 'onclick=|onload=|onerror=' "$file" && violations++
  done
```

Detection is conservative — false-positives accepted in v1.0; will tighten via AST analysis in v2.0.

---

## Integration with Other Pillars

- **3NL** — LiveView controllers belong to L1 (presentation); business logic MUST live in L2 (services)
- **NMND** — banned patterns are non-negotiable; no half-measures
- **TACH** — every LiveView MUST have `Phoenix.LiveViewTest` coverage
- **PERF** — `assign_async` + `stream` are PERF-aligned (avoid blocking renders)
- **SEAL** — `Phoenix.HTML.raw/1` and inline JS are SEAL violations (XSS)
- **OTEL** — LV mount/handle_event SHOULD emit `:telemetry.execute([:phoenix, :live_view, ...], ...)` spans
- **DOCS** — `@moduledoc` mandatory; PVL extends DOCS to LV-specific callbacks

---

## Validation Commands

```bash
# Manual scan (advisory)
just validate-pvl

# Full doctrine compliance (PVL part of mix check.doctrines)
mix check.doctrines

# Fix-mode (auto-formatter for some patterns)
just validate-pvl --fix

# Audit single file
.githooks/pre-commit.d/45-pvl-best-practices apps/prismatic_web/lib/prismatic_web/live/some_live.ex
```

---

## Roadmap

- **v1.0 (current)**: Hook-based grep enforcement on 5 P0 patterns + 10 P1 patterns
- **v1.1**: AST-based analyzer via `mix check.pvl` for accurate banned-pattern detection (no false-positives)
- **v1.2**: Auto-fix for patterns 7 (changeset→to_form) and 8 (live_redirect→.link)
- **v2.0**: Level 3 STRICT — pre-commit BLOCKING; mandatory PVL coverage in CI gate

---

## References

- Phoenix LiveView Anti-patterns guide: https://hexdocs.pm/phoenix_live_view/anti-patterns.html
- Phoenix 1.7 release notes: https://www.phoenixframework.org/blog/phoenix-1.7-final-released
- LiveView 0.20 release notes: streams, async assigns, function components
- Phoenix.HTML 4.0 — HEEX-only deprecation of `live_redirect`/`live_patch`

---

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Status**: Pillar #20 — ACTIVE Level 2 MODERATE
**Last Updated**: 2026-05-04
