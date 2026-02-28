# Prompt-IDE LiveView Quick Reference

**Quick navigation guide for developers working with the Prompt-IDE LiveView.**

---

## Quick Start

### Access the IDE

```elixir
# Add route to router.ex
live "/prompt-ide", PromptIdeLive, :index
live "/prompt-ide/:execution_id", PromptIdeLive, :show
```

```bash
# Navigate in browser
http://localhost:4000/prompt-ide
```

### Start Execution

```elixir
# In LiveView
{:ok, execution} = start_execution(prompt, context_attachments)
{:ok, consumer} = SSEConsumer.start_link(execution.id)
```

---

## Component Reference

### EditorComponent

**Purpose**: Monaco-based prompt editor

**Props**:
- `content` - Editor text
- `theme` - "vs-dark" | "vs-light"
- `font_size` - Integer (default: 14)

**Events**:
- `prompt_changed` - Content update

**Keybindings**:
- `Cmd+Enter` - Execute prompt
- `Cmd+K` - Open command palette
- `Cmd+Shift+P` - Analyze plan

---

### PlanPanelComponent

**Purpose**: Dry-run execution plan display

**Props**:
- `plan` - Plan structure from MCP

**State**:
- `expanded_steps` - MapSet of expanded indices

**Events**:
- `toggle_step` - Expand/collapse

---

### ResultPanelComponent

**Purpose**: Real-time execution results

**Props**:
- `execution` - Current execution state

**Streaming**:
```elixir
stream(:execution_steps, steps, reset: true)
stream_insert(:execution_steps, new_step)
```

---

### DiffPanelComponent

**Purpose**: File change visualization

**Props**:
- `execution` - Contains changes array

**State**:
- `diff_mode` - :side_by_side | :unified
- `expanded_files` - MapSet of expanded paths

**Events**:
- `toggle_diff_mode` - Switch view mode
- `toggle_file` - Expand/collapse file

---

### EventsStreamComponent

**Purpose**: SSE event stream display

**Props**:
- `events` - Event array
- `filter` - :all | :info | :warning | :error

**Features**:
- Auto-scroll with manual override
- Search with highlighting
- Export (JSON, text)
- Max 1000 events (auto-trim)

**Events**:
- `filter_events` - Change filter
- `search_events` - Search query
- `clear_events` - Clear all
- `export_events` - Download

---

### TimelineComponent

**Purpose**: Execution history with replay

**Props**:
- `executions` - Execution array
- `selected` - Current execution ID

**State**:
- `page` - Current page (20/page)

**Events**:
- `select_execution` - Load for replay
- `next_page` / `prev_page` - Navigate

---

## SSE Integration

### Start Consumer

```elixir
{:ok, pid} = SSEConsumer.start_link(execution_id)
```

### Subscribe to Events

```elixir
Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:events")
```

### Handle Events

```elixir
def handle_info({:sse_event, event}, socket) do
  case event.type do
    "execution.progress" -> update_progress(socket, event.data)
    "execution.step_complete" -> add_step(socket, event.data)
    "execution.complete" -> finalize_execution(socket, event.data)
    "execution.error" -> show_error(socket, event.data)
  end
end
```

---

## LiveView Patterns

### Streaming Collections

**Best for**: Large lists (100+ items)

```heex
<div id="items-stream" phx-update="stream">
  <%= for {id, item} <- @streams.items do %>
    <div id={id}><%= item.name %></div>
  <% end %>
</div>
```

```elixir
# Setup
stream(:items, initial_items, reset: true)

# Add item
stream_insert(:items, new_item)

# Update item
stream_insert(:items, updated_item, at: index)

# Delete item
stream_delete(:items, item)
```

### JavaScript Hooks

**Pattern**: Custom client behavior

```heex
<div phx-hook="MyHook" id="my-element" data-config={@config}></div>
```

```javascript
export const MyHook = {
  mounted() {
    this.config = JSON.parse(this.el.dataset.config);
    this.initialize();
  },

  updated() {
    this.syncState();
  },

  destroyed() {
    this.cleanup();
  },

  handleEvent(event, payload) {
    // Handle server push_event
  }
};
```

### Push Events

**Pattern**: Server → Client commands

```elixir
socket
|> push_event("scroll_to", %{id: "exec_123"})
```

```javascript
this.handleEvent("scroll_to", ({id}) => {
  document.getElementById(id).scrollIntoView({behavior: 'smooth'});
});
```

---

## Common Tasks

### Add New Tab Panel

1. **Create component**:
   ```elixir
   defmodule PrismaticWeb.PromptIde.MyPanelComponent do
     use PrismaticWeb, :live_component
     # ...
   end
   ```

2. **Add to template**:
   ```heex
   <%= case @active_right_panel do %>
     <% :my_panel -> %>
       <.live_component module={MyPanelComponent} id="my-panel" />
   <% end %>
   ```

3. **Add tab button**:
   ```heex
   <button phx-click="switch_right_panel" phx-value-panel="my_panel">
     My Panel
   </button>
   ```

### Add SSE Event Type

1. **Handle in SSEConsumer**:
   ```elixir
   defp broadcast_event(%{type: "my.event"} = event) do
     Phoenix.PubSub.broadcast(
       Prismatic.PubSub,
       "mcp:events",
       {:sse_my_event, event.data}
     )
   end
   ```

2. **Handle in LiveView**:
   ```elixir
   def handle_info({:sse_my_event, data}, socket) do
     {:noreply, update_my_state(socket, data)}
   end
   ```

### Add Context Attachment Type

1. **Update state structure**:
   ```elixir
   context_attachments: [
     %{type: :my_type, id: "...", name: "...", content: ...}
   ]
   ```

2. **Add fetch function**:
   ```elixir
   defp fetch_context_attachment(:my_type, id) do
     # Fetch from database/API
   end
   ```

3. **Update UI**:
   ```heex
   <%= for attachment <- @context_attachments do %>
     <%= case attachment.type do %>
       <% :my_type -> %>
         <div class="my-type-attachment">...</div>
     <% end %>
   <% end %>
   ```

---

## Performance Tips

### Optimize Large Lists

❌ **Bad**:
```elixir
assign(socket, :items, large_list)  # Re-renders all items
```

✅ **Good**:
```elixir
stream(:items, large_list, reset: true)  # Only patches changed items
```

### Debounce User Input

❌ **Bad**:
```heex
<input phx-change="search" />  # Fires on every keystroke
```

✅ **Good**:
```heex
<input phx-change="search" phx-debounce="300" />  # Waits 300ms
```

### Lazy Load Heavy Content

❌ **Bad**:
```heex
<%= for file <- @all_files do %>
  <%= render_diff(file) %>  <!-- Always renders -->
<% end %>
```

✅ **Good**:
```heex
<%= for file <- @all_files do %>
  <%= if file.path in @expanded_files do %>
    <%= render_diff(file) %>  <!-- Only when expanded -->
  <% end %>
<% end %>
```

---

## Debugging

### Inspect Socket State

```elixir
def handle_event(event, params, socket) do
  require Logger
  Logger.debug("Event: #{event}")
  Logger.debug("Assigns: #{inspect(socket.assigns, pretty: true)}")
  # ...
end
```

### Monitor SSE Connection

```elixir
# In IEx
iex> Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:events")
iex> flush()  # See all broadcasted events
```

### Check Hook Lifecycle

```javascript
export const MyHook = {
  mounted() {
    console.log('Hook mounted', this.el);
  },
  updated() {
    console.log('Hook updated', this.el.dataset);
  },
  destroyed() {
    console.log('Hook destroyed');
  }
};
```

---

## Configuration

### MCP Backend

```elixir
# config/config.exs
config :prismatic_web, :mcp,
  base_url: "http://localhost:4001",
  timeout: 30_000,
  reconnect_interval: 5_000
```

### UI Defaults

```elixir
# In LiveView mount/3
assign_ui_preferences(socket) do
  assign(socket, :ui_state, %{
    editor_theme: "vs-dark",
    editor_font_size: 14,
    collapsed_panels: [],
    timeline_visible: false,
    events_filter: :all
  })
end
```

### Assets

```javascript
// assets/js/app.js
import Hooks from "./hooks/prompt_editor.js";

let liveSocket = new LiveSocket("/live", Socket, {
  params: {_csrf_token: csrfToken},
  hooks: Hooks
});
```

---

## Testing

### LiveView Test

```elixir
test "executes prompt", %{conn: conn} do
  {:ok, view, _html} = live(conn, ~p"/prompt-ide")

  # Interact
  view
  |> element("button", "Execute")
  |> render_click()

  # Assert
  assert has_element?(view, "[data-status='running']")
end
```

### Component Test

```elixir
test "expands step details" do
  {:ok, view, _html} = live_isolated(conn, PlanPanelComponent,
    session: %{"plan" => mock_plan()}
  )

  view
  |> element("button[phx-value-step_index='0']")
  |> render_click()

  assert has_element?(view, ".step-details")
end
```

### Hook Test

```javascript
describe('PromptEditor', () => {
  it('initializes editor', () => {
    const hook = PromptEditor;
    hook.mounted.call(mockContext);
    expect(monaco.editor.create).toHaveBeenCalled();
  });
});
```

---

## Common Issues

### SSE Not Connecting

**Check**:
1. MCP server running?
2. Correct base_url in config?
3. Firewall blocking port?

**Debug**:
```elixir
iex> SSEConsumer.start_link("exec_123")
# Check logs for connection errors
```

### Editor Not Rendering

**Check**:
1. Monaco assets loaded?
2. Hook registered in app.js?
3. Element has `phx-update="ignore"`?

**Debug**:
```javascript
// Browser console
console.log(monaco);  // Should be defined
```

### Events Not Updating

**Check**:
1. Subscribed to PubSub topic?
2. handle_info/2 implemented?
3. Event type matches?

**Debug**:
```elixir
iex> Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:events")
iex> flush()  # See raw events
```

---

## File Locations

| Component | File Path |
|-----------|-----------|
| Root LiveView | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex` |
| Root Template | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.html.heex` |
| Editor | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/editor_component.ex` |
| Plan Panel | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/plan_panel_component.ex` |
| Result Panel | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/result_panel_component.ex` |
| Diff Panel | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/diff_panel_component.ex` |
| Events Stream | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/events_stream_component.ex` |
| Timeline | `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/timeline_component.ex` |
| SSE Consumer | `/apps/prismatic_web/lib/prismatic_web/channels/sse_consumer.ex` |
| JS Hooks | `/apps/prismatic_web/assets/js/hooks/prompt_editor.js` |

---

## Further Reading

- **Full Architecture**: `/docs/architecture/prompt-ide-liveview.md`
- **Phoenix LiveView Docs**: https://hexdocs.pm/phoenix_live_view/
- **Monaco Editor**: https://microsoft.github.io/monaco-editor/
- **Chart.js**: https://www.chartjs.org/

---

**Last Updated**: 2025-10-04

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
