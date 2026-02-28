defmodule Prismatic.AIAD.SixSigma.GateExecutor do
  @moduledoc """
  AIAD SIX SIGMA Gate Executor - Manages gate execution lifecycle.

  Provides advanced gate execution capabilities:
  - Parallel and sequential execution strategies
  - Timeout handling and circuit breaking
  - Progress tracking and callbacks
  - Result aggregation and analysis

  ## Usage

      # Execute gates with progress callback
      {:ok, results} = GateExecutor.execute_gates([:compile_warnings, :format], fn progress ->
        IO.puts("Progress: \#{progress.completed}/\#{progress.total}")
      end)

      # Execute with timeout
      {:ok, results} = GateExecutor.execute_gates(gates, timeout: 60_000)

  """

  require Logger

  alias Prismatic.AIAD.QualityGuards

  @type progress :: %{
          completed: non_neg_integer(),
          total: non_neg_integer(),
          current_gate: atom() | nil,
          elapsed_ms: non_neg_integer()
        }

  @type execution_opts :: [
          parallel: boolean(),
          timeout: non_neg_integer(),
          on_progress: (progress() -> any()) | nil,
          on_gate_complete: (atom(), map() -> any()) | nil,
          max_concurrency: non_neg_integer(),
          fail_fast: boolean()
        ]

  @default_opts [
    parallel: true,
    timeout: 300_000,
    on_progress: nil,
    on_gate_complete: nil,
    max_concurrency: System.schedulers_online(),
    fail_fast: false
  ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Execute a list of quality gates with specified options.

  ## Options

  - `:parallel` - Run gates in parallel (default: true)
  - `:timeout` - Timeout per gate in milliseconds (default: 300_000)
  - `:on_progress` - Callback for progress updates
  - `:on_gate_complete` - Callback when a gate completes
  - `:max_concurrency` - Max parallel gates (default: schedulers_online)
  - `:fail_fast` - Stop on first failure (default: false)

  ## Returns

  - `{:ok, results}` - Map of gate name to result
  - `{:error, reason}` - Execution failed
  """
  @spec execute_gates([atom()], execution_opts()) :: {:ok, map()} | {:error, term()}
  def execute_gates(gates, opts \\ []) when is_list(gates) do
    opts = Keyword.merge(@default_opts, opts)
    start_time = System.monotonic_time(:millisecond)

    # Initialize progress tracking
    progress = %{
      completed: 0,
      total: length(gates),
      current_gate: nil,
      elapsed_ms: 0,
      start_time: start_time
    }

    # Execute gates based on strategy
    result =
      if Keyword.get(opts, :parallel, false) do
        execute_parallel(gates, progress, opts)
      else
        execute_sequential(gates, progress, opts)
      end

    case result do
      {:ok, results} ->
        end_time = System.monotonic_time(:millisecond)
        total_duration = end_time - start_time
        {:ok, %{gates: results, total_duration_ms: total_duration}}

      error ->
        error
    end
  end

  @doc """
  Execute a single gate with timeout protection.
  """
  @spec execute_single(atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute_single(gate, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 300_000)

    task =
      Task.async(fn ->
        QualityGuards.run_gate(gate, opts)
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        result

      nil ->
        {:error, :timeout}

      {:exit, reason} ->
        {:error, {:exit, reason}}
    end
  end

  @doc """
  Analyze execution results and generate summary.
  """
  @spec analyze_results(map()) :: map()
  def analyze_results(%{gates: results, total_duration_ms: duration}) do
    gate_results = Map.values(results)

    %{
      total_gates: length(gate_results),
      passed: Enum.count(gate_results, &(&1.status == :pass)),
      failed: Enum.count(gate_results, &(&1.status == :fail)),
      warnings: Enum.count(gate_results, &(&1.status == :warning)),
      errors: Enum.count(gate_results, &(&1.status == :error)),
      skipped: Enum.count(gate_results, &(&1.status == :skip)),
      total_duration_ms: duration,
      avg_gate_duration_ms: calculate_avg_duration(gate_results),
      slowest_gate: find_slowest_gate(results),
      fastest_gate: find_fastest_gate(results),
      critical_failures: find_critical_failures(results),
      all_passed: Enum.all?(gate_results, &(&1.status in [:pass, :skip]))
    }
  end

  # ===========================================================================
  # Parallel Execution
  # ===========================================================================

  defp execute_parallel(gates, progress, opts) do
    on_progress = Keyword.get(opts, :on_progress)
    on_gate_complete = Keyword.get(opts, :on_gate_complete)
    timeout = Keyword.get(opts, :timeout, 300_000)
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online())
    fail_fast = Keyword.get(opts, :fail_fast, false)

    # Notify start
    if on_progress, do: on_progress.(progress)

    try do
      results =
        gates
        |> Task.async_stream(
          fn gate ->
            # Update progress for current gate
            updated_progress = %{progress | current_gate: gate}
            if on_progress, do: on_progress.(updated_progress)

            # Execute gate
            case execute_single(gate, opts) do
              {:ok, result} ->
                if on_gate_complete, do: on_gate_complete.(gate, result)
                {gate, result}

              {:error, reason} ->
                error_result = %{
                  gate: gate,
                  status: :error,
                  duration_ms: 0,
                  message: "Execution error: #{inspect(reason)}",
                  violations: [],
                  metadata: %{error: reason}
                }

                if on_gate_complete, do: on_gate_complete.(gate, error_result)
                {gate, error_result}
            end
          end,
          timeout: timeout,
          max_concurrency: max_concurrency,
          on_timeout: :kill_task
        )
        |> Enum.reduce_while({:ok, %{}, 0}, fn
          {:ok, {gate, result}}, {:ok, acc, completed} ->
            new_acc = Map.put(acc, gate, result)
            new_completed = completed + 1

            # Progress update
            if on_progress do
              on_progress.(%{
                progress
                | completed: new_completed,
                  current_gate: nil,
                  elapsed_ms: System.monotonic_time(:millisecond) - progress.start_time
              })
            end

            # Check fail fast
            if fail_fast && result.status == :fail do
              {:halt, {:error, {:fail_fast, gate, new_acc}}}
            else
              {:cont, {:ok, new_acc, new_completed}}
            end

          {:exit, reason}, {:ok, acc, _completed} ->
            Logger.error("Gate execution crashed: #{inspect(reason)}")

            if fail_fast do
              {:halt, {:error, {:crash, reason, acc}}}
            else
              {:cont, {:ok, acc, 0}}
            end
        end)

      case results do
        {:ok, gate_results, _} -> {:ok, gate_results}
        {:error, {:fail_fast, _gate, partial_results}} -> {:ok, partial_results}
        {:error, {:crash, _reason, partial_results}} -> {:ok, partial_results}
        error -> error
      end
    rescue
      e ->
        {:error, {:execution_error, Exception.message(e)}}
    end
  end

  # ===========================================================================
  # Sequential Execution
  # ===========================================================================

  defp execute_sequential(gates, progress, opts) do
    on_progress = Keyword.get(opts, :on_progress)
    on_gate_complete = Keyword.get(opts, :on_gate_complete)
    fail_fast = Keyword.get(opts, :fail_fast, false)

    # Notify start
    if on_progress, do: on_progress.(progress)

    result =
      Enum.reduce_while(gates, {:ok, %{}, 0}, fn gate, {:ok, acc, completed} ->
        # Update progress
        if on_progress do
          on_progress.(%{
            progress
            | completed: completed,
              current_gate: gate,
              elapsed_ms: System.monotonic_time(:millisecond) - progress.start_time
          })
        end

        # Execute gate
        case execute_single(gate, opts) do
          {:ok, gate_result} ->
            if on_gate_complete, do: on_gate_complete.(gate, gate_result)
            new_acc = Map.put(acc, gate, gate_result)

            # Progress update
            new_completed = completed + 1

            if on_progress do
              on_progress.(%{
                progress
                | completed: new_completed,
                  current_gate: nil,
                  elapsed_ms: System.monotonic_time(:millisecond) - progress.start_time
              })
            end

            # Check fail fast
            if fail_fast && gate_result.status == :fail do
              {:halt, {:ok, new_acc}}
            else
              {:cont, {:ok, new_acc, new_completed}}
            end

          {:error, reason} ->
            error_result = %{
              gate: gate,
              status: :error,
              duration_ms: 0,
              message: "Execution error: #{inspect(reason)}",
              violations: [],
              metadata: %{error: reason}
            }

            if on_gate_complete, do: on_gate_complete.(gate, error_result)
            new_acc = Map.put(acc, gate, error_result)

            if fail_fast do
              {:halt, {:ok, new_acc}}
            else
              {:cont, {:ok, new_acc, completed + 1}}
            end
        end
      end)

    case result do
      {:ok, gate_results, _} -> {:ok, gate_results}
      {:ok, gate_results} -> {:ok, gate_results}
      error -> error
    end
  end

  # ===========================================================================
  # Analysis Helpers
  # ===========================================================================

  defp calculate_avg_duration(results) do
    durations = Enum.map(results, & &1.duration_ms)

    case durations do
      [] -> 0
      _ -> div(Enum.sum(durations), length(durations))
    end
  end

  defp find_slowest_gate(results) do
    results
    |> Enum.max_by(fn {_gate, result} -> result.duration_ms end, fn ->
      {nil, %{duration_ms: 0}}
    end)
    |> case do
      {gate, result} -> %{gate: gate, duration_ms: result.duration_ms}
      _ -> nil
    end
  end

  defp find_fastest_gate(results) do
    results
    |> Enum.filter(fn {_gate, result} -> result.duration_ms > 0 end)
    |> Enum.min_by(fn {_gate, result} -> result.duration_ms end, fn ->
      {nil, %{duration_ms: 0}}
    end)
    |> case do
      {gate, result} -> %{gate: gate, duration_ms: result.duration_ms}
      _ -> nil
    end
  end

  defp find_critical_failures(results) do
    critical_gates = [:compile_warnings, :tests, :security]

    results
    |> Enum.filter(fn {gate, result} ->
      gate in critical_gates && result.status == :fail
    end)
    |> Enum.map(fn {gate, result} ->
      %{gate: gate, message: result.message, violations: length(result.violations)}
    end)
  end
end
