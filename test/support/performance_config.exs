# 🚀 BUILD ACCELERATION: Global test performance configuration
defmodule TestPerformanceConfig do
  @moduledoc """
  Global configuration for optimal test performance across the platform.
  """

  @doc "Configure ExUnit for maximum performance"
  def configure_performance do
    ExUnit.configure([
      # Maximum parallel execution
      max_cases: System.schedulers_online() * 2,

      # Optimized timeouts
      timeout: 60_000,

      # Exclude slow tests by default (run explicitly when needed)
      exclude: [:slow, :integration, :e2e, :property],

      # Optimize reporting
      formatters: [ExUnit.CLIFormatter],
      capture_log: true,

      # Memory optimization for large test suites
      assert_receive_timeout: 1_000
    ])
  end

  @doc "Get optimal test configuration for different test types"
  def get_config(:unit), do: [async: true, timeout: 5_000]
  def get_config(:integration), do: [async: false, timeout: 30_000]
  def get_config(:e2e), do: [async: false, timeout: 120_000]
  def get_config(:property), do: [async: true, timeout: 60_000]
  def get_config(_), do: [async: true, timeout: 10_000]
end
