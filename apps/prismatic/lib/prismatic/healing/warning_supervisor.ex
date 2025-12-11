defmodule Prismatic.Healing.WarningSupervisor do
  @moduledoc """
  Supervisor for the warning aggregation and self-healing system.

  Manages:
  - WarningAggregator GenServer
  - Logger backend registration
  - Health integration
  """

  use Supervisor
  require Logger

  alias Prismatic.Healing.{
    WarningAggregator,
    WarningLoggerBackend,
    HealthIntegration,
    WarningStore,
    TelemetryErrorHandler
  }

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(opts) do
    # Configuration
    self_healing_enabled = Keyword.get(opts, :self_healing_enabled, true)
    logger_backend_enabled = Keyword.get(opts, :logger_backend_enabled, true)
    health_integration_enabled = Keyword.get(opts, :health_integration_enabled, true)
    telemetry_error_enabled = Keyword.get(opts, :telemetry_error_enabled, true)

    children = [
      # Start the warning store first (required by aggregator)
      {WarningStore, []},
      # Start the warning aggregator second (depends on WarningStore)
      {WarningAggregator, [self_healing_enabled: self_healing_enabled]}
    ]

    # Add health integration if enabled
    children =
      if health_integration_enabled do
        children ++ [{HealthIntegration, []}]
      else
        children
      end

    # Register logger backend after supervisor starts
    if logger_backend_enabled do
      Task.start(fn ->
        # Wait a bit for the supervisor to be fully started
        receive do
        after
          1000 -> :ok
        end

        register_logger_backend()
      end)
    end

    # Attach telemetry error handlers after supervisor starts
    if telemetry_error_enabled do
      Task.start(fn ->
        # Wait a bit for the supervisor to be fully started
        receive do
        after
          1500 -> :ok
        end

        attach_telemetry_handlers()
      end)
    end

    Logger.info(
      "[WarningSupervisor] Starting with self-healing: #{self_healing_enabled}, logger backend: #{logger_backend_enabled}, telemetry errors: #{telemetry_error_enabled}"
    )

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Register the warning logger backend with the Logger.
  """
  def register_logger_backend do
    case Logger.add_backend(WarningLoggerBackend) do
      {:ok, _} ->
        Logger.info("[WarningSupervisor] Warning logger backend registered successfully")
        configure_logger_backend()

      {:error, {:already_present, WarningLoggerBackend}} ->
        Logger.info("[WarningSupervisor] Warning logger backend already registered")
        configure_logger_backend()

      {:error, reason} ->
        Logger.error(
          "[WarningSupervisor] Failed to register warning logger backend: #{inspect(reason)}"
        )
    end
  end

  @doc """
  Unregister the warning logger backend.
  """
  def unregister_logger_backend do
    case Logger.remove_backend(WarningLoggerBackend) do
      :ok ->
        Logger.info("[WarningSupervisor] Warning logger backend unregistered")

      {:error, :not_found} ->
        Logger.info("[WarningSupervisor] Warning logger backend was not registered")

      {:error, reason} ->
        Logger.error(
          "[WarningSupervisor] Failed to unregister warning logger backend: #{inspect(reason)}"
        )
    end
  end

  @doc """
  Attach telemetry error handlers for runtime error capture.
  """
  def attach_telemetry_handlers do
    case TelemetryErrorHandler.attach_all() do
      :ok ->
        Logger.info("[WarningSupervisor] Telemetry error handlers attached successfully")

      error ->
        Logger.error(
          "[WarningSupervisor] Failed to attach telemetry error handlers: #{inspect(error)}"
        )
    end
  end

  @doc """
  Detach telemetry error handlers.
  """
  def detach_telemetry_handlers do
    TelemetryErrorHandler.detach_all()
    Logger.info("[WarningSupervisor] Telemetry error handlers detached")
  end

  @doc """
  Get the status of the warning system.
  """
  def status do
    store_status =
      case Process.whereis(WarningStore) do
        pid when is_pid(pid) -> :running
        nil -> :not_running
      end

    aggregator_status =
      case Process.whereis(WarningAggregator) do
        pid when is_pid(pid) -> :running
        nil -> :not_running
      end

    health_integration_status =
      case Process.whereis(HealthIntegration) do
        pid when is_pid(pid) -> :running
        nil -> :not_running
      end

    backend_status =
      case Logger.level() do
        level when level != nil ->
          # Note: Logger.backends/0 may not be available in all environments
          try do
            backends = apply(Logger, :backends, [])

            if WarningLoggerBackend in backends do
              :registered
            else
              :not_registered
            end
          rescue
            _ -> :unknown
          end

        _ ->
          :unknown
      end

    stats =
      if aggregator_status == :running do
        WarningAggregator.get_stats()
      else
        %{}
      end

    store_stats =
      if store_status == :running do
        case WarningStore.get_stats() do
          {:ok, stats} -> stats
          {:error, _} -> %{}
        end
      else
        %{}
      end

    health_trends =
      if health_integration_status == :running do
        try do
          HealthIntegration.get_health_trends()
        rescue
          _ -> %{error: "Could not get health trends"}
        end
      else
        %{}
      end

    %{
      supervisor: :running,
      store: store_status,
      aggregator: aggregator_status,
      health_integration: health_integration_status,
      logger_backend: backend_status,
      stats: stats,
      store_stats: store_stats,
      health_trends: health_trends
    }
  end

  # Private functions

  defp configure_logger_backend do
    Logger.configure_backend(WarningLoggerBackend,
      level: :warning,
      metadata: [:application, :module, :function, :file, :line, :pid]
    )
  end
end
