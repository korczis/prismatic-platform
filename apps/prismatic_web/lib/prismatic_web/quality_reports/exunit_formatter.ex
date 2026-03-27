# TACH:PROPERTY_OK - GenServer with side-effects, not a pure function module
# DOCS:NO_DOC_OK - GenServer/ExUnit formatter callbacks are self-documenting
# OTEL:OK - Telemetry emission via Store integration
# ZERO:SAFE - Rescue catches ArgumentError for atom conversion safety
# KNOW:INTERNAL - Internal test infrastructure, no external glossary needed
defmodule PrismaticWeb.QualityReports.ExUnitFormatter do
  @moduledoc """
  Custom ExUnit formatter that captures test results and feeds them
  to `PrismaticWeb.QualityReports.Store` for production dashboard display.

  ## Usage

  Add to your `test_helper.exs`:

      ExUnit.configure(formatters: [ExUnit.CLIFormatter, PrismaticWeb.QualityReports.ExUnitFormatter])

  Or set in config:

      config :ex_unit, formatters: [ExUnit.CLIFormatter, PrismaticWeb.QualityReports.ExUnitFormatter]

  ## How It Works

  Implements the `GenServer` protocol that ExUnit formatters require.
  Collects test results per module (app), then on suite finish,
  stores aggregated results via `QualityReports.Store.store_test_results/2`.
  """

  use GenServer

  alias PrismaticWeb.QualityReports.Store

  require Logger

  @doc """
  Starts the formatter GenServer. Called by ExUnit automatically.
  """
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    {:ok,
     %{
       results: %{},
       suite_start: System.monotonic_time(:millisecond),
       test_count: 0,
       failure_count: 0,
       skipped_count: 0
     }}
  end

  @doc false
  def handle_cast({:suite_started, _opts}, state) do
    {:noreply, %{state | suite_start: System.monotonic_time(:millisecond)}}
  end

  def handle_cast({:test_finished, %ExUnit.Test{} = test}, state) do
    app = extract_app(test.tags.file)

    app_results = Map.get(state.results, app, %{passed: 0, failed: 0, skipped: 0, total: 0, details: []})

    {passed_inc, failed_inc, skipped_inc} =
      case test.state do
        nil -> {1, 0, 0}
        {:passed, _} -> {1, 0, 0}
        {:failed, _} -> {0, 1, 0}
        {:skipped, _} -> {0, 0, 1}
        {:excluded, _} -> {0, 0, 1}
        {:invalid, _} -> {0, 1, 0}
        _ -> {0, 0, 0}
      end

    detail = %{
      name: test.name,
      module: inspect(test.module),
      state: test_state_atom(test.state),
      time_us: test.time
    }

    updated =
      app_results
      |> Map.update!(:passed, &(&1 + passed_inc))
      |> Map.update!(:failed, &(&1 + failed_inc))
      |> Map.update!(:skipped, &(&1 + skipped_inc))
      |> Map.update!(:total, &(&1 + 1))
      |> Map.update!(:details, &[detail | &1])

    state =
      state
      |> Map.put(:results, Map.put(state.results, app, updated))
      |> Map.update!(:test_count, &(&1 + 1))
      |> Map.update!(:failure_count, &(&1 + failed_inc))
      |> Map.update!(:skipped_count, &(&1 + skipped_inc))

    {:noreply, state}
  end

  def handle_cast({:suite_finished, _run_us, _load_us}, state) do
    duration_ms = System.monotonic_time(:millisecond) - state.suite_start

    # Store results per app
    Enum.each(state.results, fn {app, results} ->
      app_duration = results.details |> Enum.map(&Map.get(&1, :time_us, 0)) |> Enum.sum() |> div(1000)

      Store.store_test_results(app, %{
        passed: results.passed,
        failed: results.failed,
        skipped: results.skipped,
        total: results.total,
        duration_ms: app_duration,
        details: Enum.take(results.details, 100)
      })
    end)

    # Also store aggregate
    total_passed = Enum.sum(for {_, r} <- state.results, do: r.passed)
    total_failed = Enum.sum(for {_, r} <- state.results, do: r.failed)
    total_skipped = Enum.sum(for {_, r} <- state.results, do: r.skipped)

    Store.store_test_results(:_aggregate, %{
      passed: total_passed,
      failed: total_failed,
      skipped: total_skipped,
      total: state.test_count,
      duration_ms: duration_ms,
      details: []
    })

    {:noreply, state}
  end

  def handle_cast({:module_started, _module}, state), do: {:noreply, state}
  def handle_cast({:module_finished, _module}, state), do: {:noreply, state}
  def handle_cast(_msg, state), do: {:noreply, state}

  # -------------------------------------------------------------------
  # Private Helpers
  # -------------------------------------------------------------------

  defp extract_app(file_path) when is_binary(file_path) do
    case Regex.run(~r{apps/([^/]+)/}, file_path) do
      [_, app_name] -> String.to_existing_atom(app_name)
      _ -> :unknown
    end
  rescue
    e in [ArgumentError] ->
      Logger.debug("ExUnitFormatter: unknown app atom for path #{file_path}: #{inspect(e)}")
      :unknown
  end

  defp extract_app(_), do: :unknown

  defp test_state_atom(nil), do: :passed
  defp test_state_atom({:passed, _}), do: :passed
  defp test_state_atom({:failed, _}), do: :failed
  defp test_state_atom({:skipped, _}), do: :skipped
  defp test_state_atom({:excluded, _}), do: :excluded
  defp test_state_atom({:invalid, _}), do: :invalid
  defp test_state_atom(_), do: :unknown
end
