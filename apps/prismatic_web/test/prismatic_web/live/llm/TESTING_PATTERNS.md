# LLM IRC UI - Testing Patterns Reference

## Quick Start

```elixir
# Import helpers
import PrismaticWeb.LLMTestHelpers

# Basic flow
{:ok, view, _} = visit_llm_hub(conn)
view |> select_provider("openai") |> click_society("general")
view |> send_message("Hello!")
assert_user_message(view, "Hello!")
assert_eventually(view, "[data-role=assistant]", 2000)
```

## Data Attribute Patterns

### Component Identifiers
```elixir
# Use data-testid for stable component references
"[data-testid=llm-hub-container]"
"[data-testid=llm-room]"
"[data-testid=message-list]"
"[data-testid=message-item]"
"[data-testid=message-form]"
"[data-testid=message-input]"
"[data-testid=send-button]"
"[data-testid=command-autocomplete]"
"[data-testid=empty-state]"
```

### Semantic Data Attributes
```elixir
# Message roles
"[data-role=user]"
"[data-role=assistant]"
"[data-role=system]"

# Context identifiers
"[data-provider=openai]"
"[data-provider=anthropic]"
"[data-provider=google]"
"[data-provider=mistral]"

"[data-society=general]"
"[data-society=research]"

"[data-channel=main]"
"[data-channel=random]"

# Commands
"[data-command=help]"
"[data-command=model]"
"[data-command=agents]"
"[data-command=join]"
"[data-command=nick]"

# Actions
"[data-action=copy]"
"[data-action=delete]"

# State
"[data-streaming=true]"
"[data-selected=true]"
```

### ARIA-based Selectors
```elixir
# Navigation state
"button[aria-current=page]"
"[data-channel=main][aria-current=page]"

# Accessibility
"nav[aria-label='LLM Navigation']"
"nav[aria-label=Breadcrumb]"
"button[aria-label='Send message']"
"[aria-label='Select OpenAI provider']"

# Roles
"[role=log]"           # Message list
"[role=combobox]"      # Autocomplete
"[role=article]"       # Message item
```

## Common Test Patterns

### 1. LiveView Mount & Render
```elixir
test "renders without errors", %{conn: conn} do
  {:ok, view, html} = live(conn, ~p"/llm")

  assert has_element?(view, "[data-testid=llm-hub-container]")
  assert has_element?(view, "nav[aria-label='LLM Navigation']")
end
```

### 2. Element Presence (NOT content)
```elixir
# ✅ GOOD: Test presence with selector
assert has_element?(view, "[data-provider=openai]")
assert has_element?(view, "[data-role=user]")

# ❌ BAD: Test exact text (brittle)
assert html =~ "Welcome to OpenAI"
```

### 3. User Interactions
```elixir
# Click
view
|> element("button[data-provider=openai]")
|> render_click()

# Form submit
view
|> form("[data-testid=message-form]", message: "Hello")
|> render_submit()

# Keyboard
view
|> element("textarea[name=message]")
|> render_hook("keydown", %{"key" => "Enter"})
```

### 4. State Assertions
```elixir
# Selected state
assert has_element?(view, "button[data-provider=openai][aria-current=page]")

# Disabled state
assert has_element?(view, "button[type=submit][disabled]")
refute has_element?(view, "button[type=submit]:not([disabled])")

# Visibility
assert has_element?(view, "[data-testid=command-autocomplete]")
refute has_element?(view, "[data-testid=command-autocomplete]")
```

### 5. Async Operations
```elixir
# Wait for element to appear
assert_eventually(view, "[data-role=assistant]", 2000)

# Custom wait loop
wait_for_element(view, "[data-streaming=true]", 500)

# Stream response
view |> send_message("Test")
assert_eventually(view, "[data-role=assistant]", 2000)
refute has_element?(view, "[data-streaming=true]")
```

### 6. Message Role Testing
```elixir
# User message: right-aligned, blue
assert has_element?(view, "[data-role=user].justify-end")
assert has_element?(view, "[data-role=user] .bg-blue-600")

# Assistant message: left-aligned, gray
assert has_element?(view, "[data-role=assistant].justify-start")
assert has_element?(view, "[data-role=assistant] .bg-gray-700")

# System message: centered, yellow
assert has_element?(view, "[data-role=system].justify-center")
assert has_element?(view, "[data-role=system] .bg-yellow-600")
```

### 7. Count Assertions
```elixir
# Using helper
assert count_messages(view, role: "user") == 3

# Using element count
assert_element_count(view, "[data-testid=message-item]", 5)

# Manual count
html = render(view)
{:ok, document} = Floki.parse_document(html)
count = document |> Floki.find("[data-role=user]") |> length()
assert count == 3
```

### 8. CSS Class Assertions
```elixir
# Helper method
assert_has_class(view, "[data-role=user]", "justify-end")

# Manual check
html = render(view)
assert html =~ ~r/data-role="user".*class="[^"]*justify-end/s
```

### 9. Navigation Testing
```elixir
# Click and assert redirect
view |> click_channel("random")
assert_redirected(view, ~r|/llm/openai/general/random|)

# Follow redirect
{:ok, new_view, _} = visit_llm_room(conn, "openai", "general", "random")
assert_channel_active(new_view, "random")
```

### 10. Slash Command Testing
```elixir
# Send command
view |> send_command("/help")

# Assert system message
assert has_element?(view, "[data-role=system]")

# Autocomplete
view |> type_message("/")
assert_autocomplete_visible(view)

view |> type_message("/hel")
assert has_element?(view, "[data-command=help]")
```

## Component Template Requirements

### LiveView Data Attributes
```heex
<!-- Hub container -->
<div data-testid="llm-hub-container">
  <!-- Provider buttons -->
  <button
    data-provider={@provider.id}
    aria-current={if @selected == @provider.id, do: "page"}
    phx-click="select_provider"
  >

  <!-- Society list -->
  <div data-testid="society-list">
    <div data-society={@society.id}>
```

```heex
<!-- Room container -->
<div data-testid="llm-room">
  <!-- Message list -->
  <div data-testid="message-list" role="log">
    <!-- Message items -->
    <%= for message <- @messages do %>
      <div data-testid="message-item" data-role={message.role} role="article">
        <time datetime={message.timestamp} data-testid="message-timestamp">
        <div data-testid="message-content">
        <button data-action="copy" phx-value-id={message.id}>
    <% end %>

  <!-- Channel list -->
  <div data-testid="channel-list">
    <a data-channel={@channel.id} aria-current={if @active, do: "page"}>
```

```heex
<!-- Input bar -->
<form data-testid="message-form" phx-submit="send_message">
  <textarea
    name="message"
    id="message-input"
    data-testid="message-input"
  />

  <button
    type="submit"
    data-testid="send-button"
    disabled={@message_empty}
  />

  <div data-testid="char-count">

  <!-- Autocomplete -->
  <div data-testid="command-autocomplete" role="combobox">
    <%= for cmd <- @commands do %>
      <div
        data-command={cmd.name}
        data-selected={@selected_index == @index}
        phx-click="insert_command"
      />
    <% end %>
```

## Accessibility Testing Patterns

### ARIA Attributes
```elixir
# Navigation
assert has_element?(view, "nav[aria-label='LLM Navigation']")
assert has_element?(view, "nav[aria-label=Breadcrumb]")

# Current page
assert has_element?(view, "[aria-current=page]")

# Form labels
assert has_element?(view, "label[for=message-input]")

# Combobox (autocomplete)
assert has_element?(view, "[role=combobox]")
assert has_element?(view, "[aria-autocomplete=list]")
assert has_element?(view, "[aria-expanded=true]")

# Live regions
assert has_element?(view, "[aria-live=polite]")
```

### Keyboard Navigation
```elixir
# Focus management
view |> press_key("Tab")
view |> press_key("Enter")

# Shortcuts
view |> press_key("/")  # Open autocomplete
assert_autocomplete_visible(view)

# Arrow keys (autocomplete navigation)
view |> press_key("ArrowDown")
assert has_element?(view, "[data-selected=true]")
```

## Performance Testing Patterns

### Large Data Sets
```elixir
test "handles 100 messages", %{conn: conn} do
  # Pre-populate
  messages = create_test_messages(100)

  # (Stub returns these)
  {:ok, view, _} = visit_llm_room(conn, "openai", "general", "main")

  # Still responsive
  view |> send_message("Message 101")
  assert_user_message(view, "Message 101")
end
```

### Streaming Performance
```elixir
test "streaming doesn't block UI", %{conn: conn} do
  {:ok, view, _} = visit_llm_room(conn, "openai", "general", "main")

  view |> send_message("Long response")

  # Can interact while streaming
  assert has_element?(view, "textarea[name=message]:not([disabled])")

  # Eventually completes
  assert_eventually(view, "[data-role=assistant]", 2000)
end
```

## Error Handling Patterns

### Network Errors
```elixir
test "displays error on network failure", %{conn: conn} do
  # Mock network error
  # (Requires test double)

  {:ok, view, _} = visit_llm_room(conn, "openai", "general", "main")
  view |> send_message("Test")

  # Error alert
  assert has_element?(view, "[data-testid=error-alert]")
  assert has_element?(view, "[role=alert]")
end
```

### Validation Errors
```elixir
test "prevents empty message send", %{conn: conn} do
  {:ok, view, _} = visit_llm_room(conn, "openai", "general", "main")

  # Send button disabled
  assert_send_disabled(view)

  # Type message
  view |> type_message("Test")

  # Send enabled
  assert_send_enabled(view)
end
```

## Mobile Testing Patterns

### Responsive Layout
```elixir
# Collapsed sidebar on mobile
assert has_element?(view, "[data-testid=channel-list].hidden.md:block")

# Touch targets
assert has_element?(view, "button.min-h-[44px]")
```

### Viewport Simulation
```elixir
# Requires browser testing tool
# In LiveView tests, verify classes exist
assert has_element?(view, ".sm\\:hidden")
assert has_element?(view, ".md\\:flex")
```

## Integration Flow Patterns

### Full User Journey
```elixir
test "complete workflow", %{conn: conn} do
  # 1. Hub
  {:ok, view, _} = visit_llm_hub(conn)

  # 2. Select provider
  view |> select_provider("openai")
  assert_provider_selected(view, "openai")

  # 3. Select society
  view |> click_society("general")

  # 4. In room
  assert has_element?(view, "[data-testid=llm-room]")

  # 5. Send message
  view |> send_message("Hello")
  assert_user_message(view, "Hello")

  # 6. Receive response
  assert_eventually(view, "[data-role=assistant]", 2000)
end
```

### Multi-Channel Flow
```elixir
test "channel isolation", %{conn: conn} do
  # Channel A
  {:ok, view, _} = visit_llm_room(conn, "openai", "general", "main")
  view |> send_message("Main message")

  # Switch to Channel B
  view |> click_channel("random")

  # Main message not visible
  refute has_element?(view, "[data-testid=message-item]")

  # Send in random
  view |> send_message("Random message")
  assert_user_message(view, "Random message")
end
```

## Test Fixtures

### Sample Messages
```elixir
# Single message
message = test_message(
  role: "user",
  content: "Test",
  timestamp: ~U[2025-10-05 12:00:00Z]
)

# Batch messages
messages = create_test_messages(10, role: "assistant")

# With all fields
full_message = test_message(
  id: "msg-123",
  role: "assistant",
  content: "Response",
  timestamp: ~U[2025-10-05 12:00:00Z],
  model: "gpt-4",
  tokens: 150
)
```

### Sample Providers
```elixir
providers = [
  %{id: "openai", name: "OpenAI", icon: "cpu-chip"},
  %{id: "anthropic", name: "Anthropic", icon: "sparkles"},
  %{id: "google", name: "Google", icon: "cube"},
  %{id: "mistral", name: "Mistral", icon: "bolt"}
]
```

## Debugging Test Failures

### Inspect HTML
```elixir
# Print rendered HTML
html = render(view)
IO.puts(html)

# Write to file
File.write!("/tmp/test-output.html", html)
```

### Check Element Existence
```elixir
# List all matching elements
html = render(view)
{:ok, document} = Floki.parse_document(html)
elements = Floki.find(document, "[data-role]")
IO.inspect(elements, label: "Messages")
```

### Verify Selector
```elixir
# Test selector incrementally
assert has_element?(view, "[data-role]")
assert has_element?(view, "[data-role=user]")
assert has_element?(view, "[data-role=user].justify-end")
```

### Check Event Handlers
```elixir
# Verify phx-click present
html = render(view)
assert html =~ "phx-click=\"select_provider\""
assert html =~ "phx-value-provider=\"openai\""
```

## Coverage Commands

```bash
# Run with coverage
MIX_ENV=test mix test --cover

# Detailed coverage
MIX_ENV=test mix coveralls.detail

# HTML report
MIX_ENV=test mix coveralls.html
open cover/excoveralls.html

# Watch mode
mix test.watch apps/prismatic_web/test/prismatic_web/live/llm/

# Specific tag
MIX_ENV=test mix test --only llm_ui
```

## Quick Reference Card

| Pattern | Example |
|---------|---------|
| **Visit hub** | `visit_llm_hub(conn)` |
| **Visit room** | `visit_llm_room(conn, "openai", "general", "main")` |
| **Select provider** | `view |> select_provider("openai")` |
| **Send message** | `view |> send_message("Hello")` |
| **Send command** | `view |> send_command("/help")` |
| **Assert user msg** | `assert_user_message(view, "Hello")` |
| **Assert assistant** | `assert_assistant_message(view)` |
| **Assert system** | `assert_system_message(view)` |
| **Wait for element** | `assert_eventually(view, "[data-role=assistant]", 2000)` |
| **Count messages** | `count_messages(view, role: "user")` |
| **Click channel** | `view |> click_channel("random")` |
| **Assert provider** | `assert_provider_selected(view, "openai")` |
| **Assert channel** | `assert_channel_active(view, "main")` |
| **Autocomplete visible** | `assert_autocomplete_visible(view)` |
| **Send disabled** | `assert_send_disabled(view)` |
| **Element count** | `assert_element_count(view, "[data-provider]", 4)` |

---

**Remember**: Test behavior, not implementation. Use stable selectors (data-testid, data-role, ARIA). Avoid brittle text matching.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
