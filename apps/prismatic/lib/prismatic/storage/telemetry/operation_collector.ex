defmodule Prismatic.Storage.Telemetry.OperationCollector do
  @moduledoc """
  GenServer that collects and aggregates storage operation metrics.

  Registered as `:prismatic_telemetry_collector` for easy access from anywhere in the system.

  ## Metrics Tracked

  - Operation counts by type and adapter
  - Latency percentiles (p50, p95, p99)
  - Success/failure counts
  - Error types and frequencies

  ## Storage

  Uses ETS tables for fast metric storage and retrieval:
  - `:operation_metrics` - Main metrics table

  ## Public API

  - `record_operation/3` - Record an operation with latency and status
  - `get_metrics/0` - Retrieve current aggregated metrics

  ## Examples

      # Record a successful operation
      OperationCollector.record_operation(:read, 15.5, :success)

      # Record a failed operation
      OperationCollector.record_operation(:write, 250.0, {:error, :timeout})

      # Get current metrics
      metrics = OperationCollector.get_metrics()
      # => %{
      #   total_operations: 1000,
      #   success_count: 950,
      #   failure_count: 50,
      #   avg_latency_ms: 45.2,
      #   ...
      # }
  """

  use GenServer
  require Logger

  @table_name :operation_metrics

  # State structure
  defstruct [
    :ets_table,
    total_operations: 0,
    success_count: 0,
    failure_count: 0,
    latency_samples: [],
    max_samples: 1000,
    operations_by_type: %{},
    errors_by_type: %{},
    start_time: nil
  ]

  ## Client API

  @doc """
  Starts the OperationCollector GenServer.

  Automatically registers as `:prismatic_telemetry_collector`.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    # Override the name to ensure it's registered as expected
    opts = Keyword.put(opts, :name, :prismatic_telemetry_collector)
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name))
  end

  @doc """
  Records an operation with its latency and result status.

  ## Parameters

  - `operation_type` - The type of operation (`:read`, `:write`, `:delete`, etc.)
  - `latency_ms` - The operation latency in milliseconds
  - `status` - Either `:success` or `{:error, reason}`

  ## Examples

      # Record successful read
      OperationCollector.record_operation(:read, 10.5, :success)

      # Record failed write
      OperationCollector.record_operation(:write, 100.0, {:error, :timeout})
  """
  @spec record_operation(atom(), float(), :success | {:error, term()}) :: :ok
  def record_operation(operation_type, latency_ms, status) do
    GenServer.cast(
      :prismatic_telemetry_collector,
      {:record_operation, operation_type, latency_ms, status}
    )
  end

  @doc """
  Retrieves current aggregated metrics.

  ## Returns

  A map containing:
  - `total_operations` - Total number of operations recorded
  - `success_count` - Number of successful operations
  - `failure_count` - Number of failed operations
  - `success_rate` - Percentage of successful operations (0.0 - 100.0)
  - `avg_latency_ms` - Average latency across all operations
  - `p50_latency_ms` - 50th percentile latency
  - `p95_latency_ms` - 95th percentile latency
  - `p99_latency_ms` - 99th percentile latency
  - `operations_by_type` - Breakdown of operations by type
  - `errors_by_type` - Breakdown of errors by type
  - `uptime_seconds` - Time since collector started

  ## Examples

      metrics = OperationCollector.get_metrics()
      IO.inspect(metrics.avg_latency_ms)
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(:prismatic_telemetry_collector, :get_metrics)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("Starting OperationCollector (registered as :prismatic_telemetry_collector)")

    # Create ETS table for metrics storage
    ets_table = :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])

    state = %__MODULE__{
      ets_table: ets_table,
      start_time: System.monotonic_time(:second)
    }

    {:ok, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:record_operation, operation_type, latency_ms, status}, state) do
    # Update operation counts
    new_total = state.total_operations + 1

    {new_success, new_failure, new_errors_by_type} =
      case status do
        :success ->
          {state.success_count + 1, state.failure_count, state.errors_by_type}

        {:error, reason} ->
          error_type = extract_error_type(reason)
          new_errors = Map.update(state.errors_by_type, error_type, 1, &(&1 + 1))
          {state.success_count, state.failure_count + 1, new_errors}
      end

    # Add latency sample
    new_samples =
      [latency_ms | state.latency_samples]
      |> Enum.take(state.max_samples)

    # Update operations by type
    new_operations_by_type =
      Map.update(state.operations_by_type, operation_type, 1, &(&1 + 1))

    # Store in ETS for fast concurrent reads
    :ets.insert(
      @table_name,
      {:last_operation,
       %{
         type: operation_type,
         latency_ms: latency_ms,
         status: status,
         timestamp: System.system_time(:millisecond)
       }}
    )

    new_state = %{
      state
      | total_operations: new_total,
        success_count: new_success,
        failure_count: new_failure,
        latency_samples: new_samples,
        operations_by_type: new_operations_by_type,
        errors_by_type: new_errors_by_type
    }

    {:noreply, new_state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_metrics, _from, state) do
    # Calculate latency percentiles
    latency_stats = calculate_latency_stats(state.latency_samples)

    # Calculate success rate
    success_rate =
      if state.total_operations > 0 do
        Float.round(state.success_count / state.total_operations * 100, 2)
      else
        0.0
      end

    # Calculate uptime
    uptime_seconds = System.monotonic_time(:second) - state.start_time

    metrics = %{
      total_operations: state.total_operations,
      success_count: state.success_count,
      failure_count: state.failure_count,
      success_rate: success_rate,
      avg_latency_ms: latency_stats.avg,
      p50_latency_ms: latency_stats.p50,
      p95_latency_ms: latency_stats.p95,
      p99_latency_ms: latency_stats.p99,
      operations_by_type: state.operations_by_type,
      errors_by_type: state.errors_by_type,
      uptime_seconds: uptime_seconds
    }

    {:reply, metrics, state}
  end

  ## Private Functions

  defp extract_error_type(reason) when is_atom(reason), do: reason
  defp extract_error_type({reason, _details}) when is_atom(reason), do: reason
  defp extract_error_type(%{__struct__: module}) when is_atom(module), do: module
  defp extract_error_type(_), do: :unknown

  defp calculate_latency_stats([]) do
    %{avg: 0.0, p50: 0.0, p95: 0.0, p99: 0.0}
  end

  defp calculate_latency_stats(samples) when is_list(samples) do
    sorted_samples = Enum.sort(samples)
    count = length(sorted_samples)

    avg = (Enum.sum(sorted_samples) / count) |> Float.round(2)
    p50 = percentile(sorted_samples, 0.50)
    p95 = percentile(sorted_samples, 0.95)
    p99 = percentile(sorted_samples, 0.99)

    %{avg: avg, p50: p50, p95: p95, p99: p99}
  end

  defp percentile(sorted_list, p) when p >= 0 and p <= 1 do
    count = length(sorted_list)

    if count == 0 do
      0.0
    else
      index = ((count - 1) * p) |> Float.floor() |> trunc()
      value = Enum.at(sorted_list, index, 0.0)
      Float.round(value * 1.0, 2)
    end
  end
end
