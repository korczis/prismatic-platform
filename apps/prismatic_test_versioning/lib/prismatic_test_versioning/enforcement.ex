defmodule PrismaticTestVersioning.Enforcement do
  @moduledoc """
  Enforcement tracking for versioned test fixtures.

  Provides:
  - Test result recording
  - Regression detection
  - Historical analysis
  - Quality gate integration
  """

  alias PrismaticTestVersioning.Enforcement.Tracker

  @type fixture_id :: String.t()
  @type result_status :: :pass | :fail | :skip | :error

  @doc """
  Records a test result for a fixture.

  ## Examples

      :ok = Enforcement.record_result("osint-001", :pass, %{duration_ms: 150})
      :ok = Enforcement.record_result("osint-002", :fail, %{error: "timeout"})

  """
  @spec record_result(fixture_id(), result_status(), map()) :: :ok | {:error, term()}
  def record_result(fixture_id, status, metadata \\ %{}) do
    validate_status!(status)
    Tracker.record(fixture_id, status, metadata)
  end

  @doc """
  Returns enforcement summary statistics.

  ## Examples

      {:ok, summary} = Enforcement.summary()
      # => %{total: 100, passed: 95, failed: 3, skipped: 2, pass_rate: 0.95}

  """
  @spec summary() :: {:ok, map()}
  def summary do
    {:ok, Tracker.summary()}
  end

  @doc """
  Detects regressions by comparing current results against historical data.

  A regression is detected when a fixture that previously passed now fails.

  ## Examples

      {:ok, regressions} = Enforcement.detect_regressions("v1")
      # => [%{fixture_id: "osint-001", previous: :pass, current: :fail}]

  """
  @spec detect_regressions(String.t()) :: {:ok, list(map())} | {:error, term()}
  def detect_regressions(_version) do
    current_results = Tracker.all_results()

    case Tracker.load_history() do
      {:ok, history} ->
        regressions = find_regressions(current_results, history)
        {:ok, regressions}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets all results for a specific fixture.
  """
  @spec get_fixture_results(fixture_id()) :: list(map())
  def get_fixture_results(fixture_id) do
    Tracker.get_results(fixture_id)
  end

  @doc """
  Persists current enforcement results to disk.
  """
  @spec persist_results() :: :ok | {:error, term()}
  def persist_results do
    Tracker.persist()
  end

  @doc """
  Checks if all fixtures passed (for quality gate integration).
  """
  @spec all_passed?() :: boolean()
  def all_passed? do
    {:ok, summary} = summary()
    summary.failed == 0 and summary.errors == 0
  end

  @doc """
  Returns failures for debugging.
  """
  @spec get_failures() :: list(map())
  def get_failures do
    Tracker.all_results()
    |> Enum.filter(&(&1.status in [:fail, :error]))
  end

  @doc """
  Clears all enforcement results (for testing).
  """
  @spec clear() :: :ok
  def clear do
    Tracker.clear()
  end

  # Private helpers

  defp validate_status!(status) when status in [:pass, :fail, :skip, :error], do: :ok

  defp validate_status!(status) do
    raise ArgumentError, "Invalid status: #{inspect(status)}. Must be :pass, :fail, :skip, or :error"
  end

  defp find_regressions(current_results, history) do
    # Get the most recent historical results per fixture
    historical_status = extract_historical_status(history)

    # Build current status map
    current_status =
      current_results
      |> Enum.group_by(& &1.fixture_id)
      |> Enum.map(fn {id, results} ->
        # Use the most recent result
        latest = Enum.max_by(results, & &1.timestamp)
        {id, latest.status}
      end)
      |> Map.new()

    # Find regressions: was passing, now failing
    current_status
    |> Enum.filter(fn {fixture_id, current} ->
      case Map.get(historical_status, fixture_id) do
        :pass when current in [:fail, :error] -> true
        _ -> false
      end
    end)
    |> Enum.map(fn {fixture_id, current} ->
      %{
        fixture_id: fixture_id,
        previous: Map.get(historical_status, fixture_id),
        current: current,
        detected_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    end)
  end

  defp extract_historical_status(history) do
    # Get the most recent status for each fixture from history
    history
    |> Enum.flat_map(fn session ->
      session["results"] || []
    end)
    |> Enum.group_by(& &1["fixture_id"])
    |> Enum.map(fn {id, results} ->
      # Sort by timestamp descending, take the most recent
      latest =
        results
        |> Enum.sort_by(&(&1["timestamp"] || ""), :desc)
        |> List.first()

      status =
        case latest["status"] do
          "pass" -> :pass
          "fail" -> :fail
          "skip" -> :skip
          "error" -> :error
          atom when is_atom(atom) -> atom
          _ -> :unknown
        end

      {id, status}
    end)
    |> Map.new()
  end
end
