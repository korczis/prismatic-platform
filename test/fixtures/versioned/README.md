# Versioned Test Fixtures

**Version**: 1.0.0
**Status**: Production Ready
**Created**: 2026-01-30

## Overview

This directory contains versioned test fixtures for the Prismatic Platform. The system provides:

- **Version Control**: All fixtures are Git-tracked with semantic versioning
- **Machine-Readable Format**: YAML with JSON schema validation
- **Human-Readable Format**: Comments and descriptions for documentation
- **Structured Organization**: Queries, responses, and scenarios in separate directories
- **Automatic Enforcement Tracking**: Test results are automatically tracked and persisted
- **Regression Detection**: Historical comparison to detect test regressions

## Directory Structure

```
test/fixtures/versioned/
├── v1/                              # Version 1 fixtures
│   ├── manifest.yaml                # Version metadata and changelog
│   ├── queries/                     # Test input queries
│   │   ├── osint_queries.yaml       # OSINT operation queries
│   │   └── sanctions_queries.yaml   # Sanctions screening queries
│   ├── responses/                   # Expected responses
│   │   └── expected_responses.yaml  # Response validation data
│   └── scenarios/                   # Integration test scenarios
│       └── integration_scenarios.yaml
├── enforcement/                     # Enforcement tracking
│   ├── results.json                 # Current session results
│   └── history/                     # Historical results
│       └── YYYY-MM-DD-{session}.json
└── README.md                        # This file
```

## Usage

### Loading Fixtures

```elixir
# Load all fixtures for a version
{:ok, fixtures} = PrismaticTestVersioning.load_version("v1")

# Get specific fixture
{:ok, query} = PrismaticTestVersioning.get_fixture("v1", :queries, "osint-ares-001")

# List all queries
{:ok, queries} = PrismaticTestVersioning.list_fixtures("v1", :queries)
```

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
# => %{total: 10, passed: 8, failed: 2, pass_rate: 0.8}
```

### Detecting Regressions

```elixir
# Detect regressions against historical results
{:ok, regressions} = PrismaticTestVersioning.detect_regressions("v1")
# => [%{fixture_id: "osint-001", previous: :pass, current: :fail}]
```

## Fixture Format

### Queries

```yaml
version: "1.0.0"
description: "Query description"

fixtures:
  - id: "unique-id-001"           # Required: unique identifier
    name: "Human readable name"    # Required: display name
    description: |                 # Optional: detailed description
      Multi-line description
      explaining the test case.
    input:                         # Test input data
      query_type: "company"
      ico: "12345678"
    expected_output:               # Expected result structure
      status: "success"
      has_data: true
    tags: ["osint", "ares"]        # Optional: categorization tags
    priority: "high"               # Optional: low/medium/high/critical
    timeout_ms: 5000               # Optional: execution timeout
```

### Responses

```yaml
fixtures:
  - id: "response-001"
    fixture_id: "query-001"        # Links to query fixture
    name: "Expected response"
    status: "success"
    data:                          # Expected response data
      company_name: "Test Co"
      ico: "12345678"
    validation_rules:              # Validation criteria
      - field: "ico"
        rule: "exact_match"
        value: "12345678"
```

### Scenarios

```yaml
fixtures:
  - id: "scenario-001"
    name: "Integration workflow"
    description: "Multi-step test scenario"
    preconditions:                 # Requirements before execution
      - description: "API available"
        check: "api_health"
    steps:                         # Ordered test steps
      - action: "lookup_company"
        input: {...}
        expected: {...}
        save_as: "company_data"
      - action: "sanctions_check"
        input:
          company: "company_data"  # Reference previous step
        expected: {...}
    postconditions:               # Cleanup/verification
      - description: "Data cleaned"
        check: "cleanup_verify"
```

## Enforcement Tracking

Test results are automatically tracked in `enforcement/`:

### results.json

```json
{
  "session_id": "abc123",
  "started_at": "2026-01-30T10:00:00Z",
  "completed_at": "2026-01-30T10:05:00Z",
  "results": [
    {
      "fixture_id": "osint-001",
      "status": "pass",
      "timestamp": "2026-01-30T10:01:00Z",
      "metadata": {"duration_ms": 150}
    }
  ],
  "summary": {
    "total": 10,
    "passed": 8,
    "failed": 2
  }
}
```

### History

Historical results are archived in `enforcement/history/` with format:
`YYYY-MM-DD-{session_id}.json`

This enables:
- Trend analysis over time
- Regression detection
- Quality gate enforcement

## Validation

All fixtures are validated against schemas:

```elixir
# Validate all fixtures in a version
{:ok, :valid} = PrismaticTestVersioning.validate_fixtures("v1")

# Or get detailed errors
{:error, errors} = PrismaticTestVersioning.validate_fixtures("v1")
```

### Required Fields

| Type | Required Fields |
|------|----------------|
| Queries | id, name |
| Responses | id, fixture_id |
| Scenarios | id, name, steps |

## Creating New Versions

1. Create new version directory: `v2/`
2. Copy structure from previous version
3. Update fixtures as needed
4. Create `manifest.yaml` with changelog
5. Validate: `PrismaticTestVersioning.validate_fixtures("v2")`

## Best Practices

### DO

- Use descriptive, unique IDs (e.g., "osint-ares-001" not "test1")
- Include detailed descriptions explaining test purpose
- Tag fixtures for easy filtering
- Set appropriate timeouts for async operations
- Link responses to their corresponding queries
- Document preconditions and postconditions in scenarios

### DON'T

- Modify existing fixtures without version bump
- Use hardcoded values that may change (use patterns instead)
- Skip validation before committing changes
- Delete historical enforcement data

## Integration with ExUnit

```elixir
defmodule MyTest do
  use ExUnit.Case

  setup do
    {:ok, _} = PrismaticTestVersioning.load_version("v1")
    PrismaticTestVersioning.Enforcement.clear()
    :ok
  end

  test "OSINT ARES lookup" do
    {:ok, fixture} = PrismaticTestVersioning.get_fixture("v1", :queries, "osint-ares-001")

    # Execute test using fixture input
    result = MyModule.execute(fixture["input"])

    # Record result
    status = if result.success?, do: :pass, else: :fail
    PrismaticTestVersioning.record_result(fixture["id"], status, %{
      duration_ms: result.duration
    })

    # Assert based on expected output
    assert result.status == fixture["expected_output"]["status"]
  end
end
```

## Module Reference

- `PrismaticTestVersioning` - Main API module
- `PrismaticTestVersioning.Loader` - Fixture loading
- `PrismaticTestVersioning.Validation` - Schema validation
- `PrismaticTestVersioning.Enforcement` - Result tracking
- `PrismaticTestVersioning.Cache` - ETS caching

## Version History

- **v1** (2026-01-30): Initial version with OSINT and sanctions fixtures

---

**Maintained by**: ARCHER SUPREME
**Last Updated**: 2026-01-30
**Status**: Production Ready

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
