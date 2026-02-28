# Testing Guide - IR/PVM Platform

This guide covers testing patterns, best practices, and tools for the IR/PVM platform.

## Table of Contents

1. [Running Tests](#running-tests)
2. [Test Structure](#test-structure)
3. [Factory Usage](#factory-usage)
4. [Database Testing](#database-testing)
5. [Cache Testing](#cache-testing)
6. [Integration Testing](#integration-testing)
7. [Performance Testing](#performance-testing)
8. [Coverage Requirements](#coverage-requirements)

---

## Running Tests

### All Tests

```bash
mix test
```

### With Coverage

```bash
mix test --cover
```

### Specific File

```bash
mix test test/stores/case_store_test.exs
```

### Specific Test

```bash
mix test test/stores/case_store_test.exs:42
```

### Tagged Tests

```bash
# Run only slow tests
mix test --only slow

# Exclude slow tests
mix test --exclude slow
```

### Watch Mode (Development)

```bash
# Requires mix_test_watch
mix test.watch
```

---

## Test Structure

### Directory Layout

```
test/
├── support/
│   ├── data_case.ex         # Database test case
│   └── factory.ex           # ExMachina factories
├── stores/
│   ├── case_store_test.exs  # Store tests
│   ├── execution_store_test.exs
│   └── program_store_test.exs
├── cache_test.exs           # Cache tests
├── ir/
│   └── validator_test.exs   # IR validation tests
├── pvm/
│   ├── compiler_test.exs    # PVM compiler tests
│   └── executor_test.exs    # PVM execution tests
├── llm/
│   └── claude_client_test.exs  # LLM client tests
└── test_helper.exs          # Test setup
```

### Test Case Templates

**Database Test:**

```elixir
defmodule MyApp.MyModuleTest do
  use PrismaticIrPvm.DataCase, async: true

  # Test code here
end
```

**Unit Test:**

```elixir
defmodule MyApp.MyModuleTest do
  use ExUnit.Case, async: true

  # Test code here
end
```

**Integration Test:**

```elixir
defmodule MyApp.IntegrationTest do
  use PrismaticIrPvm.DataCase, async: false

  # Integration test code
end
```

---

## Factory Usage

The platform uses ExMachina for test data generation.

### Basic Usage

```elixir
# Build (not inserted to database)
tenant = build(:tenant)

# Insert into database
tenant = insert(:tenant)

# With custom attributes
tenant = insert(:tenant, name: "Acme Corp")
```

### Available Factories

#### Tenant Factory

```elixir
tenant = insert(:tenant)
# %Tenant{name: "Tenant 1", settings: %{}}

tenant = insert(:tenant, name: "Custom Tenant")
```

#### User Factories

```elixir
# Default user (editor role)
user = insert(:user)

# Admin user
admin = insert(:admin_user)

# Viewer user
viewer = insert(:viewer_user)

# With specific tenant
user = insert(:user, tenant: tenant)
```

#### Workflow (IRCase) Factories

```elixir
# Active workflow
workflow = insert(:ir_case)

# Draft workflow
draft = insert(:draft_ir_case)

# Archived workflow
archived = insert(:archived_ir_case)

# With associations
workflow = insert(:ir_case, tenant: tenant, created_by_user: user)

# With custom attributes
workflow = insert(:ir_case,
  case_id: "custom-workflow",
  description: "Custom description",
  status: "active"
)
```

#### PVM Program Factory

```elixir
program = insert(:pvm_program)

# With specific IR case
program = insert(:pvm_program, ir_case: workflow)
```

#### Execution Factories

```elixir
# Pending execution
execution = insert(:execution)

# Running execution
running = insert(:running_execution)

# Completed execution
completed = insert(:completed_execution)

# Failed execution
failed = insert(:failed_execution)

# With associations
execution = insert(:execution, pvm_program: program, started_by_user: user)
```

#### Workflow Version Factory

```elixir
version = insert(:workflow_version)

# Updated version
updated = insert(:updated_workflow_version)

# With specific IR case
version = insert(:workflow_version, ir_case: workflow, created_by_user: user)
```

### Building Associations

```elixir
# Method 1: Build nested
tenant = insert(:tenant)
user = insert(:user, tenant: tenant)
workflow = insert(:ir_case, tenant: tenant, created_by_user: user)
program = insert(:pvm_program, ir_case: workflow, tenant: tenant)
execution = insert(:execution, pvm_program: program, tenant: tenant)

# Method 2: Let factory build associations
execution = insert(:execution)
# Automatically creates program, workflow, user, and tenant
```

### Sequences

Factories use sequences to ensure unique values:

```elixir
tenant1 = insert(:tenant)  # name: "Tenant 1"
tenant2 = insert(:tenant)  # name: "Tenant 2"
tenant3 = insert(:tenant)  # name: "Tenant 3"

user1 = insert(:user)  # email: "user1@example.com"
user2 = insert(:user)  # email: "user2@example.com"
```

---

## Database Testing

### Using DataCase

```elixir
defmodule PrismaticIrPvm.Stores.CaseStoreTest do
  use PrismaticIrPvm.DataCase, async: true

  alias PrismaticIrPvm.Stores.CaseStore

  test "creates case with valid attributes" do
    tenant = insert(:tenant)
    user = insert(:user, tenant: tenant)

    attrs = %{
      case_id: "test-workflow",
      nodes: [%{"id" => "n1"}],
      edges: [],
      outputs: [],
      tenant_id: tenant.id,
      created_by: user.id
    }

    assert {:ok, workflow} = CaseStore.create_case(attrs)
    assert workflow.case_id == "test-workflow"
  end
end
```

### Async vs Non-Async

```elixir
# Async tests (faster, isolated sandbox)
use PrismaticIrPvm.DataCase, async: true

# Non-async tests (shared sandbox, for integration tests)
use PrismaticIrPvm.DataCase, async: false
```

### Testing Queries

```elixir
test "filters workflows by status" do
  tenant = insert(:tenant)
  active = insert(:ir_case, tenant: tenant, status: "active")
  draft = insert(:draft_ir_case, tenant: tenant)

  results = CaseStore.list_cases(tenant.id, status: "active")

  assert length(results) == 1
  assert hd(results).id == active.id
end
```

### Testing Validations

```elixir
test "validates required fields" do
  attrs = %{case_id: nil}

  assert {:error, changeset} = CaseStore.create_case(attrs)
  assert %{case_id: ["can't be blank"]} = errors_on(changeset)
end
```

### Testing Associations

```elixir
test "preloads associations" do
  workflow = insert(:ir_case)

  result = CaseStore.get_case!(workflow.id, workflow.tenant_id, preload: [:created_by_user])

  assert Ecto.assoc_loaded?(result.created_by_user)
  assert result.created_by_user.id == workflow.created_by
end
```

---

## Cache Testing

### Testing Get/Put

```elixir
test "stores and retrieves values" do
  :ok = Cache.put(:test, :key, "value")

  assert {:ok, "value"} = Cache.get(:test, :key)
end
```

### Testing TTL

```elixir
test "expires values after TTL" do
  :ok = Cache.put(:test, :key, "value", 100)  # 100ms TTL

  assert {:ok, "value"} = Cache.get(:test, :key)

  Process.sleep(150)

  assert {:error, :expired} = Cache.get(:test, :key)
end
```

### Testing Fetch Pattern

```elixir
test "fetches from cache if available" do
  call_count = :counters.new(1, [])

  fallback = fn ->
    :counters.add(call_count, 1, 1)
    "computed_value"
  end

  # First call executes fallback
  assert "computed_value" = Cache.fetch(:test, :key, fallback)
  assert :counters.get(call_count, 1) == 1

  # Second call uses cache
  assert "computed_value" = Cache.fetch(:test, :key, fallback)
  assert :counters.get(call_count, 1) == 1  # Not incremented
end
```

### Testing Pattern Invalidation

```elixir
test "invalidates matching entries" do
  Cache.put(:workflow, {:tenant, "t1", :case, "c1"}, "value1")
  Cache.put(:workflow, {:tenant, "t1", :case, "c2"}, "value2")
  Cache.put(:workflow, {:tenant, "t2", :case, "c3"}, "value3")

  Cache.invalidate_pattern({:workflow, {:tenant, "t1", :_, :_}})

  assert {:error, :not_found} = Cache.get(:workflow, {:tenant, "t1", :case, "c1"})
  assert {:ok, "value3"} = Cache.get(:workflow, {:tenant, "t2", :case, "c3"})
end
```

---

## Integration Testing

### End-to-End Workflows

```elixir
test "complete workflow execution" do
  # Setup
  tenant = insert(:tenant)
  user = insert(:user, tenant: tenant)

  # Create workflow
  workflow = insert(:ir_case, tenant: tenant, created_by_user: user)

  # Compile to PVM
  program = insert(:pvm_program, ir_case: workflow, tenant: tenant)

  # Execute
  execution = insert(:execution, pvm_program: program, started_by_user: user)

  # Verify results
  assert execution.status == "pending"
  assert execution.pvm_program_id == program.id
end
```

### Multi-Tenant Isolation

```elixir
test "enforces tenant isolation" do
  tenant1 = insert(:tenant)
  tenant2 = insert(:tenant)
  workflow1 = insert(:ir_case, tenant: tenant1)
  workflow2 = insert(:ir_case, tenant: tenant2)

  # Tenant 1 should only see their workflows
  results = CaseStore.list_cases(tenant1.id)
  assert length(results) == 1
  assert hd(results).id == workflow1.id
end
```

---

## Performance Testing

### Benchmarking

```elixir
@tag :performance
test "list_cases performance" do
  tenant = insert(:tenant)
  user = insert(:user, tenant: tenant)

  # Create 1000 workflows
  for i <- 1..1000 do
    insert(:ir_case, tenant: tenant, created_by_user: user, case_id: "workflow-#{i}")
  end

  # Measure query time
  {time, _result} = :timer.tc(fn ->
    CaseStore.list_cases(tenant.id)
  end)

  # Should complete in less than 100ms
  assert time < 100_000  # microseconds
end
```

### Load Testing

```elixir
@tag :slow
test "concurrent cache access" do
  tasks = for i <- 1..100 do
    Task.async(fn ->
      Cache.put(:test, "key_#{i}", "value_#{i}")
      Cache.get(:test, "key_#{i}")
    end)
  end

  results = Task.await_many(tasks)
  assert length(results) == 100
end
```

---

## Coverage Requirements

### Minimum Coverage

- **Overall**: 90%
- **Business Logic**: 100%
- **Database Stores**: 95%
- **API Endpoints**: 100%
- **Cache Layer**: 90%

### Checking Coverage

```bash
# Generate coverage report
mix test --cover

# Generate HTML coverage report
mix coveralls.html
open cover/excoveralls.html

# Check coverage threshold
mix coveralls --min-coverage 90
```

### Coverage Configuration

File: `.coveralls.json`

```json
{
  "coverage_options": {
    "minimum_coverage": 90,
    "treat_no_relevant_lines_as_covered": true
  },
  "skip_files": [
    "test/",
    "lib/prismatic_ir_pvm/release.ex"
  ]
}
```

---

## Best Practices

### 1. Test Naming

```elixir
# Good: Descriptive test names
test "creates workflow with valid attributes"
test "returns error when case_id is duplicate"

# Bad: Vague test names
test "test 1"
test "it works"
```

### 2. Setup Blocks

```elixir
# Use setup blocks for common test data
describe "list_cases/2" do
  setup do
    tenant = insert(:tenant)
    user = insert(:user, tenant: tenant)
    workflow = insert(:ir_case, tenant: tenant, created_by_user: user)

    {:ok, tenant: tenant, user: user, workflow: workflow}
  end

  test "returns workflows", %{tenant: tenant, workflow: workflow} do
    # Test code
  end
end
```

### 3. Descriptive Assertions

```elixir
# Good: Clear intent
assert workflow.status == "active"
assert length(results) == 3

# Bad: Unclear
assert workflow
assert results
```

### 4. Test Independence

```elixir
# Each test should be independent
# Don't rely on test execution order
# Use factories to create fresh data
```

### 5. Use Async When Possible

```elixir
# Faster test execution
use PrismaticIrPvm.DataCase, async: true

# Only use async: false for integration tests
use PrismaticIrPvm.DataCase, async: false
```

---

## Troubleshooting

### Database Connection Issues

```bash
# Create test database
mix ecto.create

# Run migrations
mix ecto.migrate

# Reset database
mix ecto.reset
```

### Cache Not Starting

```elixir
# Add to test setup
setup do
  case GenServer.whereis(Cache) do
    nil -> start_supervised(Cache)
    _pid -> :ok
  end

  Cache.clear()
  :ok
end
```

### Flaky Tests

```elixir
# Avoid Process.sleep in tests
# Use proper synchronization

# Bad
Process.sleep(100)

# Good
:timer.sleep(100)  # More explicit
# Or use receive with timeout
```

### Test Timeout

```elixir
# Increase timeout for slow tests
@tag timeout: :infinity
test "very slow test" do
  # Long-running test code
end
```

---

## CI/CD Integration

### GitHub Actions

File: `.github/workflows/test.yml`

- Runs on push to main/develop
- Runs on pull requests
- Includes:
  - Code formatting check
  - Compilation with warnings as errors
  - Credo strict mode
  - Database migrations
  - Full test suite
  - Coverage report
  - Dialyzer (optional)

### Running Locally

```bash
# Run all CI checks locally
mix format --check-formatted && \
mix compile --warnings-as-errors --force && \
mix credo --strict && \
mix test --cover
```

---

## Additional Resources

- [ExUnit Documentation](https://hexdocs.pm/ex_unit/ExUnit.html)
- [ExMachina Documentation](https://hexdocs.pm/ex_machina/ExMachina.html)
- [Ecto Testing Guide](https://hexdocs.pm/ecto/testing-with-ecto.html)
- [Platform Testing Protocols](.claude/protocols/MANDATORY-TEST-COVERAGE-PROTOCOL.md)

---

**Last Updated**: 2025-11-14
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
