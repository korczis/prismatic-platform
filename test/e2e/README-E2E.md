# E2E Testing Framework - Prismatic Platform

**Version**: 1.0.0
**Status**: Foundation Complete
**Target Coverage**: 400+ E2E tests, 83% platform coverage

---

## 📑 Overview

This directory contains the **unified end-to-end (E2E) testing infrastructure** for the Prismatic Platform. The framework provides:

- **Wallaby browser automation** - Chrome/Chromium headless testing with Selenium WebDriver
- **Database sandboxing** - Isolated test database for each test
- **Screenshot capture** - Automatic screenshots on test failure
- **Multi-repo support** - Handles Prismatic.Repo + PrismaticWeb.Repo
- **Authentication helpers** - Easy user login/logout
- **Navigation helpers** - Wait for elements, form interactions
- **Assertion helpers** - Enhanced assertions for common UI patterns
- **Performance monitoring** - Track page load times

---

## 🏗️ Architecture

### Test Framework Hierarchy

```
test/
├── support/
│   └── e2e_case.ex                    # Unified E2E test case module
│
├── e2e/
│   ├── README-E2E.md                  # This file
│   │
│   ├── sample_dashboard_e2e_test.exs  # Sample demonstrating framework
│   │
│   ├── investigations/                # Investigation domain E2E tests
│   │   ├── case_creation_e2e_test.exs
│   │   ├── run_progress_e2e_test.exs
│   │   └── report_export_e2e_test.exs
│   │
│   ├── osint/                         # OSINT domain E2E tests
│   │   ├── email_investigation_e2e_test.exs
│   │   └── czech_legal_search_e2e_test.exs
│   │
│   ├── llm/                           # LLM domain E2E tests
│   │   ├── chat_session_e2e_test.exs
│   │   └── memory_management_e2e_test.exs
│   │
│   ├── dashboard/                     # Dashboard E2E tests
│   │   ├── metrics_dashboard_e2e_test.exs
│   │   └── system_health_e2e_test.exs
│   │
│   └── workflows/                     # Cross-domain workflow tests
│       └── complete_investigation_workflow_e2e_test.exs
│
└── fixtures/
    └── screenshots/                   # Screenshot storage
```

### Core Components

**1. PrismaticPlatform.E2ECase** (`test/support/e2e_case.ex`)
- Base test case module with `use ExUnit.CaseTemplate`
- Provides all E2E helpers and utilities
- Handles database sandboxing and cleanup
- Manages Wallaby sessions with lifecycle hooks

**2. Wallaby Configuration** (`config/test.exs`)
- Chrome/Chromium driver configuration
- Headless mode for CI environments
- Screenshot settings and timeouts
- SQL sandbox integration

**3. Mix Task Aliases** (`mix.exs`)
- `mix test.e2e` - Run all E2E tests
- `mix test.e2e.smoke` - Run critical smoke tests
- `mix test.e2e.slow` - Run slow E2E tests

---

## 🚀 Quick Start

### 1. Prerequisites

Install ChromeDriver:

```bash
# macOS
brew install chromedriver

# Ubuntu/Debian
sudo apt-get install chromium-chromedriver

# Fedora/RHEL
sudo dnf install chromium-driver

# Verify installation
chromedriver --version
```

### 2. Configuration

E2E tests require Phoenix server to be running. Update `config/test.exs`:

```elixir
# Enable server for E2E tests
config :prismatic_web, PrismaticWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  server: true  # MUST be true for E2E tests
```

### 3. Run Tests

```bash
# Run all E2E tests
mix test.e2e

# Run specific test file
mix test test/e2e/sample_dashboard_e2e_test.exs

# Run with visible browser (not headless)
WALLABY_HEADLESS=false mix test.e2e

# Run smoke tests only
mix test.e2e.smoke

# Run in CI environment
CI=true mix test.e2e
```

---

## 📝 Writing E2E Tests

### Basic Test Structure

```elixir
defmodule PrismaticWeb.E2E.MyFeatureTest do
  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e

  describe "My Feature" do
    @tag :smoke
    test "basic functionality works", %{session: session} do
      session
      |> visit("/my-feature")
      |> assert_has(css("h1", text: "My Feature"))
      |> click(button("Submit"))
      |> assert_flash(:success, "Success!")
    end
  end
end
```

### Authenticated Tests

```elixir
@tag :authenticated
test "authenticated user can access protected route", %{session: session, user: user} do
  session
  |> visit("/dashboard")
  |> assert_has(css(".user-email", text: user.email))
  |> assert_load_time(3000)
end
```

### Form Interactions

```elixir
test "user can create investigation", %{session: session} do
  session
  |> visit("/investigations/new")
  |> fill_form("#investigation-form", %{
    identifier: "test@example.com",
    identifier_type: "email",
    priority: "high"
  })
  |> click_button("Create Investigation")
  |> assert_path("/investigations/:id")
  |> assert_flash(:success, "Investigation created")
end
```

### Performance Testing

```elixir
@tag :perf
test "dashboard loads within SLA", %{session: session} do
  {duration, session} =
    measure_time(session, fn s ->
      s
      |> visit("/dashboard")
      |> wait_for(css(".metrics-card"))
    end)

  assert duration < 3000, "Dashboard load too slow: #{duration}ms"
end
```

### Screenshots

```elixir
test "complex user journey", %{session: session} do
  session
  |> visit("/dashboard")
  |> take_screenshot("dashboard-initial")
  |> click(link("Investigations"))
  |> take_screenshot("investigations-list")
  |> click(button("New Investigation"))
  |> take_screenshot("investigation-form")
end
```

---

## 🧪 Available Helpers

### Authentication

```elixir
create_test_user(opts \\ [])          # Create test user
authenticate_session(session, user)   # Log in user
logout(session)                       # Log out current user
```

### Navigation

```elixir
wait_for(session, query, opts)        # Wait for element
wait_for_text(session, text)          # Wait for text
wait_for_disappear(session, query)    # Wait for element to disappear
assert_path(session, path)            # Assert current URL path
```

### Forms

```elixir
fill_form(session, selector, fields)  # Fill entire form
click_button(session, text_or_query)  # Click button
select_dropdown(session, selector, option)  # Select dropdown option
```

### Assertions

```elixir
assert_element_present(session, query)      # Element exists
assert_element_not_present(session, query)  # Element doesn't exist
assert_text_visible(session, text)          # Text is visible
assert_flash(session, type, message)        # Flash message present
```

### Screenshots

```elixir
take_screenshot(session, name)        # Manual screenshot
debug_screenshot(session)             # Debug screenshot with test name
# Automatic screenshot on failure (enabled by default)
```

### Performance

```elixir
measure_time(session, fun)            # Measure execution time
assert_load_time(session, max_ms)     # Assert page load SLA
```

---

## 🏷️ Test Tags

### Required Tags

```elixir
@moduletag :e2e               # Required for all E2E tests
```

### Optional Tags

```elixir
@tag :authenticated           # Requires logged-in user
@tag :smoke                   # Critical smoke tests (run first)
@tag :slow                    # Long-running tests (>30s)
@tag :perf                    # Performance tests
@tag :a11y                    # Accessibility tests
@tag :negative                # Negative test cases
@tag :flaky                   # Known flaky tests (may retry in CI)
```

---

## ⚙️ Configuration

### Wallaby Configuration (`config/test.exs`)

```elixir
config :wallaby,
  driver: Wallaby.Chrome,
  chromedriver: [
    headless: System.get_env("CI") == "true" ||
              System.get_env("WALLABY_HEADLESS") == "true"
  ],
  screenshot_on_failure: true,
  screenshot_dir: "tmp/wallaby_screenshots",
  max_wait_time: 10_000,
  otp_app: :prismatic_web,
  endpoint: PrismaticWeb.Endpoint,
  sql_sandbox: true
```

### Mix Aliases (`mix.exs`)

```elixir
defp aliases do
  [
    # E2E test aliases
    "test.e2e": ["test --only e2e --timeout 300000 --max-cases 1"],
    "test.e2e.smoke": ["test --only e2e --only smoke"],
    "test.e2e.slow": ["test --only e2e --only slow --timeout 600000"],

    # All tests
    "test.all": ["test --cover"],
  ]
end
```

---

## 🔧 CI/CD Integration

### GitLab CI Configuration (`.gitlab-ci.yml`)

```yaml
test:e2e:
  stage: test-parallel
  image: elixir:1.17-otp-27
  services:
    - name: timescale/timescaledb:latest-pg17
      alias: postgres
    - name: selenium/standalone-chrome:latest
      alias: selenium
  variables:
    CI: "true"
    WALLABY_HEADLESS: "true"
    WALLABY_SCREENSHOT_ON_FAILURE: "true"
    MIX_ENV: test
  before_script:
    - apk add --no-cache git build-base postgresql-client chromium chromium-chromedriver
    - mix local.hex --force
    - mix local.rebar --force
    - mix deps.get
    - mix ecto.create
    - mix ecto.migrate
  script:
    - mix test.e2e
  artifacts:
    when: on_failure
    paths:
      - tmp/wallaby_screenshots/
    expire_in: 1 week
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
```

---

## 📊 Coverage Goals

### Foundation Phase (Current)
- **Status**: ✅ Complete
- **Coverage**: Framework + sample tests
- **Timeline**: 3 days

### Phase 1: Core Domains (Weeks 1-2)
- **Target**: 100 tests
- **Coverage**: Investigations, OSINT, Dashboard
- **Timeline**: 2 weeks

### Phase 2: Advanced Features (Weeks 3-4)
- **Target**: 200 tests
- **Coverage**: LLM, Agents, Storage
- **Timeline**: 2 weeks

### Phase 3: Complete Platform (Weeks 5-6)
- **Target**: 400+ tests
- **Coverage**: 83% platform coverage
- **Timeline**: 2 weeks

### Coverage by Domain

| Domain | Target Tests | Current | Coverage % |
|--------|-------------|---------|------------|
| Investigations | 80 | 1 | 1% |
| OSINT | 60 | 0 | 0% |
| Dashboard | 50 | 1 | 2% |
| LLM | 70 | 0 | 0% |
| Agents | 40 | 0 | 0% |
| Storage | 30 | 0 | 0% |
| Workflows | 70 | 0 | 0% |
| **Total** | **400** | **2** | **0.5%** |

---

## 🐛 Troubleshooting

### ChromeDriver Not Found

```bash
# Install ChromeDriver
brew install chromedriver

# Verify installation
chromedriver --version

# If permission denied on macOS
xattr -d com.apple.quarantine /usr/local/bin/chromedriver
```

### Tests Timeout

```bash
# Increase timeout
mix test.e2e --timeout 600000

# Run without parallelization
mix test.e2e --max-cases 1
```

### Server Not Starting

```elixir
# Verify server enabled in config/test.exs
config :prismatic_web, PrismaticWeb.Endpoint,
  server: true  # Must be true
```

### Screenshots Not Saving

```bash
# Create screenshot directory
mkdir -p tmp/wallaby_screenshots

# Verify permissions
chmod 755 tmp/wallaby_screenshots
```

### Database Connection Issues

```elixir
# Verify both repos configured
config :prismatic, Prismatic.Repo,
  pool: Ecto.Adapters.SQL.Sandbox

config :prismatic_web, PrismaticWeb.Repo,
  pool: Ecto.Adapters.SQL.Sandbox
```

---

## 📚 Resources

### Documentation
- [Wallaby Documentation](https://hexdocs.pm/wallaby/readme.html)
- [WebDriver Protocol](https://www.w3.org/TR/webdriver/)
- [ChromeDriver Downloads](https://chromedriver.chromium.org/downloads)

### Internal References
- [Platform CLAUDE.md](../../CLAUDE.md) - Main documentation
- [Mandatory Test Coverage Protocol](../../.claude/protocols/MANDATORY-TEST-COVERAGE-PROTOCOL.md)
- [Quality Gates Protocol](../../.claude/protocols/QUALITY-DEBT-ELIMINATION-PROTOCOL.md)

### Example Tests
- `sample_dashboard_e2e_test.exs` - Framework demonstration
- `apps/prismatic_web/test/prismatic_web/e2e/swagger_ui_test.exs` - Advanced patterns

---

## 🎯 Best Practices

### 1. Test Independence
- Each test must be completely independent
- Use `async: false` for E2E tests (Wallaby limitation)
- Clean up database state automatically via Sandbox

### 2. Explicit Waits
- Always use `wait_for/3` instead of `Process.sleep/1`
- Configure appropriate timeouts for slow operations
- Use `wait_for_disappear/3` for spinners

### 3. Descriptive Names
- Test names should describe user behavior
- Use `describe` blocks to group related tests
- Tag tests appropriately

### 4. Screenshots
- Take screenshots at key points in user journey
- Use meaningful screenshot names
- Automatic screenshots on failure (enabled by default)

### 5. Performance
- Assert page load times meet SLA
- Measure critical user paths
- Tag slow tests with `@tag :slow`

### 6. Accessibility
- Test keyboard navigation
- Verify ARIA labels
- Check heading hierarchy

---

## 📞 Support

- **Issues**: Create ticket with `e2e-testing` label
- **Questions**: Ask in `#testing` Slack channel
- **Documentation**: See [CLAUDE.md](../../CLAUDE.md)

---

**Last Updated**: 2025-11-27
**Author**: ARCHER SUPREME (Claude Opus 4.5)
**Version**: 1.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
