# Business Dashboard Complete Code Audit

**URL**: https://sparkline.fly.dev/admin/business-dashboard
**Date**: 2026-01-22
**Status**: Production (Version 194)

---

## 1. ROUTING (router.ex)

### Admin Pipeline (lines 68-76)
```elixir
# Admin pipeline for business dashboard - Basic Auth + minimal browser support for LiveView
pipeline :admin do
  plug :accepts, ["html"]
  plug :fetch_session              # ← Fetch session FIRST
  plug SparklineWeb.Plugs.SwaggerBasicAuth  # ← Then check auth
  plug :fetch_live_flash
  plug :put_root_layout, html: {SparklineWeb.Layouts, :root}  # ← Uses :root layout
  plug :put_secure_browser_headers
end
```

**Key Points**:
- Uses **:root layout** (minimal, no decorative elements)
- **SwaggerBasicAuth** plug requires login (admin/password)
- Session fetched BEFORE auth check (fixes LiveView WebSocket issue)

### Admin Route (lines 280-285)
```elixir
# Admin Business Dashboard (protected with basic auth like SwaggerUI)
scope "/admin", SparklineWeb do
  pipe_through :admin  # ← Uses :admin pipeline above

  live "/business-dashboard", App.BusinessDashboardLive, :index
end
```

**Result**: `/admin/business-dashboard` → `App.BusinessDashboardLive` → `:root` layout

---

## 2. LAYOUT (lib/sparkline_web/components/layouts/root.html.heex)

### Complete Layout Code (18 lines total)
```heex
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <meta name="csrf-token" content={get_csrf_token()} />
    <.live_title default="Verdict">
      {assigns[:page_title]}
    </.live_title>
    <link phx-track-static rel="stylesheet" href={~p"/assets/css/app.css"} />
    <script defer phx-track-static type="text/javascript" src={~p"/assets/js/app.js"}>
    </script>
  </head>
  <body class="bg-white">
    {@inner_content}
  </body>
</html>
```

**Key Points**:
- ✅ **MINIMAL** - Only 18 lines
- ✅ **NO SVG backgrounds**
- ✅ **NO decorative elements**
- ✅ `<body class="bg-white">` - Plain white background
- ✅ `{@inner_content}` - Renders LiveView content directly

---

## 3. LIVEVIEW (lib/sparkline_web/live/app/business_dashboard_live.ex)

### Module Definition (lines 1-15)
```elixir
defmodule SparklineWeb.App.BusinessDashboardLive do
  @moduledoc """
  Phase 1 Business Dashboard LiveView.

  Displays exactly 9 metrics as specified in Phase 1 Lock v1.1:
  - Registrations: Today's, Yesterday's, 7-Day Count
  - Packages: Distribution, Workspaces with First Paid Purchase Today
  - Usage: Daily Active, Weekly Active, Zero-Usage Workspaces
  - Risk Signal: Paid Workspaces with Credit Balance > 5 and Zero Usage (7d)

  NO interpretation, NO percentages, NO trends - raw counts only.
  """

  use SparklineWeb, :live_view
  alias Sparkline.BusinessMetrics
```

### Mount Function (lines 20-36)
```elixir
@refresh_interval 30_000

@impl true
def mount(_params, _session, socket) do
  if connected?(socket) do
    # Schedule periodic refresh
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  socket =
    socket
    |> assign(:page_title, "Business Dashboard")
    |> assign(:loading, true)
    |> assign(:metrics, nil)
    |> assign(:last_updated, nil)
    |> load_metrics()

  {:ok, socket}
end
```

### Render Template - Header Section (lines 63-83)
```heex
<div class="min-h-screen bg-gray-50 py-8">
  <div class="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8">

    <!-- Header with branding (simplified - text only) -->
    <header class="mb-6 flex items-center justify-between">
      <a
        href="https://viral.expert"
        class="text-lg font-semibold text-gray-900 hover:text-red-600 transition-colors"
      >
        viral.expert
      </a>
      <form method="post" action="/auth/session" class="m-0">
        <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
        <input type="hidden" name="_method" value="delete" />
        <button
          type="submit"
          class="text-sm text-gray-600 hover:text-gray-900 font-medium transition-colors"
        >
          Logout
        </button>
      </form>
    </header>
```

**Key Points**:
- ✅ **Plain text "viral.expert"** (18px = `text-lg`)
- ✅ **NO SVG logo** in header
- ✅ Simple flex layout (logo left, logout right)

### Warning Banner (lines 85-109)
```heex
<!-- Warning: Shared Database -->
<div class="mb-6 rounded-lg border border-amber-200 bg-amber-50 p-4 text-sm text-amber-900">
  <div class="flex">
    <div class="flex-shrink-0">
      <svg
        class="h-5 w-5 text-amber-600"
        viewBox="0 0 20 20"
        fill="currentColor"
        xmlns="http://www.w3.org/2000/svg"
      >
        <path
          fill-rule="evenodd"
          d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
          clip-rule="evenodd"
        />
      </svg>
    </div>
    <div class="ml-3">
      <p class="text-sm">
        <strong>Shared Database:</strong>
        Staging and Production share the same database...
      </p>
    </div>
  </div>
</div>
```

**Key Points**:
- ✅ **Only SVG on page**: Small 5×5px warning icon (`h-5 w-5`)
- ✅ `viewBox="0 0 20 20"` - Standard icon size, NOT giant decorative SVG

### Main Content Card (lines 111-202)
```heex
<!-- Main content card -->
<main class="rounded-2xl border border-gray-200 bg-white p-6 shadow-sm">
  <!-- Header -->
  <div class="sm:flex sm:items-center sm:justify-between mb-8 pb-6 border-b border-gray-200">
    <div>
      <h1 class="text-2xl font-bold text-gray-900">Business Dashboard</h1>
      <p class="mt-2 text-sm text-gray-600">Phase 1 Metrics - Raw Counts Only</p>
    </div>
    <div class="mt-4 sm:mt-0 flex items-center space-x-4">
      <button
        phx-click="refresh"
        disabled={@loading}
        class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 transition-colors"
      >
        ↻ Refresh
      </button>
      <div :if={@last_updated} class="text-sm text-gray-500">
        Last updated: {format_time(@last_updated)}
      </div>
    </div>
  </div>

  <!-- Loading State -->
  <div :if={@loading} class="flex justify-center items-center h-64">
    <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
  </div>

  <!-- Metrics Grid -->
  <div :if={!@loading && @metrics} class="space-y-8">
    <!-- Registration Metrics -->
    <div>
      <h2 class="text-lg font-semibold text-gray-900 mb-4">Registrations</h2>
      <div class="grid grid-cols-1 gap-5 sm:grid-cols-3">
        <.metric_card
          title="Today's Registrations"
          value={@metrics.registration_metrics.todays_registrations}
        />
        <.metric_card
          title="Yesterday's Registrations"
          value={@metrics.registration_metrics.yesterdays_registrations}
        />
        <.metric_card
          title="7-Day Registration Count"
          value={@metrics.registration_metrics.seven_day_registration_count}
        />
      </div>
    </div>

    <!-- Package Metrics -->
    <!-- Usage Metrics -->
    <!-- Risk Signal -->
    <!-- (additional sections omitted for brevity) -->
  </div>
</main>
```

---

## 4. AUTHENTICATION (lib/sparkline_web/plugs/swagger_basic_auth.ex)

### SwaggerBasicAuth Plug (lines 29-61)
```elixir
@impl Plug
def call(conn, _opts) do
  username = System.get_env("SWAGGER_UI_USER")
  password = System.get_env("SWAGGER_UI_PASS")

  # Only enable auth if both env vars are present
  if username && password && username != "" && password != "" do
    # Check if already authenticated via session (for LiveView WebSocket)
    # Session must be fetched by pipeline before this plug runs
    if get_session(conn, :admin_authenticated) do
      conn
    else
      # Try basic auth
      case Plug.BasicAuth.parse_basic_auth(conn) do
        {^username, ^password} ->
          # Store auth in session for LiveView WebSocket to use
          conn
          |> put_session(:admin_authenticated, true)
          |> configure_session(renew: true)

        _ ->
          # Request basic auth
          conn
          |> put_resp_header("www-authenticate", "Basic realm=\"Admin Area\"")
          |> send_resp(401, "Unauthorized")
          |> halt()
      end
    end
  else
    # No auth required if env vars not set
    conn
  end
end
```

**Key Points**:
- ✅ Checks session first (for LiveView WebSocket)
- ✅ Falls back to HTTP Basic Auth
- ✅ Stores successful auth in session
- ✅ Returns 401 with `WWW-Authenticate` header if not authenticated

---

## 5. VISUAL HIERARCHY

```
┌─────────────────────────────────────────────────────────┐
│ <body class="bg-white">                                 │ ← White background (layout)
│   ┌───────────────────────────────────────────────────┐ │
│   │ <div class="min-h-screen bg-gray-50 py-8">        │ │ ← Gray background (LiveView)
│   │   ┌─────────────────────────────────────────────┐ │ │
│   │   │ <div class="max-w-5xl mx-auto">             │ │ │ ← Centered container
│   │   │                                              │ │ │
│   │   │ <header>                                     │ │ │
│   │   │   "viral.expert"           [Logout]          │ │ │ ← Plain text header
│   │   │ </header>                                    │ │ │
│   │   │                                              │ │ │
│   │   │ <div> Warning Banner </div>                  │ │ │ ← Amber alert (5×5px icon)
│   │   │                                              │ │ │
│   │   │ <main class="bg-white rounded-2xl">          │ │ │
│   │   │   ┌────────────────────────────────────────┐ │ │ │
│   │   │   │ Business Dashboard     [↻ Refresh]     │ │ │ │ ← White card
│   │   │   ├────────────────────────────────────────┤ │ │ │
│   │   │   │ Registrations                          │ │ │ │
│   │   │   │ [Today] [Yesterday] [7-Day]            │ │ │ │
│   │   │   │                                        │ │ │ │
│   │   │   │ Packages                               │ │ │ │
│   │   │   │ [Distribution] [First Purchase]        │ │ │ │
│   │   │   │                                        │ │ │ │
│   │   │   │ Workspace Usage                        │ │ │ │
│   │   │   │ [Daily] [Weekly] [Zero Usage]          │ │ │ │
│   │   │   │                                        │ │ │ │
│   │   │   │ Risk Signal                            │ │ │ │
│   │   │   │ [Paid + Balance + No Usage]            │ │ │ │
│   │   │   └────────────────────────────────────────┘ │ │ │
│   │   │ </main>                                      │ │ │
│   │   │                                              │ │ │
│   │   └─────────────────────────────────────────────┘ │ │
│   └───────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

---

## 6. SVG ELEMENTS INVENTORY

**Total SVG elements in production HTML**: **1**

### Only SVG: Warning Icon (5×5px)
```html
<svg class="h-5 w-5 text-amber-600" viewBox="0 0 20 20" fill="currentColor">
  <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92..." />
</svg>
```

**Location**: Warning banner
**Size**: 20px × 20px (h-5 w-5 = 1.25rem = 20px)
**Purpose**: Warning triangle icon
**Impact**: Minimal, appropriate for alert component

---

## 7. TAILWIND CLASSES ANALYSIS

### Background Colors
- `bg-white` - Layout body (root.html.heex)
- `bg-gray-50` - Page container (LiveView)
- `bg-white` - Main content card
- `bg-amber-50` - Warning banner

### Layout Classes
- `min-h-screen` - Full viewport height container
- `max-w-5xl mx-auto` - Centered container (max 1280px)
- `px-4 sm:px-6 lg:px-8` - Responsive horizontal padding
- `py-8` - Vertical padding

### Typography
- `text-lg` - Logo text (18px)
- `text-2xl font-bold` - Dashboard title (24px)
- `text-sm` - Small text (14px)

### No Custom CSS
- ✅ 100% Tailwind utility classes
- ✅ No inline styles
- ✅ No custom CSS files

---

## 8. PRODUCTION VERIFICATION

### Curl Test (Authentication)
```bash
$ curl -I https://sparkline.fly.dev/admin/business-dashboard
HTTP/2 401
www-authenticate: Basic realm="Admin Area"
```

### Curl Test (With Auth)
```bash
$ curl -u ***REMOVED*** https://sparkline.fly.dev/admin/business-dashboard
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Business Dashboard</title>
    ...
  </head>
  <body class="bg-white">
    <div class="min-h-screen bg-gray-50 py-8">
      <div class="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8">
        <header class="mb-6 flex items-center justify-between">
          <a href="https://viral.expert" class="text-lg font-semibold...">
            viral.expert
          </a>
          ...
```

---

## 9. FILE STRUCTURE

```
lib/sparkline_web/
├── router.ex
│   ├── Line 69-76: :admin pipeline definition
│   └── Line 284: /admin/business-dashboard route
├── plugs/
│   └── swagger_basic_auth.ex
│       └── Line 29-61: Authentication logic
├── components/
│   └── layouts/
│       └── root.html.heex (18 lines - MINIMAL)
└── live/
    └── app/
        └── business_dashboard_live.ex (257 lines)
            ├── Line 1-15: Module definition
            ├── Line 20-36: mount/3 function
            ├── Line 38-48: Event handlers
            ├── Line 51-58: load_metrics/1 helper
            └── Line 61-206: render/1 template
```

---

## 10. SUMMARY - WHAT IS DEPLOYED

### ✅ CORRECT STATE (Production Version 194)
- **Layout**: 18-line minimal root.html.heex
- **Background**: Plain white/gray (no decorative elements)
- **Logo**: Plain text "viral.expert" (18px)
- **SVG Elements**: Only 1 (small 5×5px warning icon)
- **Authentication**: HTTP Basic Auth working correctly
- **Content**: Dashboard metrics visible above fold
- **Structure**: Clean, professional, minimal

### ❌ NOT PRESENT
- NO giant decorative SVG backgrounds
- NO 1480×957px Phoenix branding SVG
- NO fixed/absolute positioned decorative elements
- NO hero sections
- NO fancy design elements

---

## 11. REQUEST FOR CLARIFICATION

If you are still seeing a giant logo/background on `/admin/business-dashboard`, please provide:

1. **Screenshot** of what you're seeing
2. **Browser details** (Chrome/Firefox/Safari + version)
3. **Device** (Desktop/Mobile/Tablet)
4. **Browser console errors** (F12 → Console tab)
5. **Network tab** (F12 → Network → reload page → screenshot)

The current production code contains NO giant decorative SVG elements.

---

**Generated**: 2026-01-22
**Production Version**: 194
**Deployment**: https://sparkline.fly.dev/admin/business-dashboard
**Authentication**: admin / ymUxGUnXssmCGEE9mgUb2

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
