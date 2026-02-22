+++
title = "Prismatic Storage Development Workflow Prompt"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "development"
prompt_type = "system"
tags = ["agent", "elixir", "security"]
source = ".claude/prompts"
source_file = ".claude/prompts/development-workflow.md"
provider = "any"
variables = ["include_tests", "ip_address", "language", "module_name", "namespace", "person_name", "time_range"]
complexity = "advanced"
stability = "stable"
token_estimate = 1742
use_cases = ["Code generation", "Development scaffolding", "Data visualization", "Elixir module generation", "Test pattern reference"]
related_prompts = ["real-time-dashboard-development", "storage-adapter-development", "reactor-prompt", "code-prompt", "scoring-prompt"]
output_type = "object"
output_properties = {"code": "string", "documentation": "string", "dependencies": "array", "tests": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Development Context

You are working on the Prismatic Storage project - an advanced trait-based storage abstraction
system with real-time web interfaces and comprehensive monitoring.

## Mandatory Pre-Development Steps

### 1. Project Understanding

```bash
# ALWAYS start by reading these files in order:
1. README.md - Project overview and architecture
2. CLAUDE.md - Project-specific instructions
3. AGENTS.md - Complete behavioral guidelines
4. UI_DESIGN_GUIDELINES.md - UI/UX requirements
```

### 2. Environment Validation

```bash
# Verify environment setup
mix deps.get
mix compile --warnings-as-errors
mix test --cover
```

### 3. Documentation Synchronization

```bash
# CRITICAL: Validate documentation sync before changes
mix docs.validate --strict (if available)
mix format --check-formatted
```

## Development Guidelines

### Code Standards

- **Elixir Style**: Follow Elixir style guide and naming conventions
- **OTP Patterns**: Use GenServer, Supervisor, and other OTP behaviors appropriately
- **Documentation**: Every module needs comprehensive `@moduledoc` and `@doc`
- **Testing**: Comprehensive test coverage including property-based testing
- **Error Handling**: Graceful error handling with actionable messages

### Phoenix LiveView Patterns

```elixir
# ALWAYS use proper LiveView patterns:
def mount(_params, _session, socket) do
  socket =
    socket
    |> assign(:page_title, "Dashboard")
    |> assign_async(:metrics, fn -> load_metrics() end)

  {:ok, socket}
end

# Use streams for large datasets
socket = stream(socket, :items, items, at: -1, limit: 100)
```

### Flowbite UI Requirements

- **MANDATORY**: Follow UI_DESIGN_GUIDELINES.md workflow
- **LLM Consultation**: Use Flowbite LLM for ALL UI changes
- **Design System**: Only use approved Flowbite components and patterns
- **Responsive Design**: Mobile-first approach with proper breakpoints

### Storage Adapter Development

```elixir
# Implement required traits for new adapters:
defmodule PrismaticStorage.MyAdapter do
  @behaviour PrismaticStorage.Storable
  @behaviour PrismaticStorage.Queryable  # if applicable
  @behaviour PrismaticStorage.Streamable # if applicable

  # Required implementations
  def put(key, value), do: # implementation
  def get(key), do: # implementation
  def delete(key), do: # implementation
end
```

## Commit Workflow

### 1. Pre-Commit Validation

```bash
# MUST run before every commit
mix precommit  # Use project's precommit alias if available

# Individual checks if no precommit alias
mix format
mix credo --strict
mix dialyzer
mix test --cover
```

### 2. Commit Message Standards

```bash
# Use conventional commit format:
git commit -m "feat: add real-time CPU monitoring to system health dashboard

Implement comprehensive CPU usage tracking with:
- Real-time WebSocket updates every 1000ms
- Chart.js integration with proper data management
- Historical data retention with configurable limits
- Alert thresholds for CPU usage warnings

Integrates with existing telemetry system and follows
Flowbite design patterns for consistent UI/UX.

Resolves #123"
```

### 3. Documentation Updates

```bash
# ALWAYS update documentation with code changes
# Update relevant README.md files
# Update CLAUDE.md if workflow changes
# Update component documentation
```

## Testing Requirements

### Test Categories

```elixir
# Unit tests for core logic
test "storage adapter handles put/get operations" do
  assert :ok = MyAdapter.put("key", "value")
  assert {:ok, "value"} = MyAdapter.get("key")
end

# Integration tests for LiveView
test "dashboard displays real-time metrics", %{conn: conn} do
  {:ok, view, _html} = live(conn, "/dashboard")

  # Test real-time updates
  send(view.pid, {:metric_update, %{cpu: 45.2}})
  assert_push_event(view, "update-cpu-chart", %{value: 45.2})
end

# Property-based tests for storage
property "storage operations preserve data integrity" do
  forall {key, value} <- {binary(), term()} do
    :ok = Adapter.put(key, value)
    {:ok, ^value} = Adapter.get(key)
  end
end
```

### Performance Testing

```elixir
# Benchmark storage adapters
defmodule StorageBenchmark do
  use Benchee

  def run do
    Benchee.run(%{
      "ETS put/get" => fn {key, value} ->
        PrismaticStorage.ETS.put(key, value)
        PrismaticStorage.ETS.get(key)
      end,
      "Ecto put/get" => fn {key, value} ->
        PrismaticStorage.Ecto.put(key, value)
        PrismaticStorage.Ecto.get(key)
      end
    })
  end
end
```

## Common Patterns and Anti-Patterns

### ✅ Good Patterns

```elixir
# Proper error handling
def get_user_data(user_id) do
  with {:ok, user} <- Users.get_user(user_id),
       {:ok, profile} <- Profiles.get_profile(user.profile_id) do
    {:ok, %{user: user, profile: profile}}
  else
    {:error, :not_found} -> {:error, :user_not_found}
    error -> error
  end
end

# Proper LiveView async assignment
def mount(_params, _session, socket) do
  socket = assign_async(socket, :heavy_data, fn ->
    {:ok, load_heavy_data()}
  end)

  {:ok, socket}
end
```

### ❌ Anti-Patterns to Avoid

```elixir
# DON'T use blocking operations in LiveView
def mount(_params, _session, socket) do
  heavy_data = expensive_computation()  # WRONG - blocks mount
  {:ok, assign(socket, :data, heavy_data)}
end

# DON'T ignore error cases
def update_user(user_id, params) do
  user = Users.get_user!(user_id)  # WRONG - can crash
  Users.update(user, params)
end
```

## Deployment Considerations

### Production Readiness

- **Health Checks**: Implement comprehensive health endpoints
- **Monitoring**: Telemetry integration for all operations
- **Performance**: Benchmark and optimize critical paths
- **Scalability**: Test horizontal scaling capabilities
- **Security**: Input validation and authorization

### Configuration Management

```elixir
# Environment-specific configuration
config :prismatic_storage, PrismaticStorage.ETS,
  table_options: [
    :set, :public, :named_table,
    read_concurrency: true,
    write_concurrency: true
  ]

config :prismatic_web, PrismaticWeb.Endpoint,
  live_view: [signing_salt: "..."],
  check_origin: ["https://myapp.com"]
```

## Success Criteria

- [ ] All tests pass with >90% coverage
- [ ] Documentation is complete and accurate
- [ ] UI follows Flowbite design patterns
- [ ] Performance meets requirements
- [ ] Security considerations addressed
- [ ] Deployment is production-ready
- [ ] Code follows project conventions
- [ ] Error handling is comprehensive

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
