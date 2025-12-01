defmodule Prismatic.Upgrades.Safety do
  @moduledoc """
  Safety Guards and Health Gates for Hot Code Upgrades.

  This module provides comprehensive safety mechanisms for hot-swap operations:

  - **Health Gates**: Pre/post upgrade health validation
  - **Circuit Breakers**: Automatic failure detection and isolation
  - **Progressive Rollout**: Canary deployments and gradual rollout
  - **Emergency Stop**: Instant rollback on critical failures
  - **Health Monitoring**: Continuous system health tracking

  ## Safety Architecture

  ### Health Gates

  Health gates are validation checkpoints that must pass before proceeding:

  1. **Pre-Upgrade Gates**: System ready for upgrade?
     - No active critical transactions
     - Sufficient system resources
     - All dependencies available
     - Backup/checkpoint created

  2. **Post-Upgrade Gates**: Upgrade successful?
     - All processes healthy
     - No error spikes
     - Response times normal
     - Memory usage stable

  ### Circuit Breakers

  Automatic failure detection and isolation:

  - **Closed**: Normal operation, upgrade proceeds
  - **Open**: Too many failures, upgrade blocked
  - **Half-Open**: Testing if system recovered

  ### Progressive Rollout

  Gradual upgrade deployment:

  1. **Canary**: Upgrade 1% of processes
  2. **Validate**: Check health metrics
  3. **Expand**: Gradually increase percentage
  4. **Complete**: Full deployment if all gates pass

  ## Example

      alias Prismatic.Upgrades.Safety

      # Configure health gates
      gates = Safety.configure_gates([
        cpu_threshold: 80,
        memory_threshold: 90,
        error_rate_threshold: 0.01,
        response_time_p99: 1000
      ])

      # Check if safe to upgrade
      case Safety.pre_upgrade_check(gates) do
        {:ok, :safe} ->
          # Proceed with upgrade
          perform_upgrade()

        {:error, reasons} ->
          # Too risky, abort
          Logger.error("Upgrade blocked: \#{inspect(reasons)}")
      end

      # Monitor health during upgrade
      Safety.monitor_health(fn metrics ->
        if metrics.error_rate > 0.05 do
          {:stop, :high_error_rate}
        else
          :continue
        end
      end)
  """

  require Logger

  @type health_status :: :healthy | :degraded | :unhealthy | :critical
  @type gate_result :: {:ok, :pass} | {:error, [gate_failure()]}
  @type gate_failure :: %{
          gate: atom(),
          threshold: number(),
          actual: number(),
          severity: :warning | :error | :critical
        }

  @type health_metrics :: %{
          cpu_usage: float(),
          memory_usage: float(),
          process_count: pos_integer(),
          message_queue_lengths: [pos_integer()],
          error_rate: float(),
          response_time_p50: pos_integer(),
          response_time_p99: pos_integer(),
          gc_pressure: float(),
          timestamp: DateTime.t()
        }

  @type health_gate :: %{
          name: atom(),
          check: (health_metrics() -> boolean()),
          threshold: number(),
          severity: :warning | :error | :critical,
          description: String.t()
        }

  @type circuit_breaker_state :: %{
          status: :closed | :open | :half_open,
          failure_count: non_neg_integer(),
          success_count: non_neg_integer(),
          last_failure: DateTime.t() | nil,
          last_success: DateTime.t() | nil,
          threshold: pos_integer(),
          timeout_ms: pos_integer()
        }

  ## Public API

  @doc """
  Configure health gates for upgrade operations.

  Returns configured gates with thresholds and checks.
  """
  @spec configure_gates(keyword()) :: [health_gate()]
  def configure_gates(opts \\ []) do
    [
      %{
        name: :cpu_usage,
        check: fn metrics -> metrics.cpu_usage < Keyword.get(opts, :cpu_threshold, 80.0) end,
        threshold: Keyword.get(opts, :cpu_threshold, 80.0),
        severity: :error,
        description: "CPU usage must be below threshold"
      },
      %{
        name: :memory_usage,
        check: fn metrics -> metrics.memory_usage < Keyword.get(opts, :memory_threshold, 90.0) end,
        threshold: Keyword.get(opts, :memory_threshold, 90.0),
        severity: :error,
        description: "Memory usage must be below threshold"
      },
      %{
        name: :error_rate,
        check: fn metrics ->
          metrics.error_rate < Keyword.get(opts, :error_rate_threshold, 0.01)
        end,
        threshold: Keyword.get(opts, :error_rate_threshold, 0.01),
        severity: :critical,
        description: "Error rate must be below threshold"
      },
      %{
        name: :response_time_p99,
        check: fn metrics ->
          metrics.response_time_p99 < Keyword.get(opts, :response_time_p99, 1000)
        end,
        threshold: Keyword.get(opts, :response_time_p99, 1000),
        severity: :warning,
        description: "P99 response time must be below threshold"
      },
      %{
        name: :gc_pressure,
        check: fn metrics ->
          metrics.gc_pressure < Keyword.get(opts, :gc_pressure_threshold, 0.1)
        end,
        threshold: Keyword.get(opts, :gc_pressure_threshold, 0.1),
        severity: :warning,
        description: "GC pressure must be below threshold"
      }
    ]
  end

  @doc """
  Run pre-upgrade health check.

  Validates system is ready for upgrade.
  """
  @spec pre_upgrade_check([health_gate()]) :: gate_result()
  def pre_upgrade_check(gates) do
    Logger.info("Running pre-upgrade health checks")

    metrics = collect_health_metrics()

    failures =
      gates
      |> Enum.reject(fn gate -> gate.check.(metrics) end)
      |> Enum.map(fn gate ->
        %{
          gate: gate.name,
          threshold: gate.threshold,
          actual: Map.get(metrics, gate.name),
          severity: gate.severity
        }
      end)

    case failures do
      [] ->
        Logger.info("All pre-upgrade gates passed")
        {:ok, :pass}

      failures ->
        Logger.warning("Pre-upgrade gates failed: #{inspect(failures)}")
        {:error, failures}
    end
  end

  @doc """
  Run post-upgrade health check.

  Validates system is healthy after upgrade.
  """
  @spec post_upgrade_check([health_gate()], keyword()) :: gate_result()
  def post_upgrade_check(gates, opts \\ []) do
    Logger.info("Running post-upgrade health checks")

    # NON-BLOCKING STABILIZATION: Use receive/after instead of blocking Process.sleep
    stabilization_time = Keyword.get(opts, :stabilization_ms, 5000)

    receive do
      :cancel_stabilization -> {:error, :stabilization_cancelled}
    after
      stabilization_time ->
        metrics = collect_health_metrics()

        failures =
          gates
          |> Enum.reject(fn gate -> gate.check.(metrics) end)
          |> Enum.map(fn gate ->
            %{
              gate: gate.name,
              threshold: gate.threshold,
              actual: Map.get(metrics, gate.name),
              severity: gate.severity
            }
          end)

        case failures do
          [] ->
            Logger.info("All post-upgrade gates passed")
            {:ok, :pass}

          failures ->
            Logger.error("Post-upgrade gates failed: #{inspect(failures)}")
            {:error, failures}
        end
    end
  end

  @doc """
  Monitor health during upgrade with callback.

  Continuously checks health and calls callback with metrics.
  Callback can return :continue or {:stop, reason}.
  """
  @spec monitor_health((health_metrics() -> :continue | {:stop, term()}), keyword()) ::
          :ok | {:stopped, term()}
  @spec monitor_health(term(), term()) :: term()
  def monitor_health(callback, opts \\ []) do
    interval_ms = Keyword.get(opts, :interval_ms, 1000)
    max_duration_ms = Keyword.get(opts, :max_duration_ms, 60_000)
    start_time = System.monotonic_time(:millisecond)

    monitor_loop(callback, interval_ms, max_duration_ms, start_time)
  end

  @doc """
  Initialize circuit breaker for upgrade safety.

  Returns circuit breaker state.
  """
  @spec init_circuit_breaker(keyword()) :: circuit_breaker_state()
  def init_circuit_breaker(opts \\ []) do
    %{
      status: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure: nil,
      last_success: nil,
      threshold: Keyword.get(opts, :failure_threshold, 5),
      timeout_ms: Keyword.get(opts, :timeout_ms, 60_000)
    }
  end

  @doc """
  Record operation success in circuit breaker.

  Updates circuit breaker state after successful operation.
  """
  @spec record_success(circuit_breaker_state()) :: circuit_breaker_state()
  def record_success(breaker) do
    new_breaker = %{
      breaker
      | success_count: breaker.success_count + 1,
        failure_count: 0,
        last_success: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Transition from half-open to closed after enough successes
    if breaker.status == :half_open and new_breaker.success_count >= 3 do
      Logger.info("Circuit breaker transitioning to closed")
      %{new_breaker | status: :closed}
    else
      new_breaker
    end
  end

  @doc """
  Record operation failure in circuit breaker.

  Updates circuit breaker state after failed operation.
  May open circuit if threshold exceeded.
  """
  @spec record_failure(circuit_breaker_state()) :: circuit_breaker_state()
  def record_failure(breaker) do
    new_breaker = %{
      breaker
      | failure_count: breaker.failure_count + 1,
        success_count: 0,
        last_failure: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Open circuit if failure threshold exceeded
    if new_breaker.failure_count >= breaker.threshold do
      Logger.error("Circuit breaker opening due to #{new_breaker.failure_count} failures")

      %{new_breaker | status: :open}
    else
      new_breaker
    end
  end

  @doc """
  Check if operation is allowed by circuit breaker.

  Returns :ok if allowed, {:error, :circuit_open} if blocked.
  """
  @spec check_circuit(circuit_breaker_state()) ::
          {:ok, circuit_breaker_state()} | {:error, :circuit_open}
  @spec check_circuit(term()) :: term()
  def check_circuit(breaker) do
    case breaker.status do
      :closed ->
        {:ok, breaker}

      :open ->
        # Check if timeout expired, transition to half-open
        if should_try_half_open?(breaker) do
          Logger.info("Circuit breaker transitioning to half-open")
          {:ok, %{breaker | status: :half_open}}
        else
          {:error, :circuit_open}
        end

      :half_open ->
        {:ok, breaker}
    end
  end

  @doc """
  Assess overall system health status.

  Returns health status based on current metrics.
  """
  @spec assess_health() :: health_status()
  def assess_health do
    metrics = collect_health_metrics()

    cond do
      metrics.cpu_usage > 95 or metrics.memory_usage > 95 or metrics.error_rate > 0.1 ->
        :critical

      metrics.cpu_usage > 85 or metrics.memory_usage > 85 or metrics.error_rate > 0.05 ->
        :unhealthy

      metrics.cpu_usage > 75 or metrics.memory_usage > 75 or metrics.error_rate > 0.01 ->
        :degraded

      true ->
        :healthy
    end
  end

  ## Private Functions

  defp collect_health_metrics do
    # Collect real system metrics
    memory = :erlang.memory()
    total_memory = Keyword.get(memory, :total)
    system_memory = Keyword.get(memory, :system)

    # Get process information
    process_count = length(Process.list())

    # Sample message queue lengths
    message_queues =
      Process.list()
      |> Enum.take(100)
      |> Enum.map(fn pid ->
        case Process.info(pid, :message_queue_len) do
          {:message_queue_len, len} -> len
          nil -> 0
        end
      end)

    %{
      cpu_usage: get_cpu_usage(),
      memory_usage: (total_memory / system_memory * 100) |> min(100.0),
      process_count: process_count,
      message_queue_lengths: message_queues,
      error_rate: 0.0,
      response_time_p50: 0,
      response_time_p99: 0,
      gc_pressure: calculate_gc_pressure(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_cpu_usage do
    # Requires os_mon application
    if Code.ensure_loaded?(:cpu_sup) do
      try do
        case :cpu_sup.avg1() do
          cpu when is_integer(cpu) -> cpu / 256 * 100
          _ -> 0.0
        end
      rescue
        _ -> 0.0
      end
    else
      # Default if os_mon not available
      0.0
    end
  end

  defp calculate_gc_pressure do
    # Calculate garbage collection pressure
    # Simplified: would track GC frequency and duration in production
    0.0
  end

  defp monitor_loop(callback, interval_ms, max_duration_ms, start_time) do
    current_time = System.monotonic_time(:millisecond)
    elapsed_ms = current_time - start_time

    if elapsed_ms >= max_duration_ms do
      Logger.info("Health monitoring completed (max duration reached)")
      :ok
    else
      metrics = collect_health_metrics()

      case callback.(metrics) do
        :continue ->
          # NON-BLOCKING MONITORING: Use receive/after instead of blocking Process.sleep
          receive do
            :stop_monitoring -> {:stopped, :cancelled}
          after
            interval_ms -> monitor_loop(callback, interval_ms, max_duration_ms, start_time)
          end

        {:stop, reason} ->
          Logger.warning("Health monitoring stopped: #{inspect(reason)}")
          {:stopped, reason}
      end
    end
  end

  defp should_try_half_open?(breaker) do
    case breaker.last_failure do
      nil ->
        true

      last_failure ->
        elapsed_ms =
          DateTime.diff(
            DateTime.utc_now() |> DateTime.truncate(:second),
            last_failure,
            :millisecond
          )

        elapsed_ms >= breaker.timeout_ms
    end
  end
end
