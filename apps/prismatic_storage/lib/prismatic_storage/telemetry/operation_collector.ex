defmodule PrismaticStorage.Telemetry.OperationCollector do
  use GenServer
  require Logger

  defstruct interval: 5_000,
            paused: false,
            operation_counts: %{},
            collection_count: 0

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec get_metrics(GenServer.server()) :: map()
  def get_metrics(server \\ __MODULE__) do
    GenServer.call(server, :get_metrics)
  end

  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :interval, 5_000)
    Logger.info("Starting OperationCollector (interval: #{interval}ms)")

    :telemetry.attach_many(
      "operation-collector",
      [
        [:prismatic_storage, :operation, :start],
        [:prismatic_storage, :operation, :stop],
        [:prismatic_storage, :operation, :exception]
      ],
      &__MODULE__.handle_telemetry_event/4,
      %{}
    )

    state = %__MODULE__{interval: interval}
    Process.send_after(self(), :aggregate_metrics, interval)
    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      operation_counts: state.operation_counts,
      collection_count: state.collection_count
    }

    {:reply, metrics, state}
  end

  @impl true
  def handle_info(:aggregate_metrics, %{paused: true} = state) do
    Process.send_after(self(), :aggregate_metrics, state.interval)
    {:noreply, state}
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    emit_operation_metrics(state)

    Process.send_after(self(), :aggregate_metrics, state.interval)
    {:noreply, %{state | collection_count: state.collection_count + 1}}
  end

  @impl true
  def handle_info(:pause_collection, state) do
    {:noreply, %{state | paused: true}}
  end

  @impl true
  def handle_info(:resume_collection, state) do
    Process.send_after(self(), :aggregate_metrics, state.interval)
    {:noreply, %{state | paused: false}}
  end

  def handle_telemetry_event(
        [:prismatic_storage, :operation, event],
        _measurements,
        metadata,
        _config
      ) do
    if event == :exception do
      Logger.warning("Operation exception: #{inspect(metadata)}")
    end
  end

  defp emit_operation_metrics(state) do
    total_ops =
      state.operation_counts
      |> Map.values()
      |> Enum.sum()

    :telemetry.execute(
      [:prismatic_storage, :operations, :summary],
      %{total_operations: total_ops, collection_count: state.collection_count},
      %{collector: __MODULE__, timestamp: System.system_time()}
    )
  end
end
