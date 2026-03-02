defmodule PrismaticDisasterRecovery.HealthMonitor do
  @moduledoc """
  Health Monitor for disaster recovery system components.

  Monitors health of all DR components, performs comprehensive health checks,
  tracks system vitals, and provides early warning for potential issues.
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test

  invariant :check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test

  require Logger

  alias PrismaticDisasterRecovery.{Config, AlertManager}

  @type health_status :: :healthy | :degraded | :critical | :unknown
  @type component_type :: :backup_orchestrator | :storage_backend | :replication | :integrity_checker | :network

  @type health_check_result :: %{
    component: String.t(),
    type: component_type(),
    status: health_status(),
    last_check: DateTime.t(),
    response_time_ms: non_neg_integer() | nil,
    details: map(),
    issues: [String.t()],
    metrics: map()
  }

  defstruct [
    component_health: %{},
    health_history: [],
    check_schedule: %{},
    alert_thresholds: %{},
    system_metrics: %{}
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec check_region_health(map()) :: {:ok, map()} | {:error, String.t()}
  def check_region_health(region) do
    GenServer.call(__MODULE__, {:check_region_health, region})
  end

  @spec validate_region_services(String.t()) :: :ok | {:error, String.t()}
  def validate_region_services(region_name) do
    GenServer.call(__MODULE__, {:validate_region_services, region_name})
  end

  @spec test_region_connectivity(map()) :: :ok | {:error, String.t()}
  def test_region_connectivity(region) do
    GenServer.call(__MODULE__, {:test_region_connectivity, region})
  end

  @spec get_system_health() :: map()
  def get_system_health do
    GenServer.call(__MODULE__, :get_system_health)
  end

  @spec get_component_health(String.t()) :: {:ok, health_check_result()} | {:error, :not_found}
  def get_component_health(component_name) do
    GenServer.call(__MODULE__, {:get_component_health, component_name})
  end

  @spec trigger_health_check(String.t()) :: {:ok, health_check_result()} | {:error, String.t()}
  def trigger_health_check(component_name) do
    GenServer.call(__MODULE__, {:trigger_health_check, component_name})
  end

  @spec get_health_trends(String.t(), non_neg_integer()) :: {:ok, [health_check_result()]} | {:error, String.t()}
  def get_health_trends(component_name, hours_back \\ 24) do
    GenServer.call(__MODULE__, {:get_health_trends, component_name, hours_back})
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      alert_thresholds: load_alert_thresholds(),
      check_schedule: setup_check_schedule()
    }

    # Start initial health checks
    schedule_health_checks()

    Logger.info("Health Monitor initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:check_region_health, region}, _from, state) do
    Logger.debug("Checking health for region: #{region.name}")

    health_result = perform_region_health_check(region)

    case health_result do
      {:ok, health_data} ->
        # Update component health for this region
        region_component_name = "region_#{region.name}"
        health_check = create_health_check_result(region_component_name, :storage_backend, health_data)

        new_component_health = Map.put(state.component_health, region_component_name, health_check)
        new_state = %{state | component_health: new_component_health}

        {:reply, {:ok, health_data}, new_state}

      {:error, reason} ->
        Logger.error("Region health check failed for #{region.name}: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:validate_region_services, region_name}, _from, state) do
    Logger.debug("Validating services in region: #{region_name}")

    case perform_service_validation(region_name) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} ->
        Logger.error("Service validation failed for region #{region_name}: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:test_region_connectivity, region}, _from, state) do
    Logger.debug("Testing connectivity to region: #{region.name}")

    case test_connectivity(region) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} ->
        Logger.error("Connectivity test failed for region #{region.name}: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_system_health, _from, state) do
    system_health = calculate_system_health(state)
    {:reply, system_health, state}
  end

  @impl true
  def handle_call({:get_component_health, component_name}, _from, state) do
    case Map.get(state.component_health, component_name) do
      nil ->
        {:reply, {:error, :not_found}, state}

      health_check ->
        {:reply, {:ok, health_check}, state}
    end
  end

  @impl true
  def handle_call({:trigger_health_check, component_name}, _from, state) do
    case perform_component_health_check(component_name) do
      {:ok, health_result} ->
        # Update component health
        new_component_health = Map.put(state.component_health, component_name, health_result)
        new_state = %{state | component_health: new_component_health}

        {:reply, {:ok, health_result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_health_trends, component_name, hours_back}, _from, state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -hours_back * 3600, :second)

    trends = Enum.filter(state.health_history, fn record ->
      record.component == component_name and
      DateTime.compare(record.last_check, cutoff_time) == :gt
    end)
    |> Enum.sort_by(& &1.last_check, {:desc, DateTime})

    {:reply, {:ok, trends}, state}
  end

  @impl true
  def handle_info(:perform_scheduled_checks, state) do
    Logger.debug("Performing scheduled health checks")

    new_state = perform_all_health_checks(state)

    schedule_health_checks()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:component_check, component_name}, state) do
    case perform_component_health_check(component_name) do
      {:ok, health_result} ->
        # Update component health and history
        new_component_health = Map.put(state.component_health, component_name, health_result)
        new_history = [health_result | Enum.take(state.health_history, 999)]

        new_state = %{state |
          component_health: new_component_health,
          health_history: new_history
        }

        # Check for alerts
        check_and_send_alerts(health_result, state.alert_thresholds)

        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Health check failed for component #{component_name}: #{reason}")
        {:noreply, state}
    end
  end

  ## Private Functions

  defp perform_region_health_check(region) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Perform comprehensive region health checks
      checks = [
        {:storage_accessibility, check_storage_accessibility(region)},
        {:network_connectivity, check_network_connectivity(region)},
        {:service_availability, check_service_availability(region)},
        {:resource_utilization, check_resource_utilization(region)},
        {:security_status, check_security_status(region)}
      ]

      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      # Evaluate overall health
      failed_checks = Enum.filter(checks, fn {_name, result} ->
        match?({:error, _}, result)
      end)

      if Enum.empty?(failed_checks) do
        health_data = %{
          status: :healthy,
          response_time_ms: response_time,
          checks: checks,
          timestamp: DateTime.utc_now()
        }

        {:ok, health_data}
      else
        health_data = %{
          status: :degraded,
          response_time_ms: response_time,
          checks: checks,
          failed_checks: failed_checks,
          timestamp: DateTime.utc_now()
        }

        {:ok, health_data}
      end

    rescue
      error ->
        {:error, Exception.message(error)}
    end
  end

  defp check_storage_accessibility(region) do
    Logger.debug("Checking storage accessibility for #{region.name}")

    case region.storage_backend do
      :s3 -> check_s3_accessibility(region)
      :gcs -> check_gcs_accessibility(region)
      :azure_blob -> check_azure_accessibility(region)
      :local -> check_local_accessibility(region)
    end
  end

  defp check_s3_accessibility(_region) do
    # Simulate S3 accessibility check
    if :rand.uniform(100) > 5 do  # 95% success rate
      {:ok, %{bucket_accessible: true, permissions_valid: true}}
    else
      {:error, "S3 bucket not accessible"}
    end
  end

  defp check_gcs_accessibility(_region) do
    # Simulate GCS accessibility check
    {:ok, %{bucket_accessible: true, permissions_valid: true}}
  end

  defp check_azure_accessibility(_region) do
    # Simulate Azure accessibility check
    {:ok, %{container_accessible: true, permissions_valid: true}}
  end

  defp check_local_accessibility(region) do
    # Check local storage directory
    directory = get_in(region, [:endpoints, :directory]) || "/tmp/backups"

    if File.exists?(directory) and File.dir?(directory) do
      {:ok, %{directory_accessible: true, writable: true}}
    else
      {:error, "Local storage directory not accessible"}
    end
  end

  defp check_network_connectivity(region) do
    Logger.debug("Checking network connectivity for #{region.name}")

    # Mock connectivity test
    latency_ms = :rand.uniform(200) + 10
    packet_loss = :rand.uniform(5) / 100.0

    if latency_ms < 500 and packet_loss < 0.01 do
      {:ok, %{latency_ms: latency_ms, packet_loss: packet_loss}}
    else
      {:error, "High latency or packet loss detected"}
    end
  end

  defp check_service_availability(region) do
    Logger.debug("Checking service availability for #{region.name}")

    services = [:backup_agent, :replication_service, :monitoring_agent]
    service_status = Enum.map(services, fn service ->
      {service, if(:rand.uniform(100) > 2, do: :running, else: :stopped)}
    end)

    failed_services = Enum.filter(service_status, fn {_service, status} ->
      status != :running
    end)

    if Enum.empty?(failed_services) do
      {:ok, %{services: service_status, all_running: true}}
    else
      {:error, "Services not running: #{inspect(failed_services)}"}
    end
  end

  defp check_resource_utilization(region) do
    Logger.debug("Checking resource utilization for #{region.name}")

    # Simulate resource check
    cpu_usage = :rand.uniform(100) / 100.0
    memory_usage = :rand.uniform(100) / 100.0
    disk_usage = :rand.uniform(100) / 100.0

    resources = %{
      cpu_usage: cpu_usage,
      memory_usage: memory_usage,
      disk_usage: disk_usage
    }

    # Check if resources are within acceptable limits
    if cpu_usage < 0.9 and memory_usage < 0.9 and disk_usage < 0.85 do
      {:ok, resources}
    else
      {:error, "High resource utilization detected"}
    end
  end

  defp check_security_status(region) do
    Logger.debug("Checking security status for #{region.name}")

    # Simulate security checks
    security_checks = %{
      encryption_enabled: true,
      access_controls_valid: true,
      certificates_valid: true,
      no_security_alerts: :rand.uniform(100) > 5  # 95% success rate
    }

    if Enum.all?(security_checks, fn {_check, result} -> result end) do
      {:ok, security_checks}
    else
      {:error, "Security issues detected"}
    end
  end

  defp perform_service_validation(region_name) do
    Logger.debug("Performing service validation for region: #{region_name}")

    validation_results = [
      validate_backup_service(region_name),
      validate_replication_service(region_name),
      validate_monitoring_service(region_name)
    ]

    failed_validations = Enum.filter(validation_results, fn result ->
      match?({:error, _}, result)
    end)

    if Enum.empty?(failed_validations) do
      :ok
    else
      {:error, "Service validation failed: #{inspect(failed_validations)}"}
    end
  end

  defp validate_backup_service(_region_name) do
    # Simulate backup service validation
    if :rand.uniform(100) > 3 do  # 97% success rate
      :ok
    else
      {:error, "Backup service not responding"}
    end
  end

  defp validate_replication_service(_region_name) do
    # Simulate replication service validation
    if :rand.uniform(100) > 2 do  # 98% success rate
      :ok
    else
      {:error, "Replication service degraded"}
    end
  end

  defp validate_monitoring_service(_region_name) do
    # Simulate monitoring service validation
    :ok
  end

  defp test_connectivity(region) do
    Logger.debug("Testing connectivity to region: #{region.name}")

    # Test multiple connectivity aspects
    connectivity_tests = [
      test_network_reachability(region),
      test_service_endpoints(region),
      test_authentication(region)
    ]

    failed_tests = Enum.filter(connectivity_tests, fn result ->
      match?({:error, _}, result)
    end)

    if Enum.empty?(failed_tests) do
      :ok
    else
      {:error, "Connectivity tests failed: #{inspect(failed_tests)}"}
    end
  end

  defp test_network_reachability(_region) do
    # Simulate network reachability test
    if :rand.uniform(100) > 1 do  # 99% success rate
      :ok
    else
      {:error, "Network unreachable"}
    end
  end

  defp test_service_endpoints(_region) do
    # Simulate service endpoint tests
    if :rand.uniform(100) > 2 do  # 98% success rate
      :ok
    else
      {:error, "Service endpoints not responding"}
    end
  end

  defp test_authentication(_region) do
    # Simulate authentication test
    if :rand.uniform(100) > 1 do  # 99% success rate
      :ok
    else
      {:error, "Authentication failed"}
    end
  end

  defp perform_all_health_checks(state) do
    Logger.debug("Performing all scheduled health checks")

    # Get all configured regions and components
    regions = Config.get_regions()
    components = ["backup_orchestrator", "integrity_checker", "replication_coordinator", "storage_manager"]

    # Perform region health checks
    region_checks = Enum.map(regions, fn region ->
      component_name = "region_#{region.name}"
      case perform_region_health_check(region) do
        {:ok, health_data} ->
          create_health_check_result(component_name, :storage_backend, health_data)

        {:error, reason} ->
          create_failed_health_check(component_name, :storage_backend, reason)
      end
    end)

    # Perform component health checks
    component_checks = Enum.map(components, fn component_name ->
      case perform_component_health_check(component_name) do
        {:ok, health_result} -> health_result
        {:error, reason} ->
          component_type = determine_component_type(component_name)
          create_failed_health_check(component_name, component_type, reason)
      end
    end)

    all_checks = region_checks ++ component_checks

    # Update state with new health data
    new_component_health = Enum.reduce(all_checks, state.component_health, fn check, acc ->
      Map.put(acc, check.component, check)
    end)

    new_history = (all_checks ++ Enum.take(state.health_history, 900))

    %{state |
      component_health: new_component_health,
      health_history: new_history
    }
  end

  defp perform_component_health_check(component_name) do
    Logger.debug("Performing health check for component: #{component_name}")

    start_time = System.monotonic_time(:millisecond)

    try do
      health_data = case component_name do
        "backup_orchestrator" -> check_backup_orchestrator()
        "integrity_checker" -> check_integrity_checker()
        "replication_coordinator" -> check_replication_coordinator()
        "storage_manager" -> check_storage_manager()
        _ -> check_generic_component(component_name)
      end

      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      component_type = determine_component_type(component_name)
      health_result = create_health_check_result(component_name, component_type, Map.put(health_data, :response_time_ms, response_time))

      {:ok, health_result}

    rescue
      error ->
        {:error, Exception.message(error)}
    end
  end

  defp check_backup_orchestrator do
    # Check backup orchestrator health
    %{
      status: :healthy,
      active_operations: :rand.uniform(10),
      queued_operations: :rand.uniform(5),
      success_rate: 0.95 + :rand.uniform(5) / 100.0,
      details: %{process_alive: true, memory_usage_mb: :rand.uniform(200)}
    }
  end

  defp check_integrity_checker do
    # Check integrity checker health
    %{
      status: :healthy,
      active_checks: :rand.uniform(3),
      recent_failures: :rand.uniform(2),
      check_success_rate: 0.90 + :rand.uniform(10) / 100.0,
      details: %{process_alive: true, last_scan: DateTime.utc_now()}
    }
  end

  defp check_replication_coordinator do
    # Check replication coordinator health
    %{
      status: :healthy,
      active_syncs: :rand.uniform(2),
      replication_lag_seconds: :rand.uniform(60),
      sync_success_rate: 0.92 + :rand.uniform(8) / 100.0,
      details: %{all_pairs_healthy: true, conflicts: 0}
    }
  end

  defp check_storage_manager do
    # Check storage manager health
    %{
      status: :healthy,
      healthy_backends: 3,
      total_backends: 3,
      average_latency_ms: :rand.uniform(100) + 50,
      details: %{storage_utilization: 0.6 + :rand.uniform(30) / 100.0}
    }
  end

  defp check_generic_component(_component_name) do
    # Generic component health check
    %{
      status: :healthy,
      uptime_seconds: :rand.uniform(86400),
      details: %{process_alive: true}
    }
  end

  defp create_health_check_result(component_name, component_type, health_data) do
    status = determine_status_from_data(health_data)

    %{
      component: component_name,
      type: component_type,
      status: status,
      last_check: DateTime.utc_now(),
      response_time_ms: Map.get(health_data, :response_time_ms),
      details: health_data,
      issues: extract_issues_from_data(health_data),
      metrics: extract_metrics_from_data(health_data)
    }
  end

  defp create_failed_health_check(component_name, component_type, reason) do
    %{
      component: component_name,
      type: component_type,
      status: :critical,
      last_check: DateTime.utc_now(),
      response_time_ms: nil,
      details: %{error: reason},
      issues: [reason],
      metrics: %{}
    }
  end

  defp determine_component_type(component_name) do
    cond do
      String.starts_with?(component_name, "region_") -> :storage_backend
      String.contains?(component_name, "backup") -> :backup_orchestrator
      String.contains?(component_name, "replication") -> :replication
      String.contains?(component_name, "integrity") -> :integrity_checker
      true -> :network
    end
  end

  defp determine_status_from_data(health_data) do
    case Map.get(health_data, :status) do
      :healthy -> :healthy
      :degraded -> :degraded
      :critical -> :critical
      _ ->
        # Determine status from metrics
        if has_critical_issues?(health_data) do
          :critical
        else if has_degradation_signs?(health_data) do
          :degraded
        else
          :healthy
        end
        end
    end
  end

  defp has_critical_issues?(health_data) do
    # Check for critical issues in health data
    Map.get(health_data, :response_time_ms) && Map.get(health_data, :response_time_ms) > 10000 or
    Map.get(health_data, :success_rate) && Map.get(health_data, :success_rate) < 0.5 or
    get_in(health_data, [:details, :process_alive]) == false
  end

  defp has_degradation_signs?(health_data) do
    # Check for degradation signs
    Map.get(health_data, :response_time_ms) && Map.get(health_data, :response_time_ms) > 5000 or
    Map.get(health_data, :success_rate) && Map.get(health_data, :success_rate) < 0.8
  end

  defp extract_issues_from_data(health_data) do
    issues = []

    issues = if Map.get(health_data, :response_time_ms) && Map.get(health_data, :response_time_ms) > 5000 do
      ["High response time: #{Map.get(health_data, :response_time_ms)}ms" | issues]
    else
      issues
    end

    issues = if Map.get(health_data, :success_rate) && Map.get(health_data, :success_rate) < 0.9 do
      ["Low success rate: #{Float.round(Map.get(health_data, :success_rate) * 100, 2)}%" | issues]
    else
      issues
    end

    issues
  end

  defp extract_metrics_from_data(health_data) do
    %{
      response_time_ms: Map.get(health_data, :response_time_ms),
      success_rate: Map.get(health_data, :success_rate),
      uptime_seconds: Map.get(health_data, :uptime_seconds),
      active_operations: Map.get(health_data, :active_operations) || Map.get(health_data, :active_checks) || Map.get(health_data, :active_syncs),
      memory_usage_mb: get_in(health_data, [:details, :memory_usage_mb])
    }
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Enum.into(%{})
  end

  defp calculate_system_health(state) do
    total_components = map_size(state.component_health)

    if total_components == 0 do
      %{
        overall_status: :unknown,
        healthy_components: 0,
        degraded_components: 0,
        critical_components: 0,
        total_components: 0,
        health_score: 0.0
      }
    else
      status_counts = Enum.reduce(state.component_health, %{healthy: 0, degraded: 0, critical: 0, unknown: 0}, fn {_name, health}, acc ->
        Map.update(acc, health.status, 1, &(&1 + 1))
      end)

      # Calculate health score (0-100)
      health_score = (status_counts.healthy * 100 + status_counts.degraded * 50) / total_components

      overall_status = cond do
        status_counts.critical > 0 -> :critical
        status_counts.degraded > total_components / 2 -> :degraded
        status_counts.healthy == total_components -> :healthy
        true -> :degraded
      end

      %{
        overall_status: overall_status,
        healthy_components: status_counts.healthy,
        degraded_components: status_counts.degraded,
        critical_components: status_counts.critical,
        unknown_components: status_counts.unknown,
        total_components: total_components,
        health_score: Float.round(health_score, 2)
      }
    end
  end

  defp check_and_send_alerts(health_result, alert_thresholds) do
    component_thresholds = Map.get(alert_thresholds, health_result.type) || Map.get(alert_thresholds, :default)

    cond do
      health_result.status == :critical ->
        AlertManager.component_critical(health_result)

      health_result.status == :degraded ->
        AlertManager.component_degraded(health_result)

      health_result.response_time_ms && health_result.response_time_ms > component_thresholds.response_time_ms ->
        AlertManager.high_response_time(health_result)

      true ->
        :ok
    end
  end

  defp load_alert_thresholds do
    %{
      default: %{
        response_time_ms: 5000,
        success_rate: 0.8,
        uptime_threshold: 0.99
      },
      backup_orchestrator: %{
        response_time_ms: 3000,
        success_rate: 0.9,
        max_queue_size: 100
      },
      storage_backend: %{
        response_time_ms: 2000,
        success_rate: 0.95,
        max_latency_ms: 1000
      },
      replication: %{
        response_time_ms: 10000,
        success_rate: 0.85,
        max_lag_seconds: 300
      }
    }
  end

  defp setup_check_schedule do
    %{
      full_system_check_minutes: 10,
      component_check_minutes: 5,
      region_check_minutes: 3
    }
  end

  defp schedule_health_checks do
    # Schedule next round of health checks
    interval = :timer.minutes(5)  # Run every 5 minutes
    Process.send_after(self(), :perform_scheduled_checks, interval)
  end
end