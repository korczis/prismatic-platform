# LLM IRC UI - Test Execution Guide

## Quick Commands

### Run All LLM Tests
```bash
# Full suite (LiveView + Components + Backend)
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/
MIX_ENV=test mix test apps/prismatic/test/prismatic/llm/

# Single command for all
MIX_ENV=test mix test \
  apps/prismatic_web/test/prismatic_web/live/llm/ \
  apps/prismatic/test/prismatic/llm/
```

### Run by Category

```bash
# LiveView tests only
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_hub_live_test.exs
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_room_live_test.exs

# Component tests only
MIX_ENV=test mix test apps/prismatic_web/test/components/llm/

# Backend behaviour tests
MIX_ENV=test mix test apps/prismatic/test/prismatic/llm/

# Integration tests only
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/integration_test.exs
```

### Run by Tag

```bash
# LLM UI tests
MIX_ENV=test mix test --only llm_ui

# Integration tests
MIX_ENV=test mix test --only integration

# Backend tests
MIX_ENV=test mix test --only llm_backend

# Exclude slow tests
MIX_ENV=test mix test --exclude integration
```

### Run Specific Test

```bash
# Single test file
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_room_live_test.exs

# Specific line (single test)
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/llm_room_live_test.exs:45

# Multiple files
MIX_ENV=test mix test \
  apps/prismatic_web/test/prismatic_web/live/llm/llm_hub_live_test.exs \
  apps/prismatic_web/test/prismatic_web/live/llm/llm_room_live_test.exs
```

## Coverage Reports

### Generate Coverage

```bash
# Standard coverage
MIX_ENV=test mix test --cover

# Detailed coverage (per-file breakdown)
MIX_ENV=test mix coveralls.detail

# HTML report (interactive)
MIX_ENV=test mix coveralls.html
open cover/excoveralls.html

# JSON report (for CI)
MIX_ENV=test mix coveralls.json

# GitHub Actions format
MIX_ENV=test mix coveralls.github
```

### Coverage Thresholds

```bash
# Fail if below 90%
MIX_ENV=test mix coveralls --min-coverage 90

# Coverage for specific paths
MIX_ENV=test mix coveralls --filter apps/prismatic_web/lib/prismatic_web/live/llm
```

## Development Workflow

### Watch Mode (TDD)

```bash
# Auto-run tests on file change
mix test.watch apps/prismatic_web/test/prismatic_web/live/llm/

# Watch with coverage
mix test.watch --cover

# Watch specific pattern
mix test.watch --only llm_ui
```

### Failed Tests Only

```bash
# Run only failed tests from last run
MIX_ENV=test mix test --failed

# Stale tests (affected by code changes)
MIX_ENV=test mix test --stale
```

### Verbose Output

```bash
# Show all test output
MIX_ENV=test mix test --trace

# Show test names as they run
MIX_ENV=test mix test --trace --slowest 10

# Maximum verbosity
MIX_ENV=test mix test --trace --cover --slowest 20
```

## Parallel Execution

```bash
# Default parallel (2x CPU cores)
MIX_ENV=test mix test

# Custom parallel
MIX_ENV=test mix test --max-cases 8

# Single process (for debugging)
MIX_ENV=test mix test --max-cases 1
```

## Debugging Tests

### IEx in Tests

```bash
# Run with IEx
MIX_ENV=test iex -S mix test --trace

# In test file, add:
# require IEx; IEx.pry
```

### Print Test Output

```elixir
# In test
test "debug", %{conn: conn} do
  {:ok, view, html} = live(conn, ~p"/llm")

  IO.puts("\n=== HTML OUTPUT ===")
  IO.puts(html)

  IO.inspect(view, label: "VIEW")
end
```

### Save HTML to File

```elixir
test "save html", %{conn: conn} do
  {:ok, view, html} = live(conn, ~p"/llm")

  File.write!("/tmp/test-output.html", html)
  IO.puts("HTML saved to /tmp/test-output.html")
end
```

### Test-specific Logging

```bash
# Run with debug logging
MIX_ENV=test mix test --trace 2>&1 | tee test.log

# Set log level
LOG_LEVEL=debug MIX_ENV=test mix test
```

## CI/CD Integration

### GitHub Actions

```yaml
# .github/workflows/test.yml
- name: Run LLM UI Tests
  run: |
    mix test apps/prismatic_web/test/prismatic_web/live/llm/ \
      --color --cover --warnings-as-errors

- name: Upload Coverage
  uses: codecov/codecov-action@v3
  with:
    files: ./cover/excoveralls.json
    flags: llm-ui
    name: llm-ui-coverage
```

### Pre-commit Hook

```bash
# .git/hooks/pre-commit
#!/bin/sh

echo "Running LLM UI tests..."

MIX_ENV=test mix test \
  apps/prismatic_web/test/prismatic_web/live/llm/ \
  apps/prismatic/test/prismatic/llm/ \
  --failed || exit 1

echo "✅ Tests passed"
```

### Make it executable

```bash
chmod +x .git/hooks/pre-commit
```

## Test Data Management

### Reset Test Database

```bash
# Drop and recreate
MIX_ENV=test mix ecto.reset

# Migrate only
MIX_ENV=test mix ecto.migrate
```

### Seed Test Data

```bash
# Run seeds
MIX_ENV=test mix run priv/repo/seeds.exs

# Custom test seeds
MIX_ENV=test mix run test/support/test_seeds.exs
```

## Performance Profiling

### Test Timing

```bash
# Show slowest tests
MIX_ENV=test mix test --slowest 10

# Profile specific test
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/integration_test.exs --trace
```

### Memory Profiling

```elixir
# In test
test "memory profile", %{conn: conn} do
  :erlang.memory() |> IO.inspect(label: "Before")

  {:ok, view, _} = live(conn, ~p"/llm")

  :erlang.memory() |> IO.inspect(label: "After")
end
```

## Continuous Testing

### File Watcher Setup

```bash
# Install mix test.watch
mix archive.install hex mix_test_watch

# Run watcher
mix test.watch apps/prismatic_web/test/prismatic_web/live/llm/
```

### Custom Watch Configuration

```elixir
# config/test.exs
config :mix_test_watch,
  tasks: [
    "test apps/prismatic_web/test/prismatic_web/live/llm/"
  ],
  clear: true
```

## Quality Gates

### Enforce Coverage

```bash
# Fail if below threshold
MIX_ENV=test mix test --cover || \
  (mix coveralls.detail && exit 1)
```

### Enforce No Warnings

```bash
# Warnings as errors
MIX_ENV=test mix test --warnings-as-errors
```

### Enforce Code Quality

```bash
# Run all checks
mix format --check-formatted && \
  mix credo --strict && \
  MIX_ENV=test mix test --cover --warnings-as-errors
```

## Useful Aliases

Add to `mix.exs`:

```elixir
defp aliases do
  [
    # Test aliases
    "test.llm": ["test apps/prismatic_web/test/prismatic_web/live/llm/ apps/prismatic/test/prismatic/llm/"],
    "test.llm.watch": ["test.watch apps/prismatic_web/test/prismatic_web/live/llm/"],
    "test.llm.cover": ["coveralls.html", "cmd open cover/excoveralls.html"],

    # Quality checks
    "test.all": [
      "format --check-formatted",
      "credo --strict",
      "test --cover --warnings-as-errors"
    ],

    # CI command
    "ci": [
      "clean",
      "deps.get",
      "compile --warnings-as-errors",
      "format --check-formatted",
      "credo --strict",
      "test --cover"
    ]
  ]
end
```

### Use Aliases

```bash
# Run LLM tests
mix test.llm

# Watch LLM tests
mix test.llm.watch

# Coverage with browser
mix test.llm.cover

# All quality checks
mix test.all

# CI pipeline
mix ci
```

## Common Test Patterns

### Run Tests for Changed Files

```bash
# Stale tests (based on git)
mix test --stale

# Failed tests only
mix test --failed

# Both
mix test --stale --failed
```

### Run Tests Matching Pattern

```bash
# All tests with "slash command" in description
mix test --only "slash command"

# Exclude pattern
mix test --exclude "slow"
```

### Environment Variables

```bash
# Custom test config
TEST_PROVIDER=openai MIX_ENV=test mix test

# Debug mode
DEBUG=true MIX_ENV=test mix test --trace

# Parallel control
MAX_CASES=4 MIX_ENV=test mix test
```

## Troubleshooting

### Tests Hang

```bash
# Kill stuck processes
pkill -f "beam.*mix test"

# Run single-threaded
MIX_ENV=test mix test --max-cases 1
```

### Database Issues

```bash
# Reset database
MIX_ENV=test mix ecto.reset

# Check migrations
MIX_ENV=test mix ecto.migrations
```

### Dependency Issues

```bash
# Clean and reinstall
mix deps.clean --all
mix deps.get
mix compile
```

### Coverage Not Generated

```bash
# Ensure cover tool configured
# In mix.exs:
def project do
  [
    test_coverage: [tool: ExCoveralls],
    preferred_cli_env: [
      coveralls: :test,
      "coveralls.detail": :test,
      "coveralls.html": :test
    ]
  ]
end
```

## Quick Sanity Check

```bash
# Full sanity check (5-step process)

# 1. Clean build
mix clean && mix deps.get && mix compile

# 2. Run LiveView tests
MIX_ENV=test mix test apps/prismatic_web/test/prismatic_web/live/llm/

# 3. Run component tests
MIX_ENV=test mix test apps/prismatic_web/test/components/llm/

# 4. Run backend tests
MIX_ENV=test mix test apps/prismatic/test/prismatic/llm/

# 5. Generate coverage
MIX_ENV=test mix coveralls.html && open cover/excoveralls.html
```

## Success Checklist

- [ ] All tests pass: `mix test.llm`
- [ ] Coverage ≥90%: `mix coveralls.detail`
- [ ] No warnings: `mix test --warnings-as-errors`
- [ ] Format OK: `mix format --check-formatted`
- [ ] Credo OK: `mix credo --strict`
- [ ] CI passes: `mix ci`

---

**Quick start**: `mix test.llm`
**Coverage report**: `mix test.llm.cover`
**Watch mode**: `mix test.llm.watch`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
