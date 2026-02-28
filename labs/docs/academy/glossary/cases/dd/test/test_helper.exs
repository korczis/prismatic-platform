# Test Helper for DD Integration Academy Tests

# Load test helpers
Code.require_file("support/dd_test_helpers.ex", __DIR__)

# Configure ExUnit
ExUnit.start([
  # Enable property-based testing
  exclude: [:property_test],
  include: [:unit, :integration],

  # Performance and benchmarking
  exclude: [:benchmark, :performance, :concurrency],

  # Capture logs for testing
  capture_log: true,

  # Test timeout
  timeout: 30_000,

  # Maximum number of cases to run
  max_cases: :infinity,

  # Formatters
  formatters: [ExUnit.CLIFormatter]
])

# Mock setup for external dependencies
:meck.new(PrismaticDD.IntakeCase, [:non_strict, :passthrough])
:meck.new(PrismaticPowerGraph, [:non_strict, :passthrough])

# Configure test environment
Application.put_env(:dd_integration_test, :test_mode, true)

# Test tags configuration
ExUnit.configure([
  # Default excludes
  exclude: [
    :benchmark,     # Exclude benchmarks by default (run manually)
    :performance,   # Exclude performance tests by default
    :concurrency,   # Exclude concurrency tests by default
    :property_test, # Exclude property-based tests by default (they're slow)
    :integration    # Can be included with --include integration
  ],

  # Test timing
  timeout: 60_000,  # 60 seconds for slow tests

  # Capture IO
  capture_log: true,

  # Test runners
  max_cases: System.schedulers_online() * 2
])

# Helper functions for test configuration

defmodule TestConfig do
  @moduledoc """
  Test configuration utilities for DD integration tests.
  """

  def run_all_tests do
    """
    Run all tests including slow ones:
    mix test --include property_test --include performance --include concurrency --include benchmark
    """
  end

  def run_unit_tests do
    """
    Run only unit tests:
    mix test --exclude integration --exclude benchmark --exclude performance
    """
  end

  def run_integration_tests do
    """
    Run integration tests:
    mix test --include integration
    """
  end

  def run_benchmarks do
    """
    Run benchmarks:
    mix test --include benchmark test/benchmarks/
    """
  end

  def run_property_tests do
    """
    Run property-based tests:
    mix test --include property_test
    """
  end

  def coverage_report do
    """
    Generate coverage report:
    mix test --cover
    """
  end

  def test_commands do
    [
      run_all_tests(),
      run_unit_tests(),
      run_integration_tests(),
      run_benchmarks(),
      run_property_tests(),
      coverage_report()
    ]
    |> Enum.join("\n\n")
  end
end

# Print test configuration
IO.puts """

🧪 DD Integration Test Suite Configuration
==========================================

Test Structure:
- Unit Tests: labs/docs/academy/glossary/cases/dd/test/integration/
- Integration Tests: labs/docs/academy/glossary/cases/dd/test/integration_test.exs
- Benchmarks: labs/docs/academy/glossary/cases/dd/test/benchmarks/
- Test Helpers: labs/docs/academy/glossary/cases/dd/test/support/

Test Commands:
#{TestConfig.test_commands()}

Coverage Target: 100%
Modules Under Test:
- Labs.Academy.DD.Integration.PowerGraphDDBridge
- Labs.Academy.DD.Integration.CaseEntityMapper
- Labs.Academy.DD.Integration.EvidenceChain

Test Categories:
✓ Unit tests (all public functions)
✓ Integration tests (cross-module workflows)
✓ Property-based tests (data integrity)
✓ Performance benchmarks
✓ Concurrency tests
✓ Error handling tests
✓ Edge case tests

"""