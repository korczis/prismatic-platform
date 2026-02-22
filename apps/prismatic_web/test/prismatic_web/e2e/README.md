# End-to-End Browser Automation Tests

This directory contains Wallaby-based end-to-end tests that simulate real user interactions with the browser.

## Overview

E2E tests provide the highest level of confidence by testing the entire application stack:
- Phoenix LiveView server
- WebSocket connections
- JavaScript hooks and Chart.js integrations
- Real-time data updates
- User workflows from start to finish

## Prerequisites

### 1. ChromeDriver Installation

**macOS:**
```bash
brew install chromedriver

# If you encounter security warnings:
xattr -d com.apple.quarantine $(which chromedriver)
```

**Linux:**
```bash
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install chromium-chromedriver

# Or download manually:
wget https://chromedriver.storage.googleapis.com/LATEST_RELEASE
# Download the version matching your Chrome version
```

**Verify Installation:**
```bash
chromedriver --version
# Should output: ChromeDriver X.X.XXXX (XXXX)
```

### 2. Chrome/Chromium Browser

Ensure Chrome or Chromium is installed on your system. Wallaby will use this for automation.

### 3. Database Setup

```bash
# Create test database
MIX_ENV=test mix ecto.create

# Run migrations
MIX_ENV=test mix ecto.migrate
```

## Running Tests

### Run All E2E Tests

```bash
# From project root
mix test --only e2e

# From prismatic_web directory
cd apps/prismatic_web
mix test --only e2e
```

### Run Specific Test File

```bash
mix test test/prismatic_web/e2e/dashboard_e2e_test.exs
```

### Run Specific Test

```bash
# Using line number
mix test test/prismatic_web/e2e/dashboard_e2e_test.exs:45

# Using test name (partial match)
mix test --only feature:"user visits dashboard"
```

### Run with Visible Browser (Non-Headless)

```bash
# See the browser in action
WALLABY_HEADLESS=false mix test --only e2e
```

### Enable Screenshots on Failure

```bash
# Screenshots saved to tmp/wallaby_screenshots/
WALLABY_SCREENSHOT_ON_FAILURE=true mix test --only e2e
```

### Verbose Output

```bash
# See detailed logs
mix test --only e2e --trace
```

## Test Files

### `dashboard_e2e_test.exs`

Comprehensive E2E tests for the Dashboard LiveView, covering:

#### A. Dashboard Navigation & Overview
- Page load and title verification
- System overview cards display
- Navigation links functionality
- Breadcrumbs and layout

#### B. Real-time Data Updates
- Operations per second metric updates
- Chart rendering and updates
- System health metrics
- WebSocket subscriptions

#### C. Adapter Management Workflow
- Empty state display
- Adapter table rendering
- Status indicators
- Performance metrics display
- Row click navigation
- Refresh functionality

#### D. Interactive Elements
- Quick action buttons
- Link navigation
- Chart interactions
- Hover states

#### E. Error Handling & Edge Cases
- Empty data states
- Missing metrics
- Loading indicators
- Network delays

#### F. Chart Interactions
- Operations chart rendering
- Latency chart rendering
- Chart loading states
- Canvas element verification

#### G. System Metrics Overview
- Active adapters count
- Operations per second
- Average latency
- Error rate
- Trend indicators

#### H. Responsive Design & Accessibility
- Responsive grid layout
- Semantic HTML
- Screen reader text
- Navigation elements

#### I. Performance & Loading
- Page load time benchmarks
- Multiple adapters rendering
- Non-blocking UI updates

## Writing New E2E Tests

### Basic Structure

```elixir
defmodule PrismaticWeb.E2E.MyFeatureTest do
  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Query
  import Wallaby.Browser

  @moduletag :e2e

  describe "My Feature" do
    feature "user can do something", %{session: session} do
      session
      |> visit("/path")
      |> assert_has(css("h1", text: "Title"))
      |> click(button("Submit"))
      |> assert_has(css("[role='alert']", text: "Success"))
    end
  end
end
```

### Best Practices

#### 1. Use Descriptive Test Names

```elixir
# Good
feature "user creates adapter and sees it in the list", %{session: session} do

# Bad
feature "test adapter creation", %{session: session} do
```

#### 2. Use Data Attributes for Stable Selectors

```elixir
# Good - semantic and stable
|> assert_has(css("[data-testid='dashboard-overview']"))
|> click(button("Refresh"))

# Bad - brittle CSS selectors
|> assert_has(css(".grid > div:nth-child(2) > .card"))
```

#### 3. Wait for Asynchronous Operations

```elixir
# Use timeouts for slow operations
|> assert_has(css(".loading-spinner"), timeout: @default_timeout)
|> assert_has(css(".chart canvas"), timeout: @chart_timeout)

# Or use explicit waits
|> Process.sleep(2000)
```

#### 4. Clean Up Test Data

```elixir
setup do
  # Create test data
  adapter = create_test_adapter("ets", "Test Cache")

  on_exit(fn ->
    # Clean up
    Adapters.delete_adapter(adapter.id)
  end)

  {:ok, adapter: adapter}
end
```

#### 5. Use Helper Functions

```elixir
defp create_test_adapter(type, name, opts \\ []) do
  attrs = %{
    name: name,
    type: type,
    config: %{},
    healthy: Keyword.get(opts, :healthy, true)
  }

  {:ok, adapter} = Adapters.create_adapter(attrs)
  adapter
end
```

### Common Patterns

#### Verify Navigation

```elixir
session
|> visit("/dashboard")
|> click(link("View Details"))
|> assert_has(css("h1", text: "Adapter Details"), timeout: 5000)
```

#### Fill and Submit Forms

```elixir
session
|> visit("/adapters/new")
|> fill_in(text_field("Name"), with: "My Adapter")
|> fill_in(text_field("Type"), with: "ets")
|> click(button("Create Adapter"))
|> assert_has(css("[role='alert']", text: "Adapter created"))
```

#### Verify Real-time Updates

```elixir
# Get initial value
initial_value = session |> find(css("#metric-value")) |> text()

# Wait for update cycle
Process.sleep(3000)

# Verify element still present and potentially updated
session
|> assert_has(css("#metric-value"))
```

#### Handle Modals

```elixir
session
|> click(button("Add Adapter"))
|> assert_has(css("[data-testid='modal']"))
|> fill_in(text_field("Name"), with: "Test")
|> click(button("Save"))
|> refute_has(css("[data-testid='modal']"))
```

#### Take Screenshots for Debugging

```elixir
session
|> visit("/dashboard")
|> take_screenshot(name: "dashboard_initial")
|> click(button("Refresh"))
|> take_screenshot(name: "dashboard_after_refresh")
```

## Debugging Failed Tests

### 1. Enable Screenshots

```bash
WALLABY_SCREENSHOT_ON_FAILURE=true mix test --only e2e
# Check tmp/wallaby_screenshots/
```

### 2. Run in Visible Browser

```bash
WALLABY_HEADLESS=false mix test test/path/to/test.exs:LINE_NUMBER
```

### 3. Add Debug Output

```elixir
session
|> visit("/dashboard")
|> IO.inspect(label: "Session after visit")
|> find(css(".metric-value"))
|> IO.inspect(label: "Found element")
```

### 4. Increase Timeouts

```elixir
# For slow operations
|> assert_has(css(".slow-element"), timeout: 30_000)
```

### 5. Check Phoenix Logs

```bash
# Run with detailed logging
mix test --only e2e --trace
```

## CI/CD Integration

### GitLab CI

```yaml
e2e_tests:
  stage: test
  services:
    - postgres:14
  variables:
    CI: "true"
    WALLABY_HEADLESS: "true"
    MIX_ENV: test
  before_script:
    - apt-get update -qq && apt-get install -y chromium-chromedriver
    - mix deps.get
    - mix ecto.create
    - mix ecto.migrate
  script:
    - mix test --only e2e
  artifacts:
    when: on_failure
    paths:
      - tmp/wallaby_screenshots/
    expire_in: 1 week
```

### GitHub Actions

```yaml
- name: Run E2E Tests
  env:
    CI: true
    WALLABY_HEADLESS: true
    MIX_ENV: test
  run: |
    sudo apt-get update
    sudo apt-get install -y chromium-chromedriver
    mix deps.get
    mix ecto.create
    mix ecto.migrate
    mix test --only e2e

- name: Upload Screenshots
  if: failure()
  uses: actions/upload-artifact@v3
  with:
    name: wallaby-screenshots
    path: tmp/wallaby_screenshots/
```

## Troubleshooting

### ChromeDriver Version Mismatch

**Error:** `session not created: This version of ChromeDriver only supports Chrome version XX`

**Solution:**
```bash
# Update ChromeDriver
brew upgrade chromedriver

# Or install specific version
brew install chromedriver@XX
```

### Port Already in Use

**Error:** `Port 4002 already in use`

**Solution:**
```bash
# Find and kill process using port
lsof -ti:4002 | xargs kill -9

# Or change test port in config/test.exs
config :prismatic_web, PrismaticWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4003]
```

### Database Connection Issues

**Error:** `connection refused - :econnrefused`

**Solution:**
```bash
# Ensure PostgreSQL is running
brew services start postgresql

# Create test database
MIX_ENV=test mix ecto.create
```

### Wallaby Timeout Errors

**Error:** `Element not found after 10000ms`

**Solution:**
```elixir
# Increase timeout
|> assert_has(css(".element"), timeout: 30_000)

# Or check if element exists with different selector
|> assert_has(css("[data-testid='element']"))
```

### JavaScript Not Loading

**Solution:**
```bash
# Rebuild assets
cd apps/prismatic_web
mix assets.build

# Clear compiled files
mix clean
mix compile
```

## Performance Tips

### 1. Run in Parallel (Carefully)

```elixir
# E2E tests should generally be async: false
use PrismaticWeb.FeatureCase, async: false
```

### 2. Minimize Database Queries

```elixir
# Use fixtures and setup efficiently
setup do
  # Create all needed data at once
  adapters = create_multiple_adapters(5)
  {:ok, adapters: adapters}
end
```

### 3. Reuse Sessions When Possible

```elixir
# Within same test
session
|> visit("/page1")
|> click(link("Next"))
# Still using same session
|> assert_has(css("h1"))
```

### 4. Skip E2E Tests During Development

```bash
# Run only unit tests
mix test --exclude e2e

# Run specific non-e2e tests
mix test test/prismatic_web/controllers/
```

## Additional Resources

- [Wallaby Documentation](https://hexdocs.pm/wallaby/)
- [Phoenix Testing Guide](https://hexdocs.pm/phoenix/testing.html)
- [ChromeDriver Documentation](https://chromedriver.chromium.org/getting-started)
- [CSS Selectors Reference](https://developer.mozilla.org/en-US/docs/Web/CSS/CSS_Selectors)

## Contributing

When adding new E2E tests:

1. Follow the established structure and naming conventions
2. Add comprehensive test coverage for user workflows
3. Use data attributes for stable selectors
4. Document complex test scenarios
5. Ensure tests are reliable and don't flake
6. Update this README with new patterns or troubleshooting tips

---

## 🤖 LLM Provider Integration Tests

### Overview

Integration tests for real LLM providers running locally:

- **Ollama Integration** (`test/prismatic_web/llm/ollama_integration_test.exs`)
- **LM Studio Integration** (`test/prismatic_web/llm/lmstudio_integration_test.exs`)
- **CatchLive E2E** (`catch_live_e2e_test.exs`)

### Ollama Setup

**Install Ollama:**
```bash
# macOS
brew install ollama

# Linux
curl https://ollama.ai/install.sh | sh
```

**Start Ollama and load a model:**
```bash
ollama serve
ollama pull llama3.2
```

**Run Ollama integration tests:**
```bash
OLLAMA_AVAILABLE=true OLLAMA_MODEL=llama3.2 mix test test/prismatic_web/llm/ollama_integration_test.exs
```

### LM Studio Setup

**Install LM Studio:**
1. Download from https://lmstudio.ai/
2. Load a model (e.g., Llama 3.2, Mistral)
3. Enable "Local Server" tab
4. Start server on http://localhost:1234

**Run LM Studio integration tests:**
```bash
LMSTUDIO_AVAILABLE=true mix test test/prismatic_web/llm/lmstudio_integration_test.exs
```

### CatchLive E2E with Providers

**Test complete AI assistant flow with real providers:**

```bash
# With Ollama
OLLAMA_AVAILABLE=true OLLAMA_MODEL=llama3.2 mix test test/prismatic_web/e2e/catch_live_e2e_test.exs

# With LM Studio
LMSTUDIO_AVAILABLE=true mix test test/prismatic_web/e2e/catch_live_e2e_test.exs

# With both providers
OLLAMA_AVAILABLE=true LMSTUDIO_AVAILABLE=true mix test test/prismatic_web/e2e/catch_live_e2e_test.exs
```

### Configuration

**Environment Variables:**
```bash
# Provider availability flags
export OLLAMA_AVAILABLE=true
export LMSTUDIO_AVAILABLE=true

# Provider endpoints
export OLLAMA_BASE_URL=http://localhost:11434
export LMSTUDIO_BASE_URL=http://localhost:1234

# Model selection
export OLLAMA_MODEL=llama3.2
# LM Studio auto-detects loaded model
```

**Application Config** (`config/test.exs`):
```elixir
config :prismatic_web,
  llm_provider: System.get_env("LLM_PROVIDER", "openai"),
  llm_model: System.get_env("LLM_MODEL", "gpt-4o-mini"),
  blackboard_bridge_impl: PrismaticWeb.LLM.BlackboardBridge.Mock
```

### Mycelium/Blackboard Integration

**Event Tracking:**
CatchLive tracks events to Blackboard/Mycelium system:
- `chat_message_sent` - User chat interactions
- `demo_started` - Demo animations
- `llm_provider_call_started/completed/failed` - LLM API interactions

**Retrieve events:**
```elixir
alias PrismaticWeb.LLM.BlackboardBridge
scope = {:conversation, "catch_live"}
{:ok, facts} = BlackboardBridge.list_facts(scope, %{limit: 100})
```

### Troubleshooting Providers

**Ollama not responding:**
```bash
# Check if running
ps aux | grep ollama

# Test API
curl http://localhost:11434/api/tags
```

**LM Studio not responding:**
- Verify "Local Server" is enabled
- Ensure a model is loaded
- Check http://localhost:1234/v1/models

**Test timeouts:**
- Increase `@chat_response_timeout` in tests
- Use smaller/faster models for testing
- Check hardware performance

---

**Last Updated:** 2025-10-28
**Maintained By:** Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
