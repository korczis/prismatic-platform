# PrismaticTestVersioning
## Abstract

[PROMPT: Describe this application.]



Versioned Test Fixtures and Enforcement Tracking System for Prismatic Platform.

## Features

- **Version Control**: All test fixtures are Git-tracked with semantic versioning
- **Machine-Readable Format**: YAML fixtures with JSON schema validation
- **Human-Readable Format**: Comments and descriptions for documentation
- **Structured Organization**: Queries, responses, and scenarios in separate directories
- **Automatic Enforcement Tracking**: Test results are automatically tracked and persisted
- **Regression Detection**: Historical comparison to detect test regressions

## Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_test_versioning, in_umbrella: true}
  ]
end
```elixir


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Usage

### Loading Fixtures

```elixir
# Load all fixtures for a version
{:ok, fixtures} = PrismaticTestVersioning.load_version("v1")

# Get specific fixture
{:ok, query} = PrismaticTestVersioning.get_fixture("v1", :queries, "osint-ares-001")

# List all queries
{:ok, queries} = PrismaticTestVersioning.list_fixtures("v1", :queries)
```elixir

### Recording Test Results

```elixir
# Record passing test
:ok = PrismaticTestVersioning.record_result("osint-ares-001", :pass, %{duration_ms: 150})

# Record failing test
:ok = PrismaticTestVersioning.record_result("osint-ares-002", :fail, %{
  error: "Timeout",
  duration_ms: 5000
})

# Get enforcement summary
{:ok, summary} = PrismaticTestVersioning.enforcement_summary()
```elixir

### Using TestCase Helper

```elixir
defmodule MyTest do
  use PrismaticTestVersioning.TestCase, version: "v1"

  @tag fixture: "osint-ares-001"
  test "ARES company lookup", %{fixture: fixture} do
    result = MyModule.execute(fixture["input"])
    assert result.status == fixture["expected_output"]["status"]
  end

  # Or use the fixture_test macro for automatic result recording
  fixture_test "osint-ares-001", "tests ARES lookup" do
    result = MyModule.execute(fixture["input"])
    assert result.success?
  end
end
```text

### Running Scenarios

```elixir
{:ok, scenario} = PrismaticTestVersioning.TestCase.get_scenario("scenario-due-diligence-001")

{:ok, result} = PrismaticTestVersioning.TestCase.run_scenario(scenario, fn step, input ->
  case step["action"] do
    "lookup_company" -> MyModule.lookup_company(input)
    "sanctions_check" -> MyModule.check_sanctions(input)
    _ -> {:error, "unknown action"}
  end
end)

assert result.all_passed
```elixir

## Directory Structure

```text
test/fixtures/versioned/
├── v1/
│   ├── manifest.yaml
│   ├── queries/
│   │   ├── osint_queries.yaml
│   │   └── sanctions_queries.yaml
│   ├── responses/
│   │   └── expected_responses.yaml
│   └── scenarios/
│       └── integration_scenarios.yaml
├── enforcement/
│   ├── results.json
│   └── history/
└── README.md
```elixir

## Fixture Format

### Query Fixture

```yaml
fixtures:
  - id: "unique-id-001"
    name: "Human readable name"
    description: "Detailed description"
    input:
      query_type: "company"
      ico: "12345678"
    expected_output:
      status: "success"
      has_data: true
    tags: ["osint", "ares"]
    priority: "high"
    timeout_ms: 5000
```text

### Response Fixture

```yaml
fixtures:
  - id: "response-001"
    fixture_id: "query-001"
    status: "success"
    data:
      company_name: "Test Co"
    validation_rules:
      - field: "status"
        rule: "exact_match"
        value: "success"
```text

### Scenario Fixture

```yaml
fixtures:
  - id: "scenario-001"
    name: "Integration workflow"
    steps:
      - action: "lookup_company"
        input: {...}
        expected: {...}
        save_as: "company_data"
      - action: "check_sanctions"
        input:
          company: "company_data"
        expected: {...}
```text

## Validation Rules

Available rules for response validation:

| Rule | Description | Example |
|------|-------------|---------|
| `exact_match` | Value must exactly match | `{"rule": "exact_match", "value": "success"}` |
| `one_of` | Value must be in list | `{"rule": "one_of", "values": ["a", "b"]}` |
| `greater_than` | Numeric comparison | `{"rule": "greater_than", "value": 0}` |
| `is_array` | Must be array | `{"rule": "is_array", "min_length": 1}` |
| `is_present` | Must not be nil | `{"rule": "is_present"}` |

## Enforcement

Test results are automatically persisted to `test/fixtures/versioned/enforcement/`:

- `results.json`: Current session results
- `history/YYYY-MM-DD-{session}.json`: Historical archives

Use for:
- Quality gate enforcement
- Regression detection
- Trend analysis

## API Reference

### PrismaticTestVersioning

- `load_version/1` - Load all fixtures for a version
- `get_fixture/3` - Get specific fixture
- `list_fixtures/2` - List fixtures by type
- `record_result/3` - Record test result
- `detect_regressions/1` - Find regressions
- `enforcement_summary/0` - Get summary stats
- `validate_fixtures/1` - Validate fixtures

### PrismaticTestVersioning.TestCase

- `run_scenario/2` - Execute scenario steps
- `get_scenario/2` - Get scenario fixture
- `validate_output/2` - Validate against expected

## Running Tests

```bash
cd apps/prismatic_test_versioning
mix test

# With coverage
mix test --cover
```

## License

MIT

---
---
---
---
---

**[Back to Apps Overview](../README.md)**

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
