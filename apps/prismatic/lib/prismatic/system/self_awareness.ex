defmodule Prismatic.System.SelfAwareness do
  @moduledoc """
  System self-awareness capabilities.

  Provides a high-level API to determine if the system is healthy and self-aware.
  """

  alias Prismatic.System.SelfTest

  @doc """
  Checks if the system is self-aware (all health checks passing).

  Returns true only if the last self-test verdict was :green.
  """
  @spec self_aware?() :: boolean()
  def self_aware? do
    case SelfTest.last_result() do
      %{verdict: :green} -> true
      _ -> false
    end
  end

  @doc """
  Get the last self-test results.
  """
  @spec last_results() :: SelfTest.test_result() | nil
  def last_results do
    SelfTest.last_result()
  end

  @doc """
  Get historical self-test results.
  """
  @spec history(limit :: non_neg_integer()) :: [SelfTest.test_result()]
  def history(limit \\ 10) do
    SelfTest.history(limit)
  end

  @doc """
  Get a summary of system health status.
  """
  @spec health_summary() :: map()
  def health_summary do
    case SelfTest.last_result() do
      nil ->
        %{
          status: :unknown,
          self_aware?: false,
          last_check: nil,
          message: "No self-test has been run yet"
        }

      %{verdict: verdict, timestamp: timestamp, checks: checks} = result ->
        failed_checks = Enum.filter(checks, fn c -> not c.ok? end)

        %{
          status: verdict,
          self_aware?: verdict == :green,
          last_check: timestamp,
          total_checks: length(checks),
          failed_checks: length(failed_checks),
          failed_names: Enum.map(failed_checks, & &1.name),
          duration_ms: result.duration_ms,
          message: health_message(verdict, failed_checks)
        }
    end
  end

  @doc """
  Run a self-test if needed based on staleness.

  Returns the test result if a new test was run, or :not_needed if recent test exists.
  """
  @spec ensure_fresh_test(max_age_seconds :: non_neg_integer()) ::
          SelfTest.test_result() | :not_needed
  @spec ensure_fresh_test(term()) :: term()
  def ensure_fresh_test(max_age_seconds \\ 300) do
    case SelfTest.last_result() do
      nil ->
        SelfTest.run()

      %{timestamp: timestamp} ->
        age_seconds = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), timestamp)

        if age_seconds > max_age_seconds do
          SelfTest.run()
        else
          :not_needed
        end
    end
  end

  # Private functions

  defp health_message(:green, _), do: "All systems operational"

  defp health_message(:yellow, failed),
    do: "Degraded performance - #{length(failed)} check(s) failing"

  defp health_message(:red, failed), do: "System unhealthy - #{length(failed)} check(s) failing"
end
