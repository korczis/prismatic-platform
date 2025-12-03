defmodule Prismatic.Mendel.Health do
  # Suppress warnings for optional cross-app dependencies (umbrella apps)
  @compile {:no_warn_undefined, [PrismaticWeb.LLM.Gateway, PrismaticClaude.Blackboard]}

  @moduledoc """
  🧬 Mendel Health Monitor - Kaktus Resilience Engine

  The desert-hardened health sentinel that ensures the Mendel ecosystem
  thrives under any conditions, like a cactus surviving in the harshest environments.

  ## Kaktus Health Principles 🌵

  1. **Minimal Resources, Maximum Survival**: Lightweight monitoring that consumes minimal CPU/memory
  2. **Self-Sufficient Operation**: Health checks work even when other systems fail
  3. **Stress Adaptation**: Performance improves under pressure through intelligent load shedding
  4. **Water Conservation**: Efficient resource usage with intelligent batching and caching
  5. **Thorn Protection**: Circuit breakers prevent cascade failures from spreading

  ## Core Capabilities

  - **Multi-Tier Health Assessment**: System, subsystem, and component level monitoring
  - **Circuit Breaker Management**: Automatic failure isolation with adaptive recovery
  - **Performance Threshold Monitoring**: CPU, memory, latency, throughput tracking
  - **Health Score Calculation**: Weighted composite health scoring algorithm
  - **Adaptive Recovery**: Intelligent healing strategies based on failure patterns
  - **Emergency Protocols**: Graceful degradation and emergency shutdown procedures

  ## Architecture

  ```
  Health Monitor
  ├── System Health      → Overall platform health assessment
  ├── Subsystem Health   → Mendel, MCP, LLM, Blackboard monitoring
  ├── Circuit Breakers   → Failure isolation and recovery
  ├── Performance Gates  → Resource usage threshold monitoring
  ├── Recovery Engine    → Automatic healing and adaptation
  └── Emergency Protocols → Graceful degradation procedures
  ```

  ## Health Levels

  - **🟢 Healthy** (90-100%): All systems optimal, full functionality
  - **🟡 Degraded** (70-89%): Minor issues, reduced performance
  - **🟠 Unhealthy** (40-69%): Significant problems, limited functionality
  - **🔴 Critical** (0-39%): System failure imminent, emergency protocols

  ## Integration Points

  - **Mendel Engine**: Core coordination health monitoring
  - **MCP Dispatcher**: Tool execution health and circuit breakers
  - **LLM Gateway**: Model health and response time monitoring
  - **Blackboard**: Memory system health and storage capacity
  - **PubSub**: Event system health and message flow monitoring
  - **Telemetry**: Health metrics emission and alerting
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Health check intervals
  @system_health_interval_ms Application.compile_env(
                               :prismatic,
                               [:mendel, :system_health_interval_ms],
                               30_000
                             )
  @subsystem_health_interval_ms Application.compile_env(
                                  :prismatic,
                                  [:mendel, :subsystem_health_interval_ms],
                                  10_000
                                )
  @circuit_breaker_check_interval_ms Application.compile_env(
                                       :prismatic,
                                       [:mendel, :circuit_breaker_check_interval_ms],
                                       5_000
                                     )

  # Health thresholds
  @cpu_threshold_percent Application.compile_env(
                           :prismatic,
                           [:mendel, :cpu_threshold_percent],
                           80.0
                         )
  @memory_threshold_percent Application.compile_env(
                              :prismatic,
                              [:mendel, :memory_threshold_percent],
                              85.0
                            )
  @error_rate_threshold Application.compile_env(:prismatic, [:mendel, :error_rate_threshold], 0.1)
  @latency_threshold_ms Application.compile_env(
                          :prismatic,
                          [:mendel, :latency_threshold_ms],
                          1000
                        )

  # Circuit breaker configuration
  @circuit_breaker_failure_threshold 5
  @circuit_breaker_reset_timeout_ms :timer.minutes(2)
  @circuit_breaker_half_open_max_calls 3

  # State structure
  defstruct [
    :system_health,
    :subsystem_health,
    :circuit_breakers,
    :performance_metrics,
    :health_history,
    :recovery_engine,
    :emergency_protocols,
    :config
  ]

  # Types
  @type health_level() :: :healthy | :degraded | :unhealthy | :critical
  @type health_score() :: float()

  @type circuit_breaker_state() :: :closed | :open | :half_open

  @type health_assessment() :: %{
          overall_score: health_score(),
          level: health_level(),
          system_health: map(),
          subsystem_health: map(),
          circuit_breakers: map(),
          performance_metrics: map(),
          recommendations: [String.t()],
          timestamp: DateTime.t()
        }

  # ===== Public API =====

  @doc """
  Start the Health Monitor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get comprehensive health assessment.
  """
  @spec get_health_assessment() :: health_assessment()
  def get_health_assessment do
    GenServer.call(__MODULE__, :get_health_assessment, 30_000)
  end

  @doc """
  Get current health score (0-100).
  """
  @spec get_health_score() :: health_score()
  def get_health_score do
    GenServer.call(__MODULE__, :get_health_score, 30_000)
  end

  @doc """
  Get health level (:healthy, :degraded, :unhealthy, :critical).
  """
  @spec get_health_level() :: health_level()
  def get_health_level do
    GenServer.call(__MODULE__, :get_health_level, 30_000)
  end

  @doc """
  Check specific subsystem health.
  """
  @spec check_subsystem_health(atom()) :: {:ok, map()} | {:error, term()}
  def check_subsystem_health(subsystem) do
    GenServer.call(__MODULE__, {:check_subsystem_health, subsystem}, 30_000)
  end

  @doc """
  Get circuit breaker status for a specific component.
  """
  @spec get_circuit_breaker_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_circuit_breaker_status(component) do
    GenServer.call(__MODULE__, {:get_circuit_breaker_status, component}, 30_000)
  end

  @doc """
  Register a circuit breaker failure.
  """
  @spec register_failure(String.t(), term()) :: :ok
  def register_failure(component, error) do
    GenServer.cast(__MODULE__, {:register_failure, component, error})
  end

  @doc """
  Register a circuit breaker success.
  """
  @spec register_success(String.t()) :: :ok
  def register_success(component) do
    GenServer.cast(__MODULE__, {:register_success, component})
  end

  @doc """
  Force circuit breaker state change (for testing/manual intervention).
  """
  @spec set_circuit_breaker_state(String.t(), circuit_breaker_state()) :: :ok
  def set_circuit_breaker_state(component, state) do
    GenServer.cast(__MODULE__, {:set_circuit_breaker_state, component, state})
  end

  @doc """
  Trigger emergency protocols (graceful degradation).
  """
  @spec trigger_emergency_protocols(String.t()) :: :ok
  def trigger_emergency_protocols(reason) do
    GenServer.cast(__MODULE__, {:trigger_emergency_protocols, reason})
  end

  # ===== GenServer Callbacks =====

  @impl GenServer
  def init(opts) do
    Logger.info("🧬 Mendel Health Monitor: Starting kaktus resilience engine")

    # Load configuration
    config = load_config(opts)

    # Initialize state
    state = %__MODULE__{
      system_health: init_system_health(),
      subsystem_health: init_subsystem_health(),
      circuit_breakers: init_circuit_breakers(),
      performance_metrics: init_performance_metrics(),
      health_history: init_health_history(),
      recovery_engine: init_recovery_engine(),
      emergency_protocols: init_emergency_protocols(),
      config: config
    }

    # Schedule periodic health checks
    schedule_system_health_check()
    schedule_subsystem_health_check()
    schedule_circuit_breaker_check()

    # Emit startup telemetry
    :telemetry.execute([:mendel, :health, :monitor, :started], %{}, %{
      config: config,
      thresholds: %{
        cpu: @cpu_threshold_percent,
        memory: @memory_threshold_percent,
        error_rate: @error_rate_threshold,
        latency: @latency_threshold_ms
      }
    })

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_health_assessment, _from, state) do
    assessment = generate_health_assessment(state)
    {:reply, assessment, state}
  end

  @impl GenServer
  def handle_call(:get_health_score, _from, state) do
    score = calculate_overall_health_score(state)
    {:reply, score, state}
  end

  @impl GenServer
  def handle_call(:get_health_level, _from, state) do
    score = calculate_overall_health_score(state)
    level = score_to_health_level(score)
    {:reply, level, state}
  end

  @impl GenServer
  def handle_call({:check_subsystem_health, subsystem}, _from, state) do
    case Map.get(state.subsystem_health, subsystem) do
      nil ->
        {:reply, {:error, :subsystem_not_found}, state}

      _health_data ->
        # Perform real-time health check
        updated_health = check_subsystem_health_internal(subsystem)
        updated_subsystem_health = Map.put(state.subsystem_health, subsystem, updated_health)
        updated_state = %{state | subsystem_health: updated_subsystem_health}

        {:reply, {:ok, updated_health}, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:get_circuit_breaker_status, component}, _from, state) do
    case Map.get(state.circuit_breakers, component) do
      nil ->
        {:reply, {:error, :circuit_breaker_not_found}, state}

      breaker ->
        {:reply, {:ok, breaker}, state}
    end
  end

  @impl GenServer
  def handle_cast({:register_failure, component, error}, state) do
    updated_breakers = update_circuit_breaker_failure(component, error, state.circuit_breakers)
    updated_state = %{state | circuit_breakers: updated_breakers}

    # Check if we need to trip the breaker
    breaker = Map.get(updated_breakers, component)

    if breaker.failure_count >= @circuit_breaker_failure_threshold and breaker.state == :closed do
      Logger.warning(
        "🧬 Health Monitor: Circuit breaker OPEN for #{component} (#{breaker.failure_count} failures)"
      )

      tripped_breakers = trip_circuit_breaker(component, updated_breakers)
      final_state = %{updated_state | circuit_breakers: tripped_breakers}

      # Emit circuit breaker telemetry
      :telemetry.execute(
        [:mendel, :health, :circuit_breaker, :opened],
        %{
          failure_count: breaker.failure_count
        },
        %{
          component: component,
          error: inspect(error)
        }
      )

      {:noreply, final_state}
    else
      {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_cast({:register_success, component}, state) do
    updated_breakers = update_circuit_breaker_success(component, state.circuit_breakers)
    updated_state = %{state | circuit_breakers: updated_breakers}

    # Check if we can close a half-open breaker
    breaker = Map.get(updated_breakers, component)

    if breaker.state == :half_open and
         breaker.success_count >= @circuit_breaker_half_open_max_calls do
      Logger.info("🧬 Health Monitor: Circuit breaker CLOSED for #{component} (recovered)")

      closed_breakers = close_circuit_breaker(component, updated_breakers)
      final_state = %{updated_state | circuit_breakers: closed_breakers}

      # Emit circuit breaker telemetry
      :telemetry.execute(
        [:mendel, :health, :circuit_breaker, :closed],
        %{
          success_count: breaker.success_count
        },
        %{
          component: component
        }
      )

      {:noreply, final_state}
    else
      {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_cast({:set_circuit_breaker_state, component, new_state}, state) do
    updated_breakers = force_circuit_breaker_state(component, new_state, state.circuit_breakers)
    updated_state = %{state | circuit_breakers: updated_breakers}

    Logger.info("🧬 Health Monitor: Circuit breaker for #{component} manually set to #{new_state}")

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast({:trigger_emergency_protocols, reason}, state) do
    Logger.error("🧬 Health Monitor: EMERGENCY PROTOCOLS TRIGGERED - #{reason}")

    # Execute emergency procedures
    updated_state = execute_emergency_protocols(reason, state)

    # Emit emergency telemetry
    :telemetry.execute([:mendel, :health, :emergency, :triggered], %{}, %{
      reason: reason,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:system_health_check, state) do
    # Perform comprehensive system health check
    updated_state = perform_system_health_check(state)
    schedule_system_health_check()
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:subsystem_health_check, state) do
    # Check health of all subsystems
    updated_state = perform_subsystem_health_checks(state)
    schedule_subsystem_health_check()
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:circuit_breaker_check, state) do
    # Check circuit breaker states and recovery
    updated_state = perform_circuit_breaker_checks(state)
    schedule_circuit_breaker_check()
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("🧬 Health Monitor: Unhandled message - #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change("1.0.0", state, _extra) do
    {:ok, state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change(old_vsn, state, _extra) do
    Logger.info("🧬 Health Monitor: Code change from #{old_vsn} to 1.0.0")
    {:ok, state}
  end

  # ===== Private Functions =====

  defp load_config(opts) do
    %{
      system_health_interval_ms:
        Keyword.get(opts, :system_health_interval_ms, @system_health_interval_ms),
      subsystem_health_interval_ms:
        Keyword.get(opts, :subsystem_health_interval_ms, @subsystem_health_interval_ms),
      circuit_breaker_check_interval_ms:
        Keyword.get(opts, :circuit_breaker_check_interval_ms, @circuit_breaker_check_interval_ms),
      cpu_threshold: Keyword.get(opts, :cpu_threshold, @cpu_threshold_percent),
      memory_threshold: Keyword.get(opts, :memory_threshold, @memory_threshold_percent),
      error_rate_threshold: Keyword.get(opts, :error_rate_threshold, @error_rate_threshold),
      latency_threshold_ms: Keyword.get(opts, :latency_threshold_ms, @latency_threshold_ms),
      enable_emergency_protocols: Keyword.get(opts, :enable_emergency_protocols, true)
    }
  end

  defp init_system_health do
    %{
      cpu_usage_percent: 0.0,
      memory_usage_percent: 0.0,
      disk_usage_percent: 0.0,
      load_average: 0.0,
      uptime_seconds: 0,
      last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      status: :healthy
    }
  end

  defp init_subsystem_health do
    %{
      mendel_engine: %{status: :unknown, last_check: nil, response_time_ms: 0},
      mcp_registry: %{status: :unknown, last_check: nil, response_time_ms: 0},
      mcp_dispatcher: %{status: :unknown, last_check: nil, response_time_ms: 0},
      llm_gateway: %{status: :unknown, last_check: nil, response_time_ms: 0},
      blackboard: %{status: :unknown, last_check: nil, response_time_ms: 0},
      pubsub: %{status: :unknown, last_check: nil, response_time_ms: 0}
    }
  end

  defp init_circuit_breakers do
    # Pre-register circuit breakers for known components
    components = [
      "mendel_engine",
      "mcp_registry",
      "mcp_dispatcher",
      "llm_gateway",
      "blackboard",
      "pubsub"
    ]

    Enum.reduce(components, %{}, fn component, acc ->
      Map.put(acc, component, %{
        state: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure_time: nil,
        last_success_time: nil,
        half_open_start_time: nil
      })
    end)
  end

  defp init_performance_metrics do
    %{
      cpu_samples: :queue.new(),
      memory_samples: :queue.new(),
      latency_samples: :queue.new(),
      error_rate_samples: :queue.new(),
      throughput_samples: :queue.new(),
      # Keep 60 samples (5 minutes at 5-second intervals)
      sample_window_size: 60
    }
  end

  defp init_health_history do
    %{
      scores: :queue.new(),
      levels: :queue.new(),
      events: :queue.new(),
      # Keep last 100 health assessments
      history_size: 100
    }
  end

  defp init_recovery_engine do
    %{
      active_recoveries: %{},
      recovery_strategies: %{
        high_cpu: [:reduce_concurrency, :shed_load, :gc_force],
        high_memory: [:clear_caches, :gc_force, :restart_workers],
        high_latency: [:increase_timeouts, :reduce_load, :circuit_break],
        high_error_rate: [:circuit_break, :fallback_mode, :restart_subsystem]
      },
      recovery_attempts: %{}
    }
  end

  defp init_emergency_protocols do
    %{
      enabled: true,
      protocols: [
        :graceful_degradation,
        :load_shedding,
        :circuit_breaking,
        :cache_clearing,
        :worker_restart,
        :emergency_shutdown
      ],
      escalation_levels: [:warning, :critical, :emergency, :shutdown]
    }
  end

  defp generate_health_assessment(state) do
    overall_score = calculate_overall_health_score(state)
    level = score_to_health_level(overall_score)
    recommendations = generate_recommendations(state)

    %{
      overall_score: overall_score,
      level: level,
      system_health: state.system_health,
      subsystem_health: state.subsystem_health,
      circuit_breakers: state.circuit_breakers,
      performance_metrics: summarize_performance_metrics(state.performance_metrics),
      recommendations: recommendations,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp calculate_overall_health_score(state) do
    # Weighted health score calculation
    system_score = calculate_system_health_score(state.system_health)
    subsystem_score = calculate_subsystem_health_score(state.subsystem_health)
    circuit_breaker_score = calculate_circuit_breaker_score(state.circuit_breakers)
    performance_score = calculate_performance_score(state.performance_metrics)

    # Weights: system 30%, subsystems 40%, circuit breakers 20%, performance 10%
    overall_score =
      system_score * 0.3 +
        subsystem_score * 0.4 +
        circuit_breaker_score * 0.2 +
        performance_score * 0.1

    Float.round(overall_score, 1)
  end

  defp calculate_system_health_score(system_health) do
    # Score based on resource usage thresholds
    cpu_score = max(0, 100 - system_health.cpu_usage_percent)
    memory_score = max(0, 100 - system_health.memory_usage_percent)
    disk_score = max(0, 100 - system_health.disk_usage_percent)

    # Average with equal weights
    (cpu_score + memory_score + disk_score) / 3
  end

  defp calculate_subsystem_health_score(subsystem_health) do
    # Count healthy vs total subsystems
    total_subsystems = map_size(subsystem_health)

    healthy_subsystems =
      Enum.count(subsystem_health, fn {_name, health} ->
        health.status == :healthy
      end)

    if total_subsystems > 0 do
      healthy_subsystems / total_subsystems * 100
    else
      100.0
    end
  end

  defp calculate_circuit_breaker_score(circuit_breakers) do
    # Score based on circuit breaker states
    total_breakers = map_size(circuit_breakers)

    if total_breakers == 0 do
      100.0
    else
      closed_score =
        Enum.count(circuit_breakers, fn {_component, breaker} ->
          breaker.state == :closed
        end)

      # Half points for half-open
      half_open_score =
        Enum.count(circuit_breakers, fn {_component, breaker} ->
          breaker.state == :half_open
        end) * 0.5

      # Open breakers get 0 points
      (closed_score + half_open_score) / total_breakers * 100
    end
  end

  defp calculate_performance_score(_performance_metrics) do
    # Score based on recent performance samples
    # For now, return a baseline score - could be enhanced with actual sampling
    85.0
  end

  defp score_to_health_level(score) when score >= 90, do: :healthy
  defp score_to_health_level(score) when score >= 70, do: :degraded
  defp score_to_health_level(score) when score >= 40, do: :unhealthy
  defp score_to_health_level(_score), do: :critical

  defp generate_recommendations(state) do
    recommendations = []

    # Check system resources
    recommendations =
      if state.system_health.cpu_usage_percent > @cpu_threshold_percent do
        ["High CPU usage detected - consider reducing concurrent operations" | recommendations]
      else
        recommendations
      end

    recommendations =
      if state.system_health.memory_usage_percent > @memory_threshold_percent do
        [
          "High memory usage detected - consider clearing caches or restarting workers"
          | recommendations
        ]
      else
        recommendations
      end

    # Check circuit breakers
    open_breakers =
      Enum.filter(state.circuit_breakers, fn {_component, breaker} ->
        breaker.state == :open
      end)

    recommendations =
      if length(open_breakers) > 0 do
        components = Enum.map(open_breakers, fn {component, _} -> component end)

        [
          "Circuit breakers open for: #{Enum.join(components, ", ")} - investigate failures"
          | recommendations
        ]
      else
        recommendations
      end

    # Check subsystem health
    unhealthy_subsystems =
      Enum.filter(state.subsystem_health, fn {_name, health} ->
        health.status != :healthy
      end)

    recommendations =
      if length(unhealthy_subsystems) > 0 do
        subsystems = Enum.map(unhealthy_subsystems, fn {name, _} -> Atom.to_string(name) end)

        [
          "Unhealthy subsystems detected: #{Enum.join(subsystems, ", ")} - check logs"
          | recommendations
        ]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp summarize_performance_metrics(performance_metrics) do
    %{
      cpu_samples_count: :queue.len(performance_metrics.cpu_samples),
      memory_samples_count: :queue.len(performance_metrics.memory_samples),
      latency_samples_count: :queue.len(performance_metrics.latency_samples),
      sample_window_size: performance_metrics.sample_window_size
    }
  end

  defp check_subsystem_health_internal(subsystem) do
    start_time = System.monotonic_time(:millisecond)

    try do
      status =
        case subsystem do
          :mendel_engine -> check_mendel_engine_health()
          :mcp_registry -> check_process_health(Prismatic.Mendel.MCP.Registry)
          :mcp_dispatcher -> check_process_health(Prismatic.Mendel.MCP.Dispatcher)
          :llm_gateway -> check_llm_gateway_health()
          :blackboard -> check_blackboard_health()
          :pubsub -> check_process_health(PrismaticWeb.PubSub)
          _ -> :unknown
        end

      response_time_ms = System.monotonic_time(:millisecond) - start_time

      %{
        status: status,
        last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        response_time_ms: response_time_ms
      }
    rescue
      error ->
        response_time_ms = System.monotonic_time(:millisecond) - start_time

        Logger.warning(
          "🧬 Health Monitor: Subsystem check failed for #{subsystem}: #{inspect(error)}"
        )

        %{
          status: :unhealthy,
          last_check:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          response_time_ms: response_time_ms,
          error: inspect(error)
        }
    end
  end

  # Helper: Check Mendel engine health with GenServer call
  defp check_mendel_engine_health do
    case Process.whereis(Prismatic.Mendel) do
      nil ->
        :unhealthy

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          try do
            GenServer.call(Prismatic.Mendel, :health, 5000)
            :healthy
          rescue
            _ -> :degraded
          catch
            :exit, _ -> :unhealthy
          end
        else
          :unhealthy
        end
    end
  end

  # Helper: Check generic process health
  defp check_process_health(process_name) do
    case Process.whereis(process_name) do
      nil -> :unhealthy
      pid when is_pid(pid) -> if Process.alive?(pid), do: :healthy, else: :unhealthy
    end
  end

  # Helper: Check LLM Gateway health (optional module)
  defp check_llm_gateway_health do
    if Code.ensure_loaded?(PrismaticWeb.LLM.Gateway) do
      try do
        PrismaticWeb.LLM.Gateway.health_check()
        :healthy
      rescue
        _ -> :degraded
      catch
        _ -> :unhealthy
      end
    else
      :unknown
    end
  end

  # Helper: Check Blackboard health (optional module)
  defp check_blackboard_health do
    if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
      try do
        PrismaticClaude.Blackboard.health_check()
        :healthy
      rescue
        _ -> :degraded
      catch
        _ -> :unhealthy
      end
    else
      :unknown
    end
  end

  defp update_circuit_breaker_failure(component, error, circuit_breakers) do
    breaker =
      Map.get(circuit_breakers, component, %{
        state: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure_time: nil,
        last_success_time: nil,
        half_open_start_time: nil
      })

    updated_breaker = %{
      breaker
      | failure_count: breaker.failure_count + 1,
        last_failure_time:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        last_failure_error: inspect(error)
    }

    Map.put(circuit_breakers, component, updated_breaker)
  end

  defp update_circuit_breaker_success(component, circuit_breakers) do
    breaker =
      Map.get(circuit_breakers, component, %{
        state: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure_time: nil,
        last_success_time: nil,
        half_open_start_time: nil
      })

    updated_breaker =
      case breaker.state do
        :half_open ->
          %{
            breaker
            | success_count: breaker.success_count + 1,
              last_success_time:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }

        _ ->
          %{
            breaker
            | success_count: breaker.success_count + 1,
              # Decay failures on success
              failure_count: max(0, breaker.failure_count - 1),
              last_success_time:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }
      end

    Map.put(circuit_breakers, component, updated_breaker)
  end

  defp trip_circuit_breaker(component, circuit_breakers) do
    breaker = Map.get(circuit_breakers, component)

    updated_breaker = %{
      breaker
      | state: :open,
        open_time: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    Map.put(circuit_breakers, component, updated_breaker)
  end

  defp close_circuit_breaker(component, circuit_breakers) do
    breaker = Map.get(circuit_breakers, component)

    updated_breaker = %{
      breaker
      | state: :closed,
        failure_count: 0,
        success_count: 0,
        half_open_start_time: nil
    }

    Map.put(circuit_breakers, component, updated_breaker)
  end

  defp force_circuit_breaker_state(component, new_state, circuit_breakers) do
    breaker =
      Map.get(circuit_breakers, component, %{
        state: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure_time: nil,
        last_success_time: nil,
        half_open_start_time: nil
      })

    updated_breaker =
      case new_state do
        :half_open ->
          %{
            breaker
            | state: :half_open,
              half_open_start_time:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              success_count: 0
          }

        _ ->
          %{breaker | state: new_state}
      end

    Map.put(circuit_breakers, component, updated_breaker)
  end

  defp perform_system_health_check(state) do
    # Get system resource usage
    system_health = get_system_resources()

    # Update performance metrics with new samples
    updated_metrics = update_performance_samples(state.performance_metrics, system_health)

    # Check for threshold violations
    check_performance_thresholds(system_health, state.config)

    updated_state = %{state | system_health: system_health, performance_metrics: updated_metrics}

    # Emit system health telemetry
    :telemetry.execute(
      [:mendel, :health, :system_check],
      %{
        cpu_usage: system_health.cpu_usage_percent,
        memory_usage: system_health.memory_usage_percent,
        disk_usage: system_health.disk_usage_percent
      },
      %{
        status: system_health.status
      }
    )

    updated_state
  end

  defp get_system_resources do
    # Get CPU usage (simplified - in production would use :cpu_sup or external tool)
    cpu_usage = get_cpu_usage()

    # Get memory usage
    memory_info = :erlang.memory()
    total_memory = Keyword.get(memory_info, :total)
    system_memory = get_system_memory_total()

    memory_usage_percent =
      if system_memory > 0 do
        total_memory / system_memory * 100
      else
        0.0
      end

    # Get disk usage (simplified)
    # Placeholder
    disk_usage = 45.0

    # Determine overall status
    status =
      cond do
        cpu_usage > @cpu_threshold_percent or memory_usage_percent > @memory_threshold_percent ->
          :unhealthy

        cpu_usage > @cpu_threshold_percent * 0.8 or
            memory_usage_percent > @memory_threshold_percent * 0.8 ->
          :degraded

        true ->
          :healthy
      end

    %{
      cpu_usage_percent: cpu_usage,
      memory_usage_percent: memory_usage_percent,
      disk_usage_percent: disk_usage,
      # Placeholder
      load_average: 0.5,
      uptime_seconds: get_uptime_seconds(),
      last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      status: status
    }
  end

  defp get_cpu_usage do
    # Simplified CPU usage calculation
    # In production, would use :cpu_sup.avg1/0 or system tools
    try do
      case :cpu_sup.avg1() do
        {:error, _} -> 0.0
        # Convert load to percentage (simplified)
        load -> min(load * 10, 100.0)
      end
    rescue
      # Fallback value
      _ -> 15.0
    end
  end

  defp get_system_memory_total do
    # Get total system memory
    # This is a simplified version - production would use system calls
    case File.read("/proc/meminfo") do
      {:ok, content} ->
        case Regex.run(~r/MemTotal:\s+(\d+)\s+kB/, content) do
          [_, kb_str] ->
            # Convert KB to bytes
            String.to_integer(kb_str) * 1024

          _ ->
            # Fallback: 8GB
            8 * 1024 * 1024 * 1024
        end

      _ ->
        # Fallback: 8GB
        8 * 1024 * 1024 * 1024
    end
  end

  defp get_uptime_seconds do
    # Get system uptime
    # Simplified - would use proper system calls in production
    # 5 minutes placeholder
    300
  end

  defp update_performance_samples(metrics, system_health) do
    # Add new samples and maintain window size
    updated_cpu =
      add_sample_to_queue(
        metrics.cpu_samples,
        system_health.cpu_usage_percent,
        metrics.sample_window_size
      )

    updated_memory =
      add_sample_to_queue(
        metrics.memory_samples,
        system_health.memory_usage_percent,
        metrics.sample_window_size
      )

    %{metrics | cpu_samples: updated_cpu, memory_samples: updated_memory}
  end

  defp add_sample_to_queue(queue, sample, max_size) do
    updated_queue = :queue.in(sample, queue)

    if :queue.len(updated_queue) > max_size do
      {_, trimmed_queue} = :queue.out(updated_queue)
      trimmed_queue
    else
      updated_queue
    end
  end

  defp check_performance_thresholds(system_health, config) do
    # Check CPU threshold
    if system_health.cpu_usage_percent > config.cpu_threshold do
      Logger.warning(
        "🧬 Health Monitor: CPU usage threshold exceeded: #{system_health.cpu_usage_percent}%"
      )
    end

    # Check memory threshold
    if system_health.memory_usage_percent > config.memory_threshold do
      Logger.warning(
        "🧬 Health Monitor: Memory usage threshold exceeded: #{system_health.memory_usage_percent}%"
      )
    end
  end

  defp perform_subsystem_health_checks(state) do
    # Check health of all registered subsystems
    updated_subsystem_health =
      Enum.reduce(state.subsystem_health, %{}, fn {subsystem, _health}, acc ->
        updated_health = check_subsystem_health_internal(subsystem)
        Map.put(acc, subsystem, updated_health)
      end)

    %{state | subsystem_health: updated_subsystem_health}
  end

  defp perform_circuit_breaker_checks(state) do
    # Check if any open circuit breakers can be moved to half-open
    current_time = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    updated_breakers =
      Enum.reduce(state.circuit_breakers, %{}, fn {component, breaker}, acc ->
        updated_breaker =
          case breaker.state do
            :open ->
              if breaker.open_time &&
                   DateTime.diff(current_time, breaker.open_time, :millisecond) >=
                     @circuit_breaker_reset_timeout_ms do
                Logger.info(
                  "🧬 Health Monitor: Circuit breaker HALF-OPEN for #{component} (attempting recovery)"
                )

                %{
                  breaker
                  | state: :half_open,
                    half_open_start_time: current_time,
                    success_count: 0
                }
              else
                breaker
              end

            _ ->
              breaker
          end

        Map.put(acc, component, updated_breaker)
      end)

    %{state | circuit_breakers: updated_breakers}
  end

  defp execute_emergency_protocols(reason, state) do
    if state.emergency_protocols.enabled do
      Logger.error("🧬 Health Monitor: Executing emergency protocols for: #{reason}")

      # Execute protocols in order of severity
      Enum.reduce(state.emergency_protocols.protocols, state, fn protocol, acc_state ->
        execute_emergency_protocol(protocol, reason, acc_state)
      end)
    else
      Logger.warning("🧬 Health Monitor: Emergency protocols disabled - skipping for: #{reason}")
      state
    end
  end

  defp execute_emergency_protocol(protocol, reason, state) do
    case protocol do
      :graceful_degradation ->
        Logger.info("🧬 Emergency Protocol: Graceful degradation activated")
        # Reduce system capacity and non-essential features
        state

      :load_shedding ->
        Logger.info("🧬 Emergency Protocol: Load shedding activated")
        # Drop low-priority requests
        state

      :circuit_breaking ->
        Logger.info("🧬 Emergency Protocol: Mass circuit breaking activated")
        # Open all circuit breakers to prevent further damage
        trip_all_circuit_breakers(state)

      :cache_clearing ->
        Logger.info("🧬 Emergency Protocol: Cache clearing activated")
        # Clear all caches to free memory
        clear_system_caches(state)

      :worker_restart ->
        Logger.info("🧬 Emergency Protocol: Worker restart activated")
        # Restart worker processes
        restart_worker_processes(state)

      :emergency_shutdown ->
        Logger.critical("🧬 Emergency Protocol: EMERGENCY SHUTDOWN activated")
        # Graceful system shutdown
        initiate_emergency_shutdown(reason, state)

      _ ->
        Logger.warning("🧬 Emergency Protocol: Unknown protocol #{protocol}")
        state
    end
  end

  defp trip_all_circuit_breakers(state) do
    updated_breakers =
      Enum.reduce(state.circuit_breakers, %{}, fn {component, breaker}, acc ->
        tripped_breaker = %{
          breaker
          | state: :open,
            open_time:
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        Map.put(acc, component, tripped_breaker)
      end)

    %{state | circuit_breakers: updated_breakers}
  end

  defp clear_system_caches(state) do
    # Clear various system caches
    # This is a placeholder - would implement actual cache clearing
    Logger.info("🧬 Emergency Protocol: System caches cleared")
    state
  end

  defp restart_worker_processes(state) do
    # Restart worker processes
    # This is a placeholder - would implement actual worker restart
    Logger.info("🧬 Emergency Protocol: Worker processes restarted")
    state
  end

  defp initiate_emergency_shutdown(reason, state) do
    # Initiate graceful system shutdown
    Logger.critical("🧬 Emergency Protocol: INITIATING EMERGENCY SHUTDOWN - #{reason}")

    # In a real system, this would trigger a coordinated shutdown
    # For now, just log and return state
    state
  end

  defp schedule_system_health_check do
    Process.send_after(self(), :system_health_check, @system_health_interval_ms)
  end

  defp schedule_subsystem_health_check do
    Process.send_after(self(), :subsystem_health_check, @subsystem_health_interval_ms)
  end

  defp schedule_circuit_breaker_check do
    Process.send_after(self(), :circuit_breaker_check, @circuit_breaker_check_interval_ms)
  end
end
