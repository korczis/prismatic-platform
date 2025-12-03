defmodule PrismaticStorage.Telemetry.HealthCollector do
  @moduledoc """
  GenServer that monitors storage adapter health status and circuit breaker states.

  Periodically collects health metrics from all registered adapters and
  integrates with circuit breaker monitoring for reliability tracking.
  """

  use GenServer
  require Logger

  alias PrismaticStorage.CircuitBreaker

  defstruct interval: 10_000,
            paused: false,
            adapter_health: %{},
            collection_count: 0

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec get_health(GenServer.server()) :: map()
  def get_health(server \\ __MODULE__) do
    GenServer.call(server, :get_health, 30_000)
  end

  @doc """
  Get active health alerts for adapters with degraded or unhealthy status.

  Returns a list of alerts with severity, component, and details.
  """
  @spec get_active_alerts(GenServer.server()) :: [map()]
  def get_active_alerts(server \\ __MODULE__) do
    GenServer.call(server, :get_active_alerts, 30_000)
  end

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :interval, 10_000)
    Logger.info("Starting HealthCollector (interval: #{interval}ms)")

    state = %__MODULE__{interval: interval}
    Process.send_after(self(), :check_health, interval)
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_health, _from, state) do
    {:reply, state.adapter_health, state}
  end

  @impl true
  def handle_call(:get_active_alerts, _from, state) do
    alerts = generate_alerts_from_health(state.adapter_health)
    {:reply, alerts, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:check_health, %{paused: true} = state) do
    Process.send_after(self(), :check_health, state.interval)
    {:noreply, state}
  end

  @impl true
  def handle_info(:check_health, state) do
    adapter_health = check_all_adapters()
    emit_health_metrics(adapter_health)

    Process.send_after(self(), :check_health, state.interval)

    {:noreply,
     %{state | adapter_health: adapter_health, collection_count: state.collection_count + 1}}
  end

  @impl true
  def handle_info(:pause_collection, state) do
    {:noreply, %{state | paused: true}}
  end

  @impl true
  def handle_info(:resume_collection, state) do
    Process.send_after(self(), :check_health, state.interval)
    {:noreply, %{state | paused: false}}
  end

  defp check_all_adapters do
    adapters = [:meilisearch, :kuzudb, :external_api]

    Enum.reduce(adapters, %{}, fn adapter_name, acc ->
      health = check_adapter(adapter_name)
      Map.put(acc, adapter_name, health)
    end)
  end

  defp check_adapter(adapter_name) do
    status = CircuitBreaker.status(adapter_name)

    %{
      adapter_name: adapter_name,
      status: if(status == :ok, do: :healthy, else: :unhealthy),
      last_check: System.system_time(:microsecond),
      consecutive_failures: 0
    }
  end

  defp emit_health_metrics(adapter_health) do
    healthy = Enum.count(adapter_health, fn {_, h} -> h.status == :healthy end)

    :telemetry.execute(
      [:prismatic_storage, :health, :check],
      %{adapters_total: map_size(adapter_health), adapters_healthy: healthy},
      %{collector: __MODULE__, timestamp: System.system_time()}
    )
  end

  defp generate_alerts_from_health(adapter_health) do
    adapter_health
    |> Enum.filter(fn {_adapter, health} -> health.status != :healthy end)
    |> Enum.map(fn {adapter_name, health} ->
      %{
        id: "health_#{adapter_name}_#{System.system_time(:microsecond)}",
        severity: determine_alert_severity(health.status),
        component: adapter_name,
        status: health.status,
        message: generate_alert_message(adapter_name, health),
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        consecutive_failures: health.consecutive_failures,
        last_check: health.last_check,
        metadata: %{
          adapter: adapter_name,
          check_timestamp: health.last_check
        }
      }
    end)
  end

  defp determine_alert_severity(:unhealthy), do: :critical
  defp determine_alert_severity(:degraded), do: :warning
  defp determine_alert_severity(_), do: :info

  defp generate_alert_message(adapter_name, health) do
    case health.status do
      :unhealthy ->
        "Adapter #{adapter_name} is unhealthy (#{health.consecutive_failures} consecutive failures)"

      :degraded ->
        "Adapter #{adapter_name} is experiencing degraded performance"

      other ->
        "Adapter #{adapter_name} status: #{other}"
    end
  end
end
