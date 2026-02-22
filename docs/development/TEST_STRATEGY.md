# Prismatic Platform - Test Strategy & Implementation

## Overview

This document outlines the comprehensive testing strategy for the Prismatic Platform LLM Hub,
implementing the philosophy "co není otestováno, jako by neexistovalo" (what isn't tested doesn't
exist). Our testing approach ensures ≥90% code coverage and comprehensive quality assurance.

## Test Architecture

### Test Types Implemented

1. **Unit Tests** - Individual component testing
1. **Integration Tests** - Component interaction testing
1. **Property-Based Tests** - Random input validation using StreamData
1. **Contract Tests** - Provider behavior compliance
1. **End-to-End Tests** - Complete user workflow testing
1. **Performance Tests** - Load and scalability testing

### Coverage Requirements

- **Minimum Coverage**: 90%
- **Critical Components**: 95%
- **Public APIs**: 100%
- **UI Components**: 85%

## Test Structure

```
test/
├── prismatic_web/
│   ├── schemas/                    # Unit tests for Ecto schemas
│   │   ├── llm_societies_test.exs
│   │   └── llm_agents_test.exs
│   ├── llm/                        # LLM component tests
│   │   ├── providers/
│   │   │   ├── behaviour_test.exs
│   │   │   ├── openai_adapter_test.exs
│   │   │   └── contract_test.exs
│   │   ├── orchestrator_test.exs
│   │   ├── memory_manager_test.exs
│   │   ├── blackboard_bridge_test.exs
│   │   └── property_test.exs
│   ├── live/                       # LiveView integration tests
│   │   └── llm_hub_live_test.exs
│   └── end_to_end/                 # E2E user journey tests
│       └── llm_hub_e2e_test.exs
└── support/
    ├── data_case.ex               # Database test helpers
    └── conn_case.ex               # Connection test helpers
```

## Test Categories

### 1. Unit Tests

**Purpose**: Test individual functions and modules in isolation

**Coverage**: Database schemas, utility functions, business logic

**Example**:

```elixir
test "changeset with valid attributes" do
  changeset = LlmSocieties.changeset(%LlmSocieties{}, @valid_attrs)
  assert changeset.valid?
end
```

**Key Features**:

- Fast execution (<100ms per test)
- No external dependencies
- Focused on single responsibility
- Comprehensive edge case coverage

### 2. Integration Tests

**Purpose**: Test component interactions and data flow

**Coverage**: LiveView components, API endpoints, service integrations

**Example**:

```elixir
test "renders LLM hub index page", %{conn: conn} do
  {:ok, _view, html} = live(conn, ~p"/llm")
  assert html =~ "LLM Hub"
end
```

**Key Features**:

- Database interactions
- LiveView state management
- Component communication
- Real-time updates

### 3. Property-Based Tests

**Purpose**: Test system behavior with randomly generated inputs

**Coverage**: Data validation, edge cases, system resilience

**Example**:

```elixir
property "valid societies can always be created and retrieved" do
  check all name <- society_name_generator() do
    {:ok, society} = LlmSocieties.create_society(%{name: name})
    assert society.name == name
  end
end
```

**Key Features**:

- Random data generation
- Edge case discovery
- Hypothesis validation
- Regression prevention

### 4. Contract Tests

**Purpose**: Ensure all provider implementations follow the same behavior

**Coverage**: LLM provider adapters, external service interfaces

**Example**:

```elixir
test "chat/2 returns proper response format" do
  case @module.chat(messages, @demo_config) do
    {:ok, response} ->
      assert is_map(response)
      assert Map.has_key?(response, "content")
  end
end
```

**Key Features**:

- Cross-provider consistency
- Interface compliance
- Behavior verification
- Substitutability testing

### 5. End-to-End Tests

**Purpose**: Test complete user workflows and system integration

**Coverage**: User journeys, multi-component workflows, system reliability

**Example**:

```elixir
test "user can create society, add agents, and have conversations" do
  {:ok, view, _html} = live(conn, ~p"/llm")
  # Complete user workflow testing
end
```

**Key Features**:

- Real user scenarios
- Complete system integration
- UI/UX validation
- Performance under load

### 6. Performance Tests

**Purpose**: Validate system performance and scalability

**Coverage**: Concurrent users, large datasets, memory usage

**Key Features**:

- Load testing
- Stress testing
- Memory profiling
- Response time validation

## Test Configuration

### Database Setup

```elixir
# test/support/data_case.ex
setup tags do
  pid = Ecto.Adapters.SQL.Sandbox.start_owner!(Prismatic.Repo, shared: not tags[:async])
  on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)
  :ok
end
```

### Coverage Configuration

```json
{
  "minimum_coverage": 90,
  "coverage_threshold_percent": 90,
  "skip_files": [
    "test/",
    "deps/",
    "_build/",
    "priv/repo/migrations/"
  ]
}
```

## Running Tests

### Local Development

```bash
# Run all tests with coverage
mix test.all

# Run specific test types
mix test.unit              # Unit tests only
mix test.integration       # Integration tests
mix test.e2e              # End-to-end tests
mix test.property         # Property-based tests
mix test.contract         # Contract tests
mix test.performance      # Performance tests

# Coverage reports
mix coverage.html         # HTML coverage report
mix coverage.json         # JSON coverage report
```

### CI/CD Pipeline

```bash
# Complete CI pipeline
mix ci.full

# Quick CI (for PR checks)
mix ci
```

## CI/CD Integration

### GitHub Actions Workflow

The CI/CD pipeline includes:

1. **Multi-version testing** (Elixir 1.15+, OTP 25+)
1. **Parallel test execution** by category
1. **Coverage threshold enforcement** (≥90%)
1. **Security scanning** (deps.audit, hex.audit, sobelow)
1. **Code quality checks** (Credo, Dialyzer)
1. **Documentation coverage** verification

### Quality Gates

- ✅ All tests pass
- ✅ Coverage ≥90%
- ✅ No security vulnerabilities
- ✅ Code quality score >8.5
- ✅ All public functions documented
- ✅ No compile warnings

## Test Data Management

### Factories and Fixtures

```elixir
# Create test data consistently
@valid_attrs %{
  name: "Test Society",
  description: "A test society for LLM agents",
  tags: ["test", "development"],
  settings: %{"max_agents" => 10}
}
```

### Data Isolation

- Each test gets a clean database transaction
- Parallel test execution with isolated data
- Deterministic test ordering

## Monitoring and Metrics

### Test Metrics Tracked

- **Test execution time** per category
- **Flaky test detection** and reporting
- **Coverage trends** over time
- **Performance regression** detection

### Reporting

- **Daily coverage reports** to team
- **Performance benchmarks** on releases
- **Flaky test notifications** for immediate attention

## Best Practices

### Writing Tests

1. **Descriptive test names** that explain the behavior being tested
1. **Arrange-Act-Assert** pattern for clarity
1. **One assertion per test** when possible
1. **Mock external dependencies** appropriately
1. **Test both happy path and error cases**

### Maintaining Tests

1. **Update tests with code changes**
1. **Refactor test code** like production code
1. **Remove obsolete tests** promptly
1. **Keep test data minimal** and focused

### Performance Considerations

1. **Parallel test execution** for speed
1. **Database transactions** for isolation
1. **Shared test data** where appropriate
1. **Test timeout configuration** per category

## Future Enhancements

### Planned Improvements

1. **Visual regression testing** for UI components
1. **Chaos engineering** tests for resilience
1. **A/B testing framework** integration
1. **Automated performance regression** detection
1. **Cross-browser E2E testing** with Wallaby

### Test Coverage Goals

- **Current**: 90% minimum
- **Target**: 95% for critical paths
- **Stretch**: 100% for public APIs

## Conclusion

This comprehensive testing strategy ensures that every component of the Prismatic Platform LLM Hub
is thoroughly tested, maintainable, and reliable. By following the "co není otestováno, jako by
neexistovalo" philosophy, we guarantee that all functionality is verified and ready for production
use.

The combination of multiple test types, automated CI/CD, and quality gates provides confidence in
every release while maintaining rapid development velocity.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
