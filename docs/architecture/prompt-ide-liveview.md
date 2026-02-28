# Prompt-IDE LiveView Architecture Specification

## Executive Summary

This document specifies the comprehensive architecture for the Prompt-IDE LiveView interface, a sophisticated web-based environment for prompt engineering with real-time execution monitoring, SSE stream integration, and advanced visualization capabilities.

**Status**: Design Complete
**Version**: 1.0.0
**Last Updated**: 2025-10-04

---

## 1. System Architecture Overview

### 1.1 High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                      Prompt-IDE LiveView                        │
│                                                                 │
│  ┌────────────────┐  ┌──────────────────────────────────────┐ │
│  │                │  │                                       │ │
│  │   Editor       │  │   Right Panel (35%)                  │ │
│  │   Canvas       │  │  ┌────────────────────────────────┐  │ │
│  │   (65%)        │  │  │  Plan / Result / Diff (Tabs)  │  │ │
│  │                │  │  └────────────────────────────────┘  │ │
│  │  - Monaco      │  │  ┌────────────────────────────────┐  │ │
│  │  - Syntax      │  │  │  Events Stream (SSE)          │  │ │
│  │  - Auto-save   │  │  └────────────────────────────────┘  │ │
│  │                │  │                                       │ │
│  └────────────────┘  └──────────────────────────────────────┘ │
│                                                                 │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │        Timeline/Replay Drawer (Collapsible)               │ │
│  └────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
                              ▲
                              │ SSE Stream
                              │
                    ┌─────────┴─────────┐
                    │   MCP Backend     │
                    │   /mcp/events     │
                    └───────────────────┘
```

### 1.2 Component Hierarchy

```elixir
PromptIdeLive (Root LiveView)
├── Socket State Management
│   ├── prompt: %Prompt{}
│   ├── execution: %Execution{}
│   ├── context_attachments: []
│   ├── sse_connection: %SSE{}
│   ├── ui_state: %UI{}
│   └── timeline: %Timeline{}
│
├── Live Components (Stateful)
│   ├── EditorComponent (Monaco integration)
│   ├── PlanPanelComponent (dry-run analysis)
│   ├── ResultPanelComponent (execution results)
│   ├── DiffPanelComponent (change visualization)
│   ├── TimelineComponent (execution history)
│   └── EventsStreamComponent (SSE logs)
│
└── Function Components (Stateless)
    ├── context_attachments_panel/1
    ├── command_palette/1
    └── metrics_display/1
```

---

## 2. Detailed Component Specifications

### 2.1 Root LiveView: `PromptIdeLive`

**File**: `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex`

#### Responsibilities

1. **State Management**: Centralized socket state for entire IDE
2. **SSE Integration**: Subscribe to MCP events via Phoenix.PubSub
3. **Event Coordination**: Route events between components
4. **Lifecycle Management**: Handle component mount/update/destroy

#### Socket Assigns Structure

```elixir
%{
  # Prompt State
  prompt: %{
    id: String.t() | nil,
    content: String.t(),
    name: String.t(),
    created_at: DateTime.t()
  },

  # Execution State
  execution: %{
    id: String.t(),
    status: :running | :completed | :failed | :cancelled,
    progress: 0..100,
    steps: [%Step{}],
    metrics: %{duration: integer(), token_usage: integer()},
    output: String.t() | nil,
    changes: [%Change{}] | nil
  } | nil,

  execution_plan: %{
    steps: [%PlanStep{}],
    estimated_duration: integer()
  } | nil,

  # Context Management
  context_attachments: [
    %{
      id: String.t(),
      type: :code | :state | :metrics,
      name: String.t(),
      content: any()
    }
  ],

  # SSE Connection State
  sse_connection: %{
    status: :connected | :disconnected | :reconnecting,
    consumer_pid: pid() | nil
  },

  events_stream: [%Event{}],
  last_heartbeat: integer() | nil,

  # Timeline & Replay
  timeline: %{
    executions: [%Execution{}],
    selected: String.t() | nil
  },
  replay_step: %Step{} | nil,

  # UI State
  ui_state: %{
    editor_theme: String.t(),
    editor_font_size: integer(),
    collapsed_panels: [atom()],
    timeline_visible: boolean(),
    events_filter: :all | :info | :warning | :error
  },

  active_right_panel: :plan | :result | :diff,
  command_palette_open: boolean()
}
```

#### Event Handlers

| Event | Trigger | Action |
|-------|---------|--------|
| `prompt_changed` | Editor content update | Update prompt state, trigger auto-save |
| `attach_context` | Context selection | Add to context_attachments |
| `detach_context` | Context removal | Remove from context_attachments |
| `analyze_plan` | "Analyze Plan" button | Execute dry-run, show plan panel |
| `execute_prompt` | "Execute" button | Start execution, subscribe to SSE |
| `cancel_execution` | "Cancel" button | Stop execution, cleanup SSE |
| `toggle_panel` | Panel collapse button | Update ui_state.collapsed_panels |
| `switch_right_panel` | Tab selection | Change active_right_panel |
| `toggle_timeline` | Timeline drawer button | Toggle ui_state.timeline_visible |
| `command_palette_open` | Cmd+K | Show command palette modal |
| `timeline_select` | Timeline item click | Load execution for replay |
| `replay_step` | Step navigation | Navigate execution history |

#### Info Handlers (PubSub)

| Message | Source | Action |
|---------|--------|--------|
| `{:sse_event, event}` | SSEConsumer | Update events_stream, handle event type |
| `{:sse_heartbeat, timestamp}` | SSEConsumer | Update last_heartbeat indicator |
| `{:sse_error, reason}` | SSEConsumer | Show error, attempt reconnect |

---

### 2.2 Editor Component: `EditorComponent`

**File**: `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/editor_component.ex`

#### Features

- **Monaco Editor**: Full VS Code editor experience
- **Syntax Highlighting**: Multiple language support
- **Auto-completion**: IntelliSense for prompt templates
- **Multi-cursor**: Advanced editing capabilities
- **Keybindings**: Custom shortcuts (Cmd+K, Cmd+Enter)

#### JavaScript Hook Integration

**Hook**: `PromptEditor` in `/assets/js/hooks/prompt_editor.js`

**Lifecycle**:
1. `mounted()` - Initialize Monaco editor
2. `updated()` - Sync content/theme/fontSize from server
3. `destroyed()` - Dispose editor instance

**Configuration**:
```javascript
{
  language: 'markdown',
  theme: 'vs-dark' | 'vs-light',
  fontSize: 14,
  minimap: { enabled: true },
  wordWrap: 'on',
  automaticLayout: true
}
```

**Custom Actions**:
- `Cmd+K` → Open command palette
- `Cmd+Enter` → Execute prompt
- `Cmd+Shift+P` → Analyze plan

---

### 2.3 Plan Panel Component: `PlanPanelComponent`

**File**: `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/plan_panel_component.ex`

#### Purpose

Display dry-run execution plan from MCP `/exec` with `dry_run: true`.

#### Features

- **Step List**: Sequential execution steps
- **Collapsible Details**: Click to expand step info
- **Resource Requirements**: Tools, permissions, side effects
- **Risk Indicators**: Warning badges for risky operations
- **Duration Estimates**: Per-step and total timing

#### State

```elixir
%{
  plan: %{
    steps: [
      %{
        name: String.t(),
        description: String.t(),
        estimated_duration: integer(),
        tools: [String.t()],
        side_effects: [String.t()],
        risky: boolean()
      }
    ],
    estimated_duration: integer()
  } | nil,
  expanded_steps: MapSet.t(integer())  # Indices of expanded steps
}
```

#### Events

- `toggle_step` - Expand/collapse step details

---

### 2.4 Result Panel Component: `ResultPanelComponent`

**File**: `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/result_panel_component.ex`

#### Purpose

Real-time execution results visualization with streaming updates.

#### Features

- **Live Progress**: Animated progress bar
- **Step Completion**: Real-time step status updates
- **Streaming Steps**: `phx-update="stream"` for efficient rendering
- **Metrics Display**: Duration, token usage
- **Output Rendering**: Syntax-highlighted final output
- **Error Display**: Formatted error messages and stack traces

#### Performance Optimization

**Streaming Collection**:
```elixir
stream(:execution_steps, execution.steps, reset: true)
```

**Benefits**:
- No full re-render on step updates
- Efficient DOM patching (only changed steps)
- Memory-efficient for large executions

#### Real-Time Updates

SSE events trigger step streaming:
```elixir
def handle_info({:sse_event, %{type: "execution.step_complete"}}, socket) do
  socket
  |> update(:execution, &update_step(&1, event.data))
  |> stream_insert(:execution_steps, new_step)
end
```

---

### 2.5 Diff Panel Component: `DiffPanelComponent`

**File**: `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/diff_panel_component.ex`

#### Purpose

Visualize file changes produced by execution.

#### Features

- **Side-by-Side Diff**: Monaco Diff Editor integration
- **Unified Diff**: Traditional diff format
- **Change Statistics**: Additions, deletions, file count
- **File Filtering**: Show only specific change types
- **Syntax Highlighting**: Language-aware diff display

#### Diff Modes

| Mode | Description | Use Case |
|------|-------------|----------|
| `side_by_side` | Before/After split view | Detailed change review |
| `unified` | Traditional diff format | Compact change overview |

#### State

```elixir
%{
  execution: %{
    changes: [
      %{
        file_path: String.t(),
        type: :created | :modified | :deleted,
        before: String.t() | nil,
        after: String.t() | nil,
        stats: %{additions: integer(), deletions: integer()}
      }
    ]
  } | nil,
  diff_mode: :side_by_side | :unified,
  expanded_files: MapSet.t(String.t())  # File paths
}
```

---

### 2.6 Events Stream Component: `EventsStreamComponent`

**File**: `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/events_stream_component.ex`

#### Purpose

Real-time SSE event stream display with filtering and search.

#### Features

- **Streaming Events**: `phx-update="stream"` for 1000+ events
- **Auto-Scroll**: Smart scroll with manual override detection
- **Event Filtering**: By severity (info, warning, error)
- **Search**: Real-time event search with highlighting
- **Export**: JSON and text format export
- **Event Trimming**: Auto-trim to max 1000 events

#### Performance

**Max Events Limit**: 1000 (prevents memory issues)

```elixir
@max_events 1000

filtered_events
|> Enum.take(@max_events)
|> stream(:events_stream, reset: true)
```

#### JavaScript Hook

**Hook**: `EventsAutoScroll`

**Features**:
- Detects manual scrolling vs programmatic scroll
- Auto-scrolls when new events arrive (if not manually scrolled)
- Toggle auto-scroll via button

---

### 2.7 Timeline Component: `TimelineComponent`

**File**: `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/timeline_component.ex`

#### Purpose

Execution history timeline with replay capability.

#### Features

- **Visual Timeline**: Chronological execution list
- **Status Indicators**: Color-coded status dots
- **Execution Selection**: Click to load for replay
- **Pagination**: 20 executions per page
- **Execution Stats**: Duration, steps, changes
- **Comparison**: Compare multiple executions

#### State

```elixir
%{
  executions: [
    %{
      id: String.t(),
      prompt_name: String.t(),
      status: atom(),
      created_at: DateTime.t(),
      stats: %{
        duration: integer(),
        steps_completed: integer(),
        changes: integer()
      }
    }
  ],
  selected: String.t() | nil,
  page: integer(),
  total_pages: integer()
}
```

#### Replay Flow

1. User clicks timeline execution
2. `select_execution` event fired
3. LiveView loads execution state
4. UI updates to show historical results
5. User can navigate through execution steps

---

## 3. SSE Integration Architecture

### 3.1 SSE Consumer

**File**: `/apps/prismatic_web/lib/prismatic_web/channels/sse_consumer.ex`

#### Architecture

```
MCP /mcp/events → SSEConsumer → PubSub → PromptIdeLive → UI
```

#### Features

- **Persistent Connection**: Long-lived HTTP connection to MCP
- **Event Parsing**: SSE format parsing (event, data, id)
- **Reconnection**: Exponential backoff reconnection
- **Last-Event-ID**: Resume from last event after reconnect
- **PubSub Broadcast**: Distribute events to all subscribers

#### Event Flow

1. **Execution Start**: LiveView starts SSEConsumer
2. **Connection Established**: Consumer connects to `/mcp/events`
3. **Event Reception**: SSE events streamed from MCP
4. **Event Parsing**: Parse SSE format into structured events
5. **PubSub Broadcast**: Broadcast to `"mcp:events"` topic
6. **LiveView Reception**: `handle_info({:sse_event, event})`
7. **UI Update**: Component updates with new data

#### SSE Event Format

```
event: execution.progress
data: {"execution_id": "exec_123", "progress": 45}
id: evt_456

event: execution.step_complete
data: {"step": "analyze", "duration": 1200}
id: evt_457

event: heartbeat
data: {"timestamp": 1728000000000}
id: evt_458
```

#### Reconnection Strategy

```elixir
# Exponential backoff: 5s, 10s, 20s, 40s, max 60s
reconnect_interval = min(5000 * 2^attempts, 60_000)
```

#### Configuration

```elixir
config :prismatic_web, :mcp,
  base_url: "http://localhost:4001",
  timeout: 30_000,
  reconnect_interval: 5_000
```

---

### 3.2 Event Types

| Event Type | Data | Action |
|------------|------|--------|
| `execution.progress` | `%{progress: 0..100}` | Update progress bar |
| `execution.step_complete` | `%{step: String.t(), duration: integer()}` | Add to execution steps stream |
| `execution.complete` | `%{output: String.t(), metrics: map()}` | Show final results, switch to result panel |
| `execution.error` | `%{error: String.t(), stack_trace: String.t()}` | Display error, mark execution as failed |
| `heartbeat` | `%{timestamp: integer()}` | Update connection indicator |

---

## 4. State Management Patterns

### 4.1 Temporary vs Persisted State

| State | Storage | Lifetime | Example |
|-------|---------|----------|---------|
| **Temporary** | Socket assigns | Single session | Editor content, UI preferences |
| **Persisted** | Database | Permanent | Saved prompts, execution history |
| **Cached** | ETS/Redis | TTL-based | Recent executions, context attachments |

### 4.2 State Update Patterns

#### Optimistic Updates

```elixir
# Update UI immediately, sync with server later
def handle_event("prompt_changed", %{"content" => content}, socket) do
  {:noreply,
   socket
   |> assign(:prompt, %{socket.assigns.prompt | content: content})
   |> push_event("auto_save_debounce", %{})}
end
```

#### Server-Driven Updates

```elixir
# Wait for server confirmation before updating UI
def handle_info({:sse_event, %{type: "execution.complete"}}, socket) do
  {:noreply,
   socket
   |> assign(:execution, event.data)
   |> put_flash(:info, "Execution completed successfully")}
end
```

---

## 5. Performance Optimization Strategies

### 5.1 Streaming Collections

**Problem**: Re-rendering 1000+ events on each update is slow.

**Solution**: Use `phx-update="stream"` for efficient DOM patching.

```elixir
# Initial setup
stream(:events_stream, initial_events, reset: true)

# Incremental updates (only patch changed items)
stream_insert(:events_stream, new_event)
```

**Benefits**:
- 10x faster rendering for large lists
- Reduced memory usage
- Smooth real-time updates

### 5.2 Efficient Diff Rendering

**Strategy**: Render diffs on-demand (collapsed by default).

```elixir
<%= if MapSet.member?(@expanded_files, file_path) do %>
  <!-- Render expensive diff view -->
<% end %>
```

**Benefits**:
- Lazy loading of diff content
- Reduced initial page load
- Better UX for large changesets

### 5.3 Timeline Pagination

**Strategy**: Paginate execution history (20 per page).

```elixir
@page_size 20

paginated_executions =
  all_executions
  |> Enum.drop((page - 1) * @page_size)
  |> Enum.take(@page_size)
```

**Benefits**:
- Fast initial render
- Manageable DOM size
- Efficient navigation

### 5.4 Event Stream Filtering

**Strategy**: Filter events server-side before streaming.

```elixir
filtered_events =
  all_events
  |> filter_by_severity(filter)
  |> search_events(query)
  |> Enum.take(@max_events)
```

**Benefits**:
- Reduced network traffic
- Faster client-side rendering
- Better search performance

---

## 6. User Interaction Flows

### 6.1 Prompt Editing Flow

```
1. User types in Monaco editor
   ↓
2. `onDidChangeModelContent` fires (debounced)
   ↓
3. JavaScript hook: `pushEvent('prompt_changed', {content})`
   ↓
4. LiveView: `handle_event("prompt_changed", ...)`
   ↓
5. Update socket.assigns.prompt
   ↓
6. Trigger auto-save (debounced 2s)
   ↓
7. Persist to database
```

### 6.2 Execution Flow

```
1. User clicks "Execute" button
   ↓
2. LiveView: `handle_event("execute_prompt", ...)`
   ↓
3. Call MCP /exec endpoint
   ↓
4. Start SSEConsumer for execution_id
   ↓
5. SSE connection established
   ↓
6. Real-time events streamed
   ↓
7. Events broadcast via PubSub
   ↓
8. LiveView receives `{:sse_event, event}`
   ↓
9. Update UI components (progress, steps, results)
   ↓
10. Execution completes
   ↓
11. Stop SSEConsumer
   ↓
12. Show final results
```

### 6.3 Timeline Replay Flow

```
1. User clicks timeline execution
   ↓
2. LiveView: `handle_event("timeline_select", %{id})`
   ↓
3. Load execution from database
   ↓
4. Update socket.assigns.execution
   ↓
5. UI re-renders with historical data
   ↓
6. User navigates steps with `replay_step` event
   ↓
7. Highlight specific step in timeline
```

### 6.4 Context Attachment Flow

```
1. User clicks "Attach Context"
   ↓
2. Command palette opens
   ↓
3. User selects code/state/metrics
   ↓
4. LiveView: `handle_event("attach_context", %{type, id})`
   ↓
5. Fetch context data
   ↓
6. Add to socket.assigns.context_attachments
   ↓
7. Update UI to show attached context
   ↓
8. Include context in next execution
```

---

## 7. LiveView Patterns

### 7.1 `phx-click` - Event Handling

```heex
<button phx-click="execute_prompt">Execute</button>
```

**Handler**:
```elixir
def handle_event("execute_prompt", _params, socket), do: ...
```

### 7.2 `phx-update="stream"` - Efficient Lists

```heex
<div id="events-stream" phx-update="stream">
  <%= for {id, event} <- @streams.events_stream do %>
    <div id={id}><%= event.message %></div>
  <% end %>
</div>
```

**Setup**:
```elixir
stream(:events_stream, events, reset: true)
stream_insert(:events_stream, new_event)
```

### 7.3 `phx-hook` - JavaScript Hooks

```heex
<div phx-hook="PromptEditor" id="editor"></div>
```

**Hook Implementation**:
```javascript
{
  mounted() { /* initialize */ },
  updated() { /* sync state */ },
  destroyed() { /* cleanup */ }
}
```

### 7.4 `phx-click-away` - Modal Closing

```heex
<div phx-click-away="command_palette_close">
  <!-- Modal content -->
</div>
```

### 7.5 `push_event` - Client Commands

```elixir
socket
|> push_event("scroll_to_execution", %{id: execution_id})
```

**JavaScript**:
```javascript
this.handleEvent("scroll_to_execution", ({id}) => {
  document.getElementById(id).scrollIntoView();
});
```

---

## 8. Integration with MCP Backend

### 8.1 API Endpoints

| Endpoint | Method | Purpose |
|----------|--------|---------|
| `/mcp/exec` | POST | Execute prompt (dry_run or live) |
| `/mcp/events` | GET (SSE) | Real-time event stream |
| `/mcp/executions/:id` | GET | Fetch execution details |
| `/mcp/prompts` | GET/POST | List/create prompts |
| `/mcp/context` | GET | Fetch context attachments |

### 8.2 Request/Response Formats

#### Execute Prompt

**Request**:
```json
POST /mcp/exec
{
  "prompt": {
    "content": "Analyze the user behavior...",
    "name": "User Analysis Prompt"
  },
  "context": [
    {"type": "code", "id": "file_123"},
    {"type": "metrics", "id": "metric_456"}
  ],
  "dry_run": false
}
```

**Response**:
```json
{
  "execution_id": "exec_789",
  "status": "running",
  "sse_url": "/mcp/events?execution_id=exec_789"
}
```

#### SSE Events

```
event: execution.progress
data: {"execution_id": "exec_789", "progress": 45, "current_step": "analyze"}
id: evt_1001

event: execution.step_complete
data: {"step": "analyze", "duration": 1234, "output": "Analysis complete"}
id: evt_1002
```

---

## 9. Deployment Considerations

### 9.1 Asset Management

**Monaco Editor**:
- CDN: `https://cdn.jsdelivr.net/npm/monaco-editor@0.45.0/`
- Local: `/assets/monaco-editor/` (recommended for offline support)

**Chart.js**:
- CDN: `https://cdn.jsdelivr.net/npm/chart.js@4.4.0/`
- Local: `/assets/chart.js/`

### 9.2 Performance Targets

| Metric | Target | Measurement |
|--------|--------|-------------|
| Initial Page Load | < 2s | Time to Interactive (TTI) |
| SSE Event Latency | < 100ms | Server → UI update |
| Editor Responsiveness | < 50ms | Keystroke → screen update |
| Diff Rendering | < 500ms | For 1000-line files |
| Timeline Navigation | < 200ms | Click → content loaded |

### 9.3 Browser Compatibility

- **Chrome/Edge**: Full support (Chromium 90+)
- **Firefox**: Full support (Firefox 88+)
- **Safari**: Full support (Safari 14+)
- **Mobile**: Responsive design, touch-optimized

---

## 10. Security Considerations

### 10.1 XSS Prevention

- **Template Escaping**: HEEx automatic HTML escaping
- **CSP Headers**: Content Security Policy for JavaScript
- **Monaco Sandbox**: Isolated editor environment

### 10.2 CSRF Protection

- **Phoenix CSRF**: Automatic CSRF token validation
- **LiveView Socket**: Signed socket connections

### 10.3 SSE Security

- **Authentication**: JWT tokens in SSE requests
- **Authorization**: Per-execution access control
- **Rate Limiting**: Max 100 events/second per connection

---

## 11. Testing Strategy

### 11.1 LiveView Tests

```elixir
defmodule PrismaticWeb.PromptIdeLiveTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  test "renders editor and panels", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/prompt-ide")

    assert html =~ "Prompt Editor"
    assert has_element?(view, "#prompt-editor")
    assert has_element?(view, "#plan-panel")
  end

  test "executes prompt and shows results", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/prompt-ide")

    # Type in editor
    view
    |> element("#prompt-editor")
    |> render_hook("prompt_changed", %{content: "Test prompt"})

    # Click execute
    view
    |> element("button", "Execute")
    |> render_click()

    # Verify execution started
    assert has_element?(view, "[data-status='running']")
  end
end
```

### 11.2 Component Tests

```elixir
test "PlanPanelComponent expands steps", %{conn: conn} do
  {:ok, view, _html} = live_isolated(conn, PlanPanelComponent,
    session: %{"plan" => mock_plan()}
  )

  # Click to expand step
  view
  |> element("button[phx-value-step_index='0']")
  |> render_click()

  # Verify step expanded
  assert has_element?(view, ".step-details")
end
```

### 11.3 JavaScript Hook Tests

```javascript
describe('PromptEditor Hook', () => {
  it('initializes Monaco editor', () => {
    const hook = PromptEditor;
    hook.mounted.call(mockContext);

    expect(monaco.editor.create).toHaveBeenCalled();
  });

  it('sends content changes to LiveView', () => {
    const hook = PromptEditor;
    hook.mounted.call(mockContext);

    hook.editor.setValue('New content');

    expect(mockContext.pushEvent).toHaveBeenCalledWith(
      'prompt_changed',
      { content: 'New content' }
    );
  });
});
```

---

## 12. Future Enhancements

### 12.1 Collaborative Editing

- **Operational Transform**: Multi-user editing with conflict resolution
- **Presence**: Show active users and cursor positions
- **Real-time Comments**: Inline comments and discussions

### 12.2 Advanced Visualizations

- **Execution Graph**: Visual dependency graph of steps
- **Performance Flamegraph**: Execution time breakdown
- **Token Usage Heatmap**: Visualize prompt efficiency

### 12.3 AI-Powered Features

- **Prompt Suggestions**: Auto-complete based on context
- **Error Prediction**: Warn before execution fails
- **Performance Optimization**: Suggest prompt improvements

---

## 13. File Reference Index

### LiveView Files

| File | Purpose | Lines |
|------|---------|-------|
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex` | Root LiveView | ~400 |
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.html.heex` | Root template | ~200 |
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/editor_component.ex` | Editor component | ~80 |
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/plan_panel_component.ex` | Plan panel | ~200 |
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/result_panel_component.ex` | Result panel | ~250 |
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/diff_panel_component.ex` | Diff panel | ~200 |
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/events_stream_component.ex` | Events stream | ~250 |
| `/apps/prismatic_web/lib/prismatic_web/live/prompt_ide/timeline_component.ex` | Timeline | ~200 |

### JavaScript Files

| File | Purpose | Lines |
|------|---------|-------|
| `/apps/prismatic_web/assets/js/hooks/prompt_editor.js` | All JavaScript hooks | ~300 |

### Backend Files

| File | Purpose | Lines |
|------|---------|-------|
| `/apps/prismatic_web/lib/prismatic_web/channels/sse_consumer.ex` | SSE client | ~250 |

---

## 14. Conclusion

This architecture provides a comprehensive, production-ready Prompt-IDE LiveView implementation with:

- ✅ **Real-time capabilities**: SSE streaming, live updates, instant feedback
- ✅ **Advanced editing**: Monaco editor with full IDE features
- ✅ **Performance**: Streaming collections, efficient diff rendering, pagination
- ✅ **UX Excellence**: Responsive design, keyboard shortcuts, command palette
- ✅ **Maintainability**: Clean component separation, documented patterns
- ✅ **Scalability**: Efficient state management, connection pooling, caching

**Next Steps**:
1. Implement remaining function components (context_attachments_panel, command_palette)
2. Add comprehensive test coverage (target: 90%+)
3. Configure Monaco and Chart.js assets
4. Deploy and load test with realistic workloads
5. Gather user feedback and iterate

---

**Document Version**: 1.0.0
**Author**: Claude (Phoenix LiveView Specialist)
**Last Updated**: 2025-10-04

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
