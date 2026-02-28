# E2E Testing Framework - Investigation Domain

**Version**: 1.0.0
**Last Updated**: 2025-11-14
**Status**: Production-Ready

## Overview

Comprehensive end-to-end testing infrastructure for the Investigation domain, providing production-grade test helpers, mock agent servers, and pre-configured test scenarios for validating complete investigation lifecycles.

## Directory Structure

```
test/e2e/
├── README.md                           # This file
├── support/                            # E2E test helpers
│   ├── e2e_case.ex                     # E2E test case module
│   ├── mock_agent_server.ex            # Mock agent responses
│   └── investigation_factory.ex        # Test data factories
└── investigations/                     # Investigation E2E tests
    ├── investigation_lifecycle_test.exs
    ├── osint_pipeline_test.exs
    └── report_generation_test.exs
```

## Quick Start

### Basic E2E Test

```elixir
defmodule MyE2ETest do
  use Prismatic.E2ECase, async: false

  @moduletag :e2e

  test "complete investigation lifecycle" do
    # Create case and run investigation
    investigation = complete_investigation("test@example.com", :email)

    # Verify results
    assert investigation.run.status == :completed
    assert length(investigation.osint_results) == 3
    assert investigation.report != nil

    # Verify markdown export
    markdown = EpistemicReport.to_markdown(investigation.report)
    assert markdown =~ "# Epistemic OSINT Report"
  end
end
```

### Running E2E Tests

```bash
# Run all E2E tests
mix test --include e2e

# Run specific E2E test file
mix test --include e2e apps/prismatic/test/e2e/investigations/investigation_lifecycle_test.exs

# Run with verbose output
mix test --include e2e --trace

# Run single E2E test
mix test --include e2e apps/prismatic/test/e2e/investigations/investigation_lifecycle_test.exs:42
```

## E2E Test Helpers

### Prismatic.E2ECase

Main test case module providing comprehensive helpers for E2E testing.

#### Factory Functions

```elixir
# Create test case
case_record = create_test_case("test@example.com", :email)
case_record = create_test_case("12345678", :ico, priority: :high)

# Start investigation run
{:ok, run} = start_investigation_run(case_record)

# Complete investigation (all phases)
investigation = complete_investigation("test@example.com", :email)
investigation = complete_investigation("12345678", :ico, agents: [:business])
```

#### Simulation Functions

```elixir
# Simulate OSINT collection phase
osint_results = simulate_osint_phase(run, [:email, :business, :social])
osint_results = simulate_osint_phase(run, [:email], identifier: "custom@test.com")

# Simulate IR analysis phase
analysis_results = simulate_analysis_phase(run, osint_results)

# Create test report
{:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)
```

#### State Assertions

```elixir
# Assert investigation state
assert_investigation_state(run, :initialized)
assert_investigation_state(run, :collecting)
assert_investigation_state(run, :analyzing)
assert_investigation_state(run, :synthesizing)
assert_investigation_state(run, :complete)
assert_investigation_state(run, :failed)

# Wait for specific status
run = wait_for_run_status(run, :completed, timeout: 5_000)
```

### Prismatic.E2ECase.MockAgentServer

Mock agent server providing deterministic, consistent responses.

#### OSINT Data

```elixir
# Email intelligence
email_data = MockAgentServer.osint_data(:email, "test@example.com")
assert email_data.confidence == 0.87
assert length(email_data.data.breaches) == 2

# Czech business intelligence
business_data = MockAgentServer.osint_data(:business, "12345678")
assert business_data.confidence == 0.92
assert business_data.data.status == :active

# Social media intelligence
social_data = MockAgentServer.osint_data(:social, "test@example.com")
assert social_data.confidence == 0.78
assert length(social_data.data.social_profiles) == 3
```

#### Analysis Data

```elixir
# Risk analysis
risk_analysis = MockAgentServer.analyze_risk(osint_results)
assert risk_analysis.confidence == 0.85
assert risk_analysis.data.risk_level in [:low, :medium, :high, :critical]

# Identity verification
identity_analysis = MockAgentServer.analyze_identity(osint_results)
assert identity_analysis.confidence == 0.90
assert identity_analysis.data.identity_verified == true
```

### Prismatic.E2ECase.InvestigationFactory

Pre-configured test scenarios with realistic data.

#### Available Scenarios

```elixir
alias Prismatic.E2ECase.InvestigationFactory, as: Factory

# Email investigation (medium risk)
scenario = Factory.email_investigation_scenario()
{:ok, case_record} = Investigations.create_case(scenario.case_params)

# IČO investigation (low risk)
scenario = Factory.ico_investigation_scenario()

# High-risk investigation (multiple breaches, court cases)
scenario = Factory.high_risk_investigation_scenario()

# Low-risk investigation (clean record)
scenario = Factory.low_risk_investigation_scenario()

# Concurrent investigations
scenario = Factory.concurrent_investigation_scenario(count: 5)

# Failed investigation (error handling)
scenario = Factory.failed_investigation_scenario()
```

#### Using Scenarios

```elixir
test "high-risk investigation with multiple red flags" do
  scenario = Factory.high_risk_investigation_scenario()

  # Create case from scenario
  {:ok, case_record} = Investigations.create_case(scenario.case_params)
  {:ok, run} = Investigations.start_epistemic_run(case_record)

  # Generate mock results
  osint_params = Factory.mock_osint_results(scenario, run.id)
  osint_results = Enum.map(osint_params, &Investigations.create_ir_result!/1)

  analysis_params = Factory.mock_analysis_results(scenario, run.id, osint_results)
  analysis_results = Enum.map(analysis_params, &Investigations.create_ir_result!/1)

  # Verify expected risk level
  risk_result = Enum.find(analysis_results, &(&1.agent_id == "risk-intelligence-commander"))
  assert risk_result.data.risk_level == scenario.expected_risk_level
end
```

## Test Scenarios

### 1. Complete Investigation Lifecycle

**Path**: `test/e2e/investigations/investigation_lifecycle_test.exs`

Tests the complete end-to-end flow:
1. Case creation
2. Run initialization
3. OSINT collection (3 agents)
4. IR analysis (2 agents)
5. Report synthesis
6. Run completion
7. Markdown export

**Duration**: ~500ms

### 2. Error Handling & Graceful Degradation

Tests failure scenarios:
- Agent timeouts
- Network errors
- Database failures
- Invalid data handling
- Partial result handling

**Duration**: ~300ms

### 3. Concurrent Investigations

Tests multiple simultaneous investigations:
- No data interference
- Independent progress tracking
- Database isolation
- Resource contention handling

**Duration**: ~800ms

### 4. Phase Transitions

Tests investigation state machine:
- Valid state transitions
- Invalid transition rejection
- Progress tracking accuracy
- Timestamp consistency

**Duration**: ~200ms

### 5. Database Persistence

Tests data integrity:
- All associations correct
- Foreign key constraints
- Transaction rollback handling
- Concurrent write safety

**Duration**: ~300ms

## Mock Agent Characteristics

### Deterministic Responses

- **Same input → Same output**: Ensures reproducible tests
- **Parameterized data**: Uses provided identifiers for context
- **Realistic structure**: Matches production agent responses
- **Consistent confidence**: Confidence scores align with production

### Supported Agent Types

#### OSINT Agents

1. **Email Intelligence Specialist** (`:email`)
   - Data breaches (HaveIBeenPwned)
   - Email reputation
   - Domain information
   - Confidence: 0.87

2. **Czech Business Intelligence Specialist** (`:business`)
   - IČO lookup (ARES)
   - Company registration
   - Court cases
   - Insolvency records
   - Confidence: 0.92

3. **OSINT Engines Specialist** (`:social`)
   - Multi-engine search (Google, Bing, DuckDuckGo)
   - Social media profiles
   - Web presence assessment
   - Confidence: 0.78

#### IR/Reasoning Agents

1. **Risk Intelligence Commander** (`:risk`)
   - Risk level calculation
   - Risk factor identification
   - Mitigation recommendations
   - Confidence: 0.85

2. **Identity Intelligence Commander** (`:identity`)
   - Identity verification
   - Cross-source correlation
   - Attribute extraction
   - Confidence: 0.90

## Configuration

### test_helper.exs

E2E tests are excluded by default. Enable with `--include e2e` flag.

```elixir
# apps/prismatic/test/test_helper.exs
ExUnit.configure(exclude: [:e2e], timeout: 60_000)

# Run E2E tests with: mix test --include e2e
```

### Timeout Settings

E2E tests use extended timeouts:

```elixir
@moduletag :e2e
@moduletag timeout: 60_000  # 60 seconds
```

### Database Isolation

All E2E tests use database sandbox for isolation:

```elixir
use Prismatic.E2ECase, async: false
# async: false ensures proper database isolation
```

## Best Practices

### 1. Test Organization

```elixir
describe "Complete Investigation Lifecycle" do
  @tag :complete_lifecycle
  test "email investigation: create → osint → analysis → report → export" do
    # Test implementation
  end
end

describe "Error Handling" do
  @tag :error_handling
  test "investigation with agent failure: graceful degradation" do
    # Test implementation
  end
end
```

### 2. Use Factories

```elixir
# ✅ GOOD: Use factory functions
investigation = complete_investigation("test@example.com", :email)

# ❌ BAD: Manual case creation and orchestration
{:ok, case_record} = Investigations.create_case(%{...})
{:ok, run} = Investigations.start_epistemic_run(case_record)
# ... many lines of manual setup
```

### 3. Use Mock Agent Server

```elixir
# ✅ GOOD: Use mock agent server
osint_results = simulate_osint_phase(run, [:email, :business])

# ❌ BAD: Real API calls
{:ok, result} = EmailIntelligenceAgent.fetch_breaches("test@example.com")
```

### 4. Assert State Transitions

```elixir
# ✅ GOOD: Use state assertion helpers
assert_investigation_state(run, :collecting)
assert_investigation_state(run, :complete)

# ❌ BAD: Manual field assertions
assert run.status == :collecting
assert run.started_at != nil
assert run.completed_at == nil
# ... many lines of assertions
```

### 5. Use Scenarios for Complex Tests

```elixir
# ✅ GOOD: Use pre-configured scenarios
scenario = Factory.high_risk_investigation_scenario()
{:ok, case_record} = Investigations.create_case(scenario.case_params)

# ❌ BAD: Inline complex test data
{:ok, case_record} = Investigations.create_case(%{
  identifier: "suspicious@example.com",
  identifier_type: :email,
  priority: :urgent,
  # ... 30 lines of test data
})
```

## Troubleshooting

### E2E Tests Not Running

```bash
# Make sure to include :e2e tag
mix test --include e2e

# Check test is tagged correctly
@moduletag :e2e
```

### Database Connection Errors

```bash
# Verify Repo is started
mix test --trace

# Check test_helper.exs loads application
case Application.ensure_all_started(:prismatic) do
  {:ok, _apps} -> IO.puts("✅ Prismatic application started")
  # ...
end
```

### Timeout Errors

```elixir
# Increase timeout for slow tests
@moduletag timeout: 120_000  # 2 minutes

# Or in specific test
test "slow investigation", timeout: 120_000 do
  # ...
end
```

### Mock Agent Data Issues

```elixir
# Verify mock data structure
mock_data = MockAgentServer.osint_data(:email, "test@example.com")
IO.inspect(mock_data, label: "Mock Data")

# Check agent type is supported
assert agent_type in [:email, :business, :social]
```

### State Assertion Failures

```elixir
# Reload run from database before asserting
run = Repo.reload(run)
assert_investigation_state(run, :completed)

# Or use wait helper for async transitions
run = wait_for_run_status(run, :completed, timeout: 5_000)
```

## Performance Benchmarks

| Test Scenario | Duration | Database Queries | Memory Usage |
|---------------|----------|------------------|--------------|
| Complete Lifecycle | ~500ms | 15-20 | ~10MB |
| Error Handling | ~300ms | 5-10 | ~5MB |
| Concurrent (3x) | ~800ms | 30-40 | ~20MB |
| Phase Transitions | ~200ms | 8-12 | ~4MB |
| Database Persistence | ~300ms | 10-15 | ~6MB |

**Total E2E Suite**: ~2-3 seconds for all scenarios

## Maintenance

### Adding New Agent Types

1. Add agent type to `MockAgentServer.osint_data/2`
2. Update `agent_id_for_type/1` helper
3. Add scenario to `InvestigationFactory`
4. Create E2E test using new agent type

### Adding New Test Scenarios

1. Create factory function in `InvestigationFactory`
2. Write E2E test using scenario
3. Update this README with scenario description
4. Add performance benchmark

### Updating Mock Data

1. Update `MockAgentServer` functions
2. Verify all E2E tests still pass
3. Update confidence scores if needed
4. Document breaking changes

## Related Documentation

- **[Investigation Context](../../lib/prismatic/investigations.ex)** - Business logic
- **[Run Coordinator](../../lib/prismatic/investigations/run_coordinator.ex)** - Orchestration
- **[Data Case](../support/data_case.ex)** - Database test helpers
- **[Investigations Test](../prismatic/investigations/)** - Unit tests

## Support

For questions or issues with E2E testing:

1. Check this README for common patterns
2. Review existing E2E tests for examples
3. Check troubleshooting section
4. Consult unit tests for component behavior

---

**Built for reliability. Designed for maintainability. Ready for production.** 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
