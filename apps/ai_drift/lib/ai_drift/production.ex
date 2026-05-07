defmodule AiDrift.Production do
  @moduledoc """
  Production Integration Architecture for AI Drift Advanced Calibration Laboratory.

  Enterprise-grade deployment architecture covering:
  - A/B Testing Framework with statistical significance
  - Hot-Swappable Configuration with zero-downtime updates
  - Real-Time Monitoring Dashboard with performance analytics
  - Performance Optimization with GPU acceleration
  - Seamless Integration with existing Prismatic platform

  ## Architecture Overview

  ```
  [Livebook Lab] ←→ [Parameter Optimizer] ←→ [Policy Manager]
          ↓                    ↓                     ↓
  [A/B Controller] ←→ [Hot Config Manager] ←→ [Monitoring Dashboard]
          ↓                    ↓                     ↓
  [AI Drift Pipeline] ←→ [Performance Monitor] ←→ [Compliance Engine]
  ```

  ## Performance Targets

  - **Decision Latency**: <100ms P95
  - **Parameter Update**: <10ms deployment time
  - **Monitoring Refresh**: <5s real-time dashboard
  - **A/B Evaluation**: <1s statistical assessment
  - **Load Capacity**: 1000+ decisions/second
  - **Reliability**: 99.9% uptime with automatic failover

  ## Quick Start

      # Start production services
      {:ok, _pid} = AiDrift.Production.start_link()

      # Deploy new policy configuration
      {:ok, deployment_id} = AiDrift.Production.deploy_policy(policy, %{
        rollout_strategy: :canary,
        traffic_split: {90, 10},  # 90% existing, 10% new
        success_threshold: 0.95,
        max_rollout_time: 300_000  # 5 minutes
      })

      # Monitor deployment
      {:ok, status} = AiDrift.Production.deployment_status(deployment_id)

      # Real-time A/B test results
      {:ok, results} = AiDrift.Production.ab_test_results(deployment_id)
  """

  use GenServer
  require Logger

  alias AiDrift.{Decision, Policy}
  alias AiDrift.Production.{
    ABTestingFramework,
    ConfigurationManager,
    MonitoringDashboard,
    PerformanceOptimizer
  }

  @enforce_keys [:config, :state]
  defstruct [
    :config,
    :state,
    active_deployments: %{},
    performance_cache: %{},
    monitoring_state: %{},
    telemetry_buffer: []
  ]

  @type t :: %__MODULE__{
    config: map(),
    state: atom(),
    active_deployments: map(),
    performance_cache: map(),
    monitoring_state: map(),
    telemetry_buffer: list()
  }

  @production_config %{
    decision_timeout: 100,  # ms
    parameter_update_timeout: 10,  # ms
    monitoring_refresh_rate: 5_000,  # ms
    ab_evaluation_timeout: 1_000,  # ms
    max_concurrent_decisions: 1_000,
    cache_ttl: 60_000,  # 1 minute
    telemetry_buffer_size: 1_000,
    performance_targets: %{
      decision_latency_p95: 100,
      parameter_update_time: 10,
      monitoring_refresh: 5_000,
      ab_evaluation: 1_000
    }
  }

  # GenServer API

  def start_link(opts \\ []) do
    config = Keyword.get(opts, :config, @production_config)
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @doc """
  Deploy a new policy configuration with A/B testing support.

  ## Options

  - `:rollout_strategy` - `:immediate`, `:canary`, or `:blue_green`
  - `:traffic_split` - `{existing_percent, new_percent}` for A/B testing
  - `:success_threshold` - Minimum success rate to continue rollout
  - `:max_rollout_time` - Maximum time for complete rollout (ms)
  - `:rollback_on_failure` - Auto-rollback on failure (default: true)

  ## Returns

  `{:ok, deployment_id}` with unique deployment identifier.
  """
  @spec deploy_policy(Policy.t(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def deploy_policy(policy, opts \\ %{}) do
    GenServer.call(__MODULE__, {:deploy_policy, policy, opts}, 5_000)
  end

  @doc """
  Get current deployment status.
  """
  @spec deployment_status(String.t()) :: {:ok, map()} | {:error, String.t()}
  def deployment_status(deployment_id) do
    GenServer.call(__MODULE__, {:deployment_status, deployment_id}, 5_000)
  end

  @doc """
  Get A/B test results for active deployment.
  """
  @spec ab_test_results(String.t()) :: {:ok, map()} | {:error, String.t()}
  def ab_test_results(deployment_id) do
    GenServer.call(__MODULE__, {:ab_test_results, deployment_id}, 5_000)
  end

  @doc """
  Execute calibrated drift detection with production optimizations.
  """
  @spec detect_production([number()], [number()], String.t(), keyword()) ::
    {:ok, Decision.t()} | {:error, String.t()}
  def detect_production(reference, observed, policy_version \\ "latest", opts \\ []) do
    GenServer.call(__MODULE__, {:detect_production, reference, observed, policy_version, opts}, 5_000)
  end

  @doc """
  Update configuration parameters with hot-swapping.
  """
  @spec update_configuration(map()) :: {:ok, :updated} | {:error, String.t()}
  def update_configuration(new_config) do
    GenServer.call(__MODULE__, {:update_configuration, new_config}, 5_000)
  end

  @doc """
  Get real-time monitoring metrics.
  """
  @spec monitoring_metrics() :: {:ok, map()}
  def monitoring_metrics do
    GenServer.call(__MODULE__, :monitoring_metrics, 5_000)
  end

  @doc """
  Force rollback of active deployment.
  """
  @spec rollback_deployment(String.t()) :: {:ok, :rolled_back} | {:error, String.t()}
  def rollback_deployment(deployment_id) do
    GenServer.call(__MODULE__, {:rollback_deployment, deployment_id}, 5_000)
  end

  # GenServer Implementation

  @impl true
  def init(config) do
    # Initialize ETS tables for hot configuration (idempotent)
    ensure_ets_table(:ai_drift_policies)
    ensure_ets_table(:ai_drift_cache)
    ensure_ets_table(:ai_drift_metrics)

    # Start telemetry collection
    attach_telemetry()

    # Initialize monitoring refresh timer
    schedule_monitoring_refresh(config.monitoring_refresh_rate)

    state = %__MODULE__{
      config: config,
      state: :active
    }

    Logger.info("AI Drift Production System started with config: #{inspect(config)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:deploy_policy, policy, opts}, _from, state) do
    deployment_id = generate_deployment_id()

    deployment = %{
      id: deployment_id,
      policy: policy,
      opts: opts,
      status: :deploying,
      started_at: System.monotonic_time(:millisecond),
      traffic_split: Map.get(opts, :traffic_split, {100, 0}),
      rollout_strategy: Map.get(opts, :rollout_strategy, :immediate),
      success_threshold: Map.get(opts, :success_threshold, 0.95),
      metrics: %{
        decisions_a: 0,
        decisions_b: 0,
        success_rate_a: 0.0,
        success_rate_b: 0.0,
        latency_p95_a: 0.0,
        latency_p95_b: 0.0
      }
    }

    # Store deployment in ETS for fast access
    :ets.insert(:ai_drift_policies, {deployment_id, deployment})

    # Start deployment process
    start_deployment_process(deployment)

    new_state = %{state | active_deployments: Map.put(state.active_deployments, deployment_id, deployment)}

    {:reply, {:ok, deployment_id}, new_state}
  end

  @impl true
  def handle_call({:deployment_status, deployment_id}, _from, state) do
    case :ets.lookup(:ai_drift_policies, deployment_id) do
      [{^deployment_id, deployment}] ->
        status = %{
          id: deployment_id,
          status: deployment.status,
          progress: calculate_deployment_progress(deployment),
          metrics: deployment.metrics,
          started_at: deployment.started_at,
          estimated_completion: estimate_completion_time(deployment)
        }
        {:reply, {:ok, status}, state}

      [] ->
        {:reply, {:error, "Deployment not found"}, state}
    end
  end

  @impl true
  def handle_call({:ab_test_results, deployment_id}, _from, state) do
    case ABTestingFramework.get_results(deployment_id) do
      {:ok, results} ->
        statistical_significance = ABTestingFramework.calculate_significance(results)

        enhanced_results = Map.put(results, :statistical_significance, statistical_significance)
        {:reply, {:ok, enhanced_results}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:detect_production, reference, observed, policy_version, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      # Get policy from ETS cache
      {policy, cal_params} = case get_cached_policy(policy_version) do
        {:ok, cached} -> cached
        {:error, _} -> get_policy_from_storage(policy_version)
      end

      # Determine which version to use for A/B testing
      {actual_policy, test_group} = ABTestingFramework.route_request(policy, state.active_deployments)

      # Execute detection with performance monitoring
      result = case PerformanceOptimizer.detect_optimized(reference, observed, actual_policy, cal_params, opts) do
        {:ok, decision} ->
          # Record telemetry
          latency = System.monotonic_time(:microsecond) - start_time
          record_decision_telemetry(test_group, latency, decision, state.config)

          {:ok, decision}

        {:error, reason} ->
          {:error, reason}
      end

      {:reply, result, state}

    catch
      kind, error ->
        Logger.error("Production detection failed: #{inspect(kind)}: #{inspect(error)}")
        {:reply, {:error, "Internal detection error"}, state}
    end
  end

  @impl true
  def handle_call({:update_configuration, new_config}, _from, state) do
    # Validate configuration
    case validate_configuration(new_config) do
      :ok ->
        # Hot-swap configuration in ETS
        ConfigurationManager.update_hot_config(new_config)

        updated_state = %{state | config: Map.merge(state.config, new_config)}

        Logger.info("Configuration updated: #{inspect(new_config)}")
        {:reply, {:ok, :updated}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:monitoring_metrics, _from, state) do
    metrics = MonitoringDashboard.get_current_metrics(state.monitoring_state)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:rollback_deployment, deployment_id}, _from, state) do
    case Map.get(state.active_deployments, deployment_id) do
      nil ->
        {:reply, {:error, "Deployment not found"}, state}

      deployment ->
        # Execute rollback
        ABTestingFramework.rollback_deployment(deployment_id)
        ConfigurationManager.rollback_configuration(deployment.policy)

        # Update deployment status
        updated_deployment = %{deployment | status: :rolled_back}
        :ets.insert(:ai_drift_policies, {deployment_id, updated_deployment})

        new_deployments = Map.put(state.active_deployments, deployment_id, updated_deployment)
        new_state = %{state | active_deployments: new_deployments}

        Logger.warning("Deployment #{deployment_id} rolled back")
        {:reply, {:ok, :rolled_back}, new_state}
    end
  end

  @impl true
  def handle_info(:refresh_monitoring, state) do
    # Update monitoring metrics
    updated_monitoring = MonitoringDashboard.refresh_metrics(state.monitoring_state)

    # Process telemetry buffer
    _processed_telemetry = process_telemetry_buffer(state.telemetry_buffer)

    # Schedule next refresh
    schedule_monitoring_refresh(state.config.monitoring_refresh_rate)

    new_state = %{state |
      monitoring_state: updated_monitoring,
      telemetry_buffer: []
    }

    # Check for deployment health
    check_deployment_health(new_state)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:deployment_complete, deployment_id}, state) do
    case Map.get(state.active_deployments, deployment_id) do
      nil ->
        {:noreply, state}

      deployment ->
        updated_deployment = %{deployment | status: :completed}
        :ets.insert(:ai_drift_policies, {deployment_id, updated_deployment})

        new_deployments = Map.put(state.active_deployments, deployment_id, updated_deployment)
        new_state = %{state | active_deployments: new_deployments}

        Logger.info("Deployment #{deployment_id} completed successfully")
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:deployment_failed, deployment_id, reason}, state) do
    case Map.get(state.active_deployments, deployment_id) do
      nil ->
        {:noreply, state}

      deployment ->
        Logger.error("Deployment #{deployment_id} failed: #{reason}")

        # Auto-rollback if enabled
        if Map.get(deployment.opts, :rollback_on_failure, true) do
          ABTestingFramework.rollback_deployment(deployment_id)
        end

        updated_deployment = %{deployment | status: :failed, error: reason}
        :ets.insert(:ai_drift_policies, {deployment_id, updated_deployment})

        new_deployments = Map.put(state.active_deployments, deployment_id, updated_deployment)
        new_state = %{state | active_deployments: new_deployments}

        {:noreply, new_state}
    end
  end

  # Private Functions

  defp ensure_ets_table(name) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, [:named_table, :set, :public, {:read_concurrency, true}])

      _ref ->
        name
    end
  end

  defp generate_deployment_id do
    "dep_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp start_deployment_process(deployment) do
    Task.start(fn ->
      case deployment.rollout_strategy do
        :immediate ->
          ABTestingFramework.immediate_deployment(deployment)

        :canary ->
          ABTestingFramework.canary_deployment(deployment)

        :blue_green ->
          ABTestingFramework.blue_green_deployment(deployment)
      end
    end)
  end

  defp calculate_deployment_progress(deployment) do
    case deployment.rollout_strategy do
      :immediate -> 100
      :canary -> ABTestingFramework.canary_progress(deployment)
      :blue_green -> ABTestingFramework.blue_green_progress(deployment)
    end
  end

  defp estimate_completion_time(deployment) do
    progress = calculate_deployment_progress(deployment)
    elapsed = System.monotonic_time(:millisecond) - deployment.started_at

    if progress > 0 do
      estimated_total = div(elapsed * 100, progress)
      estimated_remaining = estimated_total - elapsed
      System.monotonic_time(:millisecond) + estimated_remaining
    else
      nil
    end
  end

  defp get_cached_policy(version) do
    case :ets.lookup(:ai_drift_cache, version) do
      [{^version, {policy, cal_params}}] ->
        {:ok, {policy, cal_params}}

      [] ->
        {:error, :not_cached}
    end
  end

  defp get_policy_from_storage(version) do
    # Implementation would load from persistent storage
    # For now, return a mock policy
    {:ok, policy} = Policy.new(%{
      version: version,
      cost_fp: 1.0,
      cost_fn: 5.0,
      profile: :balanced,
      tests: [:ks, :psi],
      calibration_method: :platt
    })

    # Mock calibration parameters
    cal_params = %{method: :platt, params: %{a: 1.0, b: 0.0}}

    # Cache for future use
    :ets.insert(:ai_drift_cache, {version, {policy, cal_params}})

    {policy, cal_params}
  end

  defp record_decision_telemetry(test_group, latency_microseconds, decision, config) do
    telemetry_event = %{
      timestamp: System.monotonic_time(:millisecond),
      test_group: test_group,
      latency_microseconds: latency_microseconds,
      decision: decision,
      meets_performance_target: latency_microseconds / 1000 <= config.performance_targets.decision_latency_p95
    }

    # Store in ETS metrics table
    :ets.insert(:ai_drift_metrics, {System.unique_integer(), telemetry_event})

    # Emit telemetry event
    :telemetry.execute([:ai_drift, :production, :decision], %{
      latency_microseconds: latency_microseconds
    }, %{
      test_group: test_group,
      detected: decision.detected,
      probability: decision.probability
    })
  end

  defp validate_configuration(config) do
    required_keys = [:decision_timeout, :parameter_update_timeout, :monitoring_refresh_rate]

    case Enum.find(required_keys, fn key -> not Map.has_key?(config, key) end) do
      nil -> :ok
      missing_key -> {:error, "Missing required configuration: #{missing_key}"}
    end
  end

  defp attach_telemetry do
    events = [
      [:ai_drift, :production, :decision],
      [:ai_drift, :production, :deployment],
      [:ai_drift, :production, :configuration_update]
    ]

    :telemetry.attach_many(
      "ai_drift_production_telemetry",
      events,
      &handle_telemetry_event/4,
      nil
    )
  end

  defp handle_telemetry_event([:ai_drift, :production, :decision], measurements, metadata, _config) do
    # Process decision telemetry
    MonitoringDashboard.record_decision_metric(measurements, metadata)
  end

  defp handle_telemetry_event([:ai_drift, :production, :deployment], measurements, metadata, _config) do
    # Process deployment telemetry
    MonitoringDashboard.record_deployment_metric(measurements, metadata)
  end

  defp handle_telemetry_event([:ai_drift, :production, :configuration_update], measurements, metadata, _config) do
    # Process configuration update telemetry
    MonitoringDashboard.record_config_update_metric(measurements, metadata)
  end

  defp schedule_monitoring_refresh(interval) do
    Process.send_after(self(), :refresh_monitoring, interval)
  end

  defp process_telemetry_buffer(buffer) do
    # Batch process telemetry events for efficiency
    Enum.each(buffer, fn event ->
      MonitoringDashboard.process_telemetry_event(event)
    end)
  end

  defp check_deployment_health(state) do
    Enum.each(state.active_deployments, fn {deployment_id, deployment} ->
      if deployment.status == :deploying do
        health_check = ABTestingFramework.health_check(deployment)

        case health_check do
          {:ok, :healthy} -> :ok
          {:error, reason} ->
            send(self(), {:deployment_failed, deployment_id, reason})
          {:ok, :completed} ->
            send(self(), {:deployment_complete, deployment_id})
        end
      end
    end)
  end
end
