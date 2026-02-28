# LLM IRC-Style UI - Test Suite

**Comprehensive testing strategy for IRC-style LLM user interface with ≥90% coverage.**

## 📋 Quick Links

- **[TEST_SUMMARY.md](./TEST_SUMMARY.md)** - Complete test strategy overview
- **[TESTING_PATTERNS.md](./TESTING_PATTERNS.md)** - Code patterns and examples
- **[RUN_TESTS.md](./RUN_TESTS.md)** - Commands and execution guide

## 🎯 Coverage Targets

| Component          | Target | Type        |
|-------------------|--------|-------------|
| LiveViews         | ≥90%   | Integration |
| Components        | ≥85%   | Unit        |
| Behaviours        | 100%   | Contract    |
| Integration Flows | ≥90%   | E2E         |
| **Overall**       | **≥90%** | **All**   |

## 🏗️ Test Structure

### LiveView Tests
```
apps/prismatic_web/test/prismatic_web/live/llm/
├── llm_hub_live_test.exs           # Hub page (provider selection)
├── llm_room_live_test.exs          # Chat room (messaging)
└── integration_test.exs            # Full user flows
```

### Component Tests
```
apps/prismatic_web/test/components/llm/
├── provider_switcher_test.exs      # Provider selection UI
├── society_list_test.exs           # Society/channel lists
├── channel_list_test.exs           # Channel sidebar
├── message_item_test.exs           # Message rendering
├── input_bar_test.exs              # Input + autocomplete
└── empty_state_test.exs            # Empty state UI
```

### Backend Tests
```
apps/prismatic/test/prismatic/llm/
├── stub_client_test.exs            # LLM client behaviour
├── stub_chat_log_test.exs          # Message persistence
└── stub_society_dir_test.exs       # Society/channel directory
```

### Test Helpers
```
apps/prismatic_web/test/support/
└── llm_test_helpers.ex             # Shared utilities
```

## 🚀 Quick Start

### 1. Run Full Suite
```bash
# All LLM tests
mix test.llm

# With coverage
mix test.llm.cover

# Watch mode (TDD)
mix test.llm.watch
```

### 2. Run by Category
```bash
# LiveView only
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_hub_live_test.exs

# Components only
MIX_ENV=test mix test apps/prismatic_web/test/components/llm/

# Backend only
MIX_ENV=test mix test apps/prismatic/test/prismatic/llm/
```

### 3. Run by Tag
```bash
# LLM UI tests
mix test --only llm_ui

# Integration tests
mix test --only integration

# Backend tests
mix test --only llm_backend
```

## 📝 Key Test Patterns

### Element Presence (NOT text content)
```elixir
# ✅ GOOD: Test presence with data attributes
assert has_element?(view, "[data-testid=llm-hub-container]")
assert has_element?(view, "[data-role=user]")
assert has_element?(view, "[data-provider=openai][aria-current=page]")

# ❌ BAD: Brittle text matching
assert html =~ "Welcome to OpenAI"
```

### Message Role Assertions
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

### Async Operations
```elixir
# Wait for streaming response
view |> send_message("Hello")
assert_eventually(view, "[data-role=assistant]", 2000)

# Wait for specific element
wait_for_element(view, "[data-streaming=true]", 500)
```

### Using Test Helpers
```elixir
import PrismaticWeb.LLMTestHelpers

# Navigate
{:ok, view, _} = visit_llm_hub(conn)
{:ok, view, _} = visit_llm_room(conn, "openai", "general", "main")

# Interact
view |> select_provider("openai")
view |> click_society("general")
view |> send_message("Hello!")
view |> send_command("/help")

# Assert
assert_user_message(view, "Hello!")
assert_assistant_message(view)
assert_system_message(view)
assert_provider_selected(view, "openai")
assert_channel_active(view, "main")
```

## 🎨 Data Attributes for Templates

### Required LiveView Attributes
```heex
<!-- Hub -->
<div data-testid="llm-hub-container">
  <button data-provider={@id} aria-current={@selected}>
  <div data-testid="society-list">

<!-- Room -->
<div data-testid="llm-room">
  <div data-testid="message-list" role="log">
    <div data-testid="message-item" data-role={@role}>
  <div data-testid="channel-list">
    <a data-channel={@id} aria-current={@active}>

<!-- Input -->
<form data-testid="message-form">
  <textarea data-testid="message-input" name="message">
  <button data-testid="send-button" type="submit">
  <div data-testid="command-autocomplete" role="combobox">
    <div data-command={@name}>
```

### State Indicators
```heex
<!-- Streaming -->
<div data-streaming="true">

<!-- Selected -->
<div data-selected="true">

<!-- Actions -->
<button data-action="copy" phx-value-id={@id}>
<button data-action="delete" phx-value-id={@id}>
```

## 🧪 Test Categories

### 1. LiveView Tests (≥90% coverage)

**llm_hub_live_test.exs**:
- Mount & render
- Provider switching
- Society selection
- Navigation
- Accessibility
- Loading states
- Error handling

**llm_room_live_test.exs**:
- Mount & context display
- Message sending/receiving
- Slash commands (/help, /model, /agents, /join, /nick)
- Autocomplete
- Message rendering (user/assistant/system)
- Channel sidebar
- Accessibility
- Performance

### 2. Component Tests (≥85% coverage)

**message_item_test.exs**:
- User/assistant/system message styling
- Timestamp formatting
- Copy button
- Content rendering
- Streaming indicator
- Metadata display
- Accessibility

**input_bar_test.exs**:
- Textarea render
- Character count
- Send button states
- Slash command autocomplete
- Keyboard shortcuts
- Accessibility

### 3. Backend Tests (100% coverage)

**stub_client_test.exs**:
- list_providers/0 (4 providers)
- capabilities/1 (features per provider)
- send/4 (message handling)
- stream_send/4 (streaming)
- suggestions/2 (contextual prompts)
- Slash command handling

**stub_chat_log_test.exs**:
- fetch/4 (pagination, filtering)
- append/4 (message storage)
- count/3 (message counts)
- delete/4 (message deletion)
- clear/3 (channel clearing)
- search/4 (content search)

**stub_society_dir_test.exs**:
- list_societies/1
- list_channels/2
- create_channel/3
- mark_read/3
- mark_unread/4
- get_society/2
- get_channel/3
- Search functions

### 4. Integration Tests (≥90% coverage)

**integration_test.exs**:
- Full user flow (hub → provider → channel → message)
- Provider switching
- Channel navigation
- Slash command sequences
- Real-time updates
- Breadcrumb navigation
- Error handling
- Accessibility compliance
- Performance (100+ messages)
- Mobile responsiveness

## 📊 Coverage Reports

### Generate Reports
```bash
# HTML report (interactive)
mix coveralls.html
open cover/excoveralls.html

# Terminal report
mix coveralls.detail

# JSON (for CI)
mix coveralls.json
```

### Coverage Thresholds
```bash
# Fail if below 90%
mix coveralls --min-coverage 90
```

## 🔧 Development Workflow

### TDD Workflow
```bash
# 1. Watch tests
mix test.watch apps/prismatic_web/test/prismatic_web/live/llm/

# 2. Write failing test
# 3. Implement feature
# 4. Make test pass
# 5. Refactor
# 6. Repeat
```

### Pre-commit Checks
```bash
# Run before committing
mix format --check-formatted
mix credo --strict
mix test.llm --warnings-as-errors
```

### CI Pipeline
```bash
# Full CI check
mix ci
```

## 🐛 Debugging

### Print HTML
```elixir
test "debug", %{conn: conn} do
  {:ok, view, html} = live(conn, ~p"/llm")
  IO.puts("\n=== HTML ===\n#{html}\n")
end
```

### Save to File
```elixir
html = render(view)
File.write!("/tmp/test.html", html)
```

### IEx Session
```bash
MIX_ENV=test iex -S mix test --trace

# In test, add:
require IEx; IEx.pry
```

### Check Selector
```elixir
# Incremental verification
assert has_element?(view, "[data-role]")
assert has_element?(view, "[data-role=user]")
assert has_element?(view, "[data-role=user].justify-end")
```

## 📚 Documentation

### Complete Guides
- **[TEST_SUMMARY.md](./TEST_SUMMARY.md)** - Full test strategy, structure, coverage targets
- **[TESTING_PATTERNS.md](./TESTING_PATTERNS.md)** - Code patterns, selectors, examples
- **[RUN_TESTS.md](./RUN_TESTS.md)** - Commands, aliases, CI/CD setup

### Quick Reference
- **Data Attributes**: [TESTING_PATTERNS.md#data-attribute-patterns](./TESTING_PATTERNS.md#data-attribute-patterns)
- **CSS Selectors**: [TESTING_PATTERNS.md#common-test-patterns](./TESTING_PATTERNS.md#common-test-patterns)
- **Test Helpers**: [TESTING_PATTERNS.md#quick-reference-card](./TESTING_PATTERNS.md#quick-reference-card)
- **Coverage Commands**: [RUN_TESTS.md#coverage-reports](./RUN_TESTS.md#coverage-reports)

## ✅ Success Criteria

### Before Merging PR

- [ ] All tests pass: `mix test.llm`
- [ ] Coverage ≥90%: `mix coveralls.detail`
- [ ] No warnings: `mix test --warnings-as-errors`
- [ ] Format OK: `mix format --check-formatted`
- [ ] Credo OK: `mix credo --strict`
- [ ] CI passes: `mix ci`

### Coverage Breakdown

- [ ] LiveViews: ≥90%
- [ ] Components: ≥85%
- [ ] Behaviours: 100%
- [ ] Integration: ≥90%

### Quality Gates

- [ ] No brittle selectors (all data-testid based)
- [ ] Accessibility verified (ARIA, keyboard nav)
- [ ] Performance validated (100+ messages)
- [ ] Error handling tested
- [ ] Mobile responsive verified

## 🚦 Test Status

Current status: **NOT YET IMPLEMENTED**

### Implementation Checklist

**Phase 1: Setup**
- [ ] Install dependencies (if needed)
- [ ] Configure mix aliases
- [ ] Set up test database

**Phase 2: Backend (100% coverage)**
- [ ] Implement StubClient
- [ ] Implement StubChatLog
- [ ] Implement StubSocietyDir
- [ ] Run backend tests

**Phase 3: Components (≥85% coverage)**
- [ ] Implement ProviderSwitcher
- [ ] Implement MessageItem
- [ ] Implement InputBar
- [ ] Implement other components
- [ ] Run component tests

**Phase 4: LiveViews (≥90% coverage)**
- [ ] Implement LLMHubLive
- [ ] Implement LLMRoomLive
- [ ] Add data-testid attributes
- [ ] Run LiveView tests

**Phase 5: Integration (≥90% coverage)**
- [ ] End-to-end flows
- [ ] Error handling
- [ ] Performance testing
- [ ] Run integration tests

**Phase 6: Coverage**
- [ ] Generate coverage report
- [ ] Fix gaps (if any)
- [ ] Achieve ≥90% overall

**Phase 7: CI/CD**
- [ ] Set up GitHub Actions
- [ ] Add pre-commit hooks
- [ ] Configure coverage reporting

## 📞 Support

### Common Issues

**Tests won't run**:
```bash
mix deps.get
mix compile
MIX_ENV=test mix ecto.reset
```

**Coverage not generating**:
- Check `mix.exs` has `test_coverage: [tool: ExCoveralls]`
- Ensure `excoveralls` in dependencies

**Tests fail randomly**:
- Use `--max-cases 1` to debug
- Check for race conditions
- Ensure proper test isolation

### Get Help

1. Check [TESTING_PATTERNS.md](./TESTING_PATTERNS.md) for examples
2. Review [RUN_TESTS.md](./RUN_TESTS.md) for commands
3. Search existing tests for similar patterns
4. Ask in #testing Slack channel

---

**Quick Start**: `mix test.llm`
**Coverage**: `mix test.llm.cover`
**Watch**: `mix test.llm.watch`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
