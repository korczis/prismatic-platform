# Phoenix LiveView Rules

**Trigger**: `apps/prismatic_web/**/*.ex`, `*_live.ex`
**Mode**: Always On

## LiveView Structure
```elixir
defmodule PrismaticWeb.DashboardLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket = assign(socket, page_title: "Dashboard", items: [])
    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  @impl true
  def handle_event("save", %{"form" => params}, socket) do
    case save_item(params) do
      {:ok, item} -> {:noreply, stream_insert(socket, :items, item)}
      {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-4">
      <.header><%= @page_title %></.header>
      <.table id="items" rows={@streams.items}>
        <:col :let={{_id, item}} label="Name"><%= item.name %></:col>
      </.table>
    </div>
    """
  end
end
```

## Component Patterns
```elixir
# Function component
attr :title, :string, required: true
attr :class, :string, default: ""
slot :inner_block, required: true

def card(assigns) do
  ~H"""
  <div class={["bg-white rounded-lg shadow p-4", @class]}>
    <h3 class="text-lg font-semibold"><%= @title %></h3>
    <%= render_slot(@inner_block) %>
  </div>
  """
end
```

## Styling Rules
- TailwindCSS utilities ONLY
- Flowbite components for complex UI
- NO inline styles
- NO custom CSS classes
- Dark mode: use `dark:` variants

## PubSub
```elixir
# Subscribe in mount
def mount(_, _, socket) do
  if connected?(socket), do: Phoenix.PubSub.subscribe(Prismatic.PubSub, "updates")
  {:ok, socket}
end

# Handle broadcasts
def handle_info({:update, data}, socket) do
  {:noreply, assign(socket, data: data)}
end
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
