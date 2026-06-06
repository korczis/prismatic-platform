defmodule Prismatic.NCLB.Application do
  @moduledoc """
  NCLB (No Claim Left Behind) Application supervisor.

  Manages the complete NCLB system lifecycle with proper supervision
  hierarchy and fault tolerance.

  ## Architecture

  ```
  NCLB.Application (Supervisor)
  ├── PlatformMetrics (GenServer)
  ├── ClaimRegistry (GenServer)
  ├── EvidenceCollector (GenServer)
  ├── DocUpdater (GenServer)
  └── ValidationPipeline (GenServer)
  ```

  ## Supervision Strategy

  - **one_for_one**: Individual component failures don't affect others
  - **Restart Strategy**: Permanent for all core components
  - **Shutdown**: 30 seconds for graceful shutdown
  - **Max Restarts**: 5 restarts in 60 seconds before giving up

  ## Environment Configuration

      config :prismatic, Prismatic.NCLB.Application,
        auto_start: true,
        platform_root: "/path/to/platform",
        collection_interval_ms: 60_000,
        update_interval_ms: 300_000,
        pipeline_interval_ms: 120_000

  """

  use Application

  alias Prismatic.NCLB.{
    ClaimRegistry,
    DocUpdater,
    EvidenceCollector,
    PlatformMetrics,
    ValidationPipeline
  }

  require Logger

  @supervision_opts [
    strategy: :one_for_one,
    max_restarts: 5,
    max_seconds: 60
  ]

  def start(_type, _args) do
    Logger.info("Starting NCLB (No Claim Left Behind) system")

    # Get configuration
    config = get_nclb_config()

    # Validate configuration
    case validate_config(config) do
      :ok ->
        # Build supervision tree
        children = build_supervision_tree(config)

        # Start supervisor
        case Supervisor.start_link(children, @supervision_opts) do
          {:ok, pid} ->
            Logger.info("NCLB system started successfully")
            post_startup_initialization(config)
            {:ok, pid}

          {:error, reason} ->
            Logger.error("Failed to start NCLB system: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("Invalid NCLB configuration: #{reason}")
        {:error, reason}
    end
  end

  def stop(_state) do
    Logger.info("Stopping NCLB system")
    :ok
  end

  # Configuration Management

  defp get_nclb_config do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Map.new()
    |> Map.put_new(:auto_start, true)
    |> Map.put_new(:platform_root, determine_platform_root())
    |> Map.put_new(:collection_interval_ms, 60_000)
    |> Map.put_new(:update_interval_ms, 300_000)
    |> Map.put_new(:pipeline_interval_ms, 120_000)
    |> Map.put_new(:max_concurrent_validations, 5)
    |> Map.put_new(:evidence_retention_days, 30)
  end

  defp validate_config(config) do
    validations = [
      {:platform_root, &validate_platform_root/1},
      {:collection_interval_ms, &validate_positive_integer/1},
      {:update_interval_ms, &validate_positive_integer/1},
      {:pipeline_interval_ms, &validate_positive_integer/1},
      {:max_concurrent_validations, &validate_positive_integer/1},
      {:evidence_retention_days, &validate_positive_integer/1}
    ]

    Enum.reduce_while(validations, :ok, fn {key, validator}, _acc ->
      value = Map.get(config, key)

      case validator.(value) do
        :ok ->
          {:cont, :ok}

        {:error, reason} ->
          {:halt, {:error, "#{key}: #{reason}"}}
      end
    end)
  end

  defp validate_platform_root(nil), do: {:error, "platform_root is required"}

  defp validate_platform_root(path) when is_binary(path) do
    if File.dir?(path) do
      :ok
    else
      {:error, "platform_root directory does not exist: #{path}"}
    end
  end

  defp validate_platform_root(_), do: {:error, "platform_root must be a string"}

  defp validate_positive_integer(value) when is_integer(value) and value > 0, do: :ok
  defp validate_positive_integer(value) when is_integer(value), do: {:error, "must be positive"}
  defp validate_positive_integer(_), do: {:error, "must be a positive integer"}

  # Supervision Tree Construction

  defp build_supervision_tree(config) do
    [
      # Core platform metrics collection
      {PlatformMetrics,
       [
         collection_interval_ms: config.collection_interval_ms,
         platform_root: config.platform_root
       ]},

      # Central claim registry
      {ClaimRegistry,
       [
         platform_root: config.platform_root
       ]},

      # Evidence collection system
      {EvidenceCollector,
       [
         collection_interval_ms: config.collection_interval_ms,
         platform_root: config.platform_root
       ]},

      # Document updater
      {DocUpdater,
       [
         update_interval_ms: config.update_interval_ms,
         platform_root: config.platform_root
       ]},

      # Validation pipeline orchestrator
      {ValidationPipeline,
       [
         pipeline_interval_ms: config.pipeline_interval_ms,
         max_concurrent_validations: config.max_concurrent_validations,
         platform_root: config.platform_root
       ]}
    ]
    |> add_optional_components(config)
  end

  defp add_optional_components(children, config) do
    # Add optional components based on configuration
    optional_children = []

    # Add telemetry reporter if configured
    optional_children =
      if config[:enable_telemetry] do
        [build_telemetry_reporter(config) | optional_children]
      else
        optional_children
      end

    # Add external integrations if configured
    optional_children =
      if config[:enable_external_integrations] do
        build_external_integrations(config) ++ optional_children
      else
        optional_children
      end

    children ++ optional_children
  end

  defp build_telemetry_reporter(config) do
    # Telemetry reporter for NCLB metrics
    {Task,
     fn ->
       :telemetry.attach_many(
         "nclb-telemetry",
         [
           [:nclb, :claim, :validated],
           [:nclb, :evidence, :collected],
           [:nclb, :document, :updated],
           [:nclb, :pipeline, :completed]
         ],
         &handle_nclb_telemetry/4,
         config
       )
     end}
  end

  defp build_external_integrations(config) do
    # External integrations (e.g., monitoring systems)
    integrations = []

    # Add Prometheus metrics if enabled
    integrations =
      if config[:prometheus_enabled] do
        [{Prismatic.NCLB.PrometheusReporter, config} | integrations]
      else
        integrations
      end

    # Add webhook notifications if enabled
    integrations =
      if config[:webhook_url] do
        [{Prismatic.NCLB.WebhookNotifier, config} | integrations]
      else
        integrations
      end

    integrations
  end

  # Post-Startup Initialization

  defp post_startup_initialization(config) do
    if config.auto_start do
      Logger.info("Running post-startup NCLB initialization")

      # Spawn initialization tasks
      Task.start(fn ->
        # Wait for system to stabilize
        Process.sleep(2000)

        # Initialize platform root configuration
        initialize_platform_configuration(config)

        # Perform initial claim discovery
        perform_initial_claim_discovery(config)

        # Set up monitoring and health checks
        setup_health_monitoring(config)

        Logger.info("NCLB post-startup initialization completed")
      end)
    end
  end

  defp initialize_platform_configuration(config) do
    # Set platform root in application environment
    Application.put_env(:prismatic, :platform_root, config.platform_root)

    # Create necessary directories
    create_nclb_directories(config.platform_root)

    Logger.debug("Platform configuration initialized")
  rescue
    e in [File.Error, ArgumentError] ->
      Logger.error("Failed to initialize platform configuration: #{inspect(e)}")
  end

  defp create_nclb_directories(platform_root) do
    directories = [
      ".claude/templates",
      ".claude/backups",
      ".nclb/evidence",
      ".nclb/reports"
    ]

    Enum.each(directories, fn dir ->
      full_path = Path.join(platform_root, dir)
      File.mkdir_p!(full_path)
    end)

    Logger.debug("Created NCLB directories")
  end

  defp perform_initial_claim_discovery(config) do
    # Give the system a moment to start up
    Process.sleep(1000)

    # Discover claims from documentation
    ClaimRegistry.discover_claims_from_docs()

    Logger.info("Initial claim discovery completed")
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.error("Initial claim discovery failed: #{inspect(e)}")
  end

  defp setup_health_monitoring(config) do
    # Set up periodic health checks
    if config[:enable_health_monitoring] do
      :timer.apply_interval(
        # 5 minutes
        300_000,
        __MODULE__,
        :perform_health_check,
        []
      )

      Logger.debug("Health monitoring enabled")
    end
  end

  # Health Monitoring

  def perform_health_check do
    health_status = %{
      platform_metrics: check_platform_metrics_health(),
      claim_registry: check_claim_registry_health(),
      evidence_collector: check_evidence_collector_health(),
      doc_updater: check_doc_updater_health(),
      validation_pipeline: check_validation_pipeline_health(),
      timestamp: DateTime.utc_now()
    }

    # Check overall system health
    overall_health = determine_overall_health(health_status)

    if overall_health != :healthy do
      Logger.warning("NCLB system health check failed: #{inspect(health_status)}")

      # Broadcast health alert
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "nclb_health", {:health_alert, overall_health, health_status})
    end

    # Store health status for monitoring
    :ets.insert(:nclb_health_status, {:latest, health_status})
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.error("Health check failed: #{inspect(e)}")
  end

  defp check_platform_metrics_health do
    safe_probe(PlatformMetrics, fn ->
      status = GenServer.call(PlatformMetrics, :get_status, 5000)
      if status.collecting or status.collection_count > 0, do: :healthy, else: :degraded
    end)
  end

  defp check_claim_registry_health do
    safe_probe(ClaimRegistry, fn ->
      summary = ClaimRegistry.get_validation_summary()
      if summary.total_claims > 0, do: :healthy, else: :degraded
    end)
  end

  defp check_evidence_collector_health do
    safe_probe(EvidenceCollector, fn ->
      stats = EvidenceCollector.get_collection_stats()
      if stats.total_collections > 0, do: :healthy, else: :degraded
    end)
  end

  defp check_doc_updater_health do
    safe_probe(DocUpdater, fn ->
      status = DocUpdater.get_update_status()
      if status.last_update, do: :healthy, else: :degraded
    end)
  end

  defp check_validation_pipeline_health do
    safe_probe(ValidationPipeline, fn ->
      stats = ValidationPipeline.get_pipeline_stats()
      if stats.total_validations > 0, do: :healthy, else: :degraded
    end)
  end

  # Run a health probe against a named GenServer, classifying failures rather
  # than letting them crash the periodic health check.
  #
  #   * process not registered            -> :down
  #   * probe raises a data-shape error   -> :unhealthy
  #   * probe exits (call timeout/noproc) -> :unhealthy
  #
  # Replaces a bare `rescue _ -> :unhealthy` and adds the previously-missing
  # `catch :exit` to four of the five probes — without it, a GenServer.call
  # timeout would crash the probe instead of reporting :unhealthy.
  defp safe_probe(server, health_fun) when is_function(health_fun, 0) do
    case GenServer.whereis(server) do
      nil ->
        :down

      _pid ->
        try do
          health_fun.()
        rescue
          error in [ArgumentError, KeyError, BadMapError, FunctionClauseError, RuntimeError] ->
            Logger.debug("NCLB health probe for #{inspect(server)} failed: #{inspect(error)}")
            :unhealthy
        catch
          :exit, _reason -> :unhealthy
        end
    end
  end

  defp determine_overall_health(health_status) do
    component_healths =
      Map.values(health_status)
      |> Enum.filter(fn status -> status != :timestamp end)

    cond do
      Enum.any?(component_healths, fn status -> status == :down end) ->
        :critical

      Enum.any?(component_healths, fn status -> status == :unhealthy end) ->
        :unhealthy

      Enum.any?(component_healths, fn status -> status == :degraded end) ->
        :degraded

      true ->
        :healthy
    end
  end

  # Utility Functions

  defp determine_platform_root do
    # Try multiple methods to determine platform root
    cond do
      # Check if explicitly set in environment
      root = System.get_env("NCLB_PLATFORM_ROOT") ->
        root

      # Check if running in Mix project
      File.exists?("mix.exs") ->
        File.cwd!()

      # Check for umbrella project
      File.exists?("apps") ->
        File.cwd!()

      # Fallback to current directory
      true ->
        File.cwd!()
    end
  end

  # Telemetry Handlers

  defp handle_nclb_telemetry(event, measurements, metadata, config) do
    case event do
      [:nclb, :claim, :validated] ->
        Logger.debug("Claim validated: #{metadata.claim_id}")

      [:nclb, :evidence, :collected] ->
        Logger.debug("Evidence collected: #{metadata.claim_id}")

      [:nclb, :document, :updated] ->
        Logger.debug("Document updated: #{metadata.document}")

      [:nclb, :pipeline, :completed] ->
        Logger.info("Validation pipeline completed: #{measurements.claims_processed} claims")

      _ ->
        Logger.debug("Unknown NCLB telemetry event: #{inspect(event)}")
    end
  end

  # Public API for external monitoring

  def get_system_health do
    case :ets.lookup(:nclb_health_status, :latest) do
      [{:latest, health_status}] -> {:ok, health_status}
      [] -> {:error, :health_status_not_available}
    end
  end

  def get_system_info do
    config = get_nclb_config()

    %{
      version: Application.spec(:prismatic, :vsn) |> to_string(),
      platform_root: config.platform_root,
      collection_interval_ms: config.collection_interval_ms,
      update_interval_ms: config.update_interval_ms,
      pipeline_interval_ms: config.pipeline_interval_ms,
      uptime_ms: :erlang.monotonic_time(:millisecond) - :erlang.system_info(:start_time),
      components: [
        :platform_metrics,
        :claim_registry,
        :evidence_collector,
        :doc_updater,
        :validation_pipeline
      ]
    }
  end

  def restart_component(component)
      when component in [:platform_metrics, :claim_registry, :evidence_collector, :doc_updater, :validation_pipeline] do
    module =
      case component do
        :platform_metrics -> PlatformMetrics
        :claim_registry -> ClaimRegistry
        :evidence_collector -> EvidenceCollector
        :doc_updater -> DocUpdater
        :validation_pipeline -> ValidationPipeline
      end

    case GenServer.whereis(module) do
      nil ->
        {:error, :component_not_running}

      pid ->
        GenServer.stop(pid, :normal)
        # Supervisor will restart it automatically
        {:ok, :restart_initiated}
    end
  end
end
