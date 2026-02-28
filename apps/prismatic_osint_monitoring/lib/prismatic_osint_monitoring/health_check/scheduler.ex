defmodule PrismaticOsintMonitoring.HealthCheck.Scheduler do
  @moduledoc """
  Scheduler for periodic health checks of OSINT adapters.

  Runs health checks at configurable intervals and updates status in aggregator.
  """

  use GenServer

  require Logger

  @default_interval :timer.seconds(30)

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec trigger_check(String.t()) :: :ok
  def trigger_check(adapter_id) do
    GenServer.cast(__MODULE__, {:trigger_check, adapter_id})
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.debug("Starting HealthCheck Scheduler")

    interval =
      Application.get_env(:prismatic_osint_monitoring, :health_check_interval, @default_interval)

    # Schedule first check
    Process.send_after(self(), :run_checks, interval)

    {:ok, %{interval: interval, running: false}}
  end

  @impl true
  def handle_info(:run_checks, state) do
    Logger.debug("Running scheduled health checks")

    # Run checks asynchronously
    Task.start(fn -> run_all_health_checks() end)

    # Schedule next check
    Process.send_after(self(), :run_checks, state.interval)

    {:noreply, state}
  end

  @impl true
  def handle_cast({:trigger_check, adapter_id}, state) do
    Logger.debug("Triggering manual health check", adapter_id: adapter_id)

    Task.start(fn -> run_health_check(adapter_id) end)

    {:noreply, state}
  end

  ## Private Functions

  defp run_all_health_checks do
    start_time = System.monotonic_time()

    adapters = discover_osint_adapters()

    Logger.info("Running health checks for #{length(adapters)} adapters")

    results =
      adapters
      |> Task.async_stream(&run_health_check/1,
        max_concurrency: 10,
        timeout: :timer.seconds(5),
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    duration_ms =
      System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

    Logger.info("Completed health checks in #{duration_ms}ms",
      total: length(adapters),
      successful: count_successful(results),
      failed: count_failed(results)
    )

    :ok
  end

  defp run_health_check(adapter_id) do
    start_time = System.monotonic_time()

    :telemetry.execute(
      [:prismatic, :osint, :adapter, :health_check, :start],
      %{system_time: System.system_time()},
      %{adapter: adapter_id}
    )

    result =
      try do
        check_adapter_health(adapter_id)
      rescue
        error ->
          Logger.error("Health check exception",
            adapter: adapter_id,
            error: inspect(error)
          )

          {:error, :exception}
      end

    duration = System.monotonic_time() - start_time
    status = health_status_from_result(result)

    :telemetry.execute(
      [:prismatic, :osint, :adapter, :health_check, :stop],
      %{duration: duration},
      %{adapter: adapter_id, status: status}
    )

    PrismaticOsintMonitoring.HealthCheck.Aggregator.update_adapter_status(adapter_id, status)

    {adapter_id, status}
  end

  defp check_adapter_health(adapter_id) do
    # Attempt to load adapter module
    case resolve_adapter_module(adapter_id) do
      {:ok, module} ->
        # Check if module implements health_check/0
        if function_exported?(module, :health_check, 0) do
          apply(module, :health_check, [])
        else
          # No health check function - assume healthy if module exists
          :ok
        end

      {:error, _} ->
        {:error, :module_not_found}
    end
  end

  defp resolve_adapter_module(adapter_id) do
    # Map adapter IDs to module names
    module_mappings = %{
      "czech_ares" => PrismaticOsintCzechLegal.Adapters.Ares,
      "czech_justice" => PrismaticOsintCzechLegal.Adapters.Justice,
      "linkedin" => PrismaticOsintSocialMedia.Adapters.LinkedIn,
      "twitter" => PrismaticOsintSocialMedia.Adapters.Twitter
      # Add more mappings as needed
    }

    case Map.fetch(module_mappings, adapter_id) do
      {:ok, module} ->
        if Code.ensure_loaded?(module) do
          {:ok, module}
        else
          {:error, :module_not_loaded}
        end

      :error ->
        {:error, :unknown_adapter}
    end
  end

  defp discover_osint_adapters do
    # Discover all OSINT adapter modules
    [
      "czech_ares",
      "czech_justice",
      "linkedin",
      "twitter"
      # More adapters will be discovered dynamically
    ]
  end

  defp health_status_from_result(:ok), do: :healthy
  defp health_status_from_result({:ok, _}), do: :healthy
  defp health_status_from_result({:error, :degraded}), do: :degraded
  defp health_status_from_result({:error, _}), do: :unhealthy
  defp health_status_from_result(_), do: :unknown

  defp count_successful(results) do
    Enum.count(results, fn
      {:ok, {_id, :healthy}} -> true
      {:ok, {_id, :degraded}} -> true
      _ -> false
    end)
  end

  defp count_failed(results) do
    Enum.count(results, fn
      {:ok, {_id, :unhealthy}} -> true
      {:exit, _} -> true
      _ -> false
    end)
  end
end
