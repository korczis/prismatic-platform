# Property Test Configuration for PrismaticIrPvm
#
# This file configures property-based testing for the IR/PVM application,
# ensuring comprehensive coverage and consistent test execution.

# Configure ExUnitProperties
Application.put_env(:stream_data, :max_runs, 100)
Application.put_env(:stream_data, :max_run_time, 30_000)
Application.put_env(:stream_data, :max_shrinking_steps, 100)

# Configure PropCheck
Application.put_env(:propcheck, :numtests, 100)
Application.put_env(:propcheck, :max_size, 100)
Application.put_env(:propcheck, :max_shrinks, 1000)

# Test environment configuration
ExUnit.configure(
  timeout: 60_000,
  capture_log: true,
  exclude: [
    :property,      # Run property tests separately
    :integration,   # Run integration tests separately
    :benchmark,     # Exclude benchmarks by default
    :slow          # Exclude slow tests by default
  ]
)

# Property test configuration
defmodule PropertyTestConfig do
  @moduledoc """
  Configuration and utilities for property-based testing.
  """

  @doc """
  Property test run configuration.
  """
  def property_config do
    %{
      max_runs: 100,
      max_run_time: 30_000,
      start_size: 1,
      max_size: 50
    }
  end

  @doc """
  Integration test configuration.
  """
  def integration_config do
    %{
      timeout: 30_000,
      max_concurrency: 10
    }
  end

  @doc """
  Test tags for different test categories.
  """
  def test_tags do
    %{
      property: :property_based_testing,
      integration: :integration_testing,
      unit: :unit_testing,
      benchmark: :performance_testing,
      slow: :extended_testing
    }
  end
end
