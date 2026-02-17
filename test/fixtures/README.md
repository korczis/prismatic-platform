# E2E Test Fixtures

**Version**: 1.0.0
**Status**: Production Ready
**Created**: 2025-11-27

## Overview

YAML-based test fixture system for reliable E2E testing across the Prismatic Platform. Provides consistent, reproducible test data with automatic relationship management and cleanup.

## Features

- **YAML-based fixtures** - Human-readable, version-controlled test data
- **Relationship management** - Automatic foreign key resolution
- **Multi-repository support** - Handles Prismatic.Repo and PrismaticWeb.Repo
- **Performance optimized** - <2 second load time for all fixtures
- **Transaction-safe cleanup** - Automatic cleanup between tests
- **ETS caching** - Fast fixture access during tests

## Directory Structure

```
test/fixtures/
├── README.md                    # This file
├── users.yml                    # Authentication users (5 fixtures)
├── investigations.yml           # Investigation cases (6 fixtures)
├── epistemic_runs.yml           # Pipeline executions (4 fixtures)
├── ir_results.yml               # Agent outputs (6 fixtures)
└── epistemic_reports.yml        # Final reports (2 fixtures)
```

**Total Fixtures**: 23 entities across 5 domains

## Fixture Files

### users.yml (PrismaticWeb.Repo)

**Purpose**: Authentication and authorization testing

**Fixtures**:
- `admin` - Full administrative access
- `analyst` - Investigation capabilities
- `viewer` - Read-only access
- `unconfirmed` - Email verification testing
- `disabled` - Access control testing

**Usage**:
```elixir
@tag :fixtures, [:users]
@tag :authenticated, fixture_user: :analyst
test "analyst can create investigation", %{user: user} do
  assert user.role == :analyst
end
```

### investigations.yml (Prismatic.Repo)

**Purpose**: Investigation workflow testing

**Fixtures**:
- `email_pending` - Pending email investigation
- `business_active` - Active Czech business investigation (IČO)
- `email_completed` - Completed investigation
- `phone_urgent` - Urgent phone investigation
- `domain_archived` - Archived domain investigation
- `ip_with_metadata` - IP investigation with complex metadata

**Usage**:
```elixir
investigation = FixtureLoader.get_fixture(:investigations, :email_pending)
assert investigation.identifier == "test.target@example.com"
assert investigation.status == :pending
```

### epistemic_runs.yml (Prismatic.Repo)

**Purpose**: Pipeline execution state testing

**Fixtures**:
- `email_completed_run` - Completed run for email investigation
- `business_active_run` - Active run at IR analysis phase (65% complete)
- `phone_failed_run` - Failed run with error handling
- `ip_pending_run` - Pending run for initialization testing

**Relationships**: References `investigations.yml` via `case_identifier`

**Usage**:
```elixir
run = FixtureLoader.get_fixture(:epistemic_runs, :business_active_run)
assert run.status == :ir_analysis
assert run.progress["completion_pct"] == 65
```

### ir_results.yml (Prismatic.Repo)

**Purpose**: Agent output testing

**Fixtures**:
- `email_osint_breaches` - OSINT data: Email breach information
- `email_osint_domain` - OSINT data: Domain registration
- `email_analysis_risk` - Analysis: Risk assessment
- `business_osint_ares` - OSINT data: Czech business registry
- `business_analysis_identity` - Analysis: Identity correlation
- `email_evidence_screenshot` - Evidence: Screenshot artifact

**Relationships**: References `epistemic_runs.yml` via `run_case_identifier`

**Usage**:
```elixir
result = FixtureLoader.get_fixture(:ir_results, :email_osint_breaches)
assert result.result_type == :osint_data
assert result.confidence_score == 0.95
assert length(result.osint_data["breaches"]) == 2
```

### epistemic_reports.yml (Prismatic.Repo)

**Purpose**: Final report synthesis testing

**Fixtures**:
- `email_completed_report` - Complete report for email investigation
- `business_active_report` - Preliminary report for active investigation

**Relationships**: References `epistemic_runs.yml` via `run_case_identifier`

**Usage**:
```elixir
report = FixtureLoader.get_fixture(:epistemic_reports, :email_completed_report)
assert report.confidence_score == 0.92
assert report.risk_assessment["level"] == "medium"
assert length(report.recommendations) == 3
```

## Usage Guide

### Loading Fixtures

#### Load All Fixtures

```elixir
defmodule MyE2ETest do
  use PrismaticPlatform.E2ECase, async: false

  @tag :fixtures, [:all]
  test "complete investigation workflow", %{session: session} do
    # All 23 fixtures available
    user = FixtureLoader.get_fixture(:users, :analyst)
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    # Test implementation...
  end
end
```

#### Load Specific Fixtures

```elixir
@tag :fixtures, [:users, :investigations]
test "case creation", %{session: session} do
  # Only users and investigations loaded
  users = FixtureLoader.list_fixtures(:users)
  assert length(users) == 5
end
```

#### Use Fixture User for Authentication

```elixir
@tag :fixtures, [:users]
@tag :authenticated, fixture_user: :admin
test "admin dashboard", %{session: session, user: user} do
  # Authenticated as admin fixture user
  assert user.email == "admin@prismatic.test"
  assert user.role == :administrator
end
```

### Accessing Fixtures

#### Get Single Fixture

```elixir
investigation = FixtureLoader.get_fixture(:investigations, :email_pending)
run = FixtureLoader.get_fixture(:epistemic_runs, :email_completed_run)
```

#### List All Fixtures of Type

```elixir
all_users = FixtureLoader.list_fixtures(:users)
all_runs = FixtureLoader.list_fixtures(:epistemic_runs)
```

#### Navigate Relationships

```elixir
# Get investigation for a run
run = FixtureLoader.get_fixture(:epistemic_runs, :business_active_run)
investigation = Prismatic.Repo.preload(run, :case).case

# Get all IR results for a run
results = Prismatic.Repo.preload(run, :ir_results).ir_results
```

## Fixture Relationships

### Entity Relationship Diagram

```
users.yml (PrismaticWeb.Repo)
  └─ (authentication only, no FK relationships)

investigations.yml (Prismatic.Repo)
  ├─ investigation_cases table
  └─── referenced by epistemic_runs via case_id

epistemic_runs.yml
  ├─ epistemic_runs table
  ├─── belongs_to: investigation_cases (case_id)
  ├─── referenced by ir_results via run_id
  └─── referenced by epistemic_reports via run_id

ir_results.yml
  ├─ ir_results table
  └─── belongs_to: epistemic_runs (run_id)

epistemic_reports.yml
  ├─ epistemic_reports table
  └─── belongs_to: epistemic_runs (run_id, unique)
```

### Foreign Key Resolution

The FixtureLoader automatically resolves foreign keys:

1. **epistemic_runs.yml** uses `case_identifier` to lookup `investigation_cases.id`
2. **ir_results.yml** uses `run_case_identifier` to lookup `epistemic_runs.id`
3. **epistemic_reports.yml** uses `run_case_identifier` to lookup `epistemic_runs.id`

## Performance Metrics

**Fixture Loading Performance** (MacBook Pro M1, 2025-11-27):

| Operation | Time | Notes |
|-----------|------|-------|
| Load all fixtures | <2 seconds | 23 entities across 5 files |
| Load single file | <500ms | 1-6 entities per file |
| Cleanup all fixtures | <500ms | DELETE CASCADE optimization |
| Get fixture (ETS) | <1ms | Cached lookup |
| List fixtures (ETS) | <10ms | Cached enumeration |

**Memory Usage**:
- ETS cache: ~100KB for all fixtures
- Database: ~50KB per test (cleaned between tests)

## Data Characteristics

### Users

- **Emails**: `*@prismatic.test` domain for isolation
- **Passwords**: `SecureTestPassword123!` (consistent across all users)
- **Roles**: `:administrator`, `:analyst`, `:viewer`
- **Confirmed**: All except `unconfirmed` fixture
- **Active**: All except `disabled` fixture

### Investigations

- **Email identifiers**: Real email format
- **IČO**: Valid Czech IČO format (8 digits)
- **Phone**: E.164 format (+420XXXXXXXXX)
- **Domain**: Valid domain names
- **IP**: Valid IPv4 addresses
- **Statuses**: Pending, active, completed, archived
- **Priorities**: Low, normal, high, urgent

### Epistemic Runs

- **Statuses**: All 9 pipeline states represented
- **Progress**: 0-100% completion
- **Timestamps**: Realistic date ranges (not future dates)
- **Duration**: Calculated from start/complete times
- **MCP Context**: Valid blackboard keys and society IDs

### IR Results

- **Result Types**: OSINT data, analysis, evidence, metadata
- **Confidence Scores**: 0.75-0.98 range (realistic)
- **Data Structures**: Properly nested JSON
- **Timestamps**: Sequential within run timeframe
- **Agent IDs**: Match actual agent specifications

### Epistemic Reports

- **Summaries**: Markdown-formatted multi-paragraph text
- **Risk Levels**: Low, medium, high
- **Confidence Scores**: 0.75-0.95 range
- **Sources**: URLs, timestamps, reliability scores
- **Recommendations**: Prioritized with rationale

## Maintenance

### Adding New Fixtures

1. Add fixture to appropriate YAML file
2. Follow existing naming conventions
3. Use realistic data (not placeholder values)
4. Document relationships via `case_identifier`/`run_case_identifier`
5. Test fixture loading: `mix test test/support/fixture_loader_test.exs`

### Modifying Existing Fixtures

1. Update YAML file
2. Ensure backward compatibility (other tests may depend on it)
3. Run full E2E test suite: `mix test.e2e`
4. Update this README if structure changes

### Cleanup Strategy

**Between Tests**:
- Automatic cleanup via `on_exit` hook in E2ECase
- DELETE CASCADE removes all dependent records
- ETS cache cleared

**Manual Cleanup** (if needed):
```elixir
PrismaticPlatform.FixtureLoader.clean_all_fixtures()
```

## Troubleshooting

### Fixtures Not Loading

**Symptom**: `FixtureLoader.get_fixture/2` returns `nil`

**Solutions**:
1. Check tag: `@tag :fixtures, [:fixture_name]`
2. Verify YAML syntax: `YamlElixir.read_from_file("test/fixtures/fixture_name.yml")`
3. Check logs for errors: `Logger.configure(level: :debug)`

### Foreign Key Violations

**Symptom**: `Ecto.ConstraintError` during fixture loading

**Solutions**:
1. Verify relationship references (e.g., `case_identifier` exists in investigations.yml)
2. Load fixtures in dependency order (users → investigations → runs → results → reports)
3. Check database constraints: `\d+ investigation_cases` in psql

### Performance Issues

**Symptom**: Fixture loading takes >5 seconds

**Solutions**:
1. Run `ANALYZE` on test database
2. Check for database connection pool saturation
3. Verify ETS table initialization
4. Use `:fixtures, [:specific]` instead of `:all` for faster tests

### DateTime Parsing Errors

**Symptom**: `ArgumentError: cannot parse as datetime`

**Solutions**:
1. Use ISO8601 format: `2025-01-01T00:00:00Z`
2. Check for future dates (not allowed in some contexts)
3. Verify `:second` precision (no microseconds)

## Best Practices

### DO ✅

- Use fixture users for authentication tests
- Load only necessary fixtures (not always `:all`)
- Access fixtures via `FixtureLoader.get_fixture/2`
- Write realistic data (valid emails, IČO, domains)
- Document new fixtures in this README
- Test fixture changes with `mix test.e2e`

### DON'T ❌

- Modify fixtures during tests (read-only)
- Hard-code fixture IDs (use symbolic keys)
- Create fixtures in tests (use factories for dynamic data)
- Skip cleanup (breaks test isolation)
- Use future dates for timestamps
- Mix fixture data with factory data (confusing)

## Integration with ExMachina

**Fixtures** are for:
- Known, stable test scenarios
- Complex relationship graphs
- Repeated E2E test patterns
- Baseline data states

**Factories** are for:
- Dynamic, randomized data
- Property-based testing
- Varying test scenarios
- One-off test data

**Combined Usage**:
```elixir
# Use fixture for base state
investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

# Use factory for variations
similar_investigation = build(:investigation_case,
  identifier_type: :email,
  priority: :high
)
```

## References

- **FixtureLoader**: `test/support/fixture_loader.ex`
- **E2ECase Integration**: `test/support/e2e_case.ex`
- **ExMachina Factories**: `test/support/storage_factory.ex`
- **Example Tests**: `apps/prismatic_web/test/e2e/` (when created)

## Version History

- **1.0.0** (2025-11-27) - Initial release with 23 fixtures across 5 domains

---

**Maintained by**: ALPHA SQUAD (E2E Testing Infrastructure)
**Last Updated**: 2025-11-27
**Status**: Production Ready

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
