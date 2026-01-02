defmodule PVM.CostModel.History do
  @moduledoc """
  Stores historical execution costs for learning and calibration.

  PVM 3.0 Core Component - Phase 1

  ## Purpose

  The History module tracks actual execution costs and compares them
  with estimates to enable:
  - Cost model calibration
  - Prediction accuracy tracking
  - Trend analysis
  - Anomaly detection

  ## Storage

  Uses ETS for fast in-memory access with optional persistence
  to Ecto for long-term storage.

  ## Usage

      # Record actual execution cost
      :ok = PVM.CostModel.History.record_execution(execution_id, actual_cost)

      # Get historical average for instruction type
      avg = PVM.CostModel.History.get_average_cost(:http_fetch)

      # Compare and get calibration factor
      factor = PVM.CostModel.History.get_calibration_factor(:http_fetch)

      # Trigger calibration update
      :ok = PVM.CostModel.History.calibrate()
  """

  use GenServer
  require Logger

  alias PVM.CostModel.Estimate

  @table_name :pvm_cost_history
  @stats_table :pvm_cost_stats
  @max_history_size 10_000
  @calibration_min_samples 10

  # ============================================================================
  # Types
  # ============================================================================

  @type execution_record :: %{
          execution_id: String.t(),
          program_id: String.t() | nil,
          instruction_op: atom(),
          estimated: Estimate.t(),
          actual: Estimate.t(),
          accuracy: float(),
          recorded_at: DateTime.t()
        }

  @type cost_stats :: %{
          op: atom(),
          sample_count: non_neg_integer(),
          avg_time_ms: float(),
          avg_financial_usd: float(),
          accuracy_avg: float(),
          calibration_factor: float(),
          last_updated: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the History GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.CostModel.History.start_link(arg_1)
    result

    iex> PVM.CostModel.History.start_link(arg_2)
    result

    iex> PVM.CostModel.History.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records an execution with estimated and actual costs.

  ## Examples

      :ok = PVM.CostModel.History.record_execution(
        "exec_123",
        :http_fetch,
        estimated_cost,
        actual_cost
      )
  """
  @spec record_execution(String.t(), atom(), Estimate.t(), Estimate.t(), keyword()) :: :ok
  @doc """
  Executes record execution.

    iex> PVM.CostModel.History.record_execution("id_1", arg_1, arg_1, arg_1, arg_1)
    result

    iex> PVM.CostModel.History.record_execution("id_2", arg_2, arg_2, arg_2, arg_2)
    result

    iex> PVM.CostModel.History.record_execution("id_3", arg_3, arg_3, arg_3, arg_3)
    result
  """
  def record_execution(execution_id, instruction_op, estimated, actual, opts \\ []) do
    GenServer.cast(__MODULE__, {:record, execution_id, instruction_op, estimated, actual, opts})
  end

  @doc """
  Records multiple executions in batch.
  """
  @spec record_batch([{String.t(), atom(), Estimate.t(), Estimate.t()}]) :: :ok
  @doc """
  Executes record batch.

    iex> PVM.CostModel.History.record_batch(arg_1)
    result

    iex> PVM.CostModel.History.record_batch(arg_2)
    result

    iex> PVM.CostModel.History.record_batch(arg_3)
    result
  """
  def record_batch(records) do
    GenServer.cast(__MODULE__, {:record_batch, records})
  end

  @doc """
  Gets the average actual cost for an instruction type.

  ## Examples

      avg = PVM.CostModel.History.get_average_cost(:http_fetch)
      # => %{time_ms: 523.4, financial_usd: 0.00012, ...}
  """
  @spec get_average_cost(atom()) :: map() | nil
  @doc """
  Gets average cost given instruction op.

    iex> PVM.CostModel.History.get_average_cost(arg_1)
    {:ok, result}

    iex> PVM.CostModel.History.get_average_cost(arg_2)
    {:ok, result}

    iex> PVM.CostModel.History.get_average_cost(arg_3)
    {:ok, result}
  """
  def get_average_cost(instruction_op) do
    GenServer.call(__MODULE__, {:get_average, instruction_op}, 30_000)
  end

  @doc """
  Gets calibration factor for an instruction type.

  Calibration factor is the ratio of actual/estimated costs.
  - Factor > 1.0 means estimates are too low
  - Factor < 1.0 means estimates are too high

  ## Examples

      factor = PVM.CostModel.History.get_calibration_factor(:http_fetch)
      # => 1.15  # Actual costs are 15% higher than estimated
  """
  @spec get_calibration_factor(atom()) :: float()
  @doc """
  Gets calibration factor given instruction op.

    iex> PVM.CostModel.History.get_calibration_factor(arg_1)
    {:ok, result}

    iex> PVM.CostModel.History.get_calibration_factor(arg_2)
    {:ok, result}

    iex> PVM.CostModel.History.get_calibration_factor(arg_3)
    {:ok, result}
  """
  def get_calibration_factor(instruction_op) do
    GenServer.call(__MODULE__, {:get_calibration_factor, instruction_op}, 30_000)
  end

  @doc """
  Gets all calibration factors for bulk adjustment.
  """
  @spec get_all_calibration_factors() :: %{atom() => float()}
  def get_all_calibration_factors do
    GenServer.call(__MODULE__, :get_all_calibration_factors, 30_000)
  end

  @doc """
  Gets prediction accuracy statistics.

  ## Examples

      stats = PVM.CostModel.History.get_accuracy_stats()
      # => %{
      #   overall_accuracy: 0.87,
      #   by_category: %{core: 0.92, io_crawling: 0.78, ...},
      #   by_op: %{http_fetch: 0.75, transform: 0.95, ...}
      # }
  """
  @spec get_accuracy_stats() :: map()
  def get_accuracy_stats do
    GenServer.call(__MODULE__, :get_accuracy_stats, 30_000)
  end

  @doc """
  Gets recent execution history for an instruction type.

  ## Options

  - `:limit` - Max records to return (default: 100)
  - `:since` - Only records after this DateTime
  """
  @spec get_history(atom(), keyword()) :: [execution_record()]
  @doc """
  Gets history given instruction op.

    iex> PVM.CostModel.History.get_history(arg_1, arg_1)
    {:ok, result}

    iex> PVM.CostModel.History.get_history(arg_2, arg_2)
    {:ok, result}

    iex> PVM.CostModel.History.get_history(arg_3, arg_3)
    {:ok, result}
  """
  def get_history(instruction_op, opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, instruction_op, opts}, 30_000)
  end

  @doc """
  Triggers recalibration of cost model based on history.
  """
  @spec calibrate() :: :ok
  def calibrate do
    GenServer.cast(__MODULE__, :calibrate)
  end

  @doc """
  Clears all history (for testing).
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 30_000)
  end

  @doc """
  Gets current stats summary.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PVM.CostModel.History.init([])
    result

    iex> PVM.CostModel.History.init([])
    result

    iex> PVM.CostModel.History.init([])
    result
  """
  def init(_opts) do
    # Create ETS tables
    :ets.new(@table_name, [:named_table, :bag, :public, read_concurrency: true])
    :ets.new(@stats_table, [:named_table, :set, :public, read_concurrency: true])

    # Schedule periodic calibration
    schedule_calibration()

    state = %{
      record_count: 0,
      last_calibration: nil
    }

    Logger.info("[PVM.CostModel.History] Started with ETS tables")

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record, execution_id, instruction_op, estimated, actual, opts}, state) do
    record = build_record(execution_id, instruction_op, estimated, actual, opts)

    # Insert into ETS
    :ets.insert(@table_name, {instruction_op, record})

    # Update running stats
    update_running_stats(instruction_op, estimated, actual)

    # Cleanup if too many records
    new_state = maybe_cleanup(state)

    {:noreply, %{new_state | record_count: new_state.record_count + 1}}
  end

  @impl GenServer
  def handle_cast({:record_batch, records}, state) do
    Enum.each(records, fn {exec_id, op, estimated, actual} ->
      record = build_record(exec_id, op, estimated, actual, [])
      :ets.insert(@table_name, {op, record})
      update_running_stats(op, estimated, actual)
    end)

    new_count = state.record_count + length(records)
    new_state = maybe_cleanup(%{state | record_count: new_count})

    {:noreply, new_state}
  end

  @impl GenServer
  @spec handle_cast(tuple(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast from 6-element tuple and given state.

    iex> PVM.CostModel.History.handle_cast({1, 1, 1, 1, 1, 1}, %{})
    result

    iex> PVM.CostModel.History.handle_cast({2, 2, 2, 2, 2, 2}, %{})
    result

    iex> PVM.CostModel.History.handle_cast({3, 3, 3, 3, 3, 3}, %{})
    result
  """
  def handle_cast(:calibrate, state) do
    perform_calibration()

    {:noreply, %{state | last_calibration: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl GenServer
  def handle_call({:get_average, instruction_op}, _from, state) do
    result = case :ets.lookup(@stats_table, instruction_op) do
      [{^instruction_op, stats}] ->
        %{
          time_ms: stats.avg_time_ms,
          financial_usd: stats.avg_financial_usd,
          sample_count: stats.sample_count
        }

      [] ->
        nil
    end

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:get_calibration_factor, instruction_op}, _from, state) do
    factor = case :ets.lookup(@stats_table, instruction_op) do
      [{^instruction_op, stats}] -> stats.calibration_factor
      [] -> 1.0
    end

    {:reply, factor, state}
  end

  @impl GenServer
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.CostModel.History.handle_call(arg_1, arg_1, %{})
    result

    iex> PVM.CostModel.History.handle_call(arg_2, arg_2, %{})
    result

    iex> PVM.CostModel.History.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_all_calibration_factors, _from, state) do
    factors =
      :ets.tab2list(@stats_table)
      |> Enum.map(fn {op, stats} -> {op, stats.calibration_factor} end)
      |> Enum.into(%{})

    {:reply, factors, state}
  end

  @impl GenServer
  def handle_call(:get_accuracy_stats, _from, state) do
    all_stats = :ets.tab2list(@stats_table)

    by_op =
      all_stats
      |> Enum.map(fn {op, stats} -> {op, stats.accuracy_avg} end)
      |> Enum.into(%{})

    overall = if all_stats != [] do
      Enum.sum(Enum.map(all_stats, fn {_, s} -> s.accuracy_avg end)) / length(all_stats)
    else
      1.0
    end

    result = %{
      overall_accuracy: Float.round(overall, 3),
      by_op: by_op,
      total_samples: Enum.sum(Enum.map(all_stats, fn {_, s} -> s.sample_count end))
    }

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:get_history, instruction_op, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)

    records =
      :ets.lookup(@table_name, instruction_op)
      |> Enum.map(fn {_, record} -> record end)
      |> Enum.sort_by(& &1.recorded_at, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, records, state}
  end

  @impl GenServer
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@table_name)
    :ets.delete_all_objects(@stats_table)

    {:reply, :ok, %{state | record_count: 0}}
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    stats = %{
      record_count: state.record_count,
      last_calibration: state.last_calibration,
      unique_ops: :ets.info(@stats_table, :size),
      table_size_bytes: :ets.info(@table_name, :memory) * :erlang.system_info(:wordsize)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.CostModel.History.handle_info(:value, %{})
    result

    iex> PVM.CostModel.History.handle_info(:value, %{})
    result

    iex> PVM.CostModel.History.handle_info(:value, %{})
    result
  """
  def handle_info(:periodic_calibration, state) do
    perform_calibration()
    schedule_calibration()

    {:noreply, %{state | last_calibration: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[PVM.CostModel.History] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_record(execution_id, instruction_op, estimated, actual, opts) do
    accuracy = calculate_accuracy(estimated, actual)

    %{
      execution_id: execution_id,
      program_id: Keyword.get(opts, :program_id),
      instruction_op: instruction_op,
      estimated: estimated,
      actual: actual,
      accuracy: accuracy,
      recorded_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp calculate_accuracy(%Estimate{time_ms: est_time}, %Estimate{time_ms: act_time})
       when act_time > 0 do
    error_ratio = abs(est_time - act_time) / act_time
    max(0.0, 1.0 - error_ratio)
  end

  defp calculate_accuracy(_, _), do: 1.0

  defp update_running_stats(instruction_op, estimated, actual) do
    case :ets.lookup(@stats_table, instruction_op) do
      [{^instruction_op, existing}] ->
        # Update running averages
        n = existing.sample_count + 1
        new_avg_time = running_avg(existing.avg_time_ms, actual.time_ms, n)
        new_avg_cost = running_avg(existing.avg_financial_usd, actual.financial_usd, n)
        accuracy = calculate_accuracy(estimated, actual)
        new_accuracy = running_avg(existing.accuracy_avg, accuracy, n)

        # Calibration factor: actual / estimated
        cal_factor = if estimated.time_ms > 0 do
          actual.time_ms / estimated.time_ms
        else
          1.0
        end
        new_cal = running_avg(existing.calibration_factor, cal_factor, n)

        updated = %{
          existing
          | sample_count: n,
            avg_time_ms: new_avg_time,
            avg_financial_usd: new_avg_cost,
            accuracy_avg: new_accuracy,
            calibration_factor: new_cal,
            last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@stats_table, {instruction_op, updated})

      [] ->
        # First record for this op
        accuracy = calculate_accuracy(estimated, actual)
        cal_factor = if estimated.time_ms > 0, do: actual.time_ms / estimated.time_ms, else: 1.0

        new_stats = %{
          op: instruction_op,
          sample_count: 1,
          avg_time_ms: actual.time_ms * 1.0,
          avg_financial_usd: actual.financial_usd,
          accuracy_avg: accuracy,
          calibration_factor: cal_factor,
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@stats_table, {instruction_op, new_stats})
    end
  end

  defp running_avg(current_avg, new_value, n) do
    current_avg + (new_value - current_avg) / n
  end

  defp maybe_cleanup(%{record_count: count} = state) when count > @max_history_size do
    # Remove oldest 20% of records
    to_remove = div(@max_history_size, 5)

    :ets.tab2list(@table_name)
    |> Enum.sort_by(fn {_, record} -> record.recorded_at end)
    |> Enum.take(to_remove)
    |> Enum.each(fn {op, record} ->
      :ets.delete_object(@table_name, {op, record})
    end)

    Logger.debug("[PVM.CostModel.History] Cleaned up #{to_remove} old records")

    %{state | record_count: count - to_remove}
  end

  defp maybe_cleanup(state), do: state

  defp perform_calibration do
    all_stats = :ets.tab2list(@stats_table)

    calibration_report =
      all_stats
      |> Enum.filter(fn {_, stats} -> stats.sample_count >= @calibration_min_samples end)
      |> Enum.map(fn {op, stats} ->
        {op, %{
          factor: Float.round(stats.calibration_factor, 3),
          accuracy: Float.round(stats.accuracy_avg, 3),
          samples: stats.sample_count
        }}
      end)
      |> Enum.into(%{})

    if map_size(calibration_report) > 0 do
      Logger.info("[PVM.CostModel.History] Calibration complete: #{inspect(calibration_report)}")
    end

    :ok
  end

  defp schedule_calibration do
    # Calibrate every 5 minutes
    Process.send_after(self(), :periodic_calibration, 5 * 60 * 1000)
  end
end
