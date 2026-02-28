# LiveView Development Skill

Patterns and conventions for Phoenix LiveView development on the Prismatic Platform.

## File Locations

- LiveView modules: `apps/prismatic_web/lib/prismatic_web/live/`
- Components: `apps/prismatic_web/lib/prismatic_web/components/`
- Templates: Inline HEEx in LiveView modules (no separate template files)
- Router: `apps/prismatic_web/lib/prismatic_web/router.ex`
- Layouts: `apps/prismatic_web/lib/prismatic_web/components/layouts/`

## Performance Requirements (P0 ABSOLUTE)

| Metric | Hard Limit |
|--------|-----------|
| Total page load | < 250ms |
| Server-side render | < 100ms |
| LiveView mount | < 150ms |
| handle_event | < 50ms |

## Styling Rules

- ONLY TailwindCSS utilities + Flowbite components
- NEVER use inline styles or custom CSS
- Dark mode: Use direct dark classes (bg-gray-950, text-white)
- Always rebuild tailwind after template changes:
  ```bash
  cd sites/promo && npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify
  ```

## LiveView Module Pattern

```elixir
defmodule PrismaticWeb.<Feature>Live do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, page_title: "Feature Name")}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  @impl true
  def handle_event("action", params, socket) do
    # Process event
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="px-4 py-6">
      <!-- Content with TailwindCSS only -->
    </div>
    """
  end

  defp apply_action(socket, :index, _params) do
    assign(socket, :page_title, "Listing")
  end
end
```

## Route Registration

Routes go in `apps/prismatic_web/lib/prismatic_web/router.ex`.
Platform app routes are prefixed with `/hub`:

```elixir
scope "/hub", PrismaticWeb do
  pipe_through [:browser, :require_authenticated_user]

  live "/feature", FeatureLive, :index
  live "/feature/:id", FeatureLive, :show
end
```

## Navigation Protection

Never break `phx-click` dropdowns. When modifying navigation components, verify dropdown behavior still works.

## Testing LiveView

```elixir
defmodule PrismaticWeb.FeatureLiveTest do
  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  test "renders feature page", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/hub/feature")
    assert html =~ "Feature Name"
  end
end
```
