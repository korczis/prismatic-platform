# CLAUDE.md - Prismatic Test Versioning

## Overview

**PrismaticTestVersioning** is a production-grade versioned test fixture management and enforcement tracking system. It enables Git-tracked version control of all test fixtures with machine and human readable formats, structured organization, and automatic enforcement tracking.

**Status**: Production Ready
**Version**: 1.0.0
**Architecture**: Elixir/OTP with ETS caching
**Statistics**: 6 core modules | 68 tests | YAML + JSON Schema

## Purpose

Implements the requirement: *"All tests, input queries, responses must be versioned, in git, in machine AND human readable format, must have structure, must be testable and tested, must automatically track enforced results"*

Key capabilities:

- **Git-Tracked Fixtures** - YAML format, human-readable, diffable
- **Schema Validation** - JSON Schema enforcement
- **Enforcement Tracking** - Automatic result recording
- **Regression Detection** - Historical comparison
- **ExUnit Integration** - Seamless test helper

## Architecture

### Directory Structure

```
apps/prismatic_test_versioning/
├── lib/prismatic_test_versioning/
│   ├── application.ex        # OTP Application
│   ├── loader.ex             # YAML fixture loading
│   ├── validation.ex         # JSON Schema validation
│   ├── enforcement.ex        # Result tracking API
│   ├── enforcement/
│   │   └── tracker.ex        # GenServer backend
│   ├── cache.ex              # ETS caching
│   └── test_case.ex          # ExUnit helper
├── test/fixtures/versioned/
│   ├── v1/
│   │   ├── manifest.yaml     # Version metadata
│   │   ├── queries/          # Query fixtures
│   │   ├── responses/        # Response fixtures
│   │   └── scenarios/        # Integration scenarios
│   └── enforcement/
│       ├── results.json      # Current session
│       └── history/          # Historical archives
└── test/
    ├── loader_test.exs
    ├── validation_test.exs
    ├── enforcement_test.exs
    └── test_case_test.exs
```

### Core Modules

| Module | Type | Purpose |
|--------|------|---------|
| `Loader` | Functions | YAML loading with ETS caching |
| `Validation` | Functions | JSON Schema validation |
| `Enforcement` | API | Result tracking interface |
| `Enforcement.Tracker` | GenServer | Stateful result storage |
| `Cache` | GenServer | ETS fixture caching |
| `TestCase` | Macro | ExUnit integration helper |

### Supervision Tree

```
PrismaticTestVersioning.Supervisor
├── PrismaticTestVersioning.Cache (GenServer)
│   └── ETS Table: :versioned_fixtures_cache
└── PrismaticTestVersioning.Enforcement.Tracker (GenServer)
    └── ETS Table: :enforcement_results
```

## Fixture Format

### Query Fixture

```yaml
fixtures:
  - id: "osint-ares-001"
    name: "ARES company lookup"
    description: "Test basic company lookup via ARES"
    input:
      query_type: "company"
      ico: "12345678"
    expected_output:
      status: "success"
      has_data: true
    tags: ["osint", "ares", "company"]
    priority: "high"
    timeout_ms: 5000
    retry_count: 2
```

### Response Fixture

```yaml
fixtures:
  - id: "response-001"
    fixture_id: "osint-ares-001"
    status: "success"
    data:
      company_name: "Test Company Ltd"
      registration_date: "2020-01-15"
    validation_rules:
      - field: "status"
        rule: "exact_match"
        value: "success"
    metadata:
      source: "ares"
      fetch_time_ms: 250
```

### Scenario Fixture

```yaml
fixtures:
  - id: "scenario-due-diligence-001"
    name: "Due diligence workflow"
    description: "Company lookup then sanctions check"
    preconditions:
      - "valid_ico_required"
    steps:
      - action: "lookup_company"
        input:
          ico: "12345678"
        expected:
          status: "success"
        save_as: "company_data"
      - action: "check_sanctions"
        input:
          company: "company_data"
        expected:
          status: "success"
    postconditions:
      - "results_persisted"
    tags: ["compliance", "integration"]
```

## Usage

### Loading Fixtures

```elixir
# List available versions
{:ok, versions} = PrismaticTestVersioning.list_versions()
# => ["v1", "v2"]

# Load entire version
{:ok, fixtures} = PrismaticTestVersioning.load_version("v1")

# Get specific fixture
{:ok, query} = PrismaticTestVersioning.get_fixture("v1", :queries, "osint-ares-001")
```

### ExUnit Integration

```elixir
defmodule MyTest do
  use PrismaticTestVersioning.TestCase, version: "v1"

  # Tag-based fixture injection
  @tag fixture: "osint-ares-001"
  test "ARES lookup", %{fixture: fixture} do
    result = MyModule.execute(fixture["input"])
    assert result.status == fixture["expected_output"]["status"]
  end

  # Macro with automatic result recording
  fixture_test "osint-001", "tests lookup" do
    assert fixture["input"]["ico"] == "12345678"
  end
end
```

### Scenario Execution

```elixir
{:ok, scenario} = get_scenario("scenario-due-diligence-001")
{:ok, result} = run_scenario(scenario, fn step, input ->
  case step["action"] do
    "lookup_company" -> MyModule.lookup_company(input)
    "check_sanctions" -> MyModule.check_sanctions(input)
    _ -> {:error, "unknown action"}
  end
end)

assert result.all_passed
```

### Enforcement Tracking

```elixir
# Record test result
:ok = Enforcement.record_result("osint-001", :pass, %{duration_ms: 150})

# Get summary
{:ok, summary} = Enforcement.summary()
# => %{total: 10, passed: 9, failed: 1, pass_rate: 0.9}

# Detect regressions
{:ok, regressions} = Enforcement.detect_regressions("v1")
# => [{fixture_id, :pass, :fail, timestamp}]

# Quality gate
if Enforcement.all_passed?() do
  # Proceed with deployment
else
  failures = Enforcement.get_failures()
end
```

## Validation Rules

| Rule | Description | Example |
|------|-------------|---------|
| `exact_match` | Value must match | `{"rule": "exact_match", "value": "success"}` |
| `one_of` | Value in set | `{"rule": "one_of", "values": ["a", "b"]}` |
| `greater_than` | Numeric comparison | `{"rule": "greater_than", "value": 0}` |
| `is_array` | Array with min items | `{"rule": "is_array", "min_length": 1}` |
| `is_present` | Not nil | `{"rule": "is_present"}` |

## JSON Schema

### Query Schema

```json
{
  "type": "object",
  "required": ["id", "name"],
  "properties": {
    "id": {"type": "string"},
    "name": {"type": "string"},
    "description": {"type": "string"},
    "input": {"type": "object"},
    "expected_output": {"type": "object"},
    "tags": {"type": "array", "items": {"type": "string"}},
    "priority": {"enum": ["low", "medium", "high", "critical"]},
    "timeout_ms": {"type": "integer"},
    "retry_count": {"type": "integer"}
  }
}
```

## Performance

| Operation | Complexity | Notes |
|-----------|-----------|-------|
| Load version | O(n) | Disk I/O + YAML parse |
| Get fixture (cached) | O(1) | ETS lookup |
| Record result | O(1) | ETS insert |
| Summary | O(n) | In-memory |
| Regression detect | O(n+h) | n=current, h=history |

### Caching Impact

- First load: ~500-1000ms (disk + parse)
- Cached access: ~1-5μs
- Memory: ~50-100MB per 100+ fixtures

## Configuration

```elixir
config :prismatic_test_versioning,
  fixtures_path: "test/fixtures/versioned",
  enforcement_path: "test/fixtures/versioned/enforcement",
  history_retention_days: 90,
  max_history_files: 100
```

## Testing

```bash
# Run all tests
mix test --app prismatic_test_versioning

# Coverage
mix test --app prismatic_test_versioning --cover
```

### Test Files

- `loader_test.exs` - Version discovery, fixture loading
- `validation_test.exs` - Schema validation
- `enforcement_test.exs` - Result tracking, regression detection
- `test_case_test.exs` - ExUnit integration, scenario execution

## Dependencies

| Package | Purpose |
|---------|---------|
| `yaml_elixir` | YAML parsing |
| `ex_json_schema` | JSON Schema validation |
| `stream_data` | Property-based testing |

## Integration Patterns

### Pattern 1: Quality Gate

```elixir
# In CI/CD pipeline
PrismaticTestVersioning.load_version("v1")

# Run all tests...

if Enforcement.all_passed?() do
  :ok = Enforcement.persist_results()
  # Continue deployment
else
  failures = Enforcement.get_failures()
  raise "Quality gate failed: #{inspect(failures)}"
end
```

### Pattern 2: Regression Prevention

```elixir
# Before PR merge
{:ok, regressions} = Enforcement.detect_regressions("v1")

if Enum.empty?(regressions) do
  # Safe to merge
else
  # Block merge, investigate regressions
end
```

### Pattern 3: Versioned Migration

```elixir
# Test v1 → v2 migration
{:ok, v1_fixtures} = load_version("v1")
{:ok, v2_fixtures} = load_version("v2")

for fixture <- v1_fixtures.queries do
  # Verify fixture exists in v2 or has migration
end
```

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [Test Fixtures](test/fixtures/versioned/README.md)
- [Enforcement History](test/fixtures/versioned/enforcement/README.md)

---

**Built for test reliability. Versioned, validated, enforced.**

*PrismaticTestVersioning v1.0.0*
*Last Updated: 2026-01-30*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
