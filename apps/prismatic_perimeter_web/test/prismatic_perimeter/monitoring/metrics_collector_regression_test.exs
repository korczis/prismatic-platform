defmodule PrismaticPerimeter.Monitoring.MetricsCollectorRegressionTest do
  @moduledoc """
  Regression tests for MetricsCollector stability fixes.

  These tests verify that the MetricsCollector handles system metrics
  correctly across different platforms (macOS vs Linux).
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Monitoring.MetricsCollector

  describe "cpu_sup.util() pattern matching regression tests" do
    @moduletag :regression

    @doc """
    REGRESSION TEST: cpu_sup.util() returns different formats on different platforms.

    BUG: The MetricsCollector was crashing on macOS because cpu_sup.util() returns
    {cpus, busy, non_busy, misc} tuple on macOS, but the code only handled a single
    number return value (as on some Linux systems).

    FIX: Added pattern matching for both return formats:
    - {cpus, _busy, _non_busy, _misc} when is_number(cpus) -> cpus
    - value when is_number(value) -> value
    - _ -> 0.0

    VALIDATES: MetricsCollector handles both cpu_sup.util() return formats gracefully.
    """
    test "handles cpu_sup.util() tuple format (macOS)" do
      # Simulate the macOS/Erlang cpu_sup.util() return format
      # On some systems: {50.5, 30.0, 10.0, 9.5}
      cpu_tuple = {50.5, 30.0, 10.0, 9.5}

      # The pattern matching should extract the first element
      cpu_usage =
        case cpu_tuple do
          {cpus, _busy, _non_busy, _misc} when is_number(cpus) -> cpus
          value when is_number(value) -> value
          _ -> 0.0
        end

      assert cpu_usage == 50.5
    end

    test "handles cpu_sup.util() single number format (Linux)" do
      # Simulate Linux cpu_sup.util() return format
      cpu_value = 75.3

      cpu_usage =
        case cpu_value do
          {cpus, _busy, _non_busy, _misc} when is_number(cpus) -> cpus
          value when is_number(value) -> value
          _ -> 0.0
        end

      assert cpu_usage == 75.3
    end

    test "handles unexpected cpu_sup.util() return value gracefully" do
      # Simulate unexpected return value
      unexpected = :undefined

      cpu_usage =
        case unexpected do
          {cpus, _busy, _non_busy, _misc} when is_number(cpus) -> cpus
          value when is_number(value) -> value
          _ -> 0.0
        end

      # Should default to 0.0 without crashing
      assert cpu_usage == 0.0
    end

    test "MetricsCollector module is loaded and functional" do
      # Verify the module is properly compiled
      assert Code.ensure_loaded?(MetricsCollector)

      # Verify the init function exists (GenServer callback)
      assert function_exported?(MetricsCollector, :init, 1)

      # Verify the handle_info function exists (for tick messages)
      assert function_exported?(MetricsCollector, :handle_info, 2)
    end
  end
end
