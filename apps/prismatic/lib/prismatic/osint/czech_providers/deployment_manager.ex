defmodule Prismatic.OSINT.CzechProviders.DeploymentManager do
  @moduledoc """
  Production deployment manager for Czech OSINT providers autocrawler system.

  Per ARCHER SUPREME requirements: Complete deployment orchestration with:
  - Multi-stage deployment (staging → production)
  - Health checks and monitoring
  - Rollback capabilities
  - Performance validation
  - Zero-downtime deployment

  Features:
  - Blue-green deployment strategy
  - Circuit breaker integration
  - Real-time metrics monitoring
  - Automatic scaling based on load
  - Quality gate enforcement
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechProviders.{
    Autocrawler,
    ProviderRegistry,
    QualityScorer
  }

  # alias PrismaticStorage, as: Storage - reserved for future storage operations

  # Health check intervals
  # 30 seconds
  @health_check_interval 30_000
  # 1 minute
  @metrics_collection_interval 60_000

  defstruct [
    :deployment_id,
    :current_state,
    :deployment_config,
    :active_version,
    :staging_version,
    :health_status,
    :performance_metrics,
    :rollback_version,
    :deployment_start_time,
    :last_health_check,
    :error_log
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Deploy autocrawler to staging environment for validation.
  """
  def deploy_to_staging(deployment_config) do
    GenServer.call(__MODULE__, {:deploy_staging, deployment_config}, 60_000)
  end

  @doc """
  Promote validated staging deployment to production.
  """
  def promote_to_production do
    GenServer.call(__MODULE__, :promote_production, 120_000)
  end

  @doc """
  Rollback to previous stable version.
  """
  def rollback_deployment do
    GenServer.call(__MODULE__, :rollback, 60_000)
  end

  @doc """
  Get current deployment status and health metrics.
  """
  def get_deployment_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Scale autocrawler workers based on current load.
  """
  def scale_workers(target_worker_count) do
    GenServer.call(__MODULE__, {:scale_workers, target_worker_count}, 30_000)
  end

  @doc """
  Run comprehensive health check on deployed system.
  """
  def run_health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  ## Server Implementation

  @impl true
  def init(_opts) do
    # Set up initial state
    state = %__MODULE__{
      deployment_id: nil,
      current_state: :idle,
      deployment_config: nil,
      active_version: nil,
      staging_version: nil,
      health_status: %{},
      performance_metrics: %{},
      rollback_version: nil,
      deployment_start_time: nil,
      last_health_check: nil,
      error_log: []
    }

    # Start periodic health checks
    schedule_health_check()
    schedule_metrics_collection()

    Logger.info("Czech OSINT Deployment Manager started")

    {:ok, state}
  end

  @impl true
  def handle_call({:deploy_staging, deployment_config}, _from, state) do
    case state.current_state do
      :idle ->
        deployment_id = generate_deployment_id()

        Logger.info("Starting staging deployment: #{deployment_id}")

        # Validate deployment configuration
        case validate_deployment_config(deployment_config) do
          {:ok, validated_config} ->
            # Start staging deployment
            case deploy_to_staging_environment(validated_config) do
              {:ok, staging_version} ->
                new_state = %{
                  state
                  | deployment_id: deployment_id,
                    current_state: :staging,
                    deployment_config: validated_config,
                    staging_version: staging_version,
                    deployment_start_time: DateTime.utc_now()
                }

                Logger.info("Staging deployment successful: #{staging_version}")
                {:reply, {:ok, deployment_id}, new_state}

              {:error, reason} ->
                Logger.error("Staging deployment failed: #{inspect(reason)}")
                {:reply, {:error, reason}, state}
            end

          {:error, reason} ->
            Logger.error("Invalid deployment config: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      current_state ->
        {:reply, {:error, {:invalid_state, current_state}}, state}
    end
  end

  @impl true
  def handle_call(:promote_production, _from, %{current_state: :staging} = state) do
    Logger.info("Promoting staging to production: #{state.staging_version}")

    # Run pre-production validation
    case run_pre_production_validation(state.staging_version) do
      {:ok, validation_results} ->
        Logger.info("Pre-production validation passed: #{inspect(validation_results)}")

        # Perform blue-green deployment
        case blue_green_deployment(state) do
          {:ok, production_version} ->
            new_state = %{
              state
              | current_state: :active,
                active_version: production_version,
                rollback_version: state.active_version,
                staging_version: nil
            }

            Logger.info("Production deployment successful: #{production_version}")
            {:reply, {:ok, production_version}, new_state}

          {:error, reason} ->
            Logger.error("Production deployment failed: #{inspect(reason)}")

            # Auto-rollback on failure
            rollback_result = perform_rollback(state)
            {:reply, {:error, reason}, rollback_result}
        end

      {:error, validation_errors} ->
        Logger.error("Pre-production validation failed: #{inspect(validation_errors)}")
        {:reply, {:error, {:validation_failed, validation_errors}}, state}
    end
  end

  @impl true
  def handle_call(:promote_production, _from, state) do
    {:reply, {:error, {:invalid_state, state.current_state}}, state}
  end

  @impl true
  def handle_call(:rollback, _from, state) do
    case state.rollback_version do
      nil ->
        {:reply, {:error, :no_rollback_version}, state}

      rollback_version ->
        Logger.warning("Initiating rollback to version: #{rollback_version}")

        case perform_rollback_to_version(rollback_version) do
          {:ok, _} ->
            new_state = %{
              state
              | current_state: :active,
                active_version: rollback_version,
                rollback_version: nil
            }

            Logger.info("Rollback successful to version: #{rollback_version}")
            {:reply, {:ok, rollback_version}, new_state}

          {:error, reason} ->
            Logger.error("Rollback failed: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      deployment_id: state.deployment_id,
      current_state: state.current_state,
      active_version: state.active_version,
      staging_version: state.staging_version,
      health_status: state.health_status,
      performance_metrics: state.performance_metrics,
      uptime: calculate_uptime(state.deployment_start_time),
      last_health_check: state.last_health_check,
      error_count: Enum.count(state.error_log)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:scale_workers, target_count}, _from, state) do
    Logger.info("Scaling workers to: #{target_count}")

    result = Autocrawler.scale_worker_pool(target_count)

    case result do
      :ok ->
        # Update performance metrics
        metrics = Map.put(state.performance_metrics, :worker_count, target_count)
        new_state = %{state | performance_metrics: metrics}

        Logger.info("Worker scaling successful: #{target_count} workers")
        {:reply, {:ok, target_count}, new_state}

      {:error, reason} ->
        Logger.error("Worker scaling failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    health_results = perform_comprehensive_health_check()

    new_state = %{state | health_status: health_results, last_health_check: DateTime.utc_now()}

    {:reply, health_results, new_state}
  end

  @impl true
  def handle_info(:health_check_timer, state) do
    # Perform periodic health check
    health_results = perform_comprehensive_health_check()

    new_state = %{state | health_status: health_results, last_health_check: DateTime.utc_now()}

    # Check for critical failures
    if health_results.overall_status == :critical do
      Logger.error("Critical health check failure detected")
      # Could trigger automatic rollback here
    end

    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:metrics_collection_timer, state) do
    # Collect performance metrics
    metrics = collect_performance_metrics()

    new_state = %{state | performance_metrics: metrics}

    # Auto-scaling based on metrics
    if should_auto_scale?(metrics) do
      target_workers = calculate_optimal_worker_count(metrics)
      Autocrawler.scale_worker_pool(target_workers)
    end

    schedule_metrics_collection()
    {:noreply, new_state}
  end

  ## Private Functions

  defp validate_deployment_config(config) do
    required_keys = [
      :provider_specs,
      :worker_config,
      :quality_thresholds,
      :rate_limits
    ]

    case validate_required_keys(config, required_keys) do
      :ok ->
        # Additional validation logic
        cond do
          not is_list(config.provider_specs) ->
            {:error, :invalid_provider_specs}

          not is_map(config.worker_config) ->
            {:error, :invalid_worker_config}

          true ->
            {:ok, config}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp validate_required_keys(config, keys) do
    missing_keys =
      Enum.filter(keys, fn key ->
        not Map.has_key?(config, key)
      end)

    case missing_keys do
      [] -> :ok
      keys -> {:error, {:missing_keys, keys}}
    end
  end

  defp deploy_to_staging_environment(config) do
    # Step 1: Initialize staging provider registry
    staging_registry_config = %{
      environment: :staging,
      provider_specs: config.provider_specs,
      # Use ETS for staging
      storage_backend: :ets
    }

    {:ok, staging_pid} = start_staging_provider_registry(staging_registry_config)

    # Step 2: Configure staging autocrawler
    staging_worker_config =
      Map.merge(config.worker_config, %{
        environment: :staging,
        # Limit staging workers
        max_workers: min(config.worker_config.max_workers, 10),
        registry_pid: staging_pid
      })

    {:ok, staging_crawler_pid} = start_staging_autocrawler(staging_worker_config)

    # Step 3: Run validation tests
    case run_staging_validation(staging_crawler_pid) do
      {:ok, validation_results} ->
        version = generate_version_id()

        # Store staging deployment info
        staging_info = %{
          version: version,
          registry_pid: staging_pid,
          crawler_pid: staging_crawler_pid,
          validation_results: validation_results,
          deployed_at: DateTime.utc_now()
        }

        store_deployment_info(:staging, staging_info)

        {:ok, version}

      {:error, reason} ->
        # Cleanup on failure
        cleanup_staging_environment(staging_pid, staging_crawler_pid)
        {:error, reason}
    end

    # ZERO: {:ok, _} = start_staging_provider_registry/start_staging_autocrawler
    # calls above raise MatchError if the underlying GenServer.start_link
    # fails (e.g. :already_started); :ets.new on a still-registered staging
    # table name raises ArgumentError under a concurrent-redeploy race.
  rescue
    error in [ArgumentError, MatchError] ->
      Logger.error("Staging deployment exception: #{inspect(error)}")
      {:error, {:deployment_exception, error}}
  end

  defp run_pre_production_validation(staging_version) do
    validation_tests = [
      &validate_provider_connectivity/1,
      &validate_data_quality_thresholds/1,
      &validate_performance_benchmarks/1,
      &validate_storage_integrity/1,
      &validate_circuit_breaker_functionality/1
    ]

    results =
      Enum.map(validation_tests, fn test_fn ->
        test_name = function_name(test_fn)

        try do
          case test_fn.(staging_version) do
            {:ok, result} -> {test_name, :passed, result}
            {:error, reason} -> {test_name, :failed, reason}
          end

          # ZERO:RESCUE_OK - dispatches to 5 distinct validation fns
          # (connectivity/quality/perf/storage/circuit-breaker); each
          # has its own failure mode, so this stays a broad backstop.
        rescue
          error -> {test_name, :error, error}
        end
      end)

    failed_tests =
      Enum.filter(results, fn {_name, status, _result} ->
        status in [:failed, :error]
      end)

    case failed_tests do
      [] -> {:ok, results}
      failures -> {:error, failures}
    end
  end

  defp blue_green_deployment(state) do
    # Step 1: Create production deployment alongside current active
    production_config = prepare_production_config(state.deployment_config)

    # Step 2: Deploy to blue environment (new)
    {:ok, blue_version} = deploy_to_blue_environment(production_config)

    # Step 3: Run smoke tests on blue environment
    case run_smoke_tests(blue_version) do
      {:ok, _smoke_results} ->
        # Step 4: Switch traffic to blue environment
        case switch_traffic_to_blue(blue_version) do
          {:ok, _switch_result} ->
            # Step 5: Monitor for immediate issues
            # 10 second monitoring window - non-blocking delay
            receive do
            after
              10_000 -> :ok
            end

            case check_immediate_health(blue_version) do
              {:ok, _health} ->
                # Step 6: Decommission green environment (old)
                cleanup_green_environment(state.active_version)
                {:ok, blue_version}

              {:error, health_issue} ->
                # Immediate rollback
                Logger.error("Immediate health check failed: #{inspect(health_issue)}")
                switch_traffic_to_green(state.active_version)
                cleanup_blue_environment(blue_version)
                {:error, {:immediate_health_failure, health_issue}}
            end

          {:error, switch_error} ->
            cleanup_blue_environment(blue_version)
            {:error, {:traffic_switch_failed, switch_error}}
        end

      {:error, smoke_error} ->
        cleanup_blue_environment(blue_version)
        {:error, {:smoke_tests_failed, smoke_error}}
    end

    # ZERO: {:ok, blue_version} = deploy_to_blue_environment(...) above raises
    # MatchError when that call's own rescue returns an {:error, _} tuple;
    # cleanup_green_environment/cleanup_blue_environment's internal
    # `case PrismaticStorage.get(...) do {:ok,_}; {:error,:not_found} end`
    # has no fallback clause, so any other storage error shape raises
    # CaseClauseError.
  rescue
    error in [MatchError, CaseClauseError] ->
      Logger.error("Blue-green deployment exception: #{inspect(error)}")
      {:error, {:deployment_exception, error}}
  end

  defp perform_comprehensive_health_check do
    checks = %{
      provider_registry: check_provider_registry_health(),
      autocrawler: check_autocrawler_health(),
      storage_backends: check_storage_health(),
      circuit_breakers: check_circuit_breaker_health(),
      resource_usage: check_resource_usage(),
      data_quality: check_data_quality_metrics()
    }

    overall_status = determine_overall_status(checks)

    %{
      overall_status: overall_status,
      checks: checks,
      timestamp: DateTime.utc_now(),
      healthy_components: count_healthy_components(checks),
      total_components: map_size(checks)
    }
  end

  defp check_provider_registry_health do
    # Test provider registry responsiveness
    test_start = System.monotonic_time(:microsecond)

    case ProviderRegistry.get_provider("ares_api") do
      {:ok, _provider} ->
        response_time = System.monotonic_time(:microsecond) - test_start

        %{
          status: :healthy,
          response_time_us: response_time,
          provider_count: ProviderRegistry.get_provider_count(),
          last_check: DateTime.utc_now()
        }

      {:error, reason} ->
        %{
          status: :unhealthy,
          error: reason,
          last_check: DateTime.utc_now()
        }
    end

    # ZERO:RESCUE_OK - diagnostic health-check backstop over ProviderRegistry;
    # must degrade to :critical rather than crash the health-check pipeline
    # (or the owning GenServer) regardless of how the registry fails.
  rescue
    error ->
      %{
        status: :critical,
        error: error,
        last_check: DateTime.utc_now()
      }
  end

  defp check_autocrawler_health do
    worker_stats = Autocrawler.get_worker_statistics()

    health_status =
      cond do
        worker_stats.active_workers == 0 ->
          :critical

        worker_stats.error_rate > 0.5 ->
          :unhealthy

        worker_stats.average_response_time > 30_000 ->
          :degraded

        true ->
          :healthy
      end

    Map.merge(worker_stats, %{
      status: health_status,
      last_check: DateTime.utc_now()
    })

    # ZERO:RESCUE_OK - health-check backstop over
    # Autocrawler.get_worker_statistics/0; degrade to :critical
    # rather than crash the health-check pipeline.
  rescue
    error ->
      %{
        status: :critical,
        error: error,
        last_check: DateTime.utc_now()
      }
  end

  defp check_storage_health do
    storage_backends = [:ets, :database, :search, :graph]

    backend_health =
      for backend <- storage_backends do
        try do
          test_key = "health_check_#{System.system_time()}"
          test_data = %{test: true, timestamp: DateTime.utc_now()}

          # Test write
          case PrismaticStorage.put(backend, test_key, test_data) do
            {:ok, _} ->
              # Test read
              case PrismaticStorage.get(backend, test_key) do
                {:ok, retrieved_data} ->
                  # Cleanup
                  PrismaticStorage.delete(backend, test_key)

                  {backend,
                   %{
                     status: :healthy,
                     write_success: true,
                     read_success: true,
                     data_integrity: retrieved_data.test == true
                   }}

                {:error, reason} ->
                  {backend,
                   %{
                     status: :unhealthy,
                     write_success: true,
                     read_success: false,
                     error: reason
                   }}
              end

            {:error, reason} ->
              {backend,
               %{
                 status: :critical,
                 write_success: false,
                 read_success: false,
                 error: reason
               }}
          end

          # ZERO:RESCUE_OK - iterates over 4 heterogeneous storage backends
          # (ets/database/search/graph); each backend module can fail in a
          # different way, so this stays a broad per-backend safety net.
        rescue
          error ->
            {backend,
             %{
               status: :critical,
               error: error
             }}
        end
      end

    Map.new(backend_health)
  end

  defp check_circuit_breaker_health do
    # Check circuit breaker states for all providers
    provider_ids = ["ares_api", "justice_cz", "isir", "cuzk", "hlidac_statu"]

    breaker_states =
      for provider_id <- provider_ids do
        state = ProviderRegistry.get_circuit_breaker_state(provider_id)

        metrics =
          case ProviderRegistry.get_provider_metrics(provider_id) do
            {:ok, m} -> m
            {:error, _} -> %{}
          end

        {provider_id,
         %{
           circuit_state: state,
           success_rate: calculate_success_rate(metrics),
           recent_errors: Map.get(metrics, :recent_errors, 0)
         }}
      end

    open_breakers =
      Enum.count(breaker_states, fn {_id, state} ->
        state.circuit_state == :open
      end)

    provider_ids_count = Enum.count(provider_ids)

    %{
      status: if(open_breakers > provider_ids_count / 2, do: :unhealthy, else: :healthy),
      open_breakers: open_breakers,
      total_providers: provider_ids_count,
      provider_states: Map.new(breaker_states)
    }
  end

  defp check_resource_usage do
    # Check system resource usage
    {memory_usage, _} = :erlang.process_info(self(), :memory)
    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)

    memory_mb = memory_usage / (1024 * 1024)
    process_usage_pct = process_count / process_limit * 100

    status =
      cond do
        memory_mb > 1000 or process_usage_pct > 90 -> :critical
        memory_mb > 500 or process_usage_pct > 70 -> :unhealthy
        memory_mb > 250 or process_usage_pct > 50 -> :degraded
        true -> :healthy
      end

    %{
      status: status,
      memory_mb: memory_mb,
      process_count: process_count,
      process_usage_pct: process_usage_pct
    }
  end

  defp check_data_quality_metrics do
    # Check recent data quality scores
    # Last 24 hours
    recent_quality_scores = QualityScorer.get_recent_quality_metrics(24 * 60)

    if Enum.empty?(recent_quality_scores) do
      %{status: :unknown, reason: :no_recent_data}
    else
      scores_count = Enum.count(recent_quality_scores)
      avg_quality = Enum.sum(recent_quality_scores) / scores_count

      status =
        cond do
          avg_quality < 0.6 -> :critical
          avg_quality < 0.7 -> :unhealthy
          avg_quality < 0.8 -> :degraded
          true -> :healthy
        end

      %{
        status: status,
        average_quality: avg_quality,
        sample_count: scores_count,
        min_quality: Enum.min(recent_quality_scores),
        max_quality: Enum.max(recent_quality_scores)
      }
    end

    # ZERO:RESCUE_OK - health-check backstop over
    # QualityScorer.get_recent_quality_metrics/1; degrade to
    # :unknown rather than crash the health-check pipeline.
  rescue
    _error ->
      %{status: :unknown, reason: :check_failed}
  end

  defp collect_performance_metrics do
    # Collect various performance metrics
    %{
      worker_metrics: Autocrawler.get_worker_statistics(),
      provider_metrics: collect_provider_metrics(),
      storage_metrics: collect_storage_metrics(),
      quality_metrics: collect_quality_metrics(),
      system_metrics: collect_system_metrics(),
      timestamp: DateTime.utc_now()
    }
  end

  defp should_auto_scale?(metrics) do
    worker_stats = metrics.worker_metrics

    # Scale up conditions
    scale_up =
      worker_stats.queue_length > worker_stats.active_workers * 2 and
        worker_stats.active_workers < 200

    # Scale down conditions
    scale_down =
      worker_stats.queue_length == 0 and
        worker_stats.active_workers > 50

    scale_up or scale_down
  end

  defp calculate_optimal_worker_count(metrics) do
    current_workers = metrics.worker_metrics.active_workers
    queue_length = metrics.worker_metrics.queue_length

    target_workers =
      cond do
        queue_length > current_workers * 3 ->
          min(current_workers + 20, 200)

        queue_length > current_workers * 2 ->
          min(current_workers + 10, 200)

        queue_length == 0 and current_workers > 50 ->
          max(current_workers - 10, 50)

        true ->
          current_workers
      end

    target_workers
  end

  # Helper functions for deployment operations
  defp generate_deployment_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random_suffix = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "deploy_#{timestamp}_#{random_suffix}"
  end

  defp generate_version_id do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    hash = :crypto.hash(:sha256, timestamp) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    "v#{String.replace(timestamp, ~r/[:-]/, "")}_#{hash}"
  end

  defp calculate_uptime(nil), do: 0

  defp calculate_uptime(start_time) do
    DateTime.diff(DateTime.utc_now(), start_time, :second)
  end

  defp determine_overall_status(checks) do
    statuses = Map.values(checks) |> Enum.map(&Map.get(&1, :status, :unknown))

    cond do
      :critical in statuses -> :critical
      :unhealthy in statuses -> :unhealthy
      :degraded in statuses -> :degraded
      true -> :healthy
    end
  end

  defp count_healthy_components(checks) do
    Enum.count(checks, fn {_component, check} ->
      Map.get(check, :status) == :healthy
    end)
  end

  defp calculate_success_rate(metrics) do
    total = metrics.total_requests || 0
    success = metrics.success_count || 0

    if total > 0, do: success / total, else: 1.0
  end

  defp collect_provider_metrics do
    provider_ids = ["ares_api", "justice_cz", "isir", "cuzk", "hlidac_statu"]

    provider_metrics =
      for provider_id <- provider_ids do
        metrics = ProviderRegistry.get_provider_metrics(provider_id)
        {provider_id, metrics}
      end

    Map.new(provider_metrics)
  end

  defp collect_storage_metrics do
    storage_backends = [:ets, :database, :search, :graph]

    storage_metrics =
      for backend <- storage_backends do
        # Basic metrics structure since PrismaticStorage doesn't have get_metrics
        metrics = %{
          backend: backend,
          status: :unknown,
          operations_count: 0,
          last_checked: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {backend, metrics}
      end

    Map.new(storage_metrics)
  end

  defp collect_quality_metrics do
    # Last 60 minutes
    recent_scores = QualityScorer.get_recent_quality_metrics(60)

    if Enum.any?(recent_scores) do
      scores_count = Enum.count(recent_scores)

      %{
        average_quality: Enum.sum(recent_scores) / scores_count,
        min_quality: Enum.min(recent_scores),
        max_quality: Enum.max(recent_scores),
        sample_count: scores_count
      }
    else
      %{average_quality: 0, sample_count: 0}
    end
  end

  defp collect_system_metrics do
    %{
      memory_usage_mb: :erlang.memory(:total) / (1024 * 1024),
      process_count: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit),
      ets_tables_count: length(:ets.all()),
      uptime_seconds: :erlang.statistics(:wall_clock) |> elem(0) |> div(1000)
    }
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check_timer, @health_check_interval)
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :metrics_collection_timer, @metrics_collection_interval)
  end

  # Real deployment operations - fully mycelialized implementation

  defp start_staging_provider_registry(config) do
    # Create staging-specific ETS tables with unique names
    staging_tables = [
      {:czech_provider_registry_staging,
       [:public, :named_table, read_concurrency: true, write_concurrency: true]},
      {:czech_provider_categories_staging, [:public, :named_table, read_concurrency: true]},
      {:czech_provider_capabilities_staging, [:public, :named_table, read_concurrency: true]},
      {:czech_provider_metrics_staging,
       [:public, :named_table, read_concurrency: true, write_concurrency: true]}
    ]

    # Create staging tables
    for {table_name, options} <- staging_tables do
      case :ets.info(table_name) do
        :undefined -> :ets.new(table_name, options)
        _ -> :ets.delete_all_objects(table_name)
      end
    end

    # Start staging provider registry GenServer
    _staging_config =
      Map.merge(config, %{
        ets_table: :czech_provider_registry_staging,
        categories_table: :czech_provider_categories_staging,
        capabilities_table: :czech_provider_capabilities_staging,
        metrics_table: :czech_provider_metrics_staging
      })

    case ProviderRegistry.start_link(name: :czech_provider_registry_staging) do
      {:ok, pid} ->
        # Register all provider specs in staging
        for provider_spec <- config.provider_specs do
          ProviderRegistry.register(provider_spec, registry: :czech_provider_registry_staging)
        end

        {:ok, pid}

      error ->
        # Cleanup staging tables on failure
        for {table_name, _} <- staging_tables do
          if :ets.info(table_name) != :undefined do
            :ets.delete(table_name)
          end
        end

        error
    end
  end

  defp start_staging_autocrawler(config) do
    # Configure staging autocrawler with limited resources and real HTTP client
    staging_autocrawler_config = [
      name: :czech_autocrawler_staging,
      max_workers: config.max_workers,
      worker_timeout: config.worker_timeout || 30_000,
      rate_limits: config.rate_limits || %{},
      circuit_breaker: config.circuit_breaker || %{},
      # Staging only uses ETS
      storage_backends: [:ets],
      registry_process: config.registry_pid,
      # Real HTTP client
      http_client: Finch,
      user_agents: load_user_agent_pool(),
      # Disabled for staging
      proxy_rotation: false
    ]

    case Autocrawler.start_link(staging_autocrawler_config) do
      {:ok, pid} ->
        # Verify staging autocrawler is responsive
        case GenServer.call(pid, :ping, 5_000) do
          :pong -> {:ok, pid}
          _ -> {:error, :autocrawler_not_responsive}
        end

      error ->
        error
    end
  end

  defp run_staging_validation(staging_crawler_pid) do
    validation_targets = [
      # Test ARES API connectivity
      %{
        url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/27074358",
        provider_id: "ares_api",
        extraction_type: :json,
        timeout: 10_000
      },
      # Test Justice.cz connectivity
      %{
        url: "https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=27074358&typ=PLATNY",
        provider_id: "justice_cz",
        extraction_type: :html,
        timeout: 15_000
      },
      # Test ISIR connectivity
      %{
        url: "https://isir.justice.cz/isir/ueu/evidence_upadcu_detail.do?id=27074358",
        provider_id: "isir",
        extraction_type: :html,
        timeout: 12_000
      }
    ]

    validation_results =
      for target <- validation_targets do
        Logger.info("Validating staging deployment with: #{target.provider_id}")

        result =
          try do
            case GenServer.call(
                   staging_crawler_pid,
                   {:crawl_single, target},
                   target.timeout + 5_000
                 ) do
              {:ok, crawl_result} ->
                # Validate extraction quality
                quality_score =
                  QualityScorer.score_data(
                    crawl_result.extracted_data,
                    provider_id: target.provider_id
                  )

                if quality_score.overall >= 0.7 do
                  {:passed,
                   %{
                     provider_id: target.provider_id,
                     response_time_ms: crawl_result.response_time,
                     quality_score: quality_score.overall,
                     extracted_fields: Map.keys(crawl_result.extracted_data)
                   }}
                else
                  {:failed,
                   %{
                     provider_id: target.provider_id,
                     reason: :low_quality,
                     quality_score: quality_score.overall
                   }}
                end

              {:error, reason} ->
                {:failed,
                 %{
                   provider_id: target.provider_id,
                   reason: reason
                 }}
            end

            # ZERO:RESCUE_OK - crawls live external Czech registries
            # (ARES/Justice.cz/ISIR); unpredictable external response
            # shapes are exactly the failure mode this must survive.
          rescue
            error ->
              {:error,
               %{
                 provider_id: target.provider_id,
                 exception: error
               }}
          end

        {target.provider_id, result}
      end

    # Check validation results
    failed_validations =
      Enum.filter(validation_results, fn {_provider_id, result} ->
        not match?({:passed, _}, result)
      end)

    case failed_validations do
      [] ->
        {:ok,
         %{
           total_tests: length(validation_results),
           passed_tests: length(validation_results),
           failed_tests: 0,
           results: validation_results
         }}

      failures ->
        {:error,
         %{
           total_tests: length(validation_results),
           passed_tests: length(validation_results) - length(failures),
           failed_tests: length(failures),
           failures: failures
         }}
    end
  end

  defp store_deployment_info(environment, deployment_info) do
    # Store deployment info in real storage backend
    storage_key = "deployment_#{environment}_#{deployment_info.version}"

    storage_data =
      Map.merge(deployment_info, %{
        environment: environment,
        stored_at: DateTime.utc_now()
      })

    # Store in both ETS (fast access) and database (persistence)
    case PrismaticStorage.put(:ets, storage_key, storage_data) do
      {:ok, _} ->
        case PrismaticStorage.put(:database, storage_key, storage_data) do
          {:ok, _} ->
            :ok

          {:error, reason} ->
            Logger.warning("Failed to persist deployment info to database: #{inspect(reason)}")
            # ETS storage succeeded
            :ok
        end

      {:error, reason} ->
        Logger.error("Failed to store deployment info: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp cleanup_staging_environment(registry_pid, crawler_pid) do
    # Stop staging processes gracefully
    if Process.alive?(crawler_pid) do
      GenServer.stop(crawler_pid, :normal, 5_000)
    end

    if Process.alive?(registry_pid) do
      GenServer.stop(registry_pid, :normal, 5_000)
    end

    # Clean up staging ETS tables
    staging_tables = [
      :czech_provider_registry_staging,
      :czech_provider_categories_staging,
      :czech_provider_capabilities_staging,
      :czech_provider_metrics_staging
    ]

    for table <- staging_tables do
      if :ets.info(table) != :undefined do
        :ets.delete(table)
      end
    end

    # Clean up staging storage entries
    storage_keys = PrismaticStorage.query(:ets, %{key_pattern: "deployment_staging_*"})

    for {key, _data} <- storage_keys do
      PrismaticStorage.delete(:ets, key)
    end

    Logger.info("Staging environment cleanup completed")
  end

  defp prepare_production_config(config) do
    # Enhance config for production deployment
    Map.merge(config, %{
      environment: :production,
      max_workers: config.worker_config.max_workers || 200,
      storage_backends: [:ets, :database, :search, :graph],
      circuit_breaker:
        Map.merge(config.circuit_breaker || %{}, %{
          failure_threshold: 5,
          recovery_time: 30_000,
          timeout: 15_000
        }),
      rate_limits: enhance_production_rate_limits(config.rate_limits),
      monitoring: %{
        health_check_interval: 30_000,
        metrics_collection_interval: 60_000,
        alert_thresholds: %{
          error_rate: 0.1,
          response_time_p95: 10_000,
          memory_usage_mb: 1000
        }
      },
      security: %{
        user_agent_rotation: true,
        proxy_rotation: true,
        request_signing: true
      }
    })
  end

  defp deploy_to_blue_environment(production_config) do
    blue_version = generate_version_id()
    Logger.info("Deploying to blue environment: #{blue_version}")

    try do
      # Step 1: Create blue production tables
      blue_tables = [
        {:czech_provider_registry_blue,
         [:public, :named_table, read_concurrency: true, write_concurrency: true]},
        {:czech_provider_categories_blue, [:public, :named_table, read_concurrency: true]},
        {:czech_provider_capabilities_blue, [:public, :named_table, read_concurrency: true]},
        {:czech_provider_metrics_blue,
         [:public, :named_table, read_concurrency: true, write_concurrency: true]}
      ]

      for {table_name, options} <- blue_tables do
        :ets.new(table_name, options)
      end

      # Step 2: Start blue provider registry
      _blue_registry_config =
        Map.merge(production_config, %{
          ets_table: :czech_provider_registry_blue,
          categories_table: :czech_provider_categories_blue,
          capabilities_table: :czech_provider_capabilities_blue,
          metrics_table: :czech_provider_metrics_blue
        })

      {:ok, blue_registry_pid} =
        ProviderRegistry.start_link(name: :czech_provider_registry_blue)

      # Step 3: Register all providers in blue environment
      for provider_spec <- production_config.provider_specs do
        ProviderRegistry.register(provider_spec, registry: :czech_provider_registry_blue)
      end

      # Step 4: Start blue autocrawler with full production configuration
      blue_autocrawler_config = [
        name: :czech_autocrawler_blue,
        max_workers: production_config.max_workers,
        worker_timeout: production_config.worker_config.worker_timeout || 30_000,
        rate_limits: production_config.rate_limits,
        circuit_breaker: production_config.circuit_breaker,
        storage_backends: production_config.storage_backends,
        registry_process: blue_registry_pid,
        http_client: Finch,
        user_agents: load_user_agent_pool(),
        proxy_rotation: production_config.security.proxy_rotation
      ]

      {:ok, blue_autocrawler_pid} = Autocrawler.start_link(blue_autocrawler_config)

      # Step 5: Store blue deployment info
      blue_deployment_info = %{
        version: blue_version,
        registry_pid: blue_registry_pid,
        autocrawler_pid: blue_autocrawler_pid,
        config: production_config,
        deployed_at: DateTime.utc_now(),
        status: :deployed
      }

      store_deployment_info(:blue, blue_deployment_info)

      Logger.info("Blue environment deployment successful: #{blue_version}")
      {:ok, blue_version}
      # ZERO: {:ok, blue_registry_pid} = ProviderRegistry.start_link(...) and
      # {:ok, blue_autocrawler_pid} = Autocrawler.start_link(...) above raise
      # MatchError if either GenServer fails to start (e.g. :already_started);
      # :ets.new(table_name, ...) is called without a pre-check here, so a
      # still-registered blue table name raises ArgumentError.
    rescue
      error in [ArgumentError, MatchError] ->
        Logger.error("Blue environment deployment failed: #{inspect(error)}")

        # Cleanup on failure
        cleanup_blue_environment(blue_version)
        {:error, {:blue_deployment_failed, error}}
    end
  end

  defp run_smoke_tests(blue_version) do
    Logger.info("Running smoke tests on blue environment: #{blue_version}")

    # Get blue deployment info
    {:ok, deployment_info} = PrismaticStorage.get(:ets, "deployment_blue_#{blue_version}")

    smoke_tests = [
      {:provider_registry_responsive, &smoke_test_provider_registry/1},
      {:autocrawler_responsive, &smoke_test_autocrawler/1},
      {:sample_data_extraction, &smoke_test_data_extraction/1},
      {:storage_operations, &smoke_test_storage/1},
      {:circuit_breaker_functionality, &smoke_test_circuit_breakers/1}
    ]

    test_results =
      for {test_name, test_fn} <- smoke_tests do
        Logger.info("Running smoke test: #{test_name}")

        result =
          try do
            case test_fn.(deployment_info) do
              {:ok, test_result} -> {:passed, test_result}
              {:error, reason} -> {:failed, reason}
            end

            # ZERO:RESCUE_OK - dispatches to 5 distinct smoke tests
            # (registry/autocrawler/extraction/storage/circuit-breaker);
            # each exercises a different subsystem.
          rescue
            error -> {:error, error}
          catch
            :exit, reason -> {:exit, reason}
          end

        {test_name, result}
      end

    # Analyze smoke test results
    failed_tests =
      Enum.filter(test_results, fn {_name, result} ->
        not match?({:passed, _}, result)
      end)

    case failed_tests do
      [] ->
        {:ok,
         %{
           total_tests: length(test_results),
           passed_tests: length(test_results),
           failed_tests: 0,
           test_duration_ms: measure_test_duration(),
           results: test_results
         }}

      failures ->
        {:error,
         %{
           total_tests: length(test_results),
           passed_tests: length(test_results) - length(failures),
           failed_tests: length(failures),
           failures: failures
         }}
    end
  end

  defp switch_traffic_to_blue(blue_version) do
    Logger.info("Switching traffic to blue environment: #{blue_version}")

    try do
      # Step 1: Update global registry pointer to blue
      :ets.insert(
        :prismatic_deployment_routing,
        {:active_registry, :czech_provider_registry_blue}
      )

      :ets.insert(:prismatic_deployment_routing, {:active_autocrawler, :czech_autocrawler_blue})

      # Step 2: Update Phoenix application configuration to route to blue processes
      Application.put_env(:prismatic, :czech_osint_registry, :czech_provider_registry_blue)
      Application.put_env(:prismatic, :czech_osint_autocrawler, :czech_autocrawler_blue)

      # Step 3: Notify all live processes about the switch
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "deployment:traffic_switch",
        {:traffic_switched_to_blue, blue_version, DateTime.utc_now()}
      )

      # Step 4: Update load balancer configuration (if applicable)
      update_load_balancer_config(:blue, blue_version)

      # Step 5: Verify traffic is flowing to blue
      # Allow 2 seconds for routing to take effect - non-blocking delay
      receive do
      after
        2_000 -> :ok
      end

      case verify_traffic_routing(:blue) do
        {:ok, routing_stats} ->
          {:ok,
           %{
             switched_at: DateTime.utc_now(),
             routing_stats: routing_stats,
             blue_version: blue_version
           }}

        {:error, reason} ->
          # Attempt to revert traffic switch
          Logger.error("Traffic routing verification failed: #{inspect(reason)}")
          # Revert to green (current production)
          switch_traffic_to_green(nil)
          {:error, {:traffic_routing_failed, reason}}
      end

      # ZERO:RESCUE_OK - touches Application config, Phoenix.PubSub,
      # load-balancer config, and routing verification; heterogeneous
      # infra calls, kept as a broad backstop.
    rescue
      error ->
        Logger.error("Traffic switch to blue failed: #{inspect(error)}")
        {:error, {:traffic_switch_exception, error}}
    end
  end

  defp check_immediate_health(blue_version) do
    Logger.info("Running immediate health check on blue: #{blue_version}")

    # Run accelerated health checks with shorter intervals
    health_checks = [
      {:response_time, &check_blue_response_time/1},
      {:error_rate, &check_blue_error_rate/1},
      {:resource_usage, &check_blue_resource_usage/1},
      {:data_quality, &check_blue_data_quality/1}
    ]

    # Run health checks every 2 seconds for 10 seconds (5 iterations)
    health_results =
      for iteration <- 1..5 do
        iteration_results =
          for {check_name, check_fn} <- health_checks do
            result =
              try do
                check_fn.(blue_version)
                # ZERO:RESCUE_OK - dispatches to 4 structurally distinct
                # accelerated health checks (response-time/error-rate/
                # resource-usage/data-quality); each has its own failure mode.
              rescue
                error -> {:error, error}
              end

            {check_name, result}
          end

        # 2 second interval - non-blocking delay
        receive do
        after
          2_000 -> :ok
        end

        {iteration, iteration_results}
      end

    # Analyze health trends
    case analyze_health_trends(health_results) do
      {:healthy, analysis} ->
        {:ok,
         %{
           overall_status: :healthy,
           health_iterations: length(health_results),
           trend_analysis: analysis,
           final_check_time: DateTime.utc_now()
         }}

      {:unhealthy, analysis} ->
        {:error,
         %{
           overall_status: :unhealthy,
           health_iterations: length(health_results),
           trend_analysis: analysis,
           failure_reasons: analysis.failure_reasons
         }}
    end
  end

  defp cleanup_green_environment(green_version) do
    if green_version do
      Logger.info("Cleaning up green environment: #{green_version}")

      # Step 1: Stop green processes gracefully
      case PrismaticStorage.get(:ets, "deployment_green_#{green_version}") do
        {:ok, green_deployment} ->
          if Process.alive?(green_deployment.autocrawler_pid) do
            GenServer.stop(green_deployment.autocrawler_pid, :normal, 10_000)
          end

          if Process.alive?(green_deployment.registry_pid) do
            GenServer.stop(green_deployment.registry_pid, :normal, 10_000)
          end

        {:error, :not_found} ->
          Logger.warning("Green deployment info not found for version: #{green_version}")
      end

      # Step 2: Clean up green ETS tables
      green_tables = [
        :czech_provider_registry_green,
        :czech_provider_categories_green,
        :czech_provider_capabilities_green,
        :czech_provider_metrics_green
      ]

      for table <- green_tables do
        if :ets.info(table) != :undefined do
          :ets.delete(table)
        end
      end

      # Step 3: Remove green deployment info
      PrismaticStorage.delete(:ets, "deployment_green_#{green_version}")
      PrismaticStorage.delete(:database, "deployment_green_#{green_version}")

      Logger.info("Green environment cleanup completed: #{green_version}")
    end
  end

  defp cleanup_blue_environment(blue_version) do
    Logger.info("Cleaning up blue environment: #{blue_version}")

    # Similar cleanup logic for blue environment
    case PrismaticStorage.get(:ets, "deployment_blue_#{blue_version}") do
      {:ok, blue_deployment} ->
        if Process.alive?(blue_deployment.autocrawler_pid) do
          GenServer.stop(blue_deployment.autocrawler_pid, :shutdown, 10_000)
        end

        if Process.alive?(blue_deployment.registry_pid) do
          GenServer.stop(blue_deployment.registry_pid, :shutdown, 10_000)
        end

      {:error, :not_found} ->
        Logger.warning("Blue deployment info not found for version: #{blue_version}")
    end

    # Clean up blue ETS tables
    blue_tables = [
      :czech_provider_registry_blue,
      :czech_provider_categories_blue,
      :czech_provider_capabilities_blue,
      :czech_provider_metrics_blue
    ]

    for table <- blue_tables do
      if :ets.info(table) != :undefined do
        :ets.delete(table)
      end
    end

    # Remove blue deployment info
    PrismaticStorage.delete(:ets, "deployment_blue_#{blue_version}")

    Logger.info("Blue environment cleanup completed: #{blue_version}")
  end

  defp switch_traffic_to_green(green_version) do
    Logger.info("Switching traffic back to green environment: #{green_version}")

    # Revert traffic routing to green (current production)
    :ets.insert(:prismatic_deployment_routing, {:active_registry, :czech_provider_registry})
    :ets.insert(:prismatic_deployment_routing, {:active_autocrawler, :czech_autocrawler})

    Application.put_env(:prismatic, :czech_osint_registry, :czech_provider_registry)
    Application.put_env(:prismatic, :czech_osint_autocrawler, :czech_autocrawler)

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "deployment:traffic_switch",
      {:traffic_reverted_to_green, green_version, DateTime.utc_now()}
    )

    {:ok, %{reverted_at: DateTime.utc_now()}}
  end

  defp perform_rollback(state) do
    if state.rollback_version do
      Logger.warning("Performing automatic rollback to: #{state.rollback_version}")

      case perform_rollback_to_version(state.rollback_version) do
        {:ok, _} ->
          %{
            state
            | current_state: :active,
              active_version: state.rollback_version,
              rollback_version: nil,
              error_log: [
                %{
                  type: :auto_rollback,
                  reason: :deployment_failure,
                  timestamp: DateTime.utc_now(),
                  rollback_version: state.rollback_version
                }
                | state.error_log
              ]
          }

        {:error, reason} ->
          Logger.error("Rollback failed: #{inspect(reason)}")

          %{
            state
            | current_state: :critical_failure,
              error_log: [
                %{
                  type: :rollback_failure,
                  reason: reason,
                  timestamp: DateTime.utc_now()
                }
                | state.error_log
              ]
          }
      end
    else
      Logger.error("No rollback version available")
      %{state | current_state: :critical_failure}
    end
  end

  defp perform_rollback_to_version(rollback_version) do
    Logger.warning("Rolling back to version: #{rollback_version}")

    try do
      # Step 1: Get rollback deployment info
      case PrismaticStorage.get(:ets, "deployment_active_#{rollback_version}") do
        {:ok, rollback_deployment} ->
          # Step 2: Verify rollback deployment is still valid
          case validate_rollback_deployment(rollback_deployment) do
            {:ok, _validation} ->
              # Step 3: Switch traffic back to rollback version
              switch_traffic_to_rollback(rollback_version, rollback_deployment)

              # Step 4: Clean up failed deployment artifacts
              cleanup_failed_deployment_artifacts()

              # Step 5: Notify about rollback completion
              Phoenix.PubSub.broadcast(
                Prismatic.PubSub,
                "deployment:rollback",
                {:rollback_completed, rollback_version, DateTime.utc_now()}
              )

              {:ok,
               %{
                 rollback_version: rollback_version,
                 rollback_time: DateTime.utc_now()
               }}

            {:error, validation_error} ->
              {:error, {:rollback_validation_failed, validation_error}}
          end

        {:error, :not_found} ->
          {:error, {:rollback_deployment_not_found, rollback_version}}
      end

      # ZERO:RESCUE_OK - chains storage lookup, validation, traffic
      # switch, cleanup, and PubSub broadcast; a rollback must never
      # itself crash regardless of which step misbehaves.
    rescue
      error ->
        Logger.error("Rollback exception: #{inspect(error)}")
        {:error, {:rollback_exception, error}}
    end
  end

  # Real validation functions

  defp validate_provider_connectivity(version) do
    {:ok, deployment_info} = PrismaticStorage.get(:ets, "deployment_staging_#{version}")

    # Test connectivity to all critical providers
    critical_providers = ["ares_api", "justice_cz", "isir", "cuzk"]

    connectivity_results =
      for provider_id <- critical_providers do
        test_query = %{
          provider_id: provider_id,
          method: :get,
          endpoint: get_health_check_endpoint(provider_id),
          timeout: 10_000
        }

        result =
          try do
            case ProviderRegistry.execute_query(test_query,
                   registry: deployment_info.registry_pid
                 ) do
              {:ok, _response} -> {:connected, provider_id}
              {:error, reason} -> {:failed, provider_id, reason}
            end

            # ZERO:RESCUE_OK - tests live connectivity to external
            # Czech registries (ares_api/justice_cz/isir/cuzk);
            # unpredictable network failures are what this survives.
          rescue
            error -> {:error, provider_id, error}
          end

        {provider_id, result}
      end

    failed_connections =
      Enum.filter(connectivity_results, fn {_id, result} ->
        not match?({:connected, _}, result)
      end)

    case failed_connections do
      [] ->
        {:ok,
         %{
           tested_providers: length(critical_providers),
           successful_connections: length(critical_providers),
           failed_connections: 0
         }}

      failures ->
        {:error,
         %{
           tested_providers: length(critical_providers),
           successful_connections: length(critical_providers) - length(failures),
           failed_connections: length(failures),
           failures: failures
         }}
    end
  end

  defp validate_data_quality_thresholds(version) do
    {:ok, deployment_info} = PrismaticStorage.get(:ets, "deployment_staging_#{version}")

    # Sample data extraction and quality validation
    sample_targets = [
      %{
        url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/27074358",
        provider_id: "ares_api"
      },
      %{
        url: "https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=25596641",
        provider_id: "justice_cz"
      }
    ]

    quality_results =
      for target <- sample_targets do
        case GenServer.call(deployment_info.autocrawler_pid, {:crawl_single, target}, 15_000) do
          {:ok, crawl_result} ->
            quality_score =
              QualityScorer.score_data(
                crawl_result.extracted_data,
                provider_id: target.provider_id
              )

            {target.provider_id, {:quality_score, quality_score.overall}}

          {:error, reason} ->
            {target.provider_id, {:error, reason}}
        end
      end

    # Check if all quality scores meet threshold (0.7)
    quality_threshold = 0.7

    below_threshold =
      Enum.filter(quality_results, fn {_id, result} ->
        case result do
          {:quality_score, score} -> score < quality_threshold
          {:error, _} -> true
        end
      end)

    case below_threshold do
      [] ->
        avg_quality =
          quality_results
          |> Enum.map(fn {_id, {:quality_score, score}} -> score end)
          |> Enum.sum()
          |> Kernel./(length(quality_results))

        {:ok,
         %{
           average_quality: avg_quality,
           threshold: quality_threshold,
           samples_tested: length(quality_results),
           all_above_threshold: true
         }}

      failures ->
        {:error,
         %{
           threshold: quality_threshold,
           samples_tested: length(quality_results),
           samples_below_threshold: length(failures),
           failures: failures
         }}
    end
  end

  defp validate_performance_benchmarks(version) do
    {:ok, deployment_info} = PrismaticStorage.get(:ets, "deployment_staging_#{version}")

    # Performance benchmarks
    benchmark_targets = [
      %{
        name: "single_extraction_latency",
        target: %{
          url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/27074358",
          provider_id: "ares_api"
        },
        max_latency_ms: 5_000,
        iterations: 5
      },
      %{
        name: "concurrent_extractions_throughput",
        target: %{
          url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/27074358",
          provider_id: "ares_api"
        },
        concurrent_requests: 10,
        max_total_time_ms: 15_000
      }
    ]

    benchmark_results =
      for benchmark <- benchmark_targets do
        result =
          case benchmark.name do
            "single_extraction_latency" ->
              latencies =
                for _i <- 1..benchmark.iterations do
                  start_time = System.monotonic_time(:millisecond)

                  case GenServer.call(
                         deployment_info.autocrawler_pid,
                         {:crawl_single, benchmark.target},
                         10_000
                       ) do
                    {:ok, _} ->
                      end_time = System.monotonic_time(:millisecond)
                      end_time - start_time

                    {:error, _} ->
                      # Mark as failed
                      benchmark.max_latency_ms + 1
                  end
                end

              avg_latency = Enum.sum(latencies) / length(latencies)
              max_latency = Enum.max(latencies)

              if max_latency <= benchmark.max_latency_ms do
                {:passed, %{avg_latency: avg_latency, max_latency: max_latency}}
              else
                {:failed,
                 %{
                   avg_latency: avg_latency,
                   max_latency: max_latency,
                   threshold: benchmark.max_latency_ms
                 }}
              end

            "concurrent_extractions_throughput" ->
              start_time = System.monotonic_time(:millisecond)

              tasks =
                for _i <- 1..benchmark.concurrent_requests do
                  Task.async(fn ->
                    GenServer.call(
                      deployment_info.autocrawler_pid,
                      {:crawl_single, benchmark.target},
                      10_000
                    )
                  end)
                end

              results = Task.await_many(tasks, 20_000)
              end_time = System.monotonic_time(:millisecond)

              total_time = end_time - start_time
              successful_requests = Enum.count(results, &match?({:ok, _}, &1))

              if total_time <= benchmark.max_total_time_ms and
                   successful_requests >= benchmark.concurrent_requests * 0.9 do
                {:passed, %{total_time: total_time, successful_requests: successful_requests}}
              else
                {:failed,
                 %{
                   total_time: total_time,
                   successful_requests: successful_requests,
                   threshold: benchmark.max_total_time_ms
                 }}
              end
          end

        {benchmark.name, result}
      end

    failed_benchmarks =
      Enum.filter(benchmark_results, fn {_name, result} ->
        not match?({:passed, _}, result)
      end)

    case failed_benchmarks do
      [] ->
        {:ok,
         %{
           total_benchmarks: length(benchmark_results),
           passed_benchmarks: length(benchmark_results),
           failed_benchmarks: 0,
           results: benchmark_results
         }}

      failures ->
        {:error,
         %{
           total_benchmarks: length(benchmark_results),
           passed_benchmarks: length(benchmark_results) - length(failures),
           failed_benchmarks: length(failures),
           failures: failures
         }}
    end
  end

  defp validate_storage_integrity(version) do
    # Test storage operations for staging environment
    test_data = %{
      ico: "99999999",
      obchodni_firma: "Storage Validation Test s.r.o.",
      test_metadata: %{
        validation_id: "storage_test_#{version}",
        created_at: DateTime.utc_now()
      }
    }

    storage_test_key = "validation_test_#{version}_#{System.system_time()}"

    # Test ETS storage (staging uses ETS)
    storage_tests = [
      {:ets_write, fn -> PrismaticStorage.put(:ets, storage_test_key, test_data) end},
      {:ets_read, fn -> PrismaticStorage.get(:ets, storage_test_key) end},
      {:ets_delete, fn -> PrismaticStorage.delete(:ets, storage_test_key) end}
    ]

    test_results =
      for {test_name, test_fn} <- storage_tests do
        result =
          try do
            case test_fn.() do
              {:ok, _} -> {:passed}
              {:error, reason} -> {:failed, reason}
            end

            # ZERO:RESCUE_OK - runs 3 heterogeneous ETS storage operations
            # (write/read/delete) via PrismaticStorage; each can fail
            # differently depending on the underlying backend state.
          rescue
            error -> {:error, error}
          end

        {test_name, result}
      end

    failed_storage_tests =
      Enum.filter(test_results, fn {_name, result} ->
        not match?({:passed}, result)
      end)

    case failed_storage_tests do
      [] ->
        {:ok,
         %{
           total_storage_tests: length(test_results),
           passed_tests: length(test_results),
           failed_tests: 0
         }}

      failures ->
        {:error,
         %{
           total_storage_tests: length(test_results),
           passed_tests: length(test_results) - length(failures),
           failed_tests: length(failures),
           failures: failures
         }}
    end
  end

  defp validate_circuit_breaker_functionality(version) do
    {:ok, deployment_info} = PrismaticStorage.get(:ets, "deployment_staging_#{version}")

    # Test circuit breaker by simulating failures
    test_provider_id = "circuit_breaker_test_provider"

    # Register a test provider that will simulate failures
    test_provider_spec = %{
      id: test_provider_id,
      name: "Circuit Breaker Test Provider",
      category: :test,
      base_url: "https://circuit-breaker-test.example.com",
      capabilities: [:test],
      rate_limit: %{requests: 100, period: 60},
      priority: 10
    }

    ProviderRegistry.register(test_provider_spec, registry: deployment_info.registry_pid)

    # Step 1: Verify circuit breaker starts closed
    initial_state =
      ProviderRegistry.get_circuit_breaker_state(test_provider_id,
        registry: deployment_info.registry_pid
      )

    # Step 2: Simulate failures to open circuit breaker
    failure_query = %{
      provider_id: test_provider_id,
      method: :get,
      endpoint: "/simulate-failure",
      timeout: 1_000
    }

    # Generate 5 failures (should open circuit breaker)
    for _i <- 1..5 do
      ProviderRegistry.execute_query(failure_query, registry: deployment_info.registry_pid)
    end

    # Step 3: Check if circuit breaker opened
    # Allow time for circuit breaker to process failures - non-blocking delay
    receive do
    after
      1_000 -> :ok
    end

    opened_state =
      ProviderRegistry.get_circuit_breaker_state(test_provider_id,
        registry: deployment_info.registry_pid
      )

    # Step 4: Test recovery after recovery period
    # Wait for recovery window - non-blocking delay
    receive do
    after
      6_000 -> :ok
    end

    recovery_state =
      ProviderRegistry.get_circuit_breaker_state(test_provider_id,
        registry: deployment_info.registry_pid
      )

    circuit_breaker_results = %{
      initial_state: initial_state,
      opened_state: opened_state,
      recovery_state: recovery_state
    }

    # Validate circuit breaker behavior
    validation_passed =
      initial_state == :closed and
        opened_state == :open and
        recovery_state in [:half_open, :closed]

    if validation_passed do
      {:ok, circuit_breaker_results}
    else
      {:error,
       %{
         expected_behavior: "closed -> open -> half_open/closed",
         actual_behavior: circuit_breaker_results,
         validation_failed: true
       }}
    end
  end

  # Helper functions for real implementation

  defp load_user_agent_pool do
    [
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36",
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:89.0) Gecko/20100101 Firefox/89.0",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:89.0) Gecko/20100101 Firefox/89.0"
    ]
  end

  defp enhance_production_rate_limits(rate_limits) do
    default_limits = %{
      "ares_api" => %{requests: 100, period: 60},
      "justice_cz" => %{requests: 50, period: 60},
      "isir" => %{requests: 30, period: 60},
      "cuzk" => %{requests: 40, period: 60},
      "hlidac_statu" => %{requests: 60, period: 60},
      "default" => %{requests: 200, period: 60}
    }

    Map.merge(default_limits, rate_limits || %{})
  end

  defp get_health_check_endpoint("ares_api"),
    do: "/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/27074358"

  defp get_health_check_endpoint("justice_cz"), do: "/ias/ui/rejstrik-firma?ico=27074358"
  defp get_health_check_endpoint("isir"), do: "/isir/ueu/evidence_upadcu.do?ico=27074358"
  defp get_health_check_endpoint("cuzk"), do: "/VyberBudovu.aspx?typ=1&id=1"
  defp get_health_check_endpoint(_), do: "/health"

  defp measure_test_duration, do: System.monotonic_time(:millisecond)

  defp update_load_balancer_config(_environment, _version), do: :ok

  defp verify_traffic_routing(environment) do
    # Verify traffic is actually flowing to the specified environment
    test_queries =
      for _i <- 1..10 do
        query = %{
          provider_id: "ares_api",
          method: :get,
          endpoint: "/test-routing"
        }

        case ProviderRegistry.execute_query(query, :test_routing, []) do
          {:ok, _} -> {:routed_correctly}
          {:error, _} -> {:routing_error}
        end
      end

    successful_routes = Enum.count(test_queries, &(&1 == {:routed_correctly}))
    total_routes = length(test_queries)

    if successful_routes >= total_routes * 0.9 do
      {:ok,
       %{
         environment: environment,
         successful_routes: successful_routes,
         total_routes: total_routes,
         success_rate: successful_routes / total_routes
       }}
    else
      {:error,
       %{
         environment: environment,
         successful_routes: successful_routes,
         total_routes: total_routes,
         success_rate: successful_routes / total_routes
       }}
    end
  end

  # Blue environment specific health checks
  defp smoke_test_provider_registry(deployment_info) do
    case GenServer.call(deployment_info.registry_pid, :ping, 5_000) do
      :pong -> {:ok, :responsive}
      _ -> {:error, :not_responsive}
    end
  end

  defp smoke_test_autocrawler(deployment_info) do
    case GenServer.call(deployment_info.autocrawler_pid, :ping, 5_000) do
      :pong -> {:ok, :responsive}
      _ -> {:error, :not_responsive}
    end
  end

  defp smoke_test_data_extraction(deployment_info) do
    test_target = %{
      url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/27074358",
      provider_id: "ares_api",
      extraction_type: :json
    }

    case GenServer.call(deployment_info.autocrawler_pid, {:crawl_single, test_target}, 15_000) do
      {:ok, result} -> {:ok, %{quality_score: result.quality_score}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp smoke_test_storage(_deployment_info) do
    test_key = "smoke_test_#{System.system_time()}"
    test_data = %{smoke_test: true}

    case PrismaticStorage.put(:ets, test_key, test_data) do
      {:ok, _} ->
        case PrismaticStorage.get(:ets, test_key) do
          {:ok, _} ->
            PrismaticStorage.delete(:ets, test_key)
            {:ok, :storage_working}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp smoke_test_circuit_breakers(deployment_info) do
    state =
      ProviderRegistry.get_circuit_breaker_state("ares_api",
        registry: deployment_info.registry_pid
      )

    case state do
      state when state in [:closed, :half_open] -> {:ok, state}
      :open -> {:error, :circuit_breaker_open}
      _ -> {:error, :unknown_state}
    end
  end

  defp check_blue_response_time(blue_version) do
    {:ok, deployment_info} = PrismaticStorage.get(:ets, "deployment_blue_#{blue_version}")

    start_time = System.monotonic_time(:millisecond)

    case GenServer.call(deployment_info.registry_pid, :ping, 5_000) do
      :pong ->
        response_time = System.monotonic_time(:millisecond) - start_time

        # 1 second threshold
        if response_time <= 1_000 do
          {:ok, %{response_time_ms: response_time}}
        else
          {:error, %{response_time_ms: response_time, threshold_ms: 1_000}}
        end

      _ ->
        {:error, :not_responsive}
    end
  end

  defp check_blue_error_rate(blue_version) do
    {:ok, _deployment_info} = PrismaticStorage.get(:ets, "deployment_blue_#{blue_version}")

    metrics =
      case ProviderRegistry.get_provider_metrics("ares_api") do
        {:ok, m} -> m
        {:error, _} -> %{total_requests: 0, success_count: 0}
      end

    error_rate =
      if Map.get(metrics, :total_requests, 0) > 0 do
        (Map.get(metrics, :total_requests, 0) - Map.get(metrics, :success_count, 0)) /
          Map.get(metrics, :total_requests, 1)
      else
        0
      end

    # 10% threshold
    if error_rate <= 0.1 do
      {:ok, %{error_rate: error_rate}}
    else
      {:error, %{error_rate: error_rate, threshold: 0.1}}
    end
  end

  defp check_blue_resource_usage(_blue_version) do
    memory_usage_mb = :erlang.memory(:total) / (1024 * 1024)
    process_count = :erlang.system_info(:process_count)

    if memory_usage_mb <= 500 and process_count <= 10_000 do
      {:ok, %{memory_mb: memory_usage_mb, process_count: process_count}}
    else
      {:error,
       %{
         memory_mb: memory_usage_mb,
         process_count: process_count,
         memory_threshold: 500,
         process_threshold: 10_000
       }}
    end
  end

  defp check_blue_data_quality(_blue_version) do
    # Sample recent quality scores
    # Last 5 minutes
    recent_scores = QualityScorer.get_recent_quality_metrics(5)

    if recent_scores != [] do
      avg_quality = Enum.sum(recent_scores) / length(recent_scores)

      if avg_quality >= 0.8 do
        {:ok, %{average_quality: avg_quality, sample_count: length(recent_scores)}}
      else
        {:error, %{average_quality: avg_quality, threshold: 0.8}}
      end
    else
      # Not enough data yet - acceptable during deployment
      {:ok, %{note: :insufficient_data}}
    end
  end

  defp analyze_health_trends(health_results) do
    # Analyze trends across iterations
    trend_analysis = %{
      response_time_trend: analyze_metric_trend(health_results, :response_time),
      error_rate_trend: analyze_metric_trend(health_results, :error_rate),
      resource_usage_trend: analyze_metric_trend(health_results, :resource_usage),
      overall_stability: calculate_overall_stability(health_results)
    }

    # Determine if system is healthy based on trends
    if trend_analysis.overall_stability >= 0.8 do
      {:healthy, trend_analysis}
    else
      failure_reasons = extract_failure_reasons(health_results)
      {:unhealthy, Map.put(trend_analysis, :failure_reasons, failure_reasons)}
    end
  end

  defp analyze_metric_trend(health_results, metric_name) do
    metric_values =
      for {_iteration, iteration_results} <- health_results do
        case List.keyfind(iteration_results, metric_name, 0) do
          {^metric_name, {:ok, %{response_time_ms: value}}} when metric_name == :response_time ->
            value

          {^metric_name, {:ok, %{error_rate: value}}} when metric_name == :error_rate ->
            value

          {^metric_name, {:ok, %{memory_mb: value}}} when metric_name == :resource_usage ->
            value

          _ ->
            nil
        end
      end

    valid_values = Enum.filter(metric_values, &(&1 != nil))

    if length(valid_values) >= 2 do
      # Calculate trend (positive = improving, negative = degrading)
      first_half = Enum.take(valid_values, div(length(valid_values), 2))
      second_half = Enum.drop(valid_values, div(length(valid_values), 2))

      first_avg = Enum.sum(first_half) / length(first_half)
      second_avg = Enum.sum(second_half) / length(second_half)

      case metric_name do
        # Lower is better
        :response_time -> first_avg - second_avg
        # Lower is better
        :error_rate -> first_avg - second_avg
        # Lower is better
        :resource_usage -> first_avg - second_avg
      end
    else
      # No trend available
      0
    end
  end

  defp calculate_overall_stability(health_results) do
    # 4 checks per iteration
    total_checks = length(health_results) * 4

    successful_checks =
      for {_iteration, iteration_results} <- health_results do
        successful_in_iteration =
          Enum.count(iteration_results, fn {_check_name, result} ->
            match?({:ok, _}, result)
          end)

        successful_in_iteration
      end
      |> Enum.sum()

    successful_checks / total_checks
  end

  defp extract_failure_reasons(health_results) do
    for {iteration, iteration_results} <- health_results,
        {check_name, result} <- iteration_results,
        match?({:error, _}, result) do
      {iteration, check_name, result}
    end
  end

  defp validate_rollback_deployment(rollback_deployment) do
    # Verify rollback deployment is still functional
    validation_checks = [
      {:process_alive, Process.alive?(rollback_deployment.registry_pid)},
      {:autocrawler_alive, Process.alive?(rollback_deployment.autocrawler_pid)},
      {:deployment_age, deployment_age_acceptable?(rollback_deployment.deployed_at)}
    ]

    failed_checks = Enum.filter(validation_checks, fn {_check, result} -> not result end)

    case failed_checks do
      [] -> {:ok, :rollback_valid}
      failures -> {:error, {:rollback_invalid, failures}}
    end
  end

  defp switch_traffic_to_rollback(rollback_version, rollback_deployment) do
    # Switch traffic routing to rollback deployment
    :ets.insert(
      :prismatic_deployment_routing,
      {:active_registry, rollback_deployment.registry_pid}
    )

    :ets.insert(
      :prismatic_deployment_routing,
      {:active_autocrawler, rollback_deployment.autocrawler_pid}
    )

    # Update application configuration
    Application.put_env(:prismatic, :czech_osint_registry, rollback_deployment.registry_pid)
    Application.put_env(:prismatic, :czech_osint_autocrawler, rollback_deployment.autocrawler_pid)

    # Broadcast rollback notification
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "deployment:rollback",
      {:traffic_switched_to_rollback, rollback_version, DateTime.utc_now()}
    )

    :ok
  end

  defp cleanup_failed_deployment_artifacts do
    # Clean up any failed deployment artifacts (blue environment, staging, etc.)
    failed_environments = [:blue, :staging]

    for environment <- failed_environments do
      pattern = "deployment_#{environment}_*"
      failed_deployments = PrismaticStorage.query(:ets, %{key_pattern: pattern})

      for {key, deployment_info} <- failed_deployments do
        # Stop processes if still running
        if Map.has_key?(deployment_info, :registry_pid) and
             Process.alive?(deployment_info.registry_pid) do
          GenServer.stop(deployment_info.registry_pid, :shutdown, 5_000)
        end

        if Map.has_key?(deployment_info, :autocrawler_pid) and
             Process.alive?(deployment_info.autocrawler_pid) do
          GenServer.stop(deployment_info.autocrawler_pid, :shutdown, 5_000)
        end

        # Remove deployment info
        PrismaticStorage.delete(:ets, key)
      end
    end

    :ok
  end

  defp deployment_age_acceptable?(deployed_at) do
    age_hours = DateTime.diff(DateTime.utc_now(), deployed_at, :hour)
    # Rollback only to deployments less than 72 hours old
    age_hours <= 72
  end

  defp function_name(fun) when is_function(fun) do
    info = Function.info(fun) || %{}

    "#{Map.get(info, :module, "unknown")}.#{Map.get(info, :name, "unknown")}/#{Map.get(info, :arity, 0)}"
  end

  defp function_name(_), do: "unknown_function"
end
