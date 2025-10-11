defmodule PrismaticStorage.Telemetry.AdapterMonitor do
  use GenServer
  require Logger

  defstruct interval: 30_000,
            paused: false,
            alert_history: [],
            collection_count: 0

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec get_alerts(GenServer.server()) :: list()
  def get_alerts(server \\ __MODULE__) do
    GenServer.call(server, :get_alerts)
  end

  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :interval, 30_000)

    # Validate interval is positive
    if interval <= 0 do
      {:stop, {:invalid_config, "interval must be positive, got: #{interval}"}}
    else
      Logger.info("Starting AdapterMonitor (interval: #{interval}ms)")

      state = %__MODULE__{interval: interval}
      Process.send_after(self(), :check_adapters, interval)
      {:ok, state}
    end
  end

  @impl true
  def handle_call(:get_alerts, _from, state) do
    {:reply, state.alert_history, state}
  end

  @impl true
  def handle_info(:check_adapters, %{paused: true} = state) do
    Process.send_after(self(), :check_adapters, state.interval)
    {:noreply, state}
  end

  @impl true
  def handle_info(:check_adapters, state) do
    # Check for issues (simplified for now)
    alerts = []

    Process.send_after(self(), :check_adapters, state.interval)

    {:noreply,
     %{
       state
       | alert_history: alerts ++ state.alert_history,
         collection_count: state.collection_count + 1
     }}
  end

  @impl true
  def handle_info(:pause_collection, state) do
    {:noreply, %{state | paused: true}}
  end

  @impl true
  def handle_info(:resume_collection, state) do
    Process.send_after(self(), :check_adapters, state.interval)
    {:noreply, %{state | paused: false}}
  end
end
