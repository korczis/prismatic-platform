# LLM Hub Navigation Implementation

## Problem Statement

The LLM Hub navigation dropdown had 8 menu items, but items 2-7 (Societies, Agents, Conversations, Memory Management, Cost Tracking, Provider Settings) were all pointing to the same `/llm/hub` URL without any differentiation. Users reported these items as "not working" because clicking them all led to the same view.

## Analysis

### Current Architecture

`LlmHubLive` is designed as a **single comprehensive interface** with:

- **Left Panel**: Societies → Agents → Conversations tree navigation
- **Center Panel**: Chat interface with streaming responses
- **Right Panel**: 3 tabs (Memory, Search, Inspector)

This is a well-designed single-page application pattern, but the navigation dropdown didn't leverage this structure effectively.

## Solution: URL Parameter-Based Deep Linking

### Approach: Phoenix LiveView Best Practice

We implemented **Option C: URL Parameters with Deep Linking** using `handle_params` for stateless routing.

### Why This Approach?

1. **Preserves Single-Page UX** - Maintains the unified hub experience
2. **Enables Direct Navigation** - Users can bookmark/share specific views
3. **SEO-Friendly** - Proper URL structure for search engine indexing
4. **LiveView Best Practice** - Uses `handle_params` as recommended by Phoenix
5. **No Code Duplication** - Avoids creating separate LiveViews for each feature
6. **URL-Driven State** - Navigation state is encoded in URL parameters

## Implementation Details

### 1. Navigation Dropdown URLs

Updated navigation items to use query parameters:

```elixir
items={[
  %{label: "Prompt Library", href: "/llm", description: "Browse and execute 27k+ prompts"},
  %{label: "LLM Hub", href: "/llm/hub", description: "Main LLM management interface"},

  # Focus on specific tree views (left panel)
  %{label: "Societies", href: "/llm/hub?view=societies", description: "Manage LLM societies and groups"},
  %{label: "Agents", href: "/llm/hub?view=agents", description: "Configure and manage LLM agents"},
  %{label: "Conversations", href: "/llm/hub?view=conversations", description: "Chat interface and history"},

  # Focus on right panel tabs
  %{label: "Memory Management", href: "/llm/hub?panel=memory", description: "Agent memory and learning"},
  %{label: "Cost Tracking", href: "/llm/hub?panel=inspector&tab=costs", description: "Usage analytics and billing"},
  %{label: "Provider Settings", href: "/llm/hub?panel=inspector&tab=providers", description: "OpenAI, Anthropic, Ollama, LM Studio"}
]}
```

### 2. URL Parameter Schema

| Parameter | Values | Purpose |
|-----------|--------|---------|
| `view` | `societies`, `agents`, `conversations` | Focus on specific left panel section |
| `panel` | `memory`, `search`, `inspector` | Open and focus right panel tab |
| `tab` | `costs`, `providers`, `memory` | Inspector subtab selection |
| `conversation_id` | UUID | Load specific conversation (existing) |

### 3. handle_params Implementation

Enhanced `handle_params` to process URL parameters through a pipeline:

```elixir
def handle_params(params, _url, socket) do
  socket =
    socket
    |> handle_conversation_param(params)
    |> handle_view_param(params)
    |> handle_panel_param(params)
    |> handle_tab_param(params)

  {:noreply, socket}
end
```

#### View Parameter Handler

Focuses the left panel on a specific section:

```elixir
defp handle_view_param(socket, %{"view" => "societies"}) do
  socket
  |> assign(:left_panel_open, true)
  |> assign(:active_view, :societies)
  |> maybe_select_first_society()
end
```

**Features:**
- Opens left panel if closed
- Sets active view state
- Auto-selects first item if none selected
- Loads related data (agents for societies, conversations for agents)

#### Panel Parameter Handler

Opens and focuses a specific right panel tab:

```elixir
defp handle_panel_param(socket, %{"panel" => "memory"}) do
  socket
  |> assign(:right_panel_open, true)
  |> assign(:right_panel_tab, :memory)
end
```

#### Tab Parameter Handler

Handles inspector subtabs:

```elixir
defp handle_tab_param(socket, %{"tab" => "costs"}) do
  socket
  |> assign(:right_panel_open, true)
  |> assign(:right_panel_tab, :inspector)
  |> assign(:inspector_subtab, :costs)
end
```

### 4. Helper Functions

Auto-selection helpers ensure a good UX when navigating directly to a view:

```elixir
defp maybe_select_first_society(socket) do
  if socket.assigns.current_society == nil and length(socket.assigns.societies) > 0 do
    [first_society | _] = socket.assigns.societies
    agents = load_agents_for_society(first_society.id)

    socket
    |> assign(:current_society, first_society)
    |> assign(:agents, agents)
  else
    socket
  end
end
```

## User Experience

### Navigation Flow Examples

#### Example 1: Direct to Societies
User clicks "Societies" → URL: `/llm/hub?view=societies`

**Result:**
1. Left panel opens (if closed)
2. Societies view is focused
3. First society auto-selected (if none selected)
4. Agents for that society loaded

#### Example 2: Direct to Cost Tracking
User clicks "Cost Tracking" → URL: `/llm/hub?panel=inspector&tab=costs`

**Result:**
1. Right panel opens (if closed)
2. Inspector tab activated
3. Costs subtab displayed

#### Example 3: Bookmarking
User can bookmark: `/llm/hub?view=agents&panel=memory`

**Result:**
1. Both left and right panels configured
2. Agents view + Memory panel visible
3. Consistent state restoration

## Benefits

### 1. URL-Driven State
- Every navigation state has a unique URL
- Users can bookmark specific views
- Browser back/forward works correctly
- Shareable links to specific features

### 2. Progressive Enhancement
- Works without JavaScript (if needed in future)
- Degrades gracefully
- LiveView handles all state management

### 3. Maintainability
- Single LiveView module (no duplication)
- Clear parameter handling pipeline
- Easy to add new parameters
- Testable URL routing logic

### 4. Performance
- No additional HTTP requests
- LiveView handles navigation client-side
- Instant state transitions
- Minimal DOM updates

## Testing

### Manual Testing Checklist

Test each navigation dropdown item:

1. **Prompt Library** (`/llm`) - Separate page ✓
2. **LLM Hub** (`/llm/hub`) - Main interface ✓
3. **Societies** (`/llm/hub?view=societies`) - Left panel societies view
4. **Agents** (`/llm/hub?view=agents`) - Left panel agents view
5. **Conversations** (`/llm/hub?view=conversations`) - Left panel conversations view
6. **Memory Management** (`/llm/hub?panel=memory`) - Right panel memory tab
7. **Cost Tracking** (`/llm/hub?panel=inspector&tab=costs`) - Inspector costs subtab
8. **Provider Settings** (`/llm/hub?panel=inspector&tab=providers`) - Inspector providers subtab

### Expected Behavior

For each URL:
1. Page loads without errors
2. Correct panels open/close
3. Correct tabs activate
4. Auto-selection works (when applicable)
5. Browser back/forward works
6. URLs are bookmarkable

## Future Enhancements

### Potential Additions

1. **Society/Agent/Conversation IDs in URL**
   ```
   /llm/hub?society=uuid&agent=uuid&conversation=uuid
   ```

2. **Search Query Persistence**
   ```
   /llm/hub?panel=search&q=search+terms
   ```

3. **Filter States**
   ```
   /llm/hub?view=conversations&filter=active&sort=date
   ```

4. **Memory View Filters**
   ```
   /llm/hub?panel=memory&type=episodic&date=2025-01-01
   ```

### Alternative Approaches Considered

#### Option A: Separate LiveView Modules
**Rejected because:**
- Code duplication across modules
- Inconsistent UX between pages
- Loss of single-page app benefits
- More complex navigation state management

#### Option B: Client-Side Only (No URL Changes)
**Rejected because:**
- No bookmarkable states
- Poor SEO
- Browser back/forward doesn't work
- Can't share specific views

#### Option C: URL Parameters (CHOSEN)
**Selected because:**
- Best of both worlds
- Follows Phoenix LiveView best practices
- Minimal code changes
- Maximum UX benefits

## Files Modified

1. **`apps/prismatic_web/lib/prismatic_web/components/navigation.ex`**
   - Updated LLM dropdown menu items with query parameters

2. **`apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex`**
   - Enhanced `handle_params` with parameter pipeline
   - Added view/panel/tab parameter handlers
   - Added auto-selection helper functions
   - Added `inspector_subtab` assign to mount

## Conclusion

This implementation provides a clean, maintainable solution that:
- Fixes the "not working" navigation items
- Follows Phoenix LiveView best practices
- Enables bookmarkable/shareable URLs
- Maintains single-page app UX
- Requires minimal code changes
- Is easily extendable for future features

The URL-parameter approach is the recommended pattern for this type of single-page LiveView application with multiple views/panels.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
