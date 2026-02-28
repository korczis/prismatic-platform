# LLM IRC UI - Implementation Guide

## 📋 Step-by-Step Implementation

This guide walks through implementing the IRC-style LLM UI with test-driven development.

## Phase 1: Backend Stubs (2-3 hours)

### 1.1 Create StubClient

```bash
# Create file
touch apps/prismatic/lib/prismatic/llm/stub_client.ex
```

```elixir
# apps/prismatic/lib/prismatic/llm/stub_client.ex
defmodule Prismatic.LLM.StubClient do
  @moduledoc """
  Stub LLM client for testing IRC-style UI.
  Returns fake data for 4 providers: OpenAI, Anthropic, Google, Mistral.
  """

  @providers [
    %{id: "openai", name: "OpenAI", icon: "cpu-chip", models: ["gpt-4", "gpt-3.5-turbo"]},
    %{id: "anthropic", name: "Anthropic", icon: "sparkles", models: ["claude-3-opus", "claude-3-sonnet"]},
    %{id: "google", name: "Google", icon: "cube", models: ["gemini-pro"]},
    %{id: "mistral", name: "Mistral", icon: "bolt", models: ["mistral-large", "mistral-medium"]}
  ]

  def list_providers, do: @providers

  def capabilities(provider_id) do
    case Enum.find(@providers, &(&1.id == provider_id)) do
      nil -> {:error, :unknown_provider}
      provider -> {:ok, %{
        streaming: true,
        function_calling: true,
        models: provider.models
      }}
    end
  end

  def send(provider, _society, _channel, %{content: "/help"}) do
    {:ok, %{
      role: "system",
      content: "Available commands: /help, /model, /agents, /join, /nick",
      timestamp: DateTime.utc_now(),
      provider: provider
    }}
  end

  def send(provider, _society, _channel, %{content: message}) do
    # Simulate network delay
    Process.sleep(100)

    {:ok, %{
      role: "assistant",
      content: "Response to: #{message}",
      timestamp: DateTime.utc_now(),
      provider: provider,
      model: "#{provider}-model",
      tokens: 150
    }}
  end

  # Add other functions...
end
```

**Test**: `mix test apps/prismatic/test/prismatic/llm/stub_client_test.exs`

### 1.2 Create StubChatLog

```bash
touch apps/prismatic/lib/prismatic/llm/stub_chat_log.ex
```

```elixir
defmodule Prismatic.LLM.StubChatLog do
  @moduledoc """
  In-memory chat log for testing.
  Uses ETS for persistence during test runs.
  """

  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  def init(_) do
    :ets.new(:stub_chat_log, [:named_table, :public, :bag])
    {:ok, %{}}
  end

  def fetch(provider, society, channel, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    :ets.match_object(:stub_chat_log, {{provider, society, channel}, :_})
    |> Enum.map(fn {_key, message} -> message end)
    |> Enum.sort_by(& &1.timestamp, DateTime)
    |> Enum.take(-limit)
  end

  def append(provider, society, channel, message) do
    message = Map.put_new(message, :id, generate_id())
    :ets.insert(:stub_chat_log, {{provider, society, channel}, message})
    :ok
  end

  # Add other functions...
end
```

**Test**: `mix test apps/prismatic/test/prismatic/llm/stub_chat_log_test.exs`

### 1.3 Create StubSocietyDir

```bash
touch apps/prismatic/lib/prismatic/llm/stub_society_dir.ex
```

**Test**: `mix test apps/prismatic/test/prismatic/llm/stub_society_dir_test.exs`

**Checkpoint**: `mix test apps/prismatic/test/prismatic/llm/ --cover`

## Phase 2: LiveView Components (3-4 hours)

### 2.1 Create LLMHubLive

```bash
mkdir -p apps/prismatic_web/lib/prismatic_web/live/llm
touch apps/prismatic_web/lib/prismatic_web/live/llm/hub_live.ex
```

```elixir
defmodule PrismaticWeb.LLM.HubLive do
  use PrismaticWeb, :live_view

  alias Prismatic.LLM.{StubClient, StubSocietyDir}

  def mount(_params, _session, socket) do
    providers = StubClient.list_providers()

    {:ok, assign(socket,
      providers: providers,
      selected_provider: nil,
      societies: []
    )}
  end

  def handle_event("select_provider", %{"provider" => provider_id}, socket) do
    societies = StubSocietyDir.list_societies(provider_id)

    {:noreply, assign(socket,
      selected_provider: provider_id,
      societies: societies
    )}
  end

  def render(assigns) do
    ~H"""
    <div data-testid="llm-hub-container">
      <!-- Provider switcher -->
      <nav aria-label="LLM Navigation">
        <%= for provider <- @providers do %>
          <button
            data-provider={provider.id}
            aria-current={if @selected_provider == provider.id, do: "page"}
            phx-click="select_provider"
            phx-value-provider={provider.id}
          >
            <.icon name={provider.icon} />
            <%= provider.name %>
          </button>
        <% end %>
      </nav>

      <!-- Society list or empty state -->
      <%= if @selected_provider do %>
        <div data-testid="society-list">
          <%= for society <- @societies do %>
            <.link navigate={~p"/llm/#{@selected_provider}/#{society.id}/main"}>
              <%= society.name %>
            </.link>
          <% end %>
        </div>
      <% else %>
        <div data-testid="empty-state">
          <p>Select a provider to get started</p>
        </div>
      <% end %>
    </div>
    """
  end
end
```

**Test**: `mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_hub_live_test.exs`

### 2.2 Create LLMRoomLive

```bash
touch apps/prismatic_web/lib/prismatic_web/live/llm/room_live.ex
```

**Test**: `mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_room_live_test.exs`

### 2.3 Create Components

```bash
mkdir -p apps/prismatic_web/lib/prismatic_web/live/llm/components
touch apps/prismatic_web/lib/prismatic_web/live/llm/components/provider_switcher.ex
touch apps/prismatic_web/lib/prismatic_web/live/llm/components/message_item.ex
touch apps/prismatic_web/lib/prismatic_web/live/llm/components/input_bar.ex
```

**Test**: `mix test apps/prismatic_web/test/components/llm/`

**Checkpoint**: `mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_hub_live_test.exs apps/prismatic_web/test/prismatic_web/live/llm/llm_room_live_test.exs`

## Phase 3: Routes & Navigation (1 hour)

### 3.1 Add Routes

```elixir
# apps/prismatic_web/lib/prismatic_web/router.ex

scope "/llm", PrismaticWeb.LLM do
  pipe_through :browser

  live "/", HubLive, :index
  live "/:provider/:society/:channel", RoomLive, :show
end
```

### 3.2 Update Navigation

```elixir
# apps/prismatic_web/lib/prismatic_web/components/navigation.ex

def main_navbar(assigns) do
  ~H"""
  <!-- Add LLM dropdown -->
  <button id="llm-dropdown-button" data-dropdown-toggle="llm-dropdown">
    LLM
  </button>
  <div id="llm-dropdown">
    <.link navigate={~p"/llm"}>Hub</.link>
  </div>
  """
end
```

**Test**: Visit http://localhost:4000/llm

## Phase 4: Integration & Polish (2-3 hours)

### 4.1 Run Integration Tests

```bash
mix test apps/prismatic_web/test/prismatic_web/live/llm/integration_test.exs
```

Fix any failures.

### 4.2 Add Flowbite Styling

Ensure all components use Flowbite classes:

```heex
<!-- Provider button -->
<button class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5">

<!-- Message item -->
<div class="flex justify-end mb-4">
  <div class="bg-blue-600 text-white rounded-lg p-3 max-w-md">
```

### 4.3 Add Chart.js (if needed)

For real-time metrics:

```javascript
// apps/prismatic_web/assets/js/hooks.js

export const MessageChart = {
  mounted() {
    this.chart = new Chart(this.el, {
      type: 'line',
      data: { /* ... */ }
    })
  },
  updated() {
    this.chart.update()
  }
}
```

### 4.4 Mobile Optimization

Test responsive design:

```bash
# Start server
mix phx.server

# Test in browser at different viewport sizes
# - Desktop: 1920x1080
# - Tablet: 768x1024
# - Mobile: 375x667
```

## Phase 5: Coverage & Quality (1-2 hours)

### 5.1 Generate Coverage Report

```bash
mix test.llm.cover
```

### 5.2 Fix Coverage Gaps

Identify uncovered lines:

```bash
mix coveralls.detail | grep -A5 "Uncovered"
```

Add tests for uncovered code.

### 5.3 Run Quality Checks

```bash
# Format
mix format --check-formatted

# Credo
mix credo --strict

# Warnings
mix test --warnings-as-errors
```

### 5.4 Accessibility Audit

- [ ] All interactive elements have labels
- [ ] Keyboard navigation works
- [ ] ARIA attributes present
- [ ] Color contrast meets WCAG AA
- [ ] Screen reader tested

## Phase 6: CI/CD Setup (1 hour)

### 6.1 GitHub Actions

```yaml
# .github/workflows/llm-ui-tests.yml
name: LLM UI Tests

on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main ]

jobs:
  test:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.15'
          otp-version: '26'

      - name: Install dependencies
        run: mix deps.get

      - name: Run LLM UI tests
        run: |
          mix test apps/prismatic_web/test/prismatic_web/live/llm/ \
            apps/prismatic/test/prismatic/llm/ \
            --cover --warnings-as-errors

      - name: Upload coverage
        uses: codecov/codecov-action@v3
        with:
          files: ./cover/excoveralls.json
```

### 6.2 Pre-commit Hook

```bash
# .git/hooks/pre-commit
#!/bin/sh

echo "Running LLM UI tests..."

mix test \
  apps/prismatic_web/test/prismatic_web/live/llm/ \
  apps/prismatic/test/prismatic/llm/ \
  --failed || exit 1

echo "✅ Tests passed"
```

```bash
chmod +x .git/hooks/pre-commit
```

## Implementation Checklist

### Backend (2-3 hours)
- [ ] StubClient implemented (1 hour)
- [ ] StubChatLog implemented (1 hour)
- [ ] StubSocietyDir implemented (1 hour)
- [ ] Backend tests passing (100% coverage)

### LiveView (3-4 hours)
- [ ] LLMHubLive implemented (1.5 hours)
- [ ] LLMRoomLive implemented (1.5 hours)
- [ ] Components implemented (1 hour)
- [ ] LiveView tests passing (≥90% coverage)

### Routes & Nav (1 hour)
- [ ] Routes added (15 min)
- [ ] Navigation updated (15 min)
- [ ] Breadcrumbs working (30 min)

### Integration (2-3 hours)
- [ ] Integration tests passing (1 hour)
- [ ] Flowbite styling applied (1 hour)
- [ ] Mobile optimization (1 hour)

### Quality (1-2 hours)
- [ ] Coverage ≥90% (1 hour)
- [ ] Quality checks pass (30 min)
- [ ] Accessibility audit (30 min)

### CI/CD (1 hour)
- [ ] GitHub Actions configured (30 min)
- [ ] Pre-commit hook installed (15 min)
- [ ] Documentation updated (15 min)

**Total Estimated Time**: 10-15 hours

## Common Issues & Solutions

### Issue: LiveView connection timeout

**Solution**:
```elixir
# config/dev.exs
config :prismatic_web, PrismaticWebWeb.Endpoint,
  live_view: [signing_salt: "your-salt"],
  debug_errors: true
```

### Issue: Tests fail with "no function clause matching"

**Solution**: Check data-testid attributes match test selectors:
```heex
<!-- Template -->
<div data-testid="llm-hub-container">

<!-- Test -->
assert has_element?(view, "[data-testid=llm-hub-container]")
```

### Issue: Chart.js not updating

**Solution**: Ensure hook is registered:
```javascript
// app.js
import { MessageChart } from "./hooks"

let Hooks = { MessageChart }
let liveSocket = new LiveSocket("/live", Socket, { hooks: Hooks })
```

### Issue: Coverage below 90%

**Solution**: Identify gaps and add targeted tests:
```bash
mix coveralls.detail | grep "0%"
# Add tests for uncovered functions
```

## Success Metrics

### Before Merging PR

✅ **Tests**:
- All tests pass
- Coverage ≥90%
- No warnings

✅ **Quality**:
- Format check passes
- Credo passes (strict)
- No brittle selectors

✅ **Accessibility**:
- Keyboard navigation works
- ARIA labels present
- Screen reader compatible

✅ **Performance**:
- Handles 100+ messages
- Streaming doesn't block UI
- Mobile responsive

✅ **CI/CD**:
- GitHub Actions green
- Pre-commit hook works
- Coverage uploaded

## Next Steps After Implementation

1. **Feature Enhancements**:
   - Add message reactions
   - Implement file uploads
   - Add voice input
   - Theme customization

2. **Performance Optimization**:
   - Virtual scrolling for large message lists
   - Message pagination
   - WebSocket compression

3. **Advanced Features**:
   - Multi-user presence
   - Typing indicators
   - Message threading
   - Search functionality

4. **Production Readiness**:
   - Rate limiting
   - Error tracking (Sentry)
   - Performance monitoring (New Relic)
   - Load testing

---

**Start Implementation**: Follow phases sequentially
**Test Continuously**: Run tests after each phase
**Document Changes**: Update docs as you go
**Seek Help**: Reference [TESTING_PATTERNS.md](./TESTING_PATTERNS.md) for examples

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
